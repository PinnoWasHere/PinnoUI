local stub = require("stub")
local W = require("tooltip_world")
local A = require("angled")
require("former_look").Use()

-- The tooltips' border (PenUltimateUI/Tooltips/Tooltips.lua, D13; docs/tasks/p3-tooltips.yaml) on Daylight UI's
-- real Tooltip module in a fake game: the shared window border, thin, in its color and opacity, on
-- every look and shell, and every one of Daylight UI's pieces stays where Daylight UI lays it; the
-- switch, the windows' switch and a lost version check give it back; the schema mark; a fight's
-- secret-sized cards; the cost of a show; PenUltimate UI's own tooltips. Review 1's findings
-- (docs/tasks/p3-tooltips-review1.md) are in test_tooltips_review1.lua; the region-by-region
-- comparison of the thin border against native is in test_tooltips_thin.lua.

local Unit, Spell = 2, 1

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

local function hover(lines, unit)
    stub.units.mouseover = stub.units.mouseover or { name = "Jaina", class = "MAGE", isPlayer = true }
    local tip = W.fill(Unit, lines or { "Jaina", "Level 60 Mage" }, function(t) t.__unit = unit or "mouseover" end)
    W.update(tip)
    stub.RunTimers()
    return tip
end

local function spell()
    local tip = W.fill(Spell, { "Fireball", "Instant", "Hurls a fiery ball." })
    W.update(tip)
    stub.RunTimers()
    return tip
end

local function warrior(ns) return ns.Style.MaterialPair("class", "WARRIOR")[1] end

local E = W.edge
local look = W.look

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

local function sameLook(a, b, what)
    for k, v in pairs(a) do T.eq(b[k], v, what .. ": " .. k) end
    for k in pairs(b) do T.truthy(a[k] ~= nil, what .. ": " .. k .. " is new") end
end

-- The window border on shell s: PenUltimate UI's ring in color c at alpha a, Daylight UI's outline and
-- band clear.
local function bordered(s, c, a, what)
    local e = E(s)
    T.truthy(e.n > 0, (what or "") .. ": outline pieces shown")
    T.eq(e.ring, e.n, (what or "") .. ": only PenUltimate UI's ring draws")
    sameColor(e.color, c, (what or "") .. ": the border color")
    near(e.alpha, a, (what or "") .. ": every outline piece at the border's opacity", 1e-6)
    T.truthy(e.uniform, (what or "") .. ": every outline piece in one color")
    T.eq(e.band, 0, (what or "") .. ": the heavy band clear")
end

-- == The switch, the windows ==

T.test("tooltips: off, they are Daylight UI's own; their border settings are the windows' border tokens", function()
    local DUI, ns = W.load()
    local d = ns.DEFAULTS.tooltips
    T.eq(d.enabled, true, "on for a new player")
    local w = ns.DEFAULTS.windows
    T.eq(d.borderSource, "class")
    T.eq(d.borderAlpha, w.borderAlpha)
    T.near(d.borderAlpha, 1, 1e-9)
    sameColor(d.borderColor, w.borderColor, "custom color")
    local tip = hover()
    T.eq(ns.Tooltips.State(), "off")
    local s = DUI.Style.GetShell(stub.tooltip.RichPanel.Get(tip))
    T.falsy(ns.Tooltips.On(s), "nothing dressed")
    T.isnil(rawget(s.opts, "onPaint"), "Daylight UI's shell untouched")
    T.truthy(E(s).alpha > 0, "Daylight UI's border shows")
    noErrors()
end)

T.test("tooltips: with PenUltimate UI's windows off the tooltips keep Daylight UI's border", function()
    local DUI, ns = W.load()
    on(ns, false)
    T.eq(ns.Tooltips.State(), "off")
    local tip = hover()
    local s = stub.tooltip.RichPanel.Get(tip).shell
    T.falsy(ns.Tooltips.On(s))
    T.eq(ns.Tooltips.Hooks(), 0, "no hook")
    noErrors()
end)

-- == Rich ==

