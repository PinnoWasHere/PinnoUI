local stub = require("stub")
local R = require("reach")
local LR = require("lfgretail")
local FW = require("lfgfind")

-- Retail's group finder in PenUltimate UI's look (Study 078), on Daylight UI's real window and its fake game: the list of pages, Mythic+ and
-- Find a group. Each is opened, used and given back.

local G = FW.G

local function click(b)
    stub.Key(function() b:Click() end)
    LR.Settle(8)
end

-- As the client, a part of a picture set by its four sides reads back as its four corners.
local function corners()
    local W = stub.Widget
    local get = W.GetTexCoord
    function W:GetTexCoord()
        local l, r, t, b, more = get(self)
        if more then return get(self) end
        return l, t, l, b, r, t, r, b
    end
    stub.onReset = stub.onReset or {}
    stub.onReset[#stub.onReset + 1] = function() W.GetTexCoord, _G.C_CVar = get, nil end
end

local function open(id, world)
    local DUI, ns = R.load(function()
        _G.C_CVar = { GetCVar = function() end, SetCVar = function() end }
        world()
        corners()
    end, { game = "retail" })
    stub.measure = stub.PixelMeasure()
    LR.Settle(3)
    R.set(ns, "enabled", true)
    LR.Key("dungeons")
    local F = DUI.Lfg.Retail
    F.Show(id)
    LR.Settle(8)
    return F, ns
end

-- The fake game never runs OnSizeChanged, which sizes the pages.
local function keys()
    local F, ns = open("keys", LR.world({ keys = {} }))
    local p = F.frame.pages.keys
    p.main:SetSize(700, 560)
    p.Refill()
    LR.Settle(8)
    R.noErrors()
    return F, ns, p
end

local function groups()
    local F, ns = open("find:2", FW.world({
        groups = { G(1, { name = "KR weekly" }), G(2, { name = "Altar, first time is fine" }), G(3, { name = "Blinding Vale push" }) },
        apps = { [2] = { "applied", nil, 250, "DAMAGER" }, [3] = { "declined" } },
    }))
    local p = F.frame.pages.find
    p:SetSize(F.frame:GetWidth() - 212, F.frame:GetHeight() - 63)
    p.table:Layout()
    FW.Answer()
    LR.Settle(8)
    R.noErrors()
    return F, ns, p
end

local function row(p, id)
    for _, b in pairs(p.table.shown) do if b.data and b.data.id == id then return b end end
end

local function tile(p, name)
    for _, b in ipairs(p.tiles) do if b:IsShown() and b.name:GetText() == name then return b end end
end

-- The white line round a picked dungeon, the lowest of its pieces.
local function ringed(b)
    for _, t in ipairs({ b:GetRegions() }) do
        local layer, sub = t:GetDrawLayer()
        if layer == "BACKGROUND" and sub == 1 then return t:IsShown() and t:GetVertexColor() == 1 end
    end
end

-- Whether a shown picture on f has color c.
local function has(f, c)
    for _, t in ipairs({ f:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsShown() then
            local r, g, b, a = t:GetVertexColor()
            if (a or 1) > 0 and math.abs(r - c[1]) + math.abs(g - c[2]) + math.abs(b - c[3]) < 0.01 then return true end
        end
    end
    return false
end

local function file(ns, fs) return fs:GetFont() == ns.Media.FontFile(ns.Style.TYPE.title.font) end
local function ink(fs) return { fs:GetTextColor() } end

T.test("group finder: the headings of its list are in their own words and the title font, and go back to capitals", function()
    local F, ns = keys()
    local h = F.rail.heads[1].text
    local mine = h:GetText()
    T.truthy(mine ~= mine:upper(), "not in capitals: " .. mine)
    T.truthy(file(ns, h), "in the title font")
    R.set(ns, "otherOn", false)
    LR.Settle(8)
    T.eq(h:GetText(), mine:upper(), "off: Daylight UI's capitals")
    T.falsy(file(ns, h), "in its own font")
    R.set(ns, "otherOn", true)
    LR.Settle(8)
    T.eq(h:GetText(), mine, "and on again")
    R.noErrors()
end)

T.test("group finder, Mythic+: picture cards, the picked one lit, and the card's picture as high as drawn", function()
    local _, _, p = keys()
    T.near(p.card.art:GetHeight(), 150, 1e-6, "the card's picture")
    local first, other = tile(p, "Altar of Fangs"), tile(p, "Voidscar Arena")
    T.falsy(first.trace.top:IsShown(), "Daylight UI's outline is hidden")
    T.eq(first.icon:GetTexture(), first.data.art, "the dungeon's picture, not its icon")
    for _, b in ipairs(p.affixes) do if b:IsShown() then T.falsy(b.ring:IsShown() and b.ring:GetAlpha() > 0, "an affix has no round ring") end end
    T.truthy(ringed(first) and not ringed(other), "the picked one alone has the white line")

    click(other)
    stub.Advance(1)
    LR.Settle(8)
    T.eq(p.card.title:GetText(), "Voidscar Arena", "a click picks a dungeon")
    T.truthy(ringed(other) and not ringed(first), "and the white line goes with it")
    T.near(p.card.art:GetHeight(), 150, 1e-6, "the card's picture is still as drawn")
    R.noErrors()
end)

T.test("group finder, Mythic+: off gives Daylight UI's page back", function()
    local _, ns, p = keys()
    local b = tile(p, "Altar of Fangs")
    R.set(ns, "otherOn", false)
    LR.Settle(8)
    T.near(p.card.art:GetHeight(), 96, 1e-6, "the card's picture is Daylight UI's")
    T.eq(b.icon:GetTexture(), b.data.icon, "the dungeon's icon")
    T.truthy(b.trace.top:IsShown(), "its outline")
    T.falsy(ringed(b), "no white line")
    R.set(ns, "otherOn", true)
    LR.Settle(8)
    T.near(p.card.art:GetHeight(), 150, 1e-6, "and on again")
    R.noErrors()
end)

T.test("group finder, Find a group: wide pictures, the sign-ups on tags in one color", function()
    local _, ns, p = groups()
    T.eq(#p.table.rows, 3, "every group is listed")
    local plain, waits, no = row(p, 1), row(p, 2), row(p, 3)
    T.near(plain.edge:GetWidth(), 62, 1e-6, "a group's picture is wide")
    T.near(plain.edge:GetHeight(), 36, 1e-6, "and low")
    T.falsy(waits.state:GetText():find("|c", 1, true), "the clock has none of Daylight UI's colors")
    R.near(ink(waits.state), ns.Style.Letters(ns.Style.COMIC.gold), "its letters read on gold")
    R.near(ink(no.state), ns.Style.Letters(ns.Style.HARM), "a refusal's on red")
    local C, S = ns.Style.COMIC, ns.Style
    T.truthy(has(waits, C.gold) and not has(waits, S.HARM), "one that waits is on gold")
    T.truthy(has(no, S.HARM) and not has(no, C.gold), "one refused is on red")
    T.falsy(has(plain, C.gold) or has(plain, S.HARM), "one with no sign-up has no tag")
    local plate, spots = ns.Windows.Values().button.color, plain.places.spots
    for _, spot in ipairs(spots) do
        if spot:IsShown() then T.eq(has(spot, plate), not spot.class:IsShown(), "an open place stands on a plate, a taken one does not") end
    end
    T.truthy(file(ns, p.head), "the list's heading is in the title font")

    FW.App(1, "applied", nil, 200, "DAMAGER")
    LR.Settle(8)
    T.falsy(row(p, 1).state:GetText():find("|c", 1, true), "a new sign-up is on a tag too")

    R.set(ns, "otherOn", false)
    LR.Settle(8)
    T.near(plain.edge:GetWidth(), plain.edge:GetHeight(), 1e-6, "off: the picture is square")
    T.truthy(waits.state:GetText():find("|c", 1, true), "and the clock has Daylight UI's colors")
    R.noErrors()
end)
