local stub = require("stub")
local Clip = require("chat_clip")
local R = require("reach")
require("former_look").Use()

-- Nothing Daylight UI's chat does or shows is lost under PenUltimate UI's (docs/tasks/lane-final-chat.yaml): the drag by the
-- tab row, the click on the open tab, a tab dropped on the other panel, the second panel's window and Copy icon, the
-- "Newest" pill. Every case runs on Daylight UI's own chat module.

-- PenUltimate UI's chat on Daylight UI's real chat. second: a tab on the second panel.
local function load(second)
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
    end })
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    _G.EventRegistry = { RegisterCallback = function() end, UnregisterCallback = function() end }
    _G.IsMouseButtonDown = function() return false end
    _G.IsShiftKeyDown = function() return false end
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    if second then
        ns.API.AddChatTab(false, true)
        ns.API.SelectChatTab(1)
        stub.RunTimers()
    end
    local area = ns.ChatPanel.Instance().area
    ns.Daylight.Chat.Lines():SetSize(400, 180)
    area:SetSize(400, 180)
    Clip.Lay(ns)
    Clip.LaySide(ns)
    Clip.Measure(ns.ChatPanel.Panel().frame)
    ns.ChatPanel.Layout()
    stub.RunTimers()
    return ns, DUI:GetModule("Chat").ns, DUI
end

-- Two frames of the client's clock.
local function frames()
    for _ = 1, 2 do
        for _, f in ipairs(stub.frames) do
            if f:GetScript("OnUpdate") and f:IsVisible() then stub.RunOnUpdate(f, 1 / 60) end
        end
        stub.RunTimers()
    end
end

local function run(f, script, ...) return f:GetScript(script)(f, ...) end

-- Drags f by its own scripts with the left button held, then lets go. moved(): asked while held.
local function drag(ns, f, moved)
    _G.IsMouseButtonDown = function() return true end
    run(f, "OnDragStart", "LeftButton")
    frames()
    local got = moved()
    _G.IsMouseButtonDown = function() return false end
    if f:GetScript("OnDragStop") then run(f, "OnDragStop", "LeftButton") end
    return got
end