T.test("tooltips: a Rich card takes the window border; every one of Daylight UI's pieces stays where it lays it", function()
    local DUI, ns, TT = W.load()
    local tip = hover()
    local p = TT.RichPanel.Get(tip)
    local s = p.shell
    T.truthy(p:IsShown(), "fixture: the Rich card")
    T.truthy(E(s).band > 0, "fixture: the heavy band")
    local before, beforeTip = look(p), look(tip, { [p] = true })
    on(ns)
    T.eq(ns.Tooltips.State(), "on")
    T.truthy(ns.Tooltips.On(s))
    bordered(s, warrior(ns), 1)
    sameLook(before, look(p), "the card: its shell's pieces, background, shadow, light, text")
    sameLook(beforeTip, look(tip, { [p] = true }), "the game's tooltip")
    -- A card laid out while on is laid out as it is off.
    off(ns)
    spell()
    local native = look(p)
    on(ns)
    spell()
    sameLook(native, look(p), "a spell's card laid out while on")
    bordered(s, warrior(ns), 1, "the spell's card")
    noErrors()
end)

T.test("tooltips: the card's cut corner is Daylight UI's, its line PenUltimate UI's ring", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local tip = hover()
    local p = TT.RichPanel.Get(tip)
    local s = p.shell
    T.truthy(DUI.Style.GetCut(p) > 0, "fixture: Daylight UI's cut on")
    T.eq(select(4, s.cutEdge.outline:GetVertexColor()), 0, "Daylight UI's line along the cut clear")
    T.eq(select(4, s.cutEdge.band:GetVertexColor()), 0, "its band line clear")
    local line = W.own(s).line
    T.truthy(line:IsShown(), "PenUltimate UI's line along the cut")
    local r, g, b, a = line:GetVertexColor()
    sameColor({ r, g, b }, warrior(ns), "in the border color")
    near(a, 1, "at its opacity")
    near(A.Read(line).thick, ns.DEFAULTS.tooltips.borderSize * ns.Geometry.Px(s, 1), "as thick as the border, at the card's own scale")
    noErrors()
end)

T.test("tooltips: a show lays out no more than Daylight UI does alone", function()
    local DUI, ns, TT = W.load()
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    local function layouts()
        local n, layout = 0, DUI.Style.LayoutShell
        DUI.Style.LayoutShell = function(...) n = n + 1; return layout(...) end
        for _ = 1, 5 do
            GameTooltip:Hide()
            hover({ "Jaina", "Level 60 Mage", "Dalaran" })
            spell()
        end
        DUI.Style.LayoutShell = layout
        return n
    end
    hover()
    layouts()
    local alone = layouts()
    on(ns)
    layouts()
    -- Not equal: PenUltimate UI sends a spell's cast/cost/range/cooldown row through Daylight UI's own
    -- Panel.Tags instead of Panel.Tiles (owner, 2026-12-29, drawing B), and Tags never calls
    -- Style.LayoutShell (its tag shells are slanted once, at creation, not relaid every show).
    -- The count can only drop from this, never rise, so the bound stays "no more".
    local with = layouts()
    T.truthy(with <= alone, "Daylight UI's own layouts, no more: " .. with .. " vs " .. alone)
    bordered(TT.RichPanel.Get(GameTooltip).shell, warrior(ns), 1)
    noErrors()
end)

-- == Simple and Very simple ==

T.test("tooltips: Simple's box takes the window border's color; its corners, background and shadow stay", function()
    local DUI, ns, TT = W.load("simple")
    local tip = hover()
    local s = TT.Tooltip.Shell(tip)
    T.truthy(s:IsShown(), "fixture: the Simple box")
    local corner = s.shadow.TOPLEFT:GetTexture()
    T.truthy(tostring(corner):find("round", 1, true), "fixture: the rounded shadow " .. tostring(corner))
    T.truthy(s.border.TOPLEFT:IsShown(), "fixture: a rounded corner")
    local before = look(tip)
    on(ns)
    bordered(s, warrior(ns), 1)
    sameLook(before, look(tip), "the tooltip: corners, background inset, shadow, lines")
    T.eq(s.shadow.TOPLEFT:GetTexture(), corner, "the rounded shadow")
    noErrors()
end)

