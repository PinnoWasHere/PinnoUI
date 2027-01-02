local stub = require("stub")
local W = require("import_world")

-- PenUltimate UI stands down (test_import_stand_down.lua) while Daylight UI's setup guide is open, and after a profile made there.

local GUIDE = "PenUltimate UI is off while the setup guide is open."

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

T.test("setup guide: PenUltimate UI is off while it is open, and back with the player's values when it is closed", function()
    local DUI, ns = W.load(W.file())
    W.said(GUIDE)
    guide(DUI, "Healer")
    W.settle()
    W.down(ns)
    SlashCmdList.PENULTIMATEUI("")
    T.eq(W.said(GUIDE), 1, "/puui says why")
    DUI.InstallerUI.QuietHide()
    DUI.Installer.OnClosed()
    W.settle()
    T.truthy(ns.IsOn("enabled"))
    T.truthy(ns.Daylight.Holds("player") and ns.Daylight.Holds("meter:main") and ns.Player.Frame().frame:IsShown())
    T.truthy(ns.ChatPanel.Wants(), "the chat is PenUltimate UI's again")
    SlashCmdList.PENULTIMATEUI("")
    T.truthy(ns.Workspace.IsOpen())
    ns.Workspace.Close()
    ns.Daylight.SetOwn("threat.enabled", false)
    local file = W.same(function(D)
        guide(D, "Healer")
        D.Installer.OnClosed()
        D.DB.SetPath(D.DB.Active().modules.PenUltimateUI, "threat.enabled", false)
    end)
    T.eq(W.saved(file, "general", "font"), "Arial Narrow")
end)

T.test("setup guide (3.3): the profile in use made again from another layout is as without PenUltimate UI", function()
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

T.test("setup guide (3.4): opened and closed after an import, it changes nothing and PenUltimate UI stays off", function()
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
