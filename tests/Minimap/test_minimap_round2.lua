local stub = require("stub")

-- PenUltimate UI's minimap, Codex's round-two findings on 9c19c95 (docs/tasks/p1-minimap.yaml
-- corrections.round2): a rival carrying PenUltimate UI's title, the friends button with the strip's
-- layout out of reach, and the stand-down's hover following the pointer.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        require("panelworld").world()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
    end })
    stub.SetScreen(5120, 1440, 0.64)
    stub.RunTimers()
    return DUI, ns
end

local function switch(ns, on)
    ns.mod.db.minimap.enabled = on
    ns.Minimap.Apply()
    stub.RunTimers()
end

local function infoNs(DUI) return DUI:GetModule("InfoPanel").ns end

-- Friends' world: the social button, a /click that counts, and the friends slot at a known rect.
local function friendsWorld(ns)
    _G.QuickJoinToastButton = CreateFrame("Button", "QuickJoinToastButton", UIParent)
    local fired = { n = 0 }
    _G.SlashCmdList.PINNOTESTCLICK = function(rest) if rest == "QuickJoinToastButton" then fired.n = fired.n + 1 end end
    _G.SLASH_PINNOTESTCLICK1 = "/click"
    switch(ns, true)
    local friends = ns.Minimap.FriendsSlot()
    local at = { l = 100, r = 160, b = 400, t = 420 }
    friends.GetLeft = function() return at.l end
    friends.GetRight = function() return at.r end
    friends.GetBottom = function() return at.b end
    friends.GetTop = function() return at.t end
    return fired, friends, at
end

local function endFriends()
    stub.LeaveCombat()
    stub.secure = false
    _G.SlashCmdList.PINNOTESTCLICK, _G.SLASH_PINNOTESTCLICK1 = nil, nil
end

T.test("minimap round2: a rival carrying PenUltimate UI's title is not PenUltimate UI's hold", function()
    local DUI, ns = load()
    DUI.Plugins.list.Rival = { name = "Rival", title = "PenUltimate UI" }
    local rival = ns.API.For("Rival").Override("InfoPanel", "map.size", 250)
    T.truthy(rival, "fixture: the rival holds map.size at PenUltimate UI's value")
    T.eq(DUI.APIReport.HeldBy("InfoPanel", "map.size"), "PenUltimate UI", "fixture: the hold list names PenUltimate UI")
    switch(ns, true)
    T.eq(ns.Minimap.State(), "refused")
    T.eq(ns.mod.db.minimap.enabled, false, "the switch reads off")
    T.eq(ns.Minimap.Refused().path, "map.size", "the reason names the path")
    T.isnil(DUI.APIReport.HeldBy("InfoPanel", "map.shape"), "no shape hold left")
    T.isnil(DUI.APIReport.HeldBy("InfoPanel", "data.enabled"), "no strip hold left")
    DUI.API.Off(rival)
    stub.RunTimers()
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 226, "the rival's release gives the player's size")
    T.eq(DUI.API.GetSetting("InfoPanel", "map.shape"), "square")
    DUI.Plugins.list.Rival = nil
end)

T.test("minimap round2: with the strip's layout out of reach the friends button is never armed", function()
    local DUI, ns = load()

    -- Daylight UI keeps its own Broker; PenUltimate UI finds no panels on it.

    local broker = infoNs(DUI).Broker
    infoNs(DUI).Broker = {}
    local fired, _, at = friendsWorld(ns)
    T.eq(ns.Minimap.State(), "on", "fixture: on")
    stub.secure = true
    stub.EnterCombat()
    local b = ns.Minimap.Frames().keeper

    -- Gold 999 to 1,000: Friends moves 10.5 units and gold's slot lies where it was.

    at.l, at.r = at.l + 10.5, at.r + 10.5
    broker.panels["PenUltimateUI:minimap"].strip.Layout(true)
    stub.RunTimers()
    if b and b:IsShown() then stub.SecureClick(b, "LeftButton") end
    T.eq(fired.n, 0, "clicking Gold never fires Friends")
    T.falsy(b and b:IsShown(), "no button laid for the fight")
    endFriends()
    infoNs(DUI).Broker = broker
end)

T.test("minimap round2: the stand-down's hover follows the pointer from Gold to Friends", function()
    local DUI, ns = load()
    local _, friends, at = friendsWorld(ns)
    stub.secure = true
    stub.EnterCombat()
    at.l, at.r = at.l + 10.5, at.r + 10.5
    infoNs(DUI).Broker.panels["PenUltimateUI:minimap"].strip.Layout(true)
    local b = ns.Minimap.Frames().blocker
    T.truthy(b and b:IsShown(), "fixture: the stand-down lies over the button")
    local gold = ns.Minimap.Slots()[1]
    local log = {}
    local saved = {}
    for _, s in ipairs({ gold, friends }) do
        saved[s] = { s.enter, s.leave }
        s.enter = function() log[#log + 1] = "enter " .. s.key end
        s.leave = function() log[#log + 1] = "leave " .. s.key end
    end
    gold.__over = true
    b:GetScript("OnEnter")(b)
    gold.__over, friends.__over = nil, true
    stub.RunOnUpdate(b, 1 / 60)
    b:GetScript("OnLeave")(b)
    T.eq(table.concat(log, ", "), "enter gold, leave gold, enter friends, leave friends",
        "the tooltip follows the pointer")
    friends.__over = nil
    for s, f in pairs(saved) do s.enter, s.leave = f[1], f[2] end
    endFriends()
end)