T.test("tooltips: Very simple keeps its thin frame, its top light out of sight", function()
    local DUI, ns, TT = W.load("verysimple")
    stub.units.mouseover = { name = "Jaina", class = "MAGE", isPlayer = true }
    local tip = hover()
    local s = TT.Tooltip.Shell(tip)
    T.truthy(s.tipLight and s.tipLight:IsShown(), "fixture: Very simple's light")
    local before = look(tip)
    on(ns)
    bordered(s, warrior(ns), 1)
    T.falsy(s.tipLight:IsVisible(), "the light goes with the border")
    sameLook(before, look(tip), "the frame")
    tip:Hide()
    hover()
    T.falsy(s.tipLight:IsVisible(), "still out of sight")
    sameLook(before, look(tip), "on the next show")
    noErrors()
end)

T.test("tooltips: a compare tooltip's tab takes the border's color where Daylight UI tucks it", function()
    local DUI, ns, TT = W.load("simple")
    local shop = ShoppingTooltip1
    local tab = TT.Tooltip.HeaderShell(shop)
    T.truthy(tab, "fixture: the Equipped tab's shell")
    local before = look(shop)
    on(ns)
    T.truthy(ns.Tooltips.On(tab), "dressed")
    bordered(tab, warrior(ns), 1, "the tab")
    bordered(TT.Tooltip.Shell(shop), warrior(ns), 1, "the compare tooltip's box")
    sameLook(before, look(shop), "the tab's 3 px underlap and every other piece")
    noErrors()
end)

T.test("tooltips: a look switched while on keeps the border on each look", function()
    local DUI, ns, TT = W.load("simple")
    on(ns)
    local tip = hover()
    local box = TT.Tooltip.Shell(tip)
    bordered(box, warrior(ns), 1, "Simple")
    DUI:Set("Tooltip", "style", "rich")
    stub.RunTimers()
    tip:Hide()
    tip = hover()
    local card = TT.RichPanel.Get(tip)
    T.truthy(card:IsShown(), "fixture: the card")
    bordered(card.shell, warrior(ns), 1, "Rich")
    DUI:Set("Tooltip", "style", "verysimple")
    stub.RunTimers()
    tip:Hide()
    hover()
    bordered(box, warrior(ns), 1, "Very simple")
    noErrors()
end)

T.test("tooltips: a Simple tooltip's fading ghost wears the border as it goes", function()
    local DUI, ns, TT = W.load("simple")
    on(ns)
    local tip = GameTooltip
    stub.Advance(1)
    hover()
    -- Where the client would have laid the tooltip and its lines out: the ghost copies them.
    local function at(f, l, t, w, h)
        function f:GetLeft() return l end
        function f:GetTop() return t end
        function f:GetWidth() return w end
        function f:GetHeight() return h end
        function f:GetRect() return l, t - h, w, h end
    end
    at(tip, 400, 300, 160, 60)
    at(GameTooltipTextLeft1, 410, 290, 80, 14)
    at(GameTooltipTextLeft2, 410, 270, 60, 12)
    stub.Advance(0.02)
    W.update(tip)
    local driver = DUI.Motion.Driver()
    if driver then stub.RunOnUpdate(driver, DUI.Motion.NORMAL * 2) end
    tip:Hide()
    local g = TT.TipGhost.Of(tip)
    T.truthy(g and g:IsShown(), "fixture: the ghost fades")
    bordered(g.shell, warrior(ns), 1, "its box")
    off(ns)
    T.falsy(ns.Tooltips.On(g.shell))
    T.truthy(E(g.shell).alpha > 0 and not E(g.shell).matches(warrior(ns), 1), "given back")
    noErrors()
end)

-- == Glow ==

T.test("tooltips: the Neon glow keeps its halos and its core line", function()
    local DUI, ns, TT = W.load()
    DUI:Set("general", "glow", "neon")
    DUI:Set("general", "glowCore", 1)
    stub.RunTimers()
    local tip = hover()
    local s = TT.RichPanel.Get(tip).shell
    local function glow()
        local g, n = s.glow, { wide = 0, tight = 0, core = 0 }
        for key in pairs(n) do
            for _, t in pairs(g and g[key] or {}) do
                if type(t) == "table" and t.IsShown and t:IsShown() then n[key] = n[key] + 1 end
            end
        end
        return n
    end
    local before = glow()
    T.truthy(before.core > 0 and before.wide > 0, "fixture: Neon's halo and core line")
    on(ns)
    T.truthy(ns.Tooltips.On(s))
    T.deq(glow(), before, "halos and core line")
    noErrors()
end)

