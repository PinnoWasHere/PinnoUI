-- The chat's typing field (chat contract 4.4; ledger 1.9aj): PenUltimate UI's field art in the
-- strip the chat window keeps below Daylight UI's message area (ChatPanel.Geometry). Dormant it
-- draws nothing, so the strip is the window's own backdrop. On the game's own focus callbacks
-- ChatFrame.OnEditBoxFocusGained and ChatFrame.OnEditBoxFocusLost (the signal Daylight UI uses)
-- the tinted ground and the ink edge fade in and the highlight's line runs round it from the left (Chromatic Horizon), and back. The
-- channel's name stands on a leaning tag in the channel's color, painted on the typing box itself, so
-- nothing comes between the two. The game's typing box sits over the field's slot through Daylight UI's public me.ChatInput; the slot never moves or resizes, and PenUltimate UI
-- never writes, moves or sends from the box: it colors the name and makes room after it (Daylight.Chat.Label).

local _, ns = ...
if not ns.ready then return end

local Construct, Render, Style, Geometry, Layout, Daylight = ns.Construct, ns.Render, ns.Style, ns.Geometry, ns.Layout, ns.Daylight

local ChatField = {}
ns.ChatField = ChatField

ChatField.GAINED = "ChatFrame.OnEditBoxFocusGained"
ChatField.LOST = "ChatFrame.OnEditBoxFocusLost"

-- == Motion ==

-- A field's Chromatic Horizon state: scale k, 0 dormant to 1 active, and whether a box has focus.
function ChatField.Machine() return { k = 0, on = false } end

-- Turns the field toward active (on) or dormant. A turn mid-way starts from the scale drawn now
-- and runs the full 500 ms (Construct.HORIZON). Motion off lands at once, mid-way too. Returns
-- true while the field must be stepped.
function ChatField.Turn(m, on, motionOn)
    if m.on == on and (motionOn or not m.dur) then return m.dur ~= nil end
    m.on = on
    if not motionOn then
        m.k, m.dur = on and 1 or 0, nil
        return false
    end
    m.k0, m.t, m.dur = m.k, 0, Construct.HORIZON.duration
    return true
end

-- Advances the motion by dtMs. Returns true while it still runs.
function ChatField.Step(m, dtMs)
    if not m.dur then return false end
    m.t = m.t + (dtMs or 0)
    m.k = Construct.Horizon(m.t, m.k0, m.on and 1 or 0, m.dur)
    if m.t < m.dur then return true end
    m.dur = nil
    return false
end

-- == The field ==

-- The slot for field geometry g, in px from the window's top left. It spans the field's width
-- less pad at each side, and its height, so the game's box centers its text in it. It never moves with the motion.
function ChatField.SlotAt(g)
    local pad = math.min(g.pad or 0, math.floor(g.w / 4))
    return g.x + pad, g.y, g.w - 2 * pad, g.h
end

