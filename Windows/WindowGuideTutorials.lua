-- The Tutorials page of retail's adventure guide, as Study 078 draws it: the game's picture up to a slanted line, and beside it the offer on a gold
-- tag, what it is, and the button that starts it.
--
-- The game keeps every word, the picture and the click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Media = ns.Style, ns.Render, ns.Geometry, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo, place = page.undo, page.Place

local Tutorials = {}
Guide.Tutorials = Tutorials
Guide.Add(Tutorials)

-- In reference px (Study 078). picture: its place in the window, and how wide it is at its top and foot. cut: the slanted line. tag: the offer's
-- place, its letters and the room for it. words: their place, letters, width and the room between two rows. start: the button's place, size and
-- letters, and how far under the words it is at least. inset: the share of the game's picture left off at its left end, and at its top and foot.
local AT = { picture = { 5, 55, 1030, 680, 555, 465 }, cut = 6, tag = { 590, 185, 28, 426 }, words = { 596, 262, 18, 404, 6 }, start = { 596, 427, 190, 40, 20, 30 }, inset = { 0.024, 0.05 } }

local ART = "adventureguide-tutorial-rpe"

local pane                                          -- PenUltimate UI's pieces on the page

function Tutorials.Pane() return pane end

-- The part of the game's picture that fills w by h, from its left end: past the figure there is only parchment, for the game's words.
local function part(w, h)
    local a, i = C_Texture.GetAtlasInfo(ART), AT.inset
    local down = 1 - 2 * i[2]
    local across = a and math.min(w / h * down * a.height / a.width, 1 - i[1]) or 1 - i[1]
    return { left = i[1], right = i[1] + across, top = i[2], bottom = 1 - i[2] }
end

function Tutorials.whole(f)
    local o = f.TutorialsFrame and f.TutorialsFrame.Contents
    return o and o.Header and o.Description and o.StartButton and true or false
end

function Tutorials.dress(f)
    local o, P, T, W, S = f.TutorialsFrame.Contents, AT.picture, AT.tag, AT.words, AT.start
    if not pane then
        pane = CreateFrame("Frame", nil, o)
        pane:SetFrameLevel(o:GetFrameLevel())
        hang(pane, f, P[1], P[2], P[3], P[4])
        pane.picture, pane.cut = Render.Unsnapped(Render.Solid(pane, "BACKGROUND", 0)), Render.Unsnapped(Render.Solid(pane, "BACKGROUND", 1))
        pane.tag = Game.Tag(o, o.Header, T[3], 1)
        pane.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", T[1] * U, -T[2] * U)
    end
    pane:Show()
    undo[#undo + 1] = function() pane:Hide() end
    page.Clear(o)
    pane.tag.Dress(page)
    local layer, level = o.Header:GetDrawLayer()
    o.Header:SetDrawLayer("OVERLAY")                -- the tag is drawn over the game's layer
    undo[#undo + 1] = function() o.Header:SetDrawLayer(layer, level) end
    page.Face(o.Description, Media.WindowFile("body"), W[3], "LEFT")
    place(o.Description, W[4], 0, "TOPLEFT", f, "TOPLEFT", W[1] * U, -W[2] * U)
    local spacing = o.Description:GetSpacing()
    o.Description:SetSpacing(W[5] * U)
    undo[#undo + 1] = function() o.Description:SetSpacing(spacing) end
    local under = math.max(S[2], W[2] + o.Description:GetStringHeight() / U + S[6])
    page.Button(o.StartButton, S[3], S[4], nil, true, S[5], "TOPLEFT", f, "TOPLEFT", S[1] * U, -under * U)
end

function Tutorials.paint(v)
    local o, P, T = rawget(_G, "EncounterJournal").TutorialsFrame.Contents, AT.picture, AT.tag
    local px = Geometry.Px(pane, 1)
    local k = U / px
    Game.Slant(pane.picture, pane, ART, part(P[5], P[4]), P[4], 0, 0, P[5], P[6])
    Render.Stroke(pane.cut, pane, { P[5] * k, 0 }, { P[6] * k, P[4] * k }, AT.cut * k, AT.cut * k, px)
    Render.Paint(pane.cut, C.ink, 1)

    -- A long offer is written smaller, so its tag stays in the window.

    Render.Face(o.Header, Media.FontFile(Style.TYPE.title.font), T[3] * U)
    local wide = o.Header:GetUnboundedStringWidth() / U + 1.15 * T[3]
    if wide > T[4] then Render.Face(o.Header, Media.FontFile(Style.TYPE.title.font), T[3] * T[4] / wide * U) end
    pane.tag.Paint(C.gold)
    page.Letters(o.Description, v.controlText.color)
    page.PaintButton(o.StartButton)
end