-- == Fights ==

T.test("tooltips: a fight's frame-only card and its secret size take the border", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local tip = W.fill(4, { "Ox Bones", "Quest item" }, function()
        GameTooltipTextLeft1:SetText(stub.Secret("Ox Bones"))
    end)
    W.update(tip)
    stub.RunTimers()
    local p = TT.RichPanel.Get(tip)
    T.truthy(p.chrome, "fixture: the frame only")
    T.truthy(issecretvalue(tip:GetWidth()), "fixture: its size is secret")
    bordered(p.shell, warrior(ns), 1)
    noErrors()
end)

T.test("tooltips: the fight pill takes the border's color, its cut Daylight UI's", function()
    local DUI, ns, TT = W.load()
    DUI:Set("Tooltip", "pill", "combat")
    on(ns)
    stub.units.mouseover = { name = "Ridgeback Boar", isPlayer = false, reaction = 2, health = 31, maxHealth = 100, level = 23 }
    stub.EnterCombat()
    hover({ "Ridgeback Boar", "Level 23 Beast" })
    local pill = _G.DaylightUITooltipPill
    T.truthy(pill and pill:IsShown(), "fixture: the pill")
    bordered(pill.shell, warrior(ns), 1)
    stub.LeaveCombat()
    noErrors()
end)

-- == Unreachable ==

T.test("tooltips: a forbidden tooltip stays native", function()
    local DUI, ns, TT = W.load("simple")
    local forbidden = CreateFrame("GameTooltip", "ForbiddenProbeTooltip", UIParent)
    forbidden.NineSlice = CreateFrame("Frame", nil, forbidden)
    forbidden.__forbidden = true
    TT.Tooltip.Skin(forbidden)
    on(ns)
    T.isnil(TT.Tooltip.Shell(forbidden), "Daylight UI skins none")
    local before = ns.Tooltips.Dressed()
    TT.Tooltip.Skin(forbidden)
    T.eq(ns.Tooltips.Dressed(), before, "nothing dressed")
    noErrors()
end)

-- == Give-back ==

T.test("tooltips: off gives every shell its own colors and onPaint back", function()
    local DUI, ns, TT = W.load("simple")
    local tip = hover()
    local box, tab = TT.Tooltip.Shell(tip), TT.Tooltip.HeaderShell(ShoppingTooltip1)
    local was, wasTab = W.colors(box), W.colors(tab)
    on(ns)
    T.truthy(E(box).matches(warrior(ns), 1))
    off(ns)
    T.eq(ns.Tooltips.State(), "off")
    T.eq(ns.Tooltips.Dressed(), 0)
    T.eq(ns.Tooltips.Hooks(), 0, "every hook taken off")
    T.isnil(rawget(box.opts, "onPaint"))
    T.isnil(rawget(tab.opts, "onPaint"))
    T.deq(W.colors(box), was, "Daylight UI's colors at once")
    T.deq(W.colors(tab), wasTab, "the tab's")
    tip:Hide()
    hover()
    T.deq(W.colors(box), was, "and on the next show")
    noErrors()
end)

T.test("tooltips: the windows off, or PenUltimate UI off, give the border back", function()
    local DUI, ns, TT = W.load()
    local tip = hover()
    local s = TT.RichPanel.Get(tip).shell
    local was = W.colors(s)
    on(ns)
    T.truthy(ns.Tooltips.On(s))
    ns.mod.db.windows.enabled = false
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    T.eq(ns.Tooltips.State(), "off")
    T.deq(W.colors(s), was, "windows off")
    on(ns)
    T.truthy(ns.Tooltips.On(s))
    ns.mod.db.enabled = false
    ns.Tooltips.Apply()
    T.eq(ns.Tooltips.State(), "off")
    T.deq(W.colors(s), was, "PenUltimate UI off")
    noErrors()
end)

