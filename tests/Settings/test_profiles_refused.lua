local stub = require("stub")
local W = require("profiles_world")

-- What refuses a switch or an edit, and a full setup from an older build (PenUltimateUI/Settings/Profiles.lua, D20).

local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

T.test("profiles: a switch that fails changes nothing, and PenUltimate UI is back", function()
    local DUI, ns = W.fresh()
    ns.Profiles.Create("Raid", "full")
    local want = W.text(ns.mod.db)
    local tables = ns.Daylight.Mover.Tables
    ns.Daylight.Mover.Tables = function() error("no places") end
    local ok, why = ns.Profiles.Use(W.id(ns, "Raid"))
    ns.Daylight.Mover.Tables = tables
    T.eq(ok, false)
    T.truthy(why:find("as they were", 1, true), why)
    for _ = 1, 3 do stub.RunTimers() end
    T.eq(ns.IsOn("enabled"), true)
    T.eq(ns.Player.Frame().frame:IsShown(), true)
    T.eq(W.text(ns.mod.db), want)
    stub.errors = {}
end)

T.test("profiles: nothing is made or switched while Daylight UI's setup guide is open", function()
    local DUI, ns = W.load()
    DUI.DB.Active().unsaved = true
    DUI.InstallerDraft.Begin()
    T.eq((ns.Profiles.Create("Lost")), false)
    T.eq((ns.Profiles.GoBack()), false)
    DUI.InstallerDraft.Revert()
    for _ = 1, 3 do stub.RunTimers() end
    T.eq(#ns.Profiles.List(), 1)

    -- Its first page, before anything is picked.
    DUI.Installer.Show()
    T.eq((ns.Profiles.Create("Lost")), false)
    SlashCmdList.PENULTIMATEUI("back")
    T.eq((ns.Profiles.GoBack()), false)
    for _ = 1, 3 do stub.RunTimers() end
    T.eq(ns.IsOn("enabled"), true)
    DUI.InstallerUI.QuietHide()
    DUI.Installer.OnClosed()

    DUI.DB.Active().unsaved = true

    -- Another plugin's guide leaves PenUltimate UI up, and the profile in use is still one Daylight UI drops.
    DUI.InstallerPlugins.Running = function() return true end
    DUI.InstallerDraft.Begin()
    local ok, why = ns.Profiles.Create("Lost")
    T.eq(ok, false)
    T.truthy(why and why:find("setup guide", 1, true), tostring(why))
    DUI.InstallerDraft.Revert()
    T.truthy((ns.Profiles.Create("Kept")))
    DUI, ns = W.reload(DUI)
    T.eq(#ns.Profiles.List(), 2)
    errors()
end)

T.test("profiles: an edit is refused by name, count or use, and says so", function()
    local DUI, ns = W.load()
    local P = ns.Profiles
    local function no(ok, why, says) T.eq(ok, false) T.truthy(why:find(says, 1, true), why) end
    local ok, why = P.Create("  ", "look")
    no(ok, why, "Type a name")
    ok, why = P.Create("Default", "look")
    no(ok, why, "already")
    ok, why = P.Delete(W.id(ns, "Default"))
    no(ok, why, "last profile")
    T.isnil(ns.mod.db.profiles, "nothing is saved")
    for i = 2, P.MAX do T.eq((P.Create("P" .. i, "look")), true) end
    ok, why = P.Create("One more", "look")
    no(ok, why, "Delete one first")
    ok, why = P.Delete(W.id(ns, "Default"))
    no(ok, why, "in use")
    T.eq(P.Rename(W.id(ns, "Default"), "Mine"), true)
    T.eq(P.Active(), "Mine")
    T.eq(P.Delete(W.id(ns, "P3")), true)
    errors()
end)

T.test("profiles: an older full setup's threat window is brought up to date by its own places", function()
    local DUI, ns = W.fresh()
    local key = ns.Layout.MoverKey("threat")
    DUI.DB.Positions()[key] = { 60, 70 }
    ns.Profiles.Copy(W.id(ns, "Default"), "Old")
    ns.Profiles.SetKind(W.id(ns, "Old"), "full")
    local store = select(2, W.id(ns, "Old")).settings.instances.threat
    for k in pairs(store) do store[k] = nil end
    DUI.DB.Positions()[key] = nil
    DUI, ns = W.reload(DUI)
    DUI, ns = W.use(DUI, ns, "Old", "look")
    DUI, ns = W.use(DUI, ns, "Default")
    DUI, ns = W.use(DUI, ns, "Old")
    T.eq(ns.mod.db.instances.threat.dock, "free", "it stands where the player put it")
    T.eq(DUI.DB.Positions()[key][1], 60)
    errors()
end)
