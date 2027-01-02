local stub = require("stub")
local W = require("tooltip_world")
require("former_look").Use()

-- Codex review 1 of p3-tooltips (docs/tasks/p3-tooltips-review1.md): each finding on the real
-- Tooltip module in the fake game, with the injected faults and the coverage the review asked for.
-- Each test fails on the build the review read (9d32078).

local Unit = 2

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

local function on(ns, windows)
    ns.mod.db.windows.enabled = windows ~= false
    ns.mod.db.tooltips.enabled = true
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
end

local function off(ns)
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    stub.RunTimers()
end

local function hover(lines)
    stub.units.mouseover = stub.units.mouseover or { name = "Jaina", class = "MAGE", isPlayer = true }
    local tip = W.fill(Unit, lines or { "Jaina", "Level 60 Mage" }, function(t) t.__unit = "mouseover" end)
    W.update(tip)
    stub.RunTimers()
    return tip
end

-- A fight's frame-only card: a secret line, so its size is secret.
local function secretCard()
    local tip = W.fill(4, { "Ox Bones", "Quest item" }, function()
        GameTooltipTextLeft1:SetText(stub.Secret("Ox Bones"))
    end)
    W.update(tip)
    stub.RunTimers()
    return tip
end

local function warrior(ns) return ns.Style.MaterialPair("class", "WARRIOR")[1] end

local function bordered(ns, s, what)
    T.truthy(W.edge(s).matches(warrior(ns), 1), what .. ": in the window border")
end

local function sameLook(a, b, what)
    for k, v in pairs(a) do T.eq(b[k], v, what .. ": " .. k) end
    for k in pairs(b) do T.truthy(a[k] ~= nil, what .. ": " .. k .. " is new") end
end