T.test("tooltips: a version check lost while on gives the border back with no internal called", function()
    local DUI, ns, TT = W.load("simple")
    local tip = hover()
    local box = TT.Tooltip.Shell(tip)
    local was = W.colors(box)
    on(ns)
    T.truthy(ns.Tooltips.On(box))
    tip:Hide()
    DUI.API.minor = 31
    local calls = W.spyInternals(DUI)
    ns.Tooltips.Apply()
    calls.stop()
    T.eq(ns.Tooltips.State(), "off")
    T.eq(calls.n, 0, "no Daylight UI internal called: " .. calls.names())
    T.isnil(rawget(box.opts, "onPaint"))
    T.truthy(box.dirty, "marked for Daylight UI's next layout")
    hover()
    T.deq(W.colors(box), was, "Daylight UI lays it out at its next show")
    -- While on, the next hook call finds the check lost and stops.
    DUI.API.minor = 32
    on(ns)
    T.truthy(ns.Tooltips.On(box))
    GameTooltip:Hide()
    DUI.API.minor = 31
    hover()
    T.eq(ns.Tooltips.State(), "off", "a hook call stops")
    GameTooltip:Hide()
    hover()
    T.deq(W.colors(box), was)
    noErrors()
end)

T.test("tooltips: an API PenUltimate UI is not written on dresses nothing", function()
    local DUI, ns, TT = W.load()
    DUI.API.minor = 31
    on(ns)
    T.eq(ns.Tooltips.State(), "off")
    local tip = hover()
    local s = TT.RichPanel.Get(tip).shell
    T.falsy(ns.Tooltips.On(s))
    T.isnil(rawget(s.opts, "onPaint"))
    noErrors()
end)

-- == Settings ==

T.test("tooltips: their border color, opacity and size are the player's; Daylight UI's pieces stay", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local tip = hover()
    local s = TT.RichPanel.Get(tip).shell
    local before = look(s)
    local laid = s.geo.T / DUI.Style.BorderPx(stub.tooltip.RichPanel.Get(tip))
    local unit = ns.Geometry.Px(s, 1)
    T.truthy(math.abs(unit - laid) > 0.01, "fixture: the card's scale is set after its layout (Rich/Panel.lua 1191)")
    near(W.own(s).W, ns.Former.STORES.chat["window.border.size"] * unit, "the ring as thick as the chat's border, in px of the card's own scale")
    local t = ns.mod.db.tooltips
    t.borderSource, t.borderColor, t.borderAlpha, t.borderSize = "custom", { 0.2, 0.4, 0.6 }, 0.5, 3
    ns.Tooltips.Apply()
    bordered(s, { 0.2, 0.4, 0.6 }, 0.5, "custom at 50%")
    near(W.own(s).W, 3 * unit, "the ring 3 px")
    near(select(5, W.own(s).ring.TOP:GetPoint(2)), -2 * unit, "its top edge fills 2 rows")
    near(W.own(s).share["TOP.outer"], 0.5, "and half of the row on either side")
    near(W.own(s).share["TOP.inner"], 0.5, "both sides")
    near(s.geo.T / DUI.Style.BorderPx(stub.tooltip.RichPanel.Get(tip)), laid, "fixture: Daylight UI's unit unchanged")
    sameLook(before, look(s), "the size setting moves none of Daylight UI's pieces")
    t.borderAlpha = 0
    ns.Tooltips.Apply()
    T.eq(E(s).alpha, 0, "opacity 0 draws no border")
    noErrors()
end)

