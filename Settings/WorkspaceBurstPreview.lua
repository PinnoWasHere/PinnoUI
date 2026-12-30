-- Global appearance's preview of a burst and the line round big lettering (Look/Burst.lua): a level on its burst, at the size of the level up
-- banner's.

local _, ns = ...
if not ns.ready then return end

local Burst, Geometry, Media, Render, Style, WPv = ns.Burst, ns.Geometry, ns.Media, ns.Render, ns.Style, ns.WorkspacePreview

local BP = {}
ns.WorkspaceBurstPreview = BP

-- In px: the burst's longest point up, and its number's letters.
local R, SIZE, LEVEL = 86, 76, "31"

local stage = WPv.NewStage({}, true)
local star, number

local function face(fs) Render.Font(fs, Style.TYPE.title.font, SIZE, { outline = "", shadow = false }) end

local function lay()
    local f, px = stage.frame, Geometry.Px(stage.frame, 1)
    if not star then
        star, number = Burst.New(f, "ARTWORK", 0), Render.Text(f)
        star.box:SetPoint("CENTER")
        number:SetPoint("CENTER")
        number:SetText(LEVEL)
    end
    Burst.Paint(star, R, Style.COMIC.gold, 1, px)
    face(number)
    Render.TextColor(number, Style.COMIC.text, 1)
    Burst.Letters(number, SIZE * px, Style.BURST.lines.number, face)
    return Geometry.Even(2 * R * Media.COMIC.star.wide), Geometry.Even(2 * R * Media.COMIC.star.high)
end

function BP.Draw(frame) stage.Draw(frame, lay) end

function BP.Px(s) return WPv.Tall(Geometry.Even(2 * R * Media.COMIC.star.high), 8, s) end

-- Calls add for the burst, or for the number on it.
function BP.Star(add) add(star and star.fill) end
function BP.Number(add) add(number) end
