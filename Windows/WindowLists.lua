-- The Professions window and the Spellbook in the windows' look (docs/tasks/p3-parts-lists.yaml):
-- Daylight UI's recipe list, recipe page, crafting footer, docked panes and linked profession, and
-- its spells, training and talents pages, each window behind its own switch. Windows.lua holds the
-- shell, the ledger that gives each piece back, and the builders (Windows.Kit); this file holds the
-- parts those windows add (search and quantity fields, filter chips, icon housings) and says which
-- piece of a page takes which part. Another window's pages join through K.Add (WindowSocial.lua,
-- WindowBags.lua).
--
-- Each page has one route, a guarded hook on the function of Daylight UI's that draws it
-- (Daylight.Windows.Lists):
--   clist    the recipe list: search, chips, headings, rows, the picked row
--   crecipe  the recipe page: section rules, material tiles
--   cfoot    the crafting footer: rule, buttons, quantity box, progress row
--   cspells  the abilities row: rule, icon housings
--   chead    the profession tabs and the skill bar
--   cdock    the docked panes' body (Glowey's Recipes' pane), never what a pane holds
--   cview    a linked profession's window
--   bhead    the Spellbook's tabs
--   bspells  the spells page: search, chips, headings, rows, icon housings, buttons
--   btrain   the training page: search, chips, sections, rows
--   btalent  the talents page: set tabs, search, tree headings, tile housings
--   bfoot    its footer: rule and buttons
-- A helper hook (HELPS) hears another moment of a page and dresses it while the page's own route runs.
-- Daylight UI keeps every word, icon, count, difficulty and quality color, rank ring, cooldown,
-- autocast light, drag, click and cast. A setting reaches the pages that show; a hidden page is
-- marked (stale) and takes the look as it is filled or shown.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Construct = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Construct
local ChatField = ns.ChatField
local K = ns.Windows.Kit
local Lists = Daylight.Windows.Lists
local guard = Daylight.Windows.Guard
local readable = Geometry.Readable
local values, own = K.values, K.own
local WEAK = { __mode = "k" }

local EDGES = { "top", "bottom", "left", "right" }

local function ownAll(set, route)
    for _, k in ipairs(EDGES) do own[set[k]] = route end
end

-- == Fields: a typing box's housing ==
--
-- Widgets.Input (Options/Widgets.lua 2240-2395) keeps its text, hint, icon, clear button, focus and
-- typing. Its background, outline and lit outline are hidden under PenUltimate UI's own, which are the box's
-- own textures under its icon and words (K.Ground). Every hover, focus and hide of the box ends in its
-- own Paint, which is heard, so no script of PenUltimate UI's sits on a box. A box takes 059-J's housing, and on focus the chat field's
-- Chromatic Horizon (ChatField.Turn, Construct.ChatField): the line and wash sweep in from the left in
-- the class color, and back out as it is left. A number typed in has the same box; 059-J's rule is for the
-- number beside a slider (WindowControls.lua).

local fields = setmetatable({}, WEAK)               -- edit box -> PenUltimate UI's housing on it (ground)
local moving = {}                                   -- edit box -> its housing while its sweep runs
local stepper

local function focused(e)
    local ok, f = guard(e.HasFocus, e)
    return (ok and f == true) or rawget(e, "padEditing") == true
end

local function over(e)
    local ok, o = guard(e.IsMouseOver, e)
    return ok and o == true
end

local function dimmed(l, k) return k and { color = l.color, alpha = l.alpha * k, size = l.size } or l end

-- What o draws between layer a and layer b, t of the way, in o's own table slot.
local function between(o, slot, a, b, t)
    local l = o[slot] or {}
    o[slot] = l
    l.color, l.alpha, l.size = Style.Toward(a.color, b.color, t), a.alpha + (b.alpha - a.alpha) * t, a.size
    return l
end

local function faint(l, k) return { color = l.color, alpha = l.alpha * k, size = l.size } end

