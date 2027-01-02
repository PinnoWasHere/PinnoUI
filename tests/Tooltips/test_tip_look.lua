local stub = require("stub")
local H = require("pu_harness")
local W = require("tooltip_world")

-- The comic tooltip card (PenUltimateUI/Tooltips/TipLook.lua): its level's cell and digits wear what the unit's frame shows, and what follows its header
-- stands clear of the band.

local MOB = { name = "Burning Exile", isPlayer = false, reaction = 2, health = 80, maxHealth = 100, pct = 80 }

local function mob(level, o)
    local u = {}
    for k, v in pairs(MOB) do u[k] = v end
    for k, v in pairs(o or {}) do u[k] = v end
    u.level, u.guid = level, "Creature-0-1-1-1-1-0000" .. level
    return u
end

local function load()
    local DUI, ns, TT = W.load("rich", { before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
            maxMana = 500, powerType = 1, powerToken = "RAGE", level = 30, guid = "Player-1-0000TEST" }, target = mob(38) })
    end })
    stub.measure = stub.PixelMeasure()
    ns.mod.db.windows.enabled, ns.mod.db.tooltips.enabled, ns.mod.db.target.enabled = true, true, true
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    ns.Player.Target.Apply()
    stub.RunTimers()
    return DUI, ns, TT
end

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- Points unit's tooltip at u and gives its card and what it wears.
local function show(ns, TT, unit, u)
    if u then stub.units[unit] = u end
    GameTooltip:Hide()
    local level = stub.units[unit].level
    local tip = W.fill(2, { stub.units[unit].name, "Level " .. (level > 0 and level or "??") }, function(t) t.__unit = unit end)
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    return p, ns.TipLook.Of(p)
end

-- Daylight UI's motion runs on for dt seconds.
local function pass(dt)
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.src:find("/Motion.lua", 1, true) then d.fn(d.frame, dt) end
    end
end

local function text(c) return ("%.3f %.3f %.3f"):format(c[1], c[2], c[3]) end
local function cell(own) return text({ own.level.fill:GetVertexColor() }) end
local function digits(own) return text({ own.right:GetTextColor() }) end

-- What the target frame gives its own tag, read off Render's paint of it.
local function framed(ns)
    local seen
    local real = ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(rail, o)
        if o.box and o.level and o.level.on then seen = seen or o end
        return real(rail, o)
    end
    ns.Player.Target.Layout()
    ns.Player.Target.Rail()
    ns.Render.IdentityRailPaint = real
    return text(seen.box.color), text(seen.level.ink)
end

local CASES = {
    { "far above", mob(38) }, { "above", mob(33) }, { "even", mob(30) }, { "below", mob(26) }, { "gray", mob(5) },
    { "a skull", mob(-1) }, { "an elite", mob(33, { classification = "elite" }) }, { "a boss", mob(-1, { classification = "worldboss" }) },
    { "friendly", mob(33, { reaction = 5 }) }, { "a player", mob(26, { isPlayer = true, class = "MAGE" }) },
}

for _, setting in ipairs({ "difficulty", "white", "class", "custom" }) do
    T.test("tooltip level: the target frame's colors, its Level color at " .. setting, function()
        local _, ns, TT = load()
        ns.Player.Target.Set("levelCustom", { 0.2, 0.6, 0.9 })
        ns.Player.Target.Set("levelColor", setting)
        local kinds = {}
        for _, c in ipairs(CASES) do
            stub.units.target = c[2]
            local box, ink = framed(ns)
            local _, own = show(ns, TT, "mouseover", c[2])
            T.truthy(own.level.fill:IsVisible(), c[1] .. ": the level has its cell")
            T.eq(cell(own), box, c[1] .. ": the cell")
            T.eq(digits(own), ink, c[1] .. ": the digits")
            kinds[box] = true
        end
        local n = 0
        for _ in pairs(kinds) do n = n + 1 end
        T.eq(n, ({ difficulty = 6, white = 1, class = 2, custom = 1 })[setting], "fixture: the colors differ")
        noErrors()
    end)
end

T.test("tooltip level: a box or digits color the player picked on the target's name tag", function()
    local _, ns, TT = load()
    ns.Player.Target.Set("rail.box.color", { 0.3, 0.8, 0.7 })
    ns.Player.Target.Set("rail.level.source", "custom")
    ns.Player.Target.Set("rail.level.custom", { 0.9, 0.9, 1 })
    local _, own = show(ns, TT, "mouseover", mob(38))
    T.eq(cell(own), "0.300 0.800 0.700")
    T.eq(digits(own), "0.900 0.900 1.000")
    noErrors()
end)

