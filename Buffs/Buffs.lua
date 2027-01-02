-- PenUltimate UI's standalone buff and debuff bars (Paper tags, Study 071 B, or Study 041-A B Semantic Housing;
-- docs/tasks/p2-buffs.yaml): Daylight UI's own bars beside the minimap, dressed through the public
-- me.Paint("aura"). It ships off behind its own switch (buffs.enabled).
--
-- The aura kind is shared with the unit frames' and raid tiles' icons. The paint touches a button
-- only when its info names a bar ("buffs" or "debuffs"); every other aura icon is left as found.
-- Under Paper tags an icon is drawn by AuraPaper, as the unit frames' are, and its rows stand further apart. The rest of this
-- header is the other look's.
-- Daylight UI keeps the layout, size, gap, wrap, growth, sorting, filters, categories, docking,
-- timer place and the edge's thickness and corners. The perimeter is Daylight UI's category color
-- on buffs and the client's dispel color on debuffs, which is B's semantic perimeter. A Custom
-- edge claims nothing: it tints the buffs' perimeter after Daylight UI paints its category. A
-- debuff's edge is never touched.
--
-- The sweep is a child frame, so it draws over every region of the button, the icon and texts
-- alike, and the client refuses those texts a new parent. A button with a sweep gets a text layer
-- of PenUltimate UI's over it, with its own timer and stacks the client writes into (see "The text
-- layer"). The badge stays on the button.
-- Text sizes are logical units in the button's own scale (11 and 12 px at the 1440p/0.64
-- reference); the drop's spread and offset are physical px, structural weights like the edge.
--
-- The client locks its aura buttons under restrictions. Daylight UI holds every paint until they
-- lift; PenUltimate UI's own restore waits in PlayerAuras.After the same way. A button made under one is
-- dressed as it is made, the only time the client allows it, and a weapon enchant's plain button
-- each time it is laid out (Daylight.Buffs.OnLocked).

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Layout = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Layout

local B = {}
ns.Buffs = B

local function get(key) return ns.Get("buffs." .. key) end

local function num(key, fallback)
    local v = get(key)
    return type(v) == "number" and v == v and v or fallback
end

local function rgb(key, fallback)
    local v = get(key)
    if type(v) == "table" and type(v[1]) == "number" then return { v[1], v[2], v[3] } end
    return fallback
end

local function plain(...)
    local f = rawget(_G, "issecretvalue")
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" or (f and f(v)) then return false end
    end
    return true
end

