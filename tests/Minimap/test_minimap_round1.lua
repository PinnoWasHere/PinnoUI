local stub = require("stub")

-- PenUltimate UI's minimap, Codex's round-one findings on 6a72f35 (docs/tasks/p1-minimap.yaml
-- corrections.round1): a rival's partial batch, the friends button standing down in a fight,
-- the box shells back as Daylight UI asked, an unreadable slot edge, Daylight UI's map turned
-- off, the strip clear of a meter docked below the map, and a new text size measured at once.

local HELD = { "map.size", "map.shape", "data.enabled" }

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

local function ours(DUI)
    local n = 0
    for _, path in ipairs(HELD) do if DUI.APIReport.HeldBy("InfoPanel", path) == "PenUltimate UI" then n = n + 1 end end
    return n
end

local function infoNs(DUI) return DUI:GetModule("InfoPanel").ns end

-- Daylight UI's data strip on PenUltimate UI's frame (internal), laid out as a layout in the client.
local function dataStrip(DUI) return infoNs(DUI).Broker.panels["PenUltimateUI:minimap"].strip end

local function rect(f)
    local p = f.__points and f.__points[1]
    if not (p and p[1] == "BOTTOMLEFT" and p[2] == UIParent) then return nil end
    return p[4], p[5], f:GetWidth(), f:GetHeight()
end

local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
    FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

-- The frame a click at (x, y) reaches among PenUltimate UI's two over the slot: the shown, mouse-enabled
-- one on top (strata, then level), as the client picks it. The fake game has no hit test.
local function clickedAt(ns, x, y)
    local best, bs, bl
    for _, key in ipairs({ "keeper", "blocker" }) do
        local f = ns.Minimap.Frames()[key]
        local l, b, w, h = nil, nil, nil, nil
        if f then l, b, w, h = rect(f) end
        if f and l and f:IsVisible() and f:IsMouseEnabled() and x >= l and x <= l + w and y >= b and y <= b + h then
            local s, lv = STRATA[f:GetFrameStrata()] or 0, f:GetFrameLevel() or 0
            if not best or s > bs or (s == bs and lv > bl) then best, bs, bl = f, s, lv end
        end
    end
    return best
end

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

-- A click in the middle of where the button was laid: true when it fired Friends.
local function clickFires(ns, fired)
    local f = clickedAt(ns, 130, 410)
    if not f then return false end
    local before = fired.n
    if f == ns.Minimap.Frames().keeper then stub.SecureClick(f, "LeftButton") else f:Click("LeftButton") end
    return fired.n > before
end

T.test("minimap round1: a rival holding one path refuses the whole hold, though its value reads as asked", function()
    local DUI, ns = load()
    local rival = ns.API.For("Rival").Override("InfoPanel", "map.size", 250)
    T.truthy(rival, "fixture: the rival holds map.size at PenUltimate UI's value")
    switch(ns, true)
    T.eq(ns.Minimap.State(), "refused")
    T.eq(ns.mod.db.minimap.enabled, false, "the switch reads off")
    T.eq(ours(DUI), 0, "nothing held by PenUltimate UI")
    T.eq(DUI.API.GetSetting("InfoPanel", "map.shape"), "square")
    T.eq(DUI.API.GetSetting("InfoPanel", "data.enabled"), true, "the strip given back")
    T.eq(ns.Minimap.Refused().path, "map.size", "the reason names the path")
    DUI.API.Off(rival)
    stub.RunTimers()
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 226)
    T.eq(ns.Minimap.State(), "refused", "never on with the rival's value")
end)