-- The art of a field of geometry g in look (ChatPanel.FieldLook) at scale k, as a list for Render.Execute.
function ChatField.Art(g, look, k)
    local list = Style.ChatContext(look.color, look.typing)
    for _, it in ipairs(Construct.ChatField(g.w, g.h, "field", k, { edge = g.edge or 0, edgeAlpha = look.edge, alpha = look.alpha,
        line = Layout.Px(look.size, g.scale or 1), lineAlpha = look.line })) do
        list[#list + 1] = it
    end
    return list
end

-- == The channel's tag ==

-- A tag on frame host, and its paint: over the px from left to right of a field of geometry g, whose top left is host's.
function ChatField.NewTag(host) return Render.Placard(host, "BACKGROUND", 0) end

function ChatField.PaintTag(o, g, left, right, color, alpha)
    local T, s = Style.CHAT_TAG, g.scale or 1
    local h = math.max(1, g.h - 2 * Layout.Px(T.inset, s))
    local lean = h * T.lean
    local out = math.floor(lean + 0.5) + Layout.Px(T.pad, s)
    local w = right - left + 2 * out
    o.box:ClearAllPoints()
    Geometry.At(o.box, o.host, left - out, math.floor((g.h - h) / 2), w, h)
    Render.PlacardPaint(o, w, h, lean, lean, { color = color, alpha = alpha }, T.lines)
    return left - out + w
end

local tags = setmetatable({}, { __mode = "k" })     -- typing box -> its tag
local f                     -- the field's frames, geometry and motion while PenUltimate UI's chat is on
local focused = {}          -- the typing boxes that have focus now
local registered = false

-- Draws the art at the drawn scale. Only the art's widths change; nothing moves.
local function render()
    Render.Execute(f.view, ChatField.Art(f.geo, f.look, f.m.k))
    f.ghost:SetAlpha(f.m.k)
end

local labels = Daylight.Chat.Label

-- Gives the box its name's color and room back, and takes the tag away.
local function untag()
    if not (f and f.named) then return end
    labels.Restore(f.named)
    Render.PlacardAway(tags[f.named])
    f.named, f.tagged = nil, nil
end

-- The tag of a box that closed goes on fading in the field: the box takes its own away at once.
local function fadeTag(on)
    if not on then return Render.PlacardAway(f.shade) end
    if not (f.named and f.at) then return end
    local at, l = f.at, Geometry.ScreenRect(f.holder)
    Render.PlacardAway(tags[f.named])
    if l then ChatField.PaintTag(f.shade, f.geo, at.left - l, at.right - l, at.color, f.look.tag) end
end

-- Lays the tag under the name in the box typed in, and moves the words after it. A name nothing can be read of keeps the game's look.
local function tag()
    local box = next(focused)
    if not box then return end
    if f.named and f.named ~= box then untag() end
    local at = f.look.tag > 0 and labels.Read(box) or nil
    local l = f.holder:IsVisible() and Geometry.ScreenRect(box)
    if not (at and l) then return untag() end
    local c = at.color
    local key = table.concat({ at.left - l, at.right - l, c[1], c[2], c[3], f.look.tag, f.geo.h, f.geo.scale or 1 }, ":")
    if f.tagged ~= key or f.named ~= box then
        f.named, f.tagged, f.at = box, key, at
        tags[box] = tags[box] or ChatField.NewTag(box)
        f.words = l + ChatField.PaintTag(tags[box], f.geo, at.left - l, at.right - l, c, f.look.tag) + Layout.Px(Style.CHAT_TAG.gap, f.geo.scale or 1)
    end
    labels.Write(box, Style.Letters(c, Style.CHAT_TAG.light), f.words, ns.Media.FontFile(Style.TYPE.title.font))
end

local function stop() f.driver:SetScript("OnUpdate", nil) end

local function turn(on)
    if not f then return end
    if ChatField.Turn(f.m, on, Daylight.MotionOn()) then
        f.driver:SetScript("OnUpdate", function(_, elapsed)
            if not ChatField.Step(f.m, (elapsed or 0) * 1000) then stop() end
            render()
            if f.m.k <= 0 then untag() end
        end)
    else
        stop()
        if not on then untag() end
    end
    f.tagger:SetScript("OnUpdate", on and tag or nil)
    fadeTag(not on)
    if on then
        f.tagged = nil
        tag()
    end
    render()
end

-- Focus moving from one box to another loses one and gains the other: the field stays active.
local function gained(_, box)
    if not f then return end
    if box then focused[box] = true end
    turn(true)
end

local function lost(_, box)
    if not f then return end
    if box then focused[box] = nil end
    turn(next(focused) ~= nil)
end

local function listen(on)
    local reg = rawget(_G, "EventRegistry")
    if not (reg and reg.RegisterCallback and reg.UnregisterCallback) or registered == on then return end
    registered = on
    if on then
        reg:RegisterCallback(ChatField.GAINED, gained, ChatField)
        reg:RegisterCallback(ChatField.LOST, lost, ChatField)
    else
        reg:UnregisterCallback(ChatField.GAINED, ChatField)
        reg:UnregisterCallback(ChatField.LOST, ChatField)
    end
end

local function build(parent)
    f = { parent = parent, m = ChatField.Machine() }
    f.slot = CreateFrame("Frame", nil, parent)
    f.slot:EnableMouse(false)
    f.holder = CreateFrame("Frame", nil, parent)
    f.holder:EnableMouse(false)

    -- Shown only by Place, once the field holds the typing box.

    f.holder:Hide()
    f.view = Render.NewView(f.holder, { id = "field" })
    f.ghost = CreateFrame("Frame", nil, f.holder)
    f.ghost:EnableMouse(false)
    f.ghost:SetAllPoints(f.holder)
    f.ghost:SetAlpha(0)
    f.shade = ChatField.NewTag(f.ghost)
    f.driver = CreateFrame("Frame", nil, parent)
    f.tagger = CreateFrame("Frame", nil, parent)
end

-- Places the field on the chat window's frame parent: geo { x, y, w, h, pad } in px from the
-- window's top left, pad the game's box inset at each side; o: look (ChatPanel.FieldLook, read
-- by the caller on each redraw), level (the frame level above the message lines). Takes the game's
-- typing box for the slot the first time. False when Daylight UI gives no typing box (a missing
-- call, or another plugin has it): then nothing is shown. Only the chat's executor calls it.
function ChatField.Apply(parent, geo, o)
    if not f or f.parent ~= parent then
        if f then ChatField.Off() end
        build(parent)
    end
    if not f.input then
        f.input = Daylight.Chat.Input(f.slot)
        if not f.input then
            f.refused = true
            return false
        end
    end
    return ChatField.Place(parent, geo, o)
end

-- Places a field that already has the typing box, as Apply does, with no Daylight UI call: the
-- window's redraw. False when there is no such field.
function ChatField.Place(parent, geo, o)
    if not (f and f.parent == parent and f.input) then return false end
    f.refused, f.geo, f.look = nil, geo, o.look
    f.holder:SetFrameStrata("LOW")
    f.holder:SetFrameLevel(o.level or (parent:GetFrameLevel() + 2))
    f.holder:ClearAllPoints()
    Geometry.At(f.holder, parent, geo.x, geo.y, geo.w, geo.h)
    f.slot:ClearAllPoints()
    local x, y, w, h = ChatField.SlotAt(geo)
    Geometry.At(f.slot, parent, x, y, w, h)
    f.holder:Show()

    -- Over the art's own frame: on one level the client draws by layer, and the lit ground covers the tag.

    f.ghost:SetFrameLevel(f.view.layer:GetFrameLevel() + 1)
    f.tagged = nil
    listen(true)
    render()
    ns.WindowControls.ReplyLook()
    return true
end

-- Hides the field's art at once, with no Daylight UI call; the next Place shows it. The name in a box typed in gets its color back.
function ChatField.Conceal()
    if not f then return end
    f.holder:Hide()
    untag()
end

-- Gives the typing box back to Daylight UI and takes the field away. Only the chat's executor
-- calls it.
function ChatField.Off()
    listen(false)
    wipe(focused)
    if not f then return end
    stop()
    f.tagger:SetScript("OnUpdate", nil)
    untag()
    if f.input then Daylight.Release(f.input) end
    f.input = nil
    f.m = ChatField.Machine()
    f.holder:Hide()
    ns.WindowControls.ReplyLook()
end

-- The look and geometry of the field while it holds the typing box, or nil. The whispers' Reply box is drawn from them.
function ChatField.Look()
    if f and f.input then return f.look, f.geo end
end

-- The field's state, read only.
function ChatField.Report()
    if not f then return { built = false } end
    local n = 0
    for _ in pairs(focused) do n = n + 1 end
    return { built = true, input = f.input ~= nil, refused = f.refused == true, active = f.m.on, scale = f.m.k,
        moving = f.m.dur ~= nil, focused = n, geo = f.geo }
end

function ChatField.Frames() return f end

-- The tag on a typing box, or nil. Read only.
function ChatField.TagOf(box) return tags[box] end
