-- The only place PenUltimate UI draws. It holds the texture pool of a view and the list of
-- painters that fill it. With no painter registered, nothing is drawn.

local _, ns = ...
if not ns.ready then return end

local Media, Geometry, Style, Construct = ns.Media, ns.Geometry, ns.Style, ns.Construct

local Render = {}
ns.Render = Render

local Ink = {}   -- the comic look's painters

local WHITE = Media.WHITE
local tremove, max = table.remove, math.max

-- Whether v is a secret value. Test it before any type(), comparison or truth test on v.
local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

-- Forwarders, so a painter reaches the measuring through the one drawing file.
Render.Px = Geometry.Px
Render.SizePx = Geometry.SizePx

-- ------------------------------------------------------------------------------------
-- A view: one frame's PenUltimate UI textures, made once and reused, each named by its job.

-- The view's textures live on their own frame inside the holder (API.Attach's frame), so
-- one call hides them all. opts (optional): id, the component or collective the view
-- hosts for Execute; above, a region to raise the layer over; level, a plain frame level.
-- opts.on: the frame whose own textures the view draws, in place of a frame of its own: holder, or
-- a parent of it. A frame's textures lie under all its child frames whatever levels the client
-- gives those, so a ground under other frames is drawn this way. holder still places the art.
function Render.NewView(holder, opts)
    local layer = opts and opts.on
    if not layer then
        layer = CreateFrame("Frame", nil, holder)
        layer:SetAllPoints(holder)
        layer:EnableMouse(false)
    end
    local v = { holder = holder, layer = layer, at = opts and opts.on and holder or layer, tex = {}, used = {}, jk = {}, pool = {}, last = {}, seen = {} }
    if opts then
        v.id = opts.id
        if not opts.on then Render.Raise(v, opts.above, opts.level) end
    end
    return v
end

-- Raises the view's layer one level over above (a host's health bar), or to level. The
-- API.Attach holder sits at 21, under the shell backdrop (37) and health (39), so junction
-- art over a bar needs this. Returns the level set, or nil.
function Render.Raise(v, above, level)
    if above and above.GetFrameLevel then level = (above:GetFrameLevel() or 0) + 1 end
    if level then v.layer:SetFrameLevel(level) end
    return level
end

-- The texture named key on view v, made on first use, cleared of points and shown. A
-- painter places and colors it, and calls Render.Sweep when its pass is done.
function Render.Tex(v, key, layer, sub, file, blend)
    local t = v.tex[key]
    if not t then
        t = v.layer:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(file or WHITE)
        if blend then t:SetBlendMode(blend) end
        v.tex[key] = t
    end
    v.used[key] = true
    t:ClearAllPoints()
    t:Show()
    return t
end

-- A 1 px texture on host that keeps file in memory. It asks the client to load the file before
-- going on (SetBlockingLoadsRequested), so only Warm.lua calls it, out of combat.
function Render.Preload(host, file)
    local t = host:CreateTexture(nil, "BACKGROUND")
    if t.SetBlockingLoadsRequested then t:SetBlockingLoadsRequested(true) end
    t:SetTexture(file)
    t:SetPoint("BOTTOMLEFT")
    t:SetSize(1, 1)
    return t
end

-- Hides every texture the last pass used and this one didn't.
function Render.Sweep(v)
    for key, t in pairs(v.tex) do
        if not v.used[key] then t:Hide() end
    end
    wipe(v.used)
end

function Render.HideView(v)
    if not v then return end
    for _, t in pairs(v.tex) do t:Hide() end
    for _, t in pairs(v.jk or {}) do t:Hide() end
    for _, t in ipairs(v.dots or {}) do t:Hide() end
    wipe(v.used)
end

-- ------------------------------------------------------------------------------------
-- Junction art: a draw list from Compose, placed on the view hosting each item.

-- A tint name's color in a draw list's context, through one reused probe item.
local probe = { tint = {} }
local function named(name, list)
    probe.tint.a = name
    return Style.JunctionColor(probe, list)
end

-- Draws the items of list hosted on view v (item.host == v.id). origin { x, y } is the
-- host's top left in the list's pixel space. Each key keeps its texture; a key the list
-- dropped is hidden, cleared and pooled. An unchanged place, color, alpha or blend is
-- not set again. An item at alpha 0 has no texture shown: in the client a fade of a frame round
-- it would end with that texture at the fade's alpha. grad takes two forms. { orientation, f0, f1, a0, a1 } scales the item's
-- color by f0 to f1 and fades its alpha a0 to a1. { orientation, from = tint, to = tint }
-- runs between two named colors of the list's context, from at the left or, VERTICAL, the
-- bottom. list.pinW and list.pinAt lay the list out elastic. It is drawn for a host pinW px
-- wide, and its items reaching past column pinAt hang from the host's right
-- (Geometry.AtPinned), so the host may grow by anchors alone. list.pinH and list.pinAtY do the
-- same down the host (Geometry.AtElastic). Fields Execute does not support yet are ignored.
function Render.Execute(v, list, origin)
    local jk, pool, last, seen = v.jk, v.pool, v.last, v.seen
    wipe(seen)
    local ox, oy = origin and origin.x or 0, origin and origin.y or 0
    local at = v.at
    local unit = Geometry.Px(at, 1)
    local hidden = rawget(_G, "issecretvalue")
    for i = 1, #list do
        local it = list[i]
        if it.host == v.id and it.w > 0 and it.h > 0 and it.alpha ~= 0 then
            local layer, sub = it.layer or "ARTWORK", it.sub or 0
            local t = jk[it.key]
            if not t then
                t = tremove(pool)
                if t then
                    t:SetTexture(WHITE)
                    last[t] = {}
                else

                    -- A new texture starts on its layer, shown, at alpha 1, blended, with no
                    -- points: none of those is set again, and its first points are placed with
                    -- the layer's pixel read once a pass (the same points Geometry.At sets).

                    t = v.layer:CreateTexture(nil, layer, nil, sub)
                    t:SetTexture(WHITE)
                    last[t] = { file = WHITE, layer = layer, sub = sub, alpha = 1, blend = "BLEND", fresh = true }
                end
                jk[it.key] = t
            end
            seen[it.key] = true
            local L = last[t]
            -- An item may name a texture file (a bar texture preview); plain items are white.
            local file = it.file or WHITE
            if L.file ~= file then
                if L.file == Media.CLASS_LINES.file then t:SetTexCoord(0, 1, 0, 1) end
                t:SetTexture(file)
                L.file = file
            end
            if L.layer ~= layer or L.sub ~= sub then
                t:SetDrawLayer(layer, sub)
                L.layer, L.sub = layer, sub
            end
            if L.x ~= it.x or L.y ~= it.y or L.w ~= it.w or L.h ~= it.h or L.ox ~= ox or L.oy ~= oy or L.unit ~= unit then
                if L.fresh then
                    L.fresh = nil
                    Geometry.AtUnit(t, at, unit, it.x, it.y, it.w, it.h, ox, oy)
                else
                    t:ClearAllPoints()
                    Geometry.At(t, at, it.x, it.y, it.w, it.h, ox, oy)
                end
                L.x, L.y, L.w, L.h, L.ox, L.oy, L.unit = it.x, it.y, it.w, it.h, ox, oy, unit
            end
            local gr = it.grad
            local two = gr ~= nil and gr.from ~= nil
            local r, g, b, r1, g1, b1
            if two then
                r, g, b = named(gr.from, list)
                r1, g1, b1 = named(gr.to, list)
            else
                r, g, b = Style.JunctionColor(it, list)
            end
            local o, f0, f1 = gr and gr[1] or "HORIZONTAL", gr and gr[2] or 1, gr and gr[3] or 1
            local a0, a1 = gr and gr[4] or 1, gr and gr[5] or 1
            if hidden and hidden(r) then

                -- A secret color takes no gradient and is never compared: set flat at each pass. A
                -- hidden class's line color is a cell of the class lines instead.

                local c, P = list.colors and list.colors[it.tint.a], Media.CLASS_LINES
                L.alpha = it.alpha or 1
                if c and c.start then
                    t:SetTexture(P.file, "CLAMP", "CLAMP", "NEAREST")
                    L.file = P.file
                    if ns.Daylight.Guarded(t.SetSpriteSheetCell, t, c.id, P.rows, P.rows, P.cell, P.cell) then
                        r, g, b = 1, 1, 1
                    else
                        t:SetTexture(WHITE)
                        L.file = WHITE
                    end
                end
                t:SetVertexColor(r, g, b, L.alpha)
                L.r, L.g, L.b, L.r1, L.g1, L.b1, L.o = nil, nil, nil, nil, nil, nil, nil
            elseif L.r ~= r or L.g ~= g or L.b ~= b or L.o ~= o or L.f0 ~= f0 or L.f1 ~= f1 or L.a0 ~= a0 or L.a1 ~= a1
                or L.r1 ~= r1 or L.g1 ~= g1 or L.b1 ~= b1 then
                L.a0, L.a1 = a0, a1
                if two and CreateColor then
                    t:SetGradient(o, CreateColor(r, g, b, 1), CreateColor(r1, g1, b1, 1))
                elseif gr and CreateColor then

                    -- A gradient sets the vertex colors itself; brightness scales the color and
                    -- grad[4], grad[5] fade its alpha from one end to the other.

                    t:SetGradient(o, CreateColor(r * f0, g * f0, b * f0, a0), CreateColor(r * f1, g * f1, b * f1, a1))
                elseif L.o and CreateColor then
                    t:SetGradient(o, CreateColor(r, g, b, 1), CreateColor(r, g, b, 1))
                else
                    t:SetVertexColor(r, g, b)
                end
                L.r, L.g, L.b, L.f0, L.f1, L.r1, L.g1, L.b1 = r, g, b, f0, f1, r1, g1, b1
                L.o = gr and o or (L.o and o) or nil
            end
            local alpha, blend = it.alpha or 1, it.blend or "BLEND"
            if L.alpha ~= alpha then
                t:SetAlpha(alpha)
                L.alpha = alpha
            end
            if L.blend ~= blend then
                t:SetBlendMode(blend)
                L.blend = blend
            end
            if not t:IsShown() then t:Show() end
        elseif it.alpha == 0 and it.host == v.id and jk[it.key] then

            -- An item eased to alpha 0 is hidden and keeps its texture for its way back.

            seen[it.key] = true
            local t = jk[it.key]
            if t:IsShown() then t:Hide() end
        end
    end

    -- An elastic list hangs its items past pinAt from the host's right. Their place is forgotten,
    -- so the next pass, pinned or not, places them again.

    local pinW, pinAt = list.pinW, list.pinAt
    local pinH, pinAtY = list.pinH, list.pinAtY
    if pinH and pinAtY then
        for i = 1, #list do
            local it = list[i]
            if it.host == v.id and it.w > 0 and it.h > 0
                and ((pinW and pinAt and it.x + it.w > pinAt) or it.y + it.h > pinAtY) then
                local t = jk[it.key]
                if t then
                    t:ClearAllPoints()
                    Geometry.AtElastic(t, at, it.x - ox, it.y - oy, it.w, it.h, pinW, pinAt, pinH, pinAtY)
                    last[t].x = nil
                end
            end
        end
    elseif pinW and pinAt then
        for i = 1, #list do
            local it = list[i]
            if it.host == v.id and it.w > 0 and it.h > 0 and it.x + it.w > pinAt then
                local t = jk[it.key]
                if t then
                    t:ClearAllPoints()
                    Geometry.AtPinned(t, at, it.x, it.y, it.w, it.h, pinW, pinAt, ox, oy)
                    last[t].x = nil
                end
            end
        end
    end
    for key, t in pairs(jk) do
        if not seen[key] then
            t:Hide()
            t:ClearAllPoints()
            if last[t].file == Media.CLASS_LINES.file then t:SetTexCoord(0, 1, 0, 1) end
            jk[key] = nil
            last[t] = {}
            pool[#pool + 1] = t
        end
    end
end

-- After Execute: each item of list on v shows a band of its file's height, from its v0 down to its v1, or all of it.
function Render.Bands(v, list)
    v.bands = v.bands or {}
    for _, it in ipairs(list) do
        local t = v.jk[it.key]
        local band, v0, v1 = t and v.bands[t], it.v0 or 0, it.v1 or 1
        if t and (v0 ~= (band and band[1] or 0) or v1 ~= (band and band[2] or 1)) then
            t:SetTexCoord(0, 1, v0, v1)
            v.bands[t] = { v0, v1 }
        end
    end
end

-- The least width and height (px) an elastic list (Execute's pins) still draws whole at. Under it a
-- piece stretched across a pin turns inside out, or one hung from the left or top reaches past it.
function Render.Least(list)
    local W, H, pinW, pinH, w, h = list.pinW, list.pinH, list.pinAt, list.pinAtY, 0, 0
    for i = 1, #list do
        local it = list[i]
        if W and it.x < pinW then w = max(w, it.x + it.w > pinW and W - it.w or it.x + it.w) end
        if H and it.y < pinH then h = max(h, it.y + it.h > pinH and H - it.h or it.y + it.h) end
    end
    return w, h
end

-- ------------------------------------------------------------------------------------
-- Painters: functions of a view, run in the order they were added. Frames calls Draw.

local painters = {}

-- Frames registers its paint only while a painter exists, so it checks again on each change.
local function recheck()
    if ns.Frames and ns.mod then ns.Frames.Refresh() end
end

-- Adds a painter, fn(v), where v has frame, parts and unit set by Frames.
function Render.AddPainter(fn)
    painters[#painters + 1] = fn
    recheck()
    return fn
end

-- Removes a painter added with AddPainter.
function Render.RemovePainter(fn)
    for i, p in ipairs(painters) do
        if p == fn then
            table.remove(painters, i)
            recheck()
            return true
        end
    end
    return false
end

function Render.HasPainters() return #painters > 0 end

-- Draws one view: every painter in turn, then a sweep of what none of them used.
function Render.Draw(v)
    for _, fn in ipairs(painters) do fn(v) end
    Render.Sweep(v)
end

-- ------------------------------------------------------------------------------------
-- Production pieces: bars, the Continuous Edge and text for PenUltimate UI's own frames.

-- A status bar on parent with Media's bar file key, 0 to 1. Values go straight to
-- SetValue, so a secret value is fine.
function Render.Bar(parent, fileKey)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(Media.BarFile(fileKey or "SoftRelief"))
    bar:SetMinMaxValues(0, 1)
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetTexture(WHITE)
    bar.back:SetAllPoints(bar)
    return bar
end

-- Sets a bar's fill texture (a Media.BarFile key) and its track's (Media.BarBack). Each maps
-- across the whole bar: the status bar crops its fill texture at the fill's end, so the field
-- never stretches with the value (P1/V1, Standard fill, the only style PenUltimate UI's bars use).
function Render.BarTexture(bar, fileKey)
    bar:SetStatusBarTexture(Media.BarFile(fileKey or "SoftRelief"))
    bar.back:SetTexture(Media.BarBack(fileKey))
end

-- A gradient of more than two stops on a bar: four pieces over its fill, each a two-color
-- gradient, anchored to the fill's halves (Daylight UI's method, its Style.lua buildStops), so they
-- follow the fill (secret values included) without reading its width.
Render.STOP_PIECES = 4

local function stopPieces(bar)
    local e = bar.stops
    if e then return e end
    local fill = bar:GetStatusBarTexture()
    e = { halves = {}, pieces = {} }
    for i = 1, 2 do
        local h = bar:CreateTexture()
        h:Hide()
        e.halves[i] = h
    end
    e.halves[1]:SetPoint("TOPLEFT", fill, "TOPLEFT")
    e.halves[1]:SetPoint("BOTTOMRIGHT", fill, "BOTTOM")
    e.halves[2]:SetPoint("TOPLEFT", fill, "TOP")
    e.halves[2]:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    for i = 1, Render.STOP_PIECES do
        local t = bar:CreateTexture(nil, "ARTWORK", nil, 1)
        t:Hide()
        e.pieces[i] = t
    end
    local h1, h2 = e.halves[1], e.halves[2]
    local p = e.pieces
    p[1]:SetPoint("TOPLEFT", h1, "TOPLEFT");  p[1]:SetPoint("BOTTOMRIGHT", h1, "BOTTOM")
    p[2]:SetPoint("TOPLEFT", h1, "TOP");      p[2]:SetPoint("BOTTOMRIGHT", h1, "BOTTOMRIGHT")
    p[3]:SetPoint("TOPLEFT", h2, "TOPLEFT");  p[3]:SetPoint("BOTTOMRIGHT", h2, "BOTTOM")
    p[4]:SetPoint("TOPLEFT", h2, "TOP");      p[4]:SetPoint("BOTTOMRIGHT", h2, "BOTTOMRIGHT")
    bar.stops = e
    return e
end

-- Recolors a bar: fill { r, g, b } at fillAlpha (1 when nil), or stops (a list of two to five
-- { r, g, b }) as a left to right gradient over the fill at fillAlpha; back { r, g, b } at
-- backAlpha.
function Render.BarColors(bar, fill, back, backAlpha, stops, fillAlpha)
    local fr, fg, fb = Style.Channels(fill)
    local t = bar:GetStatusBarTexture()
    local e = bar.stops
    local fa = fillAlpha or 1
    if stops and #stops > 2 and CreateColor then
        e = stopPieces(bar)
        t:SetVertexColor(1, 1, 1, 0)
        local n = Render.STOP_PIECES
        for i, piece in ipairs(e.pieces) do
            local a, b = Style.StopsAt(stops, (i - 1) / n), Style.StopsAt(stops, i / n)
            piece:SetTexture(t:GetTexture())
            piece:SetGradient("HORIZONTAL", CreateColor(a[1], a[2], a[3], fa), CreateColor(b[1], b[2], b[3], fa))
            piece:Show()
        end
    else
        if e then for _, piece in ipairs(e.pieces) do piece:Hide() end end
        if stops and #stops == 2 and CreateColor then
            t:SetVertexColor(1, 1, 1, 1)
            t:SetGradient("HORIZONTAL", CreateColor(stops[1][1], stops[1][2], stops[1][3], fa),
                CreateColor(stops[2][1], stops[2][2], stops[2][3], fa))
        else
            if CreateColor then t:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)) end
            t:SetVertexColor(fr, fg, fb, fillAlpha or 1)
        end
    end
    bar.back:SetVertexColor(back[1], back[2], back[3], backAlpha or 1)
end

-- == Pieces that follow a status bar's fill ==
--
-- A secret value never reaches Lua arithmetic, so a piece that must cover exactly the filled
-- part is anchored to the fill texture, which the status bar sizes itself (P1/V1, V2).

-- A texture on bar at layer and sublevel that covers the fill texture, made once under key.
local function onFill(bar, key, layer, sub)
    bar.onFill = bar.onFill or {}
    local t = bar.onFill[key]
    if t then return t end
    local fill = bar:GetStatusBarTexture()
    t = bar:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(WHITE)
    t:SetPoint("TOPLEFT", fill, "TOPLEFT")
    t:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    bar.onFill[key] = t
    return t
end

-- The base under a fill texture (unit contract 4.1 layer 2, the remaining fill): c { r, g, b }
-- at alpha a, on the BORDER layer, between the bar's track and its fill. nil c hides it.
function Render.FillUnder(bar, c, a)
    local t = onFill(bar, "under", "BORDER", 0)
    if c then Render.Paint(t, c, a) end
    t:SetShown(c ~= nil and bar.fillHidden ~= true)
    bar.underOn = c ~= nil
end

-- A tint over a fill texture (unit contract 4.1 layer 4, the Quiet tint): c at alpha a, above
-- the fill. A vertex color only darkens, so the tint is its own texture. nil c hides it.
function Render.FillOver(bar, c, a)
    local t = onFill(bar, "over", "ARTWORK", 2)
    if c then Render.Paint(t, c, a) end
    t:SetShown(c ~= nil and bar.fillHidden ~= true)
    bar.overOn = c ~= nil
end

-- A vertical three-stop gradient over the fill (timing-power contract 4.3): stops top, middle
-- and bottom { r, g, b } at alpha a, the middle stop split px down from the top. Two pieces
-- follow the fill's width; the fill texture itself goes clear. SetGradient's first color is
-- the bottom one. An optional file (a Media.BarFile path) is the pieces' texture, which the
-- stops tint; each piece shows its own share of the file's height. No file is flat white. nil
-- stops hides the pieces.
function Render.FillStops(bar, stops, a, split, file)
    local fill = bar:GetStatusBarTexture()
    if not stops then
        local p = bar.onFill or {}
        if p.stopsTop then p.stopsTop:Hide() end
        if p.stopsLow then p.stopsLow:Hide() end
        bar.stopsOn = false
        return
    end
    local top, low = onFill(bar, "stopsTop", "ARTWORK", 1), onFill(bar, "stopsLow", "ARTWORK", 1)
    local px = Geometry.Px(bar, split or 0)
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT", fill, "TOPLEFT")
    top:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    top:SetHeight(px)
    low:ClearAllPoints()
    low:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, -px)
    low:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    fill:SetVertexColor(1, 1, 1, 0)    -- look-ok: the fill clear under its stops
    file = file or WHITE
    top:SetTexture(file)
    low:SetTexture(file)
    if top.SetTexCoord then
        local h = file ~= WHITE and bar.GetHeight and bar:GetHeight() or 0
        local v = h > 0 and math.max(0, math.min(1, px / h)) or (file ~= WHITE and 0.5 or 1)
        if file == WHITE then
            top:SetTexCoord(0, 1, 0, 1)
            low:SetTexCoord(0, 1, 0, 1)
        else
            top:SetTexCoord(0, 1, 0, v)
            low:SetTexCoord(0, 1, v, 1)
        end
    end
    a = a or 1
    local s1, s2, s3 = stops[1], stops[2], stops[3]
    if Style.Whole(s1) then
        Render.Paint(top, s1, a)
        Render.Paint(low, s3, a)
    elseif CreateColor then
        top:SetGradient("VERTICAL", CreateColor(s2[1], s2[2], s2[3], a), CreateColor(s1[1], s1[2], s1[3], a))
        low:SetGradient("VERTICAL", CreateColor(s3[1], s3[2], s3[3], a), CreateColor(s2[1], s2[2], s2[3], a))
    else
        top:SetVertexColor(s1[1], s1[2], s1[3], a)
        low:SetVertexColor(s3[1], s3[2], s3[3], a)
    end
    bar.stopsOn = true
    top:SetShown(bar.fillHidden ~= true)
    low:SetShown(bar.fillHidden ~= true)
end

-- Sets a bar's fill file and its track's file (paths, Media.BarFile), for a bar whose material
-- and track texture are chosen apart (the player frame, P4). The file goes on the existing fill
-- texture, so the pieces anchored to it keep following the fill (Style.lua paintFill, Daylight
-- UI v2.8.3, reused under ledger 1.9bk). A repeated SetStatusBarTexture froze them in game.
function Render.BarFiles(bar, fill, back)
    local tex = bar:GetStatusBarTexture()
    if tex then tex:SetTexture(fill or WHITE) else bar:SetStatusBarTexture(fill or WHITE) end
    bar.back:SetTexture(back or WHITE)
end

-- Colors a bar's fill field and the base under it from the client's color objects (a color
-- curve's answer, maybe secret): base at baseAlpha under the fill, field at fieldAlpha. The
-- channels go only to setters.
function Render.FillCurve(bar, base, field, baseAlpha, fieldAlpha)
    if field and field.GetRGB then
        local r, g, b = field:GetRGB()
        bar:GetStatusBarTexture():SetVertexColor(r, g, b, fieldAlpha or 1)
    end
    if base and base.GetRGB then
        local t = onFill(bar, "under", "BORDER", 0)
        local r, g, b = base:GetRGB()
        t:SetVertexColor(r, g, b, baseAlpha or 1)
        t:SetShown(bar.fillHidden ~= true)
        bar.underOn = true
    end
end

-- The non-interruptible cue over a fill (Daylight UI's paintLocked, CastBar.lua v2.8.3, reused
-- under ledger 1.9bk): c at alpha a over the fill and its stops. A secret flag goes to the client,
-- which shows the cue when it is true; a plain flag sets it shown or hidden; nil hides it. A
-- secret boolean's type() is "boolean", so the secret test comes first.
function Render.FillFlag(bar, c, a, flag)
    local t = onFill(bar, "flag", "ARTWORK", 3)
    t:SetVertexColor(c[1], c[2], c[3], 1)
    if secret(flag) then
        t:SetAlphaFromBoolean(flag, a or 1, 0)
        t:SetShown(bar.fillHidden ~= true)
        return
    end
    if type(flag) == "nil" then
        t:Hide()
        return
    end
    t:SetAlpha(a or 1)
    t:SetShown(flag == true and bar.fillHidden ~= true)
end

-- The tracer and head on a timing bar (timing-power contract 4.2 layers 5 and 6), on parent, a
-- frame over the bar that clips its children: the tracer runs along the bar's bottom from its
-- start to the fill's moving edge, the head stands on that edge inside the bar's top and bottom
-- rows. Both follow the fill texture with no width read (V2), so the client's own timer drives
-- them. Where the fill is narrower than the head, or empty, the clip cuts the head (min(n,
-- headX), nothing at 0).
function Render.Tracer(bar, parent)
    local fill = bar:GetStatusBarTexture()
    local tracer = parent:CreateTexture(nil, "OVERLAY", nil, 0)
    local head = parent:CreateTexture(nil, "OVERLAY", nil, 1)
    tracer:SetTexture(WHITE)
    head:SetTexture(WHITE)
    tracer:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    tracer:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    return { tracer = tracer, head = head, bar = bar }
end

-- Lays the tracer and head n physical px thick, the head 1 px inside the bar's top and bottom.
function Render.LayTracer(acc, n)
    local bar, fill = acc.bar, acc.bar:GetStatusBarTexture()
    acc.tracer:SetHeight(Geometry.Px(bar, n))
    acc.head:ClearAllPoints()
    acc.head:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, -Geometry.Px(bar, 1))
    acc.head:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, Geometry.Px(bar, 1))
    acc.head:SetWidth(Geometry.Px(bar, n))
    acc.n = n
end

-- A light additive texture of file on parent (Daylight UI's instant-cast light, CastBar.lua
-- v2.8.3 CB.Light), hidden.
function Render.Light(parent, file)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, 6)
    t:SetTexture(file or WHITE)
    t:SetBlendMode("ADD")
    t:Hide()
    return t
end

-- Shows or hides a bar's fill and every piece on it (unit contract 4.1: at f = 0 nothing of
-- the fill draws, though the status bar keeps its texture shown at width 0). A material's Both
-- pieces and glow go with the fill; its bloom and shadow stay (Study 028: the bloom persists at
-- zero health). Render.MaterialAway leaves a fill hidden here by the surface as it is.
function Render.FillShown(bar, on)
    bar.fillHidden = not on
    if bar.material then bar.material.hidFill = false end
    bar:GetStatusBarTexture():SetShown(on)
    local p = bar.onFill or {}
    if p.under then p.under:SetShown(on and bar.underOn == true) end
    if p.over then p.over:SetShown(on and bar.overOn == true) end
    if p.stopsTop then p.stopsTop:SetShown(on and bar.stopsOn == true) end
    if p.stopsLow then p.stopsLow:SetShown(on and bar.stopsOn == true) end
    local m = bar.material
    if m then
        local three = m.mode == "both" or m.mode == "stops"
        m.lo:SetShown(on and three)
        m.hi:SetShown(on and three)
        for _, t in ipairs(m.glow) do t:SetShown(on and m.glowOn == true and t.on == true) end
        for _, set in pairs(m.classes or {}) do
            for _, t in pairs(set.layers) do t:SetShown(on and set.on == true) end
        end
        local a = m.accents
        if a then for _, t in ipairs(a.lead) do t:SetShown(on and t.on == true) end end
        if a and a.fillOnly then a.frame:SetShown(on) end
        if m.print then Ink.PrintShown(m, on and m.mode ~= nil) end
    end
end

-- == Study 027 V2 material (docs/tasks/player-v2-health-plan.md, "Native construction") ==
--
-- A material on any status bar, with no knowledge of the frame that owns it. Levels from the
-- bar's own L: the bar holds the well (its back), the fill and the Both pieces; L + 1 is the
-- clip past the fill's edge, holding the ghost and the glow; L + 2 is the overlay, holding the
-- grain, the identity stroke and the border; L + 3 the border's flash; and under it the bloom
-- and the shadow (Render.MATERIAL_LEVELS). Every texture inside the chassis wears its frame's
-- angle mask. Health reaches only SetMinMaxValues and SetValue; every
-- place that follows it anchors to a fill texture, so a secret value never meets arithmetic.

-- A color { r, g, b } or a client color object (a curve's answer, maybe secret) as r, g, b.
-- The channels go only to setters.
local channels = Style.Channels

-- The material's levels from the bar's own L: over it the clip, the overlay and the flash; under
-- it the collar (slice 4) and, a level further down, the soft outlines, the shadow under the bloom
-- by sublevel. None goes below 0. A material's own m.underLevel, when set, replaces under: its
-- owner stands the bar higher over its frame and keeps the soft outlines where they were.
Render.MATERIAL_LEVELS = { clip = 1, overlay = 2, flash = 3, collar = -1, under = -2 }
Render.SOFT_SUBLEVEL = { shadow = -1, bloom = 1 }

local function materialLevels(m)
    local L, V = m.bar:GetFrameLevel() or 0, Render.MATERIAL_LEVELS
    m.past:SetFrameLevel(L + V.clip)
    m.view.layer:SetFrameLevel(L + V.overlay)
    m.flash.view.layer:SetFrameLevel(L + V.flash)
    m.under:SetFrameLevel(math.max(0, L + (m.underLevel or V.under)))
    if m.accents then m.accents.frame:SetFrameLevel(L + V.clip) end
    if m.print then m.print.frame:SetFrameLevel(L + V.clip) end
    if m.flagged then m.flagged.view.layer:SetFrameLevel(L + V.overlay) end
end

-- == The shell: the pieces a material and a housing share ==
--
-- A shell s is a table with host (the frame its geometry is measured on), mirror (the angle at
-- the top right), masks (the angle masks inside the chassis), under and underMask (the soft
-- outlines' frame and its outside mask), bloom and shadow (soft layers), and view (the overlay
-- view its strokes draw on). Render.Material and Render.Housing each build one and paint it
-- through these functions. A shell may also have shape (Construct.Ends, in px), and tails and
-- tailUnder, the masks over the other end for the shape's second cut.

-- Anchors mask mk over host's angled end: the left, or the right when mirror, inset px in from
-- that side (Construct.Insets; 0 when left out).
local function anchorAngle(mk, host, mirror, inset)
    local top, bottom = mirror and "TOPRIGHT" or "TOPLEFT", mirror and "BOTTOMRIGHT" or "BOTTOMLEFT"
    local x = 0
    if (inset or 0) > 0 then x = Geometry.Px(host, mirror and -inset or inset) end
    mk:ClearAllPoints()
    mk:SetPoint(top, host, top, x, 0)
    mk:SetPoint(bottom, host, bottom, x, 0)
end

-- A mask on owner over host's angled end, worn by each of textures (kept as mk.worn). angled false: the shell's masks are off, and
-- wearAngles puts this one on with them.
local function angleMask(owner, host, textures, mirror, inset, angled)
    local mk = owner:CreateMaskTexture()
    anchorAngle(mk, host, mirror, inset)
    mk:SetTexture(WHITE, "CLAMP", "CLAMP")
    if angled ~= false then
        for _, t in ipairs(textures) do t:AddMaskTexture(mk) end
    end
    mk.worn = textures
    return mk
end

-- Whether t wears its angle mask now: a material's glow quads follow its glow switch.
local function wearsAngle(s, t)
    if s.glowMasked == false and s.glow then
        for _, g in ipairs(s.glow) do if g == t then return false end end
    end
    return true
end

-- Runs f(...) under PenUltimate UI's guard: whether it ran to its end, then its results. An error
-- is reported once. It calls no Daylight UI helper, since the window dressing draws housings and
-- must run without DUI.SafeReturn (Daylight.Windows.Guard).
local function protect(f, ...)
    local W = ns.Daylight and ns.Daylight.Windows
    if W and W.Guard then return W.Guard(f, ...) end
    return true, f(...)
end

-- Whether texture t wears mask mk, as the client reports it; nil when it cannot say.
local function wearing(t, mk)
    if not (t.GetNumMaskTextures and t.GetMaskTexture) then return nil end
    local n = t:GetNumMaskTextures()
    if type(n) ~= "number" or secret(n) then return nil end
    for i = 1, n do
        local m = t:GetMaskTexture(i)
        if secret(m) then return nil end
        if m == mk then return true end
    end
    return false
end

-- Puts mask mk on texture t (on) or takes it off, guarded. Whether t ends in that state: an
-- add or remove that raised counts as done when the client shows it took, so a call that
-- raised after it worked is never made twice.
local function turnMask(t, mk, on)
    if protect(on and t.AddMaskTexture or t.RemoveMaskTexture, t, mk) then return true end
    return wearing(t, mk) == on
end

-- Puts the shell's angle and tail masks on the textures that wear them (on), or takes them off
-- for a release, so pooled art carries no mask while it waits. s.odd holds the pairs whose state
-- is not s.angled's: an add or remove that failed, or a mask wearOne did not get on. A pass
-- tries every pair, reports an error and keeps the pairs that failed in s.odd, so the next pass
-- puts each right and no texture is given a mask twice. An odd pair already in its state is
-- left alone. Returns whether every pair took its state.
local NO_TAILS = {}
local function wearAngles(s, on)
    if (s.angled ~= false) == on and not s.odd then return true end
    local turn, odd = (s.angled ~= false) ~= on, s.odd
    s.angled, s.odd = on, nil
    local bad
    for _, list in ipairs({ s.masks, s.tails or NO_TAILS }) do
        for _, mk in ipairs(list) do
            local o = odd and odd[mk]
            for _, t in ipairs(mk.worn) do
                local was = o and o[t] or false
                if wearsAngle(s, t) and turn ~= was
                    and not (was and wearing(t, mk) == on) and not turnMask(t, mk, on) then
                    bad = bad or {}
                    bad[mk] = bad[mk] or {}
                    bad[mk][t] = true
                end
            end
        end
    end
    s.odd = bad
    return bad == nil
end

-- Lists texture t as wearing shell s's mask mk and puts the mask on it while the shell's masks
-- are on. The add runs guarded: one that failed is reported and its pair kept in s.odd, so the
-- next wearAngles puts it on. The pair is listed first, so a later pair is never left out.
-- Returns whether the mask went on (true while the masks are off).
local function wearOne(s, mk, t)
    mk.worn[#mk.worn + 1] = t
    if s.angled == false then return true end
    if turnMask(t, mk, true) then return true end
    local odd = s.odd or {}
    odd[mk] = odd[mk] or {}
    odd[mk][t] = true
    s.odd = odd
    return false
end

-- A soft outline (Construct.SoftOutline) on the shell's under frame, its textures at sublevel
-- sub, each wearing the angle's outside mask.
local function softLayer(s, sub)
    return { m = s, sub = sub, pool = {}, used = 0, on = false }
end

-- Builds the shell's under frame beside host (its parent's child, so the parent's fade and
-- alpha reach it), or inside parent when given, its outside mask, white past its own rect, and
-- the bloom and shadow layers.
local function softUnder(s, host, parent)
    local under = CreateFrame("Frame", nil, parent or host:GetParent() or host)
    under:SetAllPoints(host)
    under:EnableMouse(false)
    under:Hide()
    local mk = under:CreateMaskTexture()
    mk:SetTexture(WHITE, "CLAMPTOWHITE", "CLAMPTOWHITE")
    anchorAngle(mk, host, s.mirror, s.inset)
    s.under, s.underMask = under, mk
    s.bloom = softLayer(s, Render.SOFT_SUBLEVEL.bloom)
    s.shadow = softLayer(s, Render.SOFT_SUBLEVEL.shadow)
end

-- Draws layer's soft outline of the W by H px chassis cut by a cut px angle, grown by spread px,
-- blurred to a spread of sigma px, moved x, y px (y down), in color c (maybe a secret color
-- object; only setters take it) at alpha a. The pieces are placed again only when the shape,
-- the side of the angle or the size of a px changes; sigma or alpha 0 hides it.
local function paintSoft(layer, W, H, cut, sigma, spread, x, y, c, a)
    local m = layer.m
    local on = W ~= nil and type(sigma) == "number" and sigma > 0 and type(a) == "number" and a > 0
    if on then
        local key = table.concat({ W, H, cut, sigma, spread, x, y, Geometry.Px(m.host, 1), tostring(m.mirror),
            Construct.ShapeKey(m.shape) }, ":")
        if layer.key ~= key then
            local pieces = Construct.SoftOutline(W, H, cut, sigma, x, y, spread, m.mirror, m.shape) or {}
            for i, p in ipairs(pieces) do
                local t = layer.pool[i]
                if not t then
                    t = m.under:CreateTexture(nil, "BACKGROUND", nil, layer.sub)
                    layer.pool[i] = t
                end
                if not t.masked then
                    t:AddMaskTexture(m.underMask)
                    t.masked = true
                end
                if m.tailUnder and not t.tailMasked then
                    t:AddMaskTexture(m.tailUnder)
                    t.tailMasked = true
                end
                local S = Media.SHAPES
                t:SetTexture(p.kind == "corner" and S.softWedge[p.wedge] or p.kind == "edge" and S.softEdge or WHITE,
                    "CLAMP", "CLAMP")
                t:ClearAllPoints()
                Geometry.At(t, m.host, p.x, p.y, p.w, p.h)
                t:SetTexCoord(unpack(p.coords))
            end
            for i = #pieces + 1, #layer.pool do layer.pool[i]:Hide() end
            layer.used, layer.key, layer.placed = #pieces, key, true
        end
        local plainColor = type(c) == "table" and not c.GetRGB
        local tint = plainColor and table.concat({ c[1], c[2], c[3], a }, ":") or nil
        if tint == nil or tint ~= layer.tint or layer.placed then
            local r, g, b = channels(c)
            for i = 1, layer.used do
                local t = layer.pool[i]
                t:SetVertexColor(r, g, b, a)
                t:Show()
            end
            layer.tint, layer.placed = tint, false
        end
    else
        for i = 1, #layer.pool do layer.pool[i]:Hide() end
        layer.used, layer.key, layer.tint = 0, nil, nil
    end
    layer.on = on
    m.under:SetShown(m.bloom.on or m.shadow.on)
end

-- A soft layer's sigma in px: the source's stdDeviation v in reference px, drawn with the
-- browser's spread (Construct.BlurSigma), times k px per reference px. 0 when v is not above 0.
local function softSigma(v, k)
    return type(v) == "number" and v > 0 and Construct.BlurSigma(v) * k or 0
end

-- Paints the shell's bloom and shadow from resolved values in reference px, times k: bloom
-- { color, alpha, sigma, spread } unmoved, shadow { color, alpha, sigma, spread, x, y } moved
-- x right and y up.
local function paintSofts(s, W, H, cut, k, bloom, shadow)
    paintSoft(s.bloom, W, H, cut, softSigma(bloom.sigma, k), bloom.spread * k, 0, 0, bloom.color, bloom.alpha)
    paintSoft(s.shadow, W, H, cut, softSigma(shadow.sigma, k), shadow.spread * k, shadow.x * k, -shadow.y * k,
        shadow.color, shadow.alpha)
end

-- Hides the shell's bloom and shadow and forgets their place, keeping the pooled pieces with
-- their outside mask taken off.
local function softAway(s)
    for _, layer in ipairs({ s.bloom, s.shadow }) do
        for i = 1, #layer.pool do
            local t = layer.pool[i]
            t:Hide()
            if t.masked then
                t:RemoveMaskTexture(s.underMask)
                t.masked = false
            end
            if t.tailMasked then
                t:RemoveMaskTexture(s.tailUnder)
                t.tailMasked = false
            end
        end
        layer.on, layer.used, layer.key, layer.tint = false, 0, nil, nil
    end
    s.under:Hide()
end

-- The slant image for an angle on the right or left end, cutting the top or bottom corner: the
-- chassis's side (inside) or the angle's outside (out), n texels square.
local function slantImage(right, top, out, n)
    local S = Media.SHAPES
    local set
    if top then
        set = out and (right and S.slantOutMirror or S.slantOut) or (right and S.slantMirror or S.slant)
    else
        set = out and (right and S.slantOutBR or S.slantOutBL) or (right and S.slantBR or S.slantBL)
    end
    return set[n]
end

-- Sets masks (the inside ones) and under (the outside one, maybe nil) for a cut px angle on an
-- H px tall chassis's right or left end, cutting its top or bottom corner: the slant image that
-- keeps about a texel a pixel, 2 x cut wide; cut 0 sets them solid. A corner cut (corner) sets
-- each on that corner alone, 2 x cut wide and cut tall, white past its rect, so the slant runs
-- cut px along both sides, a fraction of a px too. Each returns false when the client refused a
-- mask's image.
local function layCorner(host, masks, under, cut, right, top)
    local n = cut > 0 and Construct.SlantSize(2 * cut)
    local point = (top and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT")
    local w, h = Geometry.Px(host, 1), Geometry.Px(host, 0.5)
    if cut > 0 then w, h = Geometry.Px(host, 2 * cut), Geometry.Px(host, cut) end
    local ok = true
    local function lay(mk, out)
        mk:ClearAllPoints()
        mk:SetPoint(point, host, point, 0, 0)
        mk:SetSize(w, h)
        if mk:SetTexture(n and slantImage(right, top, out, n) or WHITE, "CLAMPTOWHITE", "CLAMPTOWHITE") == false then
            ok = false
        end
    end
    for _, mk in ipairs(masks) do lay(mk, false) end
    if under then lay(under, true) end
    return ok
end

local function layMasks(host, masks, under, cut, H, right, top, corner)
    if corner then return layCorner(host, masks, under, cut, right, top) end
    local n = cut > 0 and H and Construct.SlantSize(math.max(2 * cut, H))
    local maskW = Geometry.Px(host, math.max(2 * cut, 1))
    local ok = true
    for _, mk in ipairs(masks) do
        if mk:SetTexture(n and slantImage(right, top, false, n) or WHITE, "CLAMP", "CLAMP") == false then ok = false end
        mk:SetWidth(maskW)
    end
    if under then
        if under:SetTexture(n and slantImage(right, top, true, n) or WHITE, "CLAMPTOWHITE", "CLAMPTOWHITE") == false then
            ok = false
        end
        under:SetWidth(maskW)
    end
    return ok
end

-- Sets the shell's angle masks and outside mask for a cut px angle on an H px tall chassis, and
-- its tail masks for the shape's second cut. The cut and height are kept (s.laidCut, s.laidH), so
-- a mask made after the paint is laid the same. Returns false when the client refused a mask's
-- image.
local NO_SHAPE = {}
local function layAngle(s, cut, H)
    local shape = s.shape or NO_SHAPE
    s.laidCut, s.laidH = cut, H
    local ok = layMasks(s.host, s.masks, s.underMask, cut, H, s.mirror, shape.lean ~= "bottom", shape.corner)
    if not s.tails then return ok end
    local tail = shape.tail or NO_SHAPE
    return layMasks(s.host, s.tails, s.tailUnder, tail.cut or 0, H, not s.mirror, tail.lean == "top", shape.corner)
        and ok
end

-- Colors the well texture t c ({ r, g, b }) at alpha a; 0 hides it.
local function paintWell(t, c, a)
    t:SetVertexColor(c[1], c[2], c[3], a)
    t:SetShown(a > 0)
end

local NO_IDENTITY = { kind = "none", weight = 0, alpha = 0, inset = 0 }

-- Draws the shell's strokes on its view (Construct.MaterialStrokes) for a W by H px chassis cut
-- by a cut px angle: border { size, alpha } and identity { kind, weight, alpha, inset, span } (nil:
-- none), all in px, in colors { matBorder, matIdentity } ({ r, g, b }). The list is built again
-- only when its geometry or alphas change, and drawn again only when the list, the colors or the
-- size of a px change. With no size, the view is emptied.
-- == A box on the screen's own edge ==
--
-- A border's left and top sides lie on the pixel before the box (Construct.Settle), which is off the screen when the box touches the
-- screen's left or top edge. A watched region says so, and its border's builder lays those sides on the screen (Construct.ScreenBand).
--
-- Nothing is ever anchored to the region or its window. The client puts a window being dragged, and the game's loot window at the mouse, in
-- an anchor family of its own, and a frame anchored to both that window and UIParent then breaks it: the dragged window vanished, the loot
-- window could not be placed. So its place is read at each paint, and again once whatever it hangs on was placed or let go.

do
-- A refusal of the client's ends the read and nothing else, so it is not reported.
local function refused() end

local screens = setmetatable({}, { __mode = "k" })  -- region -> { at = the sides last drawn for, moved }
local heard = setmetatable({}, { __mode = "k" })    -- a window whose places are followed -> the regions on it

-- Which sides of region lie on the screen's edge: "t", "l", "tl", or nil (none, or a place that cannot be read).
local function sidesOf(region)
    local l, _, t = Geometry.ScreenRect(region)
    local ul, _, ut = Geometry.ScreenRect(UIParent)
    if not (l and ul) then return nil end
    local left, top = math.abs(l - ul) < 0.5, math.abs(t - ut) < 0.5
    return left and (top and "tl" or "l") or top and "t" or nil
end

local function read(region)
    local ok, at = xpcall(sidesOf, refused, region)
    return ok and at or nil
end

-- The same for a region of Render.WatchScreen's now, nil for any other.
function Render.AtScreen(region)
    local r = screens[region]
    if not r then return nil end
    r.at = read(region)
    return r.at
end

-- What region lies in and hangs on, up to UIParent: a list of the frames, or nil when the game named one of them or none has an addon's
-- global name. The game's windows get no hook.
local function windows(region)
    local seen, list, named = { [UIParent] = true }, {}, false
    local function walk(f)
        if f == nil or seen[f] then return true end
        seen[f] = true
        list[#list + 1] = f
        local name = f:GetName()
        if name and _G[name] == f then
            if issecurevariable(_G, name) and not name:find("^DaylightUI") and not name:find("^PenUltimateUI") then return false end
            named = true
        end
        for i = 1, f:GetNumPoints() do
            if not walk((select(2, f:GetPoint(i)))) then return false end
        end
        return walk(f:GetParent())
    end
    return walk(region) and named and list or nil
end

local asked, queued = {}, false

local function settle()
    local list = asked
    asked, queued = {}, false
    for region in pairs(list) do
        local r = screens[region]
        if r.at ~= read(region) then ns.Daylight.Run(r.moved) end
    end
end

-- The regions on window f are read on the next frame.
local function placed(f)
    for region in pairs(heard[f]) do asked[region] = true end
    if queued then return end
    queued = true
    C_Timer.After(0, settle)
end

local function follow(f, region)
    if not heard[f] then
        heard[f] = setmetatable({}, { __mode = "k" })
        hooksecurefunc(f, "SetPoint", placed)
        if f.StopMovingOrSizing then hooksecurefunc(f, "StopMovingOrSizing", placed) end
    end
    heard[f][region] = true
end

-- Keeps region's border right on the screen's edge from now on. moved(): the border must be laid again (nil: for a region inside a game
-- window, which is read at each paint alone).
function Render.WatchScreen(region, moved)
    if screens[region] then return end
    screens[region] = { moved = moved }
    if not moved then return end
    local ok, list = xpcall(windows, refused, region)
    for _, f in ipairs(ok and list or {}) do follow(f, region) end
end
end

local function paintStrokes(s, W, H, cut, border, identity, colors)
    if not W then
        if s.drawnKey ~= "" then
            Render.Execute(s.view, {})
            s.drawnKey = ""
        end
        return
    end
    local id = identity or NO_IDENTITY
    local w, h = math.floor(W + 0.5), math.floor(H + 0.5)
    local key = table.concat({ w, h, cut, border.size, border.alpha, id.kind, id.weight, id.alpha, id.inset,
        tostring(id.span), tostring(s.mirror), Construct.ShapeKey(s.shape), s.screen }, ":")
    if s.strokeKey ~= key then
        s.strokes = Construct.MaterialStrokes(w, h, cut, { host = s.view.id, prefix = s.prefix, border = border,
            identity = id, mirror = s.mirror, shape = s.shape, screen = s.screen })
        if s.strokeLayer then
            for _, it in ipairs(s.strokes) do it.layer = s.strokeLayer end
        end
        s.strokeKey = key
    end
    local list = s.strokes
    list.mode, list.colors = "owner", colors
    list.pinW, list.pinAt = s.pinAt and w or nil, s.pinAt
    list.pinH, list.pinAtY = s.pinAtY and h or nil, s.pinAtY
    local bc = colors.matBorder
    local ic = colors.matIdentity or bc

    -- A color object may be secret, so its strokes are drawn at each paint.

    if bc.GetRGB or ic.GetRGB then
        Render.Execute(s.view, list)
        s.drawnKey = nil
        return
    end
    local drawn = table.concat({ key, Geometry.Px(s.host, 1), bc[1], bc[2], bc[3], ic[1], ic[2], ic[3],
        tostring(s.pinAt), tostring(s.pinAtY) }, ":")
    if s.drawnKey ~= drawn then
        Render.Execute(s.view, list)
        s.drawnKey = drawn
    end
end

-- A bloom and shadow host for a square body that is not a material (the experience bar): the
-- shell's under frame and soft layers, built inside frame so they take frame's fade. Its
-- outside mask is clear, since the body has no angle.
function Render.SoftHost(frame)
    local s = { host = frame, mirror = false, masks = {} }
    softUnder(s, frame, frame)
    layAngle(s, 0)
    return s
end

-- Draws a soft host's layer (host.bloom or host.shadow) around a W by H px square body, under
-- frame's own children: o { sigma, spread, x, y (px, y down), color { r, g, b }, alpha }.
-- Sigma or alpha 0 hides it.
function Render.SoftPaint(layer, W, H, o)
    local s = layer.m
    s.under:SetFrameLevel(s.host:GetFrameLevel())
    paintSoft(layer, W, H, 0, o.sigma, o.spread or 0, o.x or 0, o.y or 0, o.color, o.alpha)
end

-- Hides a soft host's bloom and shadow, keeping their pooled pieces with the outside mask off.
function Render.SoftAway(s)
    softAway(s)
end

-- An invisible status bar on bar, 0 to 1, whose fill other pieces anchor to.
local function helperBar(bar)
    local s = CreateFrame("StatusBar", nil, bar)
    s:SetStatusBarTexture(WHITE)
    s:SetMinMaxValues(0, 1)
    s:SetValue(0)
    s:SetAlpha(0)
    return s
end

-- Draws a split text's copies again for a new fill origin (Render.TextSplit).
local splitOrigin

-- Lays the material's fill origin: the bar and its two helpers fill from the right when right,
-- and the Both split, the Both pieces and the clip past the fill anchor to match. The helpers'
-- free edges move with the fill; nothing reads a width.
local function layOrigin(m, right)
    local L, R = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
    if right or m.fillRight ~= nil then
        m.bar:SetReverseFill(right)
        m.split:SetReverseFill(right)
        m.ghostBar:SetReverseFill(right)
    end
    m.fillRight = right
    splitOrigin(m.bar)
    local split, fill, edge = m.split, m.fill, m.split:GetStatusBarTexture()
    split:ClearAllPoints()
    split:SetPoint("TOP" .. L, m.bar, "TOP" .. L, 0, 0)
    split:SetPoint("BOTTOM" .. L, m.bar, "BOTTOM" .. L, 0, 0)
    m.lo:ClearAllPoints()
    m.lo:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    m.lo:SetPoint("BOTTOMRIGHT", edge, "BOTTOM" .. R, 0, 0)
    m.hi:ClearAllPoints()
    m.hi:SetPoint("TOPLEFT", edge, "TOP" .. R, 0, 0)
    m.hi:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    m.past:ClearAllPoints()
    m.past:SetPoint("TOP" .. L, fill, "TOP" .. R, 0, 0)
    m.past:SetPoint("BOTTOM" .. R, m.bar, "BOTTOM" .. R, 0, 0)
end

-- Puts the material's angle on the right end when mirror, else the left: its masks, its outside
-- mask, and the tail masks on the other end.
local function laySide(m, mirror)
    m.mirror = mirror
    for _, mk in ipairs(m.masks) do anchorAngle(mk, m.bar, mirror) end
    anchorAngle(m.underMask, m.bar, mirror)
    for _, mk in ipairs(m.tails or {}) do anchorAngle(mk, m.bar, not mirror) end
    if m.tailUnder then anchorAngle(m.tailUnder, m.bar, not mirror) end
end

-- The accent frame's named textures (the lead's glow quads are a.quads, listed with the edge in
-- a.lead).
local ACCENT_KEYS = { "edge", "hatch", "fault", "flagLo", "flagHi" }

-- Makes the material's tail masks, on the end the angle is not, the first time a shape has a
-- second cut: one more mask on each frame's chassis textures. The glow quads wear theirs as the
-- glow switch says; the soft pieces take the tail's outside mask when paintSoft places them.
local function materialTails(m)
    local right = not m.mirror
    m.tails = {
        angleMask(m.bar, m.bar, { m.well, m.fill, m.lo, m.hi }, right, nil, m.angled),
        angleMask(m.past, m.bar, { m.ghost }, right, nil, m.angled),
        angleMask(m.over, m.bar, { m.grain }, right, nil, m.angled),
    }
    for _, set in pairs(m.classes or {}) do
        for _, t in pairs(set.layers) do wearOne(m, m.tails[1], t) end
    end
    local clip = m.tails[2]
    clip.worn = { m.ghost, m.glow[1], m.glow[2], m.glow[3] }
    if m.glowMasked and m.angled ~= false then for _, t in ipairs(m.glow) do t:AddMaskTexture(clip) end end
    local mk = m.under:CreateMaskTexture()
    mk:SetTexture(WHITE, "CLAMPTOWHITE", "CLAMPTOWHITE")
    anchorAngle(mk, m.bar, right)
    m.tailUnder = mk
    local a = m.accents
    if a then
        local made, seen = {}, {}
        local function add(t) if t and not seen[t] then made[#made + 1], seen[t] = t, true end end
        for _, key in ipairs(ACCENT_KEYS) do add(a[key]) end
        for _, t in ipairs(a.lead) do add(t) end
        a.tail = angleMask(a.frame, m.bar, made, right, nil, m.angled)
        m.tails[#m.tails + 1] = a.tail
    end
end

-- == Accents: the leading glow and edge, a hatch and a fault line (the cast, p1-cast) ==
--
-- A clipping frame over the bar at the clip's level, with its own angle and tail masks in the
-- material's lists, so the side, the cut and a release move them with the rest. Made on the
-- first paint that asks for an accent; each texture on the first paint that draws it.

-- Add a frame's textures to the material. A channel's ticks can arrive
-- after the first paint and share a growing list across both ends.
function Render.MaterialClip(m, frame, textures, both)
    local mask = angleMask(frame, m.bar, textures, m.mirror, nil, m.angled)
    m.masks[#m.masks + 1] = mask
    if both then
        if not m.tails then materialTails(m) end
        local tail = angleMask(frame, m.bar, textures, not m.mirror, nil, m.angled)
        m.tails[#m.tails + 1] = tail
        local shape = m.flashShape
        if shape then layAngle(m, shape[3], shape[2]) elseif m.laidCut then layAngle(m, m.laidCut, m.laidH) end
        return mask, tail
    end
    if m.laidCut then layAngle(m, m.laidCut, m.laidH) end
    return mask
end

-- Texture t, drawn over the whole bar at the bar's own level, wears both of material m's angles.
function Render.MaterialWear(m, t)
    if not m.tails then materialTails(m) end
    wearOne(m, m.masks[1], t)
    wearOne(m, m.tails[1], t)
end

local function accentFrame(m)
    local a = m.accents
    if a then return a end
    local f = CreateFrame("Frame", nil, m.bar)
    f:SetAllPoints(m.bar)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    a = { frame = f, lead = {}, quads = {} }
    a.mask = Render.MaterialClip(m, f, {})
    if m.tails then
        a.tail = angleMask(f, m.bar, {}, not m.mirror)
        m.tails[#m.tails + 1] = a.tail
    end
    m.accents = a
    f:SetFrameLevel((m.bar:GetFrameLevel() or 0) + Render.MATERIAL_LEVELS.clip)
    return a
end

-- A texture on the accent frame, wearing its angle and tail masks.
local function accentTex(m, a, layer, sub)
    local t = a.frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(WHITE)
    for _, mk in ipairs({ a.mask, a.tail or false }) do
        if mk then
            mk.worn[#mk.worn + 1] = t
            if m.angled ~= false then t:AddMaskTexture(mk) end
        end
    end
    return t
end

local function accentNamed(m, a, key, sub)
    if not a[key] then a[key] = accentTex(m, a, "ARTWORK", sub) end
    return a[key]
end

-- The leading glow (three quads, Construct.LeadGlow, Media.SHAPES.leadGlow) and its edge, centered
-- on the fill's free end: right is the fill growing from the right. lead: { color, glow, glowAlpha,
-- edgeColor (color when nil), edge, edgeAlpha } in reference px times k; nil, a size or an alpha
-- of 0 hides its piece. The quads keep slots 1 to 3 of a.quads and the edge a.edge, whichever is
-- made first; a.lead lists the pieces made, quads first.
local function listLead(a)
    local list = {}
    for i = 1, 3 do if a.quads[i] then list[#list + 1] = a.quads[i] end end
    if a.edge then list[#list + 1] = a.edge end
    a.lead = list
end

local function paintLead(m, a, lead, H, k, right)
    local fill, bar = m.fill, m.bar
    local q = lead and H and Construct.LeadGlow(lead.glow, H, k) or nil
    local on = q ~= nil and (lead.glowAlpha or 0) > 0
    local Rt = right and "LEFT" or "RIGHT"
    for i = 1, 3 do
        local t = a.quads[i]
        if on and not t then
            t = accentTex(m, a, "ARTWORK", 2)
            t:SetTexture(Media.SHAPES.leadGlow, "CLAMP", "CLAMP")
            a.quads[i] = t
            listLead(a)
        end
        if t then
            local quad = on and q.quads[i]
            if quad and quad.h > 0 then
                t:ClearAllPoints()
                t:SetPoint("TOP", fill, "TOP" .. Rt, 0, -Geometry.Px(bar, quad.y))
                t:SetSize(Geometry.Px(bar, q.w), Geometry.Px(bar, quad.h))
                t:SetTexCoord(0, 1, quad.v0, quad.v1)
                local c = lead.color
                t:SetVertexColor(c[1], c[2], c[3], lead.glowAlpha)
                t.rgb, t.alpha, t.on = c, lead.glowAlpha, true
            else
                t.on = false
            end
        end
    end
    local edgeOn = lead ~= nil and (lead.edge or 0) > 0 and (lead.edgeAlpha or 0) > 0
    if edgeOn or a.edge then
        local made = a.edge ~= nil
        local t = accentNamed(m, a, "edge", 3)
        if not made then listLead(a) end
        if edgeOn then
            t:ClearAllPoints()
            t:SetPoint("TOP", fill, "TOP" .. Rt, 0, 0)
            t:SetPoint("BOTTOM", fill, "BOTTOM" .. Rt, 0, 0)
            t:SetWidth(Geometry.Px(bar, lead.edge * k))
            local c = lead.edgeColor or lead.color
            t:SetVertexColor(c[1], c[2], c[3], lead.edgeAlpha)
            t.rgb, t.alpha, t.part = c, lead.edgeAlpha, "edge"
        end
        t.on = edgeOn
    end
end

-- The hatch over the whole chassis W by H px: Media.SHAPES.hatch tiled from the chassis's top
-- left at Construct.HatchPeriod's size. hatch: { color, alpha, pitch } (pitch reference px).
-- A texture has one alpha: its color's and SetAlpha's overwrite each other.
local function paintHatch(m, a, hatch, W, H, k)
    local on = hatch ~= nil and W ~= nil and (hatch.alpha or 0) > 0 and (hatch.pitch or 0) > 0
    a.hatchOn = on
    if not on then
        if a.hatch then a.hatch:Hide() end
        return
    end
    local t = accentNamed(m, a, "hatch", 4)
    local pw, ph = Construct.HatchPeriod(hatch.pitch * k)
    t:SetTexture(Media.SHAPES.hatch, "REPEAT", "REPEAT")
    t:ClearAllPoints()
    t:SetAllPoints(m.bar)
    t:SetTexCoord(0, W / pw, hatch.flip and H / ph or 0, hatch.flip and 0 or H / ph)
    local c = hatch.color
    t:SetVertexColor(c[1], c[2], c[3], hatch.alpha)
    a.hatchAlpha = hatch.alpha
    t:Show()
end

-- The fault line on a W by H px chassis (Construct.FaultLine). fault: { color, alpha, width,
-- inset, bottom } in reference px.
local function paintFault(m, a, fault, W, H, k)
    local r = fault and W and Construct.FaultLine(W, H, k, fault) or nil
    if not r or (fault.alpha or 0) <= 0 then
        if a.fault then a.fault:Hide() end
        return
    end
    local t = accentNamed(m, a, "fault", 5)
    t:ClearAllPoints()
    Geometry.At(t, a.frame, r.x, r.y, r.w, r.h)
    local c = fault.color
    t:SetVertexColor(c[1], c[2], c[3], fault.alpha)
    t:Show()
end

-- Cuts the hatch of combo pieces t to its track's lean, cut px over H px.
function Render.ComboHatchCut(t, cut, H)
    local mk = t.hatchCut
    if not mk then
        mk = { angleMask(t.lit, t.hatch, { t.hatch }, false), angleMask(t.lit, t.hatch, { t.hatch }, true) }
        t.hatchCut = mk
    end
    layMasks(t.lit, { mk[1] }, nil, cut, H, false, true)
    layMasks(t.lit, { mk[2] }, nil, cut, H, true, false)
end

-- == Ink: the comic look's outlines, plate and dots ==
--
-- An outline is one texture an edge (Construct.InkRing), its four corners moved to the edge's own.
-- Every corner hangs from the nearest corner of its region, so an outline follows a region that
-- grows. Its image has soft edges (Media.SHAPES.line), since the client smooths no angled edge.

local softEnds

do

-- Texture t drawn where its corners are. The client puts a texture's own box on whole px before it moves the corners, so neighboring
-- edges of an outline parted at a corner, and a slow slope ran in steps.
function Render.Unsnapped(t)
    t:SetSnapToPixelGrid(false)
    t:SetTexelSnappingBias(0)
    return t
end

-- Gives texture t the picture of a line, file made for n px (Media.Nearest of Media.SHAPES.line). The picture has a soft px past each edge.
function Render.LineArt(t, file, n)
    if t.wide == n then return end
    t.wide = n
    t:SetTexture(file, "CLAMP", "CLAMP")
end

-- An outline on frame host, in layer at sublevel sub (its class color at the next one; Render.InkPaint).
function Render.Ink(host, layer, sub)
    return { host = host, layer = layer or "ARTWORK", sub = sub or 2, quads = {} }
end

-- Whether two lists of numbers as long as each other are the same, but for less than off.
local function alike(a, b, off)
    for i = 1, #b do
        local d = a[i] - b[i]
        if d > off or d < -off then return false end
    end
    return true
end

-- Sets texture t to quad q on region at (W by H px): its corners in px from at's top left, y down. keep: nothing else places t, so it is
-- left alone while its corners hang within a 50th of a px of where they did, as most do when at grows.
local function inkQuad(t, at, W, H, q, unit, keep)
    local ul, ll, ur, lr
    if q[5] then
        local up = q[1][2] > q[2][2]
        ul, ll, ur, lr = q[up and 2 or 4], q[up and 1 or 3], q[up and 3 or 1], q[up and 4 or 2]
    else
        if q[1][1] < q[2][1] then ul, ur, lr, ll = q[1], q[2], q[3], q[4] else ur, ul, ll, lr = q[4], q[3], q[2], q[1] end
    end
    local ax, ay, bx, by, cx, cy, dx, dy = ul[1], ul[2], ll[1], ll[2], ur[1], ur[2], lr[1], lr[2]
    local mx, my = W / 2, H / 2
    local right0, right1 = (ax + bx) / 2 > mx, (cx + dx) / 2 > mx
    local low0, low1 = (ay + cy) / 2 > my, (by + dy) / 2 > my

    -- Each corner from the side of at it hangs on, in units, y up.

    local x0, x1, y0, y1 = right0 and W or 0, right1 and W or 0, low0 and H or 0, low1 and H or 0
    ax, bx, cx, dx = (ax - x0) * unit, (bx - x0) * unit, (cx - x1) * unit, (dx - x1) * unit
    ay, by, cy, dy = (y0 - ay) * unit, (y1 - by) * unit, (y0 - cy) * unit, (y1 - dy) * unit
    local l, r, top, bottom = math.min(ax, bx), math.max(cx, dx), math.max(ay, cy), math.min(by, dy)
    if right0 == right1 then r = math.max(r, l + unit) end
    if low0 == low1 then bottom = math.min(bottom, top - unit) end
    local hang = keep and { (q[5] and 16 or 0) + (right0 and 8 or 0) + (right1 and 4 or 0) + (low0 and 2 or 0) + (low1 and 1 or 0), l, top, r, bottom,
        ax, ay, bx, by, cx, cy, dx, dy } or nil
    if hang and t.hang and t.hangAt == at and alike(t.hang, hang, unit / 50) then return end
    t.hang, t.hangAt = hang, at
    if q[5] then t:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1) else t:SetTexCoord(0, 1, 0, 1) end
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", at, (low0 and "BOTTOM" or "TOP") .. (right0 and "RIGHT" or "LEFT"), l, top)
    t:SetPoint("BOTTOMRIGHT", at, (low1 and "BOTTOM" or "TOP") .. (right1 and "RIGHT" or "LEFT"), r, bottom)
    t:SetVertexOffset(1, ax - l, ay - top)
    t:SetVertexOffset(2, bx - l, by - bottom)
    t:SetVertexOffset(3, cx - r, cy - top)
    t:SetVertexOffset(4, dx - r, dy - bottom)
end

-- Sets texture t to the quad of corners pts, top left, bottom left, top right and bottom right as its picture has them: px from region at's
-- top left, y down. unit: a px in the texture's units. For what moves: no corner hangs on a far side of at.
function Render.Quad(t, at, pts, unit)
    if t.quadAt ~= at or t.quadUnit ~= unit then
        t.quadAt, t.quadUnit = at, unit
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", at, "TOPLEFT", 0, 0)
        t:SetSize(unit, unit)
    end
    for i, p in ipairs(pts) do t:SetVertexOffset(i, (p[1] - (i > 2 and 1 or 0)) * unit, ((i % 2 == 0 and 1 or 0) - p[2]) * unit) end
end

-- Gives texture t two soft ends, w px apart once its corners stand a px past them on each side.
function softEnds(t, w)
    local file, n = Media.Nearest(Media.SHAPES.soft, w + 2)
    if t.softEnds ~= n then
        t.softEnds = n
        t:SetTexture(file, "CLAMP", "CLAMP")
    end
    local from = ((w + 2) / n - 1) / w
    t:SetTexCoord(from, 1 - from, 0, 1)
end

-- Sets fill t to q on region at, as inkQuad does, with its two slanted ends smooth: for one with no line along them.
local function softQuad(t, at, W, H, q, unit)
    inkQuad(t, at, W, H, { { q[1][1] - 1, q[1][2] }, { q[2][1] + 1, q[2][2] }, { q[3][1] + 1, q[3][2] }, { q[4][1] - 1, q[4][2] } }, unit)
    softEnds(t, math.max(1, q[2][1] - q[1][1]))
end

Render.SoftQuad = softQuad

-- Lays texture t of frame host over the four corners pts (top left, top right, bottom right, bottom left; px from region at's top left, y
-- down; at is W by H px). Each corner hangs from at's nearest side, so the shape follows at as it grows. box: where t's picture lies, { x, y,
-- w, h } in the same px, w or h below 0 to turn it over. The corners cut the picture and never bend it. nil: a flat fill. unit: a px in host's
-- units, for a caller that has read it.
function Render.Patch(t, host, at, W, H, pts, box, unit)
    unit = unit or Geometry.Px(host, 1)
    local key = { W, H, unit }
    for _, p in ipairs(pts) do key[#key + 1], key[#key + 2] = p[1], p[2] end
    for i = 1, box and 4 or 0 do key[#key + 1] = box[i] end
    key = table.concat(key, ":")
    if t.patch == key and t.patchAt == at then return end
    if not t.patch then Render.Unsnapped(t) end
    t.patch, t.patchAt = key, at
    inkQuad(t, at, W, H, pts, unit, true)
    if not box then return end
    local c = {}
    for i, p in ipairs({ pts[1], pts[4], pts[2], pts[3] }) do
        c[2 * i - 1], c[2 * i] = (p[1] - box[1]) / box[3], (p[2] - box[2]) / box[4]
    end
    t:SetTexCoord(unpack(c))
end

-- Draws texture t as a straight stroke at any angle, w0 px wide at point a and w1 at b (px from region at's top left, y down), its long
-- sides smooth. unit: a px in the texture's units.
function Render.Stroke(t, at, a, b, w0, w1, unit)
    local dx, dy, wide = b[1] - a[1], b[2] - a[2], math.max(w0, w1, 1)
    local long = math.sqrt(dx * dx + dy * dy)
    t:SetShown(long > 0)
    if long <= 0 then return end
    local k = (wide + 2) / wide / 2 / long
    local x0, y0, x1, y1 = dy * k * w0, -dx * k * w0, dy * k * w1, -dx * k * w1
    Render.Quad(t, at, { { a[1] - x0, a[2] - y0 }, { b[1] - x1, b[2] - y1 }, { a[1] + x0, a[2] + y0 }, { b[1] + x1, b[2] + y1 } }, unit)
    softEnds(t, wide)
end

-- The close X on frame host, in layer from sublevel sub: a tag (o.cell), whose box the caller places, and the X's two strokes on it.
function Render.Cross(host, layer, sub)
    local o = { host = host, cell = Render.Cell(host, layer, sub), strokes = {} }
    for i = 1, 2 do o.strokes[i] = Render.Unsnapped(Render.Solid(host, layer, sub + 2)) end
    return o
end

-- Draws close X o on a tag W by H px, its ink line line px. heat: the share of the way to the pointer's colors, press: to its pressed look.
-- bare: the X alone, W px wide in the middle of its box.
function Render.CrossPaint(o, W, H, line, heat, press, bare)
    local S, C, unit = Style.CLOSE, Style.COMIC, Geometry.Px(o.host, 1)
    local tag, ink, alone = Style.CloseColors(heat, press)
    o.cell.box:SetSize(W * unit, H * unit)
    o.cell.box:Show()
    if bare then
        Render.CellAway(o.cell)
    else
        Render.CellPaint(o.cell, W, H, H * C.button.lean, "close", { color = tag, alpha = 1 }, { color = C.ink, alpha = 1, size = line })
    end
    local size = bare and W / S.ink or H
    local half = size * S.ink * (1 - S.press * press) / 2
    local x, y, thick = W / 2 + (bare and 0 or H * S.x), H / 2, size * S.stroke
    local near, far = half * (1 - S.lean), half * (1 + S.lean)
    local from, to = thick * S.brush[1], thick * S.brush[2]

    -- One stroke falls to the right and one to the left, both leaning as the letters do.

    Render.Stroke(o.strokes[1], o.cell.box, { x - near, y - half }, { x + near, y + half }, from, to, unit)
    Render.Stroke(o.strokes[2], o.cell.box, { x + far, y - half }, { x - far, y + half }, from, to, unit)
    for _, t in ipairs(o.strokes) do Render.Paint(t, bare and alone or ink) end
end

function Render.CrossAway(o)
    Render.CellAway(o.cell)
    o.cell.box:Hide()
    for _, t in ipairs(o.strokes) do t:Hide() end
end

-- Colors line t with its class's cell of Media.CLASS_LINES, picked by secret class id. False when the client refuses.
local function classCell(t, id, a)
    local P = Media.CLASS_LINES
    t:SetVertexColor(1, 1, 1, a)
    return ns.Daylight.Guarded(t.SetSpriteSheetCell, t, id, P.rows, P.rows, P.cell, P.cell)
end

-- The last outline's quads: the icons of a row share one.
local ring = {}

-- Lays outline o on polygon pts (px from region at's top left, clockwise, y down; at is W by H
-- px), from inner to outer px outside it, in color c at alpha a. A hidden class's color object draws
-- in the game's class color. Marked as the start of the class's pair (Style.ClassStart), it draws that
-- color over it (o.core), from art with no soft edge: the line under it smooths the slanted sides. The two
-- would add up below full strength, where the class's own draws alone. pts.from and pts.to: only the sides between those points are shown,
-- their corners still mitered with the next ones. pts.heavy: a brush's line (Construct.InkRing). pts.dashed: every second side is shown.
function Render.InkPaint(o, at, W, H, pts, inner, outer, c, a)
    local alone = false
    if c.start and type(c.id) ~= "nil" and not o.flat then
        if not o.core then
            o.core = Render.Ink(o.host, o.layer, o.sub + 1)
            o.core.flat, o.core.masks = true, o.masks
        end
        o.core.unit = o.unit
        Render.InkPaint(o.core, at, W, H, pts, inner, outer, c, a)
        alone = a < 1 and o.core.celled == true
    elseif o.core then
        Render.InkAway(o.core)
    end
    local thick = outer - inner
    if thick <= 0 or a <= 0 or #pts < 3 then return Render.InkAway(o) end
    local unit = o.unit or Geometry.Px(o.host, 1)
    local key = { W, H, inner, outer, unit }
    for _, p in ipairs(pts) do key[#key + 1], key[#key + 2] = p[1], p[2] end
    key[#key + 1] = pts.open
    local heavy = pts.heavy
    if heavy then
        key[#key + 1], key[#key + 2] = heavy[1], heavy[2]
        thick = thick + math.sqrt(heavy[1] ^ 2 + heavy[2] ^ 2) / 2
    end
    key = table.concat(key, ":")
    if o.key ~= key or o.at ~= at then
        o.key, o.at = key, at
        local soft = o.flat and 0 or 1
        if ring.key ~= key or ring.soft ~= soft then
            ring.key, ring.soft, ring.quads = key, soft, Construct.InkRing(pts, inner - soft, outer + soft)
        end
        local file, n
        if not o.flat then file, n = Media.Nearest(Media.SHAPES.line, thick) end
        for i, q in ipairs(ring.quads) do
            local t = o.quads[i]
            if not t then
                t = o.host:CreateTexture(nil, o.layer, nil, o.sub)
                Render.Unsnapped(t)
                for _, mk in ipairs(o.masks or {}) do t:AddMaskTexture(mk) end
                o.quads[i] = t
            end
            if not o.flat then
                Render.LineArt(t, file, n)
            elseif not t.wide then
                t.wide = true
                t:SetTexture(Media.CLASS_LINES.file, "CLAMP", "CLAMP", "NEAREST")
            end
            inkQuad(t, at, W, H, q, unit, true)
        end
    end
    o.on = true
    local r, g, b = channels(c)
    local from, to = pts.from or 1, pts.to or pts.open or #pts + 1
    for i, t in ipairs(o.quads) do
        if o.flat then o.celled = classCell(t, c.id, a) else t:SetVertexColor(r, g, b, a) end
        t:SetShown(i >= from and i < to and not alone and (not o.flat or o.celled) and not (pts.dashed and i % 2 == 0))
    end
end

-- A flat shade in color c at alpha a inside polygon pts, along its sides that face right and down (Construct.ShadeRing): x and y, how far it
-- reaches in. o is a line of its own (Render.Ink), and Render.InkAway takes it off. Its inner edge is smooth, a line covers the outer one.
function Render.ShadePaint(o, at, W, H, pts, x, y, c, a)
    local unit = o.unit or Geometry.Px(o.host, 1)
    local key = { "shade", W, H, x, y, unit }
    for _, p in ipairs(pts) do key[#key + 1], key[#key + 2] = p[1], p[2] end
    key = table.concat(key, ":")
    if o.key ~= key or o.at ~= at then
        o.key, o.at = key, at
        local quads = Construct.ShadeRing(pts, x, y, 1)
        local file, n = Media.Nearest(Media.SHAPES.line, math.sqrt(x * x + y * y))
        o.n = #quads
        for i, q in ipairs(quads) do
            local t = o.quads[i]
            if not t then
                t = Render.Unsnapped(o.host:CreateTexture(nil, o.layer, nil, o.sub))
                o.quads[i] = t
            end
            Render.LineArt(t, file, n)
            inkQuad(t, at, W, H, q, unit, true)
        end
    end
    o.on = true
    local r, g, b = channels(c)
    for i, t in ipairs(o.quads) do
        t:SetVertexColor(r, g, b, a)
        t:SetShown(i <= o.n)
    end
end

function Render.InkAway(o)
    if o.core then Render.InkAway(o.core) end
    if not o.on then return end
    o.on = false
    for _, t in ipairs(o.quads) do t:Hide() end
end

-- A mask on frame host that keeps what is left of a slanted line, or right of it: from its box's bottom left corner to the top right one,
-- and on past both. Whoever draws it places it.
function Render.SlantMask(host, right)
    local mk = host:CreateMaskTexture()
    mk:SetTexture(Media.SHELL.cutTL, "CLAMP", "CLAMP")
    if right then mk:SetTexCoord(1, 0, 1, 0) end
    return mk
end

-- A flat fill on frame host, in layer at sublevel sub, for the shapes Render.Ink draws a line round.
function Render.Fan(host, layer, sub) return { host = host, layer = layer or "BACKGROUND", sub = sub or 0, parts = {} } end

-- Fills polygon pts (px from region at's top left, clockwise, y down, no side across another) with color c at alpha a. It is cut into parts
-- that never leave it (Construct.Cuts). In a solid fill they lap by half a px, so no rounding opens a gap between them. The edge is not
-- smooth: a line covers it (Render.InkPaint).
function Render.FanPaint(o, at, pts, c, a)
    if a <= 0 then return Render.FanAway(o) end
    local unit, lap = Geometry.Px(o.host, 1), a >= 1 and 0.5 or 0
    local key = { unit, lap }
    for _, p in ipairs(pts) do key[#key + 1], key[#key + 2] = p[1], p[2] end
    key = table.concat(key, ":")
    if o.key ~= key or o.at ~= at then
        o.key, o.at = key, at
        local cuts = Construct.Cuts(pts, lap)
        o.n = #cuts
        for i, q in ipairs(cuts) do
            local t = o.parts[i]
            if not t then
                t = Render.Unsnapped(Render.Solid(o.host, o.layer, o.sub))
                o.parts[i] = t
            end
            Render.Quad(t, at, q, unit)
        end
    end
    for i, t in ipairs(o.parts) do
        t:SetShown(i <= o.n)
        Render.Paint(t, c, a)
    end
end

function Render.FanAway(o)
    for _, t in ipairs(o.parts) do t:Hide() end
end

-- A leaning cell on frame host, in layer at sublevel sub: a fill, and an ink line on the sides that meet no border. Whoever draws it
-- places o.box, the region it covers; its corners hang from the box's own, so it follows a box that grows.
function Render.Cell(host, layer, sub)
    return { host = host, box = Render.Area(host, layer, sub), fill = Render.Solid(host, layer, sub), ink = Render.Ink(host, layer, sub + 1) }
end

-- Texture t over region at, W by H px, its two ends leaning lean px in to the bottom left and the top right; 0: the whole region.
-- host: the frame the texture is on. line: the px of the line inside a leaning one's edge, which it ends under the middle of.
function Render.Slab(t, host, at, W, H, lean, line)
    local px = Geometry.Px(host, 1)
    local key = table.concat({ W, H, lean, line, px }, ":")
    if t.slab == key and t.slabAt == at then return end
    t.slab, t.slabAt = key, at
    if lean > 0 and line <= 0 then
        return softQuad(Render.Unsnapped(t), at, W, H, { { lean, 0 }, { W, 0 }, { W - lean, H }, { 0, H } }, px)
    end
    if t.softEnds then
        t.softEnds = nil
        t:SetTexture(WHITE)
    end
    if lean > 0 then
        return inkQuad(t, at, W, H, Construct.Grow({ { lean, 0 }, { W, 0 }, { W - lean, H }, { 0, H } }, -line / 2), px)
    end
    for i = 1, 4 do t:SetVertexOffset(i, 0, 0) end
    t:SetTexCoord(0, 1, 0, 1)
    t:ClearAllPoints()
    t:SetAllPoints(at)
end

-- Fill t as a slab over region at, W by H px and leaning lean px, out px past each of its sides, x right and y down of it: its slanted ends are
-- smooth. unit: a px in the texture's units.
function Render.SlabOut(t, at, W, H, lean, out, x, y, unit)
    local key = table.concat({ W, H, lean, out, x, y, unit }, ":")
    if t.slab == key and t.slabAt == at then return end
    t.slab, t.slabAt = key, at
    local pts = Construct.Grow({ { W, 0 }, { W - lean, H }, { 0, H }, { lean, 0 } }, out)
    for _, p in ipairs(pts) do p[1], p[2] = p[1] + x, p[2] + y end
    softQuad(t, at, W, H, { pts[4], pts[1], pts[2], pts[3] }, unit)
end

-- Paints strip t, already in its place, as a title bar: bar { color, alpha, dots } (Style.TitleBar), or with none in layer v, { color, alpha }.
-- H by W px, k px per reference px. Its dots grow toward its right end, a whole number of them, so they stay round at any width.
local STRIP_ACROSS = { 64, 32, 24, 16, 12, 8 }
function Render.TitlePaint(t, v, bar, W, H, k)
    local look, P = bar or v, Style.PRESET
    Render.Paint(t, look.color, look.alpha)
    local d, across = t.titleDots, nil
    if bar and bar.dots.alpha > 0 and W and H and H > 0 then
        for _, n in ipairs(STRIP_ACROSS) do
            if n * P.pitch * k <= W * P.share then
                across = n
                break
            end
        end
    end
    if not across then
        if d then d:Hide() end
        return
    end
    local host = t:GetParent()
    if not d then
        local layer, sub = t:GetDrawLayer()
        d = Render.Solid(host, layer, sub + 1)
        d:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0)
        d:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
        t.titleDots = d
    end
    local image, pitch = Media.COMIC.fades[across], P.pitch * k
    d:SetTexture(image.file, "CLAMP", "REPEAT")
    d:SetTexCoord(1, 0, 0, H / pitch / image.rows)
    d:SetWidth(Geometry.Px(host, across * pitch))
    Render.Paint(d, bar.dots.color, bar.alpha * bar.dots.alpha)
    d:Show()
end

-- Strip t and its dots away.
function Render.TitleAway(t)
    t:Hide()
    if t.titleDots then t.titleDots:Hide() end
end

-- The band along the foot of status bar b's fill (Style.Foot), the bar H px tall, at share a of its opacity. No H: none. px: a px in b's units,
-- where the caller has it.
function Render.BarFoot(b, H, a, px)
    local F, t = Style.Foot, b.footBand
    if not (F and H and a > 0) then
        if t then t:Hide() end
        return
    end
    if not t then
        local fill = b:GetStatusBarTexture()
        t = Render.Solid(b, "ARTWORK", 3)
        t:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT", 0, 0)
        t:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
        b.footBand = t
    end
    local high = H * F.size * (px or Geometry.Px(b, 1))
    if t.high ~= high then
        t.high = high
        t:SetHeight(high)
    end
    Render.Paint(t, F.color, F.alpha * a)
    t:Show()
end

-- The leaning end of status bar b's fill: a wedge past it with an ink line along it, and dots fading away behind. They hang on the fill,
-- so none reads it, in a clip as wide as the bar, so a full bar shows none.
local function barEnd(b, open)
    local e = b.leanEnd
    if e then return e end
    local fill = b:GetStatusBarTexture()
    local f = CreateFrame("Frame", nil, b)
    f:SetAllPoints(b)
    f:SetFrameLevel(b:GetFrameLevel() + 1)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    local g = CreateFrame("Frame", nil, f)
    g:SetAllPoints(f)
    g:EnableMouse(false)
    if open then
        g:SetParent(b)
        g:SetFrameLevel(f:GetFrameLevel() + 1)
    end
    e = { clip = f, box = Render.Area(g, "ARTWORK", 0), dots = Render.Solid(open and f or g, "ARTWORK", 0), wedge = Render.Solid(g, "ARTWORK", 1),
        foot = Render.Solid(g, "ARTWORK", 2), ink = Render.Ink(g, "ARTWORK", 3), front = g }
    e.box:SetPoint("TOPLEFT", fill, "TOPRIGHT")
    e.box:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
    e.dots:SetPoint("TOPLEFT", fill, "TOPRIGHT")
    e.dots:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
    e.dots:SetTexture(Media.COMIC.fade)
    b.leanEnd = e
    return e
end

-- Draws bar b's leaning end in color c at alpha a, the bar H px tall (nil: no leaning end). lean: its lean as a share of H, dots: the
-- dots' share of a, ink { color, alpha, size } in px. open: the end stands past a full bar too, whose place leans the same way.
function Render.BarEnd(b, H, c, a, lean, dots, ink, open)
    local e = b.leanEnd
    if not H or a <= 0 then
        Render.BarFoot(b, nil, a)
        if e then
            e.clip:Hide()
            e.front:Hide()
        end
        return
    end
    e = barEnd(b, open)
    e.clip:Show()
    e.front:Show()
    e.wedge:SetTexture(b:GetStatusBarTexture():GetTexture())
    local px, W, E = Geometry.Px(e.clip, 1), H * lean, Style.COMIC.barEnd
    Render.BarFoot(b, not open and H or nil, a, px)
    local key = H .. ":" .. lean .. ":" .. px
    if e.key ~= key then
        e.key = key
        e.box:SetWidth(W * px)

        -- A low bar shows fewer rows of dots, not smaller ones.

        local rows = math.max(1, math.min(E.rows, math.floor(H / E.row)))
        e.dots:SetWidth(2 * E.rows * H / rows * px)
        e.dots:SetTexCoord(0, 1, 0, rows / E.rows)
        inkQuad(e.wedge, e.box, W, H, { { 0, 0 }, { W, 0 }, { 0.01, H }, { 0, H } }, px)
    end
    Render.Paint(e.wedge, c, a)
    local F = not open and Style.Foot
    if F then
        if e.footKey ~= key or e.footSize ~= F.size then
            e.footKey, e.footSize = key, F.size
            local high = H * (1 - F.size)
            inkQuad(e.foot, e.box, W, H, { { 0, high }, { W * F.size, high }, { 0.01, H }, { 0, H } }, px)
        end
        Render.Paint(e.foot, F.color, F.alpha * a)
    end
    e.foot:SetShown(F and true or false)
    Render.Paint(e.dots, c, a * dots)
    e.dots:SetShown(dots > 0)
    Render.InkPaint(e.ink, e.box, W, H, { { W, 0 }, { 0, H }, { -1, H }, { -1, 0 }, open = 2 }, -ink.size / 2, ink.size / 2, ink.color,
        ink.alpha * a)
end

-- Bar b's leaning end at opacity a (it may be secret), for a second bar lying over b: two ends' dots would mix their colors.
function Render.BarEndFade(b, a)
    if b.leanEnd then b.leanEnd.clip:SetAlpha(a) end
end

local OPEN = { corner = 3, tab = 4, close = 3 }                -- a cell's first side with no line

-- Paints cell o over its box, W by H px: its right end leans lean px in to the bottom. shape "corner" stands in a box's top left corner
-- with a line under it and along its end, its foot rising to that end, "tab" leans at both ends and has none on top, "plate" has all four, "end"
-- too, its right end upright, "slip" too, its left end upright, "close" is "corner" in a box's top right corner, leaning at its left end, "last" stands upright at the end of a box whose border goes round it, with one line at its left. look { color, alpha },
-- ink { color, alpha, size } in px, the line inside the cell. The fill ends under the middle of its line: the line's edge is soft, and a
-- fill that reached it would show through as a stepped rim.
function Render.CellPaint(o, W, H, lean, shape, look, ink)
    local px = Geometry.Px(o.host, 1)
    local last = shape == "last"
    local lead, low = (last or shape == "corner" or shape == "slip") and 0 or lean, shape == "corner" and H * (1 - Style.COMIC.tag.lift) or H
    local pts = { { W, 0 }, { shape == "end" and W or W - lean, low }, { 0, H }, { lead, 0 }, open = OPEN[shape] }
    local close = shape == "close"
    if close then pts = { { W, H }, { 0, H * (1 - Style.COMIC.tag.lift) }, { lean, 0 }, { W, 0 }, open = OPEN.close } end
    local key = table.concat({ W, H, lean, shape, px, ink.size }, ":")
    if o.key ~= key then
        o.key = key
        local q = last and { pts[1], pts[2], { ink.size / 2, H }, { ink.size / 2, 0 } } or Construct.Grow(pts, -ink.size / 2)
        inkQuad(o.fill, o.box, W, H, close and { q[3], q[4], q[1], q[2] } or { q[4], q[1], q[2], q[3] }, px)
    end
    Render.Paint(o.fill, look.color, look.alpha)
    o.fill:SetShown(look.alpha > 0)

    -- The line at the end of a box runs to the outer edges of the border over it.

    if last then
        local far = ink.size / 2
        pts = { { 0, H + far }, { 0, -far }, { W, -far }, { W, H + far }, to = 2 }
    end
    Render.InkPaint(o.ink, o.box, W, H, pts, -ink.size, 0, ink.color, look.alpha > 0 and ink.alpha or 0)
end

function Render.CellAway(o)
    if not o then return end
    o.fill:Hide()
    Render.InkAway(o.ink)
end

-- Icon t as a leaning picture in cell o, W by H px and leaning lean px: a line round it in color line (nil: white) and an ink one round that.
-- far: how far the picture stands in, in px.
function Render.LeanIcon(o, t, W, H, lean, far, line)
    local px = Geometry.Px(o.host, 1)
    Render.CellPaint(o, W, H, lean, "plate", { color = line or Style.COMIC.white, alpha = 1 }, { color = Style.COMIC.ink, alpha = 1, size = 3 })
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", o.box, "TOPLEFT", far * px, -far * px)
    t:SetPoint("BOTTOMRIGHT", o.box, "BOTTOMRIGHT", -far * px, far * px)
    t:SetTexCoord(unpack(Render.ICON_CROP))
    local top, foot = lean * (1 - far / H) * px, lean * far / H * px
    for i, x in ipairs({ top, foot, -foot, -top }) do t:SetVertexOffset(i, x, 0) end
end

-- Cell o gone, and icon t upright and whole. Whoever draws it places it again.
function Render.LeanIconAway(o, t)
    Render.CellAway(o)
    for i = 1, 4 do t:SetVertexOffset(i, 0, 0) end
    Render.WholeIcon(t)
end

-- One line round a body and the rail that stands over it, drawn on frame host (Render.RoundPaint). body, rail: their frames.
function Render.Round(host, body, rail)
    local function ink() return Render.Ink(host, "BORDER") end
    return { host = host, body = body, rail = rail, inks = { body = ink(), rail = ink(), gap = ink() }, key = {}, parts = {},
        railSpan = Render.Area(host, "BORDER"), gapSpan = Render.Area(host, "BORDER") }
end

-- The parts of line o, each an ink with its region and corners: one line while the two touch (Construct.Joined), else one round each. A
-- rail whose end the client keeps secret takes its part of the line along: that part hangs on the rail, and the body's top right of it
-- runs from the rail's end to the body's.
local function roundParts(o, b, r, unit, out)
    local parts, W, H = {}, b.w, b.h
    local function part(key, at, w, h, pts, x, y, from, to)
        local moved = { from = from, to = to }
        for i, p in ipairs(pts) do moved[i] = { p[1] - x, p[2] - y } end
        parts[key] = { at = at, w = w, h = h, pts = moved }
    end
    local body = Construct.Grow({ { b.cut, 0 }, { W, 0 }, { W - b.cut, H }, { 0, H } }, b.rim)
    if not r then
        part("body", o.body, W, H, body, 0, 0)
        return parts
    end
    local x0, x1, y0, y1 = r.x, r.x + r.w, r.foot - r.h, r.foot
    local rail = Construct.Grow({ { x0, y0 }, { x1, y0 }, { x1 - r.cut, y1 }, { x0 + r.lead, y1 } }, r.rim)
    local whole, turn = Construct.Joined(rail, body, out)
    if whole and not r.elastic then
        part("body", o.body, W, H, whole, 0, 0)
        return parts
    end
    o.railSpan:ClearAllPoints()
    o.railSpan:SetPoint("TOPLEFT", r.from, "TOPLEFT")
    o.railSpan:SetPoint("BOTTOMRIGHT", o.rail, "BOTTOMRIGHT")
    if not turn then
        part("rail", o.railSpan, r.w, r.h, rail, x0, y0)
        part("body", o.body, W, H, body, 0, 0)
        return parts
    end
    o.gapSpan:ClearAllPoints()
    o.gapSpan:SetPoint("BOTTOMLEFT", o.rail, "BOTTOMRIGHT")
    o.gapSpan:SetPoint("TOPRIGHT", o.body, "TOPRIGHT", 0, -y0 * unit)
    part("rail", o.railSpan, r.w, r.h, whole, x0, y0, 1, turn)
    part("gap", o.gapSpan, W - x1, r.h, whole, x1, y0, turn, turn + 1)
    part("body", o.body, W, H, whole, 0, 0, turn + 1)
    return parts
end

-- Whether any value differs from the last ones kept in key.
local function moved(key, ...)
    local any = false
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if key[i] ~= v then key[i], any = v, true end
    end
    return any
end

-- Paints line o, out px wide in color c at alpha a. b: the body { w, h, cut, rim }; r: the rail over it, or nil { x, w, h, foot, lead, cut,
-- rim, elastic, from }, in px from the body's top left, y down. rim: how far its border reaches past it; lead and cut: the lean of its left and
-- right ends; elastic: its end is secret; from: the region its left edge is on. unit: a px in the frames' units.
function Render.RoundPaint(o, b, r, unit, out, c, a)
    local z = r or b
    if moved(o.key, r ~= nil, unit, out, b.w, b.h, b.cut, b.rim, z.x, z.w, z.h, z.foot, z.lead, z.cut, z.rim, z.elastic, z.from) then
        o.parts = roundParts(o, b, r, unit, out)
    end
    o.on = true
    for key, ink in pairs(o.inks) do
        local p = o.parts[key]
        if p then Render.InkPaint(ink, p.at, p.w, p.h, p.pts, 0, out, c, a) else Render.InkAway(ink) end
    end
end

function Render.RoundAway(o)
    if not o.on then return end
    o.on = false
    for _, ink in pairs(o.inks) do Render.InkAway(ink) end
end

-- A placard on frame host, in layer from sublevel sub: a leaning slab in an ink and a white line with a flat shadow, which can fill like a
-- bar (Study 071). Whoever draws it places o.box, the region it covers. room: sublevels left free under its ink line, from sub + 3, for what
-- its owner draws inside it.
function Render.Placard(host, layer, sub, room)
    local function slab(at) return Render.Unsnapped(Render.Solid(host, layer, sub + at)) end
    local o = { host = host, box = Render.Area(host, layer, sub), drop = slab(0), white = Render.Ink(host, layer, sub + 1),
        ink = Render.Ink(host, layer, sub + 3 + (room or 0)), fill = slab(1), part = slab(2), dots = slab(2), tip = Render.Ink(host, layer, sub + 2) }
    o.dots:SetTexture(Media.COMIC.fade)
    return o
end

-- Paints placard o over its box, W by H px: its left end leans l px in at the top, its right end r px in at the bottom. look { color, alpha },
-- P (Style.PLACARD) its lines and shadow. part { share, color, alpha, texture, lean }: the piece filled from the left, with dots past its
-- end, which leans lean px (nil: as the placard's).
function Render.PlacardPaint(o, W, H, l, r, look, P, part)
    local px, a = Geometry.Px(o.host, 1), look.alpha
    local pts = { { W, 0 }, { W - r, H }, { 0, H }, { l, 0 } }
    local key = table.concat({ W, H, l, r, px, P.ink, P.white, P.x, P.y }, ":")
    if o.key ~= key then
        o.key = key
        local under = Construct.Grow(pts, 1)
        inkQuad(o.fill, o.box, W, H, { under[4], under[1], under[2], under[3] }, px)
        local out = Construct.Grow(pts, P.ink + P.white)
        for _, p in ipairs(out) do p[1], p[2] = p[1] + P.x, p[2] + P.y end
        softQuad(o.drop, o.box, W, H, { out[4], out[1], out[2], out[3] }, px)
    end
    Render.Paint(o.fill, look.color, a)
    Render.Paint(o.drop, P.shadow, P.shadowAlpha * a)
    o.fill:SetShown(a > 0)
    o.drop:SetShown(a > 0 and P.shadowAlpha > 0)
    Render.InkPaint(o.white, o.box, W, H, pts, P.ink - 0.5, P.ink + P.white, P.whiteColor, P.white > 0 and a * (P.whiteAlpha or 1) or 0)
    Render.InkPaint(o.ink, o.box, W, H, pts, 0, P.ink, P.inkColor, P.ink > 0 and a * (P.inkAlpha or 1) or 0)

    local share = part and math.max(0, math.min(1, part.share)) or 0
    local on = share > 0 and part.alpha > 0
    o.part:SetShown(on)
    o.dots:SetShown(on and share < 1)
    if not on then return Render.InkAway(o.tip) end
    local tilt = part.lean or r
    local lean = math.max(l, tilt)
    local e = (W - lean) * share
    local free = math.min(W, e + lean)
    if part.texture then o.part:SetTexture(part.texture) end
    key = table.concat({ o.key, e }, ":")
    if o.partKey ~= key then
        o.partKey = key

        -- The part ends under the card's ink, and its free end under a line of its own color.

        local under = Construct.Grow({ { free, 0 }, { math.max(0.01, free - tilt), H }, { 0, H }, { l, 0 } }, 1)
        local back = share < 1 and 2 * math.sqrt(1 + (tilt / H) ^ 2) or 0
        for i = 1, 2 do under[i][1] = under[i][1] - back end
        inkQuad(o.part, o.box, W, H, { under[4], under[1], under[2], under[3] }, px)
        local long = math.min(2 * H, W - lean - e)
        if long >= 1 then
            inkQuad(o.dots, o.box, W, H, { { e + lean, 0 }, { e + lean + long, 0 }, { e + long, H }, { e, H } }, px)
            o.dots:SetTexCoord(0, long / (2 * H), 0, 1)
        else
            o.dots:Hide()
        end
    end
    Render.Paint(o.part, part.color, part.alpha * a)
    Render.InkPaint(o.tip, o.box, W, H, { { free, 0 }, { free - tilt, H }, { -1, H }, { -1, 0 }, open = 2 }, -2, 0, part.color,
        share < 1 and part.alpha * a or 0)
    Render.Paint(o.dots, part.color, part.alpha * a * Style.COMIC.barEnd.dots)
end

function Render.PlacardAway(o)
    if not o then return end
    for _, k in ipairs({ "fill", "drop", "part", "dots" }) do o[k]:Hide() end
    for _, k in ipairs({ "white", "ink", "tip" }) do Render.InkAway(o[k]) end
end

-- A share of a layer's settings: 0 when the layer is left out.
local function inkAlpha(v) return v and (v.alpha or 1) or 0 end

-- The box at the end of tag t of rail (Construct.TagEnd) in look { color, alpha }, over region at, with border's line, size px, at its left.
local function tagEnd(rail, t, g, at, look, border, size)
    local f, unit = rail.frame, Geometry.Px(rail.frame, 1)
    local o = t.last
    if not o then
        o = Render.Cell(f, "ARTWORK", 2)
        Render.Unsnapped(o.fill)
        t.last = o
    end
    local w = g.last.w + g.cut
    local pts, mid = Construct.TagEnd(g.w, g.h, g.cut, g.last.w, size / 2)
    o.mid = mid
    o.box:ClearAllPoints()
    o.box:SetPoint("TOPRIGHT", at, "TOPRIGHT")
    o.box:SetSize(w * unit, g.h * unit)
    inkQuad(o.fill, o.box, w, g.h, pts, unit)
    Render.Paint(o.fill, look.color, look.alpha)
    o.fill:SetShown(look.alpha > 0)
    pts.from, pts.to = 4, 5
    Render.InkPaint(o.ink, o.box, w, g.h, pts, -size / 2, size / 2, border.color, look.alpha * (border.alpha or 1))
end

-- Paints rail's name tag from geometry g (Construct.IdentityRail) over region at: well { color, alpha }, box { color,
-- alpha } under the level (nil for none), last { color, alpha, line } at the end (g.last) and border { color, alpha, size } outside it, in
-- reference px through k. last.line { color, alpha, size } runs outside the border along the tag's top and free right end.
function Ink.Tag(rail, g, k, well, box, border, last, at)
    local f, t = rail.frame, rail.tag
    if not t then
        t = { ink = Render.Ink(f, "ARTWORK", 4), well = Render.Unsnapped(Render.Solid(f, "ARTWORK", 1)),
            box = Render.Unsnapped(Render.Solid(f, "ARTWORK", 2)), seam = Render.Ink(f, "ARTWORK", 3) }
        rail.tag = t
    end
    local slab, cell = Construct.Tag(g.w, g.h, g.cut, g.side, box and math.max(0, g.box - 2))
    local function lay(tex, on0, pts, c)
        local on = pts ~= nil and inkAlpha(c) > 0
        if on then
            inkQuad(tex, on0, g.w, g.h, pts, Geometry.Px(f, 1))
            local r, gr, b = channels(c.color)
            tex:SetVertexColor(r, gr, b, c.alpha or 1)
        end
        tex:SetShown(on)
    end

    -- Both reach under the border, whose soft edge then lies on them. The client smooths no side of a plain texture, so the level
    -- box's side toward the name gets a soft line of its own.

    local size = (border.size or 0) * k * (border.alpha or 1)
    local under = math.min(1, size / 2)
    lay(t.well, at, Construct.Grow(slab, under), well)
    lay(t.box, f, cell and Construct.Grow(cell, under), box)
    t.mid = cell and { (cell[1][1] + cell[2][1] + cell[3][1] + cell[4][1]) / 4, (cell[1][2] + cell[2][2] + cell[3][2] + cell[4][2]) / 4 } or nil
    local seam = cell and inkAlpha(box) > 0
    if seam then
        local a, b = g.side == "left" and 4 or 2, g.side == "left" and 1 or 3
        Render.InkPaint(t.seam, f, g.w, g.h, { cell[a], cell[b], cell[b % 4 + 1], cell[(b + 1) % 4 + 1], open = 2 }, under, 2, box.color, box.alpha or 1)
    else
        Render.InkAway(t.seam)
    end
    if g.last then
        local v, reach = last.line, (border.size or 0) * k
        tagEnd(rail, t, g, at, last, border, (border.alpha or 1) > 0 and reach or 0)
        t.line = t.line or Render.Ink(f, "ARTWORK", 3)
        local rim = { slab[1], slab[2], slab[3], slab[4], from = 1, to = 3 }
        Render.InkPaint(t.line, at, g.w, g.h, rim, math.max(0, reach - 1), reach + v.size * k, v.color, v.size > 0 and v.alpha or 0)
    else
        Render.CellAway(t.last)
        if t.line then Render.InkAway(t.line) end
    end
    Render.InkPaint(t.ink, at, g.w, g.h, slab, 0, (border.size or 0) * k, border.color, border.alpha or 1)
end

-- Puts the offset print of shell s where its glide has it: s.plateOut, 0 behind the outlines (hidden) to 1 (nil: 1) all the way out.
local function plateAt(s)
    local p = s.ink and s.ink.plate
    if not (p and p.box) then return end
    local out = s.plateOut or 1
    p.box:ClearAllPoints()
    p.box:SetPoint("TOPLEFT", s.host, "TOPLEFT", p.x * out, p.y * out)
    p.box:SetPoint("BOTTOMRIGHT", s.host, "BOTTOMRIGHT", p.x * out, p.y * out)
    for _, t in ipairs(p.quads) do t:SetShown(p.on == true and out > 0) end
end

-- Paints shell s's outlines on its chassis: border { color, alpha, size }, centered on it; and from
-- c, keyline { color, alpha, size } outside the border, plate { color, alpha, x, y }: a print out
-- of register, the chassis itself moved x right and y down, under everything. Only its edge is drawn.
-- Sizes are reference px through k.
function Ink.Paint(s, W, H, cut, k, border, c)
    local o = s.ink
    if not o then
        local host = s.view.layer
        o = { border = Render.Ink(host, "ARTWORK", 3),
            keyline = Render.Ink(host, "ARTWORK", 2),
            plate = Render.Ink(s.plateHost or s.bar or s.host, "BACKGROUND", -8) }
        s.ink = o
    end
    if not W then
        for _, ink in pairs(o) do Render.InkAway(ink) end
        return
    end
    local pts = Construct.Chassis(W, H, cut, s.mirror, s.shape)
    local thick = math.max(0, border.size or 0) * k

    -- Its outside lies on a whole px, so a level side is sharp there.

    local far0 = math.floor(thick / 2 + 0.5)
    local rim = thick > 0 and (border.alpha or 1) > 0 and far0 or 0
    Render.InkPaint(o.border, s.host, W, H, pts, far0 - thick, far0, border.color, border.alpha or 1)
    local kl, pl = c.keyline, c.plate
    local out = kl and (kl.size or 0) * k or 0
    if kl then Render.InkPaint(o.keyline, s.host, W, H, pts, rim, rim + out, kl.color, inkAlpha(kl)) else Render.InkAway(o.keyline) end
    local far = pl and math.max(math.abs(pl.x), math.abs(pl.y)) * k or 0
    if far > 0 then
        local p, unit = o.plate, Geometry.Px(o.plate.host, 1)
        p.box = p.box or Render.Area(p.host, "BACKGROUND", -8)
        p.x, p.y = pl.x * k * unit, -pl.y * k * unit
        Render.InkPaint(p, p.box, W, H, pts, -far - rim - 1, 0, pl.color, inkAlpha(pl))
        plateAt(s)
    else
        Render.InkAway(o.plate)
    end
end

-- Moves material m's offset print to out: 0 behind the bar, 1 all the way out.
function Render.MaterialPlate(m, out)
    if (m.plateOut or 1) == out then return end
    m.plateOut = out
    plateAt(m)
end

-- c when its look is inked or it draws a layer; else nil, and the shell draws its border as plain strokes.
function Ink.Printed(c)
    if c and (c.inked or inkAlpha(c.tone) > 0 or inkAlpha(c.shine) > 0 or inkAlpha(c.slant) > 0 or inkAlpha(c.fade) > 0 or inkAlpha(c.burst) > 0 or inkAlpha(c.shatter) > 0
        or inkAlpha(c.keyline) > 0 or inkAlpha(c.plate) > 0) then return c end
end

-- Hides shell s's outlines; the next paint shows them.
function Ink.Away(s)
    for _, ink in pairs(s.ink or {}) do Render.InkAway(ink) end
end

-- The printed layers of a material's fill: dots and a light line over it, its slanted end with an
-- ink line along it, and dots fading past it. What lies on the fill is in a clip as wide as the
-- fill; what lies past it is in the material's own clip there (m.past). None reads the fill.
function Ink.PrintFrame(m)
    local p = m.print
    if p then return p end
    if not m.tails then materialTails(m) end
    local f = CreateFrame("Frame", nil, m.printHost or m.bar)
    f:SetAllPoints(m.fill)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    p = { frame = f }
    p.foot, p.tone, p.shine = Render.Solid(f, "ARTWORK", 0), Render.Solid(f, "ARTWORK", 1), Render.Solid(f, "ARTWORK", 2)
    Render.MaterialClip(m, f, { p.foot, p.tone, p.shine }, true)
    for i, key in ipairs({ "fade", "end_", "endFoot", "endTone", "endShine", "line" }) do
        local t = Render.Solid(m.past, "ARTWORK", i)
        t:Hide()
        wearOne(m, m.masks[2], t)
        wearOne(m, m.tails[2], t)
        p[key] = t
    end
    f:SetFrameLevel((m.bar:GetFrameLevel() or 0) + Render.MATERIAL_LEVELS.clip)

    -- The ghost's own dots, over it and under the fill's end, and the slant at its far end, which both wear.

    if m.ghostBar then
        p.ghostTone = Render.Solid(m.past, "ARTWORK", 0)
        p.ghostTone:Hide()
        wearOne(m, m.masks[2], p.ghostTone)
        wearOne(m, m.tails[2], p.ghostTone)
        p.ghostEnd = m.past:CreateMaskTexture()
        m.ghost:AddMaskTexture(p.ghostEnd)
        p.ghostTone:AddMaskTexture(p.ghostEnd)
    end
    m.print = p
    return p
end

-- The ghost of an H px tall bar on its helper's fill, past that fill's end by a cut px slant (high: it reaches out at the top),
-- the slant the fill's own end has. The slant's image stands taller than the bar, so nothing shows past its corner.
local GHOST_OVER = 0.25
function Ink.LayGhost(m, cut, high, H, right)
    local held, dir = m.ghostBar:GetStatusBarTexture(), right and -1 or 1
    local L, Rt = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
    m.ghost:ClearAllPoints()
    m.ghost:SetPoint("TOP" .. L, held, "TOP" .. L, 0, 0)
    m.ghost:SetPoint("BOTTOM" .. Rt, held, "BOTTOM" .. Rt, dir * Geometry.Px(m.bar, cut), 0)
    local mk = m.print and m.print.ghostEnd
    if not mk then return end
    mk:ClearAllPoints()
    if cut <= 0 then
        mk:SetTexture(WHITE, "CLAMP", "CLAMP")
        mk:SetAllPoints(m.bar)
        return
    end
    local tall = 1 + 2 * GHOST_OVER
    local over, reach = Geometry.Px(m.bar, H * GHOST_OVER), cut * tall
    mk:SetTexture(slantImage(not right, not high, false, Construct.SlantSize(math.max(2 * reach, H * tall))), "CLAMP", "CLAMP")
    local x = dir * Geometry.Px(m.bar, cut / 2 - 1.5 * reach)
    mk:SetPoint("TOP" .. L, held, "TOP" .. Rt, x, over)
    mk:SetPoint("BOTTOM" .. L, held, "BOTTOM" .. Rt, x, -over)
    mk:SetWidth(Geometry.Px(m.bar, 2 * reach))
end

-- The rows of dots an H px tall bar takes: the image whose pitch comes nearest to pitch px, and the share
-- of it drawn. A bar with room for fewer rows than the least draws only the lowest of them, at the pitch itself.
local TONE_ROWS = { 4, 6, 8, 10 }
local function toneRows(H, pitch)
    if H < TONE_ROWS[1] * pitch then return TONE_ROWS[1], H / pitch / TONE_ROWS[1] end
    local best
    for _, n in ipairs(TONE_ROWS) do
        if not best or math.abs(H / n - pitch) < math.abs(H / best - pitch) then best = n end
    end
    return best, 1
end

-- The dots past an H px tall fill, width px long: the fade whose dots stand nearest to FADE_PITCH of the tone's pitch apart, at
-- least three rows of them, and its first and last v. The height sets how many rows show, never a dot's shape or size.
-- rows (optional): how many rows it takes instead, fewer where they would stand under FADE_LEAST px apart.
local FADE_PITCH, FADE_LEAST, FADE_ACROSS = 1.5, 5, { 4, 6, 8, 12, 16, 24 }
local function fadeDots(H, width, pitch, rows)
    local want, best = math.min(rows and FADE_LEAST or pitch * FADE_PITCH, H / 3), nil
    if rows then want = math.max(want, H / rows) end
    for _, n in ipairs(FADE_ACROSS) do
        if not best or math.abs(width / n - want) < math.abs(width / best - want) then best = n end
    end
    local image, tall = Media.COMIC.fades[best], H * best / width
    local whole = math.max(1, math.floor(tall + 0.5))
    return image.file, (whole - tall) / 2 / image.rows, (whole + tall) / 2 / image.rows
end
Render.FadeDots = fadeDots

-- The plate behind the quest you track, on frame host: a leaning slab, a band of color along its left end and dots growing to its right
-- (TrackerMark.lua). Whoever draws it places o.box, the region it covers.
function Render.Strip(host)
    local function slab(sub) return Render.Unsnapped(Render.Solid(host, "BACKGROUND", sub)) end
    return { host = host, box = Render.Area(host, "BACKGROUND", 0), fill = slab(0), dots = slab(1), band = slab(2) }
end

-- Paints strip o over its box, W by H px and leaning lean px: look { color, alpha } its ground, mark the same for its band, band px wide, and
-- its dots, over its last wide px at dots of the band's opacity and pitch px apart.
function Render.StripPaint(o, W, H, lean, look, mark, band, wide, dots, pitch)
    local px = Geometry.Px(o.host, 1)
    wide = math.max(1, math.min(wide, W - lean))
    local key = table.concat({ W, H, lean, band, wide, pitch, px }, ":")
    if o.key ~= key then
        o.key = key
        Render.Slab(o.fill, o.host, o.box, W, H, lean, 0)
        Render.SoftQuad(o.band, o.box, W, H, { { lean, 0 }, { lean + band, 0 }, { band, H }, { 0, H } }, px)
        local file, from, to = fadeDots(H, wide, pitch)
        o.dots:SetTexture(file, "CLAMP", "REPEAT")
        o.dots:SetTexCoord(1, 0, from, to)
        Render.Quad(o.dots, o.box, { { W - wide, 0 }, { W - lean - wide, H }, { W, 0 }, { W - lean, H } }, px)
    end
    Render.Paint(o.fill, look.color, look.alpha)
    Render.Paint(o.band, mark.color, band > 0 and mark.alpha or 0)
    Render.Paint(o.dots, mark.color, mark.alpha * dots)
end

-- A pointer to the right on frame host: a notched arrow in an ink line. Whoever draws it places o.box, the region it covers.
function Render.Pointer(host)
    local function half() return Render.Unsnapped(Render.Solid(host, "ARTWORK", 2)) end
    return { host = host, box = Render.Area(host, "ARTWORK", 0), ink = Render.Ink(host, "ARTWORK", 1), top = half(), foot = half() }
end

-- Paints pointer o over its box, W by H px, in look { color, alpha }: its head head px long, the notch at its left notch px deep, its line ink px.
function Render.PointerPaint(o, W, H, head, notch, ink, look)
    local px, mid = Geometry.Px(o.host, 1), H / 2
    local key = table.concat({ W, H, head, notch, px }, ":")
    if o.key ~= key then
        o.key = key
        Render.Quad(o.top, o.box, { { 0, 0 }, { notch, mid }, { W - head, 0 }, { W, mid } }, px)
        Render.Quad(o.foot, o.box, { { notch, mid }, { 0, H }, { W, mid }, { W - head, H } }, px)
    end
    Render.InkPaint(o.ink, o.box, W, H, { { 0, 0 }, { W - head, 0 }, { W, mid }, { W - head, H }, { 0, H }, { notch, mid } }, -1, ink,
        Style.COMIC.ink, look.alpha)
    Render.Paint(o.top, look.color, look.alpha)
    Render.Paint(o.foot, look.color, look.alpha)
end

-- The share of its landing in which the spark grows in; it settles in the rest.
local LANDED = 0.6

-- Draws the spark at its age: the sheet's next drawing, growing in as it lands and out as the cast ends.
local function burstDraw(f)
    local o, S = f.look, Media.COMIC.burst
    local grow, fade = 1, 1
    if f.ending then
        local held = o.held or 0
        local t = math.max(0, math.min(1, (f.age - held) / (o.finish - held)))
        grow, fade = 1 + o.swell * t, 1 - t * t
    elseif o.rate > 0 then
        local t = math.min(1, f.age / o.land)
        fade = math.min(1, t / LANDED)
        grow = t < LANDED and (1 + o.pop) * fade or 1 + o.pop * (1 - t) / (1 - LANDED)
    end
    local n = o.held and f.drawing or math.floor(GetTime() * o.rate) % (S.cols * S.rows)
    f.drawing = n
    local col, row = n % S.cols, math.floor(n / S.cols)
    local u0, u1 = col / S.cols, (col + 1) / S.cols
    if f.ahead < 0 then u0, u1 = u1, u0 end
    local w = o.size * f.scale / S.star * grow
    f.art:SetTexCoord(u0, u1, row / S.rows, (row + 1) / S.rows)
    f.art:SetSize(w, w / S.aspect)
    f.art:SetPoint("CENTER", f, "CENTER", -f.ahead * S.x * w, 0)
    f.art:SetVertexColor(o.color[1], o.color[2], o.color[3], o.alpha * fade)
end

local function burstStep(f, dt)
    f.age = f.age + dt
    if f.ending and f.age >= f.look.finish then
        f.print.on.burst = false
        return f:Hide()
    end
    burstDraw(f)
end

local function burstFrame(m, p)
    local f = CreateFrame("Frame", nil, m.bar)
    f:EnableMouse(false)
    f:SetFrameLevel((m.bar:GetFrameLevel() or 0) + Render.MATERIAL_LEVELS.overlay)
    f.art = f:CreateTexture(nil, "OVERLAY")
    f.art:SetTexture(Media.COMIC.burst.file)
    f.print = p
    f:SetScript("OnHide", function(self) self.live = nil end)
    return f
end

-- The spark of look o at x from the fill's end rel, ahead 1 or -1 the way it travels, unit a px. A
-- running one lands when it was not there before, and one that was there goes when o.ending says how the cast ended.
local function burstPaint(m, p, o, rel, x, ahead, unit, k)
    local f = p.burst
    local on = inkAlpha(o) > 0 and (o.size or 0) > 0
    if on and o.ending then on = f ~= nil and f.live == true and o.rate > 0 end
    p.on.burst = on
    if not on then
        if f then f:Hide() end
        return
    end
    if not f then
        f = burstFrame(m, p)
        p.burst = f
    end
    if not f.live or f.ending ~= o.ending then f.age = o.landed and o.land or 0 end
    f.live, f.ending, f.look, f.ahead, f.scale = true, o.ending, o, ahead, k * unit
    f:ClearAllPoints()
    f:SetPoint("CENTER", m.fill, rel, x, 0)
    f:SetSize(unit, unit)
    f:SetScript("OnUpdate", o.rate > 0 and burstStep or nil)
    burstDraw(f)
    f:Show()
end

-- Texture t as a w by h px piece with its middle at x, y px from frame f's (y down), turned by turn radians.
local function piece(t, f, x, y, w, h, turn)
    local sin, cos, unit = math.sin(turn), math.cos(turn), f.unit
    for i, at in ipairs({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }) do
        local a, b = at[1] * w / 2, at[2] * h / 2
        t:SetVertexOffset(i, (x + a * cos - b * sin - at[1] / 2) * unit, -(y + a * sin + b * cos - at[2] / 2) * unit)
    end
end

local function tint(t, c, a, shade)
    shade = shade or 1
    t:SetVertexColor(c[1] * shade, c[2] * shade, c[3] * shade, a)
end

-- Draws an interrupt at f.age seconds (Style.CAST.shatter's times).
local function shatterDraw(f)
    local o, S = f.look, Style.CAST.shatter
    local e, u = f.age, o.size / S.size * f.k
    local after, broken = math.max(0, e - S.freeze), e >= S.freeze
    local flying = e < S.time

    local out = broken and 1 - (1 - math.min(1, after / 0.12)) ^ 2 or 0
    local cell, long = Media.COMIC.shatter.crack, S.crack * f.k
    local from = cell[2] - (cell[2] - cell[1]) * out
    f.crack:SetShown(out > 0)
    if out > 0 then
        f.crack:SetTexCoord(f.dir > 0 and from or cell[2], f.dir > 0 and cell[2] or from, cell[3], cell[4])
        f.crack:SetSize(long * out * f.unit, f.H * f.unit)
        tint(f.crack, o.ink, o.alpha * f.fillAlpha)
    end

    local seen = 1 - math.max(0, math.min(1, (e - 0.16) / 0.14))
    f.slash:SetShown(flying and seen > 0)
    if flying and seen > 0 then
        local swept = math.min(1, e / S.hit)
        local rx, ry = S.reach[1] * u, S.reach[2] * u
        piece(f.slash, f, rx * (1 - swept), -ry * (1 - swept), 2 * math.sqrt(rx * rx + ry * ry) * swept, S.thick * u * seen, math.atan2(ry, -rx))
        tint(f.slash, o.slash, o.alpha * math.min(1, seen * 1.6))
    end

    local flash = 1 - math.min(1, after / 0.09)
    f.flash:SetShown(flying and broken and flash > 0)
    if broken and flash > 0 then
        local grown = 1.5 - 0.5 * flash
        piece(f.flash, f, 0, 0, S.flash[1] * u * grown, S.flash[2] * u * grown, 0)
        tint(f.flash, Style.Mix(o.slash, o.color, 1 - flash), o.alpha * flash)
    end

    local gone = 1 - math.max(0, math.min(1, (e - 0.36) / (S.time - 0.36))) ^ 1.5
    local spent = (1 - math.exp(-after * 7)) / 7
    local big = math.min(1, 0.45 + after / 0.05) * (1 - 0.35 * math.min(1, after / 0.5))
    for i, d in ipairs(S.shards) do
        local t = f.shards[i]
        t:SetShown(flying and broken)
        if flying and broken then
            local far = d[6] + d[2] * spent
            piece(t, f, math.cos(d[1]) * far * u, (math.sin(d[1]) * (d[6] + d[2] * spent * 0.75) + S.fall * after * after) * u,
                d[3] * big * u, d[4] * big * u, d[1] + d[5] * spent * 2)
            tint(t, o.color, o.alpha * gone, d[7] == 2 and 0.62 or 1)
        end
    end

    if o.jolt and o.play then
        local shake = broken and flying and math.exp(-after * 16) or 0
        o.jolt(S.jolt[1] * f.k * shake * math.cos(after * 75), S.jolt[2] * f.k * shake * math.sin(after * 95 + 1.2))
    end
end

local function shatterStep(f, dt)
    f.age = math.min(Style.CAST.shatter.time, f.age + dt * f.look.speed)
    if f.age >= Style.CAST.shatter.time then f:SetScript("OnUpdate", nil) end
    shatterDraw(f)
end

local function shatterFrame(m, p)
    local f, S = CreateFrame("Frame", nil, m.bar), Media.COMIC.shatter
    f:EnableMouse(false)
    f:SetFrameLevel((m.bar:GetFrameLevel() or 0) + Render.MATERIAL_LEVELS.overlay)
    local function part(sub, cell, host)
        local t = Render.Unsnapped((host or f):CreateTexture(nil, "OVERLAY", nil, sub))
        t:SetTexture(S.file)
        t:SetTexCoord(cell[1], cell[2], cell[3], cell[4])
        return t
    end
    f.slash, f.flash, f.crack, f.shards = part(1, S.slash), part(2, S.flash), part(1, S.crack, p.frame), {}
    for i, d in ipairs(Style.CAST.shatter.shards) do f.shards[i] = part(3, S.shards[d[7]]) end

    -- Out of sight it is over: the bar comes back in place, with its crack.

    f:SetScript("OnHide", function(self)
        if not self.live then return end
        self.age = Style.CAST.shatter.time
        self:SetScript("OnUpdate", nil)
        shatterDraw(self)
    end)
    return f
end

-- What a player sets of an interrupt's look o.
local function shatterKey(o)
    return table.concat({ o.color[1], o.color[2], o.color[3], o.slash[1], o.slash[2], o.slash[3], o.alpha, o.size, o.speed }, " ")
end

-- An interrupt of look o at x from the fill's end rel, on an H px bar whose fill grows by dir, unit a px. It runs once while it is
-- painted, and leaves its crack, as strong as the fill (a); painted away, the next one starts again.
-- A sample rests at its crack, and plays from its shards on as one of its settings changes.
local function shatterPaint(m, p, o, rel, x, dir, unit, k, H, a)
    local f = p.shatter
    local on = inkAlpha(o) > 0 and (o.size or 0) > 0
    p.on.shatter = on
    if not on then
        if f then
            if f.live and f.look.jolt then f.look.jolt(0, 0) end
            f.live = nil
            f:SetScript("OnUpdate", nil)
            f.crack:Hide()
            f:Hide()
        end
        return
    end
    if not f then
        f = shatterFrame(m, p)
        p.shatter = f
    end
    local S = Style.CAST.shatter
    if not f.live then f.age = o.play and not o.sample and 0 or S.time end
    if o.sample then
        local key = shatterKey(o)
        if f.live and f.key ~= key and o.play then f.age = S.replay end
        f.key = key
    end
    f.live, f.look, f.dir, f.k, f.H, f.unit, f.fillAlpha = true, o, dir, k, H, unit, a
    f:ClearAllPoints()
    f:SetPoint("CENTER", m.fill, rel, x, 0)
    f:SetSize(unit, unit)
    for _, t in ipairs({ f.slash, f.flash, unpack(f.shards) }) do
        t:SetSize(unit, unit)
        t:SetPoint("CENTER", f)
    end
    f.crack:ClearAllPoints()
    f.crack:SetPoint(rel, m.fill, rel, 0, 0)
    f:SetScript("OnUpdate", o.play and f.age < S.time and shatterStep or nil)
    f:Show()
    shatterDraw(f)
end

local PRINT_PAST = { "fade", "end_", "endFoot", "endTone", "endShine", "line" }

-- Paints material m's printed layers. c: tone { color, alpha, pitch }, shine { color, alpha, size, y },
-- slant { alpha, size, color } (the ink line along the fill's end), fade { alpha, width }, burst
-- { color, alpha, size, rate, pop, land, swell, finish, held, back, ending, landed } (the spark on it; held: the seconds it stays
-- still before it goes; back: the fill's end moves toward its start; landed: it is there from the start), shatter { color, slash, ink,
-- alpha, size, speed, play, sample, jolt } (an interrupt at the fill's end, Style.CAST.shatter; play: it runs from its start, else only its
-- crack shows; jolt: moves the bar by x, y px). fr, fg, fb:
-- the fill's color at its free end, maybe secret; a its alpha, which every layer takes.
function Ink.Print(m, W, H, k, right, c, fr, fg, fb, a)
    local p, C = Ink.PrintFrame(m), Media.COMIC
    p.frame:Show()
    p.rgb = not secret(fr) and { fr, fg, fb } or nil
    p.alpha = a
    local unit = Geometry.Px(m.bar, 1)
    local fill = m.fill
    local L, Rt = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
    local dir = right and -1 or 1
    local tone, shine, slant, fade = c.tone, c.shine, c.slant, c.fade
    p.on = {}
    local rows, part = toneRows(H, tone and tone.pitch and tone.pitch * k or 5)
    local toneOn = inkAlpha(tone) > 0
    if toneOn then
        local t = p.tone
        t:SetTexture(C.tone[rows], "REPEAT", "CLAMP")
        t:SetAllPoints(m.bar)
        t:SetTexCoord(0, W * part / (H * C.toneAspect[rows]), 1 - part, 1)
        t:SetVertexColor(tone.color[1], tone.color[2], tone.color[3], tone.alpha * a)
    end
    p.tone:SetShown(toneOn)
    local shineOn = inkAlpha(shine) > 0 and (shine.size or 0) > 0
    local sy, sh = shineOn and shine.y * k * unit or 0, shineOn and math.max(1, shine.size * k) * unit or 0
    if shineOn then
        local t = p.shine
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", m.bar, "TOPLEFT", 0, -sy)
        t:SetPoint("TOPRIGHT", m.bar, "TOPRIGHT", 0, -sy)
        t:SetHeight(sh)
        t:SetVertexColor(shine.color[1], shine.color[2], shine.color[3], shine.alpha * a)
    end
    p.shine:SetShown(shineOn)

    -- The darker band along its foot (Style.Foot), unless c.foot is false.

    local foot = c.foot ~= false and Style.Foot or nil
    local fh = foot and H * foot.size * unit
    if foot then
        local t = p.foot
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", m.bar, "BOTTOMLEFT", 0, 0)
        t:SetPoint("BOTTOMRIGHT", m.bar, "BOTTOMRIGHT", 0, 0)
        t:SetHeight(fh)
        t:SetVertexColor(foot.color[1], foot.color[2], foot.color[3], foot.alpha * a)
    end
    p.foot:SetShown(foot and true or false)

    -- The end the fill grows to takes the chassis's own slant there, so a full bar meets it.

    local lc, lt, rc, rt = Construct.Ends(m.laidCut, m.mirror, m.shape)
    local cut, high = right and lc or rc, not (right and lt or not right and rt)
    local on = slant and cut > 0
    p.on.end_, p.on.line = on, on and (slant.size or 0) > 0 and (slant.alpha or 1) > 0
    p.on.endFoot = on and foot and true or false
    p.on.endTone, p.on.endShine = on and toneOn and high, on and shineOn and high
    if on then
        local n = Construct.SlantSize(math.max(2 * cut, H))
        local u0, u1, v0, v1 = 0, 0.5, 0, 1
        if right then u0, u1 = u1, u0 end
        if not high then v0, v1 = v1, v0 end
        local t = p.end_
        t:SetTexture(Media.SHAPES.slantOut[n], "CLAMP", "CLAMP")
        t:SetTexCoord(u0, u1, v0, v1)
        t:SetVertexColor(fr, fg, fb, a)
        if foot then
            local w = p.endFoot
            w:SetTexture(Media.SHAPES.slantOut[n], "CLAMP", "CLAMP")
            w:SetTexCoord(u0, u1, v1 + (v0 - v1) * foot.size, v1)
            w:ClearAllPoints()
            w:SetPoint("BOTTOM" .. L, fill, "BOTTOM" .. Rt, 0, 0)
            w:SetSize(cut * unit, fh)
            w:SetVertexColor(foot.color[1], foot.color[2], foot.color[3], foot.alpha * a)
        end
        p.endTone:SetTexture(C.toneWedge[rows], "CLAMP", "CLAMP")
        p.endTone:SetTexCoord(right and part or 0, right and 0 or part, 1 - part, 1)
        if toneOn then p.endTone:SetVertexColor(tone.color[1], tone.color[2], tone.color[3], tone.alpha * a) end
        for _, key in ipairs({ "end_", "endTone" }) do
            local w = p[key]
            w:ClearAllPoints()
            w:SetPoint("TOP" .. L, fill, "TOP" .. Rt, 0, 0)
            w:SetPoint("BOTTOM" .. L, fill, "BOTTOM" .. Rt, 0, 0)
            w:SetWidth(cut * unit)
        end
        if p.on.endShine then
            local w = p.endShine
            w:ClearAllPoints()
            w:SetPoint("TOP" .. L, fill, "TOP" .. Rt, 0, -sy)
            w:SetSize(cut * unit * (1 - (shine.y + shine.size) * k / H), sh)
            w:SetVertexColor(shine.color[1], shine.color[2], shine.color[3], shine.alpha * a)
        end
        if p.on.line then
            local x0, x1 = high and 0 or dir * cut * unit, high and dir * cut * unit or 0
            local thick = slant.size * k * unit
            local lean = (x1 - x0) / (H * unit)
            local half = thick / 2 * math.sqrt(1 + lean * lean)
            Render.Angled(p.line, fill, thick, lean, -1, "BOTTOM" .. Rt, x0 + half, 0, false, "TOP" .. Rt, x1 + half, 0, false)
            p.line:SetVertexColor(slant.color[1], slant.color[2], slant.color[3], (slant.alpha or 1) * a)
        end
    end
    -- The ghost ends as the fill does and wears its dots, at its own opacity.

    if m.ghostBar then Ink.LayGhost(m, on and cut or 0, high, H, right) end
    p.on.ghostTone = p.ghostTone ~= nil and toneOn
    if p.on.ghostTone then
        local t = p.ghostTone
        t:SetTexture(C.tone[rows], "REPEAT", "CLAMP")
        t:SetAllPoints(m.bar)
        t:SetTexCoord(0, W * part / (H * C.toneAspect[rows]), 1 - part, 1)
        p.ghostRgb, p.ghostAlpha = tone.color, tone.alpha * m.ghostAlpha
        t:SetVertexColor(tone.color[1], tone.color[2], tone.color[3], p.ghostAlpha)
    end
    if p.ghostTone then p.ghostTone:SetShown(p.on.ghostTone and m.ghost:IsShown()) end

    -- The spark stands on the fill's end, over the outline and out of every clip.

    burstPaint(m, p, c.burst, Rt, dir * cut / 2 * unit, c.burst and c.burst.back and -dir or dir, unit, k)
    shatterPaint(m, p, c.shatter, Rt, dir * cut / 2 * unit, dir, unit, k, H, a)
    for _, f in pairs({ p.burst, p.shatter }) do f:SetAlpha(a) end
    p.on.fade = inkAlpha(fade) > 0 and (fade.width or 0) > 0
    if p.on.fade then
        local t = p.fade
        local file, v0, v1 = fadeDots(H, fade.width * k, (tone and tone.pitch or 5) * k, fade.rows)
        t:SetTexture(file, "CLAMP", "REPEAT")
        t:SetTexCoord(right and 1 or 0, right and 0 or 1, v0, v1)
        t:ClearAllPoints()
        t:SetPoint("TOP" .. L, fill, "TOP" .. Rt, 0, 0)
        t:SetPoint("BOTTOM" .. L, fill, "BOTTOM" .. Rt, 0, 0)
        t:SetWidth(fade.width * k * unit)
        t:SetVertexColor(fr, fg, fb, a * fade.alpha)
        p.fadeAlpha = fade.alpha
    end
    for _, key in ipairs(PRINT_PAST) do p[key]:SetShown(p.on[key] == true) end
end

-- Shows or hides the printed layers with the fill.
function Ink.PrintShown(m, on)
    local p = m.print
    if not p then return end
    p.frame:SetShown(on)
    for _, key in ipairs(PRINT_PAST) do p[key]:SetShown(on and p.on[key] == true) end
    if p.burst then p.burst:SetShown(on and p.on.burst == true) end
    if p.shatter then p.shatter:SetShown(on and p.on.shatter == true) end
end

end

-- Builds the material on bar. opts.id names its overlay view for Execute ("material" by
-- default); opts.mirror puts the angle at the top right and fills the bar from the right (it
-- drains left to right), the starting values of MaterialPaint's side and fillFrom. Returns m;
-- Render.MaterialPaint colors and lays it out, Render.MaterialValue and Render.MaterialGhost set
-- its values.
function Render.Material(bar, opts)
    opts = opts or {}
    local mirror = opts.mirror == true
    local fill = bar:GetStatusBarTexture()
    if fill then fill:SetTexture(WHITE) else
        bar:SetStatusBarTexture(WHITE)
        fill = bar:GetStatusBarTexture()
    end
    local well = bar.back
    if not well then
        well = bar:CreateTexture(nil, "BACKGROUND")
        well:SetAllPoints(bar)
        bar.back = well
    end
    well:SetTexture(WHITE)

    -- Both: a helper bar from the fill's origin, as wide as the middle stop's share of the bar
    -- from that end, takes the same values; its fill's free edge is the middle stop's place on
    -- the fill (layOrigin anchors it; MaterialPaint sizes it).

    local split = helperBar(bar)
    local lo, hi = Render.Solid(bar, "ARTWORK", 1), Render.Solid(bar, "ARTWORK", 1)
    lo:Hide()
    hi:Hide()

    -- Past the fill: a clip from the fill's edge to the bar's end. The ghost follows its own
    -- helper bar's fill and shows only here, so it never shows through the fill.

    local past = CreateFrame("Frame", nil, bar)
    past:SetClipsChildren(true)
    local ghostBar = helperBar(bar)
    ghostBar:SetAllPoints(bar)
    local ghost = Render.Solid(past, "ARTWORK", -1)
    ghost:SetPoint("TOPLEFT", ghostBar:GetStatusBarTexture(), "TOPLEFT", 0, 0)
    ghost:SetPoint("BOTTOMRIGHT", ghostBar:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    local glow = {}
    for i = 1, 3 do
        local t = past:CreateTexture(nil, "ARTWORK", nil, 2)
        t:SetTexture(Media.SHAPES.glowEdge, "CLAMP", "CLAMP")
        t:Hide()
        glow[i] = t
    end

    local view = Render.NewView(bar, { id = opts.id or "material" })
    local over = view.layer
    local grain = over:CreateTexture(nil, "ARTWORK", nil, 0)
    grain:SetAllPoints(bar)
    grain:Hide()
    local m = { bar = bar, host = bar, fill = fill, well = well, split = split, lo = lo, hi = hi, past = past,
        ghostBar = ghostBar, ghost = ghost, glow = glow, view = view, over = over, grain = grain, mirror = mirror,
        built = mirror, id = opts.id or "material" }
    layOrigin(m, mirror)

    -- Under the bar: the shell's soft outlines, kept out of the chassis by the outside mask.

    softUnder(m, bar)

    -- Over the overlay: the border flash, its own strokes, faded by the client's animation of
    -- its frame's alpha (no Lua runs while it fades), linear by the animation's default smoothing.

    local flash = Render.NewView(bar, { id = (opts.id or "material") .. ":flash" })
    local fade = flash.layer:CreateAnimationGroup()
    fade:SetToFinalAlpha(true)
    local out = fade:CreateAnimation("Alpha")
    out:SetFromAlpha(1)
    out:SetToAlpha(0)
    flash.layer:SetAlpha(0)
    flash.layer:Hide()
    m.flash = { view = flash, fade = fade, out = out }
    fade:SetScript("OnFinished", function() Render.MaterialFlashStop(m) end)
    m.masks = {
        angleMask(bar, bar, { well, fill, lo, hi }, mirror),
        angleMask(past, bar, { ghost, glow[1], glow[2], glow[3] }, mirror),
        angleMask(over, bar, { grain }, mirror),
    }
    m.glowMasked = true
    bar.material = m
    materialLevels(m)
    return m
end

-- A horizontal gradient from a at the left to b at the right, alpha in both ends. The client takes
-- no secret color in a gradient, so a color object at either end is drawn flat.
local function gradient(t, a, b, alpha)
    if a.GetRGB or b.GetRGB then return Render.Paint(t, a.GetRGB and a or b, alpha) end
    t:SetGradient("HORIZONTAL", CreateColor(a[1], a[2], a[3], alpha), CreateColor(b[1], b[2], b[3], alpha))
end

-- == A hidden class's fill ==
--
-- The client refuses a secret class to a gradient and to a table, so a fill piece gets one layer per
-- class over it, each in its class's own pair. Each wears a sheet with only that class's cell filled
-- (Daylight UI's own, by path), and SetSpriteSheetCell takes the secret class id, so only the unit's
-- class shows (Daylight UI's Gradients.PaintClassLayers as behavior). The class's flat color lies
-- under them, and stays alone on a fill with a bar texture or an inset face, which the sheets would cover.

-- A cell of those sheets in texels: without its size the client draws the whole sheet.
Render.CLASS_CELL = 64

-- Hides the class layers of piece key of m.
function Render.ClassLayersAway(m, key)
    local set = m.classes and m.classes[key]
    if not (set and set.on) then return end
    set.on = false
    for _, t in pairs(set.layers) do t:Hide() end
end

-- Shows class id's layer over fill piece t of m at alpha a: ends(pair) gives a class pair's two
-- colors in screen order. Whether they show.
function Render.ClassLayers(m, key, t, r, id, a, ends)
    local cells = r.pairs and m.file == WHITE and r.inset ~= 1 and ns.Daylight.ClassCells()
    if not cells then return Render.ClassLayersAway(m, key) end
    m.classes = m.classes or {}
    local set = m.classes[key] or { layers = {} }
    m.classes[key] = set
    set.on = true
    local cell = Render.CLASS_CELL
    for token, file in pairs(cells) do
        local pair, tex = r.pairs[token], set.layers[token]
        if pair and not tex then
            tex = m.bar:CreateTexture(nil, "ARTWORK", nil, 2)
            tex:SetTexture(file)
            tex:SetAllPoints(t)
            if m.masks then wearOne(m, m.masks[1], tex) end
            if m.tails then wearOne(m, m.tails[1], tex) end
            set.layers[token] = tex
        end
        if tex then
            if not ns.Daylight.Guarded(tex.SetSpriteSheetCell, tex, id, 4, 4, cell, cell) then return Render.ClassLayersAway(m, key) end
            local c0, c1 = ends(pair)
            gradient(tex, c0, c1, a)
            tex:Show()
        end
    end
    return true
end

-- Colors and lays out m from resolved values r; a field left out takes the Study 028 recipe's
-- value (Style.M028), else Study 027's (Style.R1).
--   w, h          the chassis in px (the bar's own size when left out)
--   scale         px per reference px (1); every px value below is in reference px
--   cut           the angle's size (0 square)
--   side          "left" or "right": the end the angle is on (Render.Material's opts.mirror:
--                 "right")
--   lean          "top" or "bottom": the corner the angle cuts ("top")
--   tail          { cut, lean }: the other end's own angle (cut 0 or nil square; lean
--                 "bottom" when left out)
--   fillFrom      "left" or "right": the end the fill grows from (opts.mirror: "right")
--   gradientFrom  "left" or "right": the screen end the pair starts at ("left")
--   mode          "chromatic" (from to to), "dark" (dark), "both" (both[1], both[2] at bothAt,
--                 from), "stops" (stops[1], stops[2] at stopAt, stops[3], from the fill's
--                 origin to its free end, over the fill), or "flat" (flat: { r, g, b } or a
--                 color object, maybe secret)
--   pairs         with a hidden class's color as from and to: every class's own pair by token, for
--                 its layers over the fill
--   from, to      the gradient's pair, from gradientFrom's end; dark, both, bothAt, stops,
--                 stopAt, flat
--   comic         the comic look: Ink.Paint's and Ink.Print's values. The border is an ink outline then
--   accents       { lead, hatch, fault } (each nil for none; reference px): lead { color, glow,
--                 glowAlpha, edge, edgeAlpha } the glow and edge on the fill's free end; hatch
--                 { color, alpha, pitch } over the chassis; fault { color, alpha, width, inset,
--                 bottom } a line along the bottom
--   texture       the fill's bar texture, a Media.BarFile key (nil: flat); each Both piece and
--                 each stop's piece draws it whole
--   alpha         the fill's opacity; it multiplies the Both pieces and the glow; 0 hides them
--   well, wellAlpha                 the empty chassis
--   ghostOn, ghost, ghostAlpha      the lost health past the fill
--   glow, glowFactor                the internal vibrancy: strength 0 to 100 (0 none) and the
--                                   sigma factor
--   grain                           its opacity (0 or false: smooth)
--   identity      { kind ("underline", "spine", "none"), color, alpha, weight, span } (span:
--                 Construct.MaterialStrokes)
--   border        { color, alpha, size } (color nil: from; a flash is Render.MaterialFlash)
--   glowColor     the vibrancy's own color
--   bloom         { alpha, sigma, spread, color, saturation } (color nil: the fill's start
--                 color; saturation 0 to 1, 0 a gray of the same luminance)
--   shadow        { alpha, sigma, spread, x, y, color } (x right, y up)
-- sigma is a Gaussian's stdDeviation, drawn with the browser's spread (Construct.BlurSigma).
-- The vibrancy takes the fill's color at its leading edge, the end away from fillFrom. Side and
-- fillFrom are set at each paint, apart: masks, strokes and soft outlines follow the side; the
-- reverse fill, the Both split, the clip past the fill and the vibrancy follow the origin. Each
-- layer's opacity is its value here, exactly. A paint whose values equal the last one's only
-- puts the levels back.

-- Whether the glow quads wear the angle mask (an in-game test switch: false draws them
-- unmasked from the next paint).
Render.GlowMasked = true


-- Equal resolved values, a color object (GetRGB, maybe secret) by identity.
local function sameValues(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or a.GetRGB or b.GetRGB then return a == b end
    -- Reads every key, so the work does not depend on the order pairs visits them in.
    local same = true
    for k, v in pairs(a) do
        local w = b[k]
        if v ~= w and not (type(v) == "table" and sameValues(v, w)) then same = false end
    end
    for k in pairs(b) do
        if type(a[k]) == "nil" then same = false end
    end
    return same
end

local function copyValues(t)
    if type(t) ~= "table" or t.GetRGB then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copyValues(v) end
    return out
end

-- The first of the values that is not nil.
local function pick(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "nil" then return v end
    end
end

-- The chassis a flash draws on: its size, cut and scale, side and shape as last painted, and the
-- size of a px.
local function flashKey(m)
    local shape = m.flashShape
    if not shape then return nil end
    return table.concat({ shape[1], shape[2], shape[3], shape[4], tostring(m.mirror), Construct.ShapeKey(m.shape),
        Geometry.Px(m.bar, 1) }, ":")
end

-- Draws the running flash's outline (m.flash.o) on the chassis as last painted.
local function flashStrokes(m)
    local fl, shape, o = m.flash, m.flashShape, m.flash.o
    local list = Construct.MaterialStrokes(shape[1], shape[2], shape[3], { host = fl.view.id,
        border = { size = (o.size or 0) * shape[4], alpha = 1 }, name = "flash", tint = "matFlash", mirror = m.mirror,
        shape = m.shape })
    list.mode = "owner"
    list.colors = { matFlash = o.color }
    Render.Execute(fl.view, list)
    fl.key = flashKey(m)
end

function Render.MaterialPaint(m, r)
    local R, M = Style.R1, Style.M028
    local bar, fill = m.bar, m.fill
    local comic = Ink.Printed(r.comic)
    materialLevels(m)
    wearAngles(m, true)
    if m.glowMasked ~= Render.GlowMasked then
        local clip = { m.masks[2] }
        if m.tails then clip[2] = m.tails[2] end
        for _, t in ipairs(m.glow) do
            for _, mk in ipairs(clip) do
                if Render.GlowMasked then t:AddMaskTexture(mk) else t:RemoveMaskTexture(mk) end
            end
        end
        m.glowMasked = Render.GlowMasked
        m.last = nil
    end
    -- The chassis's size and the size of a px count with the values: the bar's own size when r
    -- gives none.

    local W, H = r.w, r.h
    if not (W and H) then W, H = Geometry.SizePx(bar) end
    local unit = Geometry.Px(bar, 1)
    local file = Media.BarFile(r.texture)
    if m.last and m.file == file and sameValues(m.last, r) and m.lastW == W and m.lastH == H and m.lastPx == unit and m.foot == Style.Foot then return end
    m.foot = Style.Foot
    m.last, m.lastW, m.lastH, m.lastPx = copyValues(r), W, H, unit

    -- A chassis with no area draws nothing.

    local empty = (W and W <= 0) or (H and H <= 0)
    if empty then W = nil end
    fill:SetTexture(file)
    if m.file ~= file then
        m.lo:SetTexture(file)
        m.hi:SetTexture(file)
        m.file = file
    end
    m.well:SetTexture(WHITE)
    m.past:Show()
    m.over:Show()
    local k = r.scale or 1
    local cut = math.max(0, r.cut or R.cut) * k

    -- The orientation, two choices apart: the angle's side and the fill's origin. Each moves
    -- only its own pieces, at this paint.

    local side, origin = r.side, r.fillFrom
    local mirror = side == "right" or (side == nil and m.built)
    local right = origin == "right" or (origin == nil and m.built)
    if right ~= m.fillRight then layOrigin(m, right) end
    if mirror ~= m.mirror then laySide(m, mirror) end
    local tail = r.tail or {}
    m.shape = nil
    if r.accents then accentFrame(m) end
    if comic then Ink.PrintFrame(m) end
    if r.lean or r.tail then
        m.shape = { lean = r.lean, tail = { cut = math.max(0, tail.cut or 0) * k, lean = tail.lean } }
        if m.shape.tail.cut > 0 and not m.tails then materialTails(m) end
    end
    local S = Media.SHAPES

    layAngle(m, cut, H)
    paintWell(m.well, r.well or M.well, empty and 0 or (r.wellAlpha or 1))

    local a, mode = r.alpha or 1, r.mode or "chromatic"
    local from, to = r.from or M.classes.DRUID[1], r.to or M.classes.DRUID[2]
    local pair = from
    local gr, gg, gb, start

    -- The colors in screen order, the pair's start at gradientFrom's end; the vibrancy takes the
    -- one at the fill's free end.

    local startLeft = r.gradientFrom ~= "right"
    local hid = from.GetRGB and from.id
    local class, onFill, onLo, onHi = type(hid) ~= "nil", nil, nil, nil
    if mode == "both" then
        local both = r.both or R.both
        local c0, c1 = both[1], from
        if not startLeft then c0, c1 = from, both[1] end
        fill:SetVertexColor(1, 1, 1, 0)    -- look-ok: the fill clear under the Both pieces
        gradient(m.lo, c0, both[2], a)
        gradient(m.hi, both[2], c1, a)
        local at = r.bothAt or R.bothAt
        if not startLeft then at = 1 - at end
        if W then m.split:SetWidth(Geometry.Px(bar, W * (right and 1 - at or at))) end
        local e = right and c0 or c1
        gr, gg, gb = channels(e)
        start = both[1]
        if class and startLeft then
            onHi = function(p) return both[2], p[1] end
        elseif class then
            onLo = function(p) return p[1], both[2] end
        end
    elseif mode == "stops" then

        -- Three colors over the fill from its origin: the Both pieces and split, the split's
        -- share stopAt from the origin.

        local s = r.stops or { from, from, to }
        local c0, c1, c2 = s[1], s[2], s[3]
        fill:SetVertexColor(1, 1, 1, 0)    -- look-ok: the fill clear under its stops
        if right then
            gradient(m.lo, c2, c1, a)
            gradient(m.hi, c1, c0, a)
        else
            gradient(m.lo, c0, c1, a)
            gradient(m.hi, c1, c2, a)
        end
        if W then m.split:SetWidth(Geometry.Px(bar, W * (r.stopAt or 0.5))) end
        gr, gg, gb, start, pair = c2[1], c2[2], c2[3], c0, c0
    elseif mode == "flat" then
        start = r.flat or R.dark
        gr, gg, gb = channels(start)
        fill:SetVertexColor(gr, gg, gb, a)
    else
        if mode == "dark" then from, to = r.dark or R.dark, r.dark or R.dark end
        local c0, c1 = from, to
        if not startLeft then c0, c1 = to, from end
        gradient(fill, c0, c1, a)
        local e = right and c0 or c1
        gr, gg, gb = channels(e)
        start = from
        if class and mode ~= "dark" then
            onFill = function(p) return p[startLeft and 1 or 2], p[startLeft and 2 or 1] end
        end
    end
    if onFill then Render.ClassLayers(m, "fill", fill, r, hid, a, onFill) else Render.ClassLayersAway(m, "fill") end
    if onLo then Render.ClassLayers(m, "lo", m.lo, r, hid, a, onLo) else Render.ClassLayersAway(m, "lo") end
    if onHi then Render.ClassLayers(m, "hi", m.hi, r, hid, a, onHi) else Render.ClassLayersAway(m, "hi") end
    if r.glowColor then gr, gg, gb = channels(r.glowColor) end
    m.mode = mode

    local ghost, ga = r.ghost or R.ghost, r.ghostAlpha or R.ghostAlpha
    m.ghost:SetVertexColor(ghost[1], ghost[2], ghost[3], ga)
    m.ghost:SetShown(r.ghostOn ~= false and ga > 0)
    m.ghostAlpha = ga

    -- The vibrancy past the fill's leading edge: quads on the edge, reaching away from the fill.

    local q = H and not empty and Construct.GlowQuads(pick(r.glow, M.vibrancy), H, r.glowFactor or R.glow.factor, k) or nil
    m.glowOn = q ~= nil
    if q then
        local w = Geometry.Px(bar, q.w)
        local L, Rt = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
        local u0, u1 = right and 1 or 0, right and 0 or 1
        for i, quad in ipairs(q.quads) do
            local t = m.glow[i]
            t:ClearAllPoints()
            if i == 1 then
                t:SetPoint("TOP" .. L, fill, "TOP" .. Rt, 0, 0)
                t:SetSize(w, Geometry.Px(bar, quad.h))
            elseif i == 2 then
                t:SetPoint("TOP" .. L, fill, "TOP" .. Rt, 0, -Geometry.Px(bar, q.cap))
                t:SetPoint("BOTTOM" .. L, fill, "BOTTOM" .. Rt, 0, Geometry.Px(bar, q.cap))
                t:SetWidth(w)
            else
                t:SetPoint("BOTTOM" .. L, fill, "BOTTOM" .. Rt, 0, 0)
                t:SetSize(w, Geometry.Px(bar, quad.h))
            end
            t:SetTexCoord(u0, u1, quad.v0, quad.v1)
            t:SetVertexColor(gr, gg, gb, a)
            t.on = quad.h > 0
        end
    end

    local grain = r.grain
    if grain == nil then grain = R.grain.alpha end
    if grain and grain > 0 and W then
        m.grain:SetTexture(S.grain, "REPEAT", "REPEAT", "NEAREST")
        m.grain:SetTexCoord(0, W / Media.GRAIN_SIZE, 0, H / Media.GRAIN_SIZE)
        m.grain:SetVertexColor(1, 1, 1, grain)
        m.grain:Show()
    else
        m.grain:Hide()
    end

    -- The accents over the fill, under the border.

    local ac = m.accents
    if ac then
        local acc = r.accents or {}
        local live = not empty and acc or {}
        -- Keep the hatch at the chassis's pitch. Only its clip follows the native
        -- status texture, so even a secret fill edge never needs measuring.
        if (acc.fillOnly == true) ~= (ac.fillOnly == true) then
            ac.fillOnly = acc.fillOnly == true
            ac.frame:ClearAllPoints()
            ac.frame:SetAllPoints(ac.fillOnly and m.fill or m.bar)
        end
        ac.frame:Show()
        paintLead(m, ac, live.lead, H, k, right)
        paintHatch(m, ac, live.hatch, W, H, k)
        paintFault(m, ac, live.fault, W, H, k)
    end

    -- The bloom and the shadow: the chassis grown, blurred and drawn outside it, under the bar.
    -- The bloom takes the fill's start color unless it has its own, at its saturation (a plain
    -- color only; a color object goes to the setters as it is); the shadow moves y up.

    local bl, sh = r.bloom or {}, r.shadow or {}
    m.bloom.follow = bl.color == nil
    m.bloom.alpha = pick(bl.alpha, M.bloom.alpha)
    m.bloom.saturation = pick(bl.saturation, M.bloom.saturation)
    local bc = bl.color or start
    if type(bc) == "table" and not bc.GetRGB then bc = Style.Saturate(bc, m.bloom.saturation) end
    m.bloom.color = bc
    paintSofts(m, W, H, cut, k,
        { color = bc, alpha = m.bloom.alpha, sigma = pick(bl.sigma, M.bloom.sigma), spread = pick(bl.spread, M.bloom.spread) },
        { color = sh.color or M.shadow.color, alpha = pick(sh.alpha, M.shadow.alpha), sigma = pick(sh.sigma, M.shadow.sigma),
            spread = pick(sh.spread, M.shadow.spread), x = pick(sh.x, 0), y = pick(sh.y, -M.shadow.y) })

    -- The strokes on whole pixels, each pixel its exact share: the border on the chassis's whole
    -- outline, the angle's slanted side included, with mitered corners, and the identity stroke.
    -- The border's color is the gradient's pair start unless it has its own.

    local b = r.border or {}
    local borderColor = b.color or pair
    local I, id = R.identity, r.identity or {}
    if W then m.flashShape = { math.floor(W + 0.5), math.floor(H + 0.5), cut, k } elseif empty then m.flashShape = nil end
    if comic then
        Ink.Paint(m, W, H, cut, k, { color = borderColor, size = pick(b.size, M.border.size), alpha = pick(b.alpha, M.border.alpha) },
            comic)
        if W then Ink.Print(m, W, H, k, right, comic, gr, gg, gb, a) end
    else
        Ink.Away(m)
        if m.print then
            m.print.on = {}
            Ink.PrintShown(m, false)
            if m.print.ghostTone then
                m.print.ghostTone:Hide()
                Ink.LayGhost(m, 0, false, H, right)
            end
        end
    end
    paintStrokes(m, W, H, cut, { size = comic and 0 or pick(b.size, M.border.size) * k, alpha = pick(b.alpha, M.border.alpha) },
        { kind = id.kind or "underline", weight = (id.weight or I.weight) * k, alpha = id.alpha or I.alpha, inset = I.inset * k,
            span = id.span },
        { matBorder = borderColor, matIdentity = id.color or R.cream })

    -- A running flash follows the chassis: drawn again on a new shape, ended when none is left.

    local fl = m.flash
    if fl.kind and flashKey(m) ~= fl.key then
        if m.flashShape then flashStrokes(m) else Render.MaterialFlashStop(m) end
    end
    local shown = a > 0 and not empty
    Render.FillShown(bar, shown)
    m.hidFill = not shown
end

-- Sets the material's range and value: the bar and the Both helper take them as given, the
-- ghost's helper takes the range. Values go straight to the client, secret or not. No v sets
-- the range alone; interp (Enum.StatusBarInterpolation) glides to it.
function Render.MaterialValue(m, lo, hi, v, interp)
    m.bar:SetMinMaxValues(lo, hi)
    m.split:SetMinMaxValues(lo, hi)
    m.ghostBar:SetMinMaxValues(lo, hi)
    if type(v) == "nil" then return end
    if interp then
        m.bar:SetValue(v, interp)
        m.split:SetValue(v, interp)
        return
    end
    m.bar:SetValue(v)
    m.split:SetValue(v)
end

-- The ghost's value, at once or gliding by interp (Enum.StatusBarInterpolation).
function Render.MaterialGhost(m, v, interp)
    if interp then m.ghostBar:SetValue(v, interp) else m.ghostBar:SetValue(v) end
end

-- Shows or hides the ghost and its dots.
function Render.MaterialGhostShown(m, on)
    m.ghost:SetShown(on)
    if m.print then m.print.ghostTone:SetShown(on and m.print.on.ghostTone == true) end
end

-- The ghost's dots and their opacity, or nil on a material that draws none.
function Render.GhostDots(m)
    local p = m.print
    if p and p.on and p.on.ghostTone then return p.ghostTone, p.ghostAlpha, p.ghostRgb end
end

-- Hands a client duration object to the bar and the stops' split helper, so both fills run on
-- the client's own timer (StatusBar:SetTimerDuration; interp and dir as it takes them).
-- splitOnly catches the helper up with a bar already running.
function Render.MaterialTimer(m, d, interp, dir, splitOnly)
    if not splitOnly then m.bar:SetTimerDuration(d, interp, dir) end
    m.split:SetTimerDuration(d, interp, dir)
end

-- == The eye panel (Eyes.lua) ==

do

local function maskFile(t, file)
    if t.file == file then return end
    t.file, t.bounds = file, true
    t:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
end

-- One part of a panel: its well, its picture twice (as it is, and in the dots' color through their
-- mask) and its outlines, on a frame that moves when the panel is cut.
local function eyePane(e)
    local f = CreateFrame("Frame", nil, e.frame)
    f:EnableMouse(false)
    local p = { frame = f, keyline = Render.Ink(f, "BORDER", 1), border = Render.Ink(f, "BORDER", 2) }
    p.well, p.art, p.dots = Render.Solid(f, "ARTWORK", 0), Render.Solid(f, "ARTWORK", 1), Render.Solid(f, "ARTWORK", 2)
    p.shape, p.part, p.print = f:CreateMaskTexture(), f:CreateMaskTexture(), f:CreateMaskTexture()
    for _, t in ipairs({ p.well, p.art, p.dots }) do t:AddMaskTexture(p.shape) end
    p.dots:AddMaskTexture(p.print)
    p.red, p.redShape = Render.Solid(f, "BACKGROUND", 0), f:CreateMaskTexture()
    p.red:AddMaskTexture(p.redShape)
    return p
end

-- The flat print behind part p of a panel, size px up and out from the box at x, y; nil draws none.
local function eyePrint(p, f, box, unit, o)
    p.red:SetShown(o.print ~= nil)
    if not o.print then return end
    local c, off = o.print.color, o.print.size * o.k
    local dx = o.mirror and -off or off
    for _, t in ipairs({ p.red, p.redShape }) do
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", (box.x + dx) * unit, -(box.y - off) * unit)
        t:SetSize(box.w * unit, box.h * unit)
    end
    p.red:SetVertexColor(c[1], c[2], c[3], o.print.alpha)
end

-- The eye panel over body, a child of host. It draws nothing until Render.EyePanelPaint.
function Render.EyePanel(host, body)
    local f = CreateFrame("Frame", nil, host)
    f:EnableMouse(false)
    f:SetAllPoints(body)
    f:Hide()
    return { frame = f, body = body, panes = {} }
end

function Render.EyePanelLevel(e, level)
    e.frame:SetFrameLevel(level)
    for _, p in ipairs(e.panes) do p.frame:SetFrameLevel(level) end
end

function Render.EyePanelAway(e) e.frame:Hide() end

-- The panel's part of the cut: part 1 or 2 with it cut, nil whole.
local function eyePart(p, part, file)
    if part then maskFile(p.part, file) end
    if (part ~= nil) == (p.cut == true) then return end
    p.cut = part ~= nil
    for _, t in ipairs({ p.well, p.art, p.dots, p.red }) do
        if p.cut then t:AddMaskTexture(p.part) else t:RemoveMaskTexture(p.part) end
    end
end

-- Paints panel e. o: w (the body's px), cut (its top corner's px), lean (its far end's px out for each px up), k (px per reference px), h (px),
-- mirror, file and art (Style.EYES.art), cell the art's cell on a sheet (maybe secret; already mirrored), tint 0 to 1 toward color, deep the dots' color, light (a
-- bright class: warm dots), dots their opacity, alpha the picture's, border and keyline { color,
-- alpha, size }, print { color, alpha, size } the flat color behind it (nil: none), split 0 to 1 the way an
-- interrupt has pulled it apart. A color object the client
-- hides goes to the setter whole: it floods in at half way and has no dots.
function Render.EyePanelPaint(e, o)
    local E, C, k = Style.EYES, Media.COMIC, o.k
    local unit = Geometry.Px(e.frame, 1)

    -- The same values again draw nothing. A secret cell can't be compared, so it is always painted.

    if secret(o.cell) then
        e.last = nil
    elseif e.last and e.unit == unit and sameValues(e.last, o) then
        return e.frame:Show()
    else
        e.last, e.unit = copyValues(o), unit
    end
    local side = o.mirror and "right" or "left"
    local pts, box = Construct.EyePanel(o.w, o.h, o.cut, E.foot * k, o.mirror, o.lean)
    local q = math.max(0, math.min(1, (o.h / k - E.rest) / (E.full - E.rest)))
    local x, y, w, h = Construct.EyeArt(o.w, box, o.art.aspect, o.art, q, E, o.mirror)
    local split = o.split or 0
    local shapes = { pts }
    if split > 0 then
        shapes = { Construct.EyeCut(pts, box, o.mirror) }
    end
    -- The rise follows the panel's height, so the gap along the cut is as wide on a low panel.

    local away, rise = E.cut.x * split * k * unit, E.cut.y * split * o.h / E.full * unit
    local hidden = o.color.GetRGB
    local dots = not hidden and (o.dots or 0) or 0
    local function mix(a, b) return a + (b - a) * o.tint end
    for i = 1, 2 do
        local p, shape = e.panes[i], shapes[i]
        if shape and not p then
            p = eyePane(e)
            p.frame:SetFrameLevel(e.frame:GetFrameLevel())
            e.panes[i] = p
        end
        if p then p.frame:SetShown(shape ~= nil) end
        if shape then
            local f, dir = p.frame, (i == 1) == (o.mirror ~= true) and -1 or 1
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", e.body, "TOPLEFT", dir * away, i == 1 and -rise or rise)
            f:SetSize(o.w * unit, unit)
            maskFile(p.shape, C.panel[side])
            maskFile(p.print, C.dots[side])
            maskFile(p.redShape, C.panel[side])
            eyePrint(p, f, box, unit, o)
            eyePart(p, split > 0 and i or nil, C.cut[side][i])
            for _, t in ipairs({ p.well, p.shape, p.part, p.print }) do
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", f, "TOPLEFT", box.x * unit, -box.y * unit)
                t:SetSize(box.w * unit, box.h * unit)
            end
            p.well:SetVertexColor(E.well[1], E.well[2], E.well[3], 1)
            for _, t in ipairs({ p.art, p.dots }) do
                if t.file ~= o.file then
                    t.file = o.file
                    t:SetTexture(o.file)
                end
                if o.art.rows then
                    ns.Daylight.Guarded(t.SetSpriteSheetCell, t, o.cell, o.art.rows, o.art.cols, o.art.w, o.art.h)
                else
                    t:SetTexCoord(o.mirror and 1 or 0, o.mirror and 0 or 1, 0, 1)
                end
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", f, "TOPLEFT", x * unit, -y * unit)
                t:SetSize(w * unit, h * unit)
            end
            if hidden then
                p.art:SetVertexColor(1, 1, 1, 1)
                if o.tint >= 0.5 then p.art:SetVertexColor(o.color:GetRGB()) end
            else
                local c, far = o.color, E.cool
                local near = { mix(1, c[1]), mix(1, c[2]), mix(1, c[3]) }
                far = { mix(1, far[1]), mix(1, far[2]), mix(1, far[3]) }
                if o.mirror then near, far = far, near end
                gradient(p.art, near, far, 1)
            end
            p.art:SetAlpha(o.alpha)
            p.dots:SetShown(dots > 0)
            if dots > 0 then
                local d = o.light and E.warm or o.deep
                p.dots:SetVertexColor(d[1], d[2], d[3], 1)
                p.dots:SetAlpha(dots * o.alpha)
            end
            local b, l = o.border, o.keyline
            Render.InkPaint(p.border, f, o.w, 1, shape, 0, b.size * k, b.color, b.alpha)
            Render.InkPaint(p.keyline, f, o.w, 1, shape, b.size * k, (b.size + l.size) * k, l.color, l.alpha)
        end
    end
    e.frame:Show()
end

-- A class figure behind body, a child of host: it draws nothing until Render.FigurePaint.
function Render.Figure(host, body)
    local f = CreateFrame("Frame", nil, host)
    f:EnableMouse(false)
    f:Hide()
    return { frame = f, body = body, art = f:CreateTexture(nil, "ARTWORK") }
end

function Render.FigureLevel(e, level) e.frame:SetFrameLevel(level) end

function Render.FigureAway(e) e.frame:Hide() end

-- Paints figure e from file, stretched to w by h px. o: x, y its bottom outer corner from the body's top outer
-- corner, px in along the body and down; mirror; color; alpha;
-- dead: gray, and that share as bright.
function Render.FigurePaint(e, file, w, h, o)
    local unit = Geometry.Px(e.frame, 1)
    local corner, dir = o.mirror and "TOPRIGHT" or "TOPLEFT", o.mirror and -1 or 1
    if e.file ~= file then
        e.file = file
        e.art:SetTexture(file)
    end
    e.frame:ClearAllPoints()
    e.frame:SetPoint(o.mirror and "BOTTOMRIGHT" or "BOTTOMLEFT", e.body, corner, dir * o.x * unit, -o.y * unit)
    e.frame:SetSize(w * unit, h * unit)
    e.art:SetAllPoints()
    e.art:SetTexCoord(o.mirror and 1 or 0, o.mirror and 0 or 1, 0, 1)
    local c, light = o.color, o.dead or 1
    e.art:SetDesaturated(o.dead ~= nil)
    e.art:SetVertexColor(c[1] * light, c[2] * light, c[3] * light, o.alpha)
    e.frame:Show()
end

-- An interrupt's word over body, a child of host, with a burst behind it. It draws nothing until Render.ImpactPaint.
function Render.Impact(host, body)
    local f = CreateFrame("Frame", nil, host)
    f:EnableMouse(false)
    f:Hide()
    local e = { frame = f, body = body, burst = f:CreateTexture(nil, "ARTWORK", nil, 1), word = f:CreateTexture(nil, "ARTWORK", nil, 2) }
    e.burst:SetTexture(Media.WORDS.burst.file)
    e.burst:SetPoint("CENTER", f)
    e.word:SetPoint("CENTER", f)
    return e
end

function Render.ImpactAway(e) e.frame:Hide() end

-- Paints word (a key of Media.WORDS) w px wide, its middle x, y px from the body's bottom inner corner, out and down. burst
-- its burst's width in px, 0 for none.
function Render.ImpactPaint(e, word, w, x, y, burst, alpha, mirror)
    local W, unit = Media.WORDS[word], Geometry.Px(e.frame, 1)
    if e.file ~= W.file then
        e.file = W.file
        e.word:SetTexture(W.file)
    end
    e.frame:SetSize(unit, unit)
    e.frame:ClearAllPoints()
    e.frame:SetPoint("CENTER", e.body, mirror and "BOTTOMLEFT" or "BOTTOMRIGHT", (mirror and -x or x) * unit, -y * unit)
    e.word:SetSize(w * unit, w / W.aspect * unit)
    e.burst:SetShown(burst > 0)
    e.burst:SetSize(math.max(burst, 1) * unit, math.max(burst, 1) / Media.WORDS.burst.aspect * unit)
    e.frame:SetAlpha(alpha)
    e.frame:Show()
end

-- A text in the comic look's big italic face with a thick ink outline, on host.
function Render.ComicLabel(host, word)
    local t = host:CreateFontString(nil, "OVERLAY")
    t.word = word
    return t
end

function Render.ComicText(t, px, c, a)
    local size = Geometry.Px(t:GetParent(), px)
    if t.px ~= size then
        t.px = size
        if not t:SetFont(Media.FontFile(Media.DISPLAY), size, "THICKOUTLINE") then
            t:SetFont(Media.FALLBACK_FONT, size, "THICKOUTLINE")
        end
        t:SetText(t.word)
    end
    t:SetTextColor(c[1], c[2], c[3], a)
end

end

-- == The flagged look: a second state shown by a secret flag ==
--
-- A flag the client keeps secret (the cast's not-interruptible) picks between the painted look
-- and the flagged one only through FromBoolean setters. Over the fill: the flagged stops on two
-- pieces that follow the stops' pieces; the border drawn again on its own view; the lead and the
-- bloom recolored; the hatch shown. The painted fill and border take the opposite alpha. nil
-- or a plain flag puts the painted look back.

local function colorOf(c, a) return CreateColor(c[1], c[2], c[3], a) end

local function unflag(m)
    local f = m.flagged
    if not f or not f.on then return end
    f.on = false
    f.view.layer:Hide()
    m.fill:SetAlpha(1)
    m.lo:SetAlpha(1)
    m.hi:SetAlpha(1)
    m.view.layer:SetAlpha(1)
    local a = m.accents
    if a then
        if a.flagLo then a.flagLo:Hide() end
        if a.flagHi then a.flagHi:Hide() end
        for _, t in ipairs(a.lead) do
            if t.rgb then t:SetVertexColor(t.rgb[1], t.rgb[2], t.rgb[3], t.alpha) end
        end
        if a.hatch then
            a.hatch:SetAlpha(a.hatchAlpha)
            a.hatch:SetShown(a.hatchOn == true)
        end
    end
    local p = m.print
    if p and p.rgb then
        p.end_:SetVertexColor(p.rgb[1], p.rgb[2], p.rgb[3], p.alpha)
        p.fade:SetVertexColor(p.rgb[1], p.rgb[2], p.rgb[3], p.alpha * (p.fadeAlpha or 1))
    end
    local bl, c = m.bloom, m.bloom.color
    if type(c) == "table" and not c.GetRGB then
        for i = 1, bl.used do bl.pool[i]:SetVertexColor(c[1], c[2], c[3], bl.alpha) end
    end
    bl.tint = nil
end

-- o: { stops, stopAt (as MaterialPaint's), alpha, border { color, alpha, size }, lead and edge
-- (colors of the glow and its edge), bloom (a color), hatch { color, alpha, pitch } }. Draws after
-- MaterialPaint, on the chassis it last painted.
function Render.MaterialFlag(m, flag, o)
    if not secret(flag) or not o then return unflag(m) end
    local shape = m.flashShape
    if not shape then return unflag(m) end
    local W, H, cut, k = shape[1], shape[2], shape[3], shape[4]
    local f = m.flagged
    if not f then
        f = { view = Render.NewView(m.bar, { id = m.id .. ":flag" }) }
        m.flagged = f
        materialLevels(m)
    end
    f.on = true
    local fresh = m.accents == nil
    local a = accentFrame(m)
    if fresh then layAngle(m, cut, H) end
    local al = o.alpha or 1
    local s = o.stops
    local three = m.mode == "stops" or m.mode == "both"

    -- The fill: the flagged stops over the painted pieces, which follow the fill and the split.

    local lo, hi = accentNamed(m, a, "flagLo", 1), accentNamed(m, a, "flagHi", 1)
    lo:SetTexture(m.file)
    hi:SetTexture(m.file)
    lo:ClearAllPoints()
    lo:SetAllPoints(m.lo)
    hi:ClearAllPoints()
    hi:SetAllPoints(m.hi)
    if m.fillRight then
        gradient(lo, s[3], s[2], al)
        gradient(hi, s[2], s[1], al)
    else
        gradient(lo, s[1], s[2], al)
        gradient(hi, s[2], s[3], al)
    end
    if not three then

        -- A flat or two-color fill has no split of its own at the flagged stop: the pieces take
        -- the split helper at stopAt.

        m.split:SetWidth(Geometry.Px(m.bar, W * (o.stopAt or 0.5)))
    end
    local shown = m.bar.fillHidden ~= true
    lo:SetShown(shown)
    hi:SetShown(shown)
    lo:SetAlphaFromBoolean(flag, 1, 0)
    hi:SetAlphaFromBoolean(flag, 1, 0)
    if three then
        m.lo:SetAlphaFromBoolean(flag, 0, 1)
        m.hi:SetAlphaFromBoolean(flag, 0, 1)
    else
        m.fill:SetAlphaFromBoolean(flag, 0, 1)
    end

    -- The border on its own view, the painted one's view faded out by the same flag.

    local b = o.border or {}
    local list = Construct.MaterialStrokes(W, H, cut, { host = f.view.id, prefix = m.id .. ":flag",
        border = { size = (b.size or 0) * k, alpha = b.alpha or 1 }, tint = "matFlag", mirror = m.mirror, shape = m.shape })
    list.mode, list.colors = "owner", { matFlag = b.color or s[2] }
    Render.Execute(f.view, list)
    f.view.layer:Show()
    f.view.layer:SetAlphaFromBoolean(flag, 1, 0)
    m.view.layer:SetAlphaFromBoolean(flag, 0, 1)

    -- The printed fill's slanted end and the dots past it, in the flagged stop at the free end.

    local p = m.print
    if p and p.rgb then
        local faint = p.fadeAlpha or 1
        p.end_:SetVertexColorFromBoolean(flag, colorOf(s[3], al), colorOf(p.rgb, p.alpha))
        p.fade:SetVertexColorFromBoolean(flag, colorOf(s[3], al * faint), colorOf(p.rgb, p.alpha * faint))
    end

    -- The lead and the bloom in the flagged colors; the hatch.

    for _, t in ipairs(a.lead) do
        local c = t.part == "edge" and (o.edge or o.lead) or o.lead
        if t.rgb and c then
            t:SetVertexColorFromBoolean(flag, colorOf(c, t.alpha), colorOf(t.rgb, t.alpha))
        end
    end
    local bl, bc = m.bloom, m.bloom.color
    if o.bloom and type(bc) == "table" and not bc.GetRGB then
        for i = 1, bl.used do
            bl.pool[i]:SetVertexColorFromBoolean(flag, colorOf(o.bloom, bl.alpha), colorOf(bc, bl.alpha))
        end
        bl.tint = nil
    end
    if o.hatch then
        local was = a.hatchOn
        paintHatch(m, a, o.hatch, W, H, k)
        a.hatchOn = was
        if a.hatch then a.hatch:SetAlphaFromBoolean(flag, o.hatch.alpha, 0) end
    end
end

-- A flat material's fill and glow in c ({ r, g, b } or a color object, maybe secret) at alpha a,
-- with nothing else repainted: color by health on each change of health.
function Render.MaterialFlat(m, c, a)
    if m.mode ~= "flat" then return end
    local r, g, b = channels(c)
    m.fill:SetVertexColor(r, g, b, a)
    for _, t in ipairs(m.glow) do t:SetVertexColor(r, g, b, a) end
    local p = m.print
    if p then
        p.end_:SetVertexColor(r, g, b, a)
        p.fade:SetVertexColor(r, g, b, a * (p.fadeAlpha or 1))
    end
    if m.bloom.follow then
        if type(c) == "table" and not c.GetRGB then r, g, b = unpack(Style.Saturate(c, m.bloom.saturation)) end
        for i = 1, m.bloom.used do m.bloom.pool[i]:SetVertexColor(r, g, b, m.bloom.alpha) end
        m.bloom.tint = nil
    end
end

-- Flashes m's border: the outline o.size reference px wide in o.color ({ r, g, b }) over the border at
-- rest, from full strength to clear over o.time seconds by the client's animation. A new flash
-- takes over a running one; a time of 0 or a size of 0 draws none. kind names it (m.flash.kind
-- while it runs).
function Render.MaterialFlash(m, kind, o)
    local fl = m.flash
    Render.MaterialFlashStop(m)
    local shape = m.flashShape or {}
    local W, k = shape[1], shape[4] or 1
    local t, size = o.time or 0, (o.size or 0) * k
    if not W or t <= 0 or size <= 0 then return end
    fl.o = o
    flashStrokes(m)
    fl.kind = kind
    fl.out:SetDuration(t)
    fl.view.layer:SetAlpha(1)
    fl.view.layer:Show()
    fl.fade:Play()
end

-- Ends m's flash at once: the animation stopped, the flash clear and hidden.
function Render.MaterialFlashStop(m)
    local fl = m.flash
    fl.kind = nil
    if fl.fade:IsPlaying() then fl.fade:Stop() end
    fl.view.layer:SetAlpha(0)
    fl.view.layer:Hide()
end

-- Puts the material away so the bar draws as a plain status bar again: the masks solid and
-- taken off every texture, the clip, overlay and Both pieces hidden, the bar's back shown for
-- the body that takes it. The fill shows again only if the material's own paint hid it
-- (m.hidFill); a fill the surface hid with Render.FillShown stays hidden. The next
-- MaterialPaint brings it back whole.
function Render.MaterialAway(m)
    m.mode, m.glowOn, m.last, m.drawnKey = nil, false, nil, nil
    if m.hidFill then
        m.hidFill = false
        m.bar.fillHidden = false
        m.fill:Show()
    end
    m.well:Show()
    Render.MaterialFlashStop(m)
    softAway(m)
    for _, mk in ipairs(m.masks) do mk:SetTexture(WHITE, "CLAMP", "CLAMP") end
    for _, mk in ipairs(m.tails or {}) do mk:SetTexture(WHITE, "CLAMP", "CLAMP") end
    wearAngles(m, false)
    unflag(m)
    if m.accents then m.accents.frame:Hide() end
    if m.print then m.print.frame:Hide() end
    Ink.Away(m)
    m.past:Hide()
    m.over:Hide()
    m.lo:Hide()
    m.hi:Hide()
    for key in pairs(m.classes or {}) do Render.ClassLayersAway(m, key) end
    for _, t in ipairs(m.glow) do t:Hide() end
end

-- == Inset pieces: the power strip's face, inner glow and lit edge (Study 030 D) ==
--
-- Pieces on a material that is not mirrored, each anchored to its fill texture, so a secret
-- value never meets arithmetic. o (nil puts them away) holds px values, rows { y, h, a } down
-- from the bar's top:
--   face   { rows, from, to, alpha }    the fill drawn in its rows (a horizontal gradient), the
--                                       fill texture clear; nil leaves the fill as painted
--   glow   { rows, reach, color, alpha } under the face: each row rises over reach px from the
--                                       bar's start and falls over reach either side of the
--                                       fill's edge (the soft edge image), cut to the bar
--   lit    { rows, color, alpha }        over the grain, under the rim
-- Call it after each Render.MaterialPaint and before Render.MaterialAway.

-- The soft edge image runs across u and is even down v. The fall shows all of it; the rise shows
-- its inner half turned over, so it climbs from the strip's start.

local EDGE_U0, EDGE_U1 = 0, 1
local RISE_U0, RISE_U1 = 0.5, 0

local function insetParts(m)
    local p = m.inset
    if p then return p end
    local bar = m.bar
    p = { face = {}, glow = {}, edge = {}, lit = {} }
    p.rise = bar:CreateMaskTexture()
    p.rise:SetTexture(Media.SHAPES.softEdge, "CLAMP", "CLAMP")
    p.rise:SetTexCoord(RISE_U0, RISE_U1, 0, 1)
    p.box = bar:CreateMaskTexture()
    p.box:SetTexture(WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    p.box:SetAllPoints(bar)
    m.inset = p
    return p
end

-- Texture i of pool on owner, made once wearing masks, cleared of points.
local function insetTex(pool, i, owner, layer, sub, masks, file)
    local t = pool[i]
    if not t then
        t = owner:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(file or WHITE, "CLAMP", "CLAMP")
        for _, mk in ipairs(masks) do t:AddMaskTexture(mk) end
        pool[i] = t
    end
    t:ClearAllPoints()
    return t
end

local function hideFrom(pool, n)
    for i = n + 1, #pool do pool[i]:Hide() end
end

-- Places t over the fill's width on rows y to y + h.
local function onFillRows(t, bar, fill, y, h)
    t:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, -Geometry.Px(bar, y))
    t:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT", 0, -Geometry.Px(bar, y + h))
end

function Render.MaterialInset(m, o)
    -- The pieces and their masks are made when a piece is first on.

    if not (m.inset or (o and (o.face or o.glow or o.lit))) then return end
    local p = insetParts(m)
    o = o or {}
    local bar, fill = m.bar, m.fill
    local nFace, nGlow, nLit = 0, 0, 0

    local face = o.face
    if face then
        fill:SetVertexColor(1, 1, 1, 0)    -- look-ok: the fill clear under its inset face
        if face.alpha > 0 then
            for i, row in ipairs(face.rows) do
                local t = insetTex(p.face, i, bar, "ARTWORK", 1, { m.masks[1] })
                t:SetTexture(m.file)
                onFillRows(t, bar, fill, row.y, row.h)
                gradient(t, face.from, face.to, face.alpha * row.a)
                t:Show()
                nFace = i
            end
        end
    end

    local glow = o.glow
    if glow and glow.alpha > 0 then
        local R = Geometry.Px(bar, glow.reach)
        p.rise:ClearAllPoints()
        p.rise:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
        p.rise:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
        p.rise:SetWidth(R)
        local c = glow.color
        local masks = { m.masks[1], p.rise, p.box }
        for i, row in ipairs(glow.rows) do
            local y, y1 = Geometry.Px(bar, row.y), Geometry.Px(bar, row.y + row.h)
            local body = insetTex(p.glow, i, bar, "BORDER", 0, masks)
            body:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -y)
            body:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT", -R, -y1)
            local edge = insetTex(p.edge, i, bar, "BORDER", 0, masks, Media.SHAPES.softEdge)
            edge:SetTexCoord(EDGE_U0, EDGE_U1, 0, 1)
            edge:SetPoint("TOPLEFT", fill, "TOPRIGHT", -R, -y)
            edge:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT", R, -y1)
            for _, t in ipairs({ body, edge }) do
                Render.Paint(t, c, glow.alpha * row.a)
                t:Show()
            end
            nGlow = i
        end
    end

    local lit = o.lit
    if lit and lit.alpha > 0 then
        local c = lit.color
        for i, row in ipairs(lit.rows) do
            local t = insetTex(p.lit, i, m.over, "ARTWORK", 1, { m.masks[3] })
            onFillRows(t, bar, fill, row.y, row.h)
            Render.Paint(t, c, lit.alpha * row.a)
            t:Show()
            nLit = i
        end
    end

    hideFrom(p.face, nFace)
    hideFrom(p.glow, nGlow)
    hideFrom(p.edge, nGlow)
    hideFrom(p.lit, nLit)
end

-- == Housing: the material's shell on a plain frame (docs/tasks/p1-housing-primitive.yaml) ==
--
-- A housing draws a well, a border, a glow and a shadow on any frame, with no status bar, from
-- the same shell pieces Render.Material draws with. The frame holds the well; L + 1 is the
-- border's view; L - 1 is the under frame beside it, the shadow under the glow by sublevel.
-- Each piece is made on the first paint that turns its layer on, and kept for reuse.

Render.HOUSING_LEVELS = { border = 1, under = -1 }

-- The background sublevels of a ground that is its window's own textures, under the window's others.
Render.GROUND = { well = -8, shade = -7, tint = -6 }

local function housingLevels(h)
    local L, V = h.host:GetFrameLevel() or 0, Render.HOUSING_LEVELS
    if not h.on then h.view.layer:SetFrameLevel(L + V.border) end
    if h.under then h.under:SetFrameLevel(math.max(0, L + (h.underLevel or V.under))) end
end

-- Puts housing h's frame in strata, its glow and shadow with it: they hang on the frame's parent, which can be in another.
function Render.HousingStrata(h, strata)
    h.host:SetFrameStrata(strata)
    if h.under then h.under:SetFrameStrata(strata) end
end

-- Builds the housing on frame, or returns the one it has. opts.id names its border's view
-- ("housing" by default); opts.under sets its under frame's level from the frame's (-1 by
-- default), so a layered rail can stand between the body and its bloom. opts.on: the frame whose
-- own textures the well and border are (a parent of frame, which then only places them), under
-- everything else on it: the well at the lowest background sublevel, the border in the border
-- layer. Render.HousingPaint lays it out and colors it.
function Render.Housing(frame, opts)
    if frame.housing then return frame.housing end
    opts = opts or {}
    local h = { host = frame, on = opts.on, masks = {}, mirror = false, prefix = "housing", underLevel = opts.under }
    h.view = Render.NewView(frame, { id = opts.id or "housing", on = opts.on })
    if opts.on then h.strokeLayer, h.wellSub = "BORDER", Render.GROUND.well end
    frame.housing = h
    housingLevels(h)
    return h
end

local NONE = {}

-- The housing's chassis textures (the well and the art) wear its angle mask and, with a second
-- cut, its tail mask. Each is made on first use; a texture made later puts on the masks made so
-- far, and a mask made later is put on the textures made so far.
local function chassisTextures(h)
    local out = {}
    if h.well then out[#out + 1] = h.well end
    if h.art then out[#out + 1] = h.art end
    return out
end

-- A mask on the housing's host over end (mirror: the right), worn by none yet. A mask whose
-- anchor or image raised is kept as h.drafts[slot] and finished by the next call, so a retry
-- makes no second mask.
local function housingMask(h, slot, mirror, inset)
    h.drafts = h.drafts or {}
    local mk = h.drafts[slot] or (h.on or h.host):CreateMaskTexture()
    h.drafts[slot] = mk
    anchorAngle(mk, h.host, mirror, inset)
    mk:SetTexture(WHITE, "CLAMP", "CLAMP")
    mk.worn = mk.worn or {}
    h.drafts[slot] = nil
    return mk
end

local function listed(mk, t)
    for _, w in ipairs(mk.worn) do if w == t then return true end end
    return false
end

-- Puts every chassis mask on every chassis texture (the well and the art) that does not wear it
-- yet, making the angle mask first when there is none. h.unworn marks that work left: a chassis
-- texture or a tail mask was made. A mask made after a paint takes that paint's cut, as a mask
-- made during it does. Until this runs whole the paint is undone (h.unlaid, h.last nil), so a
-- mask whose making raised is made, and worn, by the next call. Returns whether every mask is
-- on and laid.
local function wearChassis(h)
    if not h.unworn then return true end
    local textures = chassisTextures(h)
    if #textures == 0 then
        h.unworn = nil
        return true
    end
    local last, unlaid = h.last, h.unlaid
    h.last, h.unlaid = nil, true
    local made = not h.chassis
    if made then
        h.chassis = housingMask(h, "chassis", h.mirror, h.inset)
        table.insert(h.masks, 1, h.chassis)
    end
    for _, t in ipairs(textures) do
        if not listed(h.chassis, t) then wearOne(h, h.chassis, t) end
        for _, mk in ipairs(h.tails or NONE) do
            if not mk.window and not listed(mk, t) then wearOne(h, mk, t) end
        end
    end
    h.unworn = nil
    if made and h.laidCut then
        local ran, laid = protect(layAngle, h, h.laidCut, h.laidH)
        if not (ran and laid) then return false end
    end
    h.last, h.unlaid = last, unlaid
    return true
end

-- The tail's masks the first time a housing's shape has a second cut, on the end the angle is
-- not: one over the chassis textures, and one outside it for the soft layers when they exist.
local function housingTailUnder(h)
    if not h.under or h.tailUnder then return end
    local mk = h.under:CreateMaskTexture()
    mk:SetTexture(WHITE, "CLAMPTOWHITE", "CLAMPTOWHITE")
    anchorAngle(mk, h.host, not h.mirror)
    h.tailUnder = mk
end

local function housingTails(h)
    if not h.tails then
        h.tails = { housingMask(h, "tail", not h.mirror) }
        h.unworn = true
    end
    housingTailUnder(h)
end

-- A layer's alpha: 1 when left out, 0 for a layer left out.
local function layerAlpha(t)
    if t == NONE then return 0 end
    return pick(t.alpha, 1)
end

-- Lays out and colors housing h from values r. Sizes are reference px through r.scale.
--   w, h      the chassis in px (the frame's own size when left out)
--   scale     px per reference px (1)
--   cut       the angle's size (0: square at both ends)
--   side      "left" or "right": the end whose top corner the angle cuts ("left")
--   lean      "top" or "bottom": the corner the angle cuts ("top")
--   tail      { cut, lean }: the other end's own angle, cut through scale, cutting its "bottom"
--             corner unless lean is "top" (nil: square)
--   well      { color, alpha }                          (color: Style.M028.well)
--   border    { color, alpha, size }                    centered on the outline
--   glow      { color, alpha, sigma, spread }           (color: the border's)
--   shadow    { color, alpha, sigma, spread, x, y }     (color: Style.M028.shadow.color; x
--                                                       right, y up)
--   inset     px the angled end stands in from the chassis's side (0), so an angle can start
--             between two px while the chassis stays whole px (Construct.Insets)
--   corner    true: each cut is a 45 degree corner, cut px along both sides, not a slant across
--             the whole end (Construct.Chassis)
--   pin       a column in px: the strokes are drawn for w and those past pin hang from the
--             frame's right, so the frame may be wider than w (Render.Execute). Square or
--             right-angled housings without glow or shadow only.
--   pinY      a row in px, the same down the frame: strokes past it hang from the frame's
--             bottom, so the frame may be taller than h. With pin, the ring is drawn once at w
--             by h and follows any larger frame by its anchors.
--   open      "top" or "bottom": the side that meets another box, with no outer line and no flat
--             shadow on it
--   over      with open "top": the px over the box its side lines start at, where the other box's line ends (0)
-- A square housing's border may have a keyline { color, alpha, size }, a line outside it. Its shadow
-- with sigma 0 is flat: the box moved x right and -y down (Render.BoxPrint).
-- A layer left out, at alpha 0, or a soft one at size or sigma 0 draws nothing and makes no texture.
-- alpha left out is 1; any other number left out is 0. A paint whose values and size equal the
-- last whole one's only puts the levels back. Returns false when the client refused a mask's
-- image or a mask did not go on its texture: that paint is not kept, so the next one draws it
-- whole again.
function Render.HousingPaint(h, r)
    local M = Style.M028
    housingLevels(h)
    local worn = wearAngles(h, true)
    local W, H = r.w, r.h
    if not (W and H) then W, H = Geometry.SizePx(h.host) end
    local unit, screen = Geometry.Px(h.host, 1), Render.AtScreen(h.host)
    if worn and not h.unworn and h.last and sameValues(h.last, r) and h.lastW == W and h.lastH == H
        and h.lastPx == unit and h.screen == screen then
        return true
    end

    -- The paint counts as whole only once it reaches its end.

    h.last, h.unlaid = nil, true
    local k = r.scale or 1
    local cut = math.max(0, r.cut or 0) * k
    local well, border, glow, shadow = r.well or NONE, r.border or NONE, r.glow or NONE, r.shadow or NONE
    local wa, ba = layerAlpha(well), layerAlpha(border)
    local glowColor = glow.color or border.color
    local ga = glowColor and layerAlpha(glow) or 0
    local sa = layerAlpha(shadow)

    -- A chassis with no area draws nothing.

    if (W and W <= 0) or (H and H <= 0) then W, wa, ga, sa = nil, 0, 0, 0 end

    -- The side moves every mask made so far; a piece made below anchors on the new side.

    local mirror = r.side == "right"
    local inset = (r.inset or 0) > 0 and r.inset or nil
    local lean = r.lean == "bottom" and "bottom" or nil
    local tail, tailKey, corner
    if r.tail or r.corner then
        local tailCut = r.tail and math.max(0, r.tail.cut or 0) * k or 0
        tail = tailCut > 0 and { cut = tailCut, lean = r.tail.lean == "top" and "top" or nil } or nil
        tailKey = tail and (tail.cut .. "/" .. tostring(tail.lean)) or nil
        corner = r.corner == true or nil
    end
    if mirror ~= h.mirror or inset ~= h.inset or lean ~= h.lean or tailKey ~= h.tailKey or corner ~= h.corner
        or inset and unit ~= h.insetPx then
        h.insetPx = unit
        h.mirror, h.inset, h.lean, h.tailKey, h.corner = mirror, inset, lean, tailKey, corner
        h.shape = (inset or lean or tail or corner)
            and { inset = inset, lean = lean, tail = tail, corner = corner } or nil
        for _, mk in ipairs(h.masks) do anchorAngle(mk, h.host, mirror, inset) end
        if h.underMask then anchorAngle(h.underMask, h.host, mirror, inset) end
        for _, mk in ipairs(h.tails or {}) do anchorAngle(mk, h.host, not mirror) end
        if h.tailUnder then anchorAngle(h.tailUnder, h.host, not mirror) end
    end
    if tail then housingTails(h) end
    if wa > 0 and not h.well then
        local t = (h.on or h.host):CreateTexture(nil, "BACKGROUND", nil, h.wellSub)
        t:SetTexture(WHITE)
        t:SetAllPoints(h.host)
        h.well, h.unworn = t, true
    end
    local wore = wearChassis(h)
    local softOn = (ga > 0 and (glow.sigma or 0) > 0) or (sa > 0 and (shadow.sigma or 0) > 0)
    if softOn and not h.under then
        softUnder(h, h.host)
        h.under:SetFrameStrata(h.host:GetFrameStrata())
        if h.tails then housingTailUnder(h) end
        housingLevels(h)
    end
    local laid = layAngle(h, cut, H)

    if h.well then paintWell(h.well, well.color or M.well, wa) end
    if h.under then
        paintSofts(h, W, H, cut, k,
            { color = glowColor, alpha = ga, sigma = glow.sigma, spread = glow.spread or 0 },
            { color = shadow.color or M.shadow.color, alpha = sa, sigma = shadow.sigma, spread = shadow.spread or 0,
                x = shadow.x or 0, y = shadow.y or 0 })
    end
    local bc, comic = border.color, Ink.Printed(r.comic) or cut > 0 and r.comic or nil
    h.pinAt, h.pinAtY, h.screen = r.pin, r.pinY, screen
    if comic then
        Ink.Paint(h, W, H, cut, k, { color = bc or M.shadow.color, size = bc and border.size or 0, alpha = ba }, comic)
    else
        Ink.Away(h)
    end
    local flat = W and sa > 0 and (shadow.sigma or 0) <= 0 and { color = shadow.color or M.shadow.color, alpha = sa, size = (shadow.x or 0) * k,
        y = -(shadow.y or 0) * k }
    if W and cut == 0 and not tail and not comic and (Render.BoxLines(border.keyline) or Render.BoxDrops(flat)) then
        h.print = h.print or Render.BoxPrint(h.view.layer, h.host, h.on or h.host)
        local line = border.keyline and { color = border.keyline.color, alpha = border.keyline.alpha, size = border.keyline.size * k }
        Render.BoxPrintLay(h.print, bc and ba > 0 and (border.size or 0) > 0 and math.max(0, Construct.Band(border.size * k, false, true).to) or 0,
            line, flat, nil, r.open, r.over)
    else
        Render.BoxPrintAway(h.print)
    end
    paintStrokes(h, W, H, cut, { size = bc and not comic and (border.size or 0) * k or 0, alpha = ba }, nil,
        { matBorder = bc or M.shadow.color })
    if not (laid and worn and wore) or h.odd or h.unworn then
        h.unlaid = true
        return false
    end
    h.unlaid, h.last, h.lastW, h.lastH, h.lastPx = nil, copyValues(r), W, H, unit
    return true
end

-- Housing h's border follows its frame onto the screen's left and top edge and off it (Render.WatchScreen).
function Render.HousingWatch(h)
    Render.WatchScreen(h.host, function()
        if h.last then Render.HousingPaint(h, h.last) end
    end)
end

-- Puts housing h's border view back one level over its frame, as a paint does, with nothing
-- drawn again.
function Render.HousingLevel(h) housingLevels(h) end

-- Runs f(...) under PenUltimate UI's guard: whether it ran to its end. An error is reported once.
local function guarded(f, ...)
    local D = ns.Daylight
    if D and D.Run then return (D.Run(f, ...)) end
    f(...)
    return true
end

-- Takes art texture t off the screen: hidden, else its image cleared and its alpha 0, each
-- step guarded. Whether it is gone.
local function artAway(t)
    if guarded(t.Hide, t) then return true end
    local cleared = guarded(t.SetTexture, t, nil)
    return guarded(t.SetAlpha, t, 0) and cleared
end

-- Puts housing h away: every piece hidden with its mask taken off, the border's textures back
-- in its view's pool, the glow's and shadow's kept in theirs. The next HousingPaint draws it
-- whole from the pools. Each step is guarded, so one refused step leaves the others done.
-- Returns whether every step did.
function Render.HousingAway(h)
    h.last, h.drawnKey = nil, nil
    local ok = true
    local function step(f, ...)
        if not guarded(f, ...) then ok = false end
    end
    if h.well then step(h.well.Hide, h.well) end
    if h.art and not artAway(h.art) then ok = false end
    step(Render.HousingClassArtAway, h)
    if h.under then step(softAway, h) end
    step(Ink.Away, h)
    step(Render.BoxPrintAway, h.print)
    local ran, whole = protect(wearAngles, h, false)
    if not (ran and whole) then ok = false end
    step(Render.Execute, h.view, {})
    return ok
end

-- Hides housing h's well and border and keeps its masks on. The next HousingPaint draws it again.
-- It calls no guard, so a refused step raises to the caller's own (the window dressing).
function Render.HousingHide(h)
    h.last, h.drawnKey = nil, nil
    if h.well then h.well:Hide() end
    Ink.Away(h)
    Render.BoxPrintAway(h.print)
    Render.HideView(h.view)
end

-- Whether housing h's last paint laid every mask, a mask made after it included, and every
-- mask is on the textures that wear it.
function Render.HousingWhole(h)
    return not (h.unlaid or h.odd or h.unworn)
end

-- == Art for a hidden class ==
--
-- The client refuses a secret file name, so every class's art is there and only the right one
-- shows. Each hangs in a clipping window off the free edge of an invisible bar whose value is the
-- secret class id. Class n's window stands n slots before that edge, so the unit's own window lies on
-- the housing and the others beside it, where the art, held to the housing, is clipped away
-- (Daylight UI's UF.ShowHiddenIcons as behavior).

do
-- A mask of window win on housing h's end, laid and turned with h's own.
local function windowMask(h, list, win, mirror, inset)
    local mk = angleMask(win, h.host, { win.art }, mirror, inset)
    mk.window = true
    list[#list + 1] = mk
    return mk
end

function Render.HousingClassArtAway(h)
    local k = h.classArt
    if not k then return end
    k.bar:Hide()
    for _, win in pairs(k.windows) do win:Hide() end
end

-- Draws the art of secret class id inside housing h, as Render.HousingArt draws one file. o: files
-- (token to path), ids (token to class id), color, alpha. Call after Render.HousingPaint. Returns
-- whether it drew.
function Render.HousingClassArt(h, id, o)
    Render.HousingArtAway(h)
    if h.unworn then protect(wearChassis, h) end
    if h.unlaid or h.odd or h.unworn then return false end
    local k = h.classArt
    if not k then
        k = { bar = helperBar(h.host), windows = {}, most = 0 }
        for _, n in pairs(o.ids) do k.most = max(k.most, n) end
        k.bar:SetMinMaxValues(0, k.most)
        h.classArt = k
    end
    local slot = h.host:GetWidth() + 2 * Geometry.Px(h.host, 1)
    local color, fresh = o.color or Style.TINT_WHITE, false
    k.bar:ClearAllPoints()
    k.bar:SetPoint("LEFT", h.host, "CENTER", -slot / 2, 0)
    k.bar:SetSize(k.most * slot, slot)
    local edge = k.bar:GetStatusBarTexture()
    for token, file in pairs(o.files) do
        local win = k.windows[token]
        if not win then
            win = CreateFrame("Frame", nil, h.host)
            win:SetClipsChildren(true)
            win:EnableMouse(false)
            win.art = win:CreateTexture(nil, "ARTWORK")
            win.art:SetAllPoints(h.host)
            k.windows[token] = win
            windowMask(h, h.masks, win, h.mirror, h.inset)
            fresh = true
        end
        if h.tails and not win.tail then
            win.tail, fresh = windowMask(h, h.tails, win, not h.mirror), true
        end
        local x = -(o.ids[token] - 1) * slot
        win:SetFrameLevel(h.host:GetFrameLevel())
        win:ClearAllPoints()
        win:SetPoint("TOPRIGHT", edge, "TOPRIGHT", x, 0)
        win:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", x, 0)
        win:SetWidth(slot)
        win.art:SetTexture(file, "CLAMP", "CLAMP")
        win.art:SetVertexColor(color[1], color[2], color[3], pick(o.alpha, 1))
        win:Show()
    end
    if fresh and h.laidCut and not layAngle(h, h.laidCut, h.laidH) then
        Render.HousingClassArtAway(h)
        return false
    end
    k.bar:SetValue(id)
    k.bar:Show()
    return true
end
end

-- Takes housing h's art away (artAway). Whether it is gone; true when there is none.
function Render.HousingArtAway(h)
    Render.HousingClassArtAway(h)
    if not h.art then return true end
    return artAway(h.art)
end

-- Draws art inside housing h, over its well and under its border, cut by its angle and tail.
-- o: file (a texture path) or unit (the game's square 2D face of that unit token), color
-- ({ r, g, b }, white), alpha (1), coords { left, right, top, bottom } (the whole image). nil, or
-- neither file nor unit, takes the art away. The art is made on the first call that draws it.
-- Call after Render.HousingPaint.
-- Returns whether the art drew. A file the client refuses, a face that fails or a cut the
-- client refused (HousingPaint) takes the art away, so the last unit's image never stays, and
-- raises no error.
function Render.HousingArt(h, o)
    local file, unit = o and o.file, o and o.unit
    if not (file or unit) then
        Render.HousingArtAway(h)
        return false
    end
    if not h.art then
        local t = (h.on or h.host):CreateTexture(nil, h.on and "BACKGROUND" or "ARTWORK", nil, h.wellSub and h.wellSub + 1)
        t:SetAllPoints(h.host)
        h.art, h.unworn = t, true
    end
    Render.HousingClassArtAway(h)
    local t = h.art
    local function fail()
        artAway(t)
        return false
    end
    if h.unworn then protect(wearChassis, h) end
    if h.unlaid or h.odd or h.unworn then return fail() end
    if file then
        local ok, loaded = ns.Daylight.Run(t.SetTexture, t, file, "CLAMP", "CLAMP")
        if not ok or loaded == false then return fail() end
    else
        if not guarded(t.SetTexture, t, nil) then return fail() end
        local set = rawget(_G, "SetPortraitTexture")
        if type(set) ~= "function" or not guarded(set, t, unit, true) then return fail() end
    end
    local c, color = o.coords or { 0, 1, 0, 1 }, o.color or Style.TINT_WHITE
    t:SetTexCoord(c[1], c[2], c[3], c[4])
    t:SetVertexColor(color[1], color[2], color[3], 1)
    t:SetAlpha(pick(o.alpha, 1))
    t:Show()
    return true
end

-- == A round housing ==

do
local function discFile(px)
    for _, n in ipairs(Media.DISCS) do if px <= n then return Media.DISC[n] end end
    return Media.DISC[Media.DISCS[#Media.DISCS]]
end

-- Texture t of housing h cut to its circle (on), its mask a child of owner.
local function round(h, owner, t, on, px)
    local mk = h.discs[t]
    if on then
        if not mk then
            mk = owner:CreateMaskTexture()
            mk:SetAllPoints(h.host)
            mk.bounds = true
            h.discs[t] = mk
        end
        mk:SetTexture(discFile(px), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        if not mk.on then t:AddMaskTexture(mk) end
    elseif mk and mk.on then
        t:RemoveMaskTexture(mk)
    end
    if mk then mk.on = on end
end

-- Line i of housing h's circle, px across, from inner to outer px outside it.
local SIDES = 24
local function ring(h, i, px, inner, outer, line)
    local o = h.rings[i]
    if not (line and px > 0) then return o and Render.InkAway(o) end
    if not o then
        o = Render.Ink(h.view.layer, "OVERLAY", i)
        h.rings[i] = o
    end
    local pts, r = {}, px / 2
    for n = 1, SIDES do
        local a = 2 * math.pi * n / SIDES
        pts[n] = { r + r * math.cos(a), r + r * math.sin(a) }
    end
    Render.InkPaint(o, h.host, px, px, pts, inner, outer, line.color, line.alpha)
end

-- Cuts housing h's well and art to a circle with ring o.border and o.keyline outside it, each { color, alpha, size } in
-- px; nil makes it square again. Call after Render.HousingPaint (with no cut and no border of its own) and the art.
function Render.HousingRound(h, o)
    if not (o or h.discs) then return end
    h.discs, h.rings = h.discs or {}, h.rings or {}
    local px = o and o.px or 0
    if h.well then round(h, h.on or h.host, h.well, o ~= nil, px) end
    if h.art then round(h, h.on or h.host, h.art, o ~= nil, px) end
    for _, win in pairs(h.classArt and h.classArt.windows or {}) do round(h, win, win.art, o ~= nil, px) end
    local b, l = o and o.border, o and o.keyline
    local half = b and b.alpha > 0 and b.size / 2 or 0
    ring(h, 1, px, -half, half, b)
    ring(h, 2, px, half, half + (l and l.size or 0), l)
end
end

-- Whether test(r) is true for any region of housing h a paint or HousingAway can call: its view
-- layer and stroke textures (shown and pooled), its well, art and masks, its under frame, that
-- frame's masks (the angle's and the tail's) and its bloom and shadow pieces.
function Render.HousingAny(h, test)
    local v = h.view
    if test(v.layer) or (h.well and test(h.well)) or (h.art and test(h.art)) then return true end
    for _, t in pairs(v.jk) do if test(t) then return true end end
    for i = 1, #v.pool do if test(v.pool[i]) then return true end end
    for _, ink in pairs(h.ink or {}) do
        for _, t in ipairs(ink.quads) do if test(t) then return true end end
    end
    local masks = h.masks
    for i = 1, #masks do if test(masks[i]) then return true end end
    for _, mk in ipairs(h.tails or {}) do if test(mk) then return true end end
    if h.under then
        if test(h.under) or test(h.underMask) or (h.tailUnder and test(h.tailUnder)) then return true end
        local pool = h.bloom.pool
        for i = 1, #pool do if test(pool[i]) then return true end end
        pool = h.shadow.pool
        for i = 1, #pool do if test(pool[i]) then return true end end
    end
    return false
end

-- The drawn regions of housing h directly under node, for hiding them one by one: the host's view
-- layer and well, a view layer's strokes, an under frame's bloom and shadow pieces. nil when
-- node is none of these.
function Render.HousingKids(h, node)
    local v = h.view
    if node == h.host then
        local out = { v.layer }
        for _, t in ipairs(chassisTextures(h)) do out[#out + 1] = t end
        return out
    end
    if node == v.layer then
        local out = {}
        for _, t in pairs(v.jk) do out[#out + 1] = t end
        return out
    end
    if h.under and node == h.under then
        local out = {}
        for _, layer in ipairs({ h.bloom, h.shadow }) do
            for _, t in ipairs(layer.pool) do out[#out + 1] = t end
        end
        return out
    end
    return nil
end

-- Housing h after some of its regions were hidden one by one: its view layer shown again, and
-- its last paint forgotten so the next HousingPaint draws every piece whole.
function Render.HousingReopen(h)
    h.view.layer:Show()
    h.last, h.drawnKey = nil, nil
    if h.under then
        for _, layer in ipairs({ h.bloom, h.shadow }) do layer.key, layer.tint = nil, nil end
    end
end

-- == Identity rail: a housing with a level, a divider and a name (docs/tasks/p1-player-rail.yaml) ==
--
-- Unit-free. The consumer sets the texts' strings, measures through Render.TextWidth, lays the
-- rail out with Construct.IdentityRail and anchors rail.frame. The frame takes no mouse. Its
-- housing draws on the frame; the texts and divider sit on a layer two levels over it.

-- Builds a rail on parent. opts.id names the housing's view ("rail" by default), opts.under its glow's level from the rail's.
function Render.IdentityRail(parent, opts)
    opts = opts or {}
    local frame = CreateFrame("Frame", nil, parent)
    frame:EnableMouse(false)
    local rail = { frame = frame, housing = Render.Housing(frame, { id = opts.id or "rail", under = opts.under }), fonts = {}, widths = {} }
    local layer = CreateFrame("Frame", nil, frame)
    layer:SetAllPoints(frame)
    layer:EnableMouse(false)
    rail.layer = layer
    for _, name in ipairs({ "level", "name" }) do
        local fs = Render.Text(layer, nil, Style.IDENTITY_RAIL.ink)
        Render.TextTwin(fs)
        fs:SetWordWrap(false)
        fs:Hide()
        rail[name] = fs
    end
    rail.measure = Render.Text(layer)
    rail.measure:SetWordWrap(false)
    rail.measure:Hide()
    Render.IdentityRailLevel(rail, frame:GetFrameLevel())
    return rail
end

-- Puts the rail's frame at level L: its housing's border at L + 1, the texts at L + 2.
function Render.IdentityRailLevel(rail, L)
    rail.frame:SetFrameLevel(L)
    rail.layer:SetFrameLevel(L + 2)
    housingLevels(rail.housing)
end

-- The width in px of plain string s in font key at px tall with outline, measured on fs; nil
-- for a secret or empty string, or a width the client hides.
function Render.TextWidth(fs, key, px, outline, s)
    if type(s) ~= "string" or secret(s) or s == "" then return nil end
    Render.Font(fs, key, px, { outline = outline })
    fs:SetText(s)
    local w = fs:GetStringWidth()
    if type(w) ~= "number" or secret(w) then return nil end
    return w / Geometry.Px(fs, 1)
end

-- Render.TextWidth on the rail's own measuring string, remembered per font file, size, outline,
-- string and pixel size (at most 32 at a time). The file, not the setting's name, keys it, so a
-- new General font measures again.
function Render.RailWidth(rail, key, px, outline, s)
    if type(s) ~= "string" or secret(s) then return nil end
    local id = ("%s|%s|%s|%s|%s"):format(tostring(Media.FontFile(key)), px, tostring(outline), s,
        Geometry.Px(rail.measure, 1))
    local w = rail.widths[id]
    if w ~= nil then return w or nil end
    rail.nWidths = (rail.nWidths or 0) + 1
    if rail.nWidths > 32 then rail.widths, rail.nWidths = {}, 1 end
    w = Render.TextWidth(rail.measure, key, px, outline, s)
    rail.widths[id] = w or false
    return w
end

-- A secret text's width as the client answers it, in its measurer's units, and that unit's px. The answer is secret too: it only goes into
-- a bar's SetValue, never into arithmetic. The measurer is on a frame of PenUltimate UI's own and takes no plain text, so a secret aspect never
-- reaches another.
local secretMeasure
function Render.SecretWidth(key, px, outline, text)
    if not secretMeasure then
        local f = CreateFrame("Frame", nil, UIParent)
        f:Hide()
        secretMeasure = Render.Text(f)
        secretMeasure:SetWordWrap(false)
    end
    Render.Font(secretMeasure, key, px, { outline = outline })
    secretMeasure:SetText(text)
    return secretMeasure:GetStringWidth(), Geometry.Px(secretMeasure, 1)
end

-- The region rail's tag is drawn over: its frame, or with a hidden name (o.hidden, laid out at its widest box) one that ends where the name
-- does. An unseen bar over the name's box takes the name's width, and that region's right side hangs on the bar's fill, so nothing reads
-- it. least: the px of the box the tag takes at the least.
local function railSpan(rail, g, o)
    local f, n = rail.frame, o.name
    if type(o.hidden) == "nil" then
        if rail.fit then rail.fit:Hide() end
        return f
    end
    local fit, unit = rail.fit, Geometry.Px(f, 1)
    if not fit then
        fit = Render.CarrierBar(f)
        rail.fit, rail.span = fit, CreateFrame("Frame", nil, f)
        rail.span:EnableMouse(false)
        rail.span:SetPoint("TOPLEFT", f, "TOPLEFT")
    end
    local w = g.name.r - g.name.l
    local least = math.max(0, math.min(o.least or 0, w - 1))
    local v, mu = Render.SecretWidth(n.font, n.px, n.outline, o.hidden)
    fit:ClearAllPoints()
    Geometry.At(fit, f, g.name.l + least, 0, w - least, g.h)
    fit:SetMinMaxValues(least * mu, w * mu)
    fit:SetValue(v)
    fit:Show()
    rail.span:SetPoint("BOTTOMRIGHT", fit:GetStatusBarTexture(), "BOTTOMRIGHT", (g.w - g.name.r) * unit, 0)
    return rail.span
end

-- One rail text at its place: o { on, font, px, outline, shadow, ink, from, alpha }. A text off,
-- at size 0 or opacity 0 hides. from draws the gradient from it to ink (Render.TextGradient).
local function railText(rail, fs, o, x0, x1, base, align)
    if not (o and o.on and o.px > 0 and o.alpha > 0) then return fs:Hide() end
    local font = ("%s|%s|%s|%s|%s"):format(tostring(Media.FontFile(o.font)), o.px, tostring(o.outline), tostring(o.shadow == true),
        Geometry.Px(fs, 1))
    if rail.fonts[fs] ~= font then
        Render.Font(fs, o.font, o.px, { outline = o.outline, shadow = o.shadow == true })
        rail.fonts[fs] = font
    end
    local top = base - Style.UNIT.ascent * o.px
    local f = rail.frame
    fs:ClearAllPoints()
    if x1 then
        fs:SetPoint("TOPLEFT", rail.layer, "TOPLEFT", Geometry.Px(f, x0), -Geometry.Px(f, top))
        fs:SetPoint("TOPRIGHT", rail.layer, "TOPLEFT", Geometry.Px(f, x1), -Geometry.Px(f, top))
    else
        fs:SetPoint(align == "RIGHT" and "TOPRIGHT" or "TOPLEFT", rail.layer, "TOPLEFT", Geometry.Px(f, x0),
            -Geometry.Px(f, top))
    end
    fs:SetJustifyH(align)
    Render.TextColor(fs, o.ink, o.alpha)
    Render.TextGradient(fs, o.from, o.ink, o.alpha)
    fs:Show()
end

-- A square mark on the rail (the crest, the skull): icon (Media.ICONS) in color at alpha, at x, y px from region at's top left, size px
-- square, made on the first paint that shows it.
local function railMark(rail, key, m, at, x, y, size)
    local t = rail[key]
    if not (m and m.icon and size and size > 0 and (m.alpha or 1) > 0) then
        if t then t:Hide() end
        return
    end
    if not t then
        t = Render.TintedIcon(rail.layer)
        rail[key] = t
    end
    t:ClearAllPoints()
    Geometry.AtUnit(t, at, Geometry.Px(rail.frame, 1), x, y, size, size)
    Render.TintedIconPaint(t, m.icon, size, m.color or Style.TINT_WHITE, m.alpha or 1, nil, m.bare)
    t:Show()
end

-- Lays out and colors rail from o:
--   g          Construct.IdentityRail's geometry (px)
--   scale      px per reference px
--   housing    Render.HousingPaint's values but w, h, scale and side (from g)
--   box        { color, alpha }, under the level
--   divider    { color, alpha }
--   level, name  the texts (railText)
--   last       { color, alpha, line }, the box at the end (g.last), with crest { icon, color, alpha, size, bare } in its middle
--   hidden     optional: the name itself when the client keeps it secret, so the tag ends where it does (railSpan). It has no glow, whose
--              width is worked out from the tag's. least: the px the name's box takes at the least
--   skull      optional { icon, color, alpha, size }: drawn in the level's place instead of it
-- The divider's and marks' textures are
-- made on the first paint that shows them. A rail with no height draws nothing.
function Render.IdentityRailPaint(rail, o)
    local g, f = o.g, rail.frame
    if not (g.h > 0 and g.w > 0) then return Render.IdentityRailAway(rail) end
    f:SetSize(Geometry.Px(f, g.w), Geometry.Px(f, g.h))
    local hv = {}
    for key, v in pairs(o.housing or {}) do hv[key] = v end
    hv.w, hv.h, hv.scale, hv.side = g.w, g.h, o.scale or 1, g.side
    local border = hv.border or {}
    local at = railSpan(rail, g, o)
    rail.body = at
    if at ~= f then hv.glow = nil end
    Ink.Tag(rail, g, hv.scale, hv.well, o.level and o.level.on and o.box or nil, border, o.last, at)
    hv.well, hv.border = nil, { color = border.color, alpha = border.alpha, size = 0 }
    Render.HousingPaint(rail.housing, hv)
    local dv = o.divider
    if g.divider and dv and (dv.alpha or 0) > 0 then
        local t = rail.divider
        if not t then
            t = rail.layer:CreateTexture(nil, "ARTWORK")
            t:SetTexture(WHITE)
            rail.divider = t
        end
        t:ClearAllPoints()
        Geometry.At(t, f, g.divider.x, g.divider.y, g.divider.w, g.divider.h)
        t:SetVertexColor(dv.color[1], dv.color[2], dv.color[3], dv.alpha)
        t:Show()
    elseif rail.divider then
        rail.divider:Hide()
    end
    local sk = o.skull
    if sk and sk.size and sk.size > 0 then
        rail.level:Hide()

        -- In the middle of the level's box, or where the level starts without one.

        local mid = rail.tag.mid
        local x = mid and math.floor(mid[1] - sk.size / 2 + 0.5) or g.level.align == "RIGHT" and g.level.x - sk.size or g.level.x
        railMark(rail, "skull", sk, f, x, math.floor((mid and mid[2] or g.h / 2) - sk.size / 2 + 0.5), sk.size)
    else
        railMark(rail, "skull", nil)
        railText(rail, rail.level, o.level, g.level.x, nil, g.level.base, g.level.align)
    end
    railText(rail, rail.name, o.name, g.name.l, g.name.r, g.name.base, g.name.align)
    local c, e = g.last and o.crest, rail.tag.last
    if c then

        -- In the middle of what the box's line leaves of it.

        local lineW = o.last.alpha > 0 and (border.alpha or 1) > 0 and (border.size or 0) * hv.scale or 0
        railMark(rail, "crest", c, e.box, math.floor(e.mid[1] + lineW / 4 - c.size / 2 + 0.5), math.floor(e.mid[2] - c.size / 2 + 0.5), c.size)
    else
        railMark(rail, "crest", nil)
    end
    f:Show()
end

-- Puts rail away: its housing released, the divider and texts hidden, the frame hidden.
function Render.IdentityRailAway(rail)
    Render.HousingAway(rail.housing)
    if rail.divider then rail.divider:Hide() end
    if rail.crest then rail.crest:Hide() end
    if rail.skull then rail.skull:Hide() end
    rail.level:Hide()
    rail.name:Hide()
    rail.frame:Hide()
end

-- == A swing lane in a joined housing (docs/tasks/p1-swing.yaml) ==
--
-- The lane's pigment covers the fill, or with drain the bar past the fill, and its tick stands
-- centered on the pigment's moving edge. Both anchor to the fill texture, so the client's value
-- moves them with no width read. The bar's own fill and track go clear and the housing's well
-- shows through. Each piece is made on the first paint that turns it on.

local function lanePiece(bar, key, sub)
    local l = bar.lane
    local t = bar:CreateTexture(nil, "ARTWORK", nil, sub)
    t:SetTexture(WHITE)
    t:Hide()
    local mk = l.clip
    if mk then
        mk.worn[#mk.worn + 1] = t
        if mk.shell.angled ~= false then t:AddMaskTexture(mk) end
    end
    l[key] = t
    return t
end

local function laneOf(bar)
    bar.lane = bar.lane or {}
    return bar.lane
end

-- Paints the lane on status bar bar from o: color { r, g, b } at alpha, file (its bar texture, flat without it), drain (the pigment
-- past the fill), reverse (the pigment grows from the right), and tick { color, alpha, size }
-- in px, or nil for none. The tick shows only through Render.LaneTick.
function Render.LanePaint(bar, o)
    local l = laneOf(bar)
    local fill = bar:GetStatusBarTexture()
    local rev = (o.reverse == true) ~= (o.drain == true)
    if bar.reversed ~= rev then
        bar:SetReverseFill(rev)
        bar.reversed = rev
    end
    fill:SetVertexColor(1, 1, 1, 0)    -- look-ok: the fill clear under the pigment
    bar.back:SetVertexColor(1, 1, 1, 0)    -- look-ok: the track clear over the well
    for _, t in pairs(bar.onFill or {}) do t:Hide() end
    bar.stopsOn, bar.underOn, bar.overOn = false, false, false
    if bar.stops then for _, t in ipairs(bar.stops.pieces) do t:Hide() end end

    local a = o.alpha or 1
    if a > 0 and not l.piece then lanePiece(bar, "piece", 1) end
    local mode = (o.drain and "drain" or "fill") .. (rev and ":r" or "")
    if l.piece and l.mode ~= mode then
        local p = l.piece
        p:ClearAllPoints()
        if not o.drain then
            p:SetPoint("TOPLEFT", fill, "TOPLEFT")
            p:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
        elseif rev then
            p:SetPoint("TOPLEFT", bar, "TOPLEFT")
            p:SetPoint("BOTTOMRIGHT", fill, "BOTTOMLEFT")
        else
            p:SetPoint("TOPLEFT", fill, "TOPRIGHT")
            p:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
        end
        l.mode = mode
    end
    if l.piece then
        local c = o.color
        l.piece:SetTexture(o.file or WHITE)
        l.piece:SetVertexColor(c[1], c[2], c[3], a)
        l.piece:SetShown(a > 0)
    end

    local tk = o.tick
    local on = tk ~= nil and (tk.alpha or 0) > 0 and (tk.size or 0) > 0
    if on and not l.tick then lanePiece(bar, "tick", 2) end
    if l.tick and on then
        local edge = rev and "LEFT" or "RIGHT"
        local key = edge .. ":" .. tk.size .. ":" .. Geometry.Px(bar, 1)
        if l.tickKey ~= key then
            l.tick:ClearAllPoints()
            l.tick:SetPoint("TOP", fill, "TOP" .. edge)
            l.tick:SetPoint("BOTTOM", fill, "BOTTOM" .. edge)
            l.tick:SetWidth(Geometry.Px(bar, tk.size))
            l.tickKey = key
        end
        l.tick:SetVertexColor(tk.color[1], tk.color[2], tk.color[3], tk.alpha)
    end
    l.tickOn = on
    if l.tick then l.tick:SetShown(on and l.running == true) end
end

-- Shows the lane's tick while its swing runs, when the last paint turned it on.
function Render.LaneTick(bar, running)
    local l = laneOf(bar)
    l.running = running == true
    if l.tick then l.tick:SetShown(l.tickOn == true and l.running) end
end

-- Hides the lane's pieces, for the bar's two-lane look to take over.
function Render.LaneAway(bar)
    local l = bar.lane
    if not l then return end
    if l.piece then l.piece:Hide() end
    if l.tick then l.tick:Hide() end
    l.tickOn = false
end

-- Clips the lane on bar to housing h's angle: one mask on the bar over the housing's angled end,
-- laid, moved and worn with the housing's own masks. A lane moved to another housing takes its
-- mask along. Call it before the housing's paint, so the paint lays the mask.
function Render.LaneClip(h, bar)
    local l = laneOf(bar)
    if l.shell == h then return end
    local mk = l.clip
    if mk then
        local old = l.shell
        for i, m in ipairs(old.masks) do
            if m == mk then
                table.remove(old.masks, i)
                break
            end
        end
        if old.angled ~= false then for _, t in ipairs(mk.worn) do t:RemoveMaskTexture(mk) end end
        anchorAngle(mk, h.host, h.mirror)
        if h.angled ~= false then for _, t in ipairs(mk.worn) do t:AddMaskTexture(mk) end end
    else
        local worn = {}
        if l.piece then worn[#worn + 1] = l.piece end
        if l.tick then worn[#worn + 1] = l.tick end
        mk = angleMask(bar, h.host, worn, h.mirror)
        if h.angled == false then
            for _, t in ipairs(worn) do t:RemoveMaskTexture(mk) end
        end
        l.clip = mk
    end
    mk.shell, l.shell = h, h
    h.masks[#h.masks + 1] = mk
    h.last = nil
end

-- The last color and shadow each font string was given here, by the string (weak keys).
-- Render.Font puts them back after a font change, so a color that may be secret (a curve's
-- answer) is never read back from the client.
local inks = setmetatable({}, { __mode = "k" })
local shadows = setmetatable({}, { __mode = "k" })

-- The face, size and outline each font string last took from Render.Font (Render.Shadow).
local faces = setmetatable({}, { __mode = "k" })

-- Each family that carries a shadow, to its shadowless twin of the same face (Render.Family).
local bareOf = setmetatable({}, { __mode = "k" })
local function bare(obj) return bareOf[obj] or obj end

-- Dark letters in the speech bubbles' face are drawn twice: the client draws them again beside themselves, as a shadow in
-- their own color (Style.TAG_LETTERS). Drawn once, its soft edges leave them thinner than the drawings.
local weigh
do
local heavy = setmetatable({}, { __mode = "k" })     -- text -> { own: the shadow it had, second: the one it is drawn again with, face and scale: its own then }
local single = setmetatable({}, { __mode = "k" })

-- Text fs is never drawn twice: a copy in the line round another text.
function Render.Single(fs) single[fs] = true end

-- Whether text fs is drawn twice. Read only.
function Render.Heavy(fs) return heavy[fs] ~= nil end

local function dark(fs, r, g, b)
    local most = Style.TAG_LETTERS.dark
    if secret(r) or r > most or secret(g) or g > most or secret(b) or b > most or single[fs] then return false end
    local own = shadows[fs]
    if own == true or type(own) == "table" and own.alpha > 0 then return false end     -- the shadow somebody chose
    local file = fs:GetFont()
    return not secret(file) and file == Media.Fonts.BalsamiqSans700Italic
end

-- fs's shadow { x, y, r, g, b, a }, or nil where the client keeps it to itself.
local function castBy(fs)
    local x, y = fs:GetShadowOffset()
    local r, g, b, a = fs:GetShadowColor()
    if secret(x) or secret(y) or secret(r) or secret(g) or secret(b) or secret(a) then return nil end
    return { x or 0, y or 0, r or 0, g or 0, b or 0, a or 0 }
end

local function alike(s, o)
    for i = 1, 6 do if math.abs(s[i] - o[i]) > 0.002 then return false end end
    return true
end

-- Whether fs is still drawn twice in this color and at this scale, on the face it has. Daylight UI clears the shadow of its own texts.
local function weighed(was, fs, r, g, b, a)
    local s = was.second
    local _, _, _, cast = fs:GetShadowColor()
    if secret(cast) or cast and math.abs(cast - s[6]) > 0.002 then return false end
    return was.face == faces[fs] and not (secret(r) or secret(g) or secret(b)) and s[3] == r and s[4] == g and s[5] == b
        and s[6] == (a or 1) * Style.TAG_LETTERS.share and was.scale == fs:GetEffectiveScale()
end

-- Draws fs, colored r, g, b at opacity a, twice where it is dark, or gives it its own shadow back.
function weigh(fs, r, g, b, a)
    local was = heavy[fs]
    if was and weighed(was, fs, r, g, b, a) then return end
    local on = dark(fs, r, g, b)
    if not (was or on) then return end
    local now = castBy(fs)
    if not now then return end
    local ours = was and alike(now, was.second)
    if on then
        local T = Style.TAG_LETTERS
        local second = { T.beside * Geometry.Px(fs, 1), 0, r, g, b, (a or 1) * T.share }
        heavy[fs] = { own = ours and was.own or now, second = second, face = faces[fs], scale = fs:GetEffectiveScale() }
        if ours and alike(now, second) then return end
        now = second
    else
        heavy[fs] = nil
        if not ours then return end                 -- somebody gave it another since
        now = was.own
    end
    fs:SetShadowOffset(now[1], now[2])
    fs:SetShadowColor(now[3], now[4], now[5], now[6])
end
end

-- Colors a font string { r, g, b }, at alpha a (plain, a setting) when given. The channels
-- may be secret.
function Render.TextColor(fs, c, a)
    local r, g, b = Style.Channels(c)
    if a then fs:SetTextColor(r, g, b, a) else fs:SetTextColor(r, g, b) end
    inks[fs] = { r, g, b, a, whole = c.whole or c.GetRGB ~= nil }
    weigh(fs, r, g, b, a)
end

-- The Continuous Edge on a bar: a 1 px line along its top, at full emphasis up to the
-- fill's end and 22% after it. Both halves anchor to the fill texture, so they follow every
-- value with no update of their own and never read the (possibly secret) width.
function Render.FillEdge(bar)
    local e = bar.edge
    if not e then
        local fill = bar:GetStatusBarTexture()
        local h = Geometry.Px(bar, 1)
        local on, off = bar:CreateTexture(nil, "OVERLAY"), bar:CreateTexture(nil, "OVERLAY")
        on:SetTexture(WHITE)
        off:SetTexture(WHITE)
        on:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
        on:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
        on:SetHeight(h)
        off:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
        off:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
        off:SetHeight(h)
        e = { on = on, off = off }
        bar.edge = e
    end
    return e
end

-- Colors the edge: c { r, g, b }, emphasis 0 to 1 (0 hides it).
function Render.EdgeColor(bar, c, emphasis)
    local e = Render.FillEdge(bar)
    emphasis = emphasis or 1
    e.on:SetVertexColor(c[1], c[2], c[3], emphasis)
    e.off:SetVertexColor(c[1], c[2], c[3], 0.22 * emphasis)
    e.on:SetShown(emphasis > 0)
    e.off:SetShown(emphasis > 0)
end

-- The part of a game icon shown: its built-in border cropped away, as Daylight UI shows icons.
Render.ICON_CROP = { 0.08, 0.92, 0.08, 0.92 }

-- An icon texture on parent, cropped.
function Render.Icon(parent, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    local c = Render.ICON_CROP
    t:SetTexCoord(c[1], c[2], c[3], c[4])
    return t
end

-- The PenUltimate UI logo on parent, and its height as n physical px on frame f (Media.LOGO).
function Render.Logo(parent) return parent:CreateTexture(nil, "ARTWORK") end
function Render.SizeLogo(t, f, n)
    t:SetTexture(Media.LOGO[n <= 128 and 128 or 256])
    t:SetSize(Geometry.Px(f, n * Media.LOGO.aspect), Geometry.Px(f, n))
end

-- The whole picture on icon t, as the client draws a private aura's.
function Render.WholeIcon(t) t:SetTexCoord(0, 1, 0, 1) end

-- Shows the game's icon (a file id or path) on t, or hides t for nil.
function Render.SetIcon(t, icon)
    if type(icon) == "nil" then t:Hide() return end
    t:SetTexture(icon)
    t:Show()
end

-- Puts one of the game's own pictures on texture t, whole. art: "atlas:<name>" or "file:<path>".
function Render.GameArt(t, art)
    local kind, name = art:match("^(%a+):(.+)$")
    if kind == "atlas" then return t:SetAtlas(name) end
    Render.WholeIcon(t)
    t:SetTexture(name)
end

-- A font string on parent in a game font object, colored c { r, g, b }.
function Render.Text(parent, template, c, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", template or "GameFontHighlightSmall")
    if c then Render.TextColor(fs, c) end
    return fs
end

-- The plain text of the game's SimpleHTML h in font file at size and color c. Gives back what brings its own back.
function Render.Html(h, file, size, c)
    local was, high, flags = h:GetFont("p")
    local r, g, b, a = h:GetTextColor("p")
    h:SetFont("p", file, size, "")
    h:SetTextColor("p", c[1], c[2], c[3], 1)
    return function()
        if was then h:SetFont("p", was, high, flags or "") end
        h:SetTextColor("p", r, g, b, a)
    end
end

-- == Text gradient ==
--
-- A font string's two-color gradient, left to right along its text. The client colors a font
-- string with one color, so a twin string lies over it: the string draws in the end color and
-- the twin, in the start color, fades out along the text through SetAlphaGradient, whose start
-- and length count characters (the game's QuestFrame types QUEST_DESCRIPTION_GRADIENT_CPS
-- characters a second through it). The twin takes every text, font, point, justification,
-- visibility and opacity the string is given, passed on whole, so a secret string is never
-- read. Its shadow stays off; the string's own shadow shows under both.
--
-- The client gives letters under an alpha gradient their color as it builds them, and builds them
-- again only for another text. So a new color clears the twin and sets its text again (respell).
--
-- The fade's length is the text's character count when the text is plain, else the span its
-- owner gave (Render.TextGradientSpan): the widest form the text can take. A shorter secret
-- text then shows only the start of the gradient.

local twins = setmetatable({}, { __mode = "k" })

Render.GRADIENT_SPAN = 8

local function chars(s) return select(2, s:gsub("[^\128-\191]", "")) end

-- The characters a text call shows, or nil when any part of it is secret.
local function count(method, _, ...)
    local n = select("#", ...)
    for i = 1, n do
        if secret((select(i, ...))) then return nil end
    end
    if method == "SetText" then
        local s = ...
        if type(s) == "nil" then return 0 end
        return chars(tostring(s))
    end
    return chars(string.format(...))
end

-- The characters the string's last text shows (nil when secret), counted once per text and only
-- for a twin that draws.
local function counted(tw)
    if tw.stale then
        tw.stale = false
        local call = tw.kept.text
        tw.count = call and count(unpack(call, 1, call[2] + 2)) or nil
    end
    return tw.count
end

-- Puts the fade on the twin over the text's characters.
local function fade(tw)
    local n = counted(tw) or tw.span or Render.GRADIENT_SPAN
    tw.n = math.max(1, n)
    tw.top:SetAlphaGradient(0, tw.n)
end

-- Has the client build the twin's letters again, in the color the twin has now.
local function respell(tw)
    local call = tw.kept.text
    if not call then return end
    tw.top:SetText("")
    tw.top[call[1]](tw.top, unpack(call, 3, call[2] + 2))
end

-- Whether ink, the color a font string was last given (Render.TextColor), is c at alpha a. A color
-- object's channels may be secret, so one is never the same.
local function sameInk(ink, c, a)
    if c.GetRGB or ink and ink.whole then return false end
    return ink ~= nil and ink[1] == c[1] and ink[2] == c[2] and ink[3] == c[3] and ink[4] == a
end

local REPLAY = { "font", "justifyH", "justifyV", "wrap", "width", "maxLines", "text", "alpha" }

-- Gives the twin the string's points and its kept calls, in that order.
local function replay(tw)
    local top = tw.top
    top:ClearAllPoints()
    for _, p in ipairs(tw.points) do top:SetPoint(unpack(p, 2, p[1] + 1)) end
    for _, slot in ipairs(REPLAY) do
        local call = tw.kept[slot]
        if call then
            if call[1] == "SetFontObject" then top:SetFontObject(bare(call[3]))
            else top[call[1]](top, unpack(call, 3, call[2] + 2)) end
        end
    end
end

local function shadowless(top)
    top:SetShadowOffset(0, 0)
    top:SetShadowColor(0, 0, 0, 0)
end

-- The calls the twin takes from the string: its last text, font, points, justification and box
-- (word wrap, width, line count) are kept so a twin turned on later takes them too. A width of
-- 0 clears the box on both.
local KEEP = { SetText = "text", SetFormattedText = "text", SetFontObject = "font", SetFont = "font",
    SetJustifyH = "justifyH", SetJustifyV = "justifyV", SetWordWrap = "wrap", SetWidth = "width",
    SetMaxLines = "maxLines", SetAlpha = "alpha" }

local splitCall, plainCall, sameCall, MEMO, SETTING

-- Makes fs's twin (once) on fs's parent, one sublevel over it, and starts passing fs's calls on.
-- The same calls feed the split's copies while the split is on (tw.split).
function Render.TextTwin(fs)
    local tw = twins[fs]
    if tw then return tw end
    local layer, sub = fs:GetDrawLayer()
    local top = fs:GetParent():CreateFontString(nil, layer or "OVERLAY")
    top:SetDrawLayer(layer or "OVERLAY", math.min(7, (sub or 0) + 1))
    top:Hide()
    tw = { top = top, on = false, kept = {}, points = {} }
    twins[fs] = tw
    for method, slot in pairs(KEEP) do
        local own = fs[method]
        fs[method] = function(self, ...)
            local done = own(self, ...)
            local sp, n = tw.split, select("#", ...)
            local clear = false
            if sp and MEMO[slot] then
                clear = SETTING[slot] or plainCall(n, ...)
                if clear and not sp.held and sameCall(tw.kept[slot], method, n, ...) then return done end
            end
            tw.kept[slot] = { clear = clear, method, n, ... }
            if slot == "text" then tw.stale = true end
            if sp and not sp.held then splitCall(sp, method, slot, ...) end
            if not tw.on then return done end
            if method == "SetFontObject" then top:SetFontObject(bare(...)) else top[method](top, ...) end
            if slot == "font" then
                local ink = inks[top]
                if ink then Render.TextColor(top, ink, ink[4]) end
                shadowless(top)
                respell(tw)
            end
            if slot == "text" or slot == "font" then fade(tw) end
            return done
        end
    end
    local clear, point = fs.ClearAllPoints, fs.SetPoint
    fs.ClearAllPoints = function(self)
        clear(self)
        tw.points = {}
        if tw.on then top:ClearAllPoints() end
    end
    fs.SetPoint = function(self, ...)
        point(self, ...)
        tw.points[#tw.points + 1] = { select("#", ...), ... }
        if tw.on then top:SetPoint(...) end
    end
    local show, hide, shown = fs.Show, fs.Hide, fs.SetShown
    -- The twin and the copies follow the string's own shown flag, so a call that keeps it changes
    -- nothing.

    fs.Show = function(self)
        if self:IsShown() then return end
        show(self)
        if tw.split then splitCall(tw.split, "Show") end
        if tw.on then top:Show() end
    end
    fs.Hide = function(self)
        if not self:IsShown() then return end
        hide(self)
        if tw.split then splitCall(tw.split, "Hide") end
        top:Hide()
    end
    fs.SetShown = function(self, on)
        if (on and true or false) == self:IsShown() then return end
        shown(self, on)
        if tw.split then splitCall(tw.split, "SetShown", nil, on) end
        top:SetShown(tw.on and on and true or false)
    end
    return tw
end

-- == Text split at the fill edge (docs/tasks/text-split.yaml) ==
--
-- A Class (dark) text is drawn twice. The string itself moves into a clip frame laid over the
-- health fill's own texture, so the client moves the clip's edge with health and the dark ink
-- shows only over the fill. Cream copies sit in clip frames that cover everything else: left and
-- right of the fill within its height, and above and below the bar. A text gets a copy only on
-- the sides its glyphs can reach: always the well's side (past the fill's free edge), the other
-- side, above and below only when its owner's layout says its box reaches past the bar there
-- (Render.TextSplitReach). Each copy hangs on the string at the corner its justification keeps,
-- so it moves with the string and no point is passed on. Every other call the string takes
-- (text, font, shadow, justification, box, opacity, visibility) passes on to the copies whole,
-- so a secret text is set on each and never read. The clips are rectangles: past an angled end
-- they hold whatever the fill's rectangle holds.

-- How far the outer clips reach past the bar, in UI units.
Render.SPLIT_REACH = 4096

-- The cream clips' names, in the order their copies are kept.
Render.SPLIT_SIDES = { "left", "right", "above", "below" }

local SPLIT_REPLAY = { "font", "justifyH", "justifyV", "wrap", "width", "maxLines", "text" }

-- The clip frames on home over bar's fill, each made when a text first needs it, once per home
-- and bar (weak keys).
local splitClips = setmetatable({}, { __mode = "k" })

local function clipFrame(home)
    local c = CreateFrame("Frame", nil, home)
    c:SetClipsChildren(true)
    return c
end

-- Lays clip side of set c, whose fill texture is fill and bar is bar.
local LAY_CLIP = {
    dark = function(c, fill) c:SetAllPoints(fill) end,
    left = function(c, fill, _, far)
        c:SetPoint("TOPRIGHT", fill, "TOPLEFT", 0, 0)
        c:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT", -far, 0)
    end,
    right = function(c, fill, _, far)
        c:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
        c:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", far, 0)
    end,
    above = function(c, _, bar, far)
        c:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", -far, 0)
        c:SetPoint("TOPRIGHT", bar, "TOPRIGHT", far, far)
    end,
    below = function(c, _, bar, far)
        c:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", -far, 0)
        c:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", far, -far)
    end,
}

local CLIP_KEYS = { "dark", "left", "right", "above", "below" }

local function clipsFor(home, bar)
    local byHome = splitClips[bar]
    if not byHome then
        byHome = setmetatable({}, { __mode = "k" })
        splitClips[bar] = byHome
    end
    local c = byHome[home]
    if not c then
        c = { home = home, bar = bar }
        byHome[home] = c
    end
    return c
end

-- Clip side of set c, made and laid the first time it is asked for.
local function clipOf(c, side)
    local clip = c[side]
    if clip then return clip end
    clip = clipFrame(c.home)
    clip:SetFrameLevel(c.home:GetFrameLevel())
    LAY_CLIP[side](clip, c.bar:GetStatusBarTexture(), c.bar, Render.SPLIT_REACH)
    c[side] = clip
    return clip
end

-- Colors copy c in the split's cream, or its zone's ink (Render.TextZones), at the split's opacity,
-- then puts back the string's last SetAlpha:
-- the client keeps one alpha per text, the later of the two winning.
local function inkCopy(sp, c)
    Render.TextColor(c, sp.inks and sp.inks[c] or sp.ink, sp.alpha)
    local a = sp.tw.kept.alpha
    if a then c:SetAlpha(unpack(a, 3, a[2] + 2)) end
end

-- The corner a copy hangs on the string by, for its justification: a copy as wide as the string
-- (the same text in the same font) then lies on it.
local HANG = { LEFT = "TOPLEFT", CENTER = "TOP", RIGHT = "TOPRIGHT" }

-- Hangs copy c on the string fs by the corner justification j keeps.
local function hang(c, fs, j)
    local at = HANG[j] or HANG.CENTER
    c:ClearAllPoints()
    c:SetPoint(at, fs, at, 0, 0)
end

-- The calls a copy keeps the last of, so the same call again is not passed on: a layout sets the
-- string's font, box, text and opacity each time, mostly unchanged. A call with a secret value
-- is passed on every time, never compared. A copy's opacity changes only through these calls
-- and inkCopy, which puts the last one back.
MEMO = { font = true, justifyH = true, justifyV = true, wrap = true, width = true, maxLines = true, text = true,
    alpha = true }

-- The memo slots whose values are settings and layout geometry, never secret: Render.Font's face
-- and the justification it reads back only when plain, and the box setText lays out.
SETTING = { font = true, justifyH = true, justifyV = true, wrap = true, width = true, maxLines = true }

-- Whether a call's n values a to d are all plain (a memo slot's call takes at most four).
plainCall = function(n, a, b, c, d)
    if n > 4 then return false end
    local hidden = rawget(_G, "issecretvalue")
    return not (hidden and (n > 0 and hidden(a) or n > 1 and hidden(b) or n > 2 and hidden(c) or n > 3 and hidden(d)))
end

-- Whether kept call (a kept { method, n, ..., clear }, clear when its values are plain) is
-- method with the same n plain values a to d. The caller has found a to d plain.
sameCall = function(call, method, n, a, b, c, d)
    if not (call and call.clear) or call[1] ~= method or call[2] ~= n then return false end
    return (n < 1 or call[3] == a) and (n < 2 or call[4] == b) and (n < 3 or call[5] == c) and (n < 4 or call[6] == d)
end

-- The shadow each twinned string last cast, { x, y, r, g, b, a } (weak keys). Render.Font is
-- the only writer of a text's shadow and passes it on here (splitShadow); its values are
-- settings or plain read-backs. A shadow stays across a font change: the family a copy takes
-- carries the shadow Render.Font then sets on the string (Render.Family).
local castOn = setmetatable({}, { __mode = "k" })

-- Gives copy c the shadow sh.
local function castCopy(c, sh)
    c:SetShadowOffset(sh[1], sh[2])
    c:SetShadowColor(sh[3], sh[4], sh[5], sh[6])
end

-- Keeps fs's new shadow (x, y, r, g, b, a) and gives it to its drawn copies when it differs.
local function splitShadow(fs, x, y, r, g, b, a)
    local was = castOn[fs]
    if was and was[1] == x and was[2] == y and was[3] == r and was[4] == g and was[5] == b and was[6] == a then
        return
    end
    local sh = { x, y, r, g, b, a }
    castOn[fs] = sh
    local tw = twins[fs]
    local sp = tw and tw.split
    if not sp then return end
    for i = 1, #sp.copies do castCopy(sp.copies[i], sh) end
end

-- Passes one call on to every drawn copy, the string's kept call for its slot. A call the same
-- as the string's last never comes here (Render.TextTwin). A font change puts the cream back; a
-- new justification hangs the copies by its corner.
splitCall = function(sp, method, slot, ...)
    if MEMO[slot] then sp.last[slot] = sp.tw.kept[slot] end
    local copies = sp.copies
    for i = 1, #copies do
        local c = copies[i]
        c[method](c, ...)
        if slot == "font" then inkCopy(sp, c) end
    end
    if slot == "justifyH" then
        sp.justify = ...
        for i = 1, #copies do hang(copies[i], sp.fs, sp.justify) end
    end
end

-- Render.Font sets a string's font, then puts its justification back, and may set the font
-- twice (a face the client refuses falls back): the copies take what it settled on, once.
local SETTLED = { "font", "justifyH", "justifyV" }

-- Render.Font holds back a split string's calls from its copies while it works (sp.held), then
-- passes on the calls it settled on.
local function settleSplit(sp)
    sp.held = nil
    local kept, last = sp.tw.kept, sp.last
    for _, slot in ipairs(SETTLED) do
        local call, was = kept[slot], last[slot]
        if call and call ~= was then
            if call.clear and sameCall(was, call[1], call[2], unpack(call, 3, call[2] + 2)) then
                last[slot] = call
            else
                splitCall(sp, call[1], slot, unpack(call, 3, call[2] + 2))
            end
        end
    end
end

-- Gives copy c the string's kept calls, its place on the string, its cream and its visibility.
local function replaySplit(sp, c, fs)
    local tw = sp.tw
    for _, slot in ipairs(SPLIT_REPLAY) do
        local call = tw.kept[slot]
        if call then c[call[1]](c, unpack(call, 3, call[2] + 2)) end
        if MEMO[slot] then sp.last[slot] = call end
    end
    local sh = castOn[fs]
    if not sh then
        local x, y = fs:GetShadowOffset()
        local r, g, b, a = fs:GetShadowColor()
        local clear = true
        for _, v in ipairs({ x, y, r, g, b, a or 1 }) do if secret(v) then clear = false end end
        if clear and x then
            sh = { x, y, r, g, b, a }
            castOn[fs] = sh
        end
    end
    if sh then castCopy(c, sh) end
    local j = tw.kept.justifyH
    sp.justify = j and j[3] or nil
    hang(c, fs, sp.justify)
    inkCopy(sp, c)
    sp.last.alpha = tw.kept.alpha
    c:SetShown(fs:IsShown() and true or false)
end

-- Where each split text's box can reach, from its owner's layout (weak keys): past its bar's
-- ends (left, right), above and below it, and into its band (band). A text with none given
-- reaches everywhere.
local reaches = setmetatable({}, { __mode = "k" })
local REACH_ALL = { left = true, right = true, above = true, below = true, band = true }

-- The split texts on each bar (weak keys), so a new fill origin draws their copies again.
local splitsOn = setmetatable({}, { __mode = "k" })

-- A new, hidden copy of split sp's string in clip.
function Render.SplitCopy(sp, clip)
    local layer, sub = sp.fs:GetDrawLayer()
    local c = clip:CreateFontString(nil, layer or "OVERLAY")
    c:SetDrawLayer(layer or "OVERLAY", sub or 0)
    c:Hide()
    return c
end

-- Draws a copy on exactly the sides split sp needs: above and below when its box reaches there;
-- while it reaches into the bar's band, the well's side (right of the fill, or left when the bar
-- fills from the right) and the other side when it reaches past the bar's end. A copy is made
-- the first time its side is needed and kept hidden, out of the passing, while it is not. The
-- reach is settings and the fill's origin; health is never read.
local function drawSides(sp)
    local reach = reaches[sp.fs] or REACH_ALL
    local rev = sp.bar:GetReverseFill() == true
    local band = reach.band
    local want = { left = band and (reach.left or rev), right = band and (reach.right or not rev), above = reach.above,
        below = reach.below }
    local key = (want.left and "l" or "") .. (want.right and "r" or "") .. (want.above and "a" or "")
        .. (want.below and "b" or "")
    if sp.sides == key then return end
    sp.sides = key
    local copies, on = {}, sp.tw.split ~= nil
    for _, side in ipairs(Render.SPLIT_SIDES) do
        local c = sp.bySide[side]
        if want[side] then
            if not c then
                c = Render.SplitCopy(sp, clipOf(sp.clips, side))
                sp.bySide[side] = c
            end
            copies[#copies + 1] = c
            if on and not sp.drawn[c] then replaySplit(sp, c, sp.fs) end
            sp.drawn[c] = on or nil
        elseif c then
            c:Hide()
            sp.drawn[c] = nil
        end
    end
    sp.copies = copies
end

-- Gives the split text fs where its box can reach (plain booleans from settings): past the
-- bar's left and right ends, above and below it, and into its band. Its copies follow at once.
function Render.TextSplitReach(fs, left, right, above, below, band)
    local r = reaches[fs]
    if r and r.left == left and r.right == right and r.above == above and r.below == below and r.band == band then
        return
    end
    reaches[fs] = { left = left == true, right = right == true, above = above == true, below = below == true,
        band = band == true }
    local tw = twins[fs]
    local sp = tw and tw.split
    if sp then drawSides(sp) end
end

-- Draws again the copies of every split text on bar, whose fill origin changed.
splitOrigin = function(bar)
    for fs in pairs(splitsOn[bar] or {}) do
        local tw = twins[fs]
        if tw and tw.split and tw.split.bar == bar then drawSides(tw.split) end
    end
end

-- Stands fs's clips at its home's level (level, when the caller has just set it), so the split
-- text draws where the whole one did.
function Render.TextSplitLevel(fs, level)
    local tw = twins[fs]
    local sp = tw and tw.sp
    if not sp then return end
    level = level or sp.home:GetFrameLevel()
    if level == sp.level then return end
    sp.level = level
    for _, key in ipairs(CLIP_KEYS) do
        local clip = sp.clips[key]
        if clip then clip:SetFrameLevel(level) end
    end
end

-- What the string already has as it is first split: its copies take their font, justification and words from the
-- calls the twin kept, and a twin made only now has heard none. The words may be secret and are handed on whole.
local GIVEN = { { "font", "SetFontObject", "GetFontObject" }, { "justifyH", "SetJustifyH", "GetJustifyH" },
    { "justifyV", "SetJustifyV", "GetJustifyV" }, { "wrap", "SetWordWrap", "CanWordWrap" }, { "text", "SetText", "GetText" } }

local function hearLate(fs)
    local tw = Render.TextTwin(fs)
    for _, g in ipairs(GIVEN) do
        local v = fs[g[3]](fs)
        if type(v) ~= "nil" then tw.kept[g[1]] = { clear = plainCall(1, v), g[2], 1, v } end
    end
    if not tw.kept.font then tw.kept.font = { clear = false, "SetFont", 3, fs:GetFont() } end
    tw.stale = true
    return tw
end

-- Splits fs at the fill edge of status bar bar: dark (its own color) over the fill, cream c
-- ({ r, g, b }) at alpha a (plain, a setting) everywhere else. bar nil puts fs back whole.
function Render.TextSplit(fs, bar, c, a)
    local tw = twins[fs]
    if not bar then
        if tw and tw.split then
            local sp = tw.split
            tw.split = nil
            fs:SetParent(sp.home)
            for _, copy in ipairs(sp.copies) do
                copy:Hide()
                sp.drawn[copy] = nil
            end
        end
        return
    end
    tw = tw or hearLate(fs)
    local sp = tw.sp
    if sp and sp.bar ~= bar then
        Render.TextSplit(fs, nil)
        if splitsOn[sp.bar] then splitsOn[sp.bar][fs] = nil end
        sp = nil
    end
    if not sp then
        local home = fs:GetParent()
        sp = { tw = tw, fs = fs, home = home, bar = bar, clips = clipsFor(home, bar), bySide = {}, copies = {},
            drawn = {}, last = {} }
        tw.sp = sp
        splitsOn[bar] = splitsOn[bar] or setmetatable({}, { __mode = "k" })
        splitsOn[bar][fs] = true
    end

    -- A split already drawn in this cream at this opacity has nothing to change.

    if tw.split and sp.ink == c and sp.alpha == a then return end
    sp.ink, sp.alpha = c, a
    if tw.split then
        for _, copy in ipairs(sp.copies) do inkCopy(sp, copy) end
        return
    end
    local dark = clipOf(sp.clips, "dark")
    Render.TextSplitLevel(fs)
    fs:SetParent(dark)
    tw.split = sp
    sp.sides = nil
    drawSides(sp)
end

-- Draws fs at opacity a (plain, a setting) in the ink of each zone it lies on, for a fill whose
-- rectangles are plain numbers (the experience bar's). zones: { x, y, w, h, ink } each, in px on the
-- string's home as Render.Execute counts them (origin its origin), leaving no gap where the text can
-- be. The string shows in the first and a copy in each other one; a single zone draws it whole. The
-- owner makes the text's twin (Render.TextTwin) before it gives the text a font. Render.TextSplit
-- with nil puts such a text back whole; it is never split on a status bar too.
function Render.TextZones(fs, zones, a, origin)
    local tw = twins[fs]
    if #zones == 1 then
        Render.TextSplit(fs, nil)
        return Render.TextColor(fs, zones[1].ink, a)
    end
    local sp = tw.sp
    if not sp then
        sp = { tw = tw, fs = fs, home = fs:GetParent(), zones = {}, inks = {}, copies = {}, drawn = {}, last = {} }
        tw.sp = sp
    end
    local home, dimmed, copies = sp.home, sp.alpha ~= a, {}
    local ox, oy, unit = origin and origin.x or 0, origin and origin.y or 0, Geometry.Px(home, 1)
    sp.alpha = a
    for i, z in ipairs(zones) do
        local clip = sp.zones[i]
        if not clip then
            clip = { frame = clipFrame(home) }
            clip.frame:SetFrameLevel(home:GetFrameLevel() + 1)
            clip.copy = i > 1 and Render.SplitCopy(sp, clip.frame) or nil
            sp.zones[i] = clip
        end
        if clip.x ~= z.x or clip.y ~= z.y or clip.w ~= z.w or clip.h ~= z.h or clip.ox ~= ox or clip.oy ~= oy
            or clip.unit ~= unit then
            clip.x, clip.y, clip.w, clip.h, clip.ox, clip.oy, clip.unit = z.x, z.y, z.w, z.h, ox, oy, unit
            clip.frame:ClearAllPoints()
            Geometry.AtUnit(clip.frame, home, unit, z.x, z.y, z.w, z.h, ox, oy)
        end
        local c = clip.copy
        if c then
            local was = sp.inks[c]
            sp.inks[c] = z.ink
            copies[#copies + 1] = c
            if not sp.drawn[c] then
                replaySplit(sp, c, fs)
                sp.drawn[c] = true
            elseif dimmed or was[1] ~= z.ink[1] or was[2] ~= z.ink[2] or was[3] ~= z.ink[3] then
                inkCopy(sp, c)
            end
        else
            Render.TextColor(fs, z.ink, a)
            if not tw.split then fs:SetParent(clip.frame) end
        end
    end
    for i = #copies + 1, #sp.copies do
        sp.copies[i]:Hide()
        sp.drawn[sp.copies[i]] = nil
    end
    sp.copies, tw.split = copies, sp
end

-- Whether fs is split now.
function Render.TextSplitOn(fs)
    local tw = twins[fs]
    return tw ~= nil and tw.split ~= nil
end

-- The split's state on fs for tests and probes: on, the clip frames made by side, the cream
-- copies drawn by side, every copy made by side. A text in zones (Render.TextZones) gives zones: the
-- clip frame of each one drawn and the string shown in it.
function Render.TextSplitState(fs)
    local tw = twins[fs]
    local sp = tw and tw.sp
    if not sp then return { on = false, copies = {}, made = {} } end
    if sp.zones then
        local zones = {}
        for i = 1, tw.split and #sp.copies + 1 or 0 do
            zones[i] = { frame = sp.zones[i].frame, text = sp.zones[i].copy or fs }
        end
        return { on = tw.split ~= nil, zones = zones, home = sp.home }
    end
    local copies, made, clips = {}, {}, {}
    for _, side in ipairs(Render.SPLIT_SIDES) do
        local c = sp.bySide[side]
        made[side] = c
        if c and sp.drawn[c] then copies[side] = c end
    end
    for _, key in ipairs(CLIP_KEYS) do clips[key] = sp.clips[key] end
    return { on = tw.split ~= nil, clips = clips, copies = copies, made = made, home = sp.home }
end

-- The span, in characters, a secret text's gradient fades over: the widest form it can take.
function Render.TextGradientSpan(fs, n)
    local tw = Render.TextTwin(fs)
    tw.span = type(n) == "number" and n or nil
    if tw.on then fade(tw) end
end

-- Draws fs from color from to color to ({ r, g, b }) at alpha a (plain, a setting), or with no
-- gradient when from is nil or to itself (a hidden class's one color): fs keeps its own color and
-- the twin hides. fs takes to.
function Render.TextGradient(fs, from, to, a)
    local tw = Render.TextTwin(fs)
    local top = tw.top
    if not from or from == to then
        tw.on = false
        top:Hide()
        return
    end
    Render.TextColor(fs, to, a)
    local respells = not tw.on or not sameInk(inks[top], from, a)
    if not tw.on then
        tw.on = true
        replay(tw)
        shadowless(top)
    end
    Render.TextColor(top, from, a)
    if respells then respell(tw) end
    fade(tw)
    top:SetShown(fs:IsShown() and true or false)
end

-- The gradient's state on fs for tests and probes: on, the twin, the fade's characters.
function Render.TextGradientState(fs)
    local tw = twins[fs]
    if not tw then return { on = false } end
    return { on = tw.on, top = tw.top, n = tw.n, count = counted(tw), span = tw.span }
end

-- == Fonts ==
--
-- Text takes a font family, never a plain SetFont: the chosen face draws Latin (and Russian
-- when it has it), the game's fonts draw the other alphabets. A SetFont fixes a string's face
-- for good, so a family set on it later would be ignored. One family per file, size, outline
-- and shadow, made once per session (the client never frees font objects).
--
-- A family carries its texts' shadow on itself and on each member, as the game's own families
-- do. A SetFont on a family or a member (Daylight UI's game text pass and
-- Render.RestoreFamilies, both at Login) gives every text drawn through it that font's shadow
-- again, and a shadow set on the string alone is lost (docs/tasks/text-shadow.yaml, round 1).

local families, familyCount = {}, 0

-- Every family made this session, in order: { name, family, members as made }.
local madeList = {}

-- Daylight UI's game text option (its GameFonts pass, once at its Login) puts its own face on
-- every named font, ours included. Login listeners run after that pass, so the families made
-- before it get their own faces back then. Each member is read first and set only when the
-- file, height or flags differ.

local CLIENT_ALPHABET = { koKR = "korean", zhCN = "simplifiedchinese", zhTW = "traditionalchinese", ruRU = "russian" }

local function samePath(a, b)
    return type(a) == "string" and type(b) == "string"
        and a:lower():gsub("/", "\\") == b:lower():gsub("/", "\\")
end

-- Whether the font setting key's own file draws the client's language. A text that cannot take a family (one given a plain SetFont) has no
-- other font to fall back on.
function Render.Speaks(key)
    local alphabet = CLIENT_ALPHABET[type(GetLocale) == "function" and GetLocale() or ""]
    return alphabet == nil or (alphabet == "russian" and ns.Daylight.HasCyrillic(Media.FontFile(key)) == true)
end

-- Puts spec { file, height, flags } on font object obj when obj reports anything else.
-- Returns true when it set.
local function hold(obj, spec)
    if type(obj) ~= "table" or type(obj.GetFont) ~= "function" or type(obj.SetFont) ~= "function" then return false end
    local ok, file, height, flags = ns.DUI.SafeReturn(obj.GetFont, obj)
    if not ok or secret(file) or secret(height) or secret(flags) then return false end
    if samePath(file, spec.file) and type(height) == "number" and math.abs(height - spec.height) < 0.001
        and (flags or "") == spec.flags then
        return false
    end
    return ns.DUI.SafeCall(obj.SetFont, obj, spec.file, spec.height, spec.flags) == true
end

-- The family's own font first (what GetFont reads: the client language's member), then
-- each member. Returns how many fonts it set.
local function restore(fam, members)
    local n = 0
    local locale = type(GetLocale) == "function" and GetLocale() or ""
    local client = CLIENT_ALPHABET[locale] or "roman"
    for _, m in ipairs(members) do
        if m.alphabet == client and hold(fam, m) then n = n + 1 end
    end
    if type(fam.GetFontObjectForAlphabet) ~= "function" then return n end
    for _, m in ipairs(members) do
        local ok, member = ns.DUI.SafeReturn(fam.GetFontObjectForAlphabet, fam, m.alphabet)
        if ok and type(member) == "table" and member ~= fam and hold(member, m) then n = n + 1 end
    end
    return n
end

-- Puts every family of this session back to what it was made with. Returns how many fonts
-- it set.
function Render.RestoreFamilies()
    local n = 0
    for _, e in ipairs(madeList) do n = n + restore(e.family, e.members) end
    return n
end

-- Each family this session made: name, the family, and its members as made
-- ({ alphabet, file, height, flags }). A read; RestoreFamilies puts them back.
function Render.Families()
    return madeList
end

-- No shadow, as a family carries it: { x, y, r, g, b, a }.
local NO_SHADOW = { 0, 0, 0, 0, 0, 0 }

-- Puts shadow { x, y, r, g, b, a } (x and y in UI units) on font object obj.
local function dress(obj, sh)
    if type(obj) ~= "table" or type(obj.SetShadowOffset) ~= "function" then return end
    obj:SetShadowOffset(sh[1], sh[2])
    obj:SetShadowColor(sh[3], sh[4], sh[5], sh[6])
end

-- Makes a new family for file at size and flags, its shadow on it and on each member. nil when
-- the client refuses.
local function make(file, size, flags, shadow)
    local Daylight = ns.Daylight
    local members = {}
    for i, alphabet in ipairs(Media.ALPHABETS) do
        local own = alphabet == "roman" or (alphabet == "russian" and Daylight and Daylight.HasCyrillic(file))
        members[i] = { alphabet = alphabet, file = own and file or Media.ALPHABET_FONTS[alphabet],
            height = size, flags = flags }
    end
    familyCount = familyCount + 1
    local name = "PenUltimateUIFont" .. familyCount
    local ok, made = ns.DUI.SafeReturn(CreateFontFamily, name, members)
    if not (ok and type(made) == "table") then return nil end

    -- A name an earlier load made can come back as that load's object: read it back, and give
    -- it this load's shadow.

    restore(made, members)
    dress(made, shadow)
    if type(made.GetFontObjectForAlphabet) == "function" then
        for _, alphabet in ipairs(Media.ALPHABETS) do
            local okM, member = ns.DUI.SafeReturn(made.GetFontObjectForAlphabet, made, alphabet)
            if okM and member ~= made then dress(member, shadow) end
        end
    end
    madeList[#madeList + 1] = { name = name, family = made, members = members, shadow = shadow }
    return made
end

-- The family for file at size and flags (an outline). shadow (optional) is the shadow its
-- texts cast, { x, y, r, g, b, a } with x and y in UI units; without one the family casts none.
function Render.Family(file, size, flags, shadow)
    if type(CreateFontFamily) ~= "function" or type(file) ~= "string" or type(size) ~= "number" or size <= 0 then
        return nil
    end
    flags = flags or ""
    local key = shadow and ("%s|%.3f|%s|%.3f,%.3f,%.3f,%.3f,%.3f,%.3f"):format(file, size, flags, unpack(shadow, 1, 6))
        or ("%s|%.3f|%s"):format(file, size, flags)
    local fam = families[key]
    if fam ~= nil then return fam or nil end
    local plain = shadow and Render.Family(file, size, flags)
    if shadow and not plain then return nil end
    fam = make(file, size, flags, shadow or NO_SHADOW) or false
    families[key] = fam
    if fam and plain then bareOf[fam] = plain end
    return fam or nil
end

if ns.me then ns.me.On("Login", function() Render.RestoreFamilies() end) end

-- How many font objects Render.Family has made this session (the player probe records it:
-- the game never frees one, so per-text fonts and outlines multiply them).
function Render.FontCount() return familyCount end

-- The shadow fs casts for on, as the client takes it: { x, y, r, g, b, a } with x and y in UI
-- units, or nil for none. on is true (Style.TEXT_SHADOW), false, or a look
-- { color, alpha, x, y } with x and y in physical px, y up, each rounded to a whole pixel so
-- the shadow stays hard. unit is one physical pixel in the text's units.
local function cast(unit, on)
    if type(on) == "table" then
        local c = on.color
        local x, y = math.floor(on.x + 0.5), math.floor(on.y + 0.5)
        return { x * unit, y * unit, c[1], c[2], c[3], on.alpha }
    end
    if not on then return nil end
    local s = Style.TEXT_SHADOW
    local d = s.offset * unit
    return { d, -d, s.color[1], s.color[2], s.color[3], s.color[4] }
end

-- Gives fs shadow on (sh is cast(unit, on)) and keeps on for the next font change.
local function shadow(fs, on, sh)
    sh = sh or NO_SHADOW
    fs:SetShadowOffset(sh[1], sh[2])
    fs:SetShadowColor(sh[3], sh[4], sh[5], sh[6])
    if twins[fs] then splitShadow(fs, sh[1], sh[2], sh[3], sh[4], sh[5], sh[6]) end
    if type(on) == "table" then
        local c = on.color
        shadows[fs] = { color = { c[1], c[2], c[3] }, alpha = on.alpha, x = math.floor(on.x + 0.5), y = math.floor(on.y + 0.5) }
    else
        shadows[fs] = on and true or false
    end
end

-- Every value is plain (a getter on a string showing a secret may answer in secrets).
local function plain(...)
    for i = 1, select("#", ...) do
        if secret((select(i, ...))) then return false end
    end
    return true
end

-- The outline of a turned text. The client turns letters by whole pixels, in small steps, unless it draws them from their outlines.
Render.TURNED = "SLUG"

-- Sets fs, a text of Daylight UI's with no player's name in it, in file at its own size and flags; flat: with no outline or shadow.
function Render.FontFace(fs, file, size, flags, flat)
    fs:SetFont(file, size, flat and "" or flags or "")
    if flat then fs:SetShadowColor(0, 0, 0, 0) end
end

-- Puts family fam on fs, which keeps its color and justification, and its shadow with keep.
local function wear(fs, fam, keep)
    local ink = inks[fs]
    local r, g, b, a, sx, sy, sr, sg, sb, sa
    if not ink then
        r, g, b, a = fs:GetTextColor()
        if not plain(r, g, b, a) then r = nil end
    end
    if keep then
        sx, sy = fs:GetShadowOffset()
        sr, sg, sb, sa = fs:GetShadowColor()
        if not plain(sx, sy, sr, sg, sb, sa) then sx, sr = nil, nil end
    end
    local jh, jv = fs:GetJustifyH(), fs:GetJustifyV()
    if not plain(jh, jv) then jh, jv = nil, nil end
    fs:SetFontObject(fam)
    if ink then
        if ink[4] then fs:SetTextColor(ink[1], ink[2], ink[3], ink[4]) else fs:SetTextColor(ink[1], ink[2], ink[3]) end
    elseif r then
        fs:SetTextColor(r, g, b, a)
    end
    if sx then fs:SetShadowOffset(sx, sy) end
    if sr then fs:SetShadowColor(sr, sg, sb, sa) end
    if sx and sr and twins[fs] then splitShadow(fs, sx, sy, sr, sg, sb, sa) end
    if jh then fs:SetJustifyH(jh) end
    if jv then fs:SetJustifyV(jv) end
end

-- Text fs in font file at size of its own units, with no outline unless flags has one. Letters the file lacks, as in a Russian or Korean
-- name, are in the game's fonts. flat: with no shadow.
function Render.Face(fs, file, size, flags, flat)
    local fam = Render.Family(file, size, flags)
    if fam then wear(fs, fam, true) else fs:SetFont(file, size, flags or "") end
    if flat then fs:SetShadowColor(0, 0, 0, 0) end
end

-- Sets fs to the font setting key (Media.FontFile) at px physical pixels tall. The size
-- follows the font string's effective scale, so local scale is already in it. style is
-- optional: outline ("", "OUTLINE", "THICKOUTLINE") and shadow (true, false, a look
-- { color, alpha, x, y } in physical px, or nil to keep the string's own). Color, shadow and
-- justification survive the change: a color or shadow given here (Render.TextColor,
-- style.shadow) is put back from what was given; one set any other way is read back only when
-- the client answers in plain values. A shadow given here is also the family's (Render.Family).
-- style.unit, one physical pixel in fs's units, stands in for fs's own scale on a text the
-- client refuses to measure (one on a nameplate).
function Render.Font(fs, key, px, style)
    local tw = twins[fs]
    local sp = tw and tw.split
    if sp then sp.held = true end

    -- A split string's clip has its home's scale, so the home measures for it.

    local at = sp and sp.home or fs
    local unit = style and style.unit or Geometry.Px(at, 1)
    local size = px * unit
    local flags = style and style.outline or ""
    local file = Media.FontFile(key)
    local given = style and style.shadow
    if given == nil then given = shadows[fs] end
    local sh = cast(unit, given)
    local fam = Render.Family(file, size, flags, sh) or Render.Family(Media.FALLBACK_FONT, size, flags, sh)
    if fam then
        wear(fs, fam, given == nil)
    elseif not fs:SetFont(file, size, flags) then
        fs:SetFont(Media.FALLBACK_FONT, size, flags)
    end
    if given ~= nil then shadow(fs, given, sh) end
    faces[fs] = { key, px, flags }
    if Render.Heavy(fs) then
        local ink = inks[fs]
        weigh(fs, ink[1], ink[2], ink[3], ink[4])
    end
    if sp then settleSplit(sp) end
end

-- Whether shadow on (true, false or a look) is the one fs keeps (shadows[fs]).
local function sameShadow(fs, on)
    local was = shadows[fs]
    if type(on) ~= "table" or type(was) ~= "table" then return was == (on and true or false) end
    local c = on.color
    return was.color[1] == c[1] and was.color[2] == c[2] and was.color[3] == c[3] and was.alpha == on.alpha
        and was.x == math.floor(on.x + 0.5) and was.y == math.floor(on.y + 0.5)
end

-- Gives fs shadow on (as Render.Font takes it) on the face, size and outline it last took, when
-- it casts another. A font string sits on no protected region, so this runs in a fight too.
function Render.Shadow(fs, on)
    local face = faces[fs]
    if not face or sameShadow(fs, on) then return end
    Render.Font(fs, face[1], face[2], { outline = face[3], shadow = on })
end

do

-- Sets fs smaller, in the face, outline and shadow it last took, when its text is wider than room units, down to least px; it takes its
-- whole size again once the text fits. A text the client keeps to itself has its whole size.
local fitted = setmetatable({}, { __mode = "k" })    -- text -> { face, px }: the smaller face it wears and its whole size
function Render.FitFont(fs, room, least)
    local face, was = faces[fs], fitted[fs]
    if not face then return end
    if was and was.face ~= face then was = nil end
    local px = was and was.px or face[2]
    local wide = fs:GetUnboundedStringWidth()
    local to = px
    local known = plain(wide) and type(wide) == "number" and wide > 0
    if known then to = math.max(math.min(least, px), math.min(px, math.floor(face[2] * room / wide))) end

    -- A text set smaller by a rounded size may fit a px larger than its own width tells: it keeps the size it has while that still fits.

    if known and was and to >= face[2] and to < px and wide <= room and to - face[2] <= 1 then return end
    if to ~= face[2] then Render.Font(fs, face[1], to, { outline = face[3], shadow = shadows[fs] }) end
    fitted[fs] = to < px and { face = faces[fs], px = px } or nil
end

-- Takes fs's outline and shadow off while on, for dark letters on a light ground, and gives back the ones Render.Font gave it.
local bared = setmetatable({}, { __mode = "k" })     -- text -> its outline and shadow, and the face it wears without them
function Render.Bare(fs, on)
    local face, was = faces[fs], bared[fs]
    if not face then return end
    if was and was.face ~= face then was = nil end
    if on then
        if was or face[3] == "" and not shadows[fs] then return end
        was = { outline = face[3], shadow = shadows[fs] }
        Render.Font(fs, face[1], face[2], { outline = "", shadow = false })
        was.face = faces[fs]
        bared[fs] = was
    else
        bared[fs] = nil
        if was then Render.Font(fs, face[1], face[2], { outline = was.outline, shadow = was.shadow }) end
    end
end

end

-- The resize grip's art on button b: the game's size grabber.
function Render.Grip(b)
    b:SetNormalTexture(Media.GRIP.up)
    b:SetHighlightTexture(Media.GRIP.highlight)
    b:SetPushedTexture(Media.GRIP.down)
end

-- == Player signals (unit contract 4.8, 5.1; timing-power contract 4.5) ==

-- A flat texture on parent at layer and sublevel, colored later by Render.Paint.
function Render.Solid(parent, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(WHITE)
    return t
end

-- A region that draws nothing, for others to hang on. It has no picture: in the client a fade of a frame round it ends with every texture
-- under that frame at the fade's alpha, and a Solid at alpha 0 stands there white.
function Render.Area(parent, layer, sub) return parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0) end

-- A mask texture on owner, reading file as a multiply pattern over whatever wears it (the growing
-- dots, CLAMPTOBLACKADDITIVE so nothing shows past the art's own edge, as BossPortrait.lua and the
-- eye panel's own dots both want).
function Render.FileMask(owner, file)
    local mk = owner:CreateMaskTexture()
    mk:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    return mk
end

-- A frame for another addon to draw a shape on in place of host, whose width is secret: it answers with size, and its masks are host's.
-- There is one, good until the next call.
local standIn
function Render.StandIn(host, size)
    standIn = standIn or CreateFrame("Frame", nil, UIParent)
    function standIn:GetWidth() return size end
    function standIn:GetEffectiveScale() return host:GetEffectiveScale() end
    function standIn:CreateMaskTexture() return host:CreateMaskTexture() end
    return standIn
end

-- Takes the picture off another addon's flat texture t. No picture, because a fade can give a clear one its alpha back; the clear color is for
-- the test harness, which keeps a color after SetTexture(nil).
function Render.Blank(t)
    t:SetColorTexture(0, 0, 0, 0)
    t:SetTexture(nil)
end

-- Cuts texture t of frame parent to the shape of mask image file, laid over it.
function Render.CutTo(t, parent, file)
    local mk = parent:CreateMaskTexture()
    mk:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mk:SetAllPoints(t)
    t:AddMaskTexture(mk)
end

-- A mask on frame parent that cuts textures, for the caller to lay and give its image.
function Render.Cutter(parent, textures)
    local mk = parent:CreateMaskTexture()
    for _, t in ipairs(textures) do t:AddMaskTexture(mk) end
    return mk
end

-- Colors a flat texture c ({ r, g, b } or a color object, maybe secret) at alpha a.
function Render.Paint(t, c, a)
    local r, g, b = Style.Channels(c)
    t:SetVertexColor(r, g, b, a or 1)
end

-- Colors a flat texture c, from clear at its left to alpha a at its right.
function Render.Fading(t, c, a)
    local r, g, b = Style.Channels(c)
    t:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, a))
end

-- Draws texture t from file as a nine-slice with margins of slice px, so its corners keep their shape.
function Render.Slice(t, file, slice)
    t:SetTexture(file)
    if not t.SetTextureSliceMargins then return end
    t:SetTextureSliceMargins(slice, slice, slice, slice)
    if t.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
        t:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end
end

-- Cuts texture t on frame to the end caps left and right (mask files) at the ends of region at. Returns the two
-- masks, for the caller to size.
function Render.Caps(frame, t, at, left, right)
    local out = {}
    for i, side in ipairs({ "LEFT", "RIGHT" }) do
        local m = frame:CreateMaskTexture()
        m:SetTexture(i == 1 and left or right, "CLAMP", "CLAMP")
        m:SetPoint(side, at, side, 0, 0)
        t:AddMaskTexture(m)
        out[i] = m
    end
    return out
end

-- Colors a color texture (SetColorTexture, Daylight UI's or PenUltimate UI's) c { r, g, b } at alpha a.
function Render.ColorFill(t, c, a)
    t:SetColorTexture(c[1], c[2], c[3], a or 1)
end

-- Colors color texture t c at alpha a over a bar texture's file, or flat without one. was: this function's last answer for t. Its owner
-- colors t flat, so a texture's tint leaves with the texture. True while t has one.
function Render.TextureFill(t, c, a, file, was)
    if file and file ~= WHITE then
        t:SetTexture(file)
        Render.Paint(t, c, a)
        return true
    end
    if was then t:SetVertexColor(1, 1, 1, 1) end
    Render.ColorFill(t, c, a)
    return false
end

-- A status bar for a signal: 0 to 1, its fill white (Render.Wear changes it), no track.
function Render.SignalBar(parent, level)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(WHITE)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    if level then bar:SetFrameLevel(level) end
    return bar
end

-- A signal bar that only measures or carries: its fill is an image of nothing, since in the client a fade round it can bring back a fill
-- that is only at alpha 0.
function Render.CarrierBar(parent, level)
    local bar = Render.SignalBar(parent, level)
    bar:SetStatusBarTexture(Media.COMIC.clear)
    return bar
end

-- A signal bar's fill: file (nil is flat white), tiled when tile is set, in c at alpha a.
function Render.Wear(bar, c, a, file, tile)
    local tex = bar:GetStatusBarTexture()
    tex:SetTexture(file or WHITE, tile and "REPEAT" or nil, tile and "REPEAT" or nil)
    if tex.SetHorizTile then
        tex:SetHorizTile(tile == true)
        tex:SetVertTile(tile == true)
    end
    bar:SetStatusBarColor(c[1], c[2], c[3], a or 1)
end

-- A card's dots (059-J .controlgroup:before) on view v in c at alpha a: list's parts { x (from its
-- right), y, w, h, from, to } in px, each tiled with one dot a period and fading from its left
-- alpha share to its right. They hang from frame's right, so a wider frame moves them whole.
function Render.Dots(v, list, c, a, period)
    local frame = v.at
    v.dots = v.dots or {}
    for i, p in ipairs(list) do
        local t = v.dots[i]
        if not t then
            t = v.layer:CreateTexture(nil, "BACKGROUND", nil, -2)
            t:SetTexture(Media.SHELL.dots, "REPEAT", "REPEAT")
            v.dots[i] = t
        end
        local on = p.w > 0 and p.h > 0
        t:SetShown(on)
        if on then
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", frame, "TOPRIGHT", Geometry.Px(frame, p.x), -Geometry.Px(frame, p.y))
            t:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", Geometry.Px(frame, p.x + p.w), -Geometry.Px(frame, p.y + p.h))
            local u, v = p.x % period / period, p.y % period / period
            t:SetTexCoord(u, u + p.w / period, v, v + p.h / period)
            t:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], a * p.from), CreateColor(c[1], c[2], c[3], a * p.to))
        end
    end
end

-- A Fuse's ash across frame: dashes on px long, one every period px from frame's left, over its
-- w px and h px tall, in c (059-J .ash). Each dash is placed once; a new width shows or hides dashes at the
-- end and cuts the last one, and only a new pixel size places them again. The frame's alpha dims
-- them. o puts them on a frame that is not PenUltimate UI's: they are kept in o, start o.x, o.y px in, and take
-- o.alpha. Returns the number of dashes shown.
function Render.Ash(frame, c, w, h, on, period, o)
    local d = o or frame.dashes
    if not d then
        d = {}
        frame.dashes = d
    end
    local x0, y0 = o and o.x or 0, o and o.y or 0
    period = math.max(1, period)
    local unit = Geometry.Px(frame, 1)
    local n = math.max(0, math.ceil(w / period))
    if d.unit ~= unit or d.h ~= h or d.on ~= on or d.period ~= period or d.x0 ~= x0 or d.y0 ~= y0 then
        d.unit, d.h, d.on, d.period, d.x0, d.y0, d.placed = unit, h, on, period, x0, y0, 0
    end
    if d.r ~= c[1] or d.g ~= c[2] or d.b ~= c[3] then
        d.r, d.g, d.b = c[1], c[2], c[3]
        for i = 1, #d do d[i]:SetColorTexture(c[1], c[2], c[3], 1) end
    end

    -- Dashes before the last one shown are whole and in place: only the end changes.

    local was = d.shown or 0
    for i = math.max(1, math.min(was, n, d.placed)), n do
        local t = d[i]
        if not t then
            t = frame:CreateTexture(nil, "BACKGROUND")
            t:SetColorTexture(c[1], c[2], c[3], 1)
            d[i] = t
        end
        local x = (i - 1) * period
        local len = math.min(on, w - x)
        if i > d.placed or d[i].len ~= len then
            t:ClearAllPoints()
            Geometry.AtUnit(t, frame, unit, x0 + x, y0, len, h)
            t.len = len
        end
        t:Show()
    end
    d.placed = math.max(d.placed, n)
    for i = n + 1, was do d[i]:Hide() end
    d.shown = n
    if o then for i = 1, n do d[i]:SetAlpha(o.alpha) end end
    return n
end

-- The overshield's bright line (Daylight UI's look, the game's art): an additive texture on bar.
function Render.ShieldGlow(bar)
    local t = bar:CreateTexture(nil, "OVERLAY")
    t:SetTexture(Media.SHIELD_GLOW)
    t:SetBlendMode("ADD")
    return t
end

-- == A prediction's segment on a slanted body ==
--
-- A signal bar's fill ends upright, so on a material the bar only measures (its own fill is clear) and its segment is drawn over it: it
-- starts on the slant the health's end takes, ends on its own, and is cut where the body ends. A texture takes three masks, and these are
-- the three. The last slant and the ink line on the first are as wide as a gate, a bar full with any amount and empty with none, so no
-- amount is ever read.

do
local SEGMENT = { "base", "stripes" }

-- Bar bar's segment, made once and kept as bar.segment.
function Render.Segment(bar)
    local s = bar.segment
    if s then return s end
    s = { bar = bar }
    for _, key in ipairs({ "gate", "edge" }) do
        s[key] = Render.CarrierBar(bar)
    end
    for i, key in ipairs(SEGMENT) do s[key] = Render.Solid(bar, "ARTWORK", i) end
    s.ink = Render.Solid(s.edge, "ARTWORK", 3)
    s.ink:SetAllPoints(s.edge:GetStatusBarTexture())
    local function mask(on, ...)
        local mk = on:CreateMaskTexture()
        for _, t in ipairs({ ... }) do t:AddMaskTexture(mk) end
        return mk
    end
    s.start, s.stop, s.far = mask(bar, s.base, s.stripes), mask(bar, s.base, s.stripes), mask(bar, s.base, s.stripes)
    s.inkStart, s.inkStop, s.inkFar = mask(s.edge, s.ink), mask(s.edge, s.ink), mask(s.edge, s.ink)
    bar.segment = s
    return s
end

-- Lays segment s on the slant material m's fill ends with. mirror: the health grows leftward. line: its ink line's width in px.
function Render.SegmentLay(m, s, mirror, line)
    s.mirror = mirror
    local H = m.laidH
    local lc, lt, rc, rt = Construct.Ends(m.laidCut, m.mirror, m.shape)
    local cut, top = mirror and lc or rc, rt
    if mirror then top = lt end
    local fill, host = s.bar:GetStatusBarTexture(), m.bar
    local near, far = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
    local dir = mirror and -1 or 1
    local function px(n) return Geometry.Px(host, n) end
    for key, o in pairs({ gate = { far, cut }, edge = { near, cut + line } }) do
        local g = s[key]
        g:ClearAllPoints()
        g:SetPoint("TOP" .. near, fill, "TOP" .. o[1], 0, 0)
        g:SetPoint("BOTTOM" .. near, fill, "BOTTOM" .. o[1], 0, 0)
        g:SetWidth(px(math.max(o[2], 0.01)))
        g:SetReverseFill(mirror)
    end
    for _, key in ipairs(SEGMENT) do
        s[key]:ClearAllPoints()
        s[key]:SetPoint("TOP" .. near, fill, "TOP" .. near, 0, 0)
        s[key]:SetPoint("BOTTOM" .. far, s.gate:GetStatusBarTexture(), "BOTTOM" .. far, 0, 0)
    end
    local n = cut > 0 and Construct.SlantSize(math.max(2 * cut, H))
    local function lay(mk, at, side, x, right, high)
        mk:SetTexture(n and slantImage(right, high, false, n) or WHITE, "CLAMP", "CLAMP")
        mk:ClearAllPoints()
        mk:SetPoint("TOP" .. side, at, "TOP" .. side, px(x), 0)
        mk:SetPoint("BOTTOM" .. side, at, "BOTTOM" .. side, px(x), 0)
        mk:SetWidth(px(math.max(2 * cut, 1)))
    end

    -- The start is the other half of the slant before it, so it leans the same way and cuts the other corner.

    lay(s.start, fill, near, 0, mirror, not top)
    lay(s.stop, fill, far, dir * cut, not mirror, top)
    lay(s.far, host, far, 0, not mirror, top)
    lay(s.inkStart, fill, near, 0, mirror, not top)
    lay(s.inkStop, s.edge, far, 0, not mirror, top)
    lay(s.inkFar, host, far, 0, not mirror, top)
end

function Render.SegmentSame(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

-- Render.Wear for a bar with a segment, its look kept as bar.look. True when the look changed.
function Render.SegmentWear(bar, c, a, file, tile)
    local look = bar.look
    if look and Render.SegmentSame(look[1], c) and look[2] == a and look[3] == file and look[4] == tile then return false end
    Render.Wear(bar, c, a, file, tile)
    bar.look = { { c[1], c[2], c[3] }, a, file, tile }
    return true
end

-- Segment s in color c at alpha a, its line in ink. file: its stripes (nil: flat), tiled when tile is set, over a darker shade of c, so they
-- read on any class's fill.
function Render.SegmentPaint(s, c, a, ink, file, tile)
    local S = Style.SEGMENT
    Render.Paint(s.ink, ink, a)
    Render.Paint(s.base, file and Style.Mix(c, ink, S.shade) or c, a)
    s.striped = file ~= nil
    if file then
        s.stripes:SetTexture(file, tile and "REPEAT" or nil, tile and "REPEAT" or nil)
        s.stripes:SetHorizTile(tile == true)
        s.stripes:SetVertTile(tile == true)
        s.stripes:SetVertexColor(c[1], c[2], c[3], a)
    end
end

-- Draws segment s in place of its bar's own fill, or puts it away.
function Render.SegmentShown(s, on)
    s.ink:SetShown(on)
    s.base:SetShown(on)
    s.stripes:SetShown(on and s.striped == true)
end

-- The client's ease for a segment's amount, or none with Daylight UI's motion off.
function Render.SegmentGlide()
    local how = Enum and Enum.StatusBarInterpolation
    return how and (ns.Daylight.MotionOn() and how.ExponentialEaseOut or how.Immediate)
end

-- The segment's slanted end and ink line show while v, maybe secret, is any amount. glide: as the bar's own value takes it.
function Render.SegmentValue(s, v, glide)
    s.gate:SetValue(v, glide)
    s.edge:SetValue(v, glide)
end
end

-- == The incoming heal's looks ==
--
-- Daylight UI v2.8.2 DaylightUI_UnitFrames/HealLook.lua (gate, fitBar, arrowsOn, drive, ramp,
-- plainTip, paintTip, fitPaint, layArrows), reused under ledger 1.9bk for PenUltimate UI's square fill
-- edge: no wedge or lean. k.mirror: the fill grows from the right, and every piece is the exact mirror. Glow: two fit bars
-- that stop at full health, each with a fade along its fill; a gate at the heal's end carrying the
-- landing line and the tip; the overheal's spill past the body. Flow: arrows on the heal bars'
-- fills drifting by an animation from PenUltimate UI's Motion.xml (the game animates it; no Lua runs per
-- frame). A gate is a bar full with any heal and empty with none, so what it carries shows only
-- while a heal is on its way, with no read of the (maybe secret) amount.

Render.DRIFT = "PenUltimateUIDriftRight"
Render.DRIFT_LEFT = "PenUltimateUIDriftLeft"

local function healGate(frame, level)
    local g = Render.SignalBar(frame, level)
    g:SetStatusBarColor(1, 1, 1, 0)    -- look-ok: the gate's own fill stays clear; it only carries
    local fill = g:GetStatusBarTexture()
    local t = g:CreateTexture(nil, "OVERLAY")
    t:SetTexture(WHITE)
    t:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    g:Hide()
    return g, t
end

local function healFit(frame, level)
    local s = Render.SignalBar(frame, level)
    local t = s:CreateTexture(nil, "ARTWORK", nil, 1)
    t:SetTexture(WHITE)
    t:SetAllPoints(s:GetStatusBarTexture())
    s.fade = t
    s:Hide()
    return s
end

-- Arrows over a heal bar's fill, unsnapped so a slow drift does not jump. Without the drift
-- template (t.drift nil) they draw still.
local function healArrows(bar)
    local t = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    if t.SetSnapToPixelGrid then
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
    end
    t:SetAllPoints(bar:GetStatusBarTexture())
    t:Hide()
    return t
end

-- The drift of arrows t toward the fill's growth, each way made once: t.drift, nil without its template.
local function healDrift(t, mirror)
    local way = mirror and "left" or "right"
    t.drifts = t.drifts or {}
    if t.drifts[way] == nil then
        local ok, g = ns.Daylight.Guarded(t.CreateAnimationGroup, t, nil, mirror and Render.DRIFT_LEFT or Render.DRIFT)
        t.drifts[way] = ok and g and g.GetAnimations and g:GetAnimations() ~= nil and g or false
    end
    if t.drift and t.drift ~= t.drifts[way] then t.drift:Stop() end
    t.drift = t.drifts[way] or nil
end

-- Lays look k's two rooms on health bar health: the fit bars' and the line's ends with it, the tip's runs on past its full end. mirror:
-- the fill grows leftward. cut: whether the first room cuts what it holds.
function Render.HealRooms(k, health, mirror, cut)
    local ahead = Style.HEAL_LOOK.glow.ahead
    local function lay(room, left, right)
        room:ClearAllPoints()
        room:SetPoint("TOPLEFT", health, "TOPLEFT", left, 0)
        room:SetPoint("BOTTOMRIGHT", health, "BOTTOMRIGHT", right, 0)
    end
    lay(k.room, 0, 0)
    lay(k.tipRoom, mirror and -ahead or 0, mirror and 0 or ahead)
    k.room:SetClipsChildren(cut)
end

-- The look's pieces on frame at level, over health bar health and heal bars heals and others. Made once a look is picked.
--
-- After a hit the health glides to its new value while the heal takes its own at once, so the fit bars, the line and the tip are cut at
-- the health bar's end. The spill's gradient keeps its colors' own alpha, so a frame of its own shows and hides it.
function Render.HealLook(frame, level, health, heals, others)
    local k = {}
    for _, name in ipairs({ "room", "tipRoom" }) do
        k[name] = CreateFrame("Frame", nil, frame)
        k[name]:SetClipsChildren(true)
        k[name]:EnableMouse(false)
    end
    Render.HealRooms(k, health, false, true)
    k.fit, k.fitOther = healFit(k.room, level), healFit(k.room, level)
    k.spillGate = CreateFrame("Frame", nil, frame)
    k.spillGate:SetAllPoints(health)
    k.spillGate:SetFrameLevel(level)
    k.spill = k.spillGate:CreateTexture(nil, "ARTWORK", nil, 2)
    k.spill:SetTexture(WHITE)
    k.spill:Hide()
    k.lineGate, k.line = healGate(k.room, level)
    k.glowGate, k.glow = healGate(k.tipRoom, level)
    local tip = Media.Daylight("healTip")
    k.glow:SetTexture(tip or WHITE, "CLAMP", "CLAMP")
    k.tipOn = tip ~= nil
    k.glow:SetDrawLayer("OVERLAY", 0)
    k.line:SetDrawLayer("OVERLAY", 1)
    k.arrows, k.arrowsOther = healArrows(heals), healArrows(others)
    k.flowFile, k.flowLeft = Media.Daylight("healFlow"), Media.Daylight("healFlowLeft")
    return k
end

-- The look's pieces wear material m's angle, as the heal bars heals and others do.
function Render.HealClip(k, m, heals, others)
    Render.MaterialClip(m, k.fit, { k.fit.fade })
    Render.MaterialClip(m, k.spillGate, { k.spill })
    Render.MaterialClip(m, k.fitOther, { k.fitOther.fade })
    Render.MaterialClip(m, k.lineGate, { k.line })
    Render.MaterialClip(m, k.glowGate, { k.glow })
    Render.MaterialClip(m, heals, { k.arrows })
    Render.MaterialClip(m, others, { k.arrowsOther })
end

local function stillArrows(k)
    for _, t in ipairs({ k.arrows, k.arrowsOther }) do
        if t.drift then t.drift:Stop() end
    end
end

-- Starts the shown arrows over, or stops them with motion off (Daylight UI's drive).
function Render.HealDrive(k, motion)
    stillArrows(k)
    if k.look ~= "flow" or not motion then return end
    for _, t in ipairs({ k.arrows, k.arrowsOther }) do
        if t.drift and t:IsShown() then t.drift:Play() end
    end
end

-- Puts a look away.
function Render.HealAway(k)
    if not k then return end
    k.look = nil
    for _, s in ipairs({ k.fit, k.fitOther, k.lineGate, k.glowGate }) do s:Hide() end
    k.spill:Hide()
    stillArrows(k)
    k.arrows:Hide()
    k.arrowsOther:Hide()
end

-- A gate on the end of bar last's fill: width units wide, reaching ahead units past it. mirror: the fill grows leftward.
function Render.HealGate(g, last, width, ahead, mirror)
    local fill = last:GetStatusBarTexture()
    local lead = mirror and "LEFT" or "RIGHT"
    if mirror then ahead = -ahead end
    g:ClearAllPoints()
    g:SetPoint("TOP" .. lead, fill, "TOP" .. lead, ahead, 0)
    g:SetPoint("BOTTOM" .. lead, fill, "BOTTOM" .. lead, ahead, 0)
    g:SetWidth(width)
    g:SetReverseFill(mirror == true)
    g:Show()
end

-- A gradient along the heal's growth: c at alpha a at its start, b at its end.
local function ramp(t, c, a, b, mirror)
    if mirror then a, b = b, a end
    t:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], a), CreateColor(c[1], c[2], c[3], b))
end

local function plainTip(k)
    local l, g = k.cLine, k.cGlow
    k.line:SetVertexColor(l.r, l.g, l.b, l.a)
    k.glow:SetVertexColor(g.r, g.g, g.b, g.a)
    k.glow:SetShown(k.tipOn)
    k.spill:Hide()
    k.gold = nil
end

-- Paints the glow look: the fit bars clear with their fades from the health's edge (first: the
-- first bar's color, heal: the others'), the line and tip (Style.HealTipColors), the spill in gold.
function Render.HealGlowPaint(k, first, heal, tip)
    local G = Style.HEAL_LOOK.glow
    k.fit:SetStatusBarColor(first[1], first[2], first[3], 0)
    k.fitOther:SetStatusBarColor(heal[1], heal[2], heal[3], 0)
    ramp(k.fit.fade, first, G.from, G.to, k.mirror)
    ramp(k.fitOther.fade, heal, G.from, G.to, k.mirror)
    ramp(k.spill, tip.gold, G.spillFrom, G.spillTo, k.mirror)
    if k.mirror then k.glow:SetTexCoord(1, 0, 0, 1) else k.glow:SetTexCoord(0, 1, 0, 1) end
    k.cLine = CreateColor(tip.line[1], tip.line[2], tip.line[3], 1)
    k.cGlow = CreateColor(tip.glow[1], tip.glow[2], tip.glow[3], tip.tipAlpha)
    k.cGoldLine = CreateColor(tip.goldLine[1], tip.goldLine[2], tip.goldLine[3], 1)
    k.cGoldGlow = CreateColor(tip.gold[1], tip.gold[2], tip.gold[3], tip.tipAlpha)
    plainTip(k)
end

-- The tip by the client's "bigger than the health missing" flag (maybe secret), or nil when it
-- cannot be known: gold and the spill on an overheal, the heal's own color otherwise.
function Render.HealTip(k, over)
    if type(over) == "nil" then
        if k.gold then plainTip(k) end
        return
    end
    k.gold = true
    k.line:SetVertexColorFromBoolean(over, k.cGoldLine, k.cLine)
    k.glow:SetVertexColorFromBoolean(over, k.cGoldGlow, k.cGlow)
    k.spill:Show()
    k.spillGate:SetAlphaFromBoolean(over, 1, 0)
end

-- Paints the flow look: arrows tiled along each shown heal bar in its color, drifting one tile
-- in tile / speed seconds; the landing line lifted toward white.
function Render.HealFlowPaint(k, first, heal, split, line)
    local F = Style.HEAL_LOOK.flow
    local file = k.mirror and k.flowLeft or not k.mirror and k.flowFile or nil
    for i, t in ipairs({ k.arrows, k.arrowsOther }) do
        local c = i == 1 and first or heal
        healDrift(t, k.mirror)
        if file and t.file ~= file then
            t.file = file
            t:SetTexture(file, "REPEAT", "REPEAT")
        end
        t:SetHorizTile(true)
        t:SetVertTile(false)
        t:SetVertexColor(c[1], c[2], c[3], F.arrows)
        if t.drift then t.drift:GetAnimations():SetDuration(F.tile / F.speed) end
        t:SetShown(file ~= nil and (i == 1 or split))
    end
    k.line:SetVertexColor(line[1], line[2], line[3], F.lineAlpha)
    k.gold = nil
end

-- == Damage over time on a health bar (docs/tasks/target-extras.yaml) ==
--
-- After Daylight UI v3.0.4 DotsDraw.lua (behavior): the client compares, nothing here reads health. The veil is a bar of
-- the unit's most health filled with the damage left, hung from the moving edge of the fill and grown back into it. The
-- shade is drawn from that bar's fill, both ends leaning as the health's end does (as Render.PlateShade). The
-- skull rides the end of a bar SKULL_BAR long, of the unit's health now, inside a window its own size: it comes into the
-- window as the damage left reaches the health.

Render.SKULL_BAR = 10000

function Render.DotVeil(bar)
    local v = CreateFrame("Frame", nil, bar)
    v:SetAllPoints(bar)
    v:SetClipsChildren(true)
    v:EnableMouse(false)
    v.bar = Render.CarrierBar(v)
    v.shade, v.edge = Render.Solid(v.bar, "ARTWORK", 1), Render.Solid(v.bar, "OVERLAY")
    v.shade:SetAllPoints(v.bar:GetStatusBarTexture())
    v:Hide()
    return v
end

-- Hangs veil v on the fill of its bar, w units long, its end line edge units wide. mirror: the fill grows leftward. m: the material whose
-- slanted end the fill wears, or nil for an upright one.
function Render.DotVeilLay(v, fill, w, edge, mirror, m)
    local lead, back = mirror and "LEFT" or "RIGHT", mirror and "RIGHT" or "LEFT"
    local b, tex = v.bar, v.bar:GetStatusBarTexture()
    b:ClearAllPoints()
    b:SetPoint("TOP" .. lead, fill, "TOP" .. lead, 0, 0)
    b:SetPoint("BOTTOM" .. lead, fill, "BOTTOM" .. lead, 0, 0)
    b:SetWidth(w)
    b:SetReverseFill(not mirror)

    -- The printed end reaches a slant past the fill's own upright one, at its top or its foot.

    local top, foot, lean = 0, 0, 0
    if m then
        local lc, lt, rc, rt = Construct.Ends(m.laidCut, m.mirror, m.shape)
        local out = Geometry.Px(v, mirror and -lc or rc)
        local inward = rt
        if mirror then inward = lt end
        if inward then foot = out else top = out end
        lean = (top - foot) / Geometry.Px(v, m.laidH)
    end
    for i, x in ipairs({ top, foot, top, foot }) do v.shade:SetVertexOffset(i, x, 0) end
    local half = edge / 2 * math.sqrt(1 + lean * lean)
    if edge > 0 then
        Render.Angled(v.edge, tex, edge, lean, -1, "BOTTOM" .. back, foot + half, 0, false, "TOP" .. back, top + half, 0, false)
    end
    v.edge:SetShown(edge > 0)
end

function Render.KillSkull(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetClipsChildren(true)
    s:EnableMouse(false)
    s.bar = Render.CarrierBar(s)
    s.bar:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    s.icon = Render.TintedIcon(s.bar)
    s.icon:SetPoint("RIGHT", s.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    s:Hide()
    return s
end

-- Skull s z units, px screen pixels, square, in color c at alpha a.
function Render.KillSkullPaint(s, z, px, c, a)
    s:SetSize(z, z)
    s.bar:SetSize(Render.SKULL_BAR, z)
    s.icon:SetSize(z, z)
    Render.TintedIconPaint(s.icon, "kill", px, c, a)
    s.icon:SetShown(z > 0)
end

-- The ghost bar's two textures on bar (Daylight UI's look): the lost part in the fill's color
-- and an additive white lift over it, both under the bar's remaining fill (BORDER -2 and -1,
-- below the base at BORDER 0), so they show only past the fill's edge.
function Render.GhostParts(bar)
    local tex, lift = Render.Solid(bar, "BORDER", -2), Render.Solid(bar, "BORDER", -1)
    lift:SetBlendMode("ADD")
    return tex, lift
end

-- Colors a ghost from Style.GhostColors.
function Render.GhostPaint(tex, lift, g)
    Render.Paint(tex, g.color, g.alpha)
    lift:SetVertexColor(g.lift[1], g.lift[2], g.lift[3], g.liftAlpha)
end

-- Colors a ghost from a color curve's answer col (maybe secret) at g's alphas (Style.GhostColors).
function Render.GhostCurve(tex, lift, col, g)
    local r, gr, b = col:GetRGB()
    tex:SetVertexColor(r, gr, b, g.alpha)
    lift:SetVertexColor(g.lift[1], g.lift[2], g.lift[3], g.liftAlpha)
end

-- A status icon texture on parent (unit contract 4.8), over the body and under text.
function Render.StatusIcon(parent)
    return parent:CreateTexture(nil, "ARTWORK")
end

-- Gives t the icon key for n physical px (Media.Icon). Returns false, with the icon hidden, when the client refused the file, so
-- its placement is made again.
function Render.SetStatusIcon(t, key, n)
    local file, px, canvas = Media.Icon(key, n)
    if not file then return t:Hide() end
    if t:SetTexture(file, "CLAMP", "CLAMP", "TRILINEAR") == false then
        t:Hide()
        return false
    end
    t:SetTexCoord(0, px / canvas, 0, px / canvas)
    return true
end

-- A color's three tones on an icon's textures t.fill, t.light and t.dark, at alpha a.
function Render.Tones(t, c, a)
    local light, dark = Style.IconTones(c)
    Render.Paint(t.fill, c, a)
    Render.Paint(t.light, light, a)
    Render.Paint(t.dark, dark, a)
end

-- An icon in a color of its own (Media.ICON_TINTED) on parent, hidden: its tones under its lines.
function Render.TintedIcon(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:EnableMouse(false)
    for i, part in ipairs({ "fill", "light", "dark", "lines" }) do
        t[part] = t:CreateTexture(nil, "ARTWORK", nil, i - 1)
        t[part]:SetAllPoints(t)
    end
    t:Hide()
    return t
end

-- Paints t with icon key for n physical px, in color c, all at alpha a. exact: n is a size it has a file for, drawn texel for pixel.
-- bare: with no line round it.
function Render.TintedIconPaint(t, key, n, c, a, exact, bare)
    local file, px, canvas, tints = Media.Icon(key, n, bare)
    if t.file ~= file then
        t.file = file
        for part, name in pairs({ fill = tints.fill, light = tints.light, dark = tints.dark, lines = file }) do
            t[part]:SetTexture(name, "CLAMP", "CLAMP", exact and "NEAREST" or "TRILINEAR")
            t[part]:SetTexCoord(0, px / canvas, 0, px / canvas)
        end
    end
    t.icon = key
    Render.Tones(t, c, a)
    t.lines:SetVertexColor(1, 1, 1, a)    -- look-ok: the art's own colors
end

-- Draws frame to its own buffer while on, so it fades as one picture (DUI.Fade.Whole as behavior, for a frame Daylight UI must not
-- keep). Its layers are flattened first, or the client draws nothing. Such a frame shows at its own opacity, whatever holds it has.
function Render.Whole(frame, on)
    if on then
        frame:SetFlattensRenderLayers(true)
        frame:SetIsFrameBuffer(true)
    else
        frame:SetIsFrameBuffer(false)
        frame:SetFlattensRenderLayers(false)
    end
end

-- The pieces of a lean shell on frame btn, as Daylight UI's Style.Shell builds them for its Style.LayoutShell: the
-- outline and its corner caps while outline is set, and the shadow, their corners in Daylight UI's own art
-- (Style.SHELL_ART).
local SHELL_KEYS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOP", "BOTTOM", "LEFT", "RIGHT" }
function Render.LeanShell(btn, art, outline)
    local s = CreateFrame("Frame", nil, btn)
    s:SetAllPoints(btn)
    s:SetFrameLevel(math.max(0, btn:GetFrameLevel() - 1))
    s:EnableMouse(false)
    s.lean, s.border, s.shadow, s.fillet = true, {}, {}, {}
    s.slantFill, s.band, s.bandSlant, s.lineSlant, s.bandCap = {}, {}, {}, {}, {}
    local function piece(on, key, file, layer, sub)
        local t = on:CreateTexture(nil, layer, nil, sub)
        local c = art.CORNER_COORDS[key]
        if c then
            t:SetTexture(file, "CLAMP", "CLAMP")
            t:SetTexCoord(c[1], c[2], c[3], c[4])
        else
            t:SetTexture("Interface\\Buttons\\WHITE8x8") -- as Daylight UI spells it
        end
        return t
    end
    if outline then
        s.over = CreateFrame("Frame", nil, s)
        s.over:SetAllPoints(btn)
        s.over:SetFrameLevel(btn:GetFrameLevel() + 10)
        s.over:EnableMouse(false)
    end
    for i, key in ipairs(SHELL_KEYS) do
        if outline then
            s.border[key] = piece(s, key, art.CORNER, "BORDER", 0)
            if i <= 4 then s.fillet[key] = piece(s.over, key, art.FILLET, "OVERLAY", 6) end
        end
        s.shadow[key] = piece(s, key, art.SHADOW, "BACKGROUND", -8)
    end
    return s
end

-- == Aura buttons in Daylight UI's look (owner 2026-12-10; ledger 1.9bh) ==
--
-- PenUltimate UI's own code, matching Daylight UI's player aura icons (DaylightUI_UnitFrames/
-- Auras.lua v2.8.2 Auras.InitButton and dressBorder): the icon cropped to the button's aspect,
-- Daylight UI's inner shade, the clock sweep, the time on the top edge, the count at the bottom
-- right, and a debuff's square edge the client tints by dispel type. The client owns these
-- buttons, so every later change goes through PlayerAuras' after-restrictions queue.

-- The icon's crop for a w x h button: the art's rim off each side, and top and bottom cut so a
-- wide button never squashes it.
function Render.AuraCrop(w, h)
    local A = Style.AURA
    local span = A.crop * h / w
    return A.side, 1 - A.side, 0.5 - span / 2, 0.5 + span / 2
end

-- Builds a client aura button's parts: o { w, h, timeSize, countSize, buff, swipe, font, over }.
-- over: the time and count are made on a text layer over the cooldown (Render.AuraLift), because
-- the client refuses to reparent anything inside its aura buttons.
-- Returns { icon, shade, cd, time, count, edge, over }.
function Render.AuraParts(btn, o)
    local A = Style.AURA
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(Render.AuraCrop(o.w, o.h))
    local shade = btn:CreateTexture(nil, "ARTWORK", nil, 2)
    shade:SetAllPoints(icon)
    local file = Media.Daylight("innerShadow")
    if file then
        shade:SetTexture(file)
        shade:SetVertexColor(A.shade[1], A.shade[2], A.shade[3], 1)
    else
        shade:Hide()
    end
    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    Render.AuraSwipe(cd, o.swipe)
    cd:SetDrawEdge(false)
    if cd.SetDrawBling then cd:SetDrawBling(false) end
    cd:SetHideCountdownNumbers(true)
    cd:EnableMouse(false)
    local over
    if o.over then
        over = CreateFrame("Frame", nil, btn)
        over:SetAllPoints(btn)
        over:EnableMouse(false)
    end
    local home = over or btn
    local time = home:CreateFontString(nil, "OVERLAY")
    time:SetJustifyH("CENTER")
    time:SetPoint("CENTER", btn, "TOP", 0, 0)
    Render.Font(time, o.font, o.timeSize)
    Render.TextColor(time, Style.InkOf("VALUE") or A.time)
    local count = home:CreateFontString(nil, "OVERLAY")
    count:SetJustifyH("RIGHT")
    count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -A.countInset, A.countInset)
    Render.Font(count, o.font, o.countSize)
    local edge
    if not o.buff then
        edge = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
        edge:SetTexture(WHITE)
        edge:SetAllPoints(btn)
    end
    local parts = { icon = icon, shade = shade, cd = cd, time = time, count = count, edge = edge, over = over }
    if over then Render.AuraLift(btn, parts) end
    return parts
end

-- The plain equivalent of the client populating an icon, used in test mode.
function Render.AuraSample(parts, sample)
    parts.icon:SetTexture(Media.AURA_SAMPLE[sample.icon])
    parts.time:SetText(sample.time)
    parts.count:SetText(sample.count or "")
end

-- The clock sweep on or off: elapsed time shades the icon, in c { r, g, b } at alpha a, black at
-- Style.AURA.swipeAlpha when left out.
function Render.AuraSwipe(cd, on, c, a)
    cd:SetDrawSwipe(on == true)
    if not on then return end
    local A = Style.AURA
    c = c or A.swipe
    cd:SetSwipeTexture(WHITE)
    cd:SetSwipeColor(c[1], c[2], c[3], a or A.swipeAlpha)
    cd:SetReverse(true)
end

-- A cooldown Daylight UI made with no sweep, given back as made: sweep off, not reversed.
function Render.AuraSwipeBack(cd)
    cd:SetDrawSwipe(false)
    cd:SetReverse(false)
end

-- A hard drop shadow under a button (Study 041-A B): one flat texture at the bottom of its
-- BACKGROUND layer, made on first use and kept on the button.
local drops = setmetatable({}, { __mode = "k" })

function Render.AuraDrop(btn)
    local t = drops[btn]
    if not t then
        t = Render.Solid(btn, "BACKGROUND", -8)
        drops[btn] = t
    end
    return t
end

-- The drop laid out and colored: o { color, alpha, spread, drop } in physical px, spread past each
-- side and drop down. Alpha 0 hides it.
function Render.AuraDropPaint(btn, o)
    local t = Render.AuraDrop(btn)
    local s, d = Geometry.Px(btn, o.spread or 0), Geometry.Px(btn, o.drop or 0)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", btn, "TOPLEFT", -s, s - d)
    t:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", s, -s - d)
    Render.Paint(t, o.color, o.alpha)
    t:SetShown((o.alpha or 0) > 0)
end

-- The drop hidden, when the button has one.
function Render.AuraDropAway(btn)
    local t = drops[btn]
    if t then t:Hide() end
end

-- Whether btn has a drop made.
function Render.AuraDropOf(btn) return drops[btn] end

-- Text sizes on a built button's parts, with the ink's outline (Render.AuraInk) kept.
function Render.AuraText(parts, font, timeSize, countSize)
    local style = { outline = parts.inkOutline or "" }
    Render.Font(parts.time, font, timeSize, style)
    Render.Font(parts.count, font, countSize, style)
end

-- The time and stack ink. look.quiet: its ink color, opacity and outline; otherwise Daylight UI's
-- look (the time in the VALUE ink, the count white, no outline).
function Render.AuraInk(parts, look, font, timeSize, countSize)
    local q = look.quiet
    parts.inkOutline = q and q.outline or ""
    Render.AuraText(parts, font, timeSize, countSize)
    if q then
        Render.TextColor(parts.time, q.ink, q.inkAlpha)
        Render.TextColor(parts.count, q.ink, q.inkAlpha)
        return
    end
    Render.TextColor(parts.time, Style.InkOf("VALUE") or Style.AURA.time)
    Render.TextColor(parts.count, { 1, 1, 1 })
end

-- The time's color options for SetDurationText under look.quiet with expire on: a color curve
-- the client reads on the time left, warn up to warnAt seconds and the ink after it. Nothing
-- reads the aura's time. nil without curves, or with expire off.
local timeCurves = {}
function Render.AuraTimeColor(look)
    local q = look and look.quiet
    if not (q and q.expire) then return nil end
    local prop = rawget(_G, "Enum") and Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration
    local CU = rawget(_G, "C_CurveUtil")
    if prop == nil or not (CU and CU.CreateColorCurve and CreateColor) then return nil end
    local w, k, at = q.warn, q.ink, q.warnAt
    local id = table.concat({ w[1], w[2], w[3], k[1], k[2], k[3], q.inkAlpha, at }, ":")
    if timeCurves[id] == nil then
        timeCurves[id] = false
        local ok, c = ns.Daylight.Guarded(CU.CreateColorCurve)
        if ok and c then
            if Enum.LuaCurveType and c.SetType then ns.Daylight.Guarded(c.SetType, c, Enum.LuaCurveType.Linear) end
            c:AddPoint(0, CreateColor(w[1], w[2], w[3], q.inkAlpha))
            c:AddPoint(at, CreateColor(w[1], w[2], w[3], q.inkAlpha))
            c:AddPoint(at + 0.01, CreateColor(k[1], k[2], k[3], q.inkAlpha))
            timeCurves[id] = c
        end
    end
    local c = timeCurves[id]
    return c and { curve = c, property = prop } or nil
end

-- Hands tex to the client to tint by the aura's dispel type (customDispelColorMap colors, key to
-- { r, g, b }; noType for an aura without a type). o: helpful (a buff the client marks stealable
-- or purgeable), harmful (a debuff), withoutType. True when the client took it.
local dispelAssets

local function handTint(btn, tex, colors, noType, o)
    local E = rawget(_G, "Enum")
    local styles = E and E.CustomAuraButtonDispelTypeTextureStyle
    if not (btn.AddDispelTypeTexture and styles and styles.CustomAsset and CreateColor) then return false end
    local steal = E.CustomAuraButtonDispelTypeStealableFilter
    if o.helpful and not steal then return false end
    local assets, tints = {}, {}
    dispelAssets = dispelAssets or {}
    for key, c in pairs(colors) do
        dispelAssets[key] = dispelAssets[key] or { asset = WHITE }
        assets[key] = dispelAssets[key]
        tints[key] = CreateColor(c[1], c[2], c[3], 1)
    end
    if noType then
        dispelAssets.None = dispelAssets.None or { asset = WHITE }
        assets.None, tints.None = dispelAssets.None, CreateColor(noType[1], noType[2], noType[3], 1)
    end
    local ok = ns.Daylight.Guarded(btn.AddDispelTypeTexture, btn, tex, { showWhenHarmful = o.harmful == true,
        showWhenHelpful = o.helpful == true, showWithoutDispelType = o.withoutType == true,
        stealableFilter = o.helpful and steal.Stealable or nil, style = styles.CustomAsset,
        customDispelAssetMap = assets, customDispelColorMap = tints })
    return ok == true
end

-- The same for one texture of another file's (AuraPaper).
function Render.DispelTint(btn, tex, colors, noType, o) return handTint(btn, tex, colors, noType, o) end

-- The level of f, or nil when the client keeps it from us.
local function levelOf(f)
    local level = f and f.GetFrameLevel and f:GetFrameLevel()
    if type(level) == "number" and not secret(level) then return level end
    return nil
end

-- The text layer (parts.over) stood over the cooldown's sweep and the rim and halo layers, as
-- Daylight UI's Style.OverSweep holds its aura texts. Only the layer's level moves; the texts
-- never change parent, which the client refuses inside its aura buttons.
function Render.AuraLift(btn, parts)
    local B = levelOf(btn)
    if not (B and parts.over) then return end
    parts.over:SetFrameLevel(math.max(B + 1, levelOf(parts.cd) or B + 1) + 1)
end

-- A text layer on btn made after the fact, for a button whose texts were made under its sweep:
-- { over, time, count }, the two texts in the font and color of time and count. The client
-- writes into a text as it takes it, so each needs a font first.
function Render.AuraTextLayer(btn, time, count)
    local over = CreateFrame("Frame", nil, btn)
    over:SetAllPoints(btn)
    over:EnableMouse(false)
    local L = { over = over }
    for key, from in pairs({ time = time, count = count }) do
        local fs = over:CreateFontString(nil, "OVERLAY")
        local file, size, flags = from:GetFont()
        if secret(file) or secret(size) or secret(flags) or type(file) ~= "string" or type(size) ~= "number" then
            file, size, flags = Media.FALLBACK_FONT, 12, ""
        end
        fs:SetFont(file, size, flags)
        local r, g, b, a = from:GetTextColor()
        if not (secret(r) or secret(g) or secret(b) or secret(a)) then fs:SetTextColor(r, g, b, a) end
        L[key] = fs
    end
    return L
end

-- A child of btn for a client-tinted piece: its alpha is the piece's opacity, since the client
-- sets a handed texture's own alpha.
local function quietLayer(btn)
    local layer = CreateFrame("Frame", nil, btn)
    layer:SetAllPoints(btn)
    layer:EnableMouse(false)
    return layer
end

-- Four strips on layer round btn, from inner to outer px past its edge (negative: inside it).
-- No corner is painted twice.
local function band(layer, strips, btn, inner, outer)
    for i = 1, 4 do
        strips[i] = strips[i] or Render.Solid(layer, "BORDER")
        strips[i]:ClearAllPoints()
    end
    local a, b = inner, outer
    local s = strips
    s[1]:SetPoint("TOPLEFT", btn, "TOPLEFT", -b, b); s[1]:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", b, a)
    s[2]:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", -b, -a); s[2]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", b, -b)
    s[3]:SetPoint("TOPLEFT", btn, "TOPLEFT", -b, a); s[3]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMLEFT", -a, -a)
    s[4]:SetPoint("TOPLEFT", btn, "TOPRIGHT", a, a); s[4]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", b, -a)
end

-- Hands strips to the client with tint options o; true when it took any. A refused strip hides.
local function handBand(btn, strips, colors, noType, o)
    local took = false
    for i = 1, 4 do
        strips[i]:Show()
        if handTint(btn, strips[i], colors, noType, o) then
            took = true
        else
            strips[i]:Hide()
        end
    end
    return took
end

-- Study 041-B R1 B Quiet Helpful on a client aura button (Style.AURA.quiet; PlayerAuras.lookOf
-- builds look). The shadow and an ordinary buff's graphite are plain textures on the button
-- under the icon. The dispel and purge rim (in the border) and the halo (outside it) are strips
-- handed to the client, which tints each from the aura's dispel type and shows it only where it
-- applies: on a buff the client marks purgeable, on any debuff (look.colors), and the halo where
-- parts.halo names one ("harmful": a group of debuffs you can dispel; "helpful": buffs you can
-- purge). Each stands on its own layer one level over the button, so it clears the health bar
-- under a row moved over the body and its opacity is the layer's. The time and count stand on
-- their text layer over those and the cooldown (Render.AuraLift).
-- Returns handed (anything handed to the client) and rim (the quiet rim stands for the debuff's
-- edge, so Render.AuraBorder hides it).
function Render.AuraQuiet(btn, parts, look)
    local q, Q = parts.quiet, look.quiet
    if not q then
        q = { shadow = Render.Solid(btn, "BACKGROUND", -8), rims = {}, strips = {} }
        if not parts.edge then
            q.base = Render.Solid(btn, "BACKGROUND", 0)
            q.base:SetAllPoints(btn)
        end
        q.rim = quietLayer(btn)
        if parts.halo then q.ring = quietLayer(btn) end
        parts.quiet = q
    end
    local u = function(n) return Geometry.Px(btn, n) end

    local B = levelOf(btn)
    if B then
        q.rim:SetFrameLevel(B + 1)
        if q.ring then q.ring:SetFrameLevel(B + 1) end
    end
    Render.AuraLift(btn, parts)

    local side, drop = u(Q.shadowSide), u(Q.shadowPx)
    q.shadow:ClearAllPoints()
    q.shadow:SetPoint("TOPLEFT", btn, "TOPLEFT", -side, -drop)
    q.shadow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", side, -(drop + side))
    Render.Paint(q.shadow, Q.shadowColor, Q.shadowAlpha)
    q.shadow:SetShown(Q.shadow == true and Q.shadowAlpha > 0)

    local rim = look.px > 0
    if q.base then
        Render.Paint(q.base, Q.edge, Q.edgeAlpha)
        q.base:SetShown(rim)
    end

    -- The rim: a buff's on the purgeable ones in look.dispel (an untyped one in Magic's color),
    -- a debuff's on every one in look.colors (an untyped one in look.noType).
    local colors, noType, o
    if q.base then
        colors, noType, o = look.dispel, look.dispel and look.dispel.Magic, { helpful = true, withoutType = true }
    else
        colors, noType, o = look.colors, look.noType, { harmful = true, withoutType = true }
    end
    local owned = colors ~= nil and (not rim or Q.rimAlpha <= 0)
    local handed = false
    if colors and rim and Q.rimAlpha > 0 then
        band(q.rim, q.rims, btn, -u(look.px), 0)
        handed = handBand(btn, q.rims, colors, noType, o)
        owned = handed
    end
    q.rim:SetAlpha(Q.rimAlpha)
    q.rim:SetShown(handed)

    local halo, tints = parts.halo, look.dispel
    local ring = Q.halo == true and halo ~= nil and tints ~= nil and Q.haloAlpha > 0 and Q.haloPx > 0
    local took = false
    if ring then
        local g = u(Q.haloGap)
        band(q.ring, q.strips, btn, g, g + u(Q.haloPx))
        local harmful = halo == "harmful"
        took = handBand(btn, q.strips, tints, not harmful and tints.Magic or nil,
            { harmful = harmful, helpful = not harmful, withoutType = not harmful })
    end
    if q.ring then
        q.ring:SetAlpha(Q.haloAlpha)
        q.ring:SetShown(took)
    end
    return handed or took, owned
end

-- The border: the icon inset px on every side. look.quiet draws Render.AuraQuiet; otherwise
-- Daylight UI's look: a debuff's edge in color c, or registered with the client to take its
-- dispel type's color from colors (Style.AURA keys to { r, g, b }); a buff's outline (four
-- edges, made once) in c. noType: the color of a debuff with no type.
function Render.AuraBorder(btn, parts, look)
    local px = Geometry.Px(btn, look.px)
    parts.icon:ClearAllPoints()
    parts.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", px, -px)
    parts.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -px, px)
    if btn.ClearDispelTypeTextures and (parts.dispel or parts.handed) then btn:ClearDispelTypeTextures() end
    parts.dispel, parts.handed = nil, nil
    local edge = parts.edge
    if look.quiet then
        for _, t in ipairs(parts.outline or {}) do t:Hide() end
        local handed, rim = Render.AuraQuiet(btn, parts, look)
        parts.handed = handed or nil
        if not edge then return end
        if rim then
            edge:Hide()
            return
        end
    else
        local q = parts.quiet
        if q then
            q.shadow:Hide()
            q.rim:Hide()
            if q.ring then q.ring:Hide() end
            if q.base then q.base:Hide() end
        end
        if parts.over then Render.AuraLift(btn, parts) end
    end
    if edge then
        edge:SetShown(look.px > 0)
        local c = look.edge
        edge:SetVertexColor(c[1], c[2], c[3], 1)
        parts.dispel = look.colors ~= nil and Render.DispelEdge(btn, edge, look.colors, look.noType) or nil
        return
    end
    local out = parts.outline
    if not out then
        out = {}
        for i = 1, 4 do out[i] = Render.Solid(btn, "OVERLAY", 7) end
        parts.outline = out
    end
    out[1]:ClearAllPoints(); out[1]:SetPoint("TOPLEFT", btn, "TOPLEFT"); out[1]:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", 0, -px)
    out[2]:ClearAllPoints(); out[2]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT"); out[2]:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, px)
    out[3]:ClearAllPoints(); out[3]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -px); out[3]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMLEFT", px, px)
    out[4]:ClearAllPoints(); out[4]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, -px); out[4]:SetPoint("BOTTOMLEFT", btn, "BOTTOMRIGHT", -px, px)
    local c, a = look.edge, look.alpha or 1
    for i = 1, 4 do
        out[i]:SetVertexColor(c[1], c[2], c[3], a)
        out[i]:SetShown(look.px > 0)
    end

    -- The buff border glow on a plain buff border (Daylight UI v2.8.2 ShellGlow.lua Glow.Lit and
    -- Style.PaintShellColors, reused under ledger 1.9bk): the border itself lit in the glow's
    -- two ends at full strength, swept across the top and bottom. An icon's lean shell has no halo.

    local lit = look.lit
    if not lit or look.px <= 0 then return end
    local lo, hi = lit[1], lit[2]
    out[3]:SetVertexColor(lo[1], lo[2], lo[3], 1)
    out[4]:SetVertexColor(hi[1], hi[2], hi[3], 1)
    for i = 1, 2 do
        if lo == hi then
            out[i]:SetVertexColor(lo[1], lo[2], lo[3], 1)
        else
            out[i]:SetGradient("HORIZONTAL", CreateColor(lo[1], lo[2], lo[3], 1), CreateColor(hi[1], hi[2], hi[3], 1))
        end
    end
end

-- Hands edge to the client to tint by the aura's dispel type, through the game's custom asset
-- style with colors (key to { r, g, b }; "None" is a debuff without a type). Returns true when
-- the client took it.
function Render.DispelEdge(btn, edge, colors, noType)
    return handTint(btn, edge, colors, noType, { harmful = true, withoutType = true })
end

-- Study 041-C B Quiet Helpful on a Party or Raid aura button (docs/tasks/p2-group-auras.yaml).
-- A drop shadow and a backing go under the icon, a buff's outline over its edge, and the time
-- and stack texts take the ink. A debuff's edge is the client's and is left alone. o: { buff,
-- time, count, shell } (shell: Daylight UI's buff outline frame, hidden while the look is on).
-- The shadow and backing draw as set, over a neighbor's tile too. q keeps the layers this made,
-- which look nil hides. o.base { file, flags, ink } is the texts' own font, outline and time color,
-- read by the caller at this dressing: they take it where the look sets none, and with look nil.
-- Run only while the button is not locked, at the button's final scale.
local COUNT_INK = { 1, 1, 1 }
local function inkOf(fs, look, own)
    if not fs then return end
    local c = look and look.ink.color or own
    fs:SetTextColor(c[1], c[2], c[3], look and look.ink.alpha or 1)
end

-- The ink's font and outline on a client-drawn text, at the size it has. look.ink.font is a font
-- key (Media.GENERAL is base's font) and look.ink.outline "general" is base's flags. A text given a
-- font here keeps it over a font object set later, so from then on (q.faced) it is always written.
local function fontOf(q, fs, look, base)
    if not fs then return end
    local key, outline = look and look.ink.font, look and look.ink.outline
    local toFile = key and key ~= Media.GENERAL and Media.FontFile(key) or nil
    local toFlags = outline and outline ~= "general" and outline or nil
    q.faced = q.faced or {}
    if not (toFile or toFlags or q.faced[fs]) then return end
    local file, size, flags = fs:GetFont()
    if secret(file) or secret(size) or secret(flags) or type(file) ~= "string" or type(size) ~= "number" then return end
    toFile, toFlags = toFile or base.file or file, toFlags or base.flags or flags
    if file ~= toFile or flags ~= toFlags then fs:SetFont(toFile, size, toFlags) end
    q.faced[fs] = true
end

local function textOf(q, o, look)
    inkOf(o.time, look, o.base.ink or COUNT_INK)
    inkOf(o.count, look, COUNT_INK)
    fontOf(q, o.time, look, o.base)
    fontOf(q, o.count, look, o.base)
end

-- The outline's width in btn's units: the set size in whole px.
local function outlinePx(btn, size) return Geometry.Px(btn, size) end

function Render.GroupAuraLook(btn, q, o, look)
    if not look then
        if q.shadow then q.shadow:Hide() end
        if q.back then q.back:Hide() end
        for _, t in ipairs(q.outline or {}) do t:Hide() end
        textOf(q, o, nil)
        if q.shell and q.shellAlpha then q.shell:SetAlpha(q.shellAlpha) end
        return
    end
    local s, d = Geometry.Px(btn, look.shadow.size), Geometry.Px(btn, look.shadow.drop)
    q.shadow = q.shadow or Render.Solid(btn, "BACKGROUND", -7)
    q.shadow:ClearAllPoints()
    q.shadow:SetPoint("TOPLEFT", btn, "TOPLEFT", -s, -d)
    q.shadow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", s, -(d + s))
    Render.Paint(q.shadow, look.shadow.color, look.shadow.alpha)
    q.shadow:SetShown(look.shadow.alpha > 0)
    local b = Geometry.Px(btn, look.back.size)
    q.back = q.back or Render.Solid(btn, "BACKGROUND", -6)
    q.back:ClearAllPoints()
    q.back:SetPoint("TOPLEFT", btn, "TOPLEFT", -b, b)
    q.back:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", b, -b)
    Render.Paint(q.back, look.back.color, look.back.alpha)
    q.back:SetShown(look.back.alpha > 0)
    if o.buff then
        local px = outlinePx(btn, look.edge.size)
        local out = q.outline
        if not out then
            out = {}
            for i = 1, 4 do out[i] = Render.Solid(btn, "OVERLAY", 7) end
            q.outline = out
        end
        for _, t in ipairs(out) do t:ClearAllPoints() end
        out[1]:SetPoint("TOPLEFT", btn, "TOPLEFT"); out[1]:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", 0, -px)
        out[2]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT"); out[2]:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, px)
        out[3]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -px); out[3]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMLEFT", px, px)
        out[4]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, -px); out[4]:SetPoint("BOTTOMLEFT", btn, "BOTTOMRIGHT", -px, px)
        for _, t in ipairs(out) do
            Render.Paint(t, look.edge.color, look.edge.alpha)
            t:SetShown(px > 0 and look.edge.alpha > 0)
        end
        if o.shell then
            if q.shell ~= o.shell then
                local a = o.shell:GetAlpha()
                if secret(a) then a = 1 end
                q.shell, q.shellAlpha = o.shell, a
            end
            o.shell:SetAlpha(0)
        end
    end
    textOf(q, o, look)
end

-- The client sets a registered texture's alpha itself. Give each piece
-- its own parent for opacity and anchor that parent to plain geometry.
local function cueLayer(owner, area, level)
    local layer = CreateFrame("Frame", nil, owner)
    layer:SetAllPoints(area)
    layer:SetFrameLevel(level)
    layer:EnableMouse(false)
    return layer
end

-- Four strips outside the square. No corner is painted twice, and the
-- whole colored face remains visible even with a thick outline.
local function cueRim(p, layer, w, look)
    local function edge(i, a, b, x, y, right, bottom)
        local t = p[i] or Render.Solid(layer)
        p[i] = t
        t:SetPoint("TOPLEFT", layer, a, x, y)
        t:SetPoint("BOTTOMRIGHT", layer, b, right, bottom)
        Render.Paint(t, look.edge, look.alpha)
    end
    edge(1, "TOPLEFT", "TOPRIGHT", -w, w, w, 0)
    edge(2, "BOTTOMLEFT", "BOTTOMRIGHT", -w, 0, w, -w)
    edge(3, "TOPLEFT", "BOTTOMLEFT", -w, 0, 0, 0)
    edge(4, "TOPRIGHT", "BOTTOMRIGHT", 0, 0, w, 0)
end

-- Called in initializeFrame or after restrictions lift. Only plain
-- samples supply a type. On a live button the client chooses both inks.
function Render.DispelCue(owner, d, p, sample)
    local look = d.look
    if not p then
        p = { face = cueLayer(owner, d.square, d.level + 3), rim = cueLayer(owner, d.square, d.level + 2) }
        p.square = Render.Solid(p.face)
        p.square:SetAllPoints(p.face)
    elseif p.registered then
        if not ns.Daylight.Guarded(owner.ClearDispelTypeTextures, owner) then return p end
    end
    local function color(t, palette)
        if sample then
            Render.Paint(t, palette[sample])
            return true
        end
        return Render.DispelEdge(owner, t, palette)
    end
    local colored = color(p.square, look.square.colors)
    p.registered = not sample and colored
    p.face:SetAlpha(look.square.alpha)
    p.face:SetShown(colored)
    local rim = colored and d.rimWidth > 0 and look.rim.alpha > 0
    p.rim:SetShown(rim)
    if rim then cueRim(p, p.rim, d.rimWidth, look.rim) end
    if colored and look.tint then
        if not p.wash then
            p.wash = cueLayer(owner, d.tint, d.level + 1)
            p.tint = Render.Solid(p.wash)
            p.tint:SetAllPoints(p.wash)
        end
        p.wash:SetAlpha(look.tint.alpha)
        p.wash:SetShown(color(p.tint, look.tint.colors))
    elseif p.wash then
        p.wash:Hide()
    end
    return p
end


-- == Enemy nameplate pieces on Daylight UI's health bar (docs/tasks/p2-plates.yaml) ==
--
-- Five textures PenUltimate UI adds to a Daylight UI plate's health bar. The well covers the bar and
-- its empty part (BORDER 7). The face, the tapped face and the veil sit over the fill and its
-- class layers and stops (ARTWORK 2), under Daylight UI's threat light (3) and execute fill (4).
-- The hatch tiles over the face (ARTWORK 3). The ghost lies over the well and under Daylight
-- UI's fill (ARTWORK -1), so it shows only past the fill's edge. The faces and the veil anchor
-- to the fill texture, the ghost to its helper's, so they follow a secret value with no width
-- read. Made once per bar; Daylight UI's own textures are never touched.

--
-- The pieces, the class layers and the printed layers (Ink.Print) are cut to the body's two slanted
-- ends, so t is a shell (angleMask) and a material to Ink.Print. The printed layers' frames are
-- host's children.

do
function Render.PlatePieces(bar, host)
    local fill = bar:GetStatusBarTexture()
    local t = { bar = bar, host = bar, fill = fill, printHost = host, mirror = true, leaned = {} }
    t.well = bar:CreateTexture(nil, "BORDER", nil, 7)
    t.well:SetTexture(WHITE)
    t.well:SetAllPoints(bar)
    t.face = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    t.face:SetTexture(WHITE)
    t.tap = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    t.tap:SetTexture(WHITE)
    t.tap:SetAllPoints(t.face)
    t.veil = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    t.veil:SetTexture(WHITE)
    t.hatch = bar:CreateTexture(nil, "ARTWORK", nil, 3)
    t.hatch:SetTexture(Media.SHAPES.hatch, "REPEAT", "REPEAT")
    if t.hatch.SetHorizTile then
        t.hatch:SetHorizTile(true)
        t.hatch:SetVertTile(true)
    end
    t.hatch:SetAllPoints(t.face)
    t.ghost = bar:CreateTexture(nil, "ARTWORK", nil, -1)
    t.ghost:SetTexture(WHITE)

    -- The ghost's and the hatch's leaning ends can pass the bar's, where the angle masks repeat their soft edge.

    t.inside = bar:CreateMaskTexture()
    t.inside:SetTexture(WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    t.inside:SetAllPoints(bar)
    t.ghost:AddMaskTexture(t.inside)
    t.past = CreateFrame("Frame", nil, host)
    t.past:SetClipsChildren(true)
    t.past:EnableMouse(false)
    local function worn() return { t.well, t.face, t.tap, t.veil, t.hatch, t.ghost } end
    t.masks = { angleMask(bar, bar, worn(), true), angleMask(t.past, bar, {}, true) }
    t.tails = { angleMask(bar, bar, worn(), false), angleMask(t.past, bar, {}, false) }
    Render.PlateAway(t)
    return t
end

-- The shade over the part of the fill the player's damage over time will still take, with a line where that ends:
-- from the damage bar's own fill (damage), its two ends leaning as the printed fill's end does (t.endCut), cut to the
-- body's ends. Its frame is hidden.
function Render.PlateShade(t, damage)
    local f = CreateFrame("Frame", nil, t.printHost)
    f:SetAllPoints(t.bar)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    f:Hide()
    local d = { frame = f, damage = damage:GetStatusBarTexture(), fill = Render.Solid(f, "ARTWORK", 1), line = Render.Solid(f, "ARTWORK", 2) }
    d.fill:SetAllPoints(d.damage)
    Render.MaterialClip(t, f, { d.fill, d.line }, true)
    return d
end

-- A flat band drawn from the fill of source, one of Daylight UI's bars past the health fill, in that bar's color: its two
-- ends lean as the printed fill's end does, cut to the body's ends. It hangs on source, so it shows with it.
function Render.PlateBand(t, source)
    local f = CreateFrame("Frame", nil, source)
    f:SetAllPoints(t.bar)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    local d = { frame = f, fill = Render.Solid(f, "ARTWORK", 1) }
    d.fill:SetAllPoints(source:GetStatusBarTexture())
    d.fill:SetVertexColor(source:GetStatusBarColor())
    Render.MaterialClip(t, f, { d.fill }, true)
    return d
end

-- Colors shade d. The channels may be secret.
function Render.PlateShadeColor(d, r, g, b, a) d.fill:SetVertexColor(r, g, b, a) end

-- Whether mask mk is one Render.PlateCut puts on.
function Render.PlateCuts(t, mk) return mk == t.masks[1] or mk == t.tails[1] end

-- Cuts tex, a texture of Daylight UI's on the plate's bar, to the body's ends as the pieces are (on), or gives it back
-- whole. False when the client refused. The client raises an error at a fourth mask, and Daylight UI puts up to two of
-- its own on tex, the fill's moving end first. So tex wears two at most after a cut, the end the fill starts from
-- first (reverse: the bars fill from the right), and there is room for one more until the cut is taken off.
function Render.PlateCut(t, tex, on, reverse)
    local first, second = t.tails[1], t.masks[1]
    if reverse then first, second = second, first end
    local ok = true
    for i = 1, 2 do
        local mk = i == 1 and first or second
        if wearing(tex, mk) ~= on and not (on and tex:GetNumMaskTextures() >= 2) and not turnMask(tex, mk, on) then ok = false end
    end
    return ok
end

-- Moves the corners of tex, whose upright ends stand on the fill's end or behind it, to the lean of the printed end.
-- unit: a px in the bar's units.
local function leanEnds(t, tex, reverse, unit)
    local lean = (t.endCut or 0) * unit
    local top, bottom = reverse and 0 or lean, reverse and -lean or 0
    if t.low then top, bottom = reverse and -lean or 0, reverse and 0 or lean end
    local last = t.leaned[tex]
    if last and last[1] == top and last[2] == bottom then return top, bottom end
    t.leaned[tex] = { top, bottom }
    tex:SetVertexOffset(1, top, 0)
    tex:SetVertexOffset(2, bottom, 0)
    tex:SetVertexOffset(3, top, 0)
    tex:SetVertexOffset(4, bottom, 0)
    return top, bottom
end

-- Lays shade d on pieces t, painted before it. h: the body's height in px; line { color, alpha, size in px }.
function Render.PlateShadePaint(t, d, h, reverse, line)
    local unit = Geometry.Px(t.bar, 1)
    if d.cut == t.endCut and d.h == h and d.reverse == reverse and d.unit == unit then return end
    d.cut, d.h, d.reverse, d.unit = t.endCut, h, reverse, unit
    local top, bottom = leanEnds(t, d.fill, reverse, unit)
    local side, thick, lean = reverse and "RIGHT" or "LEFT", line.size * unit, (top - bottom) / (h * unit)
    local half = thick / 2 * math.sqrt(1 + lean * lean)
    Render.Angled(d.line, d.damage, thick, lean, -1, "BOTTOM" .. side, bottom + half, 0, false, "TOP" .. side, top + half, 0, false)
    d.line:SetVertexColor(line.color[1], line.color[2], line.color[3], line.alpha)
end

-- Leans tex, a texture between a fill's end and a place past it, as the printed end of pieces t does, painted before it (on), or gives it
-- upright ends again.
function Render.PlateLean(t, tex, on, reverse)
    if on then return leanEnds(t, tex, reverse, Geometry.Px(t.bar, 1)) end
    t.leaned[tex] = nil
    for i = 1, 4 do tex:SetVertexOffset(i, 0, 0) end
end

-- Colors the fill of pieces t, painted before it, in one color alone. The channels may be secret.
function Render.PlateFlat(t, r, g, b, a)
    local p = t.print
    t.face:SetVertexColor(r, g, b, a)
    p.end_:SetVertexColor(r, g, b, a)
    p.fade:SetVertexColor(r, g, b, a * (p.fadeAlpha or 1))
end

-- Lays band d on pieces t, painted before it. unit: a px in the bar's units.
function Render.PlateBandPaint(t, d, reverse, unit)
    leanEnds(t, d.fill, reverse, unit)
end

-- The room past the fill's free end, which holds the printed layers there.
local function platePast(t, reverse)
    if t.reverse == reverse then return end
    t.reverse = reverse
    local L, R = reverse and "RIGHT" or "LEFT", reverse and "LEFT" or "RIGHT"
    t.past:ClearAllPoints()
    t.past:SetPoint("TOP" .. L, t.fill, "TOP" .. R, 0, 0)
    t.past:SetPoint("BOTTOM" .. R, t.bar, "BOTTOM" .. R, 0, 0)
end

-- A color object at either end is drawn flat, lo's color: the client takes no secret in a gradient.
local function plateGradient(tex, lo, hi, a)
    if lo.GetRGB or hi.GetRGB then
        Render.Paint(tex, lo, a)
    elseif CreateColor then
        tex:SetVertexColor(1, 1, 1, 1)
        tex:SetGradient("HORIZONTAL", CreateColor(lo[1], lo[2], lo[3], a), CreateColor(hi[1], hi[2], hi[3], a))
    else
        tex:SetVertexColor(lo[1], lo[2], lo[3], a)
    end
end

-- Paints pieces t from o:
--   top     units from the fill's top where the face starts (0: the whole fill).
--   veil    false while the fill is held clear (Plates.lua); else the veil covers the fill above
--           the face
--   well    { color, alpha }
--   w, h    the body in px, scale px per reference px, cut its ends' slant in reference px (nil: square); both
--           ends lean the same way
--   left, right  each end's own slant in px instead of cut: how far it leans as "/", below 0 as "\", 0 square
--   reverse the fill grows from the right
--   comic   the printed layers (Ink.Print) over a face that starts at the fill's top, or nil. A
--           secret tapped answer leaves out those past the fill, which take the face's own color.
--   face    { lo, hi, solid, alpha, file, tapLo, tapHi, tapFlag }: a left to right gradient along the
--           fill, over its bar texture (flat without file); solid: lo all over.
--           tapFlag is a secret tapped answer. Then the tapped face draws tapLo to tapHi and the
--           client shows one face from the flag; each keeps its own gradient.
--           With a hidden class's color as hi, the class layers (Render.ClassLayers) stand in for
--           the face, from lo, or the class pair's own start when lo is hidden too.
--   hatch   { color, alpha } or nil: lines over the face, up to the printed fill's leaning end
--   ghost   { on, fill, reverse, color, alpha } or nil: the lost health, from the fill's moving
--           end to the helper fill's (reverse: the bars fill from the right), from the face's
--           top down, its ends leaning as the printed fill's end does
-- t.endCut is how far that end leans, in px: 0 while it is not drawn. t.low: it reaches out at the bottom.
function Render.PlatePaint(t, o)
    local fill, top = t.fill, o.top or 0
    local even = o.cut and math.min(o.cut * o.scale, o.w) or 0
    local left, right = o.left or even, o.right or even
    t.shape = t.shape or { tail = {} }
    t.shape.lean, t.shape.tail.lean = right < 0 and "top" or "bottom", left < 0 and "bottom" or "top"
    t.shape.tail.cut = math.abs(left)
    layAngle(t, math.abs(right), o.h)
    local ending = o.reverse == true and left or right
    local cut = math.abs(ending)
    t.low = ending < 0
    platePast(t, o.reverse == true)
    t.face:ClearAllPoints()
    t.face:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, -top)
    t.face:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    t.veil:ClearAllPoints()
    if top > 0 then
        t.veil:SetPoint("TOPLEFT", fill, "TOPLEFT")
        t.veil:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT", 0, -top)
    end
    local w = o.well
    t.well:SetVertexColor(w.color[1], w.color[2], w.color[3], w.alpha)
    t.veil:SetVertexColor(w.color[1], w.color[2], w.color[3], 1)
    t.well:SetShown(w.alpha > 0)
    t.veil:SetShown(top > 0 and o.veil ~= false)
    local f = o.face
    local a, file = f.alpha, f.file or WHITE
    if t.file ~= file then
        t.face:SetTexture(file)
        t.tap:SetTexture(file)
        t.file = file
    end
    plateGradient(t.face, f.lo, f.solid and f.lo or f.hi, a)
    local classed
    if f.hi.GetRGB and a > 0 then
        classed = Render.ClassLayers(t, "face", t.face, { pairs = Style.M028.classes }, f.hi.id, a, function(p)
            local lo = f.lo.GetRGB and p[1] or f.lo
            return lo, f.solid and lo or p[2]
        end)
    else
        Render.ClassLayersAway(t, "face")
    end
    local flag = f.tapFlag
    if secret(flag) and t.face.SetAlphaFromBoolean then
        plateGradient(t.tap, f.tapLo, f.solid and f.tapLo or f.tapHi, a)
        t.face:SetAlphaFromBoolean(flag, 0, 1)
        t.tap:SetAlphaFromBoolean(flag, 1, 0)
        t.tap:SetShown(a > 0)
    else
        t.face:SetAlpha(1)
        t.tap:Hide()
    end
    if classed then
        for _, tex in pairs(t.classes.face.layers) do
            if t.tap:IsShown() then tex:SetAlphaFromBoolean(flag, 0, 1) else tex:SetAlpha(1) end
        end
    end
    t.face:SetShown(a > 0 and not classed)
    local c = o.comic
    t.endCut = 0
    if c and top == 0 and a > 0 then
        local slant, fade = c.slant, c.fade
        if secret(flag) then c.slant, c.fade = nil, nil end
        t.endCut = c.slant and cut or 0
        local r, g, b = channels((f.solid or o.reverse) and f.lo or f.hi)
        Ink.Print(t, o.w, o.h, o.scale, o.reverse == true, c, r, g, b, a)
        c.slant, c.fade = slant, fade
        t.past:Show()
        Ink.PrintShown(t, true)
    else
        Ink.PrintShown(t, false)
    end
    local h = o.hatch
    if h and h.alpha > 0 and a > 0 then
        leanEnds(t, t.hatch, o.reverse == true, Geometry.Px(t.bar, 1))

        if t.endCut > 0 and not t.hatchInside then
            t.hatchInside = true
            t.hatch:AddMaskTexture(t.inside)
        end
        t.hatch:SetVertexColor(h.color[1], h.color[2], h.color[3], h.alpha)
        t.hatch:Show()
    else
        t.hatch:Hide()
    end
    local g = o.ghost
    if g and g.on and g.alpha > 0 and g.fill then
        t.ghost:ClearAllPoints()
        if g.reverse then
            t.ghost:SetPoint("TOPLEFT", g.fill, "TOPLEFT", 0, -top)
            t.ghost:SetPoint("BOTTOMRIGHT", fill, "BOTTOMLEFT")
        else
            t.ghost:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, -top)
            t.ghost:SetPoint("BOTTOMRIGHT", g.fill, "BOTTOMRIGHT")
        end
        leanEnds(t, t.ghost, g.reverse, Geometry.Px(t.bar, 1))
        t.ghost:SetVertexColor(g.color[1], g.color[2], g.color[3], g.alpha)
        t.ghost:Show()
    else
        t.ghost:Hide()
    end
end

function Render.PlateAway(t)
    t.ghost:Hide()
    t.well:Hide()
    t.face:Hide()
    t.tap:Hide()
    t.veil:Hide()
    t.hatch:Hide()
    Ink.PrintShown(t, false)
    Render.ClassLayersAway(t, "face")
end
end

-- == Bars stacked in one leaning shell (Study 102: the personal display and the druid form bars) ==
--
-- One background, one ink border and one white line round one or more status bars, with an ink seam between two. The
-- bars stay where they are, each cut to the shell's ends by its own pieces (Render.PlatePieces).

-- The left and right end of the inside of stack o at y px down it, in px from its left.
local function stackAt(o, y)
    local left = o.left >= 0 and o.left * (o.h - y) or -o.left * y
    local right = o.right >= 0 and o.right * y or -o.right * (o.h - y)
    return left, o.w - right
end

-- How far from the left of the inside of stack o a bar from y0 to y1 px down it starts and ends, each where it reaches furthest.
function Render.StackSpan(o, y0, y1)
    local l0, r0 = stackAt(o, y0)
    local l1, r1 = stackAt(o, y1)
    return math.min(l0, l1), math.max(r0, r1)
end

-- How much wider than its inside an ink line of size px makes the shell at an end leaning by lean.
function Render.StackReach(lean, size)
    lean = math.abs(lean)
    return size * (lean + math.sqrt(1 + lean * lean))
end

-- Builds a stack's shell on frame, under what that frame holds. id names its border's view.
function Render.Stack(frame, id)
    local box = CreateFrame("Frame", nil, frame)
    box:EnableMouse(false)
    return { frame = frame, box = box, housing = Render.Housing(box, { id = id }), seams = {} }
end

-- Paints stack s from o, all in px:
--   x, y, w, h   its inside on the frame, from the frame's top left, y down
--   left, right  how far each end leans, across over down: above 0 as "/", below 0 as "\", 0 upright
--   ink          { color, alpha, size }: the border outside that, and the seams
--   line         { color, alpha, size }: the white line outside the ink
--   well         { color, alpha }
--   seams        { { from, to }, ... } down the inside
--   glow, shadow Render.HousingPaint's, or nil
function Render.StackPaint(s, o)
    local unit, size = Geometry.Px(s.frame, 1), o.ink.size

    -- The border is drawn centered on the box, with its outside on a whole px.

    local out = size - math.floor(size / 2 + 0.5)
    local gl, gr = Render.StackReach(o.left, out), Render.StackReach(o.right, out)
    local W, H = o.w + gl + gr, o.h + 2 * out
    s.box:ClearAllPoints()
    s.box:SetPoint("TOPLEFT", s.frame, "TOPLEFT", (o.x - gl) * unit, (out - o.y) * unit)
    s.box:SetSize(W * unit, H * unit)
    Render.HousingPaint(s.housing, { w = W, h = H, side = "right", cut = math.abs(o.right) * H, lean = o.right < 0 and "top" or "bottom",
        tail = { cut = math.abs(o.left) * H, lean = o.left < 0 and "bottom" or "top" },
        well = o.well, border = o.ink, glow = o.glow, shadow = o.shadow, comic = { inked = true, keyline = o.line } })
    for i, seam in ipairs(o.seams) do
        local t = s.seams[i] or Render.Unsnapped(Render.Solid(s.box, "BORDER", 0))
        s.seams[i] = t
        local l0, r0 = stackAt(o, seam[1])
        local l1, r1 = stackAt(o, seam[2])
        Render.Quad(t, s.box, { { l0 + gl, seam[1] + out }, { l1 + gl, seam[2] + out }, { r0 + gl, seam[1] + out }, { r1 + gl, seam[2] + out } }, unit)
        Render.Paint(t, o.ink.color, o.ink.alpha)
        t:Show()
    end
    for i = #o.seams + 1, #s.seams do s.seams[i]:Hide() end
    s.box:Show()
end

function Render.StackAway(s)
    Render.HousingAway(s.housing)
    for _, t in ipairs(s.seams) do t:Hide() end
    s.box:Hide()
end

-- == Window pieces (docs/tasks/p3-window-shell.yaml) ==

-- Draws texture t again from a recorded paint s: a SetVertexColor's values (v1 to v4, vn of them),
-- then, when s.grad, a SetGradient's orientation go and its two ends (l1 to l4, h1 to h4).
function Render.Redraw(t, s)
    if s.vn >= 4 then t:SetVertexColor(s.v1, s.v2, s.v3, s.v4) else t:SetVertexColor(s.v1, s.v2, s.v3) end
    if s.grad then
        t:SetGradient(s.go, CreateColor(s.l1, s.l2, s.l3, s.l4), CreateColor(s.h1, s.h2, s.h3, s.h4))
    end
end

-- Colors texture t with a pair, lo at the left and hi at the right (or o, a SetGradient
-- orientation: lo at the bottom for "VERTICAL"), at alpha a. t is
-- PenUltimate UI's or one Daylight UI draws that PenUltimate UI recolors. White first: a gradient only
-- tints what the vertex color lets through. Each texture keeps its own two color objects and
-- only their values change, so a pair painted on every list draw makes no garbage.
local pairColors = setmetatable({}, { __mode = "k" })

function Render.PaintPair(t, lo, hi, a, o)
    a = a or 1
    t:SetVertexColor(1, 1, 1, a)
    if t.SetGradient and CreateColor then
        local c = pairColors[t]
        if not c then
            c = { CreateColor(lo[1], lo[2], lo[3], a), CreateColor(hi[1], hi[2], hi[3], a) }
            pairColors[t] = c
        else
            local l, h = c[1], c[2]
            l.r, l.g, l.b, l.a = lo[1], lo[2], lo[3], a
            h.r, h.g, h.b, h.a = hi[1], hi[2], hi[3], a
        end
        t:SetGradient(o or "HORIZONTAL", c[1], c[2])
    else
        t:SetVertexColor(hi[1], hi[2], hi[3], a)
    end
end

-- Colors texture t in c from alpha top at its top to alpha bottom at its bottom.
function Render.Fall(t, c, top, bottom)
    t:SetVertexColor(1, 1, 1, 1)
    t:SetGradient("VERTICAL", CreateColor(c[1], c[2], c[3], bottom), CreateColor(c[1], c[2], c[3], top))
end

-- An inset shadow on frame: four strips along its inside edges, each fading from its color to
-- nothing size px in. Made on the first paint that shows it. area: the region the strips
-- line (nil: frame); the strips are frame's own textures, or on's when given (a parent of frame).
function Render.InnerShade(frame, area, on) return { host = frame, area = area, on = on } end

local SIDES = { "top", "bottom", "left", "right" }

-- Paints shade s in c at alpha a, size physical px deep. Alpha or size 0 shows nothing. edge: the px of the
-- border inside the frame, where the shadow starts; open: the area's right side has no border.
function Render.InnerShadePaint(s, c, a, size, edge, open)
    if not (a > 0 and size > 0) then return Render.InnerShadeAway(s) end
    local host = s.host
    local f = s.area or host
    if not s.top then
        for _, k in ipairs(SIDES) do
            local t = (s.on or host):CreateTexture(nil, "BACKGROUND", nil, s.on and Render.GROUND.shade or 1)
            t:SetTexture(WHITE)
            s[k] = t
        end
    end
    local d, e = Geometry.Px(host, size), Geometry.Px(host, edge or 0)
    local r = open and 0 or e
    local on, off = CreateColor(c[1], c[2], c[3], a), CreateColor(c[1], c[2], c[3], 0)
    s.top:ClearAllPoints()
    s.top:SetPoint("TOPLEFT", f, "TOPLEFT", e, -e)
    s.top:SetPoint("TOPRIGHT", f, "TOPRIGHT", -r, -e)
    s.top:SetHeight(d)
    s.top:SetGradient("VERTICAL", off, on)
    s.bottom:ClearAllPoints()
    s.bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", e, e)
    s.bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -r, e)
    s.bottom:SetHeight(d)
    s.bottom:SetGradient("VERTICAL", on, off)
    s.left:ClearAllPoints()
    s.left:SetPoint("TOPLEFT", f, "TOPLEFT", e, -e)
    s.left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", e, e)
    s.left:SetWidth(d)
    s.left:SetGradient("HORIZONTAL", on, off)
    s.right:ClearAllPoints()
    s.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -r, -e)
    s.right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -r, e)
    s.right:SetWidth(d)
    s.right:SetGradient("HORIZONTAL", off, on)
    for _, k in ipairs(SIDES) do s[k]:Show() end
end

function Render.InnerShadeAway(s)
    if not s.top then return end
    for _, k in ipairs(SIDES) do s[k]:Hide() end
end

-- A square edge round a region: four strips on parent, made on the first paint that shows it.
function Render.Outline(parent, layer, sub) return { parent = parent, layer = layer or "OVERLAY", sub = sub or 0 } end

-- Paints outline o round region, px physical px wide outside it, in c at alpha a. Alpha or px 0
-- shows nothing.
function Render.OutlinePaint(o, region, c, a, px)
    if not (a > 0 and px > 0) then return Render.OutlineAway(o) end
    if not o.top then
        for _, k in ipairs(SIDES) do
            local t = o.parent:CreateTexture(nil, o.layer, nil, o.sub)
            t:SetTexture(WHITE)
            o[k] = t
        end
    end
    local d = Geometry.Px(o.parent, px)
    o.top:ClearAllPoints()
    o.top:SetPoint("TOPLEFT", region, "TOPLEFT", -d, d)
    o.top:SetPoint("BOTTOMRIGHT", region, "TOPRIGHT", d, 0)
    o.bottom:ClearAllPoints()
    o.bottom:SetPoint("TOPLEFT", region, "BOTTOMLEFT", -d, 0)
    o.bottom:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", d, -d)
    o.left:ClearAllPoints()
    o.left:SetPoint("TOPLEFT", region, "TOPLEFT", -d, 0)
    o.left:SetPoint("BOTTOMRIGHT", region, "BOTTOMLEFT", 0, 0)
    o.right:ClearAllPoints()
    o.right:SetPoint("TOPLEFT", region, "TOPRIGHT", 0, 0)
    o.right:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", d, 0)
    for _, k in ipairs(SIDES) do
        o[k]:SetVertexColor(c[1], c[2], c[3], a)
        o[k]:Show()
    end
end

function Render.OutlineAway(o)
    if not o.top then return end
    for _, k in ipairs(SIDES) do o[k]:Hide() end
end

-- == Combo point pieces on a Daylight UI pip (Study 042-B C; docs/tasks/p2-combo.yaml) ==
--
-- PenUltimate UI's layers on one of Daylight UI's combo pips. The skin frame sits at the pip's own
-- level, under Daylight UI's bar: the drop, the housing and the edge. The lit frame clips its
-- children to the bar's fill texture, so the hatch and the pigment stroke show only on a
-- filled pip with no count read. While Daylight UI shows its full-row bar, a second lit
-- frame clips the full-color stroke to that bar's fill, and the bar's own fill and stroke are
-- cut where it lies, so each part of the track draws once. Made once per pip; Daylight UI's
-- textures are never painted here.
--
-- An empty fill has no width, and the client can still draw up to a pixel of it, and of a frame
-- clipped to it, wherever its edge falls between two pixels: a flicker on a plate the camera moves.
-- So both bars start COMBO_LEAD px left of the track, and each fill wears a mask of the track
-- (under, fullTrack). An empty fill then ends in the part that never draws.

do
local COMBO_LEAD = 3

local SIDE_KEYS = { "top", "bottom", "left", "right" }
local COMBO_OWN = { "skin", "shadow", "drop", "housing", "lit", "hatch", "keep", "fullLit", "under", "fullTrack", "track" }
local COMBO_SIDES = { "edge", "glow", "fullGlow" }
local COMBO_INKS = { "edgeInk", "glowInk", "fullInk" }

local function sides(parent, layer, sub)
    local out = {}
    for _, k in ipairs(SIDE_KEYS) do out[k] = Render.Solid(parent, layer, sub) end
    return out
end

local function clipFrame(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetClipsChildren(true)
    c:EnableMouse(false)
    return c
end

-- A mask of a pip's track on bar, black outside its own box.
local function trackMask(bar)
    local mk = bar:CreateMaskTexture()
    mk:SetTexture(ns.Daylight.SolidMask(), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    return mk
end

-- Puts mask mk on bar's fill now, and off the fill it was on before (mk.fill). bar nil: off.
local function wearTrack(mk, bar)
    local fill = bar and bar:GetStatusBarTexture()
    if not mk or mk.fill == fill then return end
    if mk.fill then mk.fill:RemoveMaskTexture(mk) end
    if fill then fill:AddMaskTexture(mk) end
    mk.fill = fill
end

-- Whether Daylight UI shows the full-row bar on pip pieces t. A secret answer reads as no.
local function fullShown(t)
    if not t.full then return false end
    local v = t.full:IsShown()
    local f = rawget(_G, "issecretvalue")
    if f and f(v) then return false end
    return v == true
end

-- Whether test answers true for any piece made on t so far (the pip's own regions excluded).
function Render.ComboAny(t, test)
    for _, k in ipairs(COMBO_OWN) do
        local r = t[k]
        if r ~= nil and test(r) then return true end
    end
    for _, k in ipairs(COMBO_SIDES) do
        local lines = t[k]
        if lines then
            for _, side in ipairs(SIDE_KEYS) do
                if lines[side] ~= nil and test(lines[side]) then return true end
            end
        end
    end
    for _, k in ipairs(COMBO_INKS) do
        for _, q in ipairs(t[k] and t[k].quads or {}) do
            if test(q) then return true end
        end
    end
    return false
end

local function comboRefused(r)
    local f = r and r.IsForbidden
    if type(f) ~= "function" then return false end
    local ok, no = ns.Daylight.Guarded(f, r)
    return not ok or no == true
end

-- Whether every region Render.ComboFull reaches on t answers: the pip, both bars and their
-- fills, and every piece made.
local function comboAnswers(t)
    local bar, full = t.bar, t.full
    if comboRefused(t.pip) or comboRefused(bar) or comboRefused(full) then return false end
    local ok, fill = ns.Daylight.Guarded(bar.GetStatusBarTexture, bar)
    if not ok or comboRefused(fill) then return false end
    if full then
        ok, fill = ns.Daylight.Guarded(full.GetStatusBarTexture, full)
        if not ok or comboRefused(fill) then return false end
    end
    return not Render.ComboAny(t, comboRefused)
end

-- Builds into t when given, and makes only the pieces t lacks, so a build that failed part way
-- picks up where it stopped. Each frame hides as it is made. t.built is true once all are made.
-- Daylight UI's full-row bar showing or hiding redraws a dressed t's full-row parts, unless a
-- region they reach is refused; once t is given back (t.dressed false) it does nothing.
function Render.ComboPieces(pip, bar, full, t)
    t = t or {}
    t.pip, t.bar, t.full = pip, bar, full
    if not t.skin then
        local skin = CreateFrame("Frame", nil, pip)
        skin:Hide()
        t.skin = skin
    end
    local skin = t.skin
    skin:SetAllPoints(pip)
    skin:SetFrameLevel(pip:GetFrameLevel())
    skin:EnableMouse(false)
    t.shadow = t.shadow or Render.Solid(skin, "BACKGROUND", -8)
    t.housing = t.housing or Render.Solid(skin, "BACKGROUND", -6)
    t.housing:SetAllPoints(pip)
    t.edge = t.edge or sides(skin, "BORDER", 0)

    -- The lit fill: the hatch, then the stroke on the part the full-row bar leaves (keep).

    if not t.lit then
        local lit = clipFrame(pip)
        lit:Hide()
        t.lit = lit
    end
    local lit = t.lit
    if not t.hatch then
        t.hatch = lit:CreateTexture(nil, "ARTWORK", nil, 1)
        t.hatch:SetTexture(Media.SHAPES.hatch, "REPEAT", "REPEAT")
    end
    t.under = t.under or trackMask(bar)
    t.keep = t.keep or clipFrame(lit)
    t.glow = t.glow or sides(t.keep, "OVERLAY", 0)
    if full then
        if not t.fullLit then
            local fl = clipFrame(pip)
            fl:Hide()
            t.fullLit = fl
        end
        t.fullGlow = t.fullGlow or sides(t.fullLit, "OVERLAY", 0)
        t.fullTrack = t.fullTrack or trackMask(full)
        local function follow() if t.dressed and comboAnswers(t) then Render.ComboFull(t) end end
        if not t.onShow then
            full:HookScript("OnShow", follow)
            t.onShow = true
        end
        if not t.onHide then
            full:HookScript("OnHide", follow)
            t.onHide = true
        end
    end
    t.built = true
    Render.ComboAway(t)
    return t
end

-- Four lines d units thick, just inside the rect inset i from region's edges.
local function ring(lines, region, i, d)
    lines.top:ClearAllPoints()
    lines.top:SetPoint("TOPLEFT", region, "TOPLEFT", i, -i)
    lines.top:SetPoint("BOTTOMRIGHT", region, "TOPRIGHT", -i, -i - d)
    lines.bottom:ClearAllPoints()
    lines.bottom:SetPoint("TOPLEFT", region, "BOTTOMLEFT", i, i + d)
    lines.bottom:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", -i, i)
    lines.left:ClearAllPoints()
    lines.left:SetPoint("TOPLEFT", region, "TOPLEFT", i, -i - d)
    lines.left:SetPoint("BOTTOMRIGHT", region, "BOTTOMLEFT", i + d, i + d)
    lines.right:ClearAllPoints()
    lines.right:SetPoint("TOPLEFT", region, "TOPRIGHT", -i - d, -i - d)
    lines.right:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", -i, i + d)
end

local function paintLines(lines, c, a)
    for _, k in ipairs(SIDE_KEYS) do
        Render.Paint(lines[k], c, a)
        lines[k]:SetShown(a > 0)
    end
end

-- The insets of a pip W by H physical px: the edge E and the stroke G, each bounded so the
-- track and the lit frame keep at least 1 px across and down. E and G physical px.
function Render.ComboInsets(W, H, edge, glow)
    local least = math.min(W, H)
    local E = math.max(0, math.min(Geometry.Snap(edge or 0), math.floor((least - 1) / 2)))
    local G = math.max(0, math.min(Geometry.Snap(glow or 0), math.floor((least - 2 * E) / 2)))
    return E, G
end

-- The full-row parts on pip pieces t as Daylight UI shows its full-row bar or not: the stroke in
-- the full color clipped to that bar's fill, and the bar's own fill and stroke cut where it lies.
-- The cut starts the lead past that fill's end: at the track while it is empty, past it once full.
function Render.ComboFull(t)
    local o, d = t.o, t.d
    if not o then return end
    local pip, bar, keep, under = t.pip, t.bar, t.keep, t.under
    local on = fullShown(t)
    keep:ClearAllPoints()
    under:ClearAllPoints()
    wearTrack(under, bar)
    if t.full then wearTrack(t.fullTrack, t.full) end
    if not on then
        keep:SetAllPoints(pip)
        under:SetAllPoints(t.track)
        if t.fullLit then t.fullLit:Hide() end
        return
    end
    local ffill = t.full:GetStatusBarTexture()
    keep:SetPoint("TOPLEFT", ffill, "TOPRIGHT", d.lead, d.reach)
    keep:SetPoint("BOTTOMRIGHT", pip, "BOTTOMRIGHT", 2 * d.lead, 0)
    under:SetPoint("TOPLEFT", ffill, "TOPRIGHT", d.lead, 0)
    under:SetPoint("BOTTOMRIGHT", t.track, "BOTTOMRIGHT", 2 * d.lead, 0)
    t.fullTrack:ClearAllPoints()
    t.fullTrack:SetAllPoints(t.track)
    local fl = t.fullLit
    fl:ClearAllPoints()
    fl:SetPoint("TOPLEFT", ffill, "TOPLEFT", 0, d.reach)
    fl:SetPoint("BOTTOMRIGHT", ffill, "BOTTOMRIGHT", 0, 0)
    fl:SetFrameLevel(t.lit:GetFrameLevel())
    local full, alpha = o.glow.full or o.glow.color, d.g > 0 and o.glow.alpha or 0
    if d.pts then
        t.fullInk = t.fullInk or Render.Ink(fl, "OVERLAY", 0)
        Render.InkPaint(t.fullInk, pip, d.W, d.H, d.pts, -d.E - d.G, -d.E, full, alpha)
    else
        ring(t.fullGlow, pip, d.e, d.g)
        paintLines(t.fullGlow, full, alpha)
    end
    fl:Show()
end

-- Cuts the start of both fills to the lean of the track, cut px over H px. Their moving ends are
-- Daylight UI's to cut (Daylight.PlateCombo.Square).
local function comboLean(t, cut, H)
    t.starts = t.starts or {}
    for i, bar in ipairs({ t.bar, t.full }) do
        local mk = t.starts[i] or angleMask(bar, t.track, {}, false)
        t.starts[i] = mk
        layMasks(t.track, { mk }, nil, cut, H, false, true)
        wearTrack(mk, bar)
    end
end

-- Paints pieces t on a pip w by h units. o:
--   housing, edge, shadow, glow, hatch   { color, alpha } each
--   edge.size, glow.size, shadow.spread, shadow.drop, hatch.pitch   physical px
--   glow.full   the stroke's color over Daylight UI's full-row bar, or nil for glow.color
--   hatch.on
--   track   { ratio, alpha }: the fill's height as a part of the pip's inside, at least 1 px
-- The bar moves to the track inside the edge; Daylight UI's full-color bar follows it.
-- slope: how far the pip's ends lean, across over down, the bottom to the left (0: upright). A pip
-- with one is drawn as one leaning cell, and the lean of its track comes back in units, for the
-- bars' own cut (Daylight.PlateCombo.Square). nil: a plain box. upright: only the right end leans.
function Render.ComboPaint(t, o, h, w, slope, upright)
    local pip, bar = t.pip, t.bar
    local px = Geometry.Px(pip, 1)
    local W, H = math.max(1, Geometry.Snap(w / px)), math.max(1, Geometry.Snap(h / px))
    local E, G = Render.ComboInsets(W, H, o.edge.size, o.glow.size)
    local e = E * px
    local track = math.max(1, math.min(H - 2 * E, Geometry.Snap((H - 2 * E) * (o.track.ratio or 0)))) * px
    local lead = COMBO_LEAD * px
    t.o, t.d = o, { e = e, g = G * px, reach = h - 2 * e - track, lead = lead }

    -- A leaning pip: its corners in px, and how far in its track starts at the bottom left and ends
    -- at the top right.

    local cut, from, to, lean = 0, e, e, nil
    if slope then
        cut = math.min(slope * H, W / 2)
        slope = cut / H
        local side = E * math.sqrt(1 + slope * slope)
        from = upright and e or (slope * E + side) * px
        to = (slope * (H - E - track / px) + side) * px
        lean = slope * track
        t.d.pts, t.d.W, t.d.H, t.d.E, t.d.G = { { upright and 0 or cut, 0 }, { W, 0 }, { W - cut, H }, { 0, H } }, W, H, E, G
    end

    local s, d = Geometry.Px(pip, o.shadow.spread or 0), Geometry.Px(pip, o.shadow.drop or 0)
    local cast = t.shadow
    if slope then
        if not t.drop then
            t.drop = Render.Area(t.skin, "BACKGROUND", -8)
            Render.Unsnapped(t.shadow)
            Render.Unsnapped(t.housing)
        end
        cast = t.drop
        local more = 2 * (o.shadow.spread or 0)
        if upright then
            local w2, h2 = W + more, H + more
            Render.Quad(t.shadow, t.drop, { { 0, 0 }, { 0, h2 }, { w2, 0 }, { w2 - slope * h2, h2 } }, px)
            Render.Quad(t.housing, pip, { { 0, 0 }, { 0, H }, { W, 0 }, { W - cut, H } }, px)
        else
            Render.Slab(t.shadow, t.skin, t.drop, W + more, H + more, slope * (H + more), 0)
            Render.Slab(t.housing, t.skin, pip, W, H, cut, E)
        end
    end
    cast:ClearAllPoints()
    cast:SetPoint("TOPLEFT", pip, "TOPLEFT", -s, s - d)
    cast:SetPoint("BOTTOMRIGHT", pip, "BOTTOMRIGHT", s, -s - d)
    Render.Paint(t.shadow, o.shadow.color, o.shadow.alpha)
    t.shadow:SetShown(o.shadow.alpha > 0)
    Render.Paint(t.housing, o.housing.color, o.housing.alpha)
    t.housing:Show()
    if slope then
        t.edgeInk = t.edgeInk or Render.Ink(t.skin, "BORDER", 0)
        Render.InkPaint(t.edgeInk, pip, W, H, t.d.pts, -E, 0, o.edge.color, o.edge.alpha)
    else
        ring(t.edge, pip, 0, e)
        paintLines(t.edge, o.edge.color, e > 0 and o.edge.alpha or 0)
    end
    t.skin:SetFrameLevel(pip:GetFrameLevel())
    t.skin:Show()

    if not t.track then
        t.track = CreateFrame("Frame", nil, pip)
        t.track:EnableMouse(false)
    end
    t.track:ClearAllPoints()
    t.track:SetPoint("BOTTOMLEFT", pip, "BOTTOMLEFT", from, e)
    t.track:SetPoint("TOPRIGHT", pip, "BOTTOMRIGHT", -to, e + track)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", pip, "BOTTOMLEFT", from - lead, e)
    bar:SetPoint("TOPRIGHT", pip, "BOTTOMRIGHT", -to, e + track)
    bar:SetAlpha(o.track.alpha)
    if t.full then t.full:SetAlpha(o.track.alpha) end

    -- The lit frame spans the fill's width and the pip's inside, top to bottom.

    local fill = bar:GetStatusBarTexture()
    local lit = t.lit
    lit:ClearAllPoints()
    lit:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, t.d.reach)
    lit:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    lit:SetFrameLevel((t.full or bar):GetFrameLevel() + 1)
    lit:Show()

    -- The hatch lies over the whole track, so its period is known; the lit frame shows the
    -- filled part.

    local hatch = t.hatch
    local pitch = o.hatch.pitch or 0
    if o.hatch.on and o.hatch.alpha > 0 and pitch > 0 then
        local pw, ph = Construct.HatchPeriod(pitch)
        hatch:ClearAllPoints()
        hatch:SetPoint("BOTTOMLEFT", pip, "BOTTOMLEFT", from, e)
        hatch:SetPoint("TOPRIGHT", pip, "BOTTOMRIGHT", -to, e + track)
        hatch:SetTexCoord(0, (W - (from + to) / px) / pw, 0, (track / px) / ph)
        if slope then Render.ComboHatchCut(t, lean / px, track / px) end
        Render.Paint(hatch, o.hatch.color, o.hatch.alpha)
        hatch:Show()
    else
        hatch:Hide()
    end

    t.keep:SetFrameLevel(lit:GetFrameLevel() + 1)
    if slope then
        t.glowInk = t.glowInk or Render.Ink(t.keep, "OVERLAY", 0)
        Render.InkPaint(t.glowInk, pip, W, H, t.d.pts, -E - G, -E, o.glow.color, o.glow.alpha)
    else
        ring(t.glow, pip, e, t.d.g)
        paintLines(t.glow, o.glow.color, G > 0 and o.glow.alpha or 0)
    end

    if slope then comboLean(t, upright and 0 or lean / px, track / px) end
    t.dressed = true
    Render.ComboFull(t)
    return lean
end

-- Every piece hidden, the bar's fill uncut and the bars back to whole opacity. Daylight UI's
-- next layout puts its bar back in place. Pieces a failed build left out are skipped.
function Render.ComboAway(t)
    t.dressed = false
    if t.skin then t.skin:Hide() end
    if t.lit then t.lit:Hide() end
    if t.fullLit then t.fullLit:Hide() end
    wearTrack(t.under)
    wearTrack(t.fullTrack)
    for _, mk in ipairs(t.starts or {}) do wearTrack(mk) end
    t.bar:SetAlpha(1)
    if t.full then t.full:SetAlpha(1) end
end
end

-- == A pip Daylight UI fills and cuts, in PenUltimate UI's line ==

-- PenUltimate UI's pieces on pip, over its bar's fill: a line round its leaning shape and a light along the top of the fill. The
-- light hangs on the fill, so nothing reads it, and is on the bar, so it dims with it. Daylight UI cuts it with the fill
-- (Daylight.Resources.Cut).
function Render.PipLine(pip, bar)
    local function over(parent)
        local f = CreateFrame("Frame", nil, parent)
        f:SetAllPoints(pip)
        f:EnableMouse(false)
        return f
    end
    local front, lit = over(pip), over(bar)
    return { pip = pip, bar = bar, front = front, lit = lit, light = Render.Solid(lit, "ARTWORK", 1), line = Render.Ink(front, "OVERLAY", 0) }
end

-- Paints pieces t. pts: the pip's corners in px (clockwise, y down), W by H px. o: line { color, alpha, size } in px, or nil
-- for none, and light { color, alpha, size }, its height a part of the pip's.
function Render.PipLinePaint(t, W, H, pts, o)
    local fill = t.bar:GetStatusBarTexture()
    t.lit:SetFrameLevel(t.bar:GetFrameLevel() + 3)
    t.front:SetFrameLevel(t.bar:GetFrameLevel() + 4)
    t.lit:Show()
    t.front:Show()
    if o.line then
        local size = Render.ComboInsets(W, H, o.line.size, 0)
        Render.InkPaint(t.line, t.pip, W, H, pts, -size, 0, o.line.color, o.line.alpha)
    else
        Render.InkAway(t.line)
    end
    local tall = Geometry.Snap(H * o.light.size)
    t.light:ClearAllPoints()
    t.light:SetPoint("TOPLEFT", fill, "TOPLEFT")
    t.light:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    t.light:SetHeight(Geometry.Px(t.pip, math.max(1, tall)))
    Render.Paint(t.light, o.light.color, o.light.alpha)
    t.light:SetShown(tall > 0 and o.light.alpha > 0)
end

function Render.PipLineAway(t)
    t.lit:Hide()
    t.front:Hide()
end

-- == Thin ring: the window border on another's shell (docs/tasks/p3-tooltips.yaml) ==
--
-- PenUltimate UI's own pieces on a Daylight UI shell (Daylight.Tooltips.Thin), in the space the
-- shell's border T took. Distances are in UI units.
--
--   at     where the ring's filled rows lie, as every box's border has them (Construct.Band): a
--          hidden texture the others hang on, past the shell's left and top by the rows there
--   ring   edges as deep as the rows W fills, S, and soft edges for the rows it covers in part;
--          corners the shell's corner art R across, cleared inside R - W by its hole art; along a
--          cut a line W thick, laid as Daylight UI lays the cut's own line (Style.lua 2206-2225)
--   skirt  edges from S in at to T in the shell; at each corner two bars of the corner art at radius
--          R - S, one down the side and one along the top, round the corner of the background T in
--   cut    the ring's corner pieces take a mask of the cut; the skirt and the shell's background
--          take one W further in, so the ring's cut line lies beside them, not over them
--
-- A compare tab sits T over its tooltip's top border (Tooltip.lua 295-301): its bottom ring,
-- skirt and corners are left out and its sides stop at T, so the tooltip's own top ring shows
-- along the join. Everything is laid by anchors on the shell, so no size is read.

local THIN_SIDES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
local THIN_CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local THIN_SIGN = { TOPLEFT = { 1, -1 }, TOPRIGHT = { -1, -1 }, BOTTOMLEFT = { 1, 1 }, BOTTOMRIGHT = { -1, 1 } }
local THIN_OPPOSITE = { TOPLEFT = "BOTTOMRIGHT", TOPRIGHT = "BOTTOMLEFT", BOTTOMLEFT = "TOPRIGHT",
    BOTTOMRIGHT = "TOPLEFT" }
local THIN_LEFT = { TOPLEFT = true, BOTTOMLEFT = true }
local THIN_TOP = { TOPLEFT = true, TOPRIGHT = true }
local THIN_LOWER = { BOTTOMLEFT = true, BOTTOMRIGHT = true }
local ROOT2 = math.sqrt(2)

local thinOf = setmetatable({}, { __mode = "k" })   -- shell -> its thin ring

-- The thin ring on shell s, or nil.
function Render.ThinRingOf(s) return thinOf[s] end

-- Makes the thin ring on shell s, hidden. art: { corner, cut, holes = { [corner key] = file } },
-- the shell's own art (Daylight UI's). cut: the shell has a cut corner.
function Render.ThinRing(s, art, cut)
    local o = { s = s, art = art, ring = {}, rim = {}, holes = {}, skirt = {}, bars = {}, all = {},
        cut = cut == true, soft = {}, share = { ring = 1 }, at = s:CreateTexture(nil, "BACKGROUND") }
    o.at:Hide()
    local function tex(layer, sub)
        local t = s:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(WHITE)
        t:Hide()
        o.all[#o.all + 1] = t
        return t
    end
    for _, side in ipairs(THIN_SIDES) do
        o.ring[side] = tex("BORDER", 0)
        o.skirt[side] = tex("BACKGROUND", -7)
    end
    for _, key in ipairs(THIN_CORNERS) do
        o.rim[key] = tex("BORDER", 0)
        o.bars[key] = { tex("BACKGROUND", -7), tex("BACKGROUND", -7) }
    end
    if o.cut then
        o.line = tex("BORDER", 0)
        o.outer, o.inner = s:CreateMaskTexture(), s:CreateMaskTexture()
        for _, t in ipairs({ o.ring.BOTTOM, o.ring.RIGHT, o.rim.BOTTOMRIGHT }) do t:AddMaskTexture(o.outer) end
        for _, t in ipairs({ o.skirt.BOTTOM, o.skirt.RIGHT, o.bars.BOTTOMRIGHT[1], o.bars.BOTTOMRIGHT[2] }) do
            t:AddMaskTexture(o.inner)
        end
    end
    thinOf[s] = o
    return o
end

-- Texture t over the part of region s d0..d1 in and e0..e1 down from corner key.
local function thinPlace(t, s, key, d0, d1, e0, e1)
    local sg = THIN_SIGN[key]
    t:ClearAllPoints()
    t:SetPoint(key, s, key, sg[1] * d0, sg[2] * e0)
    t:SetPoint(THIN_OPPOSITE[key], s, key, sg[1] * d1, sg[2] * e1)
end

-- Texture t, placed by thinPlace, cut by a curve of radius r round the point origin + r in from
-- corner key: the corner art (a solid quarter disc), clamped past its center. r <= 0: plain.
local function thinCurve(t, file, key, d0, d1, e0, e1, origin, r)
    if r <= 0 then
        t:SetTexture(WHITE)
        t:SetTexCoord(0, 1, 0, 1)
        return
    end
    t:SetTexture(file, "CLAMP", "CLAMP")
    local u0, u1 = (d0 - origin) / r, (d1 - origin) / r
    local v0, v1 = (e0 - origin) / r, (e1 - origin) / r
    if not THIN_LEFT[key] then u0, u1 = u1, u0 end
    if not THIN_TOP[key] then v0, v1 = v1, v0 end
    t:SetTexCoord(u0, u1, v0, v1)
end

local function thinShown(t, on) if on then t:Show() else t:Hide() end end

-- Thin ring o's row beside the filled ones of a side, key, that the ring covers by share, or nil with it hidden at 0. Made on first use.
local function thinSoft(o, key, share, low)
    local t = o.soft[key]
    o.share[key] = share
    if share <= 0 then
        if t then t:Hide() end
        return nil
    end
    if not t then
        t = (o.over or o.s):CreateTexture(nil, "BORDER", nil, 0)
        t:SetTexture(WHITE)
        if low and o.outer then t:AddMaskTexture(o.outer) end
        o.soft[key], o.all[#o.all + 1] = t, t
    end
    t:Show()
    return t
end

-- Mask m clears the corner triangle size across of region s (the cut art), out past the region's edge too; size <= 0 clears nothing.
local function thinCut(m, s, file, size, out)
    m:ClearAllPoints()
    m:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", out, -out)
    if size > 0 then
        m:SetTexture(file, "CLAMP", "CLAMP")
        m:SetSize(size + 2 * out, size + 2 * out)
    else
        m:SetTexture(WHITE, "CLAMP", "CLAMP")
        m:SetPoint("TOPLEFT", s, "TOPLEFT", -out, out)
    end
end

-- unit: a physical px. screen: the sides on the screen's edge (Render.AtScreen). The ring lies on o.at, the skirt on the shell.
local function thinLay(o, T, R, W, cut, tab, unit, screen)
    local s, art, at = o.s, o.art, o.at
    local near, far = Construct.Band(W / unit), Construct.Band(W / unit, false, true)
    local edge = screen and Construct.ScreenBand(W / unit)
    local bands = { TOP = edge and screen:find("t") and edge or near, LEFT = edge and screen:find("l") and edge or near,
        BOTTOM = far, RIGHT = far }
    local ringOn = W > 0
    local S = ringOn and (near.to - near.from) * unit or 0

    -- How far at reaches past the shell's left, past its top, and past its right and bottom.

    local function past(b) return ringOn and -b.from * unit or 0 end
    local Gl, Gt, H = past(bands.LEFT), past(bands.TOP), ringOn and far.to * unit or 0
    at:ClearAllPoints()
    at:SetPoint("TOPLEFT", s, "TOPLEFT", -Gl, Gt)
    at:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", H, -H)
    local a, K = math.max(R, S), math.max(R, T)
    local low, lowK = tab and T + H or a, tab and T or K
    local r, k = o.ring, o.skirt

    -- A row outside the filled ones runs to the corner on a square shell.

    local out = R > S and a or 0
    local function side(t, name, d0, d1, e, foot)
        if not t then return end
        t:ClearAllPoints()
        if name == "TOP" then
            t:SetPoint("TOPLEFT", at, "TOPLEFT", e, -d0)
            t:SetPoint("BOTTOMRIGHT", at, "TOPRIGHT", -e, -d1)
        elseif name == "BOTTOM" then
            t:SetPoint("BOTTOMLEFT", at, "BOTTOMLEFT", e, d0)
            t:SetPoint("TOPRIGHT", at, "BOTTOMRIGHT", -e, d1)
        elseif name == "LEFT" then
            t:SetPoint("TOPLEFT", at, "TOPLEFT", d0, -e)
            t:SetPoint("BOTTOMRIGHT", at, "BOTTOMLEFT", d1, foot)
        else
            t:SetPoint("TOPRIGHT", at, "TOPRIGHT", -d0, -e)
            t:SetPoint("BOTTOMLEFT", at, "BOTTOMRIGHT", -d1, foot)
        end
    end
    for _, name in ipairs(THIN_SIDES) do
        local bottom = tab and name == "BOTTOM"
        local first = name == "TOP" or name == "LEFT"
        local b = bands[name]
        side(r[name], name, 0, S, a, low)
        thinShown(r[name], ringOn and not bottom)
        local outer, inner = first and b.before or b.after, first and b.after or b.before
        if bottom or not ringOn then outer, inner = 0, 0 end
        side(thinSoft(o, name .. ".outer", outer, not first), name, -unit, 0, out, tab and low or out)
        side(thinSoft(o, name .. ".inner", inner, not first), name, S, S + unit, a, low)
    end
    o.share.ring = near.a

    k.TOP:ClearAllPoints()
    k.TOP:SetPoint("TOPLEFT", s, "TOPLEFT", K, Gt - S)
    k.TOP:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", -K, -T)
    k.BOTTOM:ClearAllPoints()
    k.BOTTOM:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", K, S - H)
    k.BOTTOM:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", -K, T)
    k.LEFT:ClearAllPoints()
    k.LEFT:SetPoint("TOPLEFT", s, "TOPLEFT", S - Gl, -K)
    k.LEFT:SetPoint("BOTTOMRIGHT", s, "BOTTOMLEFT", T, lowK)
    k.RIGHT:ClearAllPoints()
    k.RIGHT:SetPoint("TOPRIGHT", s, "TOPRIGHT", H - S, -K)
    k.RIGHT:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", -T, lowK)
    for _, name in ipairs(THIN_SIDES) do
        thinShown(k[name], T + (name == "TOP" and Gt or name == "LEFT" and Gl or H) > S and not (tab and name == "BOTTOM"))
    end

    local rr, kr = R > W and R - W or 0, R > S and R - S or 0
    for _, key in ipairs(THIN_CORNERS) do
        local open = tab and THIN_LOWER[key]
        local c = o.rim[key]
        thinPlace(c, at, key, 0, a, 0, a)
        thinCurve(c, art.corner, key, 0, a, 0, a, 0, R)
        local h = o.holes[key]
        if rr > 0 and W > 0 then
            if not h then
                h = s:CreateMaskTexture()
                h:SetTexture(art.holes[key], "CLAMPTOWHITE", "CLAMPTOWHITE")
                o.holes[key] = h
            end
            local sg = THIN_SIGN[key]
            h:ClearAllPoints()
            h:SetSize(rr, rr)
            h:SetPoint(THIN_OPPOSITE[key], at, key, sg[1] * R, sg[2] * R)
            if not h.on then
                c:AddMaskTexture(h)
                h.on = true
            end
        elseif h and h.on then
            c:RemoveMaskTexture(h)
            h.on = false
        end
        thinShown(c, ringOn and a > 0 and not open)
        local down, along = o.bars[key][1], o.bars[key][2]
        local x, y = THIN_LEFT[key] and Gl or H, THIN_TOP[key] and Gt or H
        thinPlace(down, at, key, S, T + x, S, K + y)
        thinCurve(down, art.corner, key, S, T + x, S, K + y, S, kr)
        thinPlace(along, at, key, T + x, K + x, S, T + y)
        thinCurve(along, art.corner, key, T + x, K + x, S, T + y, S, kr)
        thinShown(down, T + x > S and not open)
        thinShown(along, T + y > S and K > T and not open)
    end

    if o.cut then
        local over = cut > 0 and cut + 2 * H or 0                  -- the cut as at's own corner has it
        thinCut(o.outer, at, art.cut, over, unit)
        thinCut(o.inner, s, art.cut, cut > 0 and cut + W * ROOT2 or 0, 0)
        local line = o.line
        if cut > 0 and ringOn then
            Render.Angled(line, at, W, 1, -1, "BOTTOMRIGHT", -over, 0, false, "BOTTOMRIGHT", 0, over, true)
        end
        thinShown(line, cut > 0 and ringOn)
    end
end

-- Lays thin ring o for the shell's border T, outer curve R and cut, the ring W thick, all in the
-- shell's units, of which a px is unit. tab: the shell is a compare tab. Laid again only when one of them changed.
function Render.ThinRingLayout(o, T, R, W, cut, tab, unit)
    local screen = Render.AtScreen(o.s)
    if o.T == T and o.R == R and o.W == W and o.cutAt == cut and o.tab == tab and o.unit == unit and o.screen == screen then return end
    o.T, o.a = nil, nil
    thinLay(o, T, R, W, cut, tab, unit, screen)
    o.T, o.R, o.W, o.cutAt, o.tab, o.unit, o.screen = T, R, W, cut, tab, unit, screen
end

-- The outer line and the flat shadow of border v round thin ring o, on its shell with corner cut. A round corner takes none.
function Render.ThinRingPrint(o, v, R, cut, tab)
    if tab or R > 0 or v.size <= 0 then return Render.BoxPrintAway(o.print) end
    o.print = o.print or Render.BoxPrint(o.s)
    Render.BoxPrintLay(o.print, math.max(0, Construct.Band(v.size, false, true).to), v.keyline, v.drop, cut)
end

-- The ring in c { r, g, b } at alpha a, the skirt in bg at alpha bgA. Painted only on a change.
function Render.ThinRingColors(o, c, a, bg, bgA)
    if o.c == c and o.a == a and o.bgr == bg[1] and o.bgg == bg[2] and o.bgb == bg[3] and o.bgA == bgA then return end
    local full = a * o.share.ring
    for _, side in ipairs(THIN_SIDES) do
        Render.Paint(o.ring[side], c, full)
        Render.Paint(o.skirt[side], bg, bgA)
    end
    for _, key in ipairs(THIN_CORNERS) do
        Render.Paint(o.rim[key], c, full)
        Render.Paint(o.bars[key][1], bg, bgA)
        Render.Paint(o.bars[key][2], bg, bgA)
    end
    for key, t in pairs(o.soft) do Render.Paint(t, c, a * o.share[key]) end
    if o.line then Render.Paint(o.line, c, a) end
    o.c, o.a, o.bgr, o.bgg, o.bgb, o.bgA = c, a, bg[1], bg[2], bg[3], bgA
end

-- The shell's own background texture bg takes the ring's inner cut mask (on), or gives it back.
function Render.ThinRingBack(o, bg, on)
    if not (o.inner and type(bg) == "table" and bg.AddMaskTexture) then return end
    if on and not o.backMasked then
        bg:AddMaskTexture(o.inner)
        o.backMasked = true
    elseif not on and o.backMasked then
        bg:RemoveMaskTexture(o.inner)
        o.backMasked = false
    end
end

-- Thin ring o hidden; the next layout shows it again.
function Render.ThinRingAway(o)
    for _, t in ipairs(o.all) do t:Hide() end
    Render.BoxPrintAway(o.print)
    o.T = nil
end

-- == An angled line ==
--
-- A texture whose four corners are moved to where the line's lie, so its places have the scale of the frame it is on and it follows two
-- corners of a region of any size. Its image has soft edges (Media.SHAPES.line), since the client smooths no angled edge.

-- Lays texture t as a line thick units across, its outer edge from the low end x0, y0 from region at's point p0 to the high end x1, y1 from
-- p1, both points on one side of at. lean: how far it goes right for each unit up. inside: the side its inner edge is on, -1 the left or 1 the
-- right, the same at each call for t. up0, up1: that end is cut upright, else level.
function Render.Angled(t, at, thick, lean, inside, p0, x0, y0, up0, p1, x1, y1, up1)
    local px = Geometry.Px(t:GetParent(), 1)
    if not t.wide then t:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1) end
    Render.LineArt(t, Media.Nearest(Media.SHAPES.line, thick / px))
    local l = math.min(x0, x1)
    local r = math.max(x0, x1, l + px)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", at, p1, l, y1)
    t:SetPoint("BOTTOMRIGHT", at, p0, r, y0)

    -- The picture has a soft px outside the line on both edges.

    local soft, level = px, math.sqrt(1 + lean * lean)
    local rise = lean ~= 0 and -inside * level / lean or 0
    local function corner(i, x, up, base, depth)
        t:SetVertexOffset(i, x - base + (up and 0 or inside * depth * level), up and depth * rise or 0)
    end
    local left, right = -soft, thick + soft
    if inside < 0 then left, right = right, left end
    corner(1, x1, up1, l, left)
    corner(2, x0, up0, l, left)
    corner(3, x1, up1, r, right)
    corner(4, x0, up0, r, right)
end

-- == The border of a box ==
--
-- The four sides of a border on region at (nil: s), as textures of s's own that hang on the region's corners, so they follow a region
-- of any size. They lie where Construct.BorderRing puts the chat's and the meters' border, row for row (Construct.Band). Each side is
-- the rows it fills, o[side], and beside them the rows it covers in part, o.soft, made on first use. Along an angled end and a cut corner lies
-- a line, o.ends, and the sides end along it. Every window and every box wears this one.

function Render.Edges(s, at)
    local o = { s = s, at = at or s, ends = {}, soft = {}, share = {} }
    for _, k in ipairs(SIDES) do o[k] = Render.Solid(s, "BORDER", 0) end
    return o
end

-- The client snaps each side of a texture to a pixel. On a half pixel, where the game's popups can end, a rounding error can put both sides
-- of a 1 px line on one pixel, and nothing is drawn. So a border lies this share of a px outside its region.
local HAIR = 0.02

-- Texture t on side of region at, d0 to d1 across it from its edge (right and down), e0 and e1 past its two ends. px: one physical px.
local function layEdge(t, at, side, d0, d1, e0, e1, px)
    local hair = HAIR * px
    local out = (side == "top" or side == "left") and -hair or hair
    d0, d1, e0, e1 = d0 + out, d1 + out, e0 - hair, e1 + hair
    t:ClearAllPoints()
    if side == "top" or side == "bottom" then
        local v = side == "top" and "TOP" or "BOTTOM"
        t:SetPoint("TOPLEFT", at, v .. "LEFT", e0, -d0)
        t:SetPoint("BOTTOMRIGHT", at, v .. "RIGHT", e1, -d1)
    else
        local h = side == "left" and "LEFT" or "RIGHT"
        t:SetPoint("TOPLEFT", at, "TOP" .. h, d0, -e0)
        t:SetPoint("BOTTOMRIGHT", at, "BOTTOM" .. h, d1, -e1)
    end
end

-- == What is printed round a box ==
--
-- The line outside a box's border and its flat shadow, the box's shape moved right and down, on region at as frame host's own textures.
-- under: the frame the shadow is on (nil: host).

function Render.BoxPrint(host, at, under)
    local o = { host = host, at = at or host, line = {}, drop = {} }
    for _, k in ipairs(SIDES) do o.line[k] = Render.Solid(host, "BORDER", 0) end
    for _, k in ipairs({ "right", "bottom" }) do o.drop[k] = Render.Solid(under or host, "BACKGROUND", -8) end
    return o
end

-- Lays print o round a border that reaches `reach` px outside the box. keyline { color, alpha, size } and drop { color, alpha, size, y } in
-- physical px, y down (nil: a sixth more than size, which is how far right), either below 0 for the other way; either table may be nil. corner: the box's cut bottom right corner, in the
-- host's units (nil: square). open: "top" or "bottom", the side that meets another box, with nothing on it. over: with "top", the px over
-- the box its sides start at (nil: 0).
function Render.BoxPrintLay(o, reach, keyline, drop, corner, open, over)
    local px = Geometry.Px(o.host, 1)
    local n = Render.BoxLines(keyline) and keyline.size or 0
    local dx, dy = 0, 0
    if Render.BoxDrops(drop) then dx, dy = drop.size, drop.y or math.floor(drop.size * 7 / 6 + 0.5) end
    corner = corner and corner > 0 and corner / px or 0
    if o.px ~= px or o.reach ~= reach or o.n ~= n or o.dx ~= dx or o.dy ~= dy or o.corner ~= corner or o.open ~= open or o.over ~= over then
        o.px, o.reach, o.n, o.dx, o.dy, o.corner, o.open, o.over = px, reach, n, dx, dy, corner, open, over
        local K = reach + n
        local cut = corner > 0 and corner - n * ROOT2 or 0
        local short = corner > 0 and cut + K or 0
        local top, bottom = open == "top" and -(over or 0) or -K, open == "bottom" and 0 or K
        layEdge(o.line.top, o.at, "top", -K * px, -reach * px, -K * px, K * px, px)
        layEdge(o.line.bottom, o.at, "bottom", reach * px, K * px, -K * px, (K - (corner > 0 and short + K or 0)) * px, px)
        layEdge(o.line.left, o.at, "left", -K * px, -reach * px, top * px, bottom * px, px)
        layEdge(o.line.right, o.at, "right", reach * px, K * px, top * px, (corner > 0 and -short or bottom) * px, px)
        for k, t in pairs(o.line) do t:SetShown(n > 0 and k ~= open) end
        -- The strip beside the box has the shadow's corners. The one above or under it runs to where that one starts.
        local from, to = open == "top" and top or dy - K, open == "bottom" and 0 or K + dy
        if dx < 0 then
            layEdge(o.drop.right, o.at, "left", (dx - K) * px, -K * px, from * px, to * px, px)
        else
            layEdge(o.drop.right, o.at, "right", K * px, (K + dx) * px, from * px, (corner > 0 and math.min(dy, 0) - short or to) * px, px)
        end
        local left, right = math.max(dx, 0) - K, K + math.min(dx, 0)
        if dy < 0 then
            layEdge(o.drop.bottom, o.at, "top", (dy - K) * px, -K * px, left * px, right * px, px)
        else
            layEdge(o.drop.bottom, o.at, "bottom", K * px, (K + dy) * px, left * px, (corner > 0 and math.min(dx, 0) - short or right) * px, px)
        end
        o.drop.right:SetShown(dx ~= 0)
        o.drop.bottom:SetShown(dy ~= 0 and open ~= (dy > 0 and "bottom" or "top"))
        local leans = corner > 0 and dx + dy > 0
        o.leanLine, o.leanDrop = corner > 0 and (o.leanLine or Render.Solid(o.host, "BORDER", 1)) or o.leanLine,
            leans and (o.leanDrop or Render.Solid(o.host, "BACKGROUND", -8)) or o.leanDrop
        if corner > 0 then
            Render.Angled(o.leanLine, o.at, n * px, 1, -1, "BOTTOMRIGHT", -short * px, -K * px, false, "BOTTOMRIGHT", K * px, short * px, true)
        end
        if leans then
            Render.Angled(o.leanDrop, o.at, (dx + dy) / ROOT2 * px, 1, -1, "BOTTOMRIGHT", -(short - dx) * px, -(K + dy) * px, false, "BOTTOMRIGHT",
                (K + dx) * px, (short - dy) * px, true)
        end
        if o.leanLine then o.leanLine:SetShown(corner > 0 and n > 0) end
        if o.leanDrop then o.leanDrop:SetShown(leans) end
    end
    if n > 0 then
        for _, t in pairs(o.line) do Render.Paint(t, keyline.color, keyline.alpha) end
        if o.leanLine then Render.Paint(o.leanLine, keyline.color, keyline.alpha) end
    end
    if dx ~= 0 or dy ~= 0 then
        for _, t in pairs(o.drop) do Render.Paint(t, drop.color, drop.alpha) end
        if o.leanDrop then Render.Paint(o.leanDrop, drop.color, drop.alpha) end
    end
end

-- Whether flat shadow drop shows, and whether an outer line does.
function Render.BoxDrops(drop) return drop and drop.alpha > 0 and (drop.size ~= 0 or (drop.y or 0) ~= 0) end
function Render.BoxLines(keyline) return keyline and keyline.alpha > 0 and keyline.size > 0 end

function Render.BoxPrintAway(o)
    if not (o and o.px) then return end
    o.px = nil
    for _, t in pairs(o.line) do t:Hide() end
    for _, t in pairs(o.drop) do t:Hide() end
    if o.leanLine then o.leanLine:Hide() end
    if o.leanDrop then o.leanDrop:Hide() end
end

-- The part-covered row of side k, "before" or "after" the rows it fills, at share a; at 0 it is hidden. Returns its texture while it shows.
local function softEdge(o, k, when, a)
    local key = k .. when
    local t = o.soft[key]
    if a <= 0 then
        if t then t:Hide() end
        return nil
    end
    if not t then
        t = Render.Solid(o.s, "BORDER", 0)
        o.soft[key] = t
    end
    o.share[t] = a
    t:Show()
    return t
end

-- How far in the box's top and bottom start at side: at an angled end its cut, at the bottom, or at the top when the end leans under.
local function boxInset(d, side)
    if not d[side] then return 0, 0 end
    if d.under == side or d.under == "both" then return d.cut, 0 end
    local past = side == "left" and d.pastLeft or side == "right" and d.pastRight or 0
    return past, past + d.cut
end

do
local SQUARE = { cut = 0, corner = 0 }

-- The line, thick units across, along the angled end of box d at side, or along its cut corner ("corner"): { top, bottom (how far in its outer
-- edge is at the box's top and bottom), slope (how much further in for each unit down), into (how far past that edge a straight side ends: half
-- a px under the inner one) }. An end with no height yet counts as twice as high as its cut.
local function boxCut(d, side, thick, px)
    local top, bottom, high = 0, d.corner, d.corner
    if side ~= "corner" then
        top, bottom = boxInset(d, side)
        high = d.high or 2 * d.cut
    end
    local slope = (bottom - top) / high
    return { top = top, bottom = bottom, slope = slope, into = (thick - px / 2) * math.sqrt(1 + slope * slope) }
end

local function boxLine(o, key, size)
    local t = o.ends[key] or Render.Solid(o.s, "BORDER", 1)
    o.ends[key], o.share[t] = t, math.min(1, size)
    t:Show()
    return t
end

-- Lays edges o for border v { size, inside } in physical px. d: the box's angled ends and cut corner (Daylight.Shells.Read), nil for a square
-- one. They hang on the region's corners, so the same ones are not laid again.
function Render.EdgesLay(o, v, d)
    d = d or SQUARE
    if v.size > 0 and (v.keyline or v.drop) and not (d.left or d.right) then
        o.print = o.print or Render.BoxPrint(o.s, o.at)
        Render.BoxPrintLay(o.print, math.max(0, Construct.Band(v.size, v.inside, true).to), v.keyline, v.drop, d.corner)
    else
        Render.BoxPrintAway(o.print)
    end
    local at, size, inside, px = o.at, v.size, v.inside == true, Geometry.Px(o.s, 1)
    local screen, noLeft, noRight = Render.AtScreen(at), d.left == true, d.right == true
    if o.screen == screen and o.size == size and o.inside == inside and o.px == px and o.noLeft == noLeft and o.noRight == noRight
        and o.under == d.under and o.cut == d.cut and o.high == d.high and o.corner == d.corner
        and o.pastLeft == d.pastLeft and o.pastRight == d.pastRight then return end
    o.screen, o.size, o.inside, o.px, o.noLeft, o.noRight = screen, size, inside, px, noLeft, noRight
    o.under, o.cut, o.high, o.corner, o.pastLeft, o.pastRight = d.under, d.cut, d.high, d.corner, d.pastLeft, d.pastRight
    if size <= 0 then return Render.EdgesHide(o) end
    for _, t in pairs(o.ends) do t:Hide() end
    local near, far = Construct.Band(size, inside), Construct.Band(size, inside, true)
    local edge = screen and Construct.ScreenBand(size, inside)
    local top, left = edge and screen:find("t") and edge or near, edge and screen:find("l") and edge or near
    local thick = math.max(1, size) * px
    local cutL, cutR = noLeft and boxCut(d, "left", thick, px), noRight and boxCut(d, "right", thick, px)
    local cutLow = d.corner > 0 and boxCut(d, "corner", thick, px)
    if cutL or cutR or cutLow then o.leans = true end

    -- A row outside a side's filled rows runs as far as they do. One inside them stops at the other sides' filled rows. Where a side meets an
    -- angled line, a row past the line's end stops at its outer edge and any other under its inner one.

    for _, k in ipairs(SIDES) do
        local first, flat = k == "top" or k == "left", k == "top" or k == "bottom"
        local b = k == "top" and top or k == "left" and left or far
        local t, start = o[k], flat and left or top
        local shown = not (k == "left" and noLeft or k == "right" and noRight)
        t:SetShown(shown)
        o.share[t] = b.a
        local c0, c1 = flat and cutL, flat and cutR or not first and cutLow
        local function lay(tex, d0, d1, outer, past)
            if not tex then return end
            d0, d1 = d0 * px, d1 * px
            local e0, e1 = (outer and start.from or start.to) * px, (outer and far.to or far.from) * px
            local function inset(c) return (k == "top" and c.top or c.bottom) + c.slope * d0 + (past and 0 or c.into) end
            if c0 then e0 = inset(c0) end
            if c1 then e1 = -inset(c1) end
            layEdge(tex, at, k, d0, d1, e0, e1, px)
            if not o.leans then return end
            local more0, more1 = c0 and c0.slope * (d1 - d0) or 0, c1 and c1.slope * (d1 - d0) or 0
            tex:SetVertexOffset(2, more0, 0)
            tex:SetVertexOffset(4, flat and -more1 or 0, flat and 0 or more1)
        end
        lay(t, b.from, b.to, flat)
        lay(softEdge(o, k, "before", shown and b.before or 0), b.from - 1, b.from, first, first)
        lay(softEdge(o, k, "after", shown and b.after or 0), b.to, b.to + 1, not first, not first)
    end

    local up, down = -top.from * px, far.to * px
    local function slant(k, c, side, sign)
        Render.Angled(boxLine(o, k, size), at, thick, -sign * c.slope, sign, "BOTTOM" .. side, sign * (c.bottom + c.slope * down), -down, false,
            "TOP" .. side, sign * (c.top - c.slope * up), up, false)
    end
    if cutL then slant("left", cutL, "LEFT", 1) end
    if cutR then slant("right", cutR, "RIGHT", -1) end
    if cutLow then
        local reach = d.corner + down
        Render.Angled(boxLine(o, "corner", size), at, thick, 1, -1, "BOTTOMRIGHT", -reach, -down, false, "BOTTOMRIGHT", down, reach, true)
    end
end
end

function Render.EdgesHide(o)
    for _, k in ipairs(SIDES) do o[k]:Hide() end
    for _, t in pairs(o.soft) do t:Hide() end
    for _, t in pairs(o.ends) do t:Hide() end
    Render.BoxPrintAway(o.print)
end

function Render.EdgesAway(o)
    o.px = nil
    Render.EdgesHide(o)
end

-- The whole px the border v (a look's "border") takes inside the edge of what wears it. Whatever lies along that edge starts past them.
function Render.EdgePx(v)
    if v.alpha <= 0 or v.size <= 0 then return 0 end
    local b = Construct.Band(v.size, v.inside, true)
    return -b.from + (b.before > 0 and 1 or 0)
end

-- The points of piece r (as { point, relativeTo, relativePoint, x, y }) set again, its top at least drop under the top it hangs from.
function Render.HangUnder(r, points, drop)
    r:ClearAllPoints()
    for _, p in ipairs(points) do r:SetPoint(p[1], p[2], p[3], p[4], math.min(p[5], -drop)) end
end

-- == A box on one of Daylight UI's shells (PenUltimateUI/Windows/Shells.lua; docs/tasks/global-shell.yaml) ==
--
-- The shared window look as textures of shell s's own frame: the background to the shell's edge, four edges inside it, the inner shadow, and
-- a line along each angled end and along a cut corner. All hang on the shell's corners.

function Render.Box(s)
    local o = Render.Edges(s)
    o.back, o.shade = Render.Solid(s, "BACKGROUND", -7), Render.InnerShade(s)
    o.back:SetAllPoints(s)
    return o
end

-- The background's corners (Enum's vertex order: upper left, lower left, upper right, lower right) moved in to the angled ends.
local function boxLean(o, lt, lb, rt, rb)
    if not (o.leaning or lt + lb + rt + rb > 0) then return end
    o.leaning = true
    o.back:SetVertexOffset(1, lt, 0)
    o.back:SetVertexOffset(2, lb, 0)
    o.back:SetVertexOffset(3, -rt, 0)
    o.back:SetVertexOffset(4, -rb, 0)
end

-- A fill of frame f's own in its background, { back }, which Render.LeanLay leans as the shell on f does (d: Daylight.Shells.Read).
function Render.Leaning(f)
    local o = { back = Render.Solid(f, "BACKGROUND", -7) }
    o.back:SetAllPoints(f)
    return o
end

function Render.LeanLay(o, d)
    local lt, lb = boxInset(d, "left")
    local rt, rb = boxInset(d, "right")
    local w = lt + lb + rt + rb > 0 and Geometry.SizePx(o.back)
    if w and w > 0 then
        local px = Geometry.Px(o.back:GetParent(), 1)
        softEnds(Render.Unsnapped(o.back), math.max(1, w - (lt + rt) / px))
        lt, lb, rt, rb = lt - px, lb - px, rt - px, rb - px
    end
    boxLean(o, lt, lb, rt, rb)
end

-- Lays box o for what Daylight UI's shell is (d: Daylight.Shells.Read), its border v { size, inside } in physical px.
local NONE_WIDE = { size = 0 }
function Render.BoxLay(o, d, v)
    o.back:SetShown(d.back)

    -- At an angled end the fill stops under the middle of its line, whose soft edge it would show through as steps.

    local under = d.border and v.size > 0 and Geometry.Px(o.s, math.max(1, v.size) / 2) or 0
    local function inset(side)
        local top, bottom = boxInset(d, side)
        if top == bottom then return top, bottom end
        local slope = (bottom - top) / (d.high or 2 * d.cut)
        local by = under * math.sqrt(1 + slope * slope)
        return top + by, bottom + by
    end
    local lt, lb = inset("left")
    local rt, rb = inset("right")
    boxLean(o, lt, lb, rt, rb)
    Render.EdgesLay(o, d.border and v or NONE_WIDE, d)
end

-- The box's edges in c { r, g, b } at alpha a. pair { lo, hi }: swept from the left end to the right one in place of c.
function Render.BoxEdge(o, c, a, pair)
    local lo, hi = pair and pair[1] or c, pair and pair[2] or c
    local function side(k, t)
        if not t then return end
        local at = a * (o.share[t] or 1)
        if pair and (k == "top" or k == "bottom") then return Render.PaintPair(t, lo, hi, at) end
        Render.Paint(t, k == "right" and hi or lo, at)
    end
    for _, k in ipairs(SIDES) do
        side(k, o[k])
        side(k, o.soft[k .. "before"])
        side(k, o.soft[k .. "after"])
    end
    for k, t in pairs(o.ends) do side(k == "left" and k or "right", t) end
end

-- The box's inner shadow (v: the look's "shadow"), on a square box at least twice as wide and high as it is deep. o.fits says whether it
-- does, nil while the box has no size to read. sized: only its size may have changed.
function Render.BoxShade(o, d, v, sized)
    local w, h = Geometry.SizePx(o.s:GetParent())
    local fits
    if w and w > 0 and h > 0 then fits = w >= 2 * v.size and h >= 2 * v.size end
    if sized and fits == o.fits then return end
    o.fits = fits
    if fits and d.back and not (d.left or d.right) and d.corner == 0 then
        Render.InnerShadePaint(o.shade, v.color, v.alpha, v.size, o.edge)
    else
        Render.InnerShadeAway(o.shade)
    end
end

-- The box's background in c at alpha a, and its inner shadow, from the inner side of border (the look's).
function Render.BoxFill(o, d, c, a, v, border)
    Render.Paint(o.back, c, a)
    o.edge = d.border and Render.EdgePx(border) or 0
    Render.BoxShade(o, d, v)
end

function Render.BoxAway(o)
    o.back:Hide()
    Render.EdgesAway(o)
    Render.InnerShadeAway(o.shade)
end

-- == Text banner pieces (D21, style A; docs/tasks/text-banners.yaml) ==

-- The banners' slanted line, on host: a flat run whose left end bends down and right end bends up.
function Render.Slant(host)
    local o = { host = host }
    for _, k in ipairs({ "run", "left", "right" }) do o[k] = Render.Solid(host, "ARTWORK", 2) end
    return o
end

-- Lays line o w wide, its middle y over host's, each end reaching reach up or down and lean times that out, all in host's units. px: its
-- thickness in physical px. With no width or thickness nothing shows. at (nil: none): x, how far right of host's its middle is, and by end,
-- left and right, { lean, into, reach }: that end's own lean, below 0 toward the line's middle, how far in from the run's end it starts, and its
-- own reach.
local PLAIN = {}
function Render.SlantLay(o, y, w, reach, lean, px, at)
    local on = w > 0 and px > 0
    o.run:SetShown(on)
    at = at or PLAIN
    for _, k in ipairs({ "left", "right" }) do o[k]:SetShown(on and ((at[k] or PLAIN).reach or reach) > 0) end
    if not on then return end
    local thick, x = Geometry.Px(o.host, px), at.x or 0
    local half = thick / 2
    local under = half - math.min(half, Geometry.Px(o.host, 0.5))
    o.run:ClearAllPoints()
    o.run:SetPoint("CENTER", o.host, "CENTER", x, y)
    o.run:SetSize(w, thick)
    for k, side in pairs({ left = -1, right = 1 }) do
        local own = at[k] or PLAIN
        local far, slant, bend = own.reach or reach, own.lean or lean, side * (w / 2 - (own.into or 0))
        local across = math.sqrt(1 + slant * slant)

        -- The run ends along the bent end, half a px under its inner edge. The bent end is cut level at its tip and at the run's far edge.

        local function run(i, up)
            o.run:SetVertexOffset(i, far > 0 and bend - side * w / 2 + slant * up - side * under * across or 0, 0)
        end
        run(side < 0 and 1 or 3, half)
        run(side < 0 and 2 or 4, -half)
        if far > 0 then
            local low, high = side < 0 and -far or -half, side < 0 and half or far
            local outer = x + bend + side * half * across
            Render.Angled(o[k], o.host, thick, slant, -side, "CENTER", outer + slant * low, y + low, false,
                "CENTER", outer + slant * high, y + high, false)
        end
    end
end

-- Colors line o from lo at its left end to hi at its right one, at alpha a.
function Render.SlantPaint(o, lo, hi, a)
    Render.PaintPair(o.run, lo, hi, a)
    Render.Paint(o.left, lo, a)
    Render.Paint(o.right, hi, a)
end

-- A square bar of PenUltimate UI's on frame host: its track and its fill.
function Render.PlainBar(host)
    local o = { host = host, track = Render.Solid(host, "ARTWORK", 1), fill = Render.Solid(host, "ARTWORK", 2) }
    o.track:SetAllPoints(host)
    o.fill:SetPoint("TOPLEFT", host, "TOPLEFT")
    o.fill:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT")
    return o
end

-- Fills bar o to share (0 to 1) of its width w.
function Render.PlainBarFill(o, w, share)
    o.fill:SetShown(w * share > 0)
    if w * share > 0 then o.fill:SetWidth(w * share) end
end

-- Colors a texture and leaves its alpha, which its owner fades.
function Render.Tint(t, c) t:SetVertexColor(c[1], c[2], c[3]) end

-- A light on parent from file, added to what is under it.
function Render.Glow(parent, file)
    local t = parent:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(file)
    t:SetBlendMode("ADD")
    return t
end
