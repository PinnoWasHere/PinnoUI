local stub = require("stub")
local C = require("chat_art_world")

-- Daylight UI's whispers beside PenUltimate UI's chat: the tiles, the conversation, a new line's preview and the words to click in them wear the
-- look, and a new whisper keeps its color.

local function world()
    local DUI, ns, CH = C.World()
    ns.Daylight.SetOwn("windows.enabled", true)
    for _ = 1, 4 do stub.RunTimers() end
    local c = CH.Talk.Start("Sephtis")
    CH.Talk.Add(c, "wanna kill the elite?", false)
    CH.Tiles.Refresh()
    CH.Convo.Open(c.key)
    for _ = 1, 4 do stub.RunTimers() end
    return DUI, ns, CH, c
end

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("whispers: the tile, the conversation and the preview wear the look, inside the edge they are cut at", function()
    local DUI, ns, CH, c = world()
    local S = DUI.Style
    local tile, card = S.GetShell(CH.Tiles.Tiles()[1]), S.GetShell(_G.DaylightUIChatTalk)
    T.truthy(ns.Shells.On(tile), "the tile")
    T.truthy(ns.Shells.On(card), "the conversation")
    for name, s in pairs({ tile = tile, card = card }) do
        local e = ns.Shells.Box(s)
        local _, _, _, x = e.left:GetPoint(1)
        T.truthy(x > -0.03 * ns.Geometry.Px(s, 1), name .. ": its border is inside the edge, but for the hair (Render.lua, HAIR)")
    end
    CH.Convo.Close()
    for _ = 1, 4 do stub.RunTimers() end
    CH.Tiles.Preview(c)
    for _ = 1, 4 do stub.RunTimers() end
    local preview
    for _, f in ipairs({ CH.Chat.Holder():GetChildren() }) do
        local s = S.GetShell(f)
        if s and s.opts.window and f:GetObjectType() == "Button" then preview = s end
    end
    T.truthy(preview and ns.Shells.On(preview), "the preview")
    T.falsy(ns.Shells.On(S.GetShell(CH.Chat.Panel())), "the chat's own box stays PenUltimate UI's chat's")
    ns.Daylight.SetOwn("windows.otherOn", false)
    for _ = 1, 4 do stub.RunTimers() end
    T.falsy(ns.Shells.On(tile) or ns.Shells.On(card), "off gives them back")
    noErrors()
end)

T.test("whispers: a word to click is as easy to read as the controls' text, takes the hover color, and goes back", function()
    local DUI, ns, CH = world()
    local link = CH.Convo.Thread().links.all
    local function ink() local r, g, b = link.text:GetTextColor() return ("%.2f %.2f %.2f"):format(r, g, b) end
    local function of(c) return ("%.2f %.2f %.2f"):format(c[1], c[2], c[3]) end
    local v = ns.Windows.Values()
    T.eq(ink(), of(v.controlText.color), "at rest")
    DUI.Motion.On = function() return false end
    link:GetScript("OnEnter")(link)
    for _ = 1, 4 do stub.RunTimers() end
    T.truthy(ink() ~= of(v.controlText.color), "under the pointer")
    link:GetScript("OnLeave")(link)
    for _ = 1, 4 do stub.RunTimers() end
    T.eq(ink(), of(v.controlText.color), "at rest again")
    ns.Daylight.SetOwn("windows.controlTextColor", { 0.2, 0.9, 0.3 })
    for _ = 1, 4 do stub.RunTimers() end
    T.eq(ink(), "0.20 0.90 0.30", "follows its setting")
    ns.Daylight.SetOwn("windows.otherOn", false)
    for _ = 1, 4 do stub.RunTimers() end
    T.truthy(ink() ~= "0.20 0.90 0.30" and ink() ~= of(v.controlText.color), "Daylight UI's own with the look off")
    noErrors()
end)
