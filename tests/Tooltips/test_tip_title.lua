local stub = require("stub")
local W = require("tooltip_world")

-- A plain tooltip's name in comic letters over one line in the tooltip's color (PenUltimateUI/Tooltips/TipTitle.lua; Study 094, A).

local Item, Spell, Unit = 0, 1, 2

local function load(style, o)
    local DUI, ns, TT = W.load(style or "simple", o)
    ns.mod.db.windows.enabled, ns.mod.db.tooltips.enabled = true, true
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
    return DUI, ns, TT
end

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function jaina()
    return W.fill(Unit, { "Jaina", "Level 60 Mage" }, function(t) t.__unit = "mouseover" end)
end

local function sameColor(a, b, what)
    for i = 1, 3 do T.near(a[i], b[i], 1e-3, (what or "color") .. " " .. i) end
end

local function comic(ns) return ns.Media.FontFile(ns.Media.NAME) end

-- What a player sees at the top of tooltip tip: the comic name words, over a line, with room for both.
local function titled(ns, tip, words)
    local own = ns.TipTitle.Of(tip)
    T.truthy(own and own.up, words .. ": dressed")
    T.eq(own.name:GetText(), words)
    T.eq(own.name:GetFont(), comic(ns), "comic letters")
    T.truthy(own.name:IsShown() and own.line:IsShown(), "name and line show")
    T.eq(GameTooltipTextLeft1:GetAlpha(), 0, "the game's own name is out of sight")
    T.near(select(4, tip:GetPadding()), own.room, 1e-6, "room for the line, after the game's own show cleared it")
    return own
end

for _, style in ipairs({ "simple", "verysimple" }) do
    T.test("simple tooltip: a unit's name in comic letters over a line in its class color, " .. style, function()
        local _, ns, TT = load(style)
        local own = titled(ns, jaina(), "Jaina")
        local class = ns.TipLook.Lifted(TT.Tooltip.Shell(GameTooltip).curColor)
        sameColor({ own.line:GetVertexColor() }, class, "the line")
        W.update()
        titled(ns, GameTooltip, "Jaina")
        noErrors()
    end)
end

T.test("simple tooltip: a spell's white name stays white, its line is gold and its rank stands beside it", function()
    local _, ns = load()
    local own = titled(ns, W.fill(Spell, { { "Kick", "Rank 2" }, "Instant" }), "Kick")
    sameColor({ own.name:GetTextColor() }, { 1, 1, 1 }, "the name")
    sameColor({ own.line:GetVertexColor() }, ns.Style.COMIC.gold, "the line")
    T.truthy(own.side:IsShown())
    T.eq(own.side:GetText(), "Rank 2")
    T.eq(GameTooltipTextRight1:GetAlpha(), 0)
    noErrors()
end)

T.test("simple tooltip: a dark name is lightened, and its line follows it", function()
    local _, ns = load()
    local own = titled(ns, W.fill(Item, { { "Boots", nil, 0.64, 0.21, 0.93 }, "Feet" }), "Boots")
    local epic = ns.TipLook.Lifted({ 0.64, 0.21, 0.93 })
    T.truthy(epic[2] > 0.21, "fixture: lightened")
    sameColor({ own.name:GetTextColor() }, epic, "the name")
    sameColor({ own.line:GetVertexColor() }, epic, "the line")
    noErrors()
end)

T.test("simple tooltip: one line alone gets the letters, no line and no room", function()
    local _, ns = load()
    jaina()
    local tip = W.fill(Spell, { "Character" })
    local own = ns.TipTitle.Of(tip)
    T.falsy(own.up)
    T.falsy(own.line:IsShown())
    T.falsy(own.name:IsShown())
    T.eq(GameTooltipTextLeft1:GetFont(), comic(ns))
    T.eq(GameTooltipTextLeft1:GetAlpha(), 1)
    T.eq(select(4, tip:GetPadding()), 0)
    noErrors()
end)

T.test("simple tooltip: filled again while it shows, the name is the new one", function()
    local _, ns = load()
    jaina()
    titled(ns, W.fill(Spell, { "Kick", "Instant" }), "Kick")
    sameColor({ ns.TipTitle.Of(GameTooltip).line:GetVertexColor() }, ns.Style.COMIC.gold, "the line")
    noErrors()
end)

T.test("simple tooltip: the room the game keeps for a reward under the lines stays", function()
    local _, ns = load()
    local tip = jaina()
    tip:SetPadding(30, 40, 0, 0)
    W.update()
    local r, b, l, t = tip:GetPadding()
    T.eq(r, 30)
    T.eq(b, 40)
    T.eq(l, 0)
    T.near(t, ns.TipTitle.Of(tip).room, 1e-6)
    noErrors()
end)