T.test("tooltips: the settings page has the switch and no look of its own; opening it writes nothing", function()
    local DUI, ns = W.load()
    local listed = false
    for _, id in ipairs(ns.Workspace.Listed()) do listed = listed or id == "tooltips" end
    T.truthy(listed, "a Tooltips page")
    T.isnil(ns.WorkspaceSpine.UNBUILT.tooltips, "no longer an unbuilt destination")
    T.eq(ns.WorkspaceSpine.GroupId("tooltips"), "info", "under Info & Chat")
    local stored = {}
    for k, v in pairs(ns.mod.db.tooltips) do stored[k] = v end
    local byLabel = W.page(ns)
    T.truthy(byLabel["PenUltimate UI tooltip border"], "the switch")
    for label in pairs(byLabel) do T.falsy(label:find("^Border") or label:find("^Background"), label .. " is Global appearance's (D42)") end
    for k, v in pairs(stored) do T.eq(ns.mod.db.tooltips[k], v, "unchanged: " .. k) end
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    byLabel["PenUltimate UI tooltip border"].o.set(true)
    stub.RunTimers()
    T.eq(ns.mod.db.tooltips.enabled, true)
    T.eq(ns.Tooltips.State(), "on", "the switch takes")
    ns.Links.SetGlobal("panel.borderOpacity", 0.40)
    ns.Links.Changed("panel.borderOpacity")
    stub.RunTimers()
    near(ns.Tooltips.Border().alpha, 0.40, "Global appearance's border opacity repaints")
    ns.Links.SetGlobal("panel.borderSize", 3)
    ns.Links.Changed("panel.borderSize")
    stub.RunTimers()
    T.eq(ns.Tooltips.Border().size, 3, "and its thickness")
    T.eq(ns.mod.db.tooltips.schema, ns.Tooltips.SCHEMA, "marked before the write")
    noErrors()
end)

T.test("tooltips: the settings page's Tooltip style picks Rich, Simple or Very simple, and the next tooltip wears it", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local style = W.page(ns)["Tooltip style"]
    T.truthy(style, "the row")
    local function wears(value)
        style.o.set(value)
        stub.RunTimers()
        T.eq(DUI:Get("Tooltip", "style"), value, "saved")
        T.eq(style.o.get(), value, "the row reads it")
        GameTooltip:Hide()
        local tip = hover()
        local card, box = TT.RichPanel.Get(tip), TT.Tooltip.Shell(tip)
        T.eq(card ~= nil and card:IsShown(), value == "rich", value .. ": the card")
        T.eq(box:IsShown(), value ~= "rich", value .. ": the plain box")
        T.eq(box.tipLight ~= nil and box.tipLight:IsShown(), value == "verysimple", value .. ": Very simple's thin frame")
    end
    for _, value in ipairs({ "simple", "verysimple", "rich" }) do wears(value) end
    noErrors()
end)

-- == Schema ==

T.test("tooltips: the schema mark; an existing profile, windows on, stays off", function()
    local DUI, ns = W.load()
    local t = ns.mod.db.tooltips
    ns.mod.db.windows.enabled = true
    rawset(t, "schema", nil)
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    T.eq(rawget(t, "schema"), ns.Tooltips.SCHEMA, "the profile in use marked")
    T.eq(ns.Tooltips.State(), "off", "nothing changes on the player by itself")
    T.eq(t.enabled, false)
    -- A profile Daylight UI builds: an import with PenUltimate UI settings, and a fresh one.
    local imported = { modules = { PenUltimateUI = { windows = { enabled = true }, tooltips = { borderAlpha = 0.5 } } } }
    ns.Tooltips.Upgrade(imported)
    T.eq(imported.modules.PenUltimateUI.tooltips.schema, ns.Tooltips.SCHEMA)
    T.isnil(imported.modules.PenUltimateUI.tooltips.enabled, "its switch follows the default, off")
    local fresh = { modules = {} }
    ns.Tooltips.Upgrade(fresh)
    T.isnil(fresh.modules.PenUltimateUI, "a fresh profile fills from the defaults")
    T.truthy(ns.Tooltips.Upgrading, "registered on the checked version")
    noErrors()
end)

-- == Cost ==

-- PenUltimate UI's own Lua per tooltip show: the hooks' early returns and the thin border after each of
-- Daylight UI's paints. Measured 2026-12-19 (thin border): Rich 791, Simple 734, Very simple 193.
-- Rich 2477 with the comic card (TipLook.lua), 2026-12-28; 2769 with its level in the unit frame's colors; 3526 with a spell's
-- cast/cost/range/cooldown as leaning tags of their own, 2026-12-29; 3833 with a title's dark letters drawn twice, 2026-12-30.
-- With a plain tooltip's name in comic letters over its line (TipTitle.lua), 2026-12-30: Simple 2885, Very simple 2134, and Rich 4257, which
-- asks once a show whether the tooltip is a plain one. Rich 4425 from 4382 as it asks whether its name is protected, 2026-12-30.
-- Rich 4515 with a unit's one rank (Style.RankOf) and the words in the accent, 2026-12-31.
-- The fake client's widget calls are counted apart; in the game they are C.
local SHOW_BUDGET = { rich = 4610, simple = 3000, verysimple = 2300 }