-- The housing o in the look v, on region o.at (nil: the ground itself): the ink border, inside it the line the pointer and the typing
-- light, and outside it the windows' outer line while its box is typed in (Study 071). Nothing here reads a size, so a new one is
-- never heard. o.light: how far the pointer lit it, o.m.k: how far the typing did. o.dim: the share of it a disabled box shows (nil: all).
local function paintSearch(o, v)
    local at, k, light = o.at or o, o.m.k, not o.dim and o.light or 0
    local edge = dimmed(v.fieldEdge, o.dim)
    local ring = K.Shown(edge) > 0 and edge.size or 0
    K.OwnPaint(o.well, dimmed(between(o, "ground", between(o, "over", v.search, v.fieldOver, light), v.fieldOn, k), o.dim))
    K.LayStrips(o.edges, at, Geometry.Px(at, ring))
    K.PaintStrips(o.edges, edge, ring > 0)

    if o.ring ~= ring or o.px ~= Geometry.Px(at, 1) then
        o.ring, o.px = ring, Geometry.Px(at, 1)
        o.seat:ClearAllPoints()
        o.seat:SetPoint("TOPLEFT", at, "TOPLEFT", ring * o.px, -ring * o.px)
        o.seat:SetPoint("BOTTOMRIGHT", at, "BOTTOMRIGHT", -ring * o.px, ring * o.px)
    end
    local line = between(o, "lit", faint(v.fieldOverLine, light), v.searchFocus, k)
    line.size = v.searchFocus.size or 1
    K.LayStrips(o.line, o.seat, Geometry.Px(at, line.size))
    K.PaintStrips(o.line, line, line.size > 0)
    Render.BoxPrintLay(o.print, 0, faint(v.keyline, k))

    local icon = o.icon
    if not icon then return end
    local lit = K.Shown(v.searchFocus) * k
    if lit > 0 then
        o.glyph:SetTexture(icon:GetTexture())
        Render.Paint(o.glyph, v.searchFocus.color, lit)
    end
    o.glyph:SetShown(lit > 0 and icon:IsShown())
end

local function paintField(o) paintSearch(o, values) end

local function step(_, elapsed)
    for e, o in pairs(moving) do
        if not o.runs(o) then
            moving[e] = nil
        else
            if not ChatField.Step(o.m, (elapsed or 0) * 1000) then moving[e] = nil end
            o.draws(o)
        end
    end
    if next(moving) == nil then stepper:SetScript("OnUpdate", nil) end
end

local function relit(o, share)
    o.light = share
    if o.runs(o) then o.draws(o) end
end

-- Brings field o in line with its box e: focus turns the sweep, the pointer lights the border. A box
-- that hid lands dormant at once, and a sweep stopped midway (the look went off) runs on. Returns whether
-- something it draws changed. o.deaf: the pointer does not light it. While a sweep runs, o.runs(o) says whether to go on and o.draws(o)
-- paints a step.
local function follow(e, o)
    local on, hot = focused(e), not o.deaf and over(e)
    local turn = on ~= o.m.on or (o.m.dur ~= nil and not moving[e])
    local changed = hot ~= o.hot or turn
    o.hot = hot
    ns.Passage.Light(o, hot, relit)
    if turn then
        if ChatField.Turn(o.m, on, K.Visible(e) and Daylight.MotionOn()) then
            moving[e] = o
            stepper = stepper or CreateFrame("Frame")
            stepper:SetScript("OnUpdate", step)
        else
            moving[e] = nil
        end
    end
    return changed
end

local function heed(e, o) if follow(e, o) then paintField(o) end end

local function runs(o) return K.Running(o.route) end
local function draws(o) K.Again(paintField, o) end

local function clearSearch(o)
    ns.Passage.Forget(o)
    o.light = nil
    o.well:Hide()
    for _, k in ipairs(EDGES) do
        o.edges[k]:Hide()
        o.line[k]:Hide()
    end
    Render.BoxPrintAway(o.print)
    if o.glyph then o.glyph:Hide() end
end

-- Housing o on box e takes the magnifier icon (nil: the box has none, or not yet).
local function giveIcon(e, o, icon)
    if o.glyph or not icon then return end
    o.icon, o.glyph = icon, Render.Solid(e, "OVERLAY", 7)
    o.glyph:SetAllPoints(icon)
    o.glyph:Hide()
end

-- PenUltimate UI's housing on search box e, unpainted. o: the ground it hangs from, or a table with the region it covers (at)
-- and its magnifier (icon), which takes the line's color while its box is typed in.
local function makeSearch(e, o)
    o.m = ChatField.Machine()
    o.well = Render.Solid(e, "BACKGROUND", 0)
    o.well:SetAllPoints(o.at or e)
    o.edges = K.Strips(e, "BORDER", 0)
    o.seat = Render.Solid(e, "BORDER", 1)
    o.seat:Hide()
    o.line = K.Strips(e, "BORDER", 1)
    o.print = Render.BoxPrint(e, o.at or o)
    giveIcon(e, o, o.icon)
end

local function dressField(e, route)
    if type(e) ~= "table" or type(e.Paint) ~= "function" or type(e.bg) ~= "table" then return end
    local o = fields[e]
    if not o then
        ns.WindowControls.Leave(e)
        o = K.Ground(e, clearSearch)
        o:SetAllPoints(e)
        o.runs, o.draws, o.icon = runs, draws, e.icon
        makeSearch(e, o)
        fields[e] = o
    end
    o.route = route
    own[o] = route
    if not o.watched then
        o.watched = K.HookOnce(e, "Paint", function()
            if K.Quiet() or not K.Running(o.route) then return end
            if not K.Checked() then return K.Queue() end
            K.Again(heed, e, o)
        end)
    end
    local hid = true
    for _, k in ipairs({ "bg", "edge", "lit" }) do
        if type(e[k]) == "table" then hid = K.Hide(e[k], route) and hid end
    end
    if not hid then return o:Hide() end
    K.ShowOwn(o)
    follow(e, o)
    paintField(o)
