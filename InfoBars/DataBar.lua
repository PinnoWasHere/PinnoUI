-- The line along the top of Daylight UI's data bar (D22, docs/tasks/databar-page.yaml): its form, thickness, color and opacity. The rest of the
-- bar is Daylight UI's, and its box is the shared window look's (Shells.lua). The line needs PenUltimate UI and the bar on, not the windows. While
-- nothing of it is changed, or another plugin holds it, Daylight UI's line is left alone.
--
-- The slanted form is the text banners' line (Render.Slant): its left end bends down and its right end up. On the bar the run lies on the top
-- edge, the left end follows the bar's own left end down, and the right end goes on up in line with the bar's right end. A border runs on the
-- same edges, so the line covers it where the two meet.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local DD, Shells = Daylight.DataBar, ns.Shells

local DataBar = {}
ns.DataBar = DataBar

local DEFAULTS = Style.DataBarDefaults()

-- A databar setting, plain, or its default.
local function get(key) return Style.BannerPlain(ns.Get("databar." .. key), DEFAULTS[key]) end
DataBar.Get = get

local class = ns.Player.OwnClass()

local function slanted() return get("lineForm") == "slanted" end

-- == The color ==

-- The picked color as a pair, or nil while Daylight UI's line keeps the color it has.
local function pair()
    local source = get("lineSource")
    if source == "custom" then
        local c = get("lineColor")
        return { c, c }
    end
    if source == "auto" and not slanted() then return nil end
    return Style.MaterialPair("class", class) or { Style.GRAPHITE, Style.GRAPHITE }
end

-- The picked opacity, or nil for the one that goes with the color.
local function picked()
    local a = get("lineAlpha")
    return a >= 0 and a or nil
end

local live                                          -- { body, line, own, ours, inked, tapped }, the bar's parts once it was seen
local painting = false                              -- PenUltimate UI is coloring Daylight UI's line

-- The line's opacity as it is drawn now.
function DataBar.Alpha()
    if picked() or pair() then return picked() or 1 end
    local look = live and Shells.LineLook(live.line)
    return look and look.alpha or select(2, DD.LineLook())
end

-- Colors Daylight UI's line of p as picked. False when nothing is picked. look: the window look it is drawn in, nil for Daylight UI's accent.
local function ink(p, look)
    local two, a = pair(), picked()
    if not (two or a) then return false end
    painting = true
    if two and two[1] ~= two[2] then
        Render.PaintPair(p.line, two[1], two[2], a or 1)
    elseif two then
        Render.Paint(p.line, two[1], a or 1)
    elseif look then
        Render.Paint(p.line, look.color, a)
    else
        Daylight.Windows.PaintAccent(p.line, a)
    end
    painting = false
    return true
end

-- The live line in the picked color again, after Daylight UI or the windows color it.
local function again()
    if live.inked and not painting and not slanted() and not DD.LineClaimed() then ink(live, Shells.LineLook(live.line)) end
end

-- Gives the live line the color it has with nothing picked.
local function bare()
    live.inked = false
    Daylight.Windows.PaintAccent(live.line, select(2, DD.LineLook()))
    Shells.Relight(live.line)
end

local function inkLive()
    if ink(live, Shells.LineLook(live.line)) then
        if not live.tapped then
            hooksecurefunc(live.line, "SetVertexColor", again)
            hooksecurefunc(live.line, "SetGradient", again)
            live.tapped = true
        end
        live.inked = true
    elseif live.inked then
        bare()
    end
end

-- == The slanted form ==

-- How the line leaves an end of the bar, along that end: { lean, into } as Render.SlantLay takes them, and how far in from the bar's side the
-- end's top corner is. out: how far the bottom corner stands out from the top one (Daylight.DataBar.Shape). half: half the line's thickness.
local function bend(out, high, half, down)
    local lean = (down and out or -out) / high
    return { lean = lean, into = half * (math.sqrt(1 + lean * lean) + (down and -lean or lean)) }, math.max(out, 0)
end

-- How far an end reaches with room to the screen's edge, its square tip whole.
local function reaches(e, room, half)
    return math.max(0, math.min(get("lineSlant"), room - half * math.abs(e.lean) / math.sqrt(1 + e.lean * e.lean)))
end

