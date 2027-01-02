-- The Text banners page's Settings Previews (docs/tasks/text-banners.yaml): each banner at rest with made-up words, laid out as Daylight
-- UI lays its own (Daylight.Banners.Sample) and dressed by the live code (Banners.PaintSample). Exact by D17:
-- tests/Parity/test_parity_banners.lua. No live banner is touched.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry = ns.Daylight, ns.Geometry
local DB = Daylight.Banners

local BP = {}
ns.WorkspaceBannersPreview = BP

-- Each sample's height in Daylight UI's units, for the world to be tall enough before it is drawn.
local TALL = { level = 290, zone = 150, quest = 130, pull = 230, boss = 260, rep = 70, death = 90, flight = 95, cc = 90, head = 170 }

-- The banners whose look a file of its own draws.
local APART = { head = ns.HeadLook, timeline = ns.TimelineLook, boss = ns.BossDown }

local views = {}

-- The parts banner id's preview drew last, or nil.
function BP.Last(id) return views[id] and views[id].parts end

local function scaleOf(id)
    if id == "cc" then return DB.AlertScale() end
    if id == "head" then return 1 end
    if id == "boss" then return ns.Layout.MoverScale(ns.BossDown.KEY) end
    local k = Daylight.Mover.Scale(DB.MOVER[id])
    if id ~= "quest" then return k end
    local own = Daylight.Setting("Quests", "progressScale")
    return type(own) == "number" and k * own or k
end

-- Daylight UI's own switch of a banner, for the ones that have it.
local SWITCH = { level = { "QoL", "levelUp" }, rep = { "QoL", "repBanner" }, death = { "QoL", "lastLight" }, pull = { "UnitFrames", "pull.enabled" },
    quest = { "Quests", "progress" }, flight = { "QoL", "flightWelcome" }, timeline = { "general", "bossTimeline.enabled" } }

-- Whether banner id shows in the game with PenUltimate UI's look.
local function shows(id)
    if id == "head" and Daylight.Setting("QoL", "hideTalkingHead") == true then return false end
    local s = SWITCH[id]
    return ns.Banners.Get(id .. "On") and not (s and Daylight.Setting(s[1], s[2]) == false)
end

local function lay(id)
    local v = views[id]
    if not v.root then
        v.root = CreateFrame("Frame", nil, v.stage.frame)
        v.root:SetPoint("TOPLEFT", v.stage.frame, "TOPLEFT")
        v.root:SetSize(1, 1)
    end
    v.root:SetScale(scaleOf(id))
    v.parts = v.parts or (APART[id] or DB).Sample(id, v.root)
    if not v.parts then return false end
    local paint = (APART[id] or ns.Banners).PaintSample
    for _, p in ipairs(v.parts) do paint(p) end
    v.root:SetAlpha(shows(id) and 1 or ns.Workspace.OFF.alpha)

    -- All of it hangs round root's corner. The body is what it draws, moved into the stage's (screen px, y up).

    local frame = v.stage.frame
    local l, r, t, b = Geometry.Drawn(v.root)
    local x, _, y = Geometry.ScreenRect(v.root)
    if not (l and x) then return 1, 1 end
    l, t = math.floor(l), math.ceil(t)
    v.root:SetPoint("TOPLEFT", frame, "TOPLEFT", Geometry.Px(frame, math.floor(x + 0.5) - l), -Geometry.Px(frame, t - math.floor(y + 0.5)))
    return math.ceil(r) - l, t - math.floor(b)
end

-- What a click on each part of banner id's preview opens (WorkspaceReveal.lua). words: the place of its texts, nil for its own section's.
function BP.Parts(id, words)
    local part = ns.WorkspaceReveal.Part
    local function each(region)
        return function(add)
            for _, p in ipairs(BP.Last(id) or {}) do region(add, p) end
        end
    end
    local out = {
        part(words and words[1] or "banners", words and words[2] or id, words and words[3] or "Words", each(function(add, p)
            for _, fs in pairs(p.texts or {}) do add(fs) end
            add(p.text)
        end)),
        part("banners", id, "Card and colors", each(function(add, p)
            for _, s in pairs(p.shapes or {}) do add(s.frame) end
            add(p.panel or not p.texts and p.frame or nil)
        end)),
    }
    if id == "cc" then out[3] = part("banners", id, "Size", each(function(add, p) add(p.alert and p.alert.art) end)) end
    return out
end

-- The draw and height functions of banner id's preview.
function BP.Of(id)
    views[id] = views[id] or { stage = ns.WorkspacePreview.NewStage({ id == "boss" and ns.Layout.MoverKey(ns.BossDown.KEY) or DB.MOVER[id] }, true) }
    return function(frame) views[id].stage.Draw(frame, lay, id) end, function(s)
        return ns.WorkspacePreview.Tall(math.floor((TALL[id] or APART[id].Tall()) * scaleOf(id) / Geometry.Px(UIParent, 1) + 0.5), 5, s)
    end
end