-- What each panel's holder does during a drag of f, and the places Daylight UI saves.
local function moves(ns, CH, DUI, side, f)
    local P = side and CH.Box.side or CH.Box.main
    local saved, save = {}, DUI.Movers.Save
    DUI.Movers.Save = function(key, ...) saved[#saved + 1] = key return save(key, ...) end
    local held = drag(ns, f, function() return P.holder.__moving == true end)
    frames()
    DUI.Movers.Save = save
    T.falsy(P.holder.__moving, "let go")
    return held, table.concat(saved, ",")
end

local function ground(ns, side)
    for _, f in ipairs({ ns.Daylight.Chat.Strip(side):GetChildren() }) do
        if f:GetScript("OnDragStart") and f:IsShown() and f:IsMouseEnabled() then return f end
    end
end

T.test("chat drag: the + and the empty part of the row move the unlocked chat, saved as Daylight UI saves it", function()
    for _, side in ipairs({ false, true }) do
        local ns, CH, DUI = load(side)
        local key = side and "chat.side" or "chat"
        for name, f in pairs({ ["the +"] = ns.ChatTabs.Strip(side).plus, ["the empty part"] = ground(ns, side) }) do
            local held, saved = moves(ns, CH, DUI, side, f)
            T.truthy(held, name .. " moves " .. key)
            T.eq(saved, key, name .. ": its place is saved")
        end
    end
end)

T.test("chat drag: a tab with Shift held moves the chat, a tab alone does not; locked and in a fight nothing moves", function()
    local ns, CH, DUI = load()
    local b = ns.ChatTabs.Strip(false).tabs.buttons[1]
    T.falsy((moves(ns, CH, DUI, false, b)), "a tab alone is reordered")
    _G.IsShiftKeyDown = function() return true end
    T.truthy((moves(ns, CH, DUI, false, b)), "with Shift")
    DUI:Set("Chat", "locked", true)
    T.falsy((moves(ns, CH, DUI, false, b)), "locked")
    DUI:Set("Chat", "locked", false)
    stub.combat = true
    T.falsy((moves(ns, CH, DUI, false, b)), "in a fight")
    stub.combat = false
end)

T.test("chat drag: the corner panel's only tab moves the chat", function()
    local ns, CH, DUI = load()
    while #ns.API.ChatTabs() > 1 do ns.API.RemoveChatTab(#ns.API.ChatTabs()) end
    stub.RunTimers()
    ns.ChatPanel.Layout()
    local d = ns.ChatTabs.Strip(false)
    T.eq(#d.tabs.buttons, 1)
    T.truthy((moves(ns, CH, DUI, false, d.tabs.buttons[1])))
end)

T.test("chat drag: the tabs stay as they are while the chat moves, and the release clicks nothing", function()
    local ns = load()
    local d = ns.ChatTabs.Strip(false)
    local opened = 0
    local menu = ns.Controls.Menu
    ns.Controls.Menu = function() opened = opened + 1 return {} end
    drag(ns, d.plus, function()
        ns.API.RenameChatTab(1, "Another name")
        stub.RunTimers()
        ns.ChatPanel.Follow()
        T.truthy(d.plus:IsShown() and ns.ChatTabs.Strip(false) == d, "not drawn again under the pointer")
        run(d.plus, "OnClick", "LeftButton")
    end)
    T.eq(opened, 0, "the click of the release opens no menu")
    frames()
    ns.ChatPanel.Follow()
    T.eq(stub.Text(ns.ChatTabs.Strip(false).tabs.buttons[1].text), "Another name", "drawn again once let go")
    local now = GetTime
    _G.GetTime = function() return now() + 1 end
    local plus = ns.ChatTabs.Strip(false).plus
    run(plus, "OnClick", "LeftButton")
    _G.GetTime = now
    T.eq(opened, 1, "a click of its own opens it")
    ns.Controls.Menu = menu
end)

T.test("chat tabs: a click on the open tab points typing back at its channel", function()
    local ns, CH = load()
    local tabs = CH.Box.Tabs()
    tabs[1].talk = { type = "GUILD" }
    local eb = _G.ChatFrame1EditBox
    eb:SetAttribute("chatType", "WHISPER")
    eb:SetAttribute("stickyType", "WHISPER")
    local d = ns.ChatTabs.Strip(false)
    T.eq(d.tabs.active, 1)
    run(d.tabs.buttons[1], "OnClick", "LeftButton")
    T.eq(eb:GetAttribute("chatType"), "GUILD")
end)

T.test("chat tabs: a tab dropped on the other panel moves there, and back", function()
    local ns, CH = load(true)
    local function sides()
        local out = {}
        for _, t in ipairs(ns.API.ChatTabs()) do out[#out + 1] = t.side and "side" or "main" end
        return table.concat(out, ",")
    end
    local before = sides()
    CH.Box.side.holder.IsMouseOver = function() return true end
    run(ns.ChatTabs.Strip(false).tabs.buttons[2], "OnDragStart", "LeftButton")
    run(ns.ChatTabs.Strip(false).tabs.buttons[2], "OnDragStop", "LeftButton")
    T.eq(sides(), before, "not inside the drag's own script")
    stub.RunTimers()
    T.eq((select(2, sides():gsub("side", ""))), 2, "on the second panel: " .. sides())
    CH.Box.side.holder.IsMouseOver = function() return false end
    CH.Box.main.holder.IsMouseOver = function() return true end
    ns.ChatPanel.Layout()
    local b = ns.ChatTabs.Strip(true).tabs.buttons[1]
    run(b, "OnDragStart", "LeftButton")
    run(b, "OnDragStop", "LeftButton")
    stub.RunTimers()
    T.eq((select(2, sides():gsub("side", ""))), 1, "and back: " .. sides())
end)

T.test("second chat panel: the main panel's window, from the same settings, on Daylight UI's own frame; gone when off", function()
    local ns, CH, DUI = load(true)
    local main, side = ns.ChatPanel.Panel(false), ns.ChatPanel.Panel(true)
    T.truthy(side and side.frame:IsVisible(), "a window")
    T.eq(side.frame:GetParent(), CH.Box.side.panel, "it fades, scales and moves with the panel")
    T.truthy(side.rail.rail:IsShown() and side.rail.body:IsShown(), "a rail over a body")
    T.eq(ns.ChatPanel.RailKey(side.values), ns.ChatPanel.RailKey(main.values), "the main panel's values")
    T.eq(side.geo.strip, 0, "with no room for a typing field")
    ns.ChatPanel.Set("window.body.alpha", 0.3)
    T.near(side.values.body.alpha, 0.3, 1e-9, "a setting reaches both")
    T.eq(ns.ChatTabs.Strip(true).tabs.o.style, "rail", "its tabs sit on its rail")
    ns.ChatPanel.Set("look", "tonal")
    T.falsy(side.rail.frame:IsShown(), "Header band: no rail")
    T.eq(ns.ChatTabs.Strip(true).tabs.o.style, "wash")
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    T.falsy(side.frame:IsShown(), "off: gone")
    R.noErrors()
end)

T.test("second chat panel: the Copy icon is PenUltimate UI's and opens that panel's lines", function()
    local ns, CH = load(true)
    local copy = ns.ChatIcons.Pane(true).icons.copy
    T.truthy(copy and copy.frame:IsShown())
    local got
    CH.Copy.Show = function(f) got = f end
    run(copy.frame, "OnClick", "LeftButton")
    T.eq(got, CH.Box.side.frame)
end)

T.test("a window pulled out of the game's dock is out of sight in Daylight UI's own chat too", function()
    local ns, CH = load()
    local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame3", UIParent)
    _G.CHAT_FRAMES[2] = "ChatFrame3"
    CH.Box.Pass()
    T.eq(cf:GetAlpha(), 0, "Daylight UI hides every window of the game's")
    T.eq(ns.ChatPanel.State(), "taken")
end)

T.test("chat pill: Newest wears the chip of the windows' look on both panels while PenUltimate UI draws the chat", function()
    local ns, CH = load(true)
    R.set(ns, "enabled", true)
    T.eq(ns.ChatPanel.State(), "taken")
    for name, chip in pairs({ main = CH.Feel.Parts().pill, side = CH.Box.side.pill.chip }) do
        chip:Show()
        ns.WindowControls.Stale()
        frames()
        T.truthy(ns.WindowControls.On(chip), name .. ": wears the look")
    end
end)
