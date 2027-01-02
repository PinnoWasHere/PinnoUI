local _, ns = ...
if not ns.ready then return end

local Style, Media, Geometry, Construct, Render, Daylight = ns.Style, ns.Media, ns.Geometry, ns.Construct, ns.Render, ns.Daylight
local Keys = ns.ActionKeys

-- The Cooldown Manager's icons in the action bars' shape (Study 071): the same line, ink and gold key tag, a dotted sweep, a paper tab
-- with a buff's time under the icon, rays and a gold line when the spell lights up, a flash in the icon's shape when it comes ready,
-- and a line along the slanted edge that runs out with a strike's time. Daylight UI places the icons and says what happens
-- (Daylight.lua, "The Cooldown Manager's icons"). This draws it.
--
-- The client locks its own buff buttons while auras are secret, so all that is on one is drawn as it is made, and hangs on its cooldown:
-- the client shows that only while a time runs.
--
-- K, a look: ActionKeys' K with lineColor and { buff, tab, tabText, tabSize, buffSweep, raySize, rayAlpha, rayTime, flash, flashAlpha,
-- flashTime, left, leftSize }: tabSize and raySize are shares of the icon, times are in ms.

local CooldownKeys = {}
ns.CooldownKeys = CooldownKeys

local weak = { __mode = "k" }
local worn = setmetatable({}, weak)    -- Daylight UI's shape pieces -> what the icon wears (w)
local hosts = setmetatable({}, weak)   -- a frame the icon is known by -> w
local icons = setmetatable({}, weak)   -- its picture -> w
local clocks = setmetatable({}, weak)  -- its cooldown -> w

function CooldownKeys.Has(frame) return hosts[frame] ~= nil end