T.test("tooltip level: your own card wears your own frame's box", function()
    local _, ns, TT = load()
    local _, own = show(ns, TT, "player")
    T.eq(cell(own), text(ns.Style.IDENTITY_RAIL.box.color))
    T.eq(digits(own), text(ns.Style.IDENTITY_RAIL.ink))
    noErrors()
end)

T.test("tooltip level: a color that changes while the card is up eases there", function()
    local _, ns, TT = load()
    local _, own = show(ns, TT, "mouseover", mob(33))
    local from = cell(own)
    stub.units.player.level = 33
    stub.FireEvent("PLAYER_LEVEL_UP", 33)
    T.eq(cell(own), from, "it starts from what it showed")
    pass(0.05)
    local mid = cell(own)
    pass(1)
    local to = cell(own)
    T.truthy(mid ~= from and mid ~= to, "on its way: " .. mid)
    T.eq(to, text(ns.Style.LevelTone(33, { 1, 0.82, 0 })), "the even level's color")
    noErrors()
end)

-- == The gap under the header ==

T.test("tooltip header: what follows stands the same gap under it, with tags and with none", function()
    local _, ns, TT = load()
    local gap = ns.Style.TIP.gap
    local function under(p, own, r)
        local _, _, _, _, y = own.line:GetPoint(1)
        local _, _, _, _, at = r:GetPoint(1)
        return -at - (-y + own.line:GetHeight())
    end
    local p, own = show(ns, TT, "mouseover", mob(33))
    local tag = p.items[1].tags[1]
    T.truthy(math.abs(under(p, own, tag) - gap) <= 1.5, "the tags: " .. under(p, own, tag))
    TT.RichPanel.Begin(p, "mob", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    TT.RichPanel.Header(p, { title = "Ox" })
    TT.RichPanel.Row(p, "Skinning", "120")
    TT.RichPanel.Finish(p)
    T.truthy(math.abs(under(p, own, p.items[p.count].label) - gap) <= 1.5, "a row: " .. under(p, own, p.items[p.count].label))
    TT.RichPanel.Begin(p, "mob", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    TT.RichPanel.Header(p, { title = "Ox", sub = "Butcher" })
    TT.RichPanel.Row(p, "Skinning", "120")
    TT.RichPanel.Finish(p)
    local sub, row = p.items[1].sub, p.items[p.count].label
    T.truthy(math.abs(under(p, own, sub) - gap) <= 0.01, "a line under the name: " .. under(p, own, sub))
    T.truthy(under(p, own, row) >= gap + sub:GetStringHeight(), "the row after it: " .. under(p, own, row))
    noErrors()
end)

-- == A name the game protects ==

-- Inside a raid or a dungeon the game keeps an enemy's name secret, and with it where the text that shows it stands and how big it is.
-- The card wears the same look as with a name that can be read: Stone Giant stood in white, off the left edge (owner, 2026-12-30).

local function hidden(ns, TT, u)
    local s = {}
    for k, v in pairs(u) do s[k] = v end
    s.name = stub.Secret(u.name)
    stub.units.mouseover = s
    stub.SetRestriction("Map", true)
    GameTooltip:Hide()
    local tip = W.fill(2, { u.name, "Level " .. u.level }, function(t)
        t.__unit = stub.Secret("mouseover")
        GameTooltipTextLeft1:SetText(stub.Secret(u.name))
        GameTooltipTextLeft2:SetText(stub.Secret("Level " .. u.level))
    end)
    W.update(tip)
    stub.RunTimers()
    stub.SetRestriction("Map", false)
    local p = TT.RichPanel.Get(tip)
    return p, ns.TipLook.Of(p)
end

-- Where region r stands, its offsets read past the secret.
local function spot(r)
    local point, _, at, x, y = r:GetPoint(1)
    return ("%s %s %.2f %.2f"):format(point, at, stub.Plain(x), stub.Plain(y))
end

-- What a card's header looks like: where its parts stand, and their colors.
local function header(p, own)
    local item = p.items[1]
    local r, g, b = item.title:GetTextColor()
    return table.concat({
        "name " .. spot(item.title) .. " " .. text({ stub.Plain(r), stub.Plain(g), stub.Plain(b) }),
        ("band %s %s %.2f "):format(tostring(own.band:IsShown()), spot(own.band), own.band:GetHeight()) .. text({ own.band:GetVertexColor() }),
        "line " .. tostring(own.line:IsShown()) .. " " .. spot(own.line),
        "level " .. tostring(own.level.fill:IsVisible()) .. " " .. spot(own.level.box) .. " " .. spot(item.right),
        "first tag " .. spot(item.tags[1]),
    }, "\n")
end

for _, c in ipairs({ { "with portraits", true }, { "without portraits", false } }) do
    T.test("tooltip name: a protected one wears the look of one that can be read, " .. c[1], function()
        local _, ns, TT = load()
        TT.Tooltip.Config().portraits = c[2]
        local giant = mob(33, { name = "Stone Giant", classification = "elite" })
        local p, own = show(ns, TT, "mouseover", giant)
        T.eq(p.items[1].icon ~= nil, c[2], "fixture: the portrait")
        local want = header(p, own)
        T.truthy(want:find("band true", 1, true), "fixture: it wears the band")
        for pass = 1, 2 do
            p, own = hidden(ns, TT, giant)
            local title = p.items[1].title
            T.truthy(issecretvalue(p.items[1].spec.title), "fixture: the name is protected")
            T.truthy(issecretvalue((select(5, title:GetPoint(1)))) and issecretvalue(title:GetStringWidth()), "fixture: so is where it stands")
            T.eq(header(p, own), want, "card " .. pass)

            -- It is cut before the level's cell, and has the room the portrait left.

            local _, _, _, x = title:GetPoint(1)
            local ends, cell = stub.Plain(x) + stub.Plain(title:GetWidth()), p.wantW - own.level.box:GetWidth()
            T.truthy(ends <= cell and ends > cell - 2 * ns.Style.TIP.pad, "it ends just before the level's cell: " .. ends .. " of " .. cell)
        end
        p, own = show(ns, TT, "mouseover", giant)
        T.eq(header(p, own), want, "a name that can be read after it")
        noErrors()
    end)
end

-- == What a swap changes ==

-- owner, 2026-12-30: the tags under "If you swap" are red for a loss and green for a gain. The chips are read by Daylight UI's own reader
-- from the game's lines, on each of the two compare tooltips. The colors are the softer pair he picked (A), the same in every preset.
for _, preset in ipairs({ "full", "headers", "night", "dark" }) do
    T.test("tooltip compare: a gain is green and a loss is red, in black letters, any other tag plain (" .. preset .. ")", function()
        local _, ns, TT = load()
        T.truthy(ns.Palette.Choose(preset))
        _G.ITEM_DELTA_DESCRIPTION = "If you replace this item, the following stat changes will occur:"
        local S, P, I = ns.Style, TT.RichPanel, TT.RichItems
        local GAIN, LOSS = text(S.Hex("6fc07a")), text(S.Hex("d65a4c"))
        local lines = { { left = "Legplates" }, { left = _G.ITEM_DELTA_DESCRIPTION }, { left = "-272 Armor" }, { left = "+12 Shadow Resistance" },
            { left = "-10 Agility" }, { left = "+1.5% Hit Chance" } }
        for _, tip in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
            local p = P.For(tip)
            local function card(kind, chips)
                P.Begin(p, kind, { { 0, 0.4, 0.8 }, { 0, 0.4, 0.8 } })
                P.Tags(p, { I.Tag("Equipped", { 0.3, 0.6, 1 }) })
                P.Header(p, { title = "Legplates" })
                P.Section(p, "If you swap")
                P.Tags(p, chips)
                P.Finish(p)
                local out = {}
                for i, t in ipairs(p.items[p.count].list) do
                    local fill = { ns.TipLook.TagOf(t).header.cell.fill:GetVertexColor() }
                    out[i] = { word = t.text:GetText(), fill = fill, letters = { t.text:GetTextColor() } }
                end
                return out
            end
            local chips = I.Changes(lines, 2, #lines)
            T.eq(#chips, 4, "fixture: the game's changes")
            chips[5] = { "A trinket's own note", { 0.76, 0.71, 0.62 } }
            local got = card("compare", chips)
            local words = {}
            for i, g in ipairs(got) do words[i] = g.word:sub(1, 1) end
            T.eq(words[2] .. words[4], "++", "the order and the plus signs stay")
            T.truthy(got[1].word:find("272 ARMOR", 1, true) and not got[1].word:find("^2"), "and the minus: " .. got[1].word)
            for _, i in ipairs({ 2, 4 }) do T.eq(text(got[i].fill), GAIN, got[i].word) end
            for _, i in ipairs({ 1, 3 }) do T.eq(text(got[i].fill), LOSS, got[i].word) end
            for i = 1, 4 do T.truthy(math.max(unpack(got[i].letters, 1, 3)) < 0.06, got[i].word .. " in black letters") end
            T.eq(text(got[5].fill), text(S.COMIC.button.fill), "a tag that says neither")
            T.eq(text(got[5].letters), text(S.COMIC.text), "in light letters")

            -- The same tags drawn again for another change, and on a card that compares nothing.

            got = card("compare", { chips[2], chips[1] })
            T.eq(text(got[1].fill), GAIN, "a red tag used again for a gain")
            T.eq(text(got[2].fill), LOSS, "a green one for a loss")
            got = card("item", { chips[2], chips[1] })
            T.eq(text(got[1].fill) .. text(got[2].fill), text(S.COMIC.button.fill):rep(2), "no compare, no change")
        end
        noErrors()
    end)
end

-- == A boss, and a level the game hides ==

-- owner, 2026-12-30: a raid boss says "Elite" on its tooltip and a boss on its nameplate. The game calls it elite and gives its level as -1.
local BOSSES = {
    { "a raid boss", mob(-1, { classification = "elite" }) },
    { "a world boss", mob(-1, { classification = "worldboss" }) },
}
local function tagWords(p)
    local out = {}
    for _, t in ipairs(p.items[1].tags or {}) do out[#out + 1] = t.text:GetText() end
    return table.concat(out, " "):upper()
end
local function skull(s) return s ~= nil and s:find("SkullWhole-", 1, true) ~= nil and not s:find("??", 1, true) end

T.test("tooltip boss: the rich card says Boss, never Elite, with the skull for its level", function()
    local _, ns, TT = load()
    for _, c in ipairs(BOSSES) do
        local p, own = show(ns, TT, "mouseover", c[2])
        T.truthy(tagWords(p):find("^BOSS"), c[1] .. ": " .. tagWords(p))
        T.falsy(tagWords(p):find("ELITE", 1, true), c[1])
        T.truthy(skull(own.right:GetText()), c[1] .. ": " .. tostring(own.right:GetText()))
        T.truthy(own.right:GetText():find("0:%d+:0:%d+|t$"), c[1] .. ": in its own light color, not the digits' ink: " .. own.right:GetText())
        T.truthy(own.level.fill:IsVisible(), c[1] .. ": on its cell")
    end
    local p, own = show(ns, TT, "mouseover", mob(33, { classification = "elite" }))
    T.truthy(tagWords(p):find("^ELITE"), "an elite with a level stays one: " .. tagWords(p))
    T.falsy(skull(own.right:GetText()), "and keeps its number")
    p, own = show(ns, TT, "mouseover", mob(-1, { isPlayer = true, class = "MAGE", reaction = 2 }))
    T.falsy(tagWords(p):find("BOSS", 1, true), "a player far above you is no boss: " .. tagWords(p))
    T.truthy(skull(own.right:GetText()), "but has the skull")
    noErrors()
end)

T.test("tooltip boss: a boss whose level is secret, by the game's own word for it", function()
    local _, ns, TT = load()
    local real, isBoss = UnitLevel, rawget(_G, "UnitIsBossMob")
    _G.UnitLevel = function(u) return u == "mouseover" and stub.Secret(-1) or real(u) end
    _G.UnitIsBossMob = function() return true end
    local p = show(ns, TT, "mouseover", mob(-1, { classification = "elite" }))
    _G.UnitLevel, _G.UnitIsBossMob = real, isBoss
    T.truthy(tagWords(p):find("^BOSS"), tagWords(p))
    noErrors()
end)

for _, style in ipairs({ "simple", "verysimple" }) do
    T.test("tooltip boss: the game's own lines say it with the skull (" .. style .. ")", function()
        local _, ns = W.load(style)
        stub.measure = stub.PixelMeasure()
        ns.mod.db.windows.enabled, ns.mod.db.tooltips.enabled = true, true
        ns.Windows.Apply()
        ns.Tooltips.Apply()
        local function line(u, said)
            stub.units.mouseover = u
            GameTooltip:Hide()
            local tip = W.fill(2, { u.name, said }, function(t) t.__unit = "mouseover" end)
            W.update(tip)
            stub.RunTimers()
            return _G.GameTooltipTextLeft2:GetText()
        end
        for _, said in ipairs({ "Level ?? (Elite)", "Level ?? (Boss)", "Level ??" }) do
            local got = line(BOSSES[1][2], said)
            T.truthy(skull(got) and got:find("Boss", 1, true) and not got:find("Elite", 1, true), said .. ": " .. got)
        end
        T.truthy(line(mob(33, { classification = "elite" }), "Level 33 (Elite)"):find("33 .*Elite"), "an elite")
        local got = line(mob(-1, { isPlayer = true, class = "MAGE" }), "Level ?? Mage")
        T.truthy(skull(got) and not got:find("Boss", 1, true), "a player far above you: " .. got)

        -- With the look off Daylight UI's own words are back.

        ns.mod.db.tooltips.enabled = false
        ns.Tooltips.Apply()
        T.truthy(line(BOSSES[1][2], "Level ?? (Elite)"):find("??", 1, true), "off")
        noErrors()
    end)
end

T.test("tooltip boss: the fight's one-line card has the skull", function()
    local _, ns, TT = load()
    stub.units.mouseover = BOSSES[1][2]
    TT.RichPill.Fill("mouseover", GameTooltip)
    T.truthy(skull(TT.RichPill.frame.level:GetText()), tostring(TT.RichPill.frame.level:GetText()))
    stub.units.mouseover = mob(33)
    TT.RichPill.Fill("mouseover", GameTooltip)
    T.eq(TT.RichPill.frame.level:GetText(), "33")
    noErrors()
end)

-- == Words with no outline ==

-- Every word on card p, as { size, outline }.
local function fonts(p)
    local out = {}
    for i, fs in ipairs(p.pool.text) do
        local _, size, flags = fs:GetFont()
        out[i] = { size, flags or "" }
    end
    return out
end

T.test("tooltip words: a card's have no outline, at the size Daylight UI gives them, and get it back with the look off", function()
    local DUI, ns, TT = load()
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    local was = fonts((show(ns, TT, "mouseover", mob(33))))
    T.truthy(#was > 1, "fixture: a card with words")
    for _, f in ipairs(was) do T.eq(f[2], "OUTLINE", "fixture: Daylight UI outlines them") end

    ns.mod.db.tooltips.enabled = true
    ns.Tooltips.Apply()
    for _, again in ipairs({ "first", "second" }) do
        local now = fonts((show(ns, TT, "mouseover", mob(33))))
        T.eq(#now, #was)
        for i, f in ipairs(now) do
            T.eq(f[2], "", again .. " card, word " .. i)
            T.near(f[1], was[i][1], 1e-6, again .. " card, the size of word " .. i)
        end
    end

    -- A bigger text size in Daylight UI's settings reaches them and brings no outline back.

    local general = DUI.DB.General()
    local scale = general.fontScale
    general.fontScale = scale * 1.5
    for i, f in ipairs(fonts((show(ns, TT, "mouseover", mob(33))))) do
        T.eq(f[2], "", "bigger, word " .. i)
        T.near(f[1], was[i][1] * 1.5, 1e-6, "bigger, the size of word " .. i)
    end
    general.fontScale = scale

    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    for i, f in ipairs(fonts((show(ns, TT, "mouseover", mob(33))))) do T.eq(f[2], "OUTLINE", "off, word " .. i) end
    noErrors()
end)

T.test("tooltip words: the fight's one-line card has no outline either", function()
    local _, ns, TT = load()
    local function flags(want, when)
        TT.RichPill.Fill("mouseover", GameTooltip)
        for _, key in ipairs({ "level", "name", "room", "pct" }) do
            local _, _, now = TT.RichPill.frame[key]:GetFont()
            T.eq(now or "", want, when .. ": " .. key)
        end
    end
    stub.units.mouseover = mob(33)
    TT.RichPill.Fill("mouseover", GameTooltip)
    flags("", "on")
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    flags("OUTLINE", "off")
    noErrors()
end)

-- == A spell's cast/cost/range/cooldown tiles ==

T.test("tooltip tiles: a spell's cast/cost/range/cooldown become tags of their own, sized to their words", function()
    local _, ns, TT = load()
    local p, own = show(ns, TT, "mouseover", mob(33))
    TT.RichPanel.Begin(p, "spell", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    TT.RichPanel.Header(p, { title = "Fireball" })
    TT.RichPanel.Tiles(p, { { "Instant", "Cast" }, { "25 Energy", "Cost", { 1, 1, 0 } }, { "1-5 combo points", "Cost", { 1, 1, 0 } } })
    TT.RichPanel.Finish(p)
    local item = p.items[p.count]
    T.eq(item.kind, "tags", "fixture: sent through Panel.Tags, not Panel.Tiles")
    T.truthy(item.puuiFacts, "fixture: marked as a spell's facts")
    T.eq(#item.list, 3, "fixture: one tag a fact")
    local widths = {}
    for i, t in ipairs(item.list) do
        widths[i] = t:GetWidth()
        local shell = ns.Daylight.Tooltips.TagShell(t)
        T.truthy(shell, "fixture: Daylight UI's own shell")
        T.eq(shell:GetAlpha(), 0, "Daylight UI's own box is hidden")
    end
    -- Each tag is narrower than the longest one: none is stretched to match its neighbors.
    T.truthy(widths[1] < widths[3], "Instant is narrower than 1-5 combo points: " .. widths[1] .. " vs " .. widths[3])
    local r, g, b = item.list[2].text:GetTextColor()
    T.deq({ r, g, b }, { 1, 1, 0 }, "25 Energy keeps its own color")
    local cr, cg, cb = item.list[1].text:GetTextColor()
    T.truthy(cr ~= 1 or cg ~= 1 or cb ~= 0, "Instant, given no color, isn't painted energy-yellow")
    ns.Tooltips.Apply()
    noErrors()
end)

T.test("tooltip tiles: a card with more facts than fit on one row grows for the extra row", function()
    local _, ns, TT = load()
    local p = show(ns, TT, "mouseover", mob(33))
    TT.RichPanel.Begin(p, "spell", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    TT.RichPanel.Header(p, { title = "Rupture" })
    TT.RichPanel.Tiles(p, { { "Instant", "Cast" }, { "25 Energy", "Cost", { 1, 1, 0 } }, { "1-5 combo points", "Cost", { 1, 1, 0 } },
        { "Melee", "Range" }, { "Melee", "Range" }, { "Melee", "Range" }, { "Melee", "Range" }, { "Melee", "Range" } })
    local w1, h1 = TT.RichPanel.Finish(p)
    local item = p.items[p.count]
    local rows = {}
    for _, t in ipairs(item.list) do
        local _, _, _, _, yOfs = t:GetPoint(1)
        rows[yOfs] = true
    end
    local n = 0
    for _ in pairs(rows) do n = n + 1 end
    T.truthy(n > 1, "fixture: this many facts need more than one row")
    T.eq(p:GetHeight(), h1, "the card's own height follows the rows Panel.Finish measured")
    noErrors()
end)

-- owner, 2026-12-29: "why are some of my tooltips saying 5 energy... but others don't have the
-- ...". The game gives a finisher's combo-point requirement as its own line ("1-5 Combo
-- Points"), never joined to its energy cost; Daylight UI's cost reader doesn't know the word
-- and files it as a plain fact instead. Pulled into the cost (TipLook.lua comboFact) and split
-- back into its own tag (splitLines), each half keeps its own natural width through Panel.Tags
-- instead of being squeezed or lost (Codex review, 2026-12-29, on the fix after this: Rupture's
-- combo points were still going missing when the game's two lines were read as one).
T.test("tooltip tiles: Rupture's own cast, cost (both halves) and range show in full (the '5 Energy...' cause)", function()
    -- The game's own power-name globals, which this fake client doesn't define (Tips.POWERS
    -- has no fallback for a missing one, unlike the cast/range/cooldown patterns).
    _G.ENERGY, _G.MANA, _G.RAGE, _G.FOCUS = "Energy", "Mana", "Rage", "Focus"
    _G.COMBO_POINTS = "Combo Points"
    local _, ns, TT = load()
    GameTooltip:Hide()
    local tip = W.fill(1, {
        { "Rupture", "Rank 2" },
        { "25 Energy" },
        { "1-5 Combo Points" },
        { "Melee Range" },
        { "Instant" },
        { "Finishing move that poisons the target, causing damage over time. Lasts longer per combo point:" },
    }, nil, { type = 1, id = 8639 })
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    local item
    for i = 1, p.count do
        if p.items[i].kind == "tags" and p.items[i].puuiFacts then item = p.items[i] end
    end
    T.truthy(item, "fixture: Rupture's facts went through Panel.Tags")
    T.eq(#item.list, 4, "fixture: cast, the cost's two halves and range, four tags")
    local energy, combo
    for _, t in ipairs(item.list) do
        local word = t.text:GetText()
        T.truthy(not word:find("%.%.%.$"), "no tag is cut with \"...\": " .. tostring(word))
        T.truthy(not word:find("|"), "no tag still carries the game's line-break code: " .. tostring(word))
        if word:find("ENERGY") then energy = t end
        if word:find("COMBO") then combo = t end
    end
    T.truthy(energy, "fixture: a cost tag naming energy")
    T.truthy(combo, "fixture: a cost tag naming combo points (the half that used to go missing)")
    T.eq(energy.text:GetText(), "25 ENERGY", "the energy half reads in full, not \"5 Energy...\" or any other cut")
    T.eq(combo.text:GetText(), "1-5 COMBO POINTS", "the combo-point half shows too, not dropped")
    local er, eg, eb = energy.text:GetTextColor()
    local cr, cg, cb = combo.text:GetTextColor()
    T.deq({ er, eg, eb }, { cr, cg, cb }, "both halves of the cost keep the same power color")
    -- The old gray fact line is gone, not kept alongside the new tag. A fact reads through
    -- Panel.Text (item.fs), the same piece a description sentence uses, so this also proves no
    -- leftover fact line survived the hook.
    for i = 1, p.count do
        local it = p.items[i]
        if it ~= item and it.fs and it.fs.GetText then
            T.truthy(not (it.fs:GetText() or ""):find("Combo", 1, true), "the combo line isn't drawn a second time as a plain fact")
        end
    end
    noErrors()
end)

-- Coordinator review, 2026-12-29: an ability that awards combo points, not spends them, says so
-- as its own short line ("Awards 2 Combo Points"), the same shape as a finisher's bare requirement
-- line ("1-5 Combo Points") except for the leading word. comboFact must leave it as a plain fact;
-- folding it into a cost would make a builder read as if it cost combo points, and the line would
-- vanish from the card entirely.
T.test("tooltip tiles: an ability that awards combo points keeps that line as a plain fact", function()
    _G.ENERGY, _G.MANA, _G.RAGE, _G.FOCUS = "Energy", "Mana", "Rage", "Focus"
    _G.COMBO_POINTS = "Combo Points"
    local _, ns, TT = load()
    GameTooltip:Hide()
    local tip = W.fill(1, {
        { "Sinister Strike", "Rank 1" },
        { "45 Energy" },
        { "Melee Range" },
        { "Instant" },
        { "Awards 2 Combo Points" },
        { "An instant strike that deals damage." },
    }, nil, { type = 1, id = 1752 })
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    local item, fact
    for i = 1, p.count do
        local it = p.items[i]
        if it.kind == "tags" and it.puuiFacts then item = it end
        if it.fs and it.fs.GetText and (it.fs:GetText() or ""):find("Combo", 1, true) then fact = it end
    end
    T.truthy(item, "fixture: Sinister Strike's facts went through Panel.Tags")
    T.truthy(fact, "the awards-a-combo-point line is still drawn, as a plain fact")
    for _, t in ipairs(item.list) do
        T.truthy(not t.text:GetText():find("COMBO"), "no combo tag: this ability spends no combo points")
    end
    noErrors()
end)

-- owner, 2026-12-29: a finisher at 0 Energy (a proc, or a talent that refunds the cost) sends
-- no energy line at all, so the combo-point line was the tooltip's only sign of its cost, and it
-- still read as a plain gray fact, not a tag (Eviscerate, reported missing its combo-point tag
-- entirely). With no energy fact to join, the combo line becomes the cost on its own.
T.test("tooltip tiles: Eviscerate at 0 Energy still tags its combo-point cost", function()
    _G.ENERGY, _G.MANA, _G.RAGE, _G.FOCUS = "Energy", "Mana", "Rage", "Focus"
    _G.COMBO_POINTS = "Combo Points"
    local DUI, ns, TT = load()
    -- The stub's own PowerBarColor (set up for the fake client's other power types) has no entry
    -- for combo points; the game's own does (r=1, g=0.96, b=0.41), so the tag still gets a power's
    -- color instead of falling back to the plain gray a fact would have had.
    _G.PowerBarColor.COMBO_POINTS = { r = 1.00, g = 0.96, b = 0.41 }
    GameTooltip:Hide()
    local tip = W.fill(1, {
        { "Eviscerate", "Rank 7" },
        { "1-5 Combo Points" },
        { "Melee Range" },
        { "Instant" },
        { "Finishing move that causes damage per combo point." },
    }, nil, { type = 1, id = 2098 })
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    local item
    for i = 1, p.count do
        if p.items[i].kind == "tags" and p.items[i].puuiFacts then item = p.items[i] end
    end
    T.truthy(item, "fixture: Eviscerate's facts went through Panel.Tags")
    local combo
    for _, t in ipairs(item.list) do
        if t.text:GetText():find("COMBO") then combo = t end
    end
    T.truthy(combo, "fixture: a combo-point tag, with no energy cost to join it to")
    T.eq(combo.text:GetText(), "1-5 COMBO POINTS", "the only cost the spell has still reads in full")
    local r, g, b = combo.text:GetTextColor()
    local want = _G.PowerBarColor.COMBO_POINTS
    local wr, wg, wb = DUI.Style.Soften(want.r, want.g, want.b)
    T.near(r, wr, 1e-6, "the tag reads combo points' own color, not plain gray, even at 0 Energy")
    T.near(g, wg, 1e-6)
    T.near(b, wb, 1e-6)
    noErrors()
end)

-- Codex review, 2026-12-29: Daylight UI's "tag" pool can hand the exact same frame to a header's
-- own tag on one card and a spell fact on the next; chips and factChips each keep a cell on it,
-- keyed by the frame, so the one that isn't this draw's role has to be vacated or it would still
-- be painted underneath at its old width.
T.test("tooltip tags: a pooled frame switching role vacates its other store's cell", function()
    local _, ns, TT = load()
    GameTooltip:Hide()
    local tip = W.fill(1, {
        { "Pyroblast", "Rank 1" },
        { "6 sec cast" },
        { "125 Mana" },
        { "35 yd range" },
    }, nil, { type = 1, id = 11366 })
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    local item
    for i = 1, p.count do
        if p.items[i].kind == "tags" and p.items[i].puuiFacts then item = p.items[i] end
    end
    T.truthy(item and item.list[1], "fixture: Pyroblast has a fact tag to reuse")
    local t = item.list[1]
    T.truthy(ns.TipLook.TagOf(t).fact ~= nil and ns.TipLook.TagOf(t).fact.ink ~= nil, "it starts chipped as a fact")
    T.truthy(ns.TipLook.TagOf(t).header == nil, "fixture: nothing has chipped it as a header yet")

    -- The same frame, handed back as a header tag (puuiFacts unset) on the next row, as
    -- Daylight UI's pool would when it reuses a frame across cards.
    p.items[p.count + 1] = { kind = "tags", list = { t } }
    p.count = p.count + 1
    ns.TipLook.Draw(p, 1)

    T.truthy(ns.TipLook.TagOf(t).header ~= nil and ns.TipLook.TagOf(t).header.ink ~= nil, "it is now chipped as a header")
    local stale = ns.TipLook.TagOf(t).fact
    T.truthy(stale == nil or stale.ink == nil, "its old fact chip is vacated, not left painted underneath")
    T.truthy(stale == nil or not stale.cell.fill:IsShown(), "the old fact cell's fill is hidden")
    noErrors()
end)

T.test("tooltip tags: a spell's tag fills its box at a scale where a pixel is not one unit", function()
    local DUI, ns, TT = load()
    local p = show(ns, TT, "mouseover", mob(33))
    local screen = GetPhysicalScreenSize
    GetPhysicalScreenSize = function() return 2560, 1440 end
    DUI.Pixel.Refresh()
    TT.RichPanel.Begin(p, "spell", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    TT.RichPanel.Header(p, { title = "Fireball" })
    TT.RichPanel.Tiles(p, { { "Instant", "Cast" }, { "25 Energy", "Cost", { 1, 1, 0 } } })
    local widths = {}
    local real = ns.Render.CellPaint
    ns.Render.CellPaint = function(o, w, ...)
        widths[o] = w
        return real(o, w, ...)
    end
    TT.RichPanel.Finish(p)
    ns.Render.CellPaint = real
    local list = p.items[p.count].list
    local px = ns.Geometry.Px(list[1], 1)
    T.truthy(math.abs(px - 1) > 0.1, "fixture: a pixel is not one unit: " .. px)
    for _, t in ipairs(list) do
        T.near(widths[ns.TipLook.TagOf(t).fact.cell], t:GetWidth() / px, 0.01, "the tag's width in pixels")
    end
    GetPhysicalScreenSize = screen
    DUI.Pixel.Refresh()
    noErrors()
end)

T.test("tooltip close: a clicked card's level and number stand clear of its close tag", function()
    local _, ns, TT = load()
    local tip = GameTooltip
    local function drawn(closes)
        tip.CloseButton = closes
        local p, own = show(ns, TT, "mouseover", mob(33))
        return p, own, -select(4, own.level.box:GetPoint(1))
    end
    local _, _, without = drawn(nil)
    local b = CreateFrame("Button", nil, tip)
    local card, _, with = drawn(b)
    local C = ns.Style.CLOSE
    local tag = C.high * C.wide * b:GetEffectiveScale() / card:GetEffectiveScale()
    T.near(with - without, tag, 1e-6, "the level moves over by the tag")
    b:Hide()
    T.near(select(3, drawn(b)), without, 1e-6, "and not for a hidden one")
    b:Show()

    local p = TT.RichPanel.Get(tip)
    TT.RichPanel.Begin(p, "item", { { 1, 0, 0 }, { 1, 0.4, 0.3 } })
    TT.RichPanel.Header(p, { title = "Sword of the Long Name", number = "245", cap = "Item level" })
    TT.RichPanel.Finish(p)
    local item = p.items[1]
    local x = -select(4, item.number:GetPoint(1))
    T.truthy(x >= tag, "the number starts past the tag: " .. x)
    T.eq(-select(4, item.cap:GetPoint(1)), x, "its words with it")
    tip.CloseButton = nil
    noErrors()
end)