end

K.Search, K.FieldIcon = dressField, giveIcon

-- == Filter chips ==
--
-- Widgets.Chip (Options/Widgets.lua 6192-6277) keeps its word, size, place, sound and click. Its
-- rounded pill is hidden under a square housing. A chip that switches something on and off
-- (Daylight.Controls.Switches) has 059-J's seal before the word: an outline, and a core that fills in as
-- it goes on. The word moves right by half the room the seal takes. Any other, a shortcut or one of a set
-- to pick from, has no seal: picked, its border lights and the focus wash fills it. The hover and the pick
-- follow the chip's own eased glow and fill through its own Paint. A picked chip's word is the light ink.

local chips = setmetatable({}, WEAK)
local SEAL_GAP = 4                                  -- units between the seal and the word
local mixed = { {}, {} }

local function blend(slot, a, b, t)
    local c = mixed[slot]
    for i = 1, 3 do c[i] = a[i] + (b[i] - a[i]) * t end
    return c
end

local function share(v) return readable(v) and math.max(0, math.min(1, v)) or 0 end

local function inkBack(_, b) b.Paint() end

-- The seal's place, n px a side, on whole pixels from the chip's top left, so its outline and core
-- keep their sides: the word is centered, so its own left edge can fall between two pixels.
local function laySeat(b, o, n, side)
    local w, h, tw = b:GetWidth(), b:GetHeight(), b.text:GetStringWidth()
    local unit = side / n
    if not (readable(w) and readable(h) and readable(tw)) then return end
    local x = Geometry.Snap((w - side - SEAL_GAP - tw) / 2 / unit) * unit
    local y = Geometry.Snap((h - side) / 2 / unit) * unit
    o.seat:ClearAllPoints()
    o.seat:SetPoint("TOPLEFT", b, "TOPLEFT", x, -y)
    o.seat:SetSize(side, side)
end

-- The chip's housing in the look v, with a seal if it has one (o.sealed), its pick and hover shares read from b.
-- word(b, o, x) moves the word x units right of the middle. Returns the pick's share.
local function paintChip(b, o, v, word)
    local on = share(b.fill)
    local lit = math.max(on, share(b.glow))
    local edge, seal = v.searchEdge, v.chipSeal
    K.OwnPaint(o.well, v.chip)
    local d = edge.size or 0
    if d > 0 then K.LayStrips(o.edges, b, Geometry.Px(b, d)) end
    o.line.color = blend(1, edge.color, seal.color, lit)
    o.line.alpha = edge.alpha
    K.PaintStrips(o.edges, o.line, d > 0)

    local wash = o.sealed and 0 or K.Shown(v.searchWash) * on
    if wash > 0 then Render.Paint(o.wash, v.searchWash.color, wash) end
    o.wash:SetShown(wash > 0)

    local n = o.sealed and K.Shown(seal) > 0 and seal.size or 0
    local side = n > 0 and Geometry.Px(b, n) or 0
    local shift = n > 0 and (side + SEAL_GAP) / 2 or 0
    word(b, o, shift)
    if n > 0 then
        laySeat(b, o, n, side)
        K.LayStrips(o.seal, o.seat, Geometry.Px(b, 1))
        o.rim.color, o.rim.alpha = blend(2, edge.color, seal.color, lit), seal.alpha
    end
    K.PaintStrips(o.seal, o.rim, n > 0)
    if n > 0 and on > 0 then
        local inset = Geometry.Px(b, math.min(2 + Geometry.Snap((n - 4) / 2 * (1 - on)), math.floor((n - 1) / 2)))
        o.core:ClearAllPoints()
        o.core:SetPoint("TOPLEFT", o.seat, "TOPLEFT", inset, -inset)
        o.core:SetPoint("BOTTOMRIGHT", o.seat, "BOTTOMRIGHT", -inset, inset)
        Render.Paint(o.core, seal.color, seal.alpha * on)
        o.core:Show()
    else
        o.core:Hide()
    end
    return on
end

local clearChip

local function placeWord(b, o, shift)
    if o.shift == shift and K.Marked(b.text, "spot") then return end
    K.KeepSpot(b.text, o.route)
    b.text:ClearAllPoints()
    b.text:SetPoint("CENTER", b, "CENTER", shift, 0)
    o.shift = shift
end

