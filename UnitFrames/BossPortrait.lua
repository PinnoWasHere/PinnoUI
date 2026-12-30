-- Boss frames' own portrait panel (Study 078, temp/boss-frames-spec.md "Portrait panel"): a fixed
-- box standing off to the body's left, not Eyes.lua's panel that opens over the body's top in a
-- fight. Static: no rest/open states, no figure, no interrupt cut (not yet built; see
-- temp/boss-frames-spec.md "States: Interrupted"). A unit factory part (Player.New's D.parts), the
-- same shape Eyes.lua's is, so boss keeps Eyes.lua's own Player/Target look untouched.

local _, ns = ...
if not ns.ready then return end

local Player, Style, Render, Media, Geometry, Construct = ns.Player, ns.Style, ns.Render, ns.Media, ns.Geometry, ns.Construct
local EYES, REF = Style.EYES, Player.REF

local BossPortrait = {}
ns.BossPortrait = BossPortrait

-- The box, reference px (temp/boss-frames-spec.md "Overview"): x -108 to 20, y -21 to 53, 128 x 74.
-- Study 078's own shear, 0.225 px sideways each way per 1 px of height: the panel is a
-- parallelogram sliding sideways as it goes down, the same width top to bottom (its corners,
-- "Portrait panel": (-91.35,-21), (36.65,-21), (3.35,53), (-124.65,53), each 16.65 off the box's
-- own left or right edge), not the symmetric taper Render.Slab draws for other pieces.
local BOX = { x = -108, y = -21, w = 128, h = 74 }
local LEAN_SHARE = 0.225
local LINE = { ink = 2, white = 2 }
local PORTRAIT = Style.BOSS.portrait
-- The dots over the box's lower share (Study 078: "#7d1f1b, 6 apart, from y 8.6 to the foot"),
-- multiplied over the art: the same growing-dot mask the target frame's own eye panel uses
-- (Render.EyePanelPaint), so a dot darkens a light pixel of the art and all but disappears over an
-- already-dark one, instead of stamping a flat color on top of it.

-- The panel's own corners at y0 to y1 inside the box (0 top, h foot), top left, bottom left, top
-- right, bottom right: Render.Quad's own order, for the shear above.
local function corners(w, h, lean, y0, y1)
    local function edge(y) return lean * (1 - 2 * y / h) end
    return { { edge(y0), y0 }, { edge(y1), y1 }, { w + edge(y0), y0 }, { w + edge(y1), y1 } }
end

function BossPortrait.New(I, o)
    local P = {}
    local box, area, back, art, dots, dotsMask, ink, white

    local function build()
        if box then return true end
        local f = I.Frame()
        if not (f and f.frame and f.health) then return false end
        box = CreateFrame("Frame", nil, f.frame)
        box:EnableMouse(false)
        area = Render.Area(box, "ARTWORK", 0)
        back, art, dots = Render.Area(box, "ARTWORK", 1), Render.Area(box, "ARTWORK", 2), Render.Area(box, "ARTWORK", 3)
        for _, t in ipairs({ back, art, dots }) do Render.Unsnapped(t) end
        back:SetTexture(Media.WHITE, "CLAMP", "CLAMP")
        art:SetTexture(Media.EYES .. "BOSS.tga")
        dots:SetTexture(Media.EYES .. "BOSS.tga")
        dotsMask = Render.FileMask(box, Media.COMIC.dots.left)
        dots:AddMaskTexture(dotsMask)
        ink, white = Render.Ink(box, "BORDER", 0), Render.Ink(box, "BORDER", 1)
        return true
    end

    local function paint()
        local f = I.Frame()
        local k = f.px.k / REF
        local unit = Geometry.Px(box, 1)
        local w, h, lean = BOX.w * k, BOX.h * k, BOX.h * k * LEAN_SHARE
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", f.health, "TOPLEFT", BOX.x * k * unit, -BOX.y * k * unit)
        box:SetSize(math.max(1, w * unit), math.max(1, h * unit))
        area:SetAllPoints(box)

        -- The back fill and the ink border, over the panel's own sheared shape: no mask, since a
        -- mask here does not follow a vertex-skewed quad (confirmed against every leaning mask
        -- in this codebase and in DaylightUI, which always skew the content, never the mask).
        Render.Quad(back, area, corners(w, h, lean, 0, h), unit)
        Render.Paint(back, PORTRAIT.back, 1)
        local pts = { { w + lean, 0 }, { w - lean, h }, { -lean, h }, { lean, 0 } }
        Render.InkPaint(ink, area, w, h, pts, 0, LINE.ink * k, Style.COMIC.ink, 1)
        Render.InkPaint(white, area, w, h, pts, LINE.ink * k, (LINE.ink + LINE.white) * k, Style.COMIC.white, 1)

        -- The art, its own aspect's crop centered on Style.EYES.art.BOSS's anchor (the same formula
        -- Eyes.lua's own panel uses for every face), cropped by texture coordinate rather than
        -- oversized and masked, tinted left to right, then skewed with the panel.
        local q = math.max(0, math.min(1, (BOX.h - EYES.rest) / (EYES.full - EYES.rest)))
        local ax, ay, aw, ah = Construct.EyeArt(w, { x = 0, y = 0, w = w, h = h }, EYES.art.BOSS.aspect, EYES.art.BOSS, q, EYES)
        local u0, u1, v0, v1 = -ax / aw, (w - ax) / aw, -ay / ah, (h - ay) / ah
        art:SetTexCoord(u0, u1, v0, v1)
        Render.Quad(art, area, corners(w, h, lean, 0, h), unit)
        Render.PaintPair(art, PORTRAIT.tint.near, PORTRAIT.tint.far, 1)

        -- The dots: the same art, cropped and skewed exactly as the art layer above, multiplied dark
        -- red, showing only through the growing-dot mask (so a dot darkens a light pixel and nearly
        -- vanishes over an already-dark one, rather than stamping flat color over the face).
        dots:SetTexCoord(u0, u1, v0, v1)
        Render.Quad(dots, area, corners(w, h, lean, 0, h), unit)
        Render.Paint(dots, PORTRAIT.dots, 1)
        dotsMask:ClearAllPoints()
        dotsMask:SetPoint("TOPLEFT", area, "TOPLEFT")
        dotsMask:SetSize(math.max(1, w * unit), math.max(1, h * unit))

        ns.Passage.Frame(box, true)
    end

    function P.Layout()
        if not build() then return end
        box:SetFrameLevel(math.max(0, I.Frame().health:GetFrameLevel() - 1))
        paint()
    end

    function P.Start()
        if not build() then return end
        P.Layout()
    end

    function P.Stop()
        if box then ns.Passage.Frame(box, false) end
    end

    return P
end

local D = Player.UNITS.boss
if D then
    local parts = { unpack(D.parts or {}) }
    parts[#parts + 1] = BossPortrait
    D.parts = parts
end