T.test("minimap round1: in a fight the friends button stands down when Friends moves, leaves its slot, or the hold ends", function()
    local cases = {
        { "Friends moves (gold 999 to 1,000)", function(DUI, ns, friends, at)
            at.l, at.r = at.l + 10.5, at.r + 10.5
            dataStrip(DUI).Layout(true)
        end },
        { "the menu puts Gold in Friends' slot", function(DUI)
            local p = infoNs(DUI).Broker.panels["PenUltimateUI:minimap"]
            DUI:GetModule("InfoPanel").db.data.panels = DUI:GetModule("InfoPanel").db.data.panels or {}
            DUI:GetModule("InfoPanel").db.data.panels["PenUltimateUI:minimap"] = { slot2 = "gold" }
            infoNs(DUI).Broker.ApplyPanel(p)
        end },
        { "the player changes a held path", function(DUI)
            DUI:Set("InfoPanel", "map.size", 300)
        end },
        { "the map hides", function()
            _G.Minimap:Hide()
        end },
    }
    local still = {}
    for _, c in ipairs(cases) do
        local DUI, ns = load()
        local fired, friends, at = friendsWorld(ns)
        stub.secure = true
        stub.EnterCombat()
        T.truthy(ns.Minimap.Frames().keeper:IsShown(), c[1] .. ": fixture, laid for the fight")
        T.truthy(clickFires(ns, fired), c[1] .. ": fixture, Friends opens")
        local ok, err = pcall(c[2], DUI, ns, friends, at)
        stub.RunTimers()
        T.truthy(ok, c[1] .. ": nothing refused: " .. tostring(err))
        if clickFires(ns, fired) then still[#still + 1] = c[1] end
        endFriends()
        T.falsy(ns.Minimap.Frames().keeper:IsShown(), c[1] .. ": taken away at the fight's end")
    end
    T.eq(table.concat(still, "; "), "", "the click still fires Friends after")
end)

T.test("minimap round1: a stood-down button hands hover and clicks to the slot under it", function()
    local DUI, ns = load()
    local fired, friends, at = friendsWorld(ns)
    stub.secure = true
    stub.EnterCombat()
    at.l, at.r = at.l + 10.5, at.r + 10.5
    dataStrip(DUI).Layout(true)
    local b = ns.Minimap.Frames().blocker
    T.truthy(b and b:IsShown(), "the stand-down lies over the button")
    local slots = ns.Minimap.Slots()
    local gold = slots[1]
    gold.__over = true
    local entered, clicked = nil, nil
    local enter = gold.enter
    gold.enter = function(s) entered = s end
    local click = gold:GetScript("OnClick")
    gold:SetScript("OnClick", function(s) clicked = s end)
    b:GetScript("OnEnter")(b)
    b:Click("LeftButton")
    T.eq(entered, gold, "the hover is the slot's under the mouse")
    T.eq(clicked, gold, "the click is the slot's under the mouse")
    T.eq(fired.n, 0, "never Friends")
    gold.enter, gold.__over = enter, nil
    gold:SetScript("OnClick", click)
    endFriends()
    T.falsy(b:IsShown(), "gone at the fight's end")
end)

T.test("minimap round1: an unreadable slot edge lays no button and raises nothing", function()
    local _, ns = load()
    local fired, friends = friendsWorld(ns)
    friends.GetLeft = function() return nil end
    stub.secure = true
    local ok, err = pcall(stub.EnterCombat)
    T.truthy(ok, "no error at the fight's start: " .. tostring(err))
    T.falsy(ns.Minimap.Frames().keeper:IsShown(), "no button on an unknown rect")
    T.eq(fired.n, 0)
    endFriends()
end)

T.test("minimap round1: off puts each box shell back as Daylight UI last asked (round map, no box, motion off)", function()
    local DUI, ns = load()
    DUI:Set("general", "motion", false)
    DUI:Set("InfoPanel", "map.shape", "round")
    DUI:Set("InfoPanel", "map.noBox", true)
    stub.RunTimers()
    local parts = DUI.API.Parts(DUI.API.GetMoverFrame("infopanel"))
    local was = parts.body:IsShown()
    T.falsy(was, "fixture: no square box round a round map")
    switch(ns, true)
    T.falsy(parts.body:IsShown(), "hidden while on")
    switch(ns, false)
    T.eq(parts.body:IsShown(), was, "the body back hidden, not shown at alpha 0")
end)

T.test("minimap round1: Daylight UI's map turned off gives every hold back at once; on takes them again", function()
    local DUI, ns = load()
    switch(ns, true)
    T.eq(ours(DUI), 3)
    DUI:Set("InfoPanel", "map.enabled", false)
    T.eq(ours(DUI), 0, "released at once, no reload or Apply")
    T.eq(DUI.API.GetSetting("InfoPanel", "map.size"), 226)
    T.eq(ns.Minimap.State(), "unavailable")
    T.falsy(ns.Minimap.Frames().strip:IsShown())
    T.eq(ns.mod.db.minimap.enabled, true, "the switch stays the player's")
    DUI:Set("InfoPanel", "map.enabled", true)
    stub.RunTimers()
    T.eq(ns.Minimap.State(), "on")
    T.eq(ours(DUI), 3)
end)

T.test("minimap round1: with Daylight UI's meter docked under the map, the strip hangs under the meter", function()
    local DUI, ns = load()
    ns.mod.db.meter.enabled = false
    if ns.Meter and ns.Meter.Apply then ns.Meter.Apply() end
    DUI:Set("InfoPanel", "map.meterSide", "below")
    DUI:Set("InfoPanel", "meter.enabled", true)
    stub.RunTimers()
    local P = infoNs(DUI).Panel
    T.eq(P.Dock(), "below", "fixture: the meter docks below the map")
    switch(ns, true)
    local strip = ns.Minimap.Frames().strip
    T.eq(strip.__points[1][2], P.meterArea, "under the meter's area")
    T.eq(strip.__points[1][3], "BOTTOMLEFT")
    T.eq(strip.__points[2][2], P.meterArea)
    T.truthy(math.abs(strip.__points[1][5] + ns.DEFAULTS.minimap.gap * ns.Geometry.Px(strip, 1)) < 1e-6, "at the gap")

    -- The meter moved to the side: back under the map at the next layout.

    DUI:Set("InfoPanel", "map.meterSide", "right")
    stub.RunTimers()
    T.eq(strip.__points[1][2], _G.Minimap, "under the map again")
end)

T.test("minimap round1: a new text size measures the slots at once", function()
    local _, ns = load()
    switch(ns, true)

    -- The fake game lays nothing out: the strip gets its width as a layout gives it, and the
    -- client runs its size script.

    local strip = ns.Minimap.Frames().strip
    strip:SetWidth(300)
    strip:GetScript("OnSizeChanged")(strip, 300, strip:GetHeight())
    T.truthy(ns.Minimap.Slots()[1].mSize, "fixture: measured once")
    ns.mod.db.minimap.textSize = 22
    ns.Minimap.Apply()
    for _, s in ipairs(ns.Minimap.Slots()) do
        local _, size = s.text:GetFont()
        T.eq(s.mSize, size, s.key .. " measured at its new size")
    end
end)