-- Lays and colors the slanted line on p. False while the bar's size cannot be read.
local function laySlanted(p, s, size)
    if not (s.wide and s.high) then return false end
    p.own = p.own or Render.Slant(p.body)
    local half = Geometry.Px(p.body, size) / 2
    local left, l = bend(s.left, s.high, half, true)
    local right, r = bend(s.right, s.high, half, false)
    l, r = l - s.wide / 2, s.wide / 2 - r

    -- Both ends stay on the screen: they reach no further than its top and bottom, and start further in at its sides.

    local x, y = Daylight.Mover.Position(DD.MOVER)
    local across, up = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    local run = s.high / 2 - half
    left.reach = y and reaches(left, up + y + run, half) or get("lineSlant")
    right.reach = y and reaches(right, up - y - run, half) or get("lineSlant")
    x = x or 0
    l = l + math.max(0, -across - (x + l + left.into - left.reach * left.lean - half))
    r = r - math.max(0, x + r - right.into + right.reach * right.lean + half - across)

    Render.SlantLay(p.own, run, r - l, 0, 0, size, { x = (l + r) / 2, left = left, right = right })
    local two = pair()
    Render.SlantPaint(p.own, two[1], two[2], picked() or 1)
    return true
end

-- == The line ==

local function away(p)
    if p.own then Render.SlantLay(p.own, 0, 0, 0, 0, 0) end
end

-- Draws the line on p { body, line }, a bar's body and Daylight UI's own line on it. s: the bar's shape. color(): colors that line. False when
-- nothing of it is PenUltimate UI's to draw.
local function draw(p, s, color)
    if DD.LineClaimed() then return false end

    -- A comic look has no line along the top.

    if ns.DataBarLook.Picked() then
        away(p)
        p.line:Hide()
        return true
    end
    local size = get("lineSize")
    if slanted() then
        if not s.line then
            away(p)
        elseif not laySlanted(p, s, size) then
            return false
        end
        p.line:Hide()
        return true
    end
    if size == DD.LineLook() and not picked() and not pair() then return false end
    away(p)
    p.line:SetHeight(Geometry.Px(p.body, size))
    p.line:SetShown(s.line and size > 0)
    color()
    return true
end

-- Daylight UI's line alone on p, as thick as it draws it.
local function plain(p, s)
    away(p)
    p.line:SetHeight(Geometry.Px(p.body, (DD.LineLook())))
    p.line:SetShown(s.line)
end

-- The settings' sample (Daylight.DataBar.DrawSample), just laid and colored, with its line as the live bar's. look: the window look that line is
-- drawn in, nil for Daylight UI's accent.
function DataBar.PaintSample(d, s, look)
    if not draw(d, s, function() ink(d, look) end) then plain(d, s) end
end

-- == The live bar ==

local shape                                         -- the bar as Daylight UI last laid it: a change in a fight waits for its end
local told                                          -- called after each drawing (OnDraw)

-- The live bar's parts, or nil. Read only.
function DataBar.Live() return live end

-- Calls cb after each drawing of the live bar, nil to stop.
function DataBar.OnDraw(cb) told = cb end

local function giveBack()
    live.ours = false
    if not DD.LineClaimed() then
        plain(live, shape)
        if live.inked then bare() end
        return
    end

    -- Daylight UI lays its line again for a plugin that claims it, so only what is hidden comes back here.

    away(live)
    live.line:SetShown(shape.line)
    live.inked = false
end

-- why: "laid" as Daylight UI has just laid the bar, "placed" as it was moved, nil for a changed setting.
local function drawLive(why)
    local body, line, wide, high = DD.Pieces()
    if not body then
        if live and live.ours then giveBack() end
        return
    end
    if not shape then return end
    live = live or { body = body, line = line }
    shape.wide, shape.high = wide, high
    if ns.IsOn("enabled") and (shape.on or ns.DataBarLook.Picked()) and draw(live, shape, inkLive) then
        live.ours = true
    elseif live.ours then
        giveBack()
    end

    -- A size the client keeps back in a fight can be read once it ends.

    if not (wide and high) and InCombatLockdown() then Daylight.AfterCombat(DataBar.Apply, "databar.line") end
    ns.DataBarLook.Draw(shape, why)
    if told then told() end
end

local function laid()
    shape = DD.Shape()
    drawLive("laid")
end

function DataBar.Apply()
    if not DD.Watch(Daylight.Fit.Heard("databar", laid)) then return drawLive() end
    if shape then drawLive() else laid() end
end

-- Daylight UI tells of a setting at once, in a fight too.
Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or path:find("^databar%.")) then DataBar.Apply() end
end)
ns.me.On("FramePlaced", function(key) if key == DD.MOVER then drawLive("placed") end end)
ns.me.On("Login", DataBar.Apply)
