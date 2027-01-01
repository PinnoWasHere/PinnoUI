-- Click to reveal (Study 059-J data-reveal; docs/tasks/preview-reveal.yaml): a part of the Settings Preview
-- is outlined under the pointer, and a click on it opens the section that holds its settings.
--
-- A page names its preview's parts in its preview inputs (Workspace.PreviewOf): parts = { { to, at }, ... }.
-- to: the place the part opens, { page = module id, section = tab id, row = a card's title or a row's label as
-- shown, nil for the section's top }. at(add): calls add(region) for each drawn region of the part: a frame, a
-- text, or a list of them that count as one. A nil or hidden region is skipped.
--
-- One layer over the preview's world reads the parts: a button placed on the part under the pointer, so
-- everything else in the world keeps its own mouse. It reads places alone, never a value a bar shows.

local _, ns = ...
if not ns.ready then return end

local Controls, Daylight, Geometry, Layout, Render, Shell, Style = ns.Controls, ns.Daylight, ns.Geometry, ns.Layout,
    ns.Render, ns.Shell, ns.Style

local Reveal = {}
ns.WorkspaceReveal = Reveal

local max, min = math.max, math.min

Reveal.AGAIN = 0.1       -- s the places read stay in use while the pointer is over the world

-- A part that opens row of page's section: nil for the section's top.
function Reveal.Part(page, section, row, at) return { to = { page = page, section = section, row = row }, at = at } end

-- == A unit frame's parts ==

local function auraRow(kind)
    return function(I, _, add)
        local set = I.AuraSet()
        local row = set and set[kind]
        local box = row and (row.container or row)
        add(box and box.placed)
    end
end

local function icon(kind)
    return function(I, _, add) add(I.icons and I.icons.Of(kind)) end
end

-- What each part of preview instance I (Player.New), whose frame is f, draws.
Reveal.UNIT = {
    health = function(_, f, add) add(f.health) end,
    power = function(_, f, add) add(f.power) end,
    rail = function(_, f, add) add(f.rail.frame) end,
    rank = function(_, f, add) add(f.rail.crest) end,
    name = function(_, f, add) add(f.text.name) end,
    cast = function(I, _, add) add(I.cast and I.cast.bar and I.cast.bar.frame) end,
    swing = function(I, _, add)
        for _, lane in pairs(I.swing and I.swing.lanes or {}) do add(lane.b.frame) end
    end,
    portrait = function(I, _, add)
        for _, p in ipairs(I.Parts()) do add(p.Box and p.Box()) end
    end,
    buffs = auraRow("buff"),
    debuffs = auraRow("debuff"),
    control = auraRow("cc"),
    combo = function(I, _, add) add(I.points and I.points.row) end,
    threatTag = function(I, _, add) add(I.signals and I.signals.Tag()) end,
    killSkull = function(I, _, add) add(I.signals and I.signals.Skull()) end,
    dotShade = function(I, _, add)
        local veil = I.signals and I.signals.Veil()
        add(veil and veil.bar:GetStatusBarTexture())
    end,
    markerIcon = icon("marker"), leaderIcon = icon("leader"), roleIcon = icon("role"), pvpIcon = icon("pvp"),
    readyIcon = icon("ready"), summonIcon = icon("summon"), rezIcon = icon("rez"),
}

-- The parts of the unit frames each(fn) gives, one by one. places: a name in Reveal.UNIT -> the part's to.
function Reveal.Unit(each, places)
    local parts = {}
    for name, to in pairs(places) do
        local regions = Reveal.UNIT[name]
        parts[#parts + 1] = { to = to, at = function(add)
            each(function(I)
                local f = I.Frame()
                if f then regions(I, f, add) end
            end)
        end }
    end
    return parts
end

-- each for the one instance get() gives, nil before its first draw.
function Reveal.One(get)
    return function(fn)
        local I = get()
        if I then fn(I) end
    end
end

-- == Places ==

local function plain(v) return Geometry.Readable(v) and v or nil end

local function alphaOf(region)
    if region.GetEffectiveAlpha then return plain(region:GetEffectiveAlpha()) end
    local own, under = plain(region:GetAlpha()), plain(region:GetParent():GetEffectiveAlpha())
    return own and under and own * under
end

-- The box region draws in, l, r, t, b in screen px, cut to every frame that clips it, and its level; nil for one
-- that is not in sight.
local function boxOf(region)
    if not region.GetLeft then
        local l, r, t, b, level
        for _, one in ipairs(region) do
            local ol, orr, ot, ob, at = boxOf(one)
            if ol then
                l, r, t, b = min(l or ol, ol), max(r or orr, orr), max(t or ot, ot), min(b or ob, ob)
                level = max(level or at, at)
            end
        end
        return l, r, t, b, level
    end
    if region:IsVisible() ~= true or (alphaOf(region) or 0) <= 0 then return nil end
    local l, r, t, b = Geometry.ScreenRect(region)
    local frame = region:GetParent()
    while l and frame do
        if frame.DoesClipChildren and frame:DoesClipChildren() then
            local cl, cr, ct, cb = Geometry.ScreenRect(frame)
            if not cl then return nil end
            l, r, t, b = max(l, cl), min(r, cr), min(t, ct), max(b, cb)
        end
        frame = frame:GetParent()
    end
    if not l or r <= l or t <= b then return nil end
    return l, r, t, b, plain((region.GetFrameLevel and region or region:GetParent()):GetFrameLevel()) or 0
end

-- Every region of parts now in sight inside world, as { part, x, y, w, h (whole screen px from world's top left), level }.
-- listed(to): whether the place can be opened now.
function Reveal.Places(parts, world, listed)
    local out = {}
    local wl, wr, wt, wb = Geometry.ScreenRect(world)
    if not wl then return out end
    for _, part in ipairs(parts) do
        if listed(part.to) then
            part.at(function(region)
                if not region then return end
                local l, r, t, b, level = boxOf(region)
                if not l then return end
                local x, y = Geometry.Snap(max(l, wl) - wl), Geometry.Snap(wt - min(t, wt))
                local w, h = Geometry.Snap(min(r, wr) - wl) - x, Geometry.Snap(wt - max(b, wb)) - y
                if w > 0 and h > 0 then out[#out + 1] = { part = part, x = x, y = y, w = w, h = h, level = level } end
            end)
        end
    end
    return out
end

-- The smallest of places at x, y; of two as small, the one drawn over the other.
function Reveal.Under(places, x, y)
    local best
    for _, p in ipairs(places) do
        if x >= p.x and x < p.x + p.w and y >= p.y and y < p.y + p.h then
            local less = best and p.w * p.h - best.w * best.h
            if not best or less < 0 or less == 0 and p.level > best.level then best = p end
        end
    end
    return best
end

-- == The layer ==

local Layer = {}
Layer.__index = Layer

-- The layer over world, the preview's rounded frame. o: open(to) (a click), listed(to), still() (true while
-- nothing may light).
function Reveal.New(world, o)
    local L = setmetatable({ world = world, o = o, left = 0 }, Layer)
    local spot = CreateFrame("Button", nil, world)
    spot:SetFrameLevel(world:GetFrameLevel() + 2)
    spot:Hide()
    L.spot = spot
    L.ring = CreateFrame("Frame", nil, world)
    L.ring:SetFrameLevel(world:GetFrameLevel() + 1)
    L.ring:EnableMouse(false)
    L.ring:SetAlpha(0)
    L.view = Render.NewView(L.ring, { id = "reveal", on = L.ring })

    -- The client says whether the pointer reaches the button: a list or a window over it takes the pointer first.

    spot:SetScript("OnEnter", function()
        Controls.ClearForeignTip(spot)
        L:Light(true)
    end)
    spot:SetScript("OnLeave", function() L:Light(false) end)
    spot:SetScript("OnHide", function() L:Light(false) end)
    spot:SetScript("OnClick", function()
        if L.on then o.open(L.on.part.to) end
    end)
    L.driver = CreateFrame("Frame", nil, world)
    L.step = function(_, dt) L:Step(dt) end
    return L
end

-- The page shown has these parts, nil for none.
function Layer:Page(parts)
    if parts == self.parts then return end
    self.parts, self.places = parts, nil
    self:Leave()
    self.driver:SetScript("OnUpdate", parts and self.step or nil)
end

function Layer:Light(on)
    if on == (self.lit == true) then return end
    self.lit = on
    Daylight.Fade(self.ring, on and 1 or 0, "FAST")
end

function Layer:Leave()
    if not self.on then return end
    self.on = nil
    self.spot:Hide()
end

-- The pointer in px from the world's top left, y down; nil outside it.
function Layer:Pointer()
    local l, r, t, b = Geometry.ScreenRect(self.world)
    local x, y = GetCursorPosition()
    if not (l and plain(x) and plain(y)) then return nil end
    local unit = Geometry.Px(self.world, 1) * self.world:GetEffectiveScale()
    x, y = x / unit, y / unit
    if x < l or x >= r or y > t or y <= b then return nil end
    return x - l, t - y
end

function Layer:Step(dt)
    local x, y
    if not self.o.still() then x, y = self:Pointer() end
    if not x then
        self.places = nil
        return self:Leave()
    end
    self.left = self.left - dt
    if not self.places or self.left <= 0 then
        self.places, self.left = Reveal.Places(self.parts, self.world, self.o.listed), Reveal.AGAIN
    end
    local at = Reveal.Under(self.places, x, y)
    if not at then return self:Leave() end
    self:Stand(at)
end

-- Puts the button on place at, and the line round it.
function Layer:Stand(at)
    local was = self.on
    self.on = at
    if was and was.x == at.x and was.y == at.y and was.w == at.w and was.h == at.h then return end
    local s = Layout.Scale(self.world:GetParent())
    local line = max(1, Layout.Px(Style.SHELL.reveal.line, s))
    local out = line + Layout.Px(Style.SHELL.reveal.gap, s)
    local w, h = at.w + 2 * out, at.h + 2 * out
    self.spot:ClearAllPoints()
    Geometry.At(self.spot, self.world, at.x, at.y, at.w, at.h)
    self.ring:ClearAllPoints()
    Geometry.At(self.ring, self.world, at.x - out, at.y - out, w, h)
    Render.Execute(self.view, Shell.Reveal("reveal", w, h, line, Style.Accent()))
    self.spot:Show()
end
