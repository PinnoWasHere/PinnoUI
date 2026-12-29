local stub = require("stub")
local Clip = require("chat_clip")
local R = require("reach")
require("former_look").Use()

-- Nothing Daylight UI's chat does or shows is lost under PinnoUI's (docs/tasks/lane-final-chat.yaml): the drag by the
-- tab row, the click on the open tab, a tab dropped on the other panel, the second panel's window and Copy icon, the
-- "Newest" pill and the speech bubbles. Every case runs on Daylight UI's own chat module.

-- PinnoUI's chat on Daylight UI's real chat. second: a tab on the second panel.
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
    DUI:Set("PinnoUI", "chat.enabled", true)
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
    DUI:Set("PinnoUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    T.falsy(side.frame:IsShown(), "off: gone")
    R.noErrors()
end)

T.test("second chat panel: the Copy icon is PinnoUI's and opens that panel's lines", function()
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

T.test("chat pill: Newest wears the chip of the windows' look on both panels while PinnoUI draws the chat", function()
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

-- == Speech bubbles ==

local function bubble(CH, text)
    local outer = CreateFrame("Frame", nil, UIParent)
    local art = CreateFrame("Frame", nil, outer)
    art.String = art:CreateFontString()
    art.String:SetFont("GameFont", 12, "")
    art.String:SetText(text)
    art.String:SetTextColor(1, 1, 0.5)
    stub.SetBubbles({ outer })
    CH.Bubbles.DressAll()
    stub.RunTimers()
    return CH.Bubbles.OverlayOf(outer)
end

-- A corner of texture t in physical px from shell s's top left, x right and y down: 1 upper left, 2 lower left, 3 upper right, 4 lower right.
local function corner(ns, s, t, i)
    local u = ns.Geometry.Px(s, 1)
    local tl, br = { t:GetPoint(1) }, { t:GetPoint(2) }
    T.eq(tl[2], s, "hangs on the bubble")
    T.eq(br[2], s)
    local move = (rawget(t, "__vertexOffsets") or {})[i] or { 0, 0 }
    return ((i <= 2 and tl[4] or br[4]) + move[1]) / u, (-(i % 2 == 1 and tl[5] or br[5]) - move[2]) / u
end

local function near(ns, s, t, i, x, y, what)
    local gx, gy = corner(ns, s, t, i)
    T.near(gx, x, 0.02, what .. ", across")
    T.near(gy, y, 0.02, what .. ", down")
end

-- PinnoUI's bubble on stand-in f, every piece in one color, and none of Daylight UI's line and tail.
local function outline(ns, DUI, f, color, what)
    local s = DUI.Style.GetShell(f)
    local o = ns.Shells.Bubble(s)
    T.truthy(o, what .. ": PinnoUI's outline")
    T.falsy(f.band:IsShown() or f.tail:IsShown(), what .. ": no accent line, and not Daylight UI's tail")
    T.falsy(ns.Shells.Box(s).top:IsShown() or ns.Shells.Box(s).back:IsShown(), what .. ": no box under it")
    for _, set in ipairs({ o.line, o.soft, o.ends }) do
        for k, t in pairs(set) do R.near(R.vc(t), color, what .. ": " .. k) end
    end
    for k, t in pairs(o.fill) do R.near(R.vc(t), ns.Windows.Values().body.color, what .. ": the fill's " .. k) end
    return o, s
end

T.test("speech bubble: one outline in the border's color, whenever the look goes on; off gives Daylight UI's back", function()
    for _, first in ipairs({ "look", "bubble" }) do
        local ns, CH, DUI = load()
        if first == "look" then R.set(ns, "enabled", true) end
        local f = bubble(CH, "Hello")
        if first == "bubble" then R.set(ns, "enabled", true) end
        outline(ns, DUI, f, R.classColor(ns), first)
        CH.Bubbles.Refresh()
        outline(ns, DUI, f, R.classColor(ns), first .. ", laid out again")
        R.set(ns, "bodyColor", { 0.1, 0.2, 0.3 })
        outline(ns, DUI, f, R.classColor(ns), first .. ", another background")
        local o = ns.Shells.Bubble(DUI.Style.GetShell(f))
        R.set(ns, "enabled", false)
        T.truthy(f.band:IsShown() and f.tail:IsShown(), first .. ": off, its line and tail are back")
        T.falsy(o.line.top:IsShown() or o.fill.body:IsShown() or o.ends.slope:IsShown(), first .. ": and PinnoUI's away")
        R.noErrors()
    end
end)

T.test("speech bubble: PinnoUI draws it on a Daylight UI version it was not written for", function()
    local ns, CH, DUI = load()
    DUI.VERSION = "99.1"
    T.falsy(ns.Daylight.Fit.TESTED["99.1"])
    R.set(ns, "enabled", true)
    outline(ns, DUI, bubble(CH, "Hello"), R.classColor(ns), "a newer version")
    R.noErrors()
end)

T.test("speech bubble: the outline runs round box and tail with no gap, and none of it lies between them", function()
    for _, size in ipairs({ 1, 1.25, 2, 3 }) do
        for _, cut in ipairs({ true, false }) do
            for _, text in ipairs({ "a", "asdf", "Hello there, traveler. It is a fine day.", ("many words "):rep(30) }) do
                local ns, CH, DUI = load()
                R.set(ns, "enabled", true)
                R.set(ns, "borderSize", size)
                DUI:Set("Chat", "bubbleCut", cut)
                local f = bubble(CH, text)
                local what = ("%s px, cut %s, %s"):format(size, tostring(cut), text:sub(1, 12))
                local o, s = outline(ns, DUI, f, R.classColor(ns), what)
                local u = ns.Geometry.Px(f, 1)
                local w, h = math.floor(f:GetWidth() / u + 0.5), math.floor((f:GetHeight() - DUI.Pixel.Snap(f, DUI:Get("Chat", "bubbleBand"))) / u + 0.5)
                local line, slope = o.line, o.ends.slope

                -- The words sit in the middle of the dark part.

                local _, _, _, _, y = f.text:GetPoint(1)
                T.near(f:GetHeight() / 2 - y, h * u / 2, 0.51 * u, what .. ": the words' middle")

                -- Where the tail starts and ends.

                local tip = corner(ns, s, line.stem, 1)
                local _, foot = corner(ns, s, line.stem, 2)
                local tail = foot - h
                T.truthy(tail > 5, what .. ": a tail")
                near(ns, s, o.fill.tail, 1, tip, h, what .. ": its fill starts at the box's")
                near(ns, s, cut and o.fill.foot or o.fill.body, 2, 0, h, what .. ": which reaches the bottom")

                -- The bottom stops at the tail on the left and goes on where its slope comes up.

                if line.low:IsShown() then near(ns, s, line.low, 4, tip, h, what .. ": the bottom, left of the tail") end
                local n = math.ceil(size)

                -- The line's image has a px to spare on each side of its n.

                local lx, ly = corner(ns, s, slope, 2)
                local ox, oy = corner(ns, s, slope, 4)
                T.near(((oy - ly) + (ox - lx)) / math.sqrt(2), (n + 2) * size / n, 0.02, what .. ": the slope is as thick as the sides")
                if line.under:IsShown() then
                    local x = corner(ns, s, line.under, 1)
                    T.truthy(x <= tip + tail and x > tip + size, what .. ": the bottom, right of the tail")
                else
                    T.near(tip + tail, w - (cut and corner(ns, s, o.fill.foot, 3) - corner(ns, s, o.fill.foot, 4) or 0), 1.5 * size,
                        what .. ": the slope runs on into the cut corner")
                end

                -- The cut corner is the slope's own line: the same thickness and angle.

                T.eq(o.ends.corner:IsShown(), cut, what .. ": the cut corner")
                if cut then
                    local ax, ay = corner(ns, s, o.ends.corner, 2)
                    local bx, by = corner(ns, s, o.ends.corner, 4)
                    T.near((by - ay + bx - ax) / math.sqrt(2), (n + 2) * size / n, 0.02, what .. ": as thick")
                    local rx, ry = corner(ns, s, line.right, 4)
                    T.near(rx, w, 0.02, what)
                    T.truthy(h - ry > 0 and h - ry <= tail, what .. ": no bigger than the tail")
                end
                R.noErrors()
            end
        end
    end
end)

T.test("speech bubble: one too small for tail and cut corner keeps its corner, and the tail ends there", function()
    local ns, CH, DUI = load()
    R.set(ns, "enabled", true)
    local f = bubble(CH, "a")
    local u = ns.Geometry.Px(f, 1)
    f:SetSize(22 * u, 35 * u)
    R.set(ns, "bodyColor", { 0.1, 0.2, 0.3 })
    local o, s = outline(ns, DUI, f, R.classColor(ns), "small")
    T.falsy(o.ends.corner:IsShown() or o.fill.foot:IsShown(), "no cut corner")
    T.falsy(o.line.under:IsShown(), "no bottom right of the tail")
    local x = corner(ns, s, o.ends.slope, 3)
    T.near(x, 22, 0.02, "the slope ends on the right side")
    R.noErrors()
end)

T.test("speech bubble: with no border it is its fill alone, and its opacity is Daylight UI's setting", function()
    local ns, CH, DUI = load()
    R.set(ns, "enabled", true)
    DUI:Set("Chat", "bubbleAlpha", 0.5)
    local f = bubble(CH, "Hello")
    local o = outline(ns, DUI, f, R.classColor(ns), "half")
    T.near(R.vc(o.fill.body)[4], 0.5, 1e-6)
    T.near(R.vc(o.fill.tail)[4], 0.5, 1e-6)
    R.set(ns, "borderSize", 0)
    for _, set in ipairs({ o.line, o.soft, o.ends }) do
        for k, t in pairs(set) do T.falsy(t:IsShown(), "no border: " .. k) end
    end
    T.truthy(o.fill.body:IsShown() and o.fill.tail:IsShown())
    R.noErrors()
end)

T.test("speech bubble: a size that cannot be read once it hangs on the game's bubble changes nothing", function()
    local ns, CH, DUI = load()
    R.set(ns, "enabled", true)
    local f = bubble(CH, "Hello")
    local o, s = outline(ns, DUI, f, R.classColor(ns), "at first")
    local w = corner(ns, s, o.line.right, 4)
    f.GetWidth = function() return nil end
    f.GetHeight = f.GetWidth
    f.GetSize = f.GetWidth
    CH.Bubbles.Refresh()
    T.eq(corner(ns, s, o.line.right, 4), w)
    R.noErrors()
end)

T.test("speech bubble: with the line's color on the speaker's class, the whole outline has it, with no accent line too", function()
    for _, band in ipairs({ 4, 0 }) do
        local ns, CH, DUI = load()
        R.set(ns, "enabled", true)
        DUI:Set("Chat", "bubbleColor", "class")
        DUI:Set("Chat", "bubbleBand", band)
        _G.GetPlayerInfoByGUID = function() return "Priest", "PRIEST" end
        CH.Bubbles.Heard("I heal", "Player-1")
        outline(ns, DUI, bubble(CH, "I heal"), ns.Style.ClassColor("PRIEST"), "a priest's")
        outline(ns, DUI, bubble(CH, "Who am I?"), R.classColor(ns), "an unknown speaker's")
        R.noErrors()
    end
end)
