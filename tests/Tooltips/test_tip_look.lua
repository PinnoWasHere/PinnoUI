local stub = require("stub")
local H = require("pu_harness")
local W = require("tooltip_world")

-- The comic tooltip card (PinnoUI/Tooltips/TipLook.lua): its level's cell and digits wear what the unit's frame shows, and what follows its header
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
        T.eq(n, ({ difficulty = 5, white = 1, class = 2, custom = 1 })[setting], "fixture: the colors differ")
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
    T.eq(to, text({ 1, 0.82, 0 }), "the even level's color")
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
    T.truthy(item.pinnoFacts, "fixture: marked as a spell's facts")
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
        if p.items[i].kind == "tags" and p.items[i].pinnoFacts then item = p.items[i] end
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
        if it.kind == "tags" and it.pinnoFacts then item = it end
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
        if p.items[i].kind == "tags" and p.items[i].pinnoFacts then item = p.items[i] end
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
        if p.items[i].kind == "tags" and p.items[i].pinnoFacts then item = p.items[i] end
    end
    T.truthy(item and item.list[1], "fixture: Pyroblast has a fact tag to reuse")
    local t = item.list[1]
    T.truthy(ns.TipLook.TagOf(t).fact ~= nil and ns.TipLook.TagOf(t).fact.ink ~= nil, "it starts chipped as a fact")
    T.truthy(ns.TipLook.TagOf(t).header == nil, "fixture: nothing has chipped it as a header yet")

    -- The same frame, handed back as a header tag (pinnoFacts unset) on the next row, as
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