local function paintLive(b, o)
    if K.Page.Drawn(b) then
        clearChip(o)
        return K.Page.Chip(b, o, share(b.fill), share(b.glow))
    end
    if paintChip(b, o, values, placeWord) > 0.5 then
        K.Mark(b.text, "ink", o.route, inkBack, b)
        Render.TextColor(b.text, Style.PANEL.text, 1)
    end
end

-- PenUltimate UI's housing and seal on chip b, unpainted.
local function makeChip(b)
    local o = { well = Render.Solid(b, "BACKGROUND", 0), wash = Render.Solid(b, "BACKGROUND", 1), edges = K.Strips(b, "BORDER", 0), line = {}, rim = {},
        seat = Render.Solid(b, "ARTWORK", 0), seal = K.Strips(b, "ARTWORK", 0), core = Render.Solid(b, "ARTWORK", 1) }
    o.well:SetAllPoints(b)
    o.wash:SetAllPoints(b)
    o.wash:Hide()
    o.seat:Hide()
    return o
end

clearChip = function(o)
    for _, t in ipairs({ o.well, o.wash, o.core }) do t:Hide() end
    for _, k in ipairs(EDGES) do
        o.edges[k]:Hide()
        o.seal[k]:Hide()
    end
end

local function dressChip(b, route)
    if type(b) ~= "table" or type(b.Paint) ~= "function" or type(b.base) ~= "table" or type(b.text) ~= "table" then
        return
    end
    local o = chips[b]
    if not o then
        ns.WindowControls.Leave(b)
        o = makeChip(b)
        chips[b] = o
    end
    o.route, o.sealed = route, Daylight.Controls.Switches(b)
    own[o.well], own[o.wash], own[o.core] = route, route, route
    ownAll(o.edges, route)
    ownAll(o.seal, route)
    if not o.watched then
        o.watched = K.HookOnce(b, "Paint", function()
            if K.Quiet() or not K.Running(o.route) then return end
            if not K.Checked() then return K.Queue() end
            K.Again(paintLive, b, o)
        end)
    end
    for _, k in ipairs({ "base", "bg", "edge", "lit" }) do
        if type(b[k]) == "table" then K.Hide(b[k], route) end
    end
    paintLive(b, o)
end

-- Daylight UI's own layout of a page's chips, by route; the others stand in one row. Training's is private to its file, so
-- it draws the page again on the next frame.
local LAY = {
    clist = function(n) n.List.LayoutChips(n.List.pane) end,
    bspells = function(n) n.Spells.FitChips(n.Spells.page) end,
    btrain = function(n) n.Training.Soon() end,
}
local CHIP_GAP = 6

local function dressChips(list, route, only)
    if only and only ~= "chip" then return end
    local moved = false
    for _, b in pairs(list) do
        if b and (not only or K.Visible(b)) then
            if K.Page.Drawn(b) and type(b.text) == "table" then moved = K.Page.Fit(b, route) or moved end
            dressChip(b, route)
        end
    end
    if not moved or InCombatLockdown() then return end
    local n = LAY[route] and K.Ok(route)
    if not n then return K.Page.Line(list, route, CHIP_GAP) end
    local function lay() LAY[route](n) end
    K.Page.Lays(route, lay)
    K.Quietly(lay)
end