local handle            -- the painter, while on
local on = false        -- set before the painter starts: Daylight UI paints from inside me.Paint
local source            -- the look and edge the painter was started for
-- button -> { parts, info, count = the stacks' color before the first paint { r, g, b, a } }
local painted = setmetatable({}, { __mode = "k" })

local function wanted() return ns.ModuleOn("buffs") end

function B.State() return on and handle ~= nil and "on" or "off" end

-- Whether the bars wear the Paper tags now.
function B.Paper() return B.State() == "on" and source == "paper" end

-- The buttons painted so far (button -> record). Read only.
function B.Painted() return painted end

-- Whether an aura icon is one of the bars': its info names one.
function B.IsBar(info)
    return type(info) == "table" and (info.bar == "buffs" or info.bar == "debuffs")
end

-- The edge's look, or nil for Daylight UI's own category color.
local function customEdge()
    if get("edgeSource") ~= "custom" then return nil end
    return { color = rgb("edgeColor", Style.COMIC.ink), alpha = num("edgeAlpha", 1) }
end

-- The Paper tags look of the buffs' or the debuffs' bar, or nil under the other look.
local function paperOf(buff)
    if get("look") ~= "paper" then return nil end
    return ns.PlayerAuras.PaperLook(function(key, d)
        if key == "ease" then return 0 end              -- Daylight UI slides a new icon in
        local name = "paper" .. key:sub(1, 1):upper() .. key:sub(2)
        if type(d) == "table" then return rgb(name, d) end
        return math.max(0, num(name, d))
    end, { tagged = Daylight.Setting("Buffs", "settings.showTimers") ~= false, buff = buff })
end

-- The room the tags take under an icon w wide, or nil.
local function room(w) return ns.AuraPaper.Drop(paperOf(true), w) end

local function edgePieces(parts)
    local out = { parts.edge, parts.edgeR }
    if type(parts.caps) == "table" then
        for _, key in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do out[#out + 1] = parts.caps[key] end
    end
    return out
end

local function textStyle() return { outline = get("outline") or Style.BUFFS.outline, shadow = false } end


-- fs at size logical units in its own scale (Render.Font takes physical px).
local function font(fs, key, size, style)
    Render.Font(fs, key, size / Geometry.Px(fs, 1), style)
end

-- == The text layer: the timer and stacks over the sweep ==
--
-- A plain frame on the button, a level over its cooldown (Render.AuraLift), holds a timer and
-- stacks of PenUltimate UI's. The client is told to write into them: SetDurationText with Daylight
-- UI's own formatter and warm curve, and SetApplicationCount, as Daylight UI's CdmAuras.lua
-- 497-510 stands its stacks over a sweep. Daylight UI's own texts stay where it made them, at
-- alpha 0, and take the client's writing back on off. The cooldown's level never changes.
-- Daylight UI hands its timer back to the client on each restyle, so each paint takes it again.
-- A button that refuses any step keeps its texts under the sweep for the session.

local layers = setmetatable({}, { __mode = "k" }) -- btn -> { over, time, count, counted } or false
local refused = 0                                  -- buttons refused this session, for checks

-- A client text's point is copied only when every part of it is usable: a point name, a
-- relative region that is not forbidden, a relative point name and plain offsets. Any other
-- answer (nothing, a secret offset, a forbidden region) leaves the point unknown, and ours
-- then sits on the client text itself.

local function usable(p, rel, rp, x, y)
    if type(p) ~= "string" or type(rp) ~= "string" then return false end
    if rel ~= nil then
        if type(rel) ~= "table" then return false end
        local forbidden = rel.IsForbidden
        if type(forbidden) == "function" and forbidden(rel) then return false end
    end
    return plain(x or 0, y or 0)
end

local function copyText(to, from)
    to:ClearAllPoints()
    local n = from:GetNumPoints()
    local placed = 0
    if plain(n) then
        for i = 1, n do
            local p, rel, rp, x, y = from:GetPoint(i)
            if usable(p, rel, rp, x, y) then
                to:SetPoint(p, rel, rp, x or 0, y or 0)
                placed = placed + 1
            end
        end
    end
    if placed == 0 then
        to:ClearAllPoints()
        to:SetPoint("CENTER", from, "CENTER", 0, 0)
    end
    local justify = from:GetJustifyH()
    local f = rawget(_G, "issecretvalue")
    if type(justify) == "string" and not (f and f(justify)) then to:SetJustifyH(justify) end
end

local function raise(btn, parts, L)
    Render.AuraLift(btn, { over = L.over, cd = parts.cooldown })
    local o, c = L.over:GetFrameLevel(), parts.cooldown:GetFrameLevel()
    if not plain(o, c) or o <= c then error("text layer not over the sweep") end
end

local function bind(btn, parts, info, L, paper)
    raise(btn, parts, L)
    L.over:Show()
    copyText(L.time, parts.duration)
    copyText(L.count, parts.count)

    -- The timer shows as Daylight UI shows its own, from its plain "Show time left" setting
    -- (DaylightUI_Buffs Widgets.Fit). The client text's IsShown can answer with a secret.

    L.time:SetShown(Daylight.Setting("Buffs", "settings.showTimers") ~= false)
    Daylight.Buffs.SetTime(btn, L.time, info.bar == "buffs" and not paper)
    if not L.counted then
        btn:SetApplicationCount(L.count)
        L.counted = true
    end
    parts.duration:SetAlpha(0)
    parts.count:SetAlpha(0)
end

-- Daylight UI's own texts given back to the client, and the layer hidden.
local function unbind(btn, parts, info, L)
    Daylight.Buffs.SetTime(btn, parts.duration, info.bar == "buffs")
    btn:SetApplicationCount(parts.count)
    L.counted = false
    parts.duration:SetAlpha(1)
    parts.count:SetAlpha(1)
    L.over:Hide()
end

local function refuse(btn, parts, info, L)
    refused = refused + 1
    layers[btn] = false
    if L then Daylight.Guarded(unbind, btn, parts, info, L) end
end

-- The layer made or taken again on btn; false when the button keeps its texts under the sweep.
-- A refusal is reported once through Daylight UI's guard.
local function lift(btn, parts, info, paper)
    local L = layers[btn]
    if L == false then return false end
    if not (parts.cooldown and parts.duration and parts.count) then return false end
    if not L then
        local ok, made = Daylight.Guarded(Render.AuraTextLayer, btn, parts.duration, parts.count)
        if not (ok and made) then
            refuse(btn, parts, info, nil)
            return false
        end
        L = made
        layers[btn] = L
    end
    if not Daylight.Guarded(bind, btn, parts, info, L, paper) then
        refuse(btn, parts, info, L)
        return false
    end
    return L
end

local function lower(btn, parts, info)
    local L = layers[btn]
    if L then Daylight.Guarded(unbind, btn, parts, info, L) end
end

-- btn's text layer { over, time, count }, false when the client refused it, or nil.
function B.Layer(btn) return layers[btn] end

-- How many buttons refused the text layer this session.
function B.Refused() return refused end

-- == Paper tags ==

-- A weapon's imbue and a test mode icon are plain buttons of Daylight UI's with no cooldown, which write their time and
-- stacks themselves.
local function plainLayer(btn, parts, rec)
    if not rec.over then
        local w = { over = CreateFrame("Frame", nil, btn) }
        w.over:SetAllPoints(btn)
        w.over:EnableMouse(false)
        rec.over = w.over
        hooksecurefunc(btn, "SetTimeLeft", function() if rec.ink then Render.TextColor(parts.duration, rec.ink) end end)
        hooksecurefunc(btn, "SetCount", function(_, n)
            if rec.ink then rec.paper.plate:SetShown(rec.plate and (n or 0) > 1) end
        end)
    end
    parts.duration:SetParent(rec.over)
    parts.count:SetParent(rec.over)
end

local function paperParts(btn, parts, info, rec)
    local L, w, h = layers[btn] or nil, Daylight.Buffs.SizeOf(btn)
    local o = { icon = parts.icon, shade = parts.shade, cd = parts.cooldown, buff = info.bar == "buffs", w = w, h = h,
        time = L and L.time or parts.duration, count = L and L.count or parts.count, over = L and L.over or rec.over }
    if not parts.cooldown then
        o.sample = { time = info.timed ~= false or nil, count = parts.count:IsShown() or nil, dispel = info.dispel }
    end
    return o
end

local function paperAway(btn, parts, info, rec)
    if not (rec.paper and rec.paper.on) then return end
    rec.ink = nil
    ns.AuraPaper.Away(btn, rec, paperParts(btn, parts, info, rec))
    if rec.over then
        parts.duration:SetParent(btn)
        parts.count:SetParent(btn)
    end
end

-- Draws btn in look P. False when the client keeps its texts under the tag: such a button wears the other look.
local function paperDress(btn, parts, info, rec, P)
    if not Daylight.Buffs.SizeOf(btn) then return false end
    if not parts.cooldown then
        plainLayer(btn, parts, rec)
    elseif not lift(btn, parts, info, true) then
        return false
    end
    Render.AuraDropAway(btn)
    if parts.cooldown then Render.AuraSwipeBack(parts.cooldown) end
    for _, t in pairs(parts.caps or {}) do t:SetAlpha(0) end        -- the rounding of Daylight UI's edge
    ns.AuraPaper.Dress(btn, rec, paperParts(btn, parts, info, rec), P)
    rec.ink, rec.plate = P.text, P.count > 0
    return true
end

-- == The paint (after each of Daylight UI's own) ==

local function dress(btn, parts, info, records)
    local S = Style.BUFFS
    local rec = records[btn]
    if not rec then
        rec = {}
        local count = parts.count
        if count and count.GetTextColor then
            local r, g, b, a = count:GetTextColor()
            if plain(r, g, b, a) then rec.count = { r, g, b, a } end
        end
        records[btn] = rec
    end
    rec.parts, rec.info = parts, info

    local P = paperOf(info.bar == "buffs")
    if P and paperDress(btn, parts, info, rec, P) then return end
    paperAway(btn, parts, info, rec)

    Render.AuraDropPaint(btn, { color = rgb("shadowColor", S.shadow), alpha = num("shadowAlpha", S.shadowAlpha),
        spread = num("shadowSpread", S.shadowSpread), drop = num("shadowDrop", S.shadowDrop) })

    -- A debuff's edge is the client's dispel color: fight information, never ours. A Custom
    -- buff edge goes over Daylight UI's category paint, solid or gradient (a plain vertex color
    -- replaces a gradient, as Widgets.SetEdgeRGB relies on).

    local edge = customEdge()
    if edge and info.helpful == true and info.bar == "buffs" then
        for _, t in ipairs(edgePieces(parts)) do Render.Paint(t, edge.color, edge.alpha) end
    end

    if parts.cooldown then
        Render.AuraSwipe(parts.cooldown, ns.Switch("buffs.swipe", true), rgb("swipeColor", S.swipe), num("swipeAlpha", S.swipeAlpha))
    end
    if parts.shade then parts.shade:SetAlpha(num("shadeAlpha", S.shade)) end

    -- Daylight UI's texts and the layer's take the same look, so either reads the same. Its stacks stay unseen under the layer's: a color
    -- brings an opacity with it.

    local L = lift(btn, parts, info)
    local key, style = get("font") or S.font, textStyle()
    local tsize, csize = num("timeSize", S.timeSize), num("stacksSize", S.stacksSize)
    local stacks, stacksAlpha = rgb("stacksColor", S.stacks), num("stacksAlpha", 1)
    for _, set in ipairs({ { time = parts.duration, count = parts.count }, L or {} }) do
        if set.time then font(set.time, key, tsize, style) end
        if set.count then
            font(set.count, key, csize, style)
            Render.TextColor(set.count, stacks, L and set ~= L and 0 or stacksAlpha)
        end
    end
end

local function paint(btn, parts, info)
    if on and B.IsBar(info) and type(parts) == "table" then dress(btn, parts, info, painted) end
end

-- A button made while the game locks them is dressed as it is made. A /reload in a raid makes them all so, before PenUltimate UI's settings are up.
Daylight.Buffs.OnLocked(function(btn, parts, info)
    if not B.IsBar(info) then return end
    ns.Early(function() if wanted() then dress(btn, parts, info, painted) end end)
end)

-- A preview's button (WorkspaceBuffsPreview.lua) dressed as a live one. It is never among the painted ones,
-- so no repaint or restore of the bars reaches it.
local samples = setmetatable({}, { __mode = "k" })
function B.PaintSample(btn, parts, info) dress(btn, parts, info, samples) end

-- The paper look's parts on the sample btn, or nil. Read only.
function B.SamplePaper(btn) return samples[btn] and samples[btn].paper end

-- == Restore: PenUltimate UI's own pieces back as Daylight UI made them ==
--
-- Daylight UI's repaint after API.Off resets the fonts, sizes and the edge. The drop, the text
-- layer, the sweep, the shade's alpha and the stacks' color are PenUltimate UI's alone, so they go
-- back here.

local function restoreOne(btn, rec)
    Render.AuraDropAway(btn)
    local parts = rec.parts
    paperAway(btn, parts, rec.info, rec)
    lower(btn, parts, rec.info)
    if parts.cooldown then Render.AuraSwipeBack(parts.cooldown) end
    if parts.shade then parts.shade:SetAlpha(1) end
    if parts.count and rec.count then
        local c = rec.count
        Render.TextColor(parts.count, { c[1], c[2], c[3] }, c[4])
    end
end

local function restore()
    if on then return end
    for btn, rec in pairs(painted) do
        Daylight.Run(restoreOne, btn, rec)
        painted[btn] = nil
    end
end

-- Daylight UI restyles its icons before its movers give the bars a new General scale (Core.lua RepaintStyle, Movers.lua
-- StyleChanged), and not at all when a bar takes a scale of its own, so their edges and places would stay rounded for the old
-- one. Once the bars have it they are laid out and styled again.
local BARS = { "buffs.buff", "buffs.debuff" }
local following

local function scales()
    local px = Geometry.Px(UIParent, 1)
    return Daylight.Mover.Scale(BARS[1]) / px, Daylight.Mover.Scale(BARS[2]) / px
end

local function follow()
    if following then return end
    local buff, debuff = scales()
    following = Layout.Watch(nil, function()
        local a, b = scales()
        if a == buff and b == debuff then return end
        buff, debuff = a, b
        C_Timer.After(0, function() if on then Daylight.Buffs.Relay() end end)
    end)
end

local function stop()
    if not handle then return end
    on = false
    Layout.Unwatch(following)
    following = nil
    Daylight.Buffs.Off(handle)
    handle, source = nil, nil
    Daylight.Buffs.Room(nil)
    ns.PlayerAuras.After("buffs:restore", function()
        restore()
        if not on then Daylight.Buffs.OnTest(nil) end
    end)
end

-- The painter claims nothing. A change of look or edge source starts it again: API.Off repaints every
-- aura icon in Daylight UI's look (its category edge back), then the new painter paints.

local function start()
    local paper = paperOf(true) ~= nil
    local want = paper and "paper" or customEdge() and "custom" or "category"
    if handle and source == want then return end
    if handle then
        Daylight.Buffs.Off(handle)
        handle = nil
    end
    source, on = want, true
    handle = Daylight.Buffs.Paint(function(btn, parts, info) paint(btn, parts, info) end, {})
    if not handle then source, on = nil, false else follow() end
    Daylight.Buffs.Room(handle and paper and room or nil)
    Daylight.Buffs.OnTest(handle and paint or nil)
end

-- Takes the bars, gives them back, or paints again after a setting changed.
function B.Apply()
    if not wanted() then
        stop()
        return
    end
    local was = handle
    start()

    -- The same painter on a setting change: every bar button painted again, when the client
    -- lets it (Daylight UI's own paints are held until then).

    if was and handle == was then ns.PlayerAuras.After("buffs:repaint", B.Repaint) end
end

-- Every bar button painted so far, painted again (only while unlocked).
function B.Repaint()
    if not on then return end
    for btn, rec in pairs(painted) do Daylight.Run(paint, btn, rec.parts, rec.info) end
end

-- A debuff's tag takes Daylight UI's own color for its type, a unit frame setting, so Daylight UI does not paint the bars for it.
ns.me.On("SettingChanged", function(scope, path)
    if on and scope == "UnitFrames" and type(path) == "string" and path:find("^colors%.dispel") then
        ns.PlayerAuras.After("buffs:repaint", B.Repaint)
    end
end)