T.test("simple tooltip: a name the game keeps secret in a fight is written unread", function()
    local _, ns = load()
    stub.inCombat = true
    local name = stub.Secret("Jaina")
    local tip = W.fill(Unit, { { name }, "Level 60 Mage" })
    W.update()
    local own = ns.TipTitle.Of(tip)
    T.truthy(own.up)
    T.truthy(rawequal(rawget(own.name, "__text"), name), "handed on as it came")
    noErrors()
end)

T.test("simple tooltip: a Rich card, and a tooltip with a first line of its maker's own font, keep theirs", function()
    local _, ns = load("rich")
    jaina()
    T.isnil(ns.TipTitle.Of(GameTooltip))
    local DUI
    DUI, ns = load("simple")
    GameTooltip.textLeft1Font = "GameTooltipText"
    jaina()
    T.isnil(ns.TipTitle.Of(GameTooltip))
    GameTooltip.textLeft1Font = nil
    noErrors()
end)

T.test("simple tooltip: off, and in the Rich look, the game's line is as it was", function()
    local function own(ns)
        local o = ns.TipTitle.Of(GameTooltip)
        T.falsy(o.on)
        T.falsy(o.name:IsShown() or o.line:IsShown() or o.side:IsShown())
        T.truthy(GameTooltipTextLeft1:GetFont() ~= comic(ns), "Daylight UI's font")
    end
    local DUI, ns = load()
    jaina()
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    own(ns)
    T.eq(GameTooltipTextLeft1:GetAlpha(), 1)
    T.eq(select(4, GameTooltip:GetPadding()), 0)
    ns.mod.db.tooltips.enabled = true
    ns.Tooltips.Apply()
    titled(ns, GameTooltip, "Jaina")
    DUI:Set("Tooltip", "style", "rich")
    stub.RunTimers()
    own(ns)
    noErrors()
end)

T.test("simple tooltip: a new title size is taken at the next frame", function()
    local DUI, ns = load()
    jaina()
    DUI:Set("Tooltip", "titleSize", 22)
    stub.RunTimers()
    W.update()
    local own = ns.TipTitle.Of(GameTooltip)
    T.eq(select(2, own.name:GetFont()), select(2, GameTooltipHeaderText:GetFont()))
    T.eq(select(2, GameTooltipTextLeft1:GetFont()), select(2, GameTooltipHeaderText:GetFont()))
    noErrors()
end)

-- The ghost Daylight UI made of the tooltip, its lines copied while they stood tops[i] under the tooltip's top.
local function fade(TT, tops)
    local texts = {}
    for i, top in ipairs(tops) do
        local src = _G["GameTooltipTextLeft" .. i]
        local fs = CreateFrame("Frame"):CreateFontString()
        fs:SetFontObject(GameTooltipHeaderText)
        fs:SetText(src:GetText())
        fs:SetAlpha(src:GetAlpha())
        fs:SetSize(80, 14)
        fs:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -top)
        texts[i] = fs
    end
    local g = CreateFrame("Frame", nil, UIParent)
    g.words, g.texts, g.icons, g.run = CreateFrame("Frame", nil, g), texts, {}, {}
    TT.TipGhost.Of = function() return g end
    return g
end

for _, kept in ipairs({ true, false }) do
    T.test("simple tooltip: the fading copy keeps the comic name over its line, " .. (kept and "the room still there" or "the room taken back"), function()
        local _, ns, TT = load()
        local h = titled(ns, jaina(), "Jaina").room
        local g = fade(TT, kept and { 10 + h, 26 + h } or { 10, 26 })
        ns.TipTitle.Ghost(GameTooltip)
        ns.TipTitle.Ghost(GameTooltip)
        local function top(i) return -select(5, g.texts[i]:GetPoint(1)) end
        T.near(top(1), 10, 1e-6, "the name where it stood")
        T.near(top(2), 26 + h, 1e-6, "the next line too")
        T.eq(g.texts[1]:GetAlpha(), 1)
        T.eq(g.texts[1]:GetFont(), comic(ns))
        T.truthy(ns.TipTitle.GhostLine(g):IsShown())
        g.run = {}
        g.texts[1]:SetText("Somebody else")
        ns.TipTitle.Ghost(GameTooltip)
        T.falsy(ns.TipTitle.GhostLine(g):IsShown(), "no line on a copy of something else")
        noErrors()
    end)
end

T.test("simple tooltip: a player's name has the game's letters for other alphabets", function()
    local _, ns = load()
    _G.CreateFontFamily = function(_, m) return { members = m } end
    W.fill(Unit, { "Дмитрий", "Level 60 Mage" }, function(t) t.__unit = "mouseover" end)
    local by = {}
    for _, m in ipairs(ns.TipTitle.Of(GameTooltip).name:GetFontObject().members) do by[m.alphabet] = m.file end
    _G.CreateFontFamily = nil
    T.eq(by.roman, comic(ns))
    T.eq(by.russian, ns.Media.ALPHABET_FONTS.russian)
    T.eq(by.korean, ns.Media.ALPHABET_FONTS.korean)
    noErrors()
end)
