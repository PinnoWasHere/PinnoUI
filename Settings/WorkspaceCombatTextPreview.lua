-- The combat text page's Settings Preview: every kind of line over and over, drawn by the live code (CombatText.lua) on frames of its own with
-- made-up numbers. The live text is not touched. It plays only while it shows, and a changed setting redraws what is up at once.

local _, ns = ...
if not ns.ready then return end

local Geometry, WPv, Text, Render, Messages, Style = ns.Geometry, ns.WorkspacePreview, ns.CombatText, ns.Render, ns.ShortMessages, ns.Style
local ARC = Style.COMBAT_TEXT.arc

local CP = {}
ns.WorkspaceCombatTextPreview = CP

-- The preview's size, and where the middle of each stream stands from its bottom left, px at the drawn size. What stands around the character
-- starts at FOOT, over the names.
local BOX, FOOT = { 800, 222 }, 26
local STREAMS = { foe = 114, hit = 370, hurt = 285, heal = 455 }

-- What stands under the numbers: { x, words }.
local PLATE, YOU = { 114, "Your target's nameplate" }, { 370, "Your character" }

-- The short messages: { how, words, where their middle is }, size px high.
local NOTES = { size = 27, { "note", "Maelstrom Ready!", 706, 80 }, { "warn", "Low Health", 706, 124 } }

-- The text has no scale of its own.
local stage = WPv.NewStage({}, true)
local view, clock
local streams, notes, names = {}, {}, {}
local now = 0                       -- s played

function CP.Notes() return notes end

-- What the preview is drawn with, or nil before its first draw.
function CP.View() return view end

-- Calls fn(stream, report, its age in s) for each report that came after from, up to now.
local function since(from, fn)
    local every = Text.EVERY
    for n = math.max(0, math.floor(from / every)), math.floor(now / every) do
        for _, e in ipairs(Text.SHOW) do
            local at, id = n * every + e[1], Text.Where(e)
            if id and at > from and at <= now then fn(streams[id], e, now - at) end
        end
    end
end

local function play(_, dt)
    local from = now
    now = now + dt
    since(from, function(s, e) view:Play(s, e) end)
end

local function build(frame)
    local host = CreateFrame("Frame", nil, frame)
    host:SetPoint("TOPLEFT", frame, "TOPLEFT")
    host:SetClipsChildren(true)
    view = Text.New(host)
    for id in pairs(STREAMS) do streams[id] = view:Stream(id, CreateFrame("Frame", nil, host)) end
    for i = 1, 2 do names[i] = Render.Text(host, "GameFontHighlightSmall", Style.SHELL.muted) end
    clock = CreateFrame("Frame", nil, host)
    clock:SetScript("OnUpdate", play)
end

local function lay()
    if not view then build(stage.frame) end
    local host, k = view.host, Geometry.ScreenPx(1000) / 1000
    local px, size = Geometry.Px(host, 1), Text.Get("size")
    local w, h = math.ceil(BOX[1] * k), math.ceil(BOX[2] * k)
    host:SetSize(w * px, h * px)

    for id, x in pairs(STREAMS) do
        local f = streams[id].frame
        local up = id == "foe" and math.min(Text.Get("over"), BOX[2] - 2 * FOOT) or streams[id].side and ARC.high * size / 2 or 0
        f:SetSize(px, px)
        f:ClearAllPoints()
        f:SetPoint("CENTER", host, "BOTTOMLEFT", x * k * px, (FOOT + up) * k * px)
        view:Clear(streams[id])
    end

    -- What would be up now, as it is set now.

    local ages, most = {}, Text.Get("time") * Style.COMBAT_TEXT.move.late
    now = math.max(now, most)
    since(now - most, function(s, e, age)
        local before = #s.lines
        view:Play(s, e)
        ages[s] = ages[s] or {}
        if #s.lines > before then table.insert(ages[s], age) end
    end)
    for s, list in pairs(ages) do view:Pose(s, list) end

    for i, d in ipairs({ PLATE, YOU }) do
        names[i]:SetText(d[2])
        names[i]:ClearAllPoints()
        names[i]:SetPoint("BOTTOM", host, "BOTTOMLEFT", d[1] * k * px, 4 * k * px)
    end
    ns.Passage.Frame(names[1], Text.Where({ 0, "foe" }) == "foe")

    for i, d in ipairs(NOTES) do
        local fs = notes[i] or Render.Text(host)
        notes[i] = fs
        Messages.Letters(fs, NOTES.size * k * Geometry.Px(fs, 1))
        Render.TextColor(fs, Messages.Color(d[1]))
        fs:SetText(d[2])
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", host, "BOTTOMLEFT", d[3] * k * px, d[4] * k * px)
        ns.Passage.Frame(fs, Text.Get("notes"))
    end
    return w, h
end

function CP.Draw(frame) stage.Draw(frame, lay) end
