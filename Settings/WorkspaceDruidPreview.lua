-- The Druid bars page's Settings Preview (docs/tasks/druid-bars-finish.yaml): the stack a druid sees in caster, cat
-- and bear form, one under another, each at the player's settings (Daylight.DruidBars.DrawSample) and dressed by the live
-- code (Druid.PaintSample). Exact by D17: tests/Parity/test_parity_druid.lua.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Media, Render, Style, WPv = ns.Daylight, ns.Geometry, ns.Media, ns.Render, ns.Style, ns.WorkspacePreview
local DB = Daylight.DruidBars

local DP = {}
ns.WorkspaceDruidPreview = DP

-- What the sample druid has: the amount and the most of each resource, the Energy held on leaving Cat Form and the
-- seconds since. RANK: Furor's rank where the player's own is not known.
DP.SAMPLE = { power = { mana = { 1240, 2000 }, rage = { 45, 100 }, energy = { 60, 100 } }, energy = 40, seconds = 3 }
DP.RANK = 3
DP.FORMS = { { "caster", "Caster form" }, { "cat", "Cat Form" }, { "bear", "Bear Form" } }
DP.GAP = 18                                         -- the least px between two forms at scale 1
DP.TITLE = { size = 14, gap = 6 }                   -- a form's name over its stack, px at scale 1
DP.WIDE = 187                                       -- Daylight UI's own width for a stack under no frame

DP.NOTE = WPv.OwnClass() == "DRUID" and "druid" or "druidOther"

-- The stack has the scale of the player frame it hangs on, or its own mover's; General's is in both.
local stage = WPv.NewStage({ DB.MOVER, Daylight.Mover.MINE .. ns.Player.KEY }, true)
local views = {}

-- The stacks drawn, by form: { frame, title, d (Daylight.DruidBars.DrawSample's) }.
function DP.Views() return views end

-- What the stack takes from the player frame: its width, and an attached one its scale and fill.
local function taken()
    local wide, scale, reverse = ns.Druid.Hung()
    if wide then return wide, scale, reverse end
    local home, mirrored = DB.Home()
    return home or DP.WIDE, 1, mirrored
end

local function viewOf(form, words)
    local v = views[form]
    if v then return v end
    v = { frame = CreateFrame("Frame", nil, stage.frame), d = {} }
    v.title = Render.Text(v.frame, "GameFontHighlightSmall", Style.SHELL.muted)
    v.title:SetPoint("TOPLEFT", v.frame, "TOPLEFT")
    v.title:SetText(words)
    views[form] = v
    return v
end

local function lay()
    local knows, rank = DB.Known()
    local wide, scale, reverse = taken()
    local o = setmetatable({ rank = rank or DP.RANK, wide = wide, scale = scale, reverse = reverse }, { __index = DP.SAMPLE })

    -- Another class learns no form, so it is shown them all.

    o.knows = WPv.OwnClass() == "DRUID" and knows or {}
    local parts = {}
    for _, f in ipairs(DP.FORMS) do
        local v = viewOf(f[1], f[2])
        o.form = f[1]
        local w, h = DB.DrawSample(v.d, v.frame, WPv.OwnClass(), o)
        v.frame:SetShown(w ~= nil)
        if w then
            local down = DP.TITLE.size + DP.TITLE.gap
            Render.Font(v.title, Media.GENERAL, DP.TITLE.size)
            v.d.holder:ClearAllPoints()
            v.d.holder:SetPoint("TOPLEFT", v.frame, "TOPLEFT", 0, -Geometry.Px(v.d.holder, down))
            h = h - ns.Druid.PaintSample(v.d.rows)
            local px = Geometry.Px(v.d.holder, 1)
            w, h = Geometry.Snap(w / px), Geometry.Snap(h / px) + down
            v.frame:SetSize(Geometry.Px(v.frame, w), Geometry.Px(v.frame, h))
            parts[#parts + 1] = { frame = v.frame, w = w, h = h }
        end
    end
    if #parts == 0 then return false end
    return stage.Stack(parts, DP.GAP)
end

function DP.Draw(frame)
    if DB.SampleAvailable() then stage.Draw(frame, lay) end
end

-- A frame's width, scale or fill, or what is known of the druid, changes with no setting of this page's.
WPv.WhileOpen(function() ns.Druid.OnLaid(function() WPv.LookChanged(stage) end) end, function() ns.Druid.OnLaid(nil) end)

-- What a click on each part opens (WorkspaceReveal.lua): a row its colors, its words the Text section, a form icon its size.

local function each(add, f)
    for _, v in pairs(views) do
        for _, r in ipairs(v.d.rows or {}) do
            if r.on then add(f(r)) end
        end
    end
end

local function part(section, row, f)
    return { to = { page = "druidbars", section = section, row = row }, at = function(add) each(add, f) end }
end

local function rowOf(key) return function(r) return r.power.key == key and r or nil end end

DP.PARTS = {
    part("look", "Mana start color", rowOf("mana")),
    part("look", "Rage start color", rowOf("rage")),
    part("look", "Energy start color", rowOf("energy")),
    part("text", "Numbers", function(r) return r.value end),
    part("text", "Names", function(r) return r.label end),
    part("layout", "Size", function(r) return r.icon end),
}