local function child(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:EnableMouse(false)
    if level then f:SetFrameLevel(math.max(0, level)) end
    return f
end

-- Texture t drawn past its box, wide units on each side and high over and under it. The same share of both keeps a picture's shape.
local function grow(t, wide, high)
    for i = 1, 4 do t:SetVertexOffset(i, i <= 2 and -wide or wide, i % 2 == 1 and high or -high) end
end

-- A line of the icon's shape, size px thick, on frame f: a filled shape with a hole.
local function newRing(f, layer, sub)
    local t = Render.Solid(f, layer, sub)
    return { t = t, hole = Render.Cutter(f, { t }) }
end
local function layRing(r, w, size)
    r.t:SetTexture(Keys.Art(w, 0).file)
    r.hole:SetTexture(Keys.Art(w, size).hole, "CLAMPTOWHITE", "CLAMPTOWHITE")
    Keys.Place(r.t, w.host, w.wide, 0)
    Keys.Place(r.hole, w.host, w.wide, size)
end

local function mix(a, b, v)
    return { a[1] + (b[1] - a[1]) * v, a[2] + (b[2] - a[2]) * v, a[3] + (b[3] - a[3]) * v }
end

-- == The time ==

local function numbers(cd) return cd.GetCountdownFontString and cd:GetCountdownFontString() or nil end

-- The countdown stands on the tab while a buff's time runs, else in the middle of the icon in Daylight UI's size and color.
local function placeTime(w)
    local cd = w.cds[1]
    local fs = cd and numbers(cd)
    if not fs then return end
    local T, look = w.tabbed and w.tab, w.look
    fs:ClearAllPoints()
    if T then
        fs:SetPoint("CENTER", w.host, "BOTTOMLEFT", T.x, T.y)
        Render.FontFace(fs, Media.FontFile(Style.KEYS.tab.font), T.size, nil)
        fs:SetShadowOffset(0, 0)
        Render.TextColor(fs, w.K.tabText)
    else
        fs:SetPoint("CENTER", cd, "CENTER", look.x, look.y)
        Render.FontFace(fs, w.off and look.font or Media.FontFile(Style.KEYS.font), look.size, look.outline)
        Render.TextColor(fs, look.color)
    end
end

-- The paper tab. It starts a little over the icon's foot and its sides go on along the icon's.
local function dressTab(w)
    local K, S, cd = w.K, Style.KEYS.tab, w.cds[1]
    local T = w.tabKept
    if T then T.frame:Hide() end
    w.tab = nil
    if not cd or K.tabSize <= 0 or w.quiet then return end
    if not T then
        local f = child(w.item or cd)
        T = { frame = f, fill = Render.Unsnapped(Render.Solid(f, "ARTWORK", 1)), outline = Render.Ink(f, "ARTWORK", 2) }
        w.tabKept = T
    end
    w.tab = T
    local unit = Geometry.Px(w.host, 1)
    local slope = 2 * w.wide / w.H
    local h = math.max(1, math.floor(w.H * K.tabSize / unit + 0.5))
    local over, inset, lean = math.floor(w.H * S.over / unit + 0.5) * unit, w.W * S.inset, slope * h
    local across = math.max(1, math.floor((w.W - 2 * inset) / unit + 0.5))
    local x = slope * over - w.wide + inset - lean * unit
    local wide = across + lean
    T.frame:SetFrameLevel(math.max(0, cd:GetFrameLevel() - 1))
    T.frame:ClearAllPoints()
    T.frame:SetPoint("TOPLEFT", w.host, "BOTTOMLEFT", x, over)
    T.frame:SetSize(wide * unit, h * unit)
    local pts, out = { { lean, 0 }, { wide, 0 }, { across, h }, { 0, h } }, math.max(1, K.ink)
    local q = Construct.Grow(pts, -math.min(1, out / 2))
    Render.Quad(T.fill, T.frame, { q[1], q[4], q[2], q[3] }, unit)
    Render.Paint(T.fill, K.tab)
    Render.InkPaint(T.outline, T.frame, wide, h, pts, -out, 0, K.inkColor, 1)
    T.x, T.y, T.size = x + wide * unit / 2, over - h * unit / 2, h * unit * S.text
    T.over = over

    -- One that only ever shows a buff has its tab for good.

    local at = w.always and 1 or T.at or 0
    T.at = at
    T.frame:SetAlpha(at)
    T.frame:SetShown(at > 0)
end

-- The art of cooldown cd's sweep, or nil for Daylight UI's. A buff's time is on the tab, so its picture stays clear.
function CooldownKeys.Swipe(cd)
    local w = clocks[cd]
    if not w then return nil end
    return w.tabbed and not w.K.buffSweep and Media.COMIC.clear or w.art.sweep
end

-- == The buff ==

local function paintLine(w)
    Daylight.ActionBars.Tint(w.st.shapeOuter, mix(w.K.lineColor, w.K.buff, w.lineAt or 0))
end

-- The icon's time is a buff's (buff), and it runs (running). The line turns and the tab comes and goes with an ease.
function CooldownKeys.Follow(item, buff, running, snap)
    local w = hosts[item]
    if not w or w.always then return end
    local tabbed = buff and running and w.tab ~= nil
    if w.buff ~= buff or snap then
        w.buff, w.lineKey = buff, w.lineKey or {}
        Daylight.ActionBars.Ease(w.lineKey, w.lineAt or 0, buff and 1 or 0, snap, function(v)
            w.lineAt = v
            if worn[w.st] == w then paintLine(w) end
        end)
    end
    if w.tabbed == tabbed and not snap then return end
    w.tabbed = tabbed
    placeTime(w)
    for _, cd in ipairs(w.cds) do cd:SetSwipeTexture(CooldownKeys.Swipe(cd)) end
    local T = w.tab
    if not T then return end
    T.frame:Show()
    Daylight.ActionBars.Ease(T, T.at or 0, tabbed and 1 or 0, snap, function(v)
        T.at = v
        T.frame:SetAlpha(v)
        T.frame:SetShown(v > 0)
    end)
end

-- == The tags ==

-- The count stands in from the corner that leans away, and over the tab.
local function placeCount(w, fs)
    fs:ClearAllPoints()
    fs:SetPoint("BOTTOMRIGHT", w.host, "BOTTOMRIGHT", -w.W * Style.KEYS[w.K.shape].count - w.edge, w.edge + (w.always and w.tab and w.tab.over or 0))
end

-- Daylight UI placed count fs at spot of picture icon.
function CooldownKeys.Count(fs, icon, spot)
    local w = icons[icon]
    if not w then return end
    if not w.counts[fs] then w.counts[fs] = { font = { fs:GetFont() }, point = { fs:GetPoint(1) } } end
    Keys.Face(fs, true)
    if spot == nil or spot == "br" then placeCount(w, fs) end
end

-- Gives tag q the shape of the icon in w.
local function fit(q, w) q.art, q.wide, q.shape, q.across = w.art, w.wide, w.shape, w.across end

-- Daylight UI dressed key fs of the icon frame belongs to.
function CooldownKeys.Key(fs, frame)
    local w = hosts[frame]
    if not w then return end
    w.keyTag = w.keyTag or {}
    local q = w.keyTag
    q.fs = fs
    fit(q, w)
    Keys.Tag(w.host, fs, q, w.K, w.H)
end

-- The key's text may have changed.
function CooldownKeys.KeyText(frame)
    local w = hosts[frame]
    local q = w and w.keyTag
    if q and q.tag then Keys.TagShown(q, q.fs) end
end

-- The key goes to opacity a, and its tag with it.
function CooldownKeys.KeyFade(frame, a)
    local w = hosts[frame]
    local q = w and w.keyTag
    if not (q and q.tag) or (q.goal or 1) == a then return end
    q.goal = a
    Daylight.ActionBars.Ease(q, q.at or 1, a, false, function(v)
        q.at = v
        for _, t in ipairs(q.tag.all) do t:SetAlpha(v) end
    end)
end

-- Which hand a weapon's icon stands for, on the same tag.
local function dressHand(w, o)
    local q = w.handTag
    if q then q.frame:SetShown(o.hand ~= nil) end
    if not o.hand then return end
    if not q then
        local f = child(o.top or w.host, o.top and o.top:GetFrameLevel() + 1 or w.host:GetFrameLevel() + 2)
        q = { frame = f, fs = Render.Text(f) }
        w.handTag = q
    end
    fit(q, w)
    Render.FontFace(q.fs, Media.FontFile(Style.KEYS.font), w.look.key)
    q.fs:SetText(o.hand)
    Keys.Tag(w.host, q.fs, q, w.K, w.H)
end

-- == Lighting up ==

-- The rays grow out and back while the frame shows.
local function beat(G, K)
    local on = Daylight.MotionOn() and K.rayTime > 0
    if on and not G.group then
        G.group = G.rays:CreateAnimationGroup()
        G.group:SetLooping("BOUNCE")
        G.scale = G.group:CreateAnimation("Scale")
        G.scale:SetOrigin("CENTER", 0, 0)
        G.scale:SetSmoothing("IN_OUT")
    end
    if not G.group then return end
    if G.time ~= K.rayTime then
        G.time = K.rayTime
        G.group:Stop()
        G.scale:SetDuration(math.max(0.05, K.rayTime / 1000))
        G.scale:SetScaleFrom(Style.KEYS.beat, Style.KEYS.beat)
        G.scale:SetScaleTo(1, 1)
    end
    if on and not G.group:IsPlaying() then G.group:Play() elseif not on then G.group:Stop() end
end

local function hideRing(g, on)
    for _, p in pairs(g.parts or {}) do p.holder:SetAlpha(on and 0 or 1) end
end

-- Daylight UI lit item's glow on its frame g, which it fades in and out. c: the color the player gave the spell, or nil.
function CooldownKeys.Glow(item, g, c)
    local w = hosts[item]
    if not w then return end
    local K, G = w.K, w.glow
    c = c or K.lit
    if not G then
        local f = child(g)
        G = { g = g, frame = f, rays = CreateFrame("Frame", nil, f), line = newRing(f, "OVERLAY", 1) }
        G.ink, G.light = Render.Solid(G.rays, "OVERLAY", 2), Render.Solid(G.rays, "OVERLAY", 3)
        for _, t in ipairs({ G.ink, G.light }) do t:SetAllPoints(G.rays) end
        w.glow = G
        f:SetScript("OnShow", function() if hosts[item] == w then beat(G, w.K) end end)
    end
    hideRing(g, true)
    G.frame:Show()
    local now = { w.host, w.art.file, w.W, w.H, K.line, K.raySize, K.rayAlpha, c[1], c[2], c[3], K.inkColor[1], K.inkColor[2], K.inkColor[3] }
    local same = G.drawn ~= nil
    for i, v in ipairs(now) do same = same and G.drawn[i] == v end
    if not same then
        G.drawn = now
        layRing(G.line, w, K.line)
        Render.Paint(G.line.t, c)
        local side = 2 * Media.RAYS.box * math.min(w.W, w.H) * K.raySize
        G.rays:ClearAllPoints()
        G.rays:SetPoint("CENTER", w.host, "CENTER", 0, 0)
        G.rays:SetSize(math.max(1, side), math.max(1, side))
        G.rays:SetShown(side > 0)
        local file = Media.Nearest(Media.RAYS, side / Geometry.Px(w.host, 1))
        G.ink:SetTexture(file)
        G.ink:SetTexCoord(unpack(Media.RAYS.ink))
        G.light:SetTexture(file)
        G.light:SetTexCoord(unpack(Media.RAYS.light))
        Render.Paint(G.ink, K.inkColor, K.rayAlpha)
        Render.Paint(G.light, c, K.rayAlpha)
    end
    beat(G, K)
end

-- Item came ready: a light in its shape rises and goes. True when it has the look.
function CooldownKeys.Flash(item)
    local w = hosts[item]
    if not w then return false end
    local K = w.K
    if K.flashAlpha <= 0 or K.flashTime <= 0 or not Daylight.MotionOn() then return true end
    if not w.flash then
        local f = child(w.host, w.host:GetFrameLevel() + 5)
        w.flash = { frame = f, t = Render.Solid(f, "OVERLAY", 0) }
    end
    local F = w.flash
    F.t:SetTexture(Keys.Art(w, 0).file)
    Keys.Place(F.t, w.host, w.wide, 0)
    Render.Paint(F.t, K.flash)
    F.frame:Show()
    Daylight.Cooldowns.Tween(F, K.flashTime / 1000, function(p)
        F.frame:SetAlpha(K.flashAlpha * math.sin(math.pi * p))
        if p >= 1 then F.frame:Hide() end
    end)
    return true
end

-- Item goes on cooldown: it dips and springs back. An animation, so nothing on it is laid out again.
function CooldownKeys.Dip(item)
    local w, D = hosts[item], Style.KEYS.dip
    if not (w and Daylight.MotionOn()) then return end
    if not w.dip then
        w.dip = w.host:CreateAnimationGroup()
        for i, way in ipairs({ { 1, D.to, "OUT" }, { D.to, 1, "IN" } }) do
            local a = w.dip:CreateAnimation("Scale")
            a:SetOrder(i)
            a:SetOrigin("CENTER", 0, 0)
            a:SetDuration(D.time / 2)
            a:SetSmoothing(way[3])
            a:SetScaleFrom(way[1], way[1])
            a:SetScaleTo(way[2], way[2])
        end
    end
    w.dip:Stop()
    w.dip:Play()
end

-- == A strike's time left ==

-- The line of a shape's outline from its top left, clockwise. Soft edges come from the shape's own images, so each side is a plain piece
-- that is wider than the line, and only its running end shows. There are sides for the shape with the most.
local function newRun(frame)
    local n = math.max(#Style.KEYS.lean.corners, #Style.KEYS.cut.corners)
    local R = { sides = {}, frame = frame, at = {} }
    for i = 1, n do R.sides[i] = Render.Unsnapped(Render.Solid(frame, "OVERLAY", 1)) end
    R.mask, R.hole = Render.Cutter(frame, R.sides), Render.Cutter(frame, R.sides)
    return R
end

local function layRun(R, w)
    local K, unit, pts, px = w.K, Geometry.Px(w.host, 1), {}, 0
    local size = math.max(1, K.leftSize)
    R.mask:SetTexture(Keys.Art(w, 0).file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    R.hole:SetTexture(Keys.Art(w, size).hole, "CLAMPTOWHITE", "CLAMPTOWHITE")
    Keys.Place(R.mask, w.host, w.wide, 0)
    Keys.Place(R.hole, w.host, w.wide, size)
    for i, p in ipairs(Style.KEYS[K.shape].corners) do
        pts[i] = { (p[1] * (w.W + 2 * w.wide) - w.wide) / unit, p[2] * w.H / unit }
    end
    R.outer, R.inner, R.lengths, R.unit, R.at = Construct.Grow(pts, 2), Construct.Grow(pts, -size - 2), {}, unit, {}
    for i, p in ipairs(pts) do
        local q = pts[i % #pts + 1]
        R.lengths[i] = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
        px = px + R.lengths[i]
        Render.Paint(R.sides[i], K.left)
    end
    for i = #pts + 1, #R.sides do R.sides[i]:Hide() end
    R.whole = px
end

local function along(a, b, v) return { a[1] + (b[1] - a[1]) * v, a[2] + (b[2] - a[2]) * v } end

local function drawRun(R, w, share)
    local left = share * R.whole
    for i, long in ipairs(R.lengths) do
        local t, v = R.sides[i], math.max(0, math.min(1, left / long))
        left = left - long
        if R.at[i] ~= v then
            R.at[i] = v
            t:SetShown(v > 0)
            if v > 0 then
                local j = i % #R.lengths + 1
                local a, b, c, d = R.outer[i], R.outer[j], R.inner[j], R.inner[i]
                Render.Quad(t, w.host, { a, d, along(a, b, v), along(d, c, v) }, R.unit)
            end
        end
    end
end

-- Daylight UI runs item's time left (share, 0 to 1) in its own pieces p: the line there is ours from now on.
function CooldownKeys.Left(item, p, share)
    local w = hosts[item]
    if not w then return end
    if not w.run then
        w.run = newRun(p.frame)
        w.run.trace = { Draw = function(v) drawRun(w.run, w, v) end }
    end
    if p.trace == w.run.trace and w.run.laid == w.version then return end
    if p.trace and p.trace ~= w.run.trace then
        w.theirs = p.trace
        p.trace.Draw(0)
    end
    w.run.laid = w.version
    layRun(w.run, w)
    if p.text then Keys.Face(p.text, true) end
    p.trace, w.runParts = w.run.trace, p
    p.trace.Draw(share)
end

-- == An icon ==

-- The wash over the icon of the stance you are in, t: cut to the shape.
function CooldownKeys.Wash(item, t)
    local w = hosts[item]
    if not w or w.wash == t then return end
    w.wash = t
    t:AddMaskTexture(w.st.shapeMask)
    grow(t, w.wide, w.wide * w.H / w.W)
end

function CooldownKeys.Washed(item)
    local w = hosts[item]
    return w ~= nil and w.wash ~= nil
end

-- Daylight UI placed item again, its cooldown on the icon's box.
function CooldownKeys.Placed(item)
    local w = hosts[item]
    if not w then return end
    for _, cd in ipairs(w.cds) do Keys.Place(cd, w.host, w.wide, w.edge) end
    placeTime(w)
end

-- Daylight UI set the size and color of cooldown cd's numbers, and whether they show: a tab goes with them.
function CooldownKeys.Numbers(cd, size, color, on)
    local w = clocks[cd]
    if not w then return end
    w.look.size, w.look.color = size, color
    if on == w.quiet then
        w.quiet = not on
        dressTab(w)
        w.tabbed = w.tab ~= nil and (w.always or w.tabbed == true)
        cd:SetSwipeTexture(CooldownKeys.Swipe(cd))
    end
    placeTime(w)
end

local function lift(w, o, by)
    for _, f in ipairs(o.over) do f:SetFrameLevel(math.max(0, f:GetFrameLevel() + by)) end
    if o.item and type(o.item.cdLevel) == "number" then o.item.cdLevel = o.item.cdLevel + by end   -- Daylight UI's note of it (CdmOwn)
    w.lifted = by > 0 and o or nil
end

-- Gives pieces st the art of look K's shape, at the size they last had. Their places stay.
function CooldownKeys.Cover(st, K)
    Keys.Paper(st, K.shape, worn[st] and worn[st].across)
end

-- Daylight UI just drew the icon of pieces st in look K. o: host its frame, W and H in units, icon its picture, overlays the washes
-- over it, cds its cooldowns, over the frames that go up a level so the tab fits under them, look the numbers' { size, color, x, y, font,
-- outline } and key, a key's size, counts its counts by their spot; item for one that follows a spell, always for one that only ever
-- shows a buff, holder a frame it is also known by, top its texts' frame, hand "MH" or "OH", quiet with no countdown.
function CooldownKeys.Dress(st, o, K)
    if not (o.W and o.H and o.W > 0 and o.H > 0) then return end
    local w = worn[st]
    if not w then
        w = { st = st, version = 0, counts = {} }
        worn[st] = w
    end
    w.K, w.host, w.W, w.H, w.icon, w.overlays, w.cds, w.look, w.always = K, o.host, o.W, o.H, o.icon, o.overlays, o.cds, o.look, o.always
    w.edge, w.version, w.item, w.quiet = Geometry.Px(o.host, K.line + K.ink), w.version + 1, o.item, o.quiet
    Keys.Shape(o.host, st, w, K, o.W, o.H)

    hosts[o.host] = w
    if o.holder then hosts[o.holder] = w end
    if o.top then hosts[o.top] = w end
    icons[o.icon] = w

    local high = w.wide * o.H / o.W
    grow(o.icon, w.wide, high)
    for _, t in pairs(o.overlays) do grow(t, w.wide, high) end
    if w.wash then grow(w.wash, w.wide, high) end
    for _, cd in ipairs(o.cds) do
        clocks[cd] = w
        Keys.Place(cd, o.host, w.wide, w.edge)
    end

    if not w.lifted then lift(w, o, 1) end
    dressTab(w)
    if o.always then w.lineAt, w.tabbed = 1, w.tab ~= nil else w.tabbed = w.tab ~= nil and w.tabbed == true end
    for _, cd in ipairs(o.cds) do cd:SetSwipeTexture(CooldownKeys.Swipe(cd)) end
    paintLine(w)
    placeTime(w)
    for fs, spot in pairs(o.counts) do CooldownKeys.Count(fs, o.icon, spot) end
    dressHand(w, o)
    if w.keyTag and w.keyTag.fs then CooldownKeys.Key(w.keyTag.fs, o.host) end
end

-- Daylight UI drew the icon of pieces st in its own look: PenUltimate UI's pieces and places go.
function CooldownKeys.Undress(st)
    local w = worn[st]
    if not w then return end
    worn[st] = nil
    for _, list in ipairs({ hosts, icons, clocks }) do
        for key, v in pairs(list) do if v == w then list[key] = nil end end
    end
    grow(w.icon, 0, 0)
    for _, t in pairs(w.overlays) do grow(t, 0, 0) end
    if w.wash then
        grow(w.wash, 0, 0)
        w.wash:RemoveMaskTexture(st.shapeMask)
    end
    w.tabbed, w.off = false, true
    for fs, was in pairs(w.counts) do
        if was.font[1] then Render.FontFace(fs, was.font[1], was.font[2], was.font[3]) end
        if was.point[1] then
            fs:ClearAllPoints()
            fs:SetPoint(unpack(was.point, 1, 5))
        end
    end
    for _, cd in ipairs(w.cds) do
        cd:ClearAllPoints()
        cd:SetAllPoints(w.icon)
    end
    placeTime(w)
    if w.lifted then lift(w, w.lifted, -1) end
    if w.tabKept then w.tabKept.frame:Hide() end
    if w.handTag then w.handTag.frame:Hide() end
    if w.keyTag and w.keyTag.tag then
        for _, t in ipairs(w.keyTag.tag.all) do t:Hide() end
    end
    if w.glow then
        w.glow.frame:Hide()
        hideRing(w.glow.g, false)
    end
    if w.flash then w.flash.frame:Hide() end

    if w.runParts then
        w.run.trace.Draw(0)
        w.runParts.trace = w.theirs
    end
end