local function anchors(r)
    local out = {}
    for i = 1, r:GetNumPoints() do
        local p, rel, relP, x, y = r:GetPoint(i)
        out[#out + 1] = table.concat({ p, tostring(rel), relP, tostring(x), tostring(y) }, ",")
    end
    return table.concat(out, ";")
end

-- Hooks PenUltimate UI made on the Tooltip module's tables and on Style.CutShell through public me.Hook,
-- and those still live (not unhooked).
local function hookSpy(ns)
    local spy = { made = {} }
    local me = ns.me
    local hook = me.Hook
    local TT = stub.tooltip
    local mine = {}
    for _, name in ipairs({ "Tooltip", "RichPanel", "RichPill", "TipGhost" }) do
        if TT and TT[name] then mine[TT[name]] = true end
    end
    me.Hook = function(tbl, name, ...)
        local h = hook(tbl, name, ...)
        local ours = mine[tbl] or (tbl == _G.DaylightUI.Style and name == "CutShell")
        if type(h) == "table" and ours then spy.made[#spy.made + 1] = h end
        return h
    end
    function spy.live()
        local n = 0
        for _, h in ipairs(spy.made) do if not h.dead then n = n + 1 end end
        return n
    end
    function spy.stop() me.Hook = hook end
    return spy
end

-- == 1. Only the border's color changes ==

for _, style in ipairs({ "simple", "verysimple", "rich" }) do
    T.test("tooltips review 1 (1): " .. style .. " keeps its background inset, corners, shadow asset and place", function()
        local DUI, ns, TT = W.load(style)
        local tip = hover()
        local s = style == "rich" and TT.RichPanel.Get(tip).shell or TT.Tooltip.Shell(tip)
        local bg, shadow, corner = anchors(s.bg), s.shadow.TOPLEFT:GetTexture(), anchors(s.border.TOPLEFT)
        local before = W.look(s:GetParent())
        on(ns)
        bordered(ns, s, style)
        T.eq(anchors(s.bg), bg, "the background's inset")
        T.eq(s.shadow.TOPLEFT:GetTexture(), shadow, "the shadow's asset")
        T.eq(anchors(s.border.TOPLEFT), corner, "the corner's curve")
        sameLook(before, W.look(s:GetParent()), style)
        noErrors()
    end)
end

-- == 3. Daylight UI's settings previews ==

T.test("tooltips review 1 (3): Daylight UI's look samples and design editor stay Daylight UI's", function()
    local DUI, ns, TT = W.load()
    on(ns)
    hover()
    local before = ns.Tooltips.Dressed()
    local sample = TT.RichSample.Looks(UIParent)
    local design = TT.RichDesign.New(UIParent)
    stub.RunTimers()
    T.truthy(sample and design, "fixture: the previews")
    T.eq(ns.Tooltips.Dressed(), before, "no preview dressed")
    local previews = 0
    for s in DUI.Style.Shells() do
        local holder = s:GetParent() and s:GetParent().tip
        if holder and not holder:IsObjectType("GameTooltip") then
            previews = previews + 1
            T.falsy(ns.Tooltips.On(s), "a preview card")
            T.isnil(rawget(s.opts, "onPaint"))
        end
    end
    T.truthy(previews >= 2, "fixture: the preview cards: " .. previews)
    noErrors()
end)

-- == 4. A visible card's cut, scale and refill ==

T.test("tooltips review 1 (4): a visible card follows a cut switched off and a new scale, without hiding", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local tip = hover()
    local p = TT.RichPanel.Get(tip)
    T.truthy(DUI.Style.GetCut(p) > 0, "fixture: cut")
    DUI:Set("Tooltip", "cardCut", false)
    stub.RunTimers()
    W.update(tip)
    stub.RunTimers()
    T.truthy(tip:IsShown(), "fixture: never hidden")
    T.eq(DUI.Style.GetCut(p), 0, "fixture: Daylight UI's cut off")
    T.falsy(p.shell.cutEdge and p.shell.cutEdge.outline:IsShown(), "no cut line")
    bordered(ns, p.shell, "square")
    DUI:Set("Tooltip", "scale", 1.6)
    stub.RunTimers()
    W.update(tip)
    stub.RunTimers()
    bordered(ns, p.shell, "at 1.6")
    noErrors()
end)

T.test("tooltips review 1 (4): a frame-only card refilled with regular lines, never hidden, is laid out as one filled with them at once", function()
    local DUI, ns, TT = W.load()
    local function refill()
        secretCard()
        local tip = hover({ "Jaina", "Level 60 Mage" })
        T.truthy(tip:IsShown(), "fixture: shown throughout")
        return TT.RichPanel.Get(tip)
    end
    on(ns)
    local whole = W.look(TT.RichPanel.Get(hover({ "Jaina", "Level 60 Mage" })))
    local p = refill()
    bordered(ns, p.shell, "refilled")
    p.body:SetAlpha(1)                              -- its words fade in as it is filled, which is not its layout
    sameLook(whole, W.look(p), "the refilled card")
    noErrors()
end)

-- == 7. No size read ==

T.test("tooltips review 1 (7): taking and giving back the border reads no size, a frame-only card's secret one included", function()
    local DUI, ns, TT = W.load()
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    local tip = secretCard()
    T.truthy(issecretvalue(tip:GetWidth()), "fixture: a secret size")
    local Wd = stub.Widget
    local reads, names = 0, { "GetWidth", "GetHeight", "GetSize", "GetRect", "GetBottom", "GetTop", "GetLeft", "GetRight" }
    local kept = {}
    for _, k in ipairs(names) do
        kept[k] = Wd[k]
        Wd[k] = function(...) reads = reads + 1; return kept[k](...) end
    end
    ns.mod.db.tooltips.enabled = true
    ns.Tooltips.Apply()
    local took = reads
    reads = 0
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    for _, k in ipairs(names) do Wd[k] = kept[k] end
    T.eq(took, 0, "taking it")
    T.eq(reads, 0, "giving it back")
    noErrors()
end)

-- == Injected faults ==

T.test("tooltips review 1: a lost check reached through cached tooltips and a visible refill gives every shell back", function()
    local DUI, ns, TT = W.load("simple")
    on(ns)
    local tip = hover()
    local box = TT.Tooltip.Shell(tip)
    T.truthy(ns.Tooltips.On(box), "fixture: dressed and cached")
    DUI.API.minor = 31
    hover({ "Jaina", "Level 60 Mage", "Dalaran" })
    T.truthy(tip:IsShown(), "fixture: refilled, never hidden")
    T.eq(ns.Tooltips.State(), "off", "the refill finds the check lost")
    T.eq(ns.Tooltips.Dressed(), 0)
    T.isnil(rawget(box.opts, "onPaint"))
    noErrors()
end)

T.test("tooltips review 1: a failure while dressing leaves no shell half done, and the next Apply finishes it", function()
    local DUI, ns, TT = W.load()
    local tip = hover()
    local s = TT.RichPanel.Get(tip).shell
    local S = DUI.Style
    local paint, create = S.PaintShellColors, _G.CreateFrame
    local failPaint, failFrame = true, true
    S.PaintShellColors = function(...)
        if failPaint then failPaint = false; error("injected") end
        return paint(...)
    end
    _G.CreateFrame = function(...)
        if failFrame then failFrame = false; error("injected") end
        return create(...)
    end
    on(ns)
    S.PaintShellColors, _G.CreateFrame = paint, create
    stub.errors = {}
    local e = W.edge(s)
    T.truthy(e.matches(warrior(ns), 1) or e.alpha > 0, "a border shows: Daylight UI's or the window's")
    ns.Tooltips.Apply()
    bordered(ns, s, "after the next Apply")
    noErrors()
end)

T.test("tooltips review 1: a give-back that fails is tried again at the next Apply", function()
    local DUI, ns, TT = W.load()
    local tip = hover()
    local s = TT.RichPanel.Get(tip).shell
    local was = W.colors(s)
    on(ns)
    local S = DUI.Style
    local paint, layout = S.PaintShellColors, S.LayoutShell
    S.PaintShellColors = function() error("injected") end
    S.LayoutShell = function() error("injected") end
    off(ns)
    S.PaintShellColors, S.LayoutShell = paint, layout
    stub.errors = {}
    T.falsy(ns.Tooltips.On(s), "off")
    ns.Tooltips.Apply()
    T.deq(W.colors(s), was, "Daylight UI's colors back at the next Apply")
    noErrors()
end)

T.test("tooltips review 1: a hook refused or unhooked by another hand is made again at the next Apply", function()
    local DUI, ns, TT = W.load()
    local spy = hookSpy(ns)
    local hook = ns.me.Hook
    local refused = false
    ns.me.Hook = function(tbl, name, ...)
        if name == "For" and not refused then refused = true; return false end
        return hook(tbl, name, ...)
    end
    on(ns)
    ns.me.Hook = hook
    T.eq(spy.live(), 10, "fixture: the card's hook refused")
    ns.Tooltips.Apply()
    T.eq(spy.live(), 11, "made again")
    ns.me.Unhook(spy.made[1])
    T.eq(spy.live(), 10, "fixture: one unhooked by another hand")
    ns.Tooltips.Apply()
    T.eq(spy.live(), 11, "made again")
    T.eq(ns.Tooltips.Hooks(), 11, "the module's ten and the cut's")
    -- A card made after the start is dressed through the hook made again.
    local item = CreateFrame("GameTooltip", "ItemRefProbeTooltip", UIParent)
    TT.RichPanel.For(item)
    local s = TT.RichPanel.Get(item).shell
    T.truthy(ns.Tooltips.On(s), "a new card dressed")
    spy.stop()
    noErrors()
end)

T.test("tooltips review 1: an unhook that fails is tried again, and a restart never doubles a hook", function()
    local DUI, ns = W.load()
    local spy = hookSpy(ns)
    on(ns)
    T.eq(spy.live(), 11, "fixture")
    local unhook = ns.me.Unhook
    local failed = false
    ns.me.Unhook = function(h)
        if not failed then failed = true; error("injected") end
        return unhook(h)
    end
    off(ns)
    T.eq(spy.live(), 1, "fixture: one unhook failed")
    T.eq(ns.Tooltips.Hooks(), 1, "kept to try again")
    ns.Tooltips.Apply()
    T.eq(spy.live(), 0, "tried again while off")
    T.eq(ns.Tooltips.Hooks(), 0)
    failed = false
    on(ns)
    off(ns)
    T.eq(spy.live(), 1, "fixture: one failed again")
    on(ns)
    T.eq(spy.live(), 11, "the restart keeps the live one and adds none twice")
    ns.me.Unhook = unhook
    spy.stop()
    stub.errors = {}
    noErrors()
end)

T.test("tooltips review 1: a tooltip forbidden after Daylight UI skinned it is not dressed", function()
    local DUI, ns, TT = W.load("simple")
    local shop = ShoppingTooltip2
    local box = TT.Tooltip.Shell(shop)
    T.truthy(box, "fixture: skinned")
    shop.__forbidden = true
    on(ns)
    T.falsy(ns.Tooltips.On(box), "not dressed")
    T.isnil(rawget(box.opts, "onPaint"))
    T.truthy(ns.Tooltips.On(TT.Tooltip.Shell(ShoppingTooltip1)), "fixture: its neighbor dressed")
    noErrors()
end)

-- == Coverage ==

T.test("tooltips review 1: with PrettyTooltip drawing, nothing is hooked and the border is off", function()
    local DUI, ns = W.load(nil, { before = function() stub.loadedAddOns.PrettyTooltip = true end })
    local spy = hookSpy(ns)
    on(ns)
    T.eq(ns.Tooltips.State(), "off")
    T.eq(ns.Tooltips.Hooks(), 0)
    T.eq(spy.live(), 0, "no hook")
    spy.stop()
    noErrors()
end)

-- The first dress of each shell: listing its pieces and setting its onPaint, then Daylight UI's
-- paint, which makes and lays out the thin border's pieces. The start also classifies every shell
-- Daylight UI has made (Daylight.Tooltips.EachShell), once. Measured 2026-12-21 (thin border): the
-- start 38300, the first card 6900, the pill 6700. Measured 2026-12-23: the start 43300, the first card 11400, the pill 7800. The
-- border has rows covered in part, and it is laid again when Daylight UI scales the card after its first layout.
-- Measured 2026-12-26: the first card 13300, with angled lines drawn as textures and colors that may be hidden ones.
-- Measured 2026-12-28: the first card 21600, with the comic card (TipLook.lua). The start 47228 and the first card 22285, with a card's
-- header heard and its level in the unit frame's colors.
-- Measured 2026-12-29: the first card 23178, with the title and tag in the letters that read on their color (Style.Letters).
-- Measured 2026-12-30: the first card 23674, with its title's dark letters drawn twice, the start 38523 on Forever and 39562 on retail, where Daylight UI has more shells, with the module read once
-- for them all. The first card 24006 with a plain tooltip's name in comic letters (TipTitle.lua), which asks whether the tooltip is a plain one,
-- and the start 39216 and 40583, with two hooks more.
-- The first card 24261 with the level tag that keeps its heavy letters (Render.lua) as well.
-- The first card 24845 now that each line piece keeps the place it hangs from, so a frame that grows leaves it alone (Render.lua, inkQuad).
-- The first card 25602 with the rank tag of a protected name (TipLook.lua), 2026-12-31.
-- Measured 2026-12-31: the start 40913 on retail, in version 13 with the plain tooltip's words and the corner X.
local FIRST_BUDGET, START_BUDGET = 26100, 41700

T.test("tooltips review 1: the first dressing of a Rich card and the pill costs PenUltimate UI at most " .. FIRST_BUDGET
    .. ", the start " .. START_BUDGET, function()
    local DUI, ns, TT = W.load()
    DUI:Set("Tooltip", "pill", "combat")
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    ns.mod.db.tooltips.enabled = true
    local _, start = W.cost(function() ns.Tooltips.Apply() end)
    -- Windows.Apply queues window passes on timers, and their work varies from run to run with
    -- pairs() order. They run first, so each count below is the dressing alone.
    stub.RunTimers()
    local _, card = W.cost(function() hover() end)
    stub.units.mouseover = { name = "Ridgeback Boar", isPlayer = false, reaction = 2, health = 31, maxHealth = 100, level = 23 }
    stub.EnterCombat()
    GameTooltip:Hide()
    local _, pill = W.cost(function() hover({ "Ridgeback Boar", "Level 23 Beast" }) end)
    stub.LeaveCombat()
    print(("      first dressing: the start %d, the first Rich card %d, the first pill %d"):format(start, card, pill))
    T.truthy(ns.Tooltips.On(TT.RichPanel.Get(GameTooltip).shell), "fixture: the card dressed")
    T.truthy(ns.Tooltips.On(_G.DaylightUITooltipPill.shell), "fixture: the pill dressed")
    T.truthy(start <= START_BUDGET, "the start " .. start)
    T.truthy(card <= FIRST_BUDGET, "the first card " .. card)
    T.truthy(pill <= FIRST_BUDGET, "the first pill " .. pill)
    noErrors()
end)

-- A commit of the page's opacity with every shell kind dressed (the box, its tab, the compare
-- boxes, the card, the pill), against the same commit with the border off: what the dressed
-- shells add (Daylight UI paints each shell's colors again, PenUltimate UI clears its border pieces and
-- recolors the thin border's). The page's own redraw is the drag sweep's (tests/helpers/lag_drag.lua).
-- Measured 2026-12-19 (thin border): 7 shells add about 8900.
-- Measured 2026-12-26: 12900, each color read through Style.Channels, which takes a hidden one.
local COMMIT_BUDGET = 15000

T.test("tooltips review 1: an opacity commit with every shell kind dressed adds at most " .. COMMIT_BUDGET, function()
    local DUI, ns, TT = W.load()
    DUI:Set("Tooltip", "pill", "combat")
    on(ns)
    hover()
    stub.units.mouseover = { name = "Ridgeback Boar", isPlayer = false, reaction = 2, health = 31, maxHealth = 100, level = 23 }
    stub.EnterCombat()
    GameTooltip:Hide()
    hover({ "Ridgeback Boar", "Level 23 Beast" })
    stub.LeaveCombat()
    local dressed = ns.Tooltips.Dressed()
    T.truthy(dressed >= 6, "fixture: six shells dressed: " .. dressed)
    local function commit(v)
        local _, ours = W.cost(function()
            ns.Daylight.SetOwn("tooltips.borderAlpha", v / 100)
            stub.RunTimers()
        end)
        return ours
    end
    commit(50)
    local dressedCost = commit(40)
    T.truthy(W.edge(TT.RichPanel.Get(GameTooltip).shell).matches(warrior(ns), 0.40), "repainted at 40%")
    off(ns)
    commit(60)
    local bare = commit(70)
    print(("      opacity commit: %d shells dressed %d, none %d, added %d"):format(dressed, dressedCost, bare,
        dressedCost - bare))
    T.truthy(dressedCost - bare <= COMMIT_BUDGET, "added " .. (dressedCost - bare))
    noErrors()
end)
