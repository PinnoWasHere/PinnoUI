local stub = require("stub")
local W = require("import_world")

-- PenUltimate UI stands down (test_import_stand_down.lua) for each other way its settings in use are replaced, and not for one that is
-- cancelled or refused. test_import_stand_down_guide.lua has Daylight UI's setup guide.

-- == In a fight ==

T.test("import (2.11): in a fight it touches no protected frame, and what is saved is the import", function()
    local file = W.twoMeters()
    local p = W.shared(function(m) m.UnitFrames.target = { enabled = false } end)
    for _, only in ipairs({ false, { PenUltimateUI = true } }) do
        local DUI, ns = W.load(file)
        local g = W.grip("PenUltimateUIThreat")
        W.grab(g, 300, 400)
        stub.secure = true
        stub.FireEvent("PLAYER_REGEN_DISABLED")
        stub.combat = true
        local before = table.concat(stub.errors, "\n")
        W.import(DUI, p, only or nil)
        W.release(g)
        W.settle()
        T.truthy(ns.Player.Frame().frame:IsShown(), "the player frame is protected: it stays until the fight ends")
        T.falsy(ns.Daylight.Holds("player"), "its hold is given back at once")
        T.falsy(ns.Meter.Instance("main").p.frame:IsShown(), "the meter is away at once")
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        W.settle()
        T.eq(table.concat(stub.errors, "\n"), before)
        stub.combat = false
        stub.FireEvent("PLAYER_REGEN_ENABLED")
        W.settle()
        T.eq(table.concat(stub.errors, "\n"), before)
        stub.secure = nil
        for i = #stub.errors, 1, -1 do stub.errors[i] = nil end     -- Daylight UI's own, from the fake fight's start
        W.down(ns)
        W.same(function(D) W.import(D, p, only or nil) end, file)
    end
end)

T.test("import: a logout before the fight ends saves the import too", function()
    local p = W.shared(function(m) m.UnitFrames.player = { enabled = false } end)
    local DUI = W.load(W.file())
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    stub.combat = true
    W.import(DUI, p)
    local file = W.same(function(D) W.import(D, p) end)
    T.eq(W.saved(file, "UnitFrames", "player.enabled"), false)
end)

-- == A new profile ==

T.test("import (3.7): one made a new profile keeps the player's own parts, and a refused name leaves PenUltimate UI up", function()
    local p = W.shared(function(m) m.PenUltimateUI.instances.meter_main.rowHeight = 31 end)
    local function as(D, name)
        local take = { PenUltimateUI = true }
        local shared = D.Profiles.Take(D.Profiles.Fit(W.copy(p), take), take)
        local made = D.Profiles.Create(name, shared)
        if made then D.Profiles.Choose("character", made) end
        return made
    end
    local DUI, ns = W.load(W.file())
    W.said()
    T.isnil(as(DUI, "mine"), "fixture: the name is taken")
    W.settle()
    T.eq(W.said(), 0)
    T.truthy(ns.Daylight.Holds("player") and ns.Player.Frame().frame:IsShown(), "PenUltimate UI runs on")
    T.truthy(as(DUI, "Theirs"))
    T.eq(W.said(), 1)
    W.down(ns)
    local file = W.same(function(D) as(D, "Theirs") end)
    W.name = "Theirs"
    T.eq(W.saved(file, "InfoPanel", "map.shape"), "round")
    T.eq(W.saved(file, "general", "font"), "Arial Narrow")
    T.isnil(W.saved(file, "UnitFrames", "player.enabled"))
    W.name = nil
end)

