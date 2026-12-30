-- The combat text page's Settings Preview: a still of each stream in the look picked, drawn by the live code (CombatText.lua) on frames of
-- its own with made-up numbers. The live text is not touched.

local _, ns = ...
if not ns.ready then return end

local Geometry, WPv, Text = ns.Geometry, ns.WorkspacePreview, ns.CombatText

local CP = {}
ns.WorkspaceCombatTextPreview = CP

-- The preview's size and where each stream starts from its bottom left, px at the drawn size. show: its lines, oldest first, with their ages
-- in s: { kind, words, critical, age }.
local BOX = { 640, 190 }
local STREAMS = {
    foe = { 100, { { "miss", "Parry", false, 0.9 }, { "hit", "1,386", true, 0.7 }, { "hit", "412", false, 0.5 } } },
    hurt = { 215, { { "miss", "Dodge", false, 0.9 }, { "hurt", "-1,120", true, 0.7 }, { "hurt", "-298", false, 0.5 } } },
    heal = { 415, { { "heal", "+1,918", true, 0.7 }, { "heal", "+240", false, 0.5 } } },
}

-- The text has no scale of its own.
local stage = WPv.NewStage({}, true)
local view
local streams = {}

-- What the preview is drawn with, or nil before its first draw.
function CP.View() return view end

local function lay()
    local frame = stage.frame
    if not view then
        local host = CreateFrame("Frame", nil, frame)
        host:SetPoint("TOPLEFT", frame, "TOPLEFT")
        view = Text.New(host)
        view.still = true
        for id in pairs(STREAMS) do streams[id] = view:Stream(id, CreateFrame("Frame", nil, host)) end
    end
    local host, k = view.host, Text.Share()
    local w, h = math.ceil(BOX[1] * k), math.ceil(BOX[2] * k)
    host:SetSize(Geometry.Px(host, w), Geometry.Px(host, h))
    for id, d in pairs(STREAMS) do
        local s, ages = streams[id], {}
        local px = Geometry.Px(s.frame, 1)
        s.frame:SetSize(px, px)
        s.frame:ClearAllPoints()
        s.frame:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", d[1] * k * px, 0)
        view:Clear(s)
        for i, line in ipairs(d[2]) do
            view:Say(s, line[1], line[3], true, "%s", line[2])
            ages[i] = line[4] * Text.Get("time") / 1.35
        end
        view:Pose(s, ages)
    end
    return w, h
end

function CP.Draw(frame) stage.Draw(frame, lay) end
