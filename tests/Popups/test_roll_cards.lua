local stub = require("stub")
local R = require("reach")

-- Daylight UI's loot roll cards to their drawing (PenUltimateUI/Popups/RollCards.lua; docs/tasks/lane-look-rolls.yaml), on Daylight UI's
-- real cards with real rolls in a fake game.

local EPIC = { 0.639, 0.208, 0.933 }
local GROUP = { { name = "Bram", class = "WARRIOR" }, { name = "Mira", class = "HUNTER", self = true } }

local function load()
    local RW = require("rollworld")
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        RW.Install()
        RW.GameFrames()
        C_Item = C_Item or {}
        C_Item.GetItemQualityColor = function() return unpack(EPIC) end
    end })
    stub.RunTimers()
    return DUI, ns, RW, stub.skins
end

local function drop(RW, id, name)
    local roll = RW.Drop({ name = name, link = ("|cffa335ee|Hitem:%d|h[%s]|h|r"):format(id, name), quality = 4, players = GROUP })
    stub.RunTimers()
    return roll
end

-- The strips round a card's icon that PenUltimate UI drew, by their color: sub -2 the outer line, -1 the ink.
local function ring(card)
    local out = {}
    for _, t in ipairs({ card.icon:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsVisible() and select(2, t:GetDrawLayer()) == -2 then out[#out + 1] = R.vc(t) end
    end
    return out
end

-- How many of a card's own textures show in the item's color.
local function bands(ns, card)
    local want, n = ns.Style.QualityInk(EPIC), 0
    for _, t in ipairs({ card:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsVisible() then
            local c = R.vc(t)
            if type(c[1]) == "number" and math.abs(c[1] - want[1]) + math.abs(c[2] - want[2]) + math.abs(c[3] - want[3]) < 0.02 then n = n + 1 end
        end
    end
    return n
end

local function dressed(ns, S, card, what)
    T.truthy(ns.Shells.On(ns.DUI.Style.GetShell(card)), what .. ": PenUltimate UI's border")
    T.eq(card.line:IsShown(), false, what .. ": no quality line")
    T.eq(S.Kit.ShellOf(card.icon):GetParent():GetAlpha(), 0, what .. ": Daylight UI's edge of the icon is out of sight")
    T.eq(#ring(card), 4, what .. ": the outer line round the icon")
    T.eq(bands(ns, card), 1, what .. ": the title in the item's color")
    T.eq(card.bar:GetAlpha(), 0, what .. ": Daylight UI's timer is away")
end

local function theirs(ns, S, card, what)
    T.falsy(ns.Shells.On(ns.DUI.Style.GetShell(card)), what .. ": Daylight UI's border")
    T.eq(card.line:IsShown(), true, what .. ": the quality line")
    T.eq(S.Kit.ShellOf(card.icon):GetParent():GetAlpha(), 1, what .. ": Daylight UI's edge of the icon")
    T.eq(#ring(card), 0, what .. ": no line of PenUltimate UI's round it")
    T.eq(bands(ns, card), 0, what .. ": no title band")
    T.eq(card.bar:GetAlpha(), 1, what .. ": the timer")
    T.eq(S.RollCard.HEAD, 36, what .. ": Daylight UI's own sizes")
    T.eq(card.icon:GetWidth(), S.RollCard.ICON, what .. ": on the icon")
    T.eq(card.sweep:GetParent(), card, what .. ": the light is the card's")
end

T.test("roll cards: one border, on one, two and three rolls, with no line beside copies of an item", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    for n, name in ipairs({ "Band", "Band", "Robe" }) do
        drop(RW, n < 3 and 17063 or 19145, name)
        local cards = S.RollStack.Cards()
        T.eq(#cards, n)
        for i, card in ipairs(cards) do dressed(ns, S, card, n .. " up, card " .. i) end
    end
    T.truthy(#S.RollStack.brackets > 0, "Daylight UI drew the line")
    for _, b in ipairs(S.RollStack.brackets) do T.falsy(b:IsVisible(), "and it is out of sight") end
    R.noErrors()
end)

T.test("roll cards: every word you read is in the body font, and a pick's icon is level with its names", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    drop(RW, 17063, "Band")
    local card = S.RollStack.Cards()[1]
    local d, body = card.drop, ns.Media.FontFile(ns.Style.TYPE.body.font)
    for _, p in pairs(d.players) do p.pick = "greed" end
    d.mine = "greed"
    S.RollStack.Changed(d.rollID)
    local row = card.groups.greed
    T.truthy(row.frame:IsShown(), "the names show")
    for what, fs in pairs({ kind = card.sub, names = row.text, foot = card.sum }) do T.eq((fs:GetFont()), body, what) end
    local p, on, side, _, y = row.icon:GetPoint(1)
    T.eq(row.icon:GetNumPoints(), 1)
    T.truthy(p == "RIGHT" and on == row.text and side == "TOPLEFT", "the icon hangs from the names")
    T.near(y, -(row.text:GetLineHeight() or 0) / 2, 1e-6, "at the middle of their first row")

    ns.Daylight.SetOwn("windows.enabled", false)
    p, on = row.icon:GetPoint(1)
    T.truthy(p == "TOPLEFT" and on == row.frame, "off: where Daylight UI had it")
    T.eq(select(2, row.text:GetPoint(1)), row.icon, "and the names on it")
    R.noErrors()
end)

T.test("roll cards: your pick is gold on the card, whatever the player's accent", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    drop(RW, 17063, "Band")
    local card = S.RollStack.Cards()[1]
    card.drop.mine = "greed"
    S.RollStack.Changed(card.drop.rollID)
    local gold = ns.Style.TextCode(ns.Style.COMIC.gold, ""):sub(1, -3)
    T.truthy(card.sum:GetText():find(gold .. "Greed", 1, true), card.sum:GetText())
    R.noErrors()
end)

T.test("roll cards: the cards leave the raised icon its room, over the player's Spacing", function()
    local DUI, ns, RW, S = load()
    local function gap()
        local a, b = unpack(S.RollStack.Cards())
        return math.abs(b.y - a.y) - (a.y < b.y and a or b):GetHeight()
    end
    drop(RW, 17063, "Band")
    drop(RW, 19145, "Robe")
    R.set(ns, "enabled", true)
    for _, spacing in ipairs({ 6, 0 }) do
        DUI:Set("Skins", "rolls.spacing", spacing)
        S.RollStack.Refresh()
        T.near(gap(), spacing + ns.Style.ROLL.room, 1e-6)
        T.eq(DUI:Get("Skins", "rolls.spacing"), spacing, "the setting stays")
    end
    R.set(ns, "enabled", false)
    T.near(gap(), 0, 1e-6, "off: the player's Spacing alone")
    R.noErrors()
end)

T.test("roll cards: a won roll's light stays inside the card", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    drop(RW, 17063, "Band")
    local card = S.RollStack.Cards()[1]
    local clip = card.sweep:GetParent()
    T.truthy(clip ~= card and clip:DoesClipChildren(), "cut at an edge")
    T.eq(select(2, clip:GetPoint(1)), card, "the card's")
end)

T.test("roll cards: Daylight UI's look is back whole with the windows or Windows off, in a fight too", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    drop(RW, 17063, "Band")
    drop(RW, 17063, "Band")
    for _, key in ipairs({ "enabled", "otherOn" }) do
        stub.combat = true
        ns.Daylight.SetOwn("windows." .. key, false)
        for i, card in ipairs(S.RollStack.Cards()) do theirs(ns, S, card, key .. " off, card " .. i) end
        T.eq(S.RollStack.brackets[1]:GetParent(), S.RollStack.frame, "the line beside the copies")
        stub.combat = false
        stub.FireEvent("PLAYER_REGEN_ENABLED")
        R.set(ns, key, true)
        for i, card in ipairs(S.RollStack.Cards()) do dressed(ns, S, card, key .. " on, card " .. i) end
    end
    R.noErrors()
end)

T.test("roll cards: the line round the icon follows the windows' Outer line", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    drop(RW, 17063, "Band")
    local card = S.RollStack.Cards()[1]
    R.set(ns, "keylineSize", 0)
    T.eq(#ring(card), 0)
    R.set(ns, "keylineSize", 3)
    T.eq(#ring(card), 4)
end)

T.test("roll cards: Quality color line is gray and says why, and Mark duplicate drops says what is left", function()
    local DUI, ns = load()
    local O = DUI.Options
    local page = O.GetPage("Skins.rolls")
    local function row(key)
        for _, g in ipairs(page.groups) do for _, i in ipairs(g.items) do if i.key == key then return O.IsDisabled(page, i), O.Desc(page, i) end end end
    end
    R.set(ns, "enabled", true)
    local gray, tip = row("rolls.qualityLine")
    T.truthy(gray and tip:find("PenUltimate UI's cards", 1, true))
    gray, tip = row("rolls.twins")
    T.truthy(not gray and tip:find("PenUltimate UI's cards", 1, true))
    R.set(ns, "enabled", false)
    gray, tip = row("rolls.qualityLine")
    T.falsy(gray or tip:find("PenUltimate UI's cards", 1, true))
end)

T.test("roll cards: Mine! lands on a card you won, on no other, and goes with it", function()
    local _, ns, RW, S = load()
    R.set(ns, "enabled", true)
    stub.timeTimers = true
    local function won(id, winner)
        local roll = drop(RW, id, "Boots " .. id)
        local card
        for _, c in ipairs(S.RollStack.Cards()) do if c.drop.name == "Boots " .. id then card = c end end
        local d = card.drop
        for _, p in ipairs(GROUP) do RW.Pick(roll, p.name, "need") end
        for _, p in ipairs(GROUP) do RW.Roll(roll, p.name, p.name == winner and 91 or 12) end
        RW.Win(roll, winner)
        stub.RunTimers()
        for _, f in ipairs({ card:GetChildren() }) do
            for _, t in ipairs({ f:GetRegions() }) do
                if t:GetObjectType() == "FontString" and t:GetText() == "Mine!" then return f, card, d end
            end
        end
        return nil, card, d
    end
    T.falsy((won(1, "Bram")), "another's")
    local f, card, d = won(2, "Mira")
    T.truthy(f and f:IsVisible(), "yours")
    T.truthy(f:GetFrameLevel() > card:GetFrameLevel())
    S.RollData.Remove(d.rollID)
    S.RollStack.Layout()
    for _ = 1, 10 do
        stub.Advance(0.1)
        stub.RunTimers()
    end
    T.falsy(f:IsShown(), "gone with the card")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