T.test("import: a ready-made profile's reset and a pack's update stand PenUltimate UI down as well", function()
    local function pack(D, version)
        D.RegisterPack("TestPack", { label = "Test UI", author = "Someone", version = version, updates = "offer",
            profiles = { { name = "Test UI", data = { modules = { InfoPanel = { map = { size = 150 + version } } } } } } })
    end
    local function on(name, add)
        return W.without(function(D)
            add(D)
            D.Profiles.Assign("character", name)
        end)
    end
    local cases = {
        { on("DPS/Tank", function() end), function(D) return D.Profiles.ResetPreset("DPS/Tank") end },
        { on("Test UI", function(D) pack(D, 1) D.Profiles.AddPreset("Test UI") end),
            function(D) pack(D, 2) return D.Profiles.UpdateFromPack("Test UI") end },
    }
    for _, c in ipairs(cases) do
        local DUI, ns = W.load(c[1])
        DUI:Set("PenUltimateUI", "enabled", true)
        W.said()
        T.eq(c[2](DUI), true, "fixture: replaced")
        T.eq(W.said(), 1)
        W.settle()
        T.falsy(ns.IsOn("enabled"))
        W.same(c[2], c[1])
    end
end)

T.test("import: another profile reset leaves PenUltimate UI up", function()
    local DUI, ns = W.load(W.file())
    W.said()
    T.eq(DUI.Profiles.ResetPreset("DPS/Tank"), true)
    W.settle()
    T.eq(W.said(), 0)
    T.truthy(ns.Daylight.Holds("player"))
end)

T.test("import: one refused or failed leaves PenUltimate UI running", function()
    local DUI, ns = W.load(W.file())
    W.said()
    DUI.Plugins.KeepsProfiles = function() return "refused" end
    T.isnil((DUI.Profiles.ImportInto({ v = 1, general = {}, modules = {} }, {})))
    W.settle()
    T.eq(W.said(), 0)
    T.truthy(ns.IsOn("enabled") and ns.Daylight.Holds("player") and ns.Player.Frame().frame:IsShown())
    ns.Threat.Set("rows", 9)
    T.eq(ns.mod.db.instances.threat.rows, 9)
end)

T.test("import: from another screen its frames are fitted as without PenUltimate UI", function()
    local p = W.shared(function(m, all)
        all.positions["unitframes.player"] = { -500, -200 }
        all.positions["plugin.PenUltimateUI.player"] = { -480, -180 }
        all.general.scale = 1.1
    end)
    W.screen = { 1920, 1200, 0.8 }
    local ok, why = pcall(W.imports, p)
    W.screen = nil
    if not ok then error(why, 0) end
end)

T.test("import: /puui and PenUltimate UI's rows in Daylight UI's options answer with the line and change nothing", function()
    local p = W.shared()
    W.imports(p, nil, function(DUI, ns, brought)
        brought()
        for _, f in ipairs({ function() SlashCmdList.PENULTIMATEUI("") end, function()
            local page = DUI.Options.GetPage("PenUltimateUI.main")
            DUI.Options.Set(page, page.groups[1].items[4], false)
        end, function() DUI.Options.ResetPage(DUI.Options.GetPage("PenUltimateUI.main")) end }) do
            stub.SetTime(nil, GetTime() + 1)
            f()
            W.said()
            T.falsy(ns.Workspace.IsOpen())
        end
        stub.SetTime(nil, GetTime() + 1)
        SlashCmdList.PENULTIMATEUI("")
        T.eq(W.said(), 1)
    end)
end)

T.test("import: the reload brings PenUltimate UI back whole on the imported settings", function()
    local p = W.shared(function(m) m.PenUltimateUI.instances.threat.rows = 9 end)
    local file = W.imports(p)
    local _, ns = W.load(file)
    T.truthy(ns.IsOn("enabled"))
    for _, what in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid", "threat", "meter:main", "xpbar" }) do
        local stays = what == "arena" and os.getenv("PENULTIMATEUI_GAME") == "retail"        -- Daylight UI's arena frames stay on retail
        T.eq(ns.Daylight.Holds(what), not stays, what .. " is PenUltimate UI's")
    end
    T.eq(ns.Threat.Instance().store.rows, 9)
    T.truthy(ns.ChatPanel.Wants() and ns.Player.Frame().frame:IsShown())
    SlashCmdList.PENULTIMATEUI("")
    T.truthy(ns.Workspace.IsOpen())
end)
