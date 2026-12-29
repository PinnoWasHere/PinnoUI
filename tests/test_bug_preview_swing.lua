local stub = require("stub")

-- The Settings preview's swing timer and cast bar (docs/tasks/bug-preview-swing.yaml). Each
-- window layout hides the world's children and each tab's preview shows its own again; the
-- Player preview's cast bar and swing timer hang beside its frame and show again with it. No
-- setting is written and the live frame is untouched.

local function load(class)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = class or "WARRIOR", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE",
            guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
        stub.swing.speeds = { 2.6, 0, 0 }
    end })
    stub.FireEvent("PLAYER_LOGIN")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    stub.RunTimers()
    return DUI, ns
end

-- Shows the shown module's section id; true when it has one.
local function selectSection(ns, id)
    for i = 1, 20 do
        if not ns.Workspace.SelectTab(i) then return false end
        if ns.Workspace.Window().pageTab.id == id then return true end
    end
    return false
end

-- The preview's swing housing and cast bar are shown, sized and drawn from the sample.
local function shows(ns, what)
    local p = ns.WorkspacePlayer.Preview()
    local S, Ca = p.swing, p.cast
    T.truthy(S.holder:IsVisible(), what .. ": the swing housing shows")
    T.truthy((S.state.rows or 0) > 0, what .. ": the swing housing has rows")
    T.truthy(S.holder:GetWidth() > 1 and S.holder:GetHeight() > 1, ("%s: the swing housing is sized (%.1f x %.1f)")
        :format(what, S.holder:GetWidth(), S.holder:GetHeight()))
    T.truthy(S.state.test, what .. ": the swing draws the sample")
    T.truthy(S.lanes.main.b.frame:IsVisible(), what .. ": the main hand lane shows")
    T.truthy(Ca.holder:IsVisible(), what .. ": the cast bar shows")
end

for _, class in ipairs({ "WARRIOR", "DRUID" }) do
    T.test(("preview swing: the preview's swing timer and cast bar show with no setting write (%s)"):format(class), function()
        local _, ns = load(class)
        local live = ns.Player.Production
        local version = live.Version()
        local liveShown = live.swing.holder:IsShown()

        ns.Workspace.Open("player")
        shows(ns, "Player page")
        ns.Workspace.Layout()
        shows(ns, "the window laid out again")
        T.truthy(selectSection(ns, "swing"), "the Swing timer section")
        shows(ns, "Swing timer section")
        ns.Workspace.Close()

        ns.Workspace.Open("player")
        selectSection(ns, "swing")
        shows(ns, "reopened on Swing timer")
        ns.Workspace.Close()

        T.eq(live.Version(), version, "no setting written")
        T.eq(live.swing.holder:IsShown(), liveShown, "the live swing timer untouched")
        T.truthy(ns.WorkspacePlayer.Preview().swing ~= live.swing, "the preview's own swing timer")
    end)
end

T.test("preview swing: another module's page hides the Player preview's cast bar and swing timer", function()
    local _, ns = load()
    ns.mod.db.target = ns.mod.db.target or {}
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    stub.RunTimers()
    ns.Workspace.Open("player")
    local p = ns.WorkspacePlayer.Preview()
    ns.Workspace.Open("target")
    T.truthy(ns.WorkspacePlayer.Target.Preview(), "the Target page shown")
    T.falsy(p.swing.holder:IsVisible(), "the swing housing steps aside")
    T.falsy(p.cast.holder:IsVisible(), "the cast bar steps aside")
    ns.Workspace.Open("player")
    shows(ns, "back on the Player page")
    ns.Workspace.Close()
end)

-- C_SwingTimer.EnableRangeCheck is one switch a hand for the whole client.
T.test("preview swing: the preview leaves the client's range checks to the live swing timer", function()
    local _, ns = load()
    T.truthy(ns.Player.Production.swing.state.taken, "fixture: the live swing timer runs")
    local SW, calls = _G.C_SwingTimer, {}
    local was = SW.EnableRangeCheck
    SW.EnableRangeCheck = function(t, on)
        calls[#calls + 1] = tostring(t) .. "=" .. tostring(on)
        return was(t, on)
    end
    ns.Workspace.Open("player")
    stub.RunTimers()
    ns.WorkspacePlayer.Preview().swing.Layout()
    ns.WorkspacePlayer.Preview().swing.Redraw("swing.main")
    ns.Workspace.Close()
    local fromPreview = table.concat(calls, ", ")
    ns.Player.Production.swing.Layout()
    local all = #calls
    SW.EnableRangeCheck = was
    T.eq(fromPreview, "", "range checks the preview switched")
    T.truthy(all > 0, "the live swing timer still asks for its own")
end)
