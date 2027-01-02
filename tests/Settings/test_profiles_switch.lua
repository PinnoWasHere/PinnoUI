local stub = require("stub")
local W = require("profiles_world")

-- A profile saved, left and used again gives back exactly what was saved (PenUltimateUI/Settings/Profiles.lua, D20).

local PRE = "plugin.PenUltimateUI."
local function same(want, got, what) T.eq(table.concat(W.changes(want, got), "\n"), "", what) end
local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

T.test("profiles: any settings at all come back byte for byte after another profile", function()
    local DUI, ns = W.fresh()
    T.truthy(W.changeAll(ns) > 1000, "every control set")

    -- What an older build or a control's range would not write is the player's all the same.
    local db = ns.mod.db
    db.instances.xp.h = 72
    db.instances.player.nobody = { 1, { deep = "x" } }
    db.instances.stranger = { a = 1 }
    db.meter.main = { width = 500 }
    db.windows.bodyAlpha = 7
    db.odd = "kept"
    local general = DUI.DB.General()
    for i, key in ipairs({ "target.power", "target.cast", "focus.cast", "not.made.yet" }) do
        DUI.DB.Positions()[PRE .. key] = { 10 * i, -5, at = "TOPLEFT", ax = 1, ay = 2 }
        general.frameScales[PRE .. key] = 1 + i / 10
    end
    general.frameAnchors = { [PRE .. "target.power"] = "TOPLEFT", ["unitframes.player"] = "TOP" }
    general.frameGroups = { [PRE .. "player"] = 3, ["unitframes.player"] = 3 }
    general.frameLocks = { [PRE .. "focus.cast"] = true }
    T.eq(ns.Profiles.SetKind(W.id(ns, "Default"), "full"), true)
    T.eq((ns.Profiles.Create("Other", "full")), true)
    DUI, ns = W.reload(DUI)
    local want, theirs = W.state(DUI, ns), W.daylight(DUI)
    T.eq(want.places[PRE .. "target.cast"][1], 20, "fixture")

    DUI, ns = W.use(DUI, ns, "Other")
    T.eq(ns.Profiles.Active(), "Other")
    T.truthy(#W.changes(want, W.state(DUI, ns)) > 500, "fixture: Other is not the same")

    -- Everything else that can be changed is, there.
    ns.Daylight.SetOwn("minimap.enabled", false)
    DUI.DB.Positions()[PRE .. "target.cast"] = nil
    DUI.DB.Positions()[PRE .. "raid10"] = { 1, 1 }
    DUI.DB.General().frameLocks[PRE .. "raid10"] = true
    local other = W.state(DUI, ns)
    DUI, ns = W.use(DUI, ns, "Default")
    same(want, W.state(DUI, ns), "Default is back")
    DUI, ns = W.use(DUI, ns, "Other")
    same(other, W.state(DUI, ns), "and Other")
    DUI, ns = W.use(DUI, ns, "Default")
    same(want, W.state(DUI, ns), "and Default again")
    local now = W.daylight(DUI)
    for _, saved in ipairs({ theirs, now }) do for _, c in pairs(saved.characters) do c.pinlineProfile = nil end end
    same(theirs, now, "nothing of Daylight UI's")
end)

T.test("profiles: one from an older build is brought up to date as live settings are", function()
    local function old(ns)
        local s = ns.mod.db.instances.player
        s.sizeRule, s.schema, s.architecture, s.adopted = nil, 1, nil, nil
        s.w, s.powerAt, s["unit.hitFlash"] = 333, "free", nil
        ns.mod.db.windows.schema = 1
        ns.mod.db.plates.threatFill = true
        ns.mod.db.meter.main = { width = 500 }
    end
    local DUI, ns = W.fresh()
    old(ns)
    DUI, ns = W.reload(DUI)
    local want = W.state(DUI, ns)

    DUI, ns = W.fresh()
    ns.Profiles.SetKind(W.id(ns, "Default"), "full")
    ns.Profiles.Copy(W.id(ns, "Default"), "Old")
    old({ mod = { db = select(2, W.id(ns, "Old")).settings } })
    DUI, ns = W.use(DUI, ns, "Old")
    same(want, W.state(DUI, ns))
    errors()
end)

T.test("profiles: the kind says what is used, and picking it again changes nothing", function()
    local DUI, ns = W.fresh()
    local P = ns.Profiles
    ns.Daylight.SetOwn("minimap.textFont", "AsapCondensed500")
    ns.Daylight.SetOwn("minimap.enabled", false)
    ns.Daylight.Mover.SetSpot(PRE .. "player", 40, 50)
    P.Copy(W.id(ns, "Default"), "Raid")
    P.SetKind(W.id(ns, "Raid"), "full")
    ns.Daylight.SetOwn("minimap.textFont", "AsapCondensed600")
    ns.Daylight.SetOwn("minimap.enabled", true)
    ns.Daylight.Mover.SetSpot(PRE .. "player", -100, -20)
    local first = W.state(DUI, ns)

    -- Its look alone, this once, then edits and the same kind picked again.
    DUI, ns = W.use(DUI, ns, "Raid", "look")
    P = ns.Profiles
    T.eq(ns.mod.db.minimap.textFont, "AsapCondensed500")
    T.eq(ns.mod.db.minimap.enabled, true, "the modules stay")
    T.near((ns.Daylight.Mover.Saved(PRE .. "player")), -100, 0.5, "and the places")
    T.eq(P.List()[2].once, true)
    P.SetKind(W.id(ns, "Raid"), "full")
    ns.Daylight.SetOwn("minimap.textFont", "AsapCondensed700")
    ns.Daylight.Mover.SetSpot(PRE .. "player", 7, 7)
    DUI, ns = W.use(DUI, ns, "Default")
    T.eq(ns.mod.db.minimap.textFont, first.minimap.textFont)

    -- Its own setup was kept, with the look it was given since.
    DUI, ns = W.use(DUI, ns, "Raid")
    T.eq(ns.mod.db.minimap.textFont, "AsapCondensed700")
    T.eq(ns.mod.db.minimap.enabled, false)
    T.near((ns.Daylight.Mover.Saved(PRE .. "player")), 40, 0.5)
    errors()
end)

T.test("profiles: a look with an older Windows table turns no window of now off", function()
    local DUI, ns = W.fresh()
    ns.Profiles.Copy(W.id(ns, "Default"), "Old")
    local e = select(2, W.id(ns, "Old"))
    e.settings.windows.schema, e.settings.windows.enabled = 1, true
    local was = W.deep(ns.mod.db.windows)
    DUI, ns = W.use(DUI, ns, "Old")
    for _, w in ipairs(ns.Style.WINDOW.switches) do
        local k = w[1] .. "On"
        T.eq(ns.mod.db.windows[k], was[k], k)
    end
    errors()
end)

T.test("profiles: a secret is never copied, and nothing is saved then", function()
    local DUI, ns = W.fresh()
    ns.mod.db.instances.player.odd = stub.Secret(5)
    for _, run in ipairs({ function() return ns.Profiles.Copy(W.id(ns, "Default"), "Copy") end, function() return ns.Profiles.Create("New") end }) do
        local ok, why = run()
        T.eq(ok, false)
        T.truthy(why:find("cannot be read", 1, true), why)
    end
    T.isnil(ns.mod.db.profiles)
    errors()
end)

T.test("profiles: a switch is whole at the click, and PenUltimate UI is down until the reload", function()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("minimap.textSize", 11)
    ns.Daylight.Mover.SetSpot(PRE .. "player", 40, 50)
    ns.Profiles.Copy(W.id(ns, "Default"), "Raid")
    ns.Profiles.SetKind(W.id(ns, "Default"), "full")
    ns.Profiles.SetKind(W.id(ns, "Raid"), "full")
    ns.Daylight.SetOwn("minimap.textSize", 30)
    ns.Daylight.Mover.SetSpot(PRE .. "player", -100, -20)
    local left = W.state(DUI, ns)
    local raid = select(2, W.id(ns, "Raid"))
    local want, spot = W.deep(raid.settings), W.deep(raid.places.positions[PRE .. "player"])

    -- A fight refuses it, and nothing of it is saved.
    local fight = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    local before = W.text(W.logout(DUI))
    local ok, why = ns.Profiles.Use(W.id(ns, "Raid"))
    _G.InCombatLockdown = fight
    T.eq(ok, false)
    T.truthy(why:find("after the fight", 1, true), why)
    T.eq(W.text(W.logout(DUI)), before)

    T.eq(ns.Profiles.Use(W.id(ns, "Raid")), true)
    local db = W.db(ns)
    T.eq(db.minimap.textSize, 11, "the settings are in")
    T.eq(DUI.DB.Positions()[PRE .. "player"][1], spot[1], "and the places")
    T.eq(db.profiles.saved[db.profiles.active].name, "Raid")
    for _ = 1, 3 do stub.RunTimers() end
    T.eq(ns.IsOn("enabled"), false, "and PenUltimate UI stays down")
    T.eq(ns.Player.Frame().frame:IsShown(), false)
    T.truthy(tostring(stub.chat[#stub.chat]):find("PenUltimate UI is off until you reload to switch profiles.", 1, true), "it is said")

    -- Nothing PenUltimate UI or the player does before the reload reaches either profile.
    ns.Player.Set("w", 77)
    DUI:Set("PenUltimateUI", "minimap.textSize", 9)
    T.eq((ns.Profiles.Create("More")), false)
    SlashCmdList.PENULTIMATEUI("back")
    want.instances.workspace, db.instances.workspace = nil, nil
    local now = W.deep(db)
    now.profiles = nil
    same(want, now, "no setting changed since")
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Raid")
    DUI, ns = W.use(DUI, ns, "Default")
    left.instances.workspace = nil
    T.eq(ns.mod.db.minimap.textSize, 30)
    T.near((ns.Daylight.Mover.Saved(PRE .. "player")), -100, 0.5)
    errors()
end)
