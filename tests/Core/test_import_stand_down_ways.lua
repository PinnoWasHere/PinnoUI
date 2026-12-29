local stub = require("stub")
local W = require("import_world")

-- PinnoUI stands down (test_import_stand_down.lua) for Daylight UI's setup guide and for each other way its settings
-- in use are replaced, and not for one that is cancelled or refused.

-- == In a fight ==

T.test("import (2.11): in a fight it touches no protected frame, and what is saved is the import", function()
    local file = W.twoMeters()
    local p = W.shared(function(m) m.UnitFrames.target = { enabled = false } end)
    for _, only in ipairs({ false, { PinnoUI = true } }) do
        local DUI, ns = W.load(file)
        local g = W.grip("PinnoUIThreat")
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

T.test("import (3.7): one made a new profile keeps the player's own parts, and a refused name leaves PinnoUI up", function()
    local p = W.shared(function(m) m.PinnoUI.instances.meter_main.rowHeight = 31 end)
    local function as(D, name)
        local take = { PinnoUI = true }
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
    T.truthy(ns.Daylight.Holds("player") and ns.Player.Frame().frame:IsShown(), "PinnoUI runs on")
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

-- == The setup guide (review 3, 3 and 4) ==

local GUIDE = "PinnoUI is off while the setup guide is open."

-- Make it mine, opened on this layout.
local function guide(D, layout)
    D.Installer.Show()
    D.Installer.Start("tour")
    D.Installer.PickRole(D.Installer.CurrentSlot(), layout)
end

T.test("import: a second one made a new profile before the reload is that one, whatever was fitted before", function()
    local first = W.shared(function(m) m.UnitFrames = m.UnitFrames or {} end)
    local second = W.shared(function(m, p) p.general.scale = 1.25 end)
    local function run(D)

        -- Daylight UI fits the profile in use when the play area changes (Profiles.lua 746).

        D.Profiles.Fit({ v = D.Profiles.VERSION, screen = { 1920, 1080 }, positions = { ["unitframes.player"] = { 1, 2 } }, modules = {}, general = {} },
            { [D.Profiles.POSITIONS] = true })
        W.import(D, first)
        local take = {}
        for _, part in ipairs(D.Profiles.Parts(second)) do take[part.key] = part.key ~= D.Profiles.LAYOUT or nil end
        T.truthy(D.Profiles.Create("Second", D.Profiles.Take(D.Profiles.Fit(W.copy(second), take), take)), "fixture: made")
        W.settle()
    end
    local DUI = W.load(W.file())
    run(DUI)
    W.same(run)
end)

T.test("setup guide: PinnoUI is off while it is open, and back with the player's values when it is closed", function()
    local DUI, ns = W.load(W.file())
    W.said(GUIDE)
    guide(DUI, "Healer")
    W.settle()
    W.down(ns)
    SlashCmdList.PINNOUI("")
    T.eq(W.said(GUIDE), 1, "/pui says why")
    DUI.InstallerUI.QuietHide()
    DUI.Installer.OnClosed()
    W.settle()
    T.truthy(ns.IsOn("enabled"))
    T.truthy(ns.Daylight.Holds("player") and ns.Daylight.Holds("meter:main") and ns.Player.Frame().frame:IsShown())
    T.truthy(ns.ChatPanel.Wants(), "the chat is PinnoUI's again")
    SlashCmdList.PINNOUI("")
    T.truthy(ns.Workspace.IsOpen())
    ns.Workspace.Close()
    ns.Daylight.SetOwn("threat.enabled", false)
    local file = W.same(function(D)
        guide(D, "Healer")
        D.Installer.OnClosed()
        D.DB.SetPath(D.DB.Active().modules.PinnoUI, "threat.enabled", false)
    end)
    T.eq(W.saved(file, "general", "font"), "Arial Narrow")
end)

T.test("setup guide (3.3): the profile in use made again from another layout is as without PinnoUI", function()
    local function run(D)
        guide(D, "Healer")
        D.Installer.flow.saveAs = "Mine"
        D.Installer.PickRole(D.Installer.CurrentSlot(), "DPS/Tank")
        T.eq(D.Installer.Finish(), true, "fixture: finished")
    end
    local DUI, ns = W.load(W.file())
    W.said()
    run(DUI)
    T.eq(W.said(), 1)
    W.settle()
    W.down(ns)
    W.same(run)
end)

T.test("setup guide: finished into a new profile, the profile it leaves has the player's values", function()
    local function run(D)
        guide(D, "Healer")
        D.Installer.flow.saveAs = "Fresh"
        T.eq(D.Installer.Finish(), true, "fixture: finished")
    end
    local DUI, ns = W.load(W.file())
    run(DUI)
    W.settle()
    W.down(ns)
    local file = W.same(run)
    T.eq(W.saved(file, "general", "font"), "Arial Narrow")
end)

T.test("setup guide (3.4): opened and closed after an import, it changes nothing and PinnoUI stays off", function()
    local p = W.shared(function(_, all) all.general.font = "Friz Quadrata TT" end)
    local function run(D)
        W.import(D, p)
        guide(D, "Healer")
        D.Installer.OnClosed()
    end
    local DUI, ns = W.load(W.file())
    run(DUI)
    W.settle()
    W.down(ns)
    W.same(run)
end)

-- == The other ways in ==

T.test("import: a ready-made profile's reset and a pack's update stand PinnoUI down as well", function()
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
        DUI:Set("PinnoUI", "enabled", true)
        W.said()
        T.eq(c[2](DUI), true, "fixture: replaced")
        T.eq(W.said(), 1)
        W.settle()
        T.falsy(ns.IsOn("enabled"))
        W.same(c[2], c[1])
    end
end)

T.test("import: another profile reset leaves PinnoUI up", function()
    local DUI, ns = W.load(W.file())
    W.said()
    T.eq(DUI.Profiles.ResetPreset("DPS/Tank"), true)
    W.settle()
    T.eq(W.said(), 0)
    T.truthy(ns.Daylight.Holds("player"))
end)

T.test("import: one refused or failed leaves PinnoUI running", function()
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

T.test("import: from another screen its frames are fitted as without PinnoUI", function()
    local p = W.shared(function(m, all)
        all.positions["unitframes.player"] = { -500, -200 }
        all.positions["plugin.PinnoUI.player"] = { -480, -180 }
        all.general.scale = 1.1
    end)
    W.screen = { 1920, 1200, 0.8 }
    local ok, why = pcall(W.imports, p)
    W.screen = nil
    if not ok then error(why, 0) end
end)

T.test("import: /pui and PinnoUI's rows in Daylight UI's options answer with the line and change nothing", function()
    local p = W.shared()
    W.imports(p, nil, function(DUI, ns, brought)
        brought()
        for _, f in ipairs({ function() SlashCmdList.PINNOUI("") end, function()
            local page = DUI.Options.GetPage("PinnoUI.main")
            DUI.Options.Set(page, page.groups[1].items[4], false)
        end, function() DUI.Options.ResetPage(DUI.Options.GetPage("PinnoUI.main")) end }) do
            stub.SetTime(nil, GetTime() + 1)
            f()
            W.said()
            T.falsy(ns.Workspace.IsOpen())
        end
        stub.SetTime(nil, GetTime() + 1)
        SlashCmdList.PINNOUI("")
        T.eq(W.said(), 1)
    end)
end)

T.test("import: the reload brings PinnoUI back whole on the imported settings", function()
    local p = W.shared(function(m) m.PinnoUI.instances.threat.rows = 9 end)
    local file = W.imports(p)
    local _, ns = W.load(file)
    T.truthy(ns.IsOn("enabled"))
    for _, what in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid", "threat", "meter:main", "xpbar" }) do
        T.truthy(ns.Daylight.Holds(what), what .. " is PinnoUI's")
    end
    T.eq(ns.Threat.Instance().store.rows, 9)
    T.truthy(ns.ChatPanel.Wants() and ns.Player.Frame().frame:IsShown())
    SlashCmdList.PINNOUI("")
    T.truthy(ns.Workspace.IsOpen())
end)