-- == Icon housings (Study 033's flat graphite) ==

-- A spell icon's housing: Daylight UI's shell round it (Style.Shell on its well) hidden under a flat
-- square behind the icon, which shows as an edge size px wide. The icon keeps its size and place.
local housings = setmetatable({}, WEAK)

-- The housing t behind icon in the look v, w the frame it is measured on.
local function paintIcon(t, w, icon, v)
    local d = Geometry.Px(w, v.iconWell.size)
    if t.at ~= d then
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", icon, "TOPLEFT", -d, d)
        t:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", d, -d)
        t.at = d
    end
    K.OwnPaint(t, v.iconWell)
end

local function dressIcon(b, route)
    local w, icon = b.well, b.icon
    if type(w) ~= "table" or type(icon) ~= "table" then return end
    local s = Daylight.Windows.Quests.Shell(w)
    if not s then return end
    local t = housings[b]
    if not t then
        t = Render.Solid(w, "BACKGROUND", 0)
        housings[b] = t
    end
    own[t] = route
    if not K.Hide(s, route) then return t:Hide() end
    paintIcon(t, w, icon, values)
end

-- The builders the Settings Preview draws its own pieces with (WorkspaceWindowPreview.lua).
K.MakeSearch, K.PaintSearch, K.MakeChip, K.PaintChip = makeSearch, paintSearch, makeChip, paintChip

-- The same field and chip everywhere else (WindowControls.lua), and whether this file dressed b.
K.FollowField, K.ClearSearch, K.ClearChip = follow, clearSearch, clearChip
K.HasField = function(b) return fields[b] ~= nil or chips[b] ~= nil end

-- == The pages ==
--
-- Each dresser takes its window's namespace n (Lists.Space) and only, one group of a look change on
-- the pieces that show (nil: the whole page).

local function button(b, route, only)
    if type(b) == "table" and (not only or (only == "button" and K.Visible(b))) then K.Button(b, route) end
end

local function search(e, route, only)
    if not only or (only == "search" and K.Visible(e)) then K.Search(e, route) end
end

local function bar(b, route, only)
    if type(b) == "table" and (not only or only == "bar") then
        K.Progress(b, route, "pair", Daylight.Windows.Character.PaintPetXP, nil, true)
    end
end

local PARTS = { section = true, tile = true, hover = true }

local function parts(page, route, only)
    if only == "rarity" then only = "tile" end
    if not only or PARTS[only] then K.Parts(page, route, only, K.Tile) end
end

local pickedLine                                    -- the recipe list's row dressed as picked

local function lineOf(n, id)
    local lines = n.List.lines
    return type(lines) == "table" and id ~= nil and lines[id] or nil
end

local function isPicked(p) return type(p) == "table" and type(p.lineSpec) == "table" and p.lineSpec.picked == true end

local function findPicked(n)
    pickedLine = nil
    for _, p in ipairs(n.List.pane.stack.pieces) do
        if isPicked(p) then
            pickedLine = p
            return
        end
    end
end

local DRESS = {
    clist = function(n, only)
        local pane = n.List.pane
        search(pane.search, "clist", only)
        dressChips({ pane.rarity or false, pane.skill or false, pane.mats or false, pane.profit or false,
            pane.slot or false }, "clist", only)
        parts(pane, "clist", only)
        if only then return end
        findPicked(n)
        if K.Page.Drawn(pane) then K.Page.Recipes(pane.stack.pieces, "clist") end
    end,
    crecipe = function(n, only)
        local pane = n.Recipe.pane
        parts(pane, "crecipe", only)
        if only or not K.Page.Drawn(pane) then return end
        for _, r in ipairs({ pane:GetParent():GetRegions() }) do
            if r:GetObjectType() == "Texture" then K.Page.Rule(r, "crecipe") end
        end
        K.Page.Recipe(n, "crecipe")
    end,
    cfoot = function(n, only)
        local M = n.Make
        K.Footer(M.foot, "cfoot", only)
        local box, row = M.box, M.row
        if type(box) == "table" then
            button(box.less, "cfoot", only)
            button(box.more, "cfoot", only)
            search(box.num, "cfoot", only)
        end
        if type(row) == "table" then
            button(row.stop, "cfoot", only)
            if K.Page.Drawn(row) then K.Page.Making(row, "cfoot") else bar(row.bar, "cfoot", only) end
        end
    end,
    cspells = function(n, only)
        local row = n.Spells.row
        if (not only or only == "footer") and type(row.line) == "table" then K.Page.Rule(row.line, "cspells", "footer", K.TopRule) end
        if not only or only == "icon" then
            for _, b in ipairs(row.icons) do
                if b:IsShown() then dressIcon(b, "cspells") end
            end
        end
    end,
    chead = function(n, only)
        local f = n.Window.frame
        if (not only or only == "tab") and type(f.tabs) == "table" then K.Tabs(f.tabs, "chead", true) end
        bar(f.skill, "chead", only)
    end,
    cdock = function(n, only)
        if only and only ~= "pane" then return end
        for _, p in ipairs(n.Window.panes) do
            local pane = p.frame
            local s = Daylight.Windows.Quests.Shell(pane)
            local b = K.bodies[pane]
            if s and K.Hide(s, "cdock") then
                K.idOf[pane] = "craft"
                b = K.Body(pane)
                b.shell = s
                own[b] = "cdock"
                K.PaintBody(pane, b)
            elseif b then
                b:Hide()
            end
        end
    end,
    cview = function(n, only)
        local page = n.View.page
        search(page.search, "cview", only)
        bar(page.bar, "cview", only)
        parts(page, "cview", only)
    end,
    bhead = function(n, only)
        local f = n.Window.frame
        if (not only or only == "tab") and type(f.tabs) == "table" then K.Tabs(f.tabs, "bhead", true) end
    end,
    bspells = function(n, only)
        local page = n.Spells.page
        search(page.search, "bspells", only)
        dressChips(page.chips, "bspells", only)
        button(page.more, "bspells", only)
        button(page.bind, "bspells", only)
        if not only or only == "section" then parts(page, "bspells", only) end
        if only and only ~= "icon" and only ~= "hover" then return end
        for _, p in ipairs(page.stack.pieces) do
            for _, b in ipairs(type(p.cells) == "table" and p.cells or {}) do
                if b:IsShown() then
                    if only ~= "hover" then dressIcon(b, "bspells") end
                    if only ~= "icon" then
                        if K.held[b.hover] then K.Hover(b.hover, "bspells") else K.lazy[b.hover] = "bspells" end
                    end
                end
            end
        end
    end,
    btrain = function(n, only)
        local page = n.Training.page
        search(page.search, "btrain", only)
        dressChips(page.chips, "btrain", only)
        button(page.more, "btrain", only)
        parts(page, "btrain", only)
    end,
    bfoot = function(n, only)
        local page = n.Talents.page
        local line = type(page.foot) == "table" and page.foot.line
        if (not only or only == "footer") and line then K.Page.Rule(line, "bfoot", "footer", K.TopRule) end

        -- The button strip's own rule is one Daylight UI never shows: only its buttons are dressed,
        -- the hidden ones too, since Daylight UI fills the strip before it opens the window.

        local bar = page.actions
        for _, b in ipairs(type(bar) == "table" and type(bar.buttons) == "table" and bar.buttons or {}) do
            button(b, "bfoot", only)
        end
    end,
}

K.DressButton, K.DressSearch, K.DressChips, K.DressParts = button, search, dressChips, parts

-- A tree's heading rule, over Daylight UI's glow behind the heading: under its icon, name and points,
-- clear of the first row's rank rings.
local HEAD_CLEAR = 6

local function treeRule(head)
    return function(t, piece, v)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", piece, "TOPLEFT", 0, HEAD_CLEAR - head)
        t:SetPoint("TOPRIGHT", piece, "TOPRIGHT", 0, HEAD_CLEAR - head)
        t:SetHeight(Geometry.Px(piece:GetParent(), v.size or 1))
    end
end

K.TreeRule = treeRule

local TREES = { tab = true, section = true, ground = true, card = true }     -- the parts the talent trees draw

DRESS.btalent = function(n, only)
    local page = n.Talents.page
    search(page.search, "btalent", only)
    button(page.builds, "btalent", only)
    if not only or only == "tab" then K.Tabs(page.sets, "btalent") end
    if not only or TREES[only] then K.Trees.Dress(n) end
end

-- The frame a route's pieces sit on, or nil while Daylight UI has not built it.
local PAGE = {
    clist = function(n) return n.List.pane end,
    crecipe = function(n) return n.Recipe.pane end,
    cfoot = function(n) return n.Make.foot and n.Recipe.pane end,
    cspells = function(n) return n.Spells.row end,
    chead = function(n) return n.Window.frame end,
    cdock = function(n) return n.Window.frame end,
    cview = function(n) return n.View.page end,
    bhead = function(n) return n.Window.frame end,
    bspells = function(n) return n.Spells.page end,
    btrain = function(n) return n.Training.page end,
    btalent = function(n) return n.Talents.page end,
    bfoot = function(n) return n.Talents.page end,
}

-- == Hooks ==

local ROUTES = {
    craft = { "clist", "cpick", "cpatch", "crecipe", "cfoot", "cmake", "cspells", "chead", "cdock", "cview", "cviewfit" },
    book = { "bhead", "bspells", "btrain", "btalent", "bfoot" },
}
local HELPS = { cpick = "clist", cpatch = "clist", cmake = "cfoot", cviewfit = "cview" }
local HOVERS = { "clist", "crecipe", "cview", "bspells", "btrain" }
local HEAD = { craft = "chead", book = "bhead" }    -- window id -> the route its header tabs are on
local MINE = {}                                     -- hook name -> whether a call is its window's own
local AHEAD = {}                                    -- route -> told when its page is stale while hidden

K.ids = {}
local idOfRoute = {}
for id, list in pairs(ROUTES) do
    K.ids[id] = true
    for _, name in ipairs(list) do idOfRoute[name] = id end
end

-- The parts a layer draws here. A layer not named draws nothing on these windows.
local GROUP = {
    body = { "pane" }, border = { "pane" }, shadow = { "pane" }, tab = { "tab" }, section = { "section", "sideEdge" },
    stroke = { "section", "ground", "tile" }, strip = { "ground", "tile" }, emptySlot = { "slot" }, stage = { "ground" }, controlText = { "button", "chip" },
    side = { "card", "ground" }, footer = { "footer" }, button = { "button" }, buttonEdge = { "button" }, buttonPrimary = { "button" },
    searchEdge = { "chip" }, searchFocus = { "search", "chip" }, searchWash = { "chip" },
    chip = { "chip" }, tile = { "tile" }, tileEdge = { "tile" }, wash = { "tile" }, rarity = { "rarity" },
    slotWell = { "slot", "icon", "talent" }, hover = { "hover", "button" }, lit = { "lit", "button" },
    groupRule = { "rule" }, track = { "bar" }, fill = { "bar" },
}
for _, key in ipairs(Style.FIELD) do GROUP[key] = GROUP[key] or { "search" } end

local hooks = K.hooks
local settled = false                               -- the hooks are as the switches want
local whole = false                                 -- every page waits to be dressed again
local stale = {}                                    -- route -> true: its hidden page has an older look
local swept = {}                                    -- window -> true: its hooks were read this frame

local function space(name) return Lists.Space(idOfRoute[name]) end

-- Runs f as code of route name's window: its errors count for that window (Daylight.Fit).
local function inPart(name, f, ...) return Daylight.Fit.Guard(Lists.Part(name))(f, ...) end

-- The ground of name's window behind its open page, on the route of its header.
local function ground(name, n)
    local id = idOfRoute[name]
    local route = HEAD[id]
    if not (route and hooks[route] and Style.WINDOW.drawn[id]) then return end
    local f = (id == "bank" or id == "viewer") and Daylight.Windows.Bags.Frame(n, id) or n.Window.frame
    inPart(name, K.Again, K.Page.Stand, f, id, route, n)
end

local function dress(name, n, only)
    if not only then stale[name] = nil end
    inPart(name, K.Again, DRESS[name], n, only)
    if not only or only == "ground" then ground(name, n) end
end

local function unswept() wipe(swept) end

-- Window id's hooks still hearing, read once a frame: one Daylight UI ended gives back its pieces and is
-- made again on the next frame.
local function sweep(id)
    if swept[id] then return end
    if type(C_Timer) == "table" then
        if next(swept) == nil then C_Timer.After(0, unswept) end
        swept[id] = true
    end
    local ended = false
    for _, name in ipairs(ROUTES[id]) do
        local h = hooks[name]
        if h and not K.Hears(h) then
            K.Try(K.Drop, name)
            ended = true
        end
    end
    if ended then
        settled = false
        K.Queue()
    end
end

-- Route name's namespace while it may dress, or nil.
K.Ok = function(name)
    sweep(idOfRoute[name])
    return hooks[name] ~= nil and space(name) or nil
end

-- A page marked while hidden, dressed as it shows. opening: its window is not shown yet, so a page
-- shown in it counts.
local function flush(id, opening)
    for name in pairs(stale) do
        if hooks[name] and (id == nil or idOfRoute[name] == id) then
            local n = space(name)
            local p = n and PAGE[name](n)
            if p and (K.Visible(p) or (opening and p:IsShown())) then dress(name, n) end
        end
    end
end

local function flushShown()
    if K.On() and K.Checked() then flush() end
end

-- A header tab was painted: a click shows a page Daylight UI may not fill again.
K.Tabbed = function()
    if next(stale) ~= nil then K.Soon(flushShown) end
end

-- Daylight UI lays the training chips after it draws the list (Book/Training.lua 516-524).
local function trainChips()
    if not (K.On() and K.Checked() and hooks.btrain) then return end
    local n = space("btrain")
    local page = n and n.Training.page
    if not page then return end
    dressChips(page.chips, "btrain")
    button(page.more, "btrain")
end

-- What a hook hears beyond its own page's dressing.
local HEARD = {

    -- A pick moves the look between two rows, never over the whole list.

    cpick = function(n, id)
        local was, now = pickedLine, lineOf(n, id)
        pickedLine = now
        if was and was ~= now then K.Line(was, "clist", "tile") end
        if now then K.Line(now, "clist", "tile") end
    end,
    cpatch = function(n)
        if pickedLine and isPicked(pickedLine) then return end
        local was = pickedLine
        findPicked(n)
        if was then K.Line(was, "clist", "tile") end
        if pickedLine then K.Line(pickedLine, "clist", "tile") end
    end,
    cmake = function(n) DRESS.cfoot(n) end,
    cviewfit = function(n) DRESS.cview(n) end,
    chead = function(n)
        dress("chead", n)
        flush("craft", true)
    end,
    bhead = function(n)
        dress("bhead", n)
        flush("book", true)
    end,
    btrain = function(n)
        dress("btrain", n)
        K.Soon(trainChips)
    end,
}

local function hear(name)
    local main, mine = HELPS[name] or name, MINE[name]
    return function(...)
        if K.Quiet() or not (hooks[name] and hooks[main]) then return end
        if mine and not mine(...) then return end
        if not K.Checked() then return K.Queue() end
        local n = K.Ok(name)
        if not (n and PAGE[main](n)) then return end
        if HEARD[name] then
            inPart(name, K.Again, HEARD[name], n, ...)
            ground(name, n)
        else
            dress(name, n)
        end
        K.Settle()
    end
end

-- Another window's pages, window id: def.routes (its hooks' names, each in Daylight.Windows.Lists),
-- def.head (the route of its header tabs, or nil), the list def.hovers and, by route, def.page,
-- def.dress, def.heard, def.helps and def.mine, as the tables above. def.paints names the public paint
-- a route runs on in place of a hook (K.paints). def.ahead is told when a page of it is stale while hidden.
K.Add = function(id, def)
    K.ids[id], ROUTES[id], HEAD[id] = true, def.routes, def.head
    for _, name in ipairs(def.routes) do
        idOfRoute[name] = id
        AHEAD[name] = def.dress[name] and def.ahead
    end
    for name, f in pairs(def.page) do PAGE[name] = f end
    for name, f in pairs(def.dress) do DRESS[name] = f end
    for name, f in pairs(def.heard or {}) do HEARD[name] = f end
    for name, main in pairs(def.helps or {}) do HELPS[name] = main end
    for name, f in pairs(def.mine or {}) do MINE[name] = f end
    for name, paint in pairs(def.paints or {}) do K.paints[name] = paint end
    for _, name in ipairs(def.hovers or {}) do HOVERS[#HOVERS + 1] = name end
end

-- A page dressed whole, and window id's pages marked while hidden dressed as they show, from a hook
-- (def.heard).
K.Dress, K.Flush = dress, flush

-- The rows' hover washes need the core's light hook, which Windows.lua makes while light is on.
local function light()
    local want = false
    for _, name in ipairs(HOVERS) do want = want or hooks[name] ~= nil end
    want = want or next(K.routes) ~= nil
    if want == (K.light == true) then return end
    K.light = want
    K.LightChanged()
end
K.Light = light

-- The pages dressed again from what is there. layers: the set of layers that changed (nil: the whole look).
K.Redress = function(layers)
    if not (K.On() and K.Checked()) then return end
    local changed = layers and {}
    for layer in pairs(layers or {}) do
        for _, part in ipairs(GROUP[layer] or {}) do changed[part] = true end
    end
    if changed and next(changed) == nil then return end
    for id, list in pairs(ROUTES) do
        local n
        for _, name in ipairs(list) do
            if hooks[name] and DRESS[name] then
                n = n or Lists.Space(id)
                local p = n and PAGE[name](n)
                if p and K.Visible(p) then
                    if changed then
                        for part in pairs(changed) do dress(name, n, part) end
                    else
                        dress(name, n)
                    end
                elseif p then
                    stale[name] = true
                    if AHEAD[name] then AHEAD[name]() end
                end
            end
        end
    end
end

-- Dresses one stale page of the routes in AHEAD now, hidden or not. True while more may be left.
K.Ahead = function()
    if not (K.On() and K.Checked()) then return false end
    for name in pairs(stale) do
        local n = AHEAD[name] and hooks[name] and space(name)
        if n then
            dress(name, n)
            return true
        end
    end
    return false
end

-- The hooks brought in line with the switches and the windows Daylight UI built: what is not wanted is
-- dropped, what is wanted and missing is made, and the pages there are dressed. Runs once a change.
K.Sync = function()
    if settled or not (K.On() and K.Checked()) then return end
    settled = true
    local made = false
    for id, list in pairs(ROUTES) do
        local n = K.Wanted(id) and Lists.Space(id) or nil
        for _, name in ipairs(list) do
            local h = hooks[name]
            if h and not (n and Lists.Has(n, name) and K.Hears(h)) then K.Try(K.Drop, name) end
            if n and not hooks[name] and Lists.Has(n, name) then
                if K.paints[name] then
                    h = K.Paint(name, hear(name))
                else
                    h = not K.Leaving(name) and Lists.Hook(n, name, hear(name)) or nil
                end
                hooks[name] = h
                if h then made = true else settled = false end
            end
        end
    end
    light()
    if made or whole then
        whole = false
        K.Redress()
    end
end

K.Dirty = function() settled, whole = false, true end

K.Stop = function()
    for name in pairs(hooks) do K.Try(K.Drop, name) end
    settled, K.light, pickedLine = false, false, nil
    wipe(stale)
    wipe(moving)
end

-- Window id painted (made, a new title, a style change, another painter's claim). A window built
-- since the hooks were made gets its own; header tabs another painter claimed go back.
K.Painted = function(id)
    if not K.Wanted(id) then return end
    local n = Lists.Space(id)
    local missing = n == nil                        -- Daylight UI names its window once Win.New returned
    for _, name in ipairs(n and ROUTES[id] or {}) do
        if not hooks[name] and Lists.Has(n, name) then missing = true end
    end
    if missing then
        settled = false
        return K.Queue()
    end
    local head = HEAD[id]
    if head and hooks[head] and Daylight.Windows.Claimed("tabs") then dress(head, n, "tab") end
end

-- PenUltimate UI's piece on a field, a chip or a spell's icon, and the frame that runs the fields' sweeps, or
-- nil. Read only.
function ns.Windows.Field(e) return fields[e] end
function ns.Windows.Chip(b) return chips[b] end
function ns.Windows.IconHousing(b) return housings[b] end
function ns.Windows.FieldDriver() return stepper end