for style, SHOW_BUDGET in pairs(SHOW_BUDGET) do
    T.test("tooltips: a show costs PenUltimate UI at most " .. SHOW_BUDGET .. " Lua instructions (" .. style .. ")", function()
        local DUI, ns = W.load(style)
        ns.mod.db.windows.enabled = true
        ns.Windows.Apply()
        local N = 10
        local function cycle()
            for _ = 1, N do
                hover({ "Jaina", "Level 60 Mage" })
                GameTooltip:Hide()
                spell()
                GameTooltip:Hide()
            end
            stub.RunTimers()
        end
        cycle()
        local base, baseOurs = W.cost(cycle)
        on(ns)
        cycle()
        local all, ours = W.cost(cycle)
        local per, perAll = (ours - baseOurs) / (2 * N), (all - base) / (2 * N)
        print(("      %s: PenUltimate UI per show %.0f; everything off %d, on %d, per show %.0f"):format(style, per, base,
            all, perAll))
        T.truthy(per <= SHOW_BUDGET, "PenUltimate UI per show " .. per)
        noErrors()
    end)
end

-- == PenUltimate UI's own tooltips ==

T.test("tooltips: PenUltimate UI's unit frames show their tooltip in the border", function()
    local DUI, ns, TT = W.load(nil, { before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 1, powerToken = "RAGE", level = 60,
            guid = "Player-1-0000TEST" }, target = { name = "Ridgeback Boar", isPlayer = false, reaction = 2,
            health = 31, maxHealth = 100, pct = 31, level = 23, guid = "Creature-0-1-1-1-1-0000BOAR" } })
    end })
    on(ns)
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    stub.RunTimers()
    local f = ns.Player.Target.Frame()
    T.truthy(f and f.frame, "fixture: PenUltimate UI's target frame")
    local button = f.frame
    local enter = button:GetScript("OnEnter")
    T.truthy(enter, "fixture: its tooltip on hover")
    enter(button)
    W.update()
    stub.RunTimers()
    T.truthy(GameTooltip:IsShown(), "the game's tooltip")
    T.eq(GameTooltip:GetOwner(), button)
    local p = TT.RichPanel.Get(GameTooltip)
    T.truthy(p and p:IsShown(), "Daylight UI's card for the unit")
    T.truthy(E(p.shell).matches(warrior(ns), 1), "in PenUltimate UI's border")
    noErrors()
end)

T.test("tooltips: PenUltimate UI's meter details show a spell's tooltip in the border", function()
    local MW = require("meter_world")
    local ns, fx = MW.load({ rows = MW.ROWS, tooltip = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        W.world()
    end })
    MW.withDetailsData(fx)
    W.ns = ns
    on(ns)
    ns.Meter.Apply()
    MW.windowLeft(ns, 900)
    MW.clickRow(ns, 2)
    stub.RunTimers()
    local win = ns.MeterDetails.Window()
    T.truthy(win and win.p.frame:IsShown(), "fixture: the details")
    local bar
    for i = 1, 8 do
        local r = ns.Panel.Row(win.table, i)
        if r and r.bar and r.bar.spellId == 585 then bar = r.bar end
    end
    T.truthy(bar, "fixture: a spell row")
    bar:GetScript("OnEnter")(bar)
    W.update()
    stub.RunTimers()
    T.truthy(GameTooltip:IsShown(), "the game's tooltip")
    T.eq(GameTooltip:GetOwner(), bar)
    local p = stub.tooltip.RichPanel.Get(GameTooltip)
    T.truthy(p and p:IsShown(), "Daylight UI's card for the spell")
    T.truthy(E(p.shell).matches(warrior(ns), 1), "in PenUltimate UI's border")
    bar:GetScript("OnLeave")(bar)
    T.falsy(GameTooltip:IsShown())
    noErrors()
end)
