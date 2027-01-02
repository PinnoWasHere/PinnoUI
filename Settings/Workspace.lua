-- The Dedicated Settings Workspace, drawn as the comic page (Study 091 A, header Z; WorkspacePage.lua, Style.SHEET):
-- PenUltimate UI's own settings window, opened from its Daylight UI plugin page. The head holds the logo, the search (WorkspaceSearch.lua) and the
-- profile in use; the Reference Spine is on the left (one accordion of destination groups, WorkspaceSpine.lua); the splash across the top
-- has the live preview with the page's name, its switch and, beside it, the preview's inputs; under it are the strip of sections and the
-- section's controls in cards (scrolling); the foot has the status line, the section's actions and Close.
-- Modules add themselves as data (Workspace.AddModule); the window is shared by all of them.
-- The window has its own size, local scale and place like every PenUltimate UI component.

local _, ns = ...
if not ns.ready then return end

local Panel, Construct, Render, Style, Layout, Geometry, Controls, Daylight, Spine =
    ns.Panel, ns.Construct, ns.Render, ns.Style, ns.Layout, ns.Geometry, ns.Controls, ns.Daylight, ns.WorkspaceSpine
local Media, Search, Reveal, Page, Sheet = ns.Media, ns.WorkspaceSearch, ns.WorkspaceReveal, ns.WorkspacePage, ns.Sheet

local Workspace = {}
ns.Workspace = Workspace

-- The window's saved settings: its size (px at scale 1) and the last open page.
Workspace.DEFAULTS = { w = 1289, h = 912, module = nil }
Workspace.KEY = "workspace"

-- The window's construction, framework-controlled and never saved (settings contract 6.4). Its sizes are Style.SHEET's. wheel: px at scale 1
-- a notch of the wheel scrolls, as in Daylight UI's options window (D13, docs/tasks/p3-settings-scale.yaml). The font is the General role,
-- so a General font pick reaches the window.
Workspace.FRAME = { wheel = 58, font = Style.TYPE.body.font }

-- The module's switch (px at scale 1): the least gap between it and the page's tags, and the width it is measured at.
Workspace.HEADER = { switch = 300, gap = 20 }

-- The least width the preview has (px at scale 1): the widest default preview whole, the XP bar with its bloom (455), and its inset.
Workspace.PREVIEW = 479

-- The room over and under the spine's rows (px at scale 1), and a search's results: the room round them and between two.
Workspace.SPINE = { top = 59, pad = 8 }
Workspace.FOUND = { pad = 10, gap = 13 }

-- Frame levels between the preview world and what lies over it, past any preview's own parts.
Workspace.WORLD_LIFT = 100

-- A module that is off (D15 Q4): its preview drawn at this opacity, with the off note under it.
Workspace.OFF = { alpha = 0.4 }

-- The grip (ledger 1.9ah item 6): px at scale 1 its hit area reaches past its art, up and to
-- the left, and seconds between hover checks while the pointer is over the window.
Workspace.GRIP_REACH = 10
Workspace.GRIP_CHECK = 0.1

-- The window's size limits (px at scale 1). The smallest window comes from its content
-- (Workspace.Required); MAX_W and MAX_H only bound a drag.
Workspace.MAX_W, Workspace.MAX_H = 2400, 1600

local modules, all = {}, {}
local order = {}       -- the list the window shows (before it is built, the list at the last registration)
local win              -- the built window, or nil
local tallest = {}     -- the spine's tallest accordion by scale, for order

local secret = rawget(_G, "issecretvalue") or function() return false end
local held = false     -- Workspace.HoldKeys: the spine's input held off (a Studio capture)
local writing = nil    -- a write of the window's own to a Daylight UI setting, while it runs

-- Whether module id is registered and its availability check passes now.
local function availableNow(id)
    local d = id ~= nil and modules[id]
    return d and (not d.available or d.available()) and true or false
end

-- The modules available now, in the spine's order (WorkspaceSpine.GROUPS): each whose
-- availability check passes (def.available). Reads only.
local function available()
    local listed = {}
    for _, id in ipairs(all) do
        if availableNow(id) then listed[#listed + 1] = id end
    end
    return Spine.Order(listed)
end

-- Makes list the one the window shows. True when it differs from the one before.
local function apply(list)
    local same = #list == #order
    for i = 1, #list do
        if list[i] ~= order[i] then same = false end
    end
    if same then return false end
    order = list
    tallest = {}
    return true
end

-- The place of module id in the window's list, or nil.
local function indexOf(id)
    if id == nil then return nil end
    for i, listed in ipairs(order) do
        if listed == id then return i end
    end
end

-- A module's pages: def = { id, label, subtitle (text, or a function giving it now),
-- enabled (optional: the path of its on/off switch), switch(parent) (optional: makes that
-- switch's control, drawn in the header), available() (optional: listed only while it holds;
-- only for a page not built or whose Daylight UI module is missing, never for a switch that is
-- off, D15 Q4), tabs = { { id, label, rows(page) -> grid rows, specimen(frame, wPx, hPx, s),
-- actions (optional) } } }. actions = { follow, reset } are the footer's Follow global and Reset
-- section on that section, each { run(), disabled(), reason(), desc } or nil: no button.
-- rows is called once per open window and kept, so each control keeps its slot.
function Workspace.AddModule(def)
    if not modules[def.id] then all[#all + 1] = def.id end
    modules[def.id] = def
    if not win then apply(available()) end
end

-- Whether module id draws live now: PenUltimate UI on and the module's own switch (def.enabled) on.
-- A module with no switch follows PenUltimate UI's alone. Reads only.
function Workspace.ModuleOn(id)
    local d = id ~= nil and modules[id]
    if not d then return false end
    return (ns.IsOn("enabled") and (not d.enabled or ns.IsOn(d.enabled))) and true or false
end

-- A module's header switch maker for path: off by default, saved as PenUltimate UI's own through
-- Daylight.SetOwn, which turns the live frames on or off (Options.lua OnSettingChanged). Daylight
-- UI's own switch for the piece goes with it (Daylight.SyncNativeSwitch), from this click alone.
-- A piece with no switch row of its own (the player's cast bar and swing timer, the target's
-- cast bar) is not this switch's to carry: its own "Show ..." control syncs its own native switch
-- (WorkspacePlayerTiming.lua), since this one's job is the module's own piece only. piece is the stand-in's name
-- (Daylight.Take) when it is not the path's own.
function Workspace.ModuleSwitch(path, label, desc, piece)
    local what = piece or path:match("^(.+)%.enabled$")
    return function(parent)
        local function on() return ns.IsOn(path) end
        local function set(v)
            v = v == true
            -- Order matters, same as WS.Switch: Daylight UI's switch first on a turn-on, since
            -- turning PenUltimate UI's own on tries the stand-in at once; last on a turn-off
            -- (WorkspaceSecondary.lua carries the full reasoning).
            if what and v then Daylight.SyncNativeSwitch(what, true) end
            Daylight.SetOwn(path, v)
            if what and not v then Daylight.SyncNativeSwitch(what, false) end
            Workspace.Refresh()
        end
        return Controls.Check(parent, { label = label, desc = desc, get = on, set = set,
            reset = { isDefault = function() return not on() end, run = function() set(false) end } })
    end
end

-- Whether instance key's settings cannot be stored now: Daylight UI's profile is not there, or
-- the store is secret. A module that is off still stores its settings (D15 Q4). Creates nothing.
function Workspace.CannotStore(key)
    local db = ns.mod and ns.mod.db
    if type(db) ~= "table" then return true end
    local _, locked = Layout.Peek(key)
    return locked == true
end

-- The ids of the modules available now. Reads only: the window's own list changes when it
-- opens or when a switch changes (Workspace.Relist).
function Workspace.Listed() return available() end

-- A registered module's label, or nil.
function Workspace.Label(id) return modules[id] and modules[id].label end

-- The labels of a registered module's tabs, in order.
function Workspace.TabLabels(id)
    local out = {}
    for i, t in ipairs(modules[id] and modules[id].tabs or {}) do out[i] = t.label end
    return out
end

-- Earlier builds saved the construction in the store; schema step 9 removes it (Layout.Migrate).
-- A width still at the old default (1248, before the preview column widened) follows the new
-- one from schema step 12; any other stored width is the player's and stays (D14).
Workspace.FOLLOW = { keys = { "w" }, filled = { w = 1248 }, since = { w = 12 },
    retired = { "spine", "title", "tabs", "specimen", "footer", "pad", "font" } }

local F = Workspace.FRAME

-- The window's settings as drawn: its saved size or the default, read without making or filling
-- a store. A secret or non-number value reads as the default.
local function store()
    local s = Layout.Peek(Workspace.KEY)
    local D = Workspace.DEFAULTS
    local function num(k)
        local v = s and rawget(s, k)
        if secret(v) or type(v) ~= "number" then return D[k] end
        return v
    end
    return { w = num("w"), h = num("h") }
end

-- The saved module id, or nil: none saved, not a string, or secret (never compared).
local function savedModule()
    local s = Layout.Peek(Workspace.KEY)
    local v = s and rawget(s, "module")
    if secret(v) or type(v) ~= "string" then return nil end
    return v
end

-- Saves key = v in the window's store, made when there is none. A secret store or a secret
-- value there is left as it is.
local function save(key, v)
    local s, locked = Layout.Peek(Workspace.KEY)
    if locked then return end
    local was = s and rawget(s, key)
    if secret(was) or was == v then return end
    s = Layout.Store(Workspace.KEY)
    if not s then return end
    Layout.Migrate(s, Workspace.FOLLOW)
    s[key] = v
end
Workspace.Save = save

local function px(n) return Layout.Px(n, win and Layout.Scale(win.p.frame) or 1) end

-- The strip height (px) that shows `count` rows in a specimen panel built from options o: the
-- panel's top (Construct.PanelTop plus o.lead), the rows with their gaps, the padding, and the
-- strip's own margin around the panel.
function Workspace.SpecimenNeed(o, count, s)
    local rh = o.rowHeight or Panel.ROW.height
    local gap = o.rowGap or Panel.ROW.gap
    local pad = o.pad or Construct.PANEL.pad
    local top = Construct.PanelTop(o.preset, o) + (o.lead or 0)
    return math.ceil(top + count * rh + math.max(0, count - 1) * gap + pad + Layout.Px(16, s))
end

local drawPreview

-- The inputs of tab's preview (WorkspacePreview: class, type, rank, states, note, instance, parts), its own or its module m's, or nil when
-- it has none.
local function inputsOf(tab, m) return tab and (tab.preview or m and m.preview) or nil end

local function previewOf() return win and inputsOf(win.pageTab, modules[order[win.module]]) end
Workspace.PreviewOf = previewOf

-- Why the module shown draws nothing live (D15 Q4): "master" while PenUltimate UI is off, "off" while
-- its own switch is, a needed module's own note (needs = { switch, note }) while that one is, what the module says of a switch of
-- Daylight UI's (off, a function that gives a note or nil), else nil.
local function offNote()
    local m = win and modules[order[win.module]]
    if not m then return nil end
    if not ns.IsOn("enabled") then return "master" end
    local switch = win.pageTab and win.pageTab.enabled or m.enabled
    if switch and not ns.IsOn(switch) then return "off" end
    if m.needs and not ns.IsOn(m.needs[1]) then return m.needs[2] end
    return m.off and m.off() or nil
end

-- The inputs as they are laid out for tab of module m: its own (inputsOf), else a note that says what the world shows. off, the note of a
-- module that is off, stands in its place.
local function columnInputs(tab, m, off)
    local o = inputsOf(tab, m) or { note = tab and tab.specimen and "native" or "none" }
    if not off then return o end
    local copy = {}
    for k, v in pairs(o) do copy[k] = v end
    copy.note = off
    return copy
end

-- Where everything stands in a W by H px window at local scale s with tab of module m open (Page.Places): the splash is as tall as the
-- preview (tab.specimenHeight) and its inputs ask, within the room there is. live (a grip drag step): they ask for what they last did.
local function placesFor(tab, m, W, H, s, off, live)
    local S = Style.SHEET.aside
    local lean = Layout.Px(S.lean, s)
    local asks = live and win.asks and win.asks.tab == tab and win.asks or {
        tab = tab,
        want = tab and tab.specimenHeight and tab.specimenHeight(s) or Layout.Px(ns.WorkspacePreview.COLUMN.world, s),
        aside = win.inputs:Need(Layout.Px(S.width, s) + lean, s, columnInputs(tab, m, off), F.font, lean) + Layout.Px(Style.SHEET.splash.rise, s),
    }
    win.asks = asks
    return Page.Places(W, H, s, asks)
end

-- The world's place in the column for places pl.
local function worldBox(pl)
    local b, w = pl.splash, pl.world
    return { col = win.column, x = w.x - b.x, y = w.y - b.y, w = w.w, h = w.h }
end

-- The preview's width and height (px) as last laid out.
function Workspace.WorldW() return win and win.pl and win.pl.world.w or px(Workspace.PREVIEW) end
function Workspace.WorldH() return win and win.specH end

-- == Preview fit (D15) ==
--
-- A preview wider or taller than the world less its inset is drawn smaller to fit it whole, as a
-- preview only (WorkspacePreview == Fit ==). The world takes the scale and the preview lays out
-- at s * f, so its edges stay on whole px. The live frames draw as set (D14).
--
-- Each preview has a world of its own, kept for the session in win.fits by its specimen function:
-- { frame, box (its place in the column, px), f (the scale last drawn), scale
-- (the frame's), over, at and drawn (WPv.FitBegin), room, ready (its scale has been measured on a
-- drawn frame), misread (how many measures were, this session), grew (the guess the last growth went by, while the
-- draws of one ask go on), full (the guess whose growth overflowed) and stood (the scale it came to rest at then) }.
-- win.specimen is the open tab's.

local NO_PREVIEW = "none"
local weak = { __mode = "k" }

-- Stands world frame f, with all in it, one level over the column's ground. The client may leave a
-- hidden frame's level behind when it raises the window on a click, so a world is stood again
-- each time it is laid out and with each raise.
local function standWorld(f)
    ns.Player.HoldLevel(f, win.column:GetFrameLevel() + 1)
end

local function newWorld()
    local f = CreateFrame("Frame", nil, win.p.frame)
    f.movesLevels = true
    standWorld(f)
    f:SetClipsChildren(true)
    return { frame = f, f = 1, scale = 1,
        over = setmetatable({}, weak), at = setmetatable({}, weak), drawn = {} }
end

local function worldOf(tab)
    local key = tab and tab.specimen or NO_PREVIEW
    local w = win.fits[key]
    if not w then
        w = newWorld()
        win.fits[key] = w
    end
    return w
end

-- Places world w in the column at w.box in whole px at its own scale.
local function placeWorld(w)
    local f, a = w.frame, w.box
    f:ClearAllPoints()
    Geometry.AtUnit(f, a.col, Geometry.Px(f, 1), a.x, a.y, a.w, a.h)
end

-- Gives world w scale f; a new scale places it and the preview's frames again.
local function worldScale(w, f)
    if w.scale == f then return end
    w.scale = f
    w.frame:SetScale(f)
    placeWorld(w)
    ns.WorkspacePreview.FitRescale(w.at, f)
end

-- Whether scale want is worth drawing a preview at f again. Whole px round differently at each
-- scale, so a preview that fits is left alone until it could grow by GROW or draw at full size;
-- else it would grow a thousandth, overflow and shrink back each time its page opens.
Workspace.GROW = 0.005

-- A preview far smaller than Target's, such as the target of target's or a group header's, was
-- left tiny in a box sized for Target (owner, 2026-12-31). D15 option C only ever shrinks a
-- preview that overflows; a page names its own specimen here to let it grow past native size
-- and use the room it is given too, up to Workspace.PREVIEW_CEIL. Every other preview keeps
-- the 1 it always had.
Workspace.PREVIEW_CEIL = 1.5
local previewCeils = setmetatable({}, { __mode = "k" })
function Workspace.RaisePreviewCeil(specimen) previewCeils[specimen] = true end
local function ceilFor(tab) return tab and previewCeils[tab.specimen] and Workspace.PREVIEW_CEIL or 1 end

-- The parts of a preview several sections share are made by build, as a section's own tab.build does.
local builds = setmetatable({}, { __mode = "k" })
function Workspace.BuildsWith(specimen, build) builds[specimen] = build end
local function buildOf(tab) return tab.build or builds[tab.specimen] end

local function redraws(want, f)
    if want > f and want < 1 then return want - f >= Workspace.GROW end
    return math.abs(want - f) >= 0.0005
end

-- The scale to draw world w at next, at most ceil, and whether it overflows now. A growth that overflowed is not tried
-- again until the preview needs less room than it did then: else each draw of a held color or slider would show the
-- preview at the larger size for a frame and shrink it back.
local function nextScale(w, ceil)
    local want, spill, guess = ns.WorkspacePreview.FitScale(w.room[1], w.room[2], ceil)
    want = want or 1
    if spill and w.grew then w.full, w.stood, w.grew = w.grew, nil, nil end
    if w.stood and guess and guess <= w.full then want = math.min(want, w.stood) end
    return want, spill, guess
end

-- What the draw going on is for, when no setting changed: "fit" while a measure moves the preview to
-- another scale, "input" while one of the column's inputs does, else nil.
local cause
function Workspace.Cause() return cause end

-- Draws tab's preview into world w at w.f, then at the scale its last measure fits, at most
-- n draws. A size that no longer fits draws again at the new scale; a scale that overflowed
-- is not tried again in the same call. w.f is always the scale last drawn. refit: nothing but the scale
-- changed since the last draw.
local function fitDraw(tab, w, n, refit)
    local WPv = ns.WorkspacePreview
    local s = Layout.Scale(win.p.frame)
    local ww, hh = w.box.w, w.box.h
    local inset = 2 * px(WPv.COLUMN.inset)
    w.room = { ww - inset, hh - inset }
    local ceil = ceilFor(tab)
    for i = 1, n do
        worldScale(w, w.f)
        WPv.FitBegin(ww, hh, w.f, w.over, w.at, w.drawn, refit or i > 1)

        -- The scale to draw at next, or nil when this draw stands. A preview that places its
        -- frames before it draws them asks too (WPv.FitAgain), and leaves a draw that won't stand.

        local function again()
            local want, spill, guess = nextScale(w, ceil)
            local top = spill and math.min(ceil, w.f - 0.001) or ceil
            want = math.min(want, top)
            if i == n or not redraws(want, w.f) then return nil end
            return want, top, guess
        end
        WPv.FitAsk(again)
        tab.specimen(w.frame, ww, hh, s * w.f)
        WPv.FitAsk(nil)
        local want, top, guess = again()
        if not want then return end
        if want > w.f then w.grew = guess end
        ceil = top
        w.f = want
    end
end

-- == Previews not yet measured ==
--
-- The scale is known only once the client has drawn the preview (measurePreview), so a preview's
-- first frames are drawn at HELD, an opacity no screen shows. An opening window is held whole; a
-- page picked in an open window is held with its preview, so both are first seen together.

Workspace.HELD = 0.004

-- Gives f its opacity. True when it now comes in sight, faded in unless with says that what holds it does that.
local function reveal(f, alpha, with)
    local sees = alpha > Workspace.HELD
    local comes = sees and not win.seen[f]

    -- A fade still running gives f back the opacity it started over, so it ends first.

    if comes or (win.seen[f] and not sees) then ns.Passage.End(f) end
    win.seen[f] = sees or nil
    f:SetAlpha(alpha)
    if comes and not with then (f == win.p.frame and ns.Moves.In or ns.Passage.In)(f) end
    return comes
end

-- Gives the window, the page and its preview the opacity they should have now.
local function showHeld()
    local w = win.world
    local held = win.pageTab ~= nil and win.pageTab.specimen ~= nil and not w.ready
    local whole = held and win.opening == true
    if not held then win.opening = nil end
    local opens = reveal(win.p.frame, whole and Workspace.HELD or 1) or whole
    reveal(win.scroll, held and not whole and Workspace.HELD or 1, opens)
    -- A module that is off draws its preview dimmed (D15 Q4).
    reveal(w.frame, held and not whole and Workspace.HELD or win.off and Workspace.OFF.alpha or 1, opens)
end

-- World w has been measured: the open one is shown, one built ahead waits for its page.
local function ready(w)
    if w.ready then return end
    w.ready = true
    if w == win.ahead then
        win.ahead = nil
        w.frame:Hide()
    elseif w == win.world then
        showHeld()
    end
end

-- World w's measures for one ask are done. A growth that overflowed holds only when the preview rests near the size it was tried
-- at. Smaller, the overflow came from a setting changed meanwhile, and holding it would keep the preview small once that is back.
Workspace.NEAR = 0.97
local function rest(w)
    w.grew = nil
    if w.full and not w.stood then
        if w.f >= math.min(1, w.full) * Workspace.NEAR then w.stood = w.f else w.full = nil end
    end
    ready(w)
end

-- Measures what a preview draws past its body, a frame after it was drawn: the
-- client places a bar's fill when it draws it, so the fill's rect and the clips and bars anchored
-- to it can read wrong in the pass that laid them out (docs/tasks/bug-preview-tiny-fix.yaml).
-- A measure that moves the scale draws again and measures once more on the next frame, at most
-- four times for one ask. A scale that overflowed is not tried again in the same ask.
-- While a bar's fill has no place yet a measure (WPv.FitMeasure) changes nothing and is made again each frame. The
-- preview shows after PATIENCE of them, and after TRUST s and FRAMES of them what is read is taken as it is: a slow frame alone may
-- take longer than TRUST.
Workspace.PATIENCE, Workspace.TRUST, Workspace.FRAMES = 5, 3, 60
local measureNext
local function measureWorld(w, tab)
    if w ~= win.ahead and not (w == win.world and win.pageTab and win.pageTab.specimen == tab.specimen) then return end
    if w.left <= 0 then return rest(w) end

    -- What is read off the screen while the window grows or shrinks is not its size at rest.

    if Geometry.ShareOf(w.frame) ~= 1 then return measureNext(tab, w) end
    local WPv = ns.WorkspacePreview
    WPv.FitOn(w.box.w, w.box.h, w.f, w.over, w.at, w.drawn)
    if not WPv.FitMeasure(w.waited >= Workspace.FRAMES and GetTime() - w.asked >= Workspace.TRUST) then
        w.misread = (w.misread or 0) + 1
        w.waited = w.waited + 1
        if w.waited >= Workspace.PATIENCE then ready(w) end
        return measureNext(tab, w)
    end
    w.left = w.left - 1
    local want, spill, guess = nextScale(w, w.ceil)
    if spill then w.ceil = math.min(w.ceil, w.f - 0.001) end
    want = math.min(want, w.ceil)
    if not redraws(want, w.f) then return rest(w) end
    if want > w.f then w.grew = guess end
    w.f = want
    cause = "fit"
    fitDraw(tab, w, 1, true)
    cause = nil
    measureNext(tab, w)
end

local function measurePreview()
    local list = win.measures
    win.measures = nil
    if not (list and win.p.frame:IsShown()) then return end
    for w, tab in pairs(list) do measureWorld(w, tab) end
end

-- Asks for a measure of tab's preview in world w on the next frame.
measureNext = function(tab, w)
    local asked = win.measures
    win.measures = asked or {}
    win.measures[w] = tab
    if not asked then C_Timer.After(0, measurePreview) end
end

-- Draws tab's preview into w at the scale that fits it, with the last measure of what it draws
-- past its body. full (a layout, a commit or a held slider's value) measures again on the next
-- frame; the scene input keeps the last measure.
local function drawWorld(tab, w, full)
    fitDraw(tab, w, 2)
    if full then
        w.left, w.ceil, w.asked, w.waited = 4, ceilFor(tab), GetTime(), 0
        measureNext(tab, w)
    end
end

-- The open tab's.
drawPreview = function(full)
    local tab = win.pageTab
    if not win.turn then Workspace.News() end
    if not (tab and tab.specimen and win.world.box) or win.growing then return end
    local w = win.world
    drawWorld(tab, w, full)
    w.news, w.s, w.off, w.inputs = win.news, Layout.Scale(win.p.frame), win.off, previewOf()
end

-- == Previews kept ==
--
-- Something a preview may draw from changed, so each is drawn again when its section next opens.

function Workspace.News() if win then win.news = (win.news or 0) + 1 end end
function Workspace.NewsAt() return win and win.news end

-- Whether two sections' inputs ask the same of a preview. The parts to click and the note are the column's.
local COLUMNS = { parts = true, note = true }
local function sameInputs(a, b)
    if not (a and b) then return a == b end
    for k, v in pairs(a) do if not COLUMNS[k] and b[k] ~= v then return false end end
    for k in pairs(b) do if not COLUMNS[k] and a[k] == nil then return false end end
    return true
end

-- Whether world w stands as tab would draw it in box at local scale s: nothing changed since its last draw. From another page only
-- a preview that says it draws from settings alone (keeps, its section's or its module's) is kept.
local function kept(w, tab, box, s)
    if not (win.turn and w.ready and (w == win.world or tab.keeps or modules[order[win.module]].keeps)) then return false end
    local at = w.box
    return w.news == win.news and w.s == s and w.off == win.off
        and at.x == box.x and at.y == box.y and at.w == box.w and at.h == box.h and sameInputs(w.inputs, previewOf())
end

-- == A preview's first draw, over frames ==
--
-- Its page is picked in an open window and it was never made: the pick shows at once, the page is held as for any preview not yet
-- measured, and the draw follows on the next frame. A preview of many parts makes them first (tab.build), for GROW_MS of each frame,
-- at least one.

Workspace.GROW_MS = 12

local function grow()
    local tab, w = win.pageTab, win.world
    if win.growing ~= w or not win.p.frame:IsShown() then return end
    local ends = debugprofilestop() + Workspace.GROW_MS
    local build = buildOf(tab)
    local ok, more
    repeat
        ok, more = Daylight.Run(function() return build and Daylight.KeepRows(build, w.frame) end)
    until not (ok and more) or debugprofilestop() >= ends
    if ok and more then return C_Timer.After(0, grow) end
    win.growing = nil

    -- What the parts were made with still stands.

    win.turn = true
    local drew = Daylight.Run(function() Daylight.KeepRows(drawPreview, true) end)
    win.turn = nil

    -- A preview that raised leaves its page to be used.

    if not drew then ready(w) end
    showHeld()
end

-- == Previews ahead ==
--
-- Making a preview costs far more than drawing it again, and its scale needs a drawn frame. So
-- while the window is open and nothing else goes on, the previews of the open page's other sections are made
-- and measured in their own worlds at HELD, one every AHEAD s once the pointer has rested for STILL s. A section
-- then opens with its preview whole. Never in a fight or while the player searches. One opened before its turn makes its own.
-- Other pages' previews wait for their page: each step can cost a frame the player sees.

Workspace.AHEAD, Workspace.STILL = 0.12, 0.5

local aheadHeld = false

-- The first section of the open page whose preview is not made, and its module.
local function nextAhead()
    local m = modules[order[win.module]]
    for _, tab in ipairs(m and m.tabs or {}) do
        local w = tab.specimen and win.fits[tab.specimen]
        if tab.specimen and not (w and (w.ready or w.failed)) then return tab, m end
    end
end

-- A preview of many parts makes them one a step first (tab.build(world), true while it made one),
-- in its world, hidden until it is drawn.
local function drawAhead(tab, m)
    local s, w = Layout.Scale(win.p.frame), worldOf(tab)
    local build = buildOf(tab)
    if build then
        if not w.box then w.frame:Hide() end
        if build(w.frame) then return true end
    end
    w.box = worldBox(placesFor(tab, m, win.p.w, win.p.h, s))
    win.ahead = w
    placeWorld(w)
    w.frame:SetAlpha(Workspace.HELD)
    w.frame:Show()
    drawWorld(tab, w, true)
    return true
end

-- Makes the next preview when nothing else goes on. False once every one of the open page is made.
function Workspace.StepAhead()
    if aheadHeld or InCombatLockdown() or win.sizing or win.search:Active() or Controls.Dragging() or win.ahead or not win.world.ready
        or IsMouseButtonDown and IsMouseButtonDown() then return true end
    local tab, m = nextAhead()
    if not tab then return false end
    if not Daylight.Run(function() return Daylight.KeepRows(drawAhead, tab, m) end) then
        local w = win.fits[tab.specimen]
        if w then
            w.failed = true
            w.frame:Hide()
        end
        win.ahead = nil
    end
    return true
end

-- Runs the steps while the window shows, until none is left. Asked again for each page shown.
local function aheadRun()
    local since, rested, x, y = 0, 0, nil, nil
    win.aheadDriver:SetScript("OnUpdate", function(self, dt)
        local nowX, nowY = GetCursorPosition()
        since, rested = since + dt, nowX == x and nowY == y and rested + dt or 0
        x, y = nowX, nowY
        if since < Workspace.AHEAD or rested < Workspace.STILL then return end
        since = 0
        if not Workspace.StepAhead() then self:SetScript("OnUpdate", nil) end
    end)
end

-- Holds the steps back while on (the Studio timing a page's own first build).
function Workspace.HoldAhead(on) aheadHeld = on and true or false end

-- A slider held now stores each value it passes (D15): the live frames draw it, and the Settings
-- Preview draws it here, measured again. The page's other controls and its layout follow once,
-- at the gesture's end (Controls.OnGestureEnd), so no row moves under the pointer. True when
-- that is the draw to make.
local function heldDraw()
    if not (win and Controls.Dragging()) then return false end
    win.afterDrag = true
    drawPreview(true)
    return true
end

Controls.OnGestureEnd(function()
    if not (win and win.afterDrag) then return end
    win.afterDrag = nil
    Workspace.Refresh()
end)

-- The panel options the window draws with at local scale s (Panel.Configure), less its size. The
-- window draws its own box (Sheet.Box).
local function panelOptions(_, s)
    local head = Layout.Px(Style.SHEET.head, s)
    return { header = head, headerRule = "fixed", contentTop = head, pad = Layout.Px(Style.SHEET.edge, s), shell = false }
end

-- The group, the name and the line of the page open, for its tags.
local subtitleOf
local function said()
    local m = modules[order[win.module]]
    return m and Spine.GroupLabel(Spine.GroupId(m.id)) or "", m and m.label or "", subtitleOf(m)
end

-- What the splash holds across at its top, px at scale s: the page's two tags and its switch at the width it needs whole. Measured once per
-- scale, name and switch.
local function headerNeed(s)
    if not win then return 0 end
    local sw, group, name, line = win.switch, said()
    local key, hn = s .. ":" .. group .. ":" .. name, win.headerNeed
    if hn and hn.key == key and hn.sw == sw then return hn.w end
    win.sheet:Words(group, name, line, s, F.font)
    local w = win.sheet:TagsPx(s)
    if sw then
        if sw.s ~= s or not sw.need then
            sw.font = F.font
            sw:Layout(0, 0, Layout.Px(Workspace.HEADER.switch, s), s)
        end
        w = w + 2 * Layout.Px(Workspace.HEADER.gap, s) + sw.need
    end
    win.headerNeed = { key = key, sw = sw, w = w }
    return w
end

-- The smallest window its content fits, px at local scale s. Across: the spine and the widest of one column of cards with its scroll bar,
-- the page's tags with its switch, and the preview (Workspace.PREVIEW). Down: the taller of the spine's tallest accordion (every group
-- head with the largest group open), so no spine row is ever outside the window, and the splash with every input over the strip and the
-- least room for cards.
function Workspace.Required(st, s)
    local S, tall = Style.SHEET, tallest[s]
    local function P(n) return Layout.Px(n, s) end
    if not tall then
        tall = Spine.Tallest(order, s)
        tallest[s] = tall
    end
    local w = math.max(math.max(P(S.column.least), Controls.RowNeed(s)) + P(S.column.bar), headerNeed(s), P(Workspace.PREVIEW) + 2 * P(S.world.pad))
    local lean = P(S.aside.lean)
    local inputs = win and win.inputs:Need(P(S.aside.width) + lean, s, { states = true, class = true, parts = true }, F.font, lean) or 0
    return Page.Need(s, w, tall + P(Workspace.SPINE.top) + P(Workspace.SPINE.pad), inputs + P(S.splash.rise))
end

-- The window's size as drawn, px at local scale s: the stored size (the grip's size while it
-- is dragged), grown to what its content needs. The stored size is never changed by it.
function Workspace.Effective(st, s)
    local needW, needH = Workspace.Required(st, s)
    local size = win and win.live or st
    return math.max(Layout.Px(size.w, s), needW), math.max(Layout.Px(size.h, s), needH)
end

-- == Pages ==

local function moduleAt(i) return modules[order[i]] end

-- Shows or hides part f of the window, faded unless the window itself is only opening.
local function showPart(f, on)
    if win.opening then
        ns.Passage.End(f)
        f:SetShown(on)
    else
        ns.Passage.Frame(f, on)
    end
end

-- The page that leaves stands in win.ghost, where the center showed it, and fades out there. The ghost's shield keeps the
-- pointer off both pages meanwhile.
local function ghostEnd()
    local g = win.ghost
    local child = g and g.child
    if not child then return end
    g.child = nil
    g:Hide()
    ns.Passage.End(child)
    child:SetParent(win.scroll)
    child:ClearAllPoints()
end

local function ghostOf(child, scrolled)
    local g, at = win.ghost, win.centerAt
    if not g then
        g = CreateFrame("Frame", nil, win.p.frame)
        g:SetClipsChildren(true)
        g.shield = CreateFrame("Frame", nil, g)
        g.shield:SetAllPoints(g)
        g.shield:EnableMouse(true)
        win.ghost = g
    end
    g:SetFrameLevel(win.scroll:GetFrameLevel())
    g.shield:SetFrameLevel(win.scroll:GetFrameLevel() + Workspace.WORLD_LIFT)
    g:ClearAllPoints()
    Geometry.At(g, win.p.frame, at.x, at.y, at.w, at.h)
    g.child = child
    child:SetParent(g)
    child:ClearAllPoints()
    child:SetPoint("TOPLEFT", g, "TOPLEFT", 0, scrolled)
    g:Show()
    ns.Passage.Frame(child, false, ghostEnd)
end

-- What root holds lets the keys and the keyboard go, before it fades out.
local function letKeysGo(root)
    Controls.Blur(root)
    local typing = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if typing and DoesAncestryInclude(root, typing) then typing:ClearFocus() end
end

-- Puts child, a page or the search's results, in the center in place of the one there.
local function showChild(child)
    local old, scrolled = win.child, win.scroll:GetVerticalScroll()
    local fades = old and old ~= child and not win.opening and win.centerAt and old:IsVisible() and ns.Passage.Moves()
    if old ~= child then ghostEnd() end
    if old and old ~= child then
        letKeysGo(old)
        if not fades then old:Hide() end
    end
    win.child = child
    win.scroll:SetScrollChild(child)
    child:Show()
    if fades then
        ghostOf(old, scrolled)
        ns.Passage.In(child)
    end
end

-- Builds (once) and shows the selected tab's controls in the scroll child. A tab index the
-- module does not have reads as its first tab. A relist asked while a tab's rows are built
-- waits until the page is in place (Workspace.Relist). A builder that raises is reported
-- once; its page shows empty and is built again next time.
local function showTab()
    local m = moduleAt(win.module)
    if not m then return end
    win.search:Clear(true)
    if not m.tabs[win.tab] then win.tab = 1 end
    local tab = m.tabs[win.tab]
    local key = m.id .. ":" .. tab.id
    local page = win.pages[key]
    if not page then
        local child = CreateFrame("Frame", nil, win.scroll)
        page = { child = child }
        win.building = true
        local ok, rows = Daylight.Run(function() return Daylight.KeepRows(tab.rows, page) end)
        win.building = nil
        page.rows = ok and rows or {}
        if ok then win.pages[key] = page end
    end
    Controls.ClosePopup()
    win.page, win.pageTab = page, tab
    showChild(page.child)
    win.scroll:SetVerticalScroll(0)
    win.turn = true
    Workspace.Layout()
    win.turn = nil
    if win.relist then
        win.relist = nil
        Workspace.Relist()
    end
end

-- A module's subtitle: its text, or what its subtitle() says now.
function subtitleOf(m)
    local text = m and m.subtitle
    if type(text) == "function" then text = text() end
    return type(text) == "string" and text or ""
end

-- Places the open page's switch: after its tags, or at the splash's right end in a window with no room for the inputs beside the preview.
local function placeSwitch()
    local sw, pl = win.switch, win.pl
    if not (sw and pl) then return end
    local f, s, b = win.p.frame, pl.s, pl.splash
    local gap, w, cp = px(Workspace.HEADER.gap), math.max(sw.need or 1, 1), px(Style.KIT.control)
    sw.font = F.font
    if sw.s ~= s or sw.placed ~= w then sw:Layout(0, 0, w, s) end
    sw.placed = w
    sw.frame:ClearAllPoints()
    Geometry.At(sw.frame, f, pl.aside and b.x + win.sheet:TagsPx(s) + gap or b.x + b.w - w - px(Style.SHEET.gutter),
        b.y + math.floor((px(Style.SHEET.name.high) - cp) / 2), w, cp)
end

-- Draws the open page's tags and its switch in their places. live (a grip drag step): only when the window's new size moves them.
local function headTags(live)
    local pl = win.pl
    local at = table.concat({ pl.high, win.sheet:NoteW(), pl.aside and 0 or pl.splash.w }, ":")
    if live and win.tagsAt == at then return end
    win.tagsAt = at
    win.sheet:Tags()
    placeSwitch()
end

-- The open page's tags with its words as they are now.
local function headText()
    if not win.pl then return end
    local group, name, line = said()
    win.sheet:Words(group, name, line, win.pl.s, F.font)
    headTags()
end

-- Shows module m's switch, made on its first showing, and hides the others. A
-- maker that raises is reported once and none shows.
local function showSwitch(m)
    local c = m and m.switch and win.switches[m.id]
    if m and m.switch and not c then
        local ok, made = Daylight.Run(m.switch, win.p.frame)
        if ok and type(made) == "table" and made.frame then
            c = made
            c.bare = true
            win.switches[m.id] = c
            -- Over the header's drag region, which would take its clicks, with every part of it.
            local function raise(f, level)
                f:SetFrameLevel(level)
                for _, child in ipairs({ f:GetChildren() }) do raise(child, level + 1) end
            end
            raise(c.frame, win.p.grip:GetFrameLevel() + 1)
        end
    end
    for _, other in pairs(win.switches) do showPart(other.frame, other == c) end
    win.switch = c
end

-- Shows module i of the window's list. Another module than the one shown gets its title, subtitle
-- and sections, on its first. The module shown keeps its page, tab and scroll with keep, and
-- shows its tab again from the top without. quiet leaves the spine to the caller
-- (Spine.Reconcile). tab is the section another module opens on. A search ends. Saves nothing.
local function selectModule(i, keep, quiet, tab)
    local id = order[i]
    win.search:Clear(win.shown ~= id or not keep or (tab ~= nil and tab ~= win.tab))
    if id and not quiet then Spine.SetCurrent(win.spine, id) end
    win.module = i
    if win.shown == id then
        headText()   -- the subtitle may have changed while the window was closed
        if keep then return end
        return showTab()
    end
    win.shown, win.tab = id, tab or 1
    local m = moduleAt(i)
    headText()
    showSwitch(m)
    showTab()
    aheadRun()
end

-- Shows section i of the module shown, as a pick in the section Hinge does. False when the
-- module has no section i; the section shown stays as it is.
local function selectTab(i)
    local m = win and moduleAt(win.module)
    if not (m and type(i) == "number" and m.tabs[i]) then return false end
    win.search:Clear(i ~= win.tab)
    if i ~= win.tab then
        win.tab = i
        showTab()
    end
    return true
end
Workspace.SelectTab = selectTab

-- The section shown, by its place in the module's sections, or nil before a page is shown.
function Workspace.Tab() return win and win.shown and win.tab or nil end

-- The player picks module id (a spine row, a key, the Studio): it is saved when it changed, and
-- the page already shown stays as it is. A module no longer available is refused, and the
-- window takes the new list (a switch turned off in a fight, before Daylight UI tells the module).
-- tab is the section a page other than the one shown opens on.
local function choose(id, tab)
    local i = indexOf(id)
    if not i then return false end
    if not availableNow(id) then
        Workspace.Relist()
        return false
    end
    save("module", id)
    selectModule(i, true, nil, tab)
    return true
end

-- == Search (WorkspaceSearch.lua) ==

local layoutCenter, layoutFooter

-- The results take the place of the page's cards, their count that of its sections, and its actions go. The preview
-- and the page's name stay.
local function enterSearch()
    Controls.ClosePopup()
    win.pageScroll = win.scroll:GetVerticalScroll()
    showChild(win.search.child)
    layoutCenter()
    layoutFooter(Layout.Scale(win.p.frame))
end

-- The page is back as it was. quiet: another page is about to take its place.
local function leaveSearch(quiet)
    if quiet then return end
    showChild(win.page.child)
    Daylight.KeepRows(layoutCenter)
    layoutFooter(Layout.Scale(win.p.frame))
    win.scroll:SetVerticalScroll(win.pageScroll)
    win.bar:Refresh()
end

-- The built control of a search row: the one at its place in the page's rows.
local function controlOf(row)
    if not row.r then return win.switch end
    local list = win.page.rows[row.r]
    return list and list.controls and list.controls[row.c] or nil
end

-- Scrolls control c of the page shown to the middle and marks it. None, or one hidden by now, is left.
local function land(c)
    if not c then return end
    local S, s = win.search, Layout.Scale(win.p.frame)
    if c == win.switch then
        local out = px(8)
        return S:Mark(c.frame, -out, 0, math.max(c.need or 1, 1) + 2 * out, px(Style.KIT.control), s)
    end
    if not (c.shown and c.rowTop) then return end
    local child = win.page.child
    local unit = Geometry.Px(child, 1)
    local most = math.max(0, child:GetHeight() / unit - win.areaH)
    win.scroll:SetVerticalScroll(math.max(0, math.min(most, c.rowTop - (win.areaH - c.rowH) / 2)) * unit)
    win.bar:Refresh()
    S:Mark(child, c.rowX, c.rowTop, c.rowW, c.rowH, s)
end

-- Opens the page and section of a search row as a click in the spine does, and its row there (land).
local function goTo(row)
    local p = row.place
    if not choose(p.id, p.tab) then return end
    if p.tab then selectTab(p.tab) end
    land(controlOf(row))
end

-- The first control now shown on the page under the card titled name, else the one labelled name.
local function named(name)
    local under
    for _, row in ipairs(win.page.rows) do
        if row.section then
            local title = row.section.o.title
            under = Controls.SplitTitle(type(title) == "function" and title() or title or "") == name
        end
        for _, c in ipairs(under and row.controls or {}) do
            if c and c.shown then return c end
        end
    end
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and c.shown and c.o.label
            if label and Controls.SplitUnit(type(label) == "function" and label() or label) == name then return c end
        end
    end
end

-- Opens place to (WorkspaceReveal.lua), { page, section, row }, as a pick of a search result does: the section from
-- its top, or the row, marked. False when it is not listed.
function Workspace.Reveal(to)
    local m, tab = modules[to.page], nil
    for i, t in ipairs(m and m.tabs or {}) do
        if t.id == to.section then tab = i end
    end
    if not (tab and win and choose(to.page, tab)) then return false end
    selectTab(tab)
    win.scroll:SetVerticalScroll(0)
    win.bar:Refresh()
    land(to.row and named(to.row))
    return true
end

-- == Window ==

local function build()
    local st = store()
    -- The header drags the window (Panel.New's drag, clamped to the screen and snapped to whole
    -- px); the drop saves the spot in its mover, where unlock mode keeps it too.
    local p = Panel.New({ name = "PenUltimateUIWorkspace", title = "", w = st.w, h = st.h,
        header = Style.SHEET.head, onMoved = function() Daylight.Mover.Save(Layout.MoverKey(Workspace.KEY)) end })
    -- A settings window like Daylight UI's own (DIALOG, toplevel): either comes to the front
    -- when clicked; a click anywhere inside raises it (Workspace.Raise).
    p.frame:SetFrameStrata("DIALOG")
    p.frame:SetToplevel(true)
    win = { p = p, pages = {}, module = 1, tab = 1, fits = {}, switches = {},
        seen = setmetatable({}, weak) }   -- the frames in sight (showHeld)
    win.aheadDriver = CreateFrame("Frame", nil, p.frame)
    Panel.RaiseOnClick(p)

    -- The grounds are the window's own textures and so under its parts; the tags lie over the preview.
    win.sheet = Page.New(p.frame)
    win.crumb, win.title, win.subtitle, win.brand = win.sheet.crumb, win.sheet.title, win.sheet.summary, win.sheet.head.logo
    win.spine = Spine.New(p.frame, {
        label = function(id) return modules[id] and modules[id].label or id end,
        onSelect = choose,
        onEscape = function() Workspace.Escape() end,
    })
    if held then Spine.Hold(win.spine, true) end
    -- Escape closes a dropdown's list through the spine's keys (WorkspaceSpine.Key).
    if Controls.WatchPopup then Controls.WatchPopup(function() Spine.PopupChanged(win.spine) end) end
    -- Escape in a numeric field commits it, then closes an open list or else Settings (D13).
    if Controls.OnEscape then Controls.OnEscape(p.frame, function() Workspace.Escape() end) end
    Spine.SetItems(win.spine, order)

    -- The foot: a mark in the accent, the status line, the section's actions and Close.
    win.dot = Render.Solid(win.sheet.tags, "ARTWORK", 0)
    win.status = Render.Text(win.sheet.tags, "GameFontHighlightSmall", Style.SHELL.muted)
    win.status:SetText("Changes apply live")
    win.close = Controls.Button(p.frame, { label = "Close", kind = "primary", run = function() Workspace.Close() end })

    -- Follow global and Reset section act on the section shown, and show only where it has them.
    win.actions = {}
    for id, label in pairs({ follow = "Follow global", reset = "Reset section" }) do
        local function action() return not win.search.on and win.pageTab and win.pageTab.actions and win.pageTab.actions[id] or nil end
        local b = Controls.Button(p.frame, { label = label,
            run = function() action().run() end,
            desc = function() local a = action(); return a and a.desc end,
            reason = function() local a = action(); return a and a.reason and a.reason() end,
            disabled = function() local a = action(); return a == nil or (a.disabled ~= nil and a.disabled() == true) end })
        b.action = action
        b.frame:Hide()
        win.actions[id] = b
    end
    win.closeCtl = ns.Controls.Close(p.frame, { run = function() Workspace.Close() end })
    win.x = win.closeCtl.frame

    -- Over the header's drag region, which would take its clicks (as the meter's).
    win.x:SetFrameLevel(p.grip:GetFrameLevel() + 1)

    -- The strip: the page's sections, or the count of a search's results.
    win.sections = Page.Tabs(p.frame, {
        choices = function()
            local out, m = {}, moduleAt(win.module)
            for i, t in ipairs(m and m.tabs or {}) do out[i] = { i, t.label } end
            return out
        end,
        get = function() return win.tab end,
        set = function(i) selectTab(i) end })
    win.counter = Page.Counter(p.frame, "Enter opens the first. Escape goes back to the page.")
    win.counter.frame:Hide()
    win.found = Sheet.Panel(p.frame, nil, 3)

    -- The scrolling control area.
    win.scroll = CreateFrame("ScrollFrame", nil, p.frame) -- look-ok: a plain scroll container
    win.bar = Controls.ScrollBar(p.frame, win.scroll, function() return px(F.wheel) end)

    -- The search: its field in the head, over the drag region, and its results in the center.
    win.search = Search.New(p.frame, { level = p.grip:GetFrameLevel() + 1, scroll = win.scroll,
        modules = function()
            local out = {}
            for i, id in ipairs(order) do out[i] = modules[id] end
            return out
        end,
        group = function(id) return Spine.GroupLabel(Spine.GroupId(id)) end,
        enter = enterSearch, leave = leaveSearch, pick = goTo,
        count = win.counter.text, counted = function() win.counter:Refresh() end,
        escape = function() Workspace.Escape() end,
        scrolled = function() win.bar:Refresh() end })

    -- The profile in use on a paper tag, beside the field: a click opens its page.
    local profile = CreateFrame("Button", nil, p.frame)
    profile:SetFrameLevel(p.grip:GetFrameLevel() + 1)
    profile.under = CreateFrame("Frame", nil, profile)
    profile.under:SetAllPoints(profile)
    profile.plate = Controls.Plate(profile.under)
    profile.text = Render.Text(profile.under, "GameFontHighlightSmall", Style.COMIC.ink)
    profile.text:SetDrawLayer("OVERLAY", 2)
    profile.text:SetWordWrap(false)
    function profile.Paint(_, share)
        profile.light = share or profile.light or 0
        local r = profile.rect
        if r then Controls.PlatePaint(profile.plate, profile.under, r, win.pl.s, Style.COMIC.paper, profile.light) end
    end
    profile:SetScript("OnClick", function() Workspace.Pick("profiles") end)
    profile:SetScript("OnEnter", function()
        Controls.ClearForeignTip(profile)
        ns.Passage.Light(profile, true, profile.Paint)
    end)
    profile:SetScript("OnLeave", function() ns.Passage.Light(profile, false, profile.Paint) end)
    win.profile = profile

    -- The splash's frame, that holds the preview's inputs while they stand beside it; a small window has them under a button (win.options).
    -- The world hangs from its corner but is the window's own child: each frame between a preview and the window costs every scale read the
    -- preview makes.
    win.column = CreateFrame("Frame", nil, p.frame)
    win.inputs = ns.WorkspacePreview.Column(win.column)
    win.options = Page.Options(p.frame)
    win.world = worldOf(nil)
    win.specimen = win.world.frame
    -- Over whatever the preview draws: the pointer's layer, and the way to the inputs.
    win.worldFrame = CreateFrame("Frame", nil, p.frame)
    win.worldFrame:SetFrameLevel(win.specimen:GetFrameLevel() + Workspace.WORLD_LIFT)
    win.options.button.frame:SetFrameLevel(win.worldFrame:GetFrameLevel() + 2)
    win.options.frame:SetFrameLevel(win.worldFrame:GetFrameLevel() + 10)
    win.reveal = Reveal.New(win.worldFrame, { open = Workspace.Reveal, listed = function(to) return indexOf(to.page) ~= nil end,
        still = function() return win.sizing or Controls.Dragging() or not win.world.ready end })
    p.stand = function()
        for _, w in pairs(win.fits) do standWorld(w.frame) end
    end

    -- Size, scale and place: Daylight UI's unlock moves and wheel-scales it; the grip at the
    -- bottom right resizes it at any time, down to what its content needs (Workspace.Required).
    Layout.Mover(p.frame, Workspace.KEY, "PenUltimate UI settings", { x = 0, y = 0 })
    Layout.WhileShown(p.frame, Workspace.KEY, function() if win and p.frame:IsShown() then Workspace.Layout() end end)
    -- Layout.Grip gives the grip its art and place; the drag is the window's own (== Resize ==).
    win.grip = Layout.Grip(p.frame, {})
    win.grip:SetScript("OnMouseDown", function(_, button) Workspace.GripDown(button) end)
    win.grip:SetScript("OnMouseUp", function() Workspace.GripStop() end)
    win.gripStep = function() Workspace.GripStep() end

    -- The grip shows while the pointer is over the window or the grip is held. Entering the
    -- window starts a check every GRIP_CHECK s that stops once the pointer has left.
    win.grip:SetAlpha(0)
    local since = 0
    local function check(_, dt)
        since = since + dt
        if since < Workspace.GRIP_CHECK then return end
        since = 0
        Workspace.UpdateGrip()
    end
    win.gripCheck = check
    for _, f in ipairs({ p.frame, win.grip }) do
        f:HookScript("OnEnter", function()
            Controls.ClearForeignTip(f)
            Workspace.UpdateGrip()
        end)
    end
    p.frame:HookScript("OnHide", function()
        Workspace.GripStop()
        Workspace.UpdateGrip()
        -- Out of sight with the whole UI, the window is still open and the search stays as it was.
        if p.frame:IsShown() then
            win.search:Rest()
        else
            win.search:Close()
            win.seen[p.frame] = nil
        end
        ghostEnd()
        win.options:Close()
        -- A preview still being measured starts again when its page next opens.
        if win.ahead then win.ahead.frame:Hide() end
        win.ahead, win.opening, win.growing = nil, nil, nil
        -- What changes from here on is drawn at the next opening.
        win.laid = (win.laid or 0) + 1
        Workspace.News()
        -- The preview's inputs never outlive the window (WorkspacePreview).
        if ns.WorkspacePreview then ns.WorkspacePreview.Reset() end
    end)

    -- Escape closes the window, as it closes Daylight UI's own: a stand-in on the game's Escape
    -- list (Daylight.EscapeFor), shown while the window is. The spine's keys, while engaged,
    -- take Escape and run Workspace.Escape too, so it never reaches the game menu.
    win.esc = Daylight.EscapeFor(function() Workspace.Escape() end)
    p.frame:HookScript("OnShow", function() Daylight.EscapeShown(win.esc, true) end)
    p.frame:HookScript("OnHide", function() Daylight.EscapeShown(win.esc, false) end)
    if p.frame:IsShown() then Daylight.EscapeShown(win.esc, true) end

    -- The previews follow the player's own druid while the window shows.
    local function watch(on)
        if ns.WorkspacePreview then ns.WorkspacePreview.Watch(on) end
    end
    p.frame:HookScript("OnShow", function() watch(true) end)
    p.frame:HookScript("OnHide", function() watch(false) end)
    if p.frame:IsShown() then watch(true) end

    -- A Daylight UI setting changed (its own window, a hold): the open page shows it.
    if ns.me and ns.me.On then
        ns.me.On("SettingChanged", function(scope, path)
            Workspace.News()
            -- A switch that decides what is listed: the open window takes the new list now. Daylight
            -- UI tells the module itself only after a fight; this event comes at once.
            if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or path:find("%.enabled$")) then
                Workspace.Relist()
            end
            -- Daylight UI's motion turned off mid-glide puts the marker on its row at once.
            if scope == "general" and win then Spine.MotionChanged(win.spine) end
            if ns.WorkspacePreview then ns.WorkspacePreview.Set(scope, path) end
            if win then win.search:Changed() end
            if not Workspace.IsOpen() or not (scope == "InfoPanel" or scope == "Chat" or scope == "general"
                or scope == "UnitFrames" or scope == "Nameplates" or scope == "Buffs" or scope == "ActionBars" or scope == "Tooltip"
                or scope == "Quests" or scope == "QoL") then return end
            if ns.Meter and ns.Meter.ForgetNameStyles then ns.Meter.ForgetNameStyles() end
            if scope == "general" and path == "numbers" and ns.Player then ns.Player.ForgetNumbers() end

            -- The window's own write redraws once, after Daylight UI has told everyone.

            if writing then writing.changed = true return end
            Daylight.AfterOwn(Workspace.Refresh)
        end)

        -- Daylight UI repaints its style a frame after the setting, a theme's colors with it: the open
        -- preview is drawn again with it. No preview listens on its own (Player.New's shows).
        ns.me.On("StyleChanged", function()
            Workspace.News()
            if not ns.WorkspacePreview then return end
            ns.WorkspacePreview.Restyle()
            if not Workspace.IsOpen() then return end
            if ns.Player then ns.Player.ForgetNumbers() end
            Workspace.Preview(true)
        end)
    end
end

-- Hangs control c, w by h px, from the window's bottom right corner, right px in and centered in
-- the foot, so a grip drag carries it.
local function hang(c, right, w, h)
    local f = win.p.frame
    c:ClearAllPoints()
    c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -Geometry.Px(f, right), Geometry.Px(f, math.floor((px(Style.SHEET.foot) - h) / 2)))
    c:SetSize(Geometry.Px(f, w), Geometry.Px(f, h))
end

-- The foot: the status line at the left, Close at the right end, then the section's actions, right to left.
function layoutFooter(s)
    local f, FT, K = win.p.frame, Style.SHELL.footer, Style.KIT
    local dot, unit, mid = px(FT.dot), Geometry.Px(f, 1), math.floor(px(Style.SHEET.foot) / 2)
    win.dot:ClearAllPoints()
    win.dot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", px(FT.pad) * unit, (mid - math.floor(dot / 2)) * unit)
    win.dot:SetSize(dot * unit, dot * unit)
    Render.Paint(win.dot, Style.Accent(), 1)
    Render.Font(win.status, F.font, px(K.small))
    win.status:ClearAllPoints()
    win.status:SetPoint("LEFT", f, "BOTTOMLEFT", (px(FT.pad) + dot + px(FT.dotGap)) * unit, mid * unit)

    -- Close stays clear of the grip's hit area, which lies over everything in the corner.
    local right, gap = math.max(px(FT.pad), px(Layout.GRIP) + px(Workspace.GRIP_REACH)), px(FT.gap)
    for _, b in ipairs({ win.close, win.actions.reset, win.actions.follow }) do
        b.font = F.font
        if b ~= win.close then showPart(b.frame, b.action() ~= nil) end
        if b == win.close or b.action() then
            local w = b:Need(s)
            local h = b:Layout(0, 0, w, s)
            hang(b.frame, right, w, h)
            right = right + w + gap
        end
    end
end

-- Puts the preview's inputs beside it, or in a small window in the box under Preview options.
local function layoutInputs(s, live)
    local pl, I = win.pl, win.inputs
    local a, b = pl.aside, pl.splash
    showPart(win.options.button.frame, a == nil)
    if a then win.options:Close() end
    local o = win.laidInputs
    if not live or not o then
        o = columnInputs(win.pageTab, moduleAt(win.module), win.off)
        win.laidInputs = o
    end
    local host = a and win.column or win.options.frame
    local at = table.concat({ s, a and a.w or 0, tostring(host) }, ":")
    if live and win.inputsAt == at then
        if not a then return win.options:Layout(pl, win.boxW, win.boxH, F.font) end
        Geometry.At(I.frame, host, a.x - b.x, 0, a.w, a.h)
        return I:Follow(a.h)
    end
    win.inputsAt = at
    if I.frame:GetParent() ~= host then I.frame:SetParent(host) end
    I.frame:ClearAllPoints()
    if a then
        Geometry.At(I.frame, host, a.x - b.x, 0, a.w, a.h)
        win.columnH = I:Layout(a.w, s, o, F.font, a.h, a.lean)
        return
    end
    local w = px(ns.WorkspacePreview.INPUTS.width)
    local h = I:Need(w, s, o, F.font, 0)
    win.columnH, win.boxW, win.boxH = h, w, h
    Geometry.At(I.frame, host, 0, 0, w, h)
    I:Layout(w, s, o, F.font, h, 0)
    win.options:Layout(pl, w, h, F.font)
end

-- The splash's frame, the preview's world on it and the inputs, and the open section's preview. live (a grip drag step) keeps the preview
-- as it was drawn, in the middle of the splash.
local function layoutStage(s, live)
    local pl, col, f = win.pl, win.column, win.p.frame
    local b, box = pl.splash, worldBox(pl)
    col:ClearAllPoints()
    Geometry.At(col, f, b.x, b.y, b.w, b.h)
    if live then
        layoutInputs(s, true)
        local at = win.world.box
        at.x = box.x + math.floor((box.w - at.w) / 2)
        placeWorld(win.world)
        win.worldFrame:ClearAllPoints()
        Geometry.At(win.worldFrame, col, at.x, at.y, at.w, at.h)
        return
    end
    win.off = offNote()
    layoutInputs(s)
    win.specH = box.h
    win.reveal:Page(columnInputs(win.pageTab, moduleAt(win.module), win.off).parts)
    local w = worldOf(win.pageTab)
    local stays = kept(w, win.pageTab, box, s)
    if win.world ~= w then
        showPart(win.world.frame, false)
        win.seen[win.world.frame] = nil
    end
    if win.ahead == w then win.ahead = nil end
    win.world, win.specimen = w, w.frame
    if not stays then
        w.box = box
        placeWorld(w)
    end
    standWorld(w.frame)
    -- A world on its way out comes back; another is brought in once it is measured (showHeld).
    if w.ready and w.frame:IsShown() then
        ns.Passage.Frame(w.frame, true)
    else
        ns.Passage.End(w.frame)
        w.frame:Show()
    end
    win.worldFrame:ClearAllPoints()
    Geometry.At(win.worldFrame, col, box.x, box.y, box.w, box.h)
    if stays then
        win.growing = nil
        return showHeld()
    end
    -- The specimen shows its own parts.
    for _, c in ipairs({ win.specimen:GetChildren() }) do
        c:Hide()
    end
    local tab = win.pageTab
    local grows = tab and tab.specimen and not w.ready and not win.opening and w or nil
    if grows and win.growing ~= w then C_Timer.After(0, grow) end
    win.growing = grows
    drawPreview(true)
    showHeld()
end

-- Whether page's rows stay where they were laid out: it comes back in a turn of the sections or pages, nothing was laid out
-- since for another reason (a font, a size, a scale), its room, as text, is the same, and its controls, which read their settings
-- again here, need no other rows.
local function keepsRows(page, room)
    if not win.turn then win.laid = (win.laid or 0) + 1 end
    local same = win.turn and page.laid == win.laid and page.room == room
    page.laid, page.room = win.laid, room
    return same and not Controls.RefreshAll(page.rows)
end

-- The strip of sections and the cards scrolling down to the foot, or a search's count and its results. live (a grip drag step) lays them
-- out again only when the page's width or its columns changed.
function layoutCenter(live)
    local f, pl, found = win.p.frame, win.pl, win.search.on == true
    local s, t, c, line = pl.s, pl.strip, pl.cards, px(Style.SHEET.line)
    local reflow = not live or c.w ~= win.laidCW
    showPart(win.sections.frame, not found)
    showPart(win.counter.frame, found)
    if reflow then
        win.sections.font = F.font
        win.sections:Layout(t.x, t.y, t.w, t.h, s, live)
        if found then win.counter:Layout(t.x, t.y, t.w, t.h, s, F.font) end
    end
    win.laidCW = c.w
    if found then Sheet.PanelPaint(win.found, f, win.p.w, win.p.h, Sheet.Square(t.x, c.y, t.w, c.h), Style.SHEET.side, s) end
    Sheet.PanelShown(win.found, found)

    -- The cards' ink lines lie outside them, so the page scrolls in an area that much larger.

    local out = found and 0 or line
    local at = { x = c.x - out, y = c.y - out, w = c.w + 2 * out, h = c.h + 2 * out }
    win.areaH, win.centerAt = at.h, at
    win.scroll:ClearAllPoints()
    Geometry.At(win.scroll, f, at.x, at.y, at.w, at.h)
    if found then
        local pad, gap = px(Workspace.FOUND.pad), px(Workspace.FOUND.gap)
        win.search:Results({ x = pad, y = pad, w = math.floor((c.w - 2 * pad - (c.cols - 1) * gap) / c.cols), cols = c.cols, gap = gap }, at.h, s, F.font)
    elseif win.page then
        local page = win.page
        local pc = page.child
        if reflow and not keepsRows(page, table.concat({ c.w, c.h, c.cols, pl.step, s, Geometry.Px(f, 1) }, ":")) then
            pc:SetWidth(Geometry.Px(f, at.w))
            local h = Controls.Grid(pc, page.rows, out, out, c.w, s, F.font, live, { cols = c.cols, gap = pl.step, least = c.h })
            pc:SetHeight(Geometry.Px(f, h + 2 * out))
        end
    end
    local bar = px(Style.SHELL.scroll.width)
    win.bar:Layout(t.x + t.w + (found and 0 or line) - bar - at.x - at.w, s)
end

-- The profile's tag in the head, its right end right px in from the window's. Returns its width.
local function layoutProfile(right)
    local tag, f, P = win.profile, win.p.frame, Style.SHELL.search
    local unit, high, pad = Geometry.Px(f, 1), px(P.tag), px(P.tagPad)
    tag.text:SetText("Profile: " .. ns.Profiles.Active())
    Render.Font(tag.text, Media.HeadingKey(), px(Style.KIT.small))
    local wide = unit > 0 and math.ceil((tag.text:GetUnboundedStringWidth() or 0) / unit) + 1 or 0
    local w = math.min(wide, px(P.profile)) + 2 * pad
    tag:ClearAllPoints()
    tag:SetPoint("TOPRIGHT", f, "TOPRIGHT", -right * unit, -math.floor((px(Style.SHEET.head) - high) / 2) * unit)
    tag:SetSize(w * unit, high * unit)
    tag.text:ClearAllPoints()
    tag.text:SetPoint("LEFT", tag, "LEFT", pad * unit, 0)
    tag.text:SetWidth((w - 2 * pad) * unit)
    tag.rect = { x = 0, y = 0, w = w, h = high }
    tag:Paint()
    return w
end

-- The head from its right end: the close button, the profile's tag and the search, as wide as the logo's corner leaves it.
local function layoutHead(s)
    local Q, head = Style.SHELL.search, px(Style.SHEET.head)
    local right = win.closeCtl:Layout(win.p.frame, head, px(Style.SHEET.edge), s) + px(Q.apart)
    right = right + layoutProfile(right) + px(Q.apart)
    win.search:Layout(head, right, s, F.font, win.p.w - right - Sheet.HeadFrom(s))
end

-- Lays the whole window out at its stored size times its local scale. live (a grip drag step) draws the grounds at the new size and moves
-- what stands on them; the head, the spine and the foot hang from the window's edges, the preview stays as it was drawn and the page
-- reflows only when its width changed, as Daylight UI's own settings window does (Options/Panel.lua layoutContent).
local function layoutNow(live)
    if not win then return end
    if not live and heldDraw() then return end
    local st, p = store(), win.p
    local f = p.frame
    local s = Layout.Scale(f)
    local W, H = Workspace.Effective(st, s)
    local o = panelOptions(st, s)
    o.w, o.h = W, H
    Panel.Configure(p, o)

    -- Daylight UI's mover centers the window, which puts an odd size's edges between physical
    -- px, and all its art hangs from those edges. Snap its top left back onto whole px, except
    -- while the grip sizes it. The grip pins that corner on whole px when it takes hold.
    if not win.sizing then Panel.Snap(p) end

    win.pl = placesFor(win.pageTab, moduleAt(win.module), W, H, s, live and win.off or offNote(), live)
    win.sheet:Ground(W, H, win.pl, ns.WorkspacePreview.Scene(), live)
    if not live then
        layoutHead(s)
        local r = win.pl.rail
        Spine.Layout(win.spine, { x = r.x, y = r.y + px(Workspace.SPINE.top), w = r.w, s = s, unit = Geometry.Px(f, 1),
            font = F.font, textPx = px(Style.KIT.text) })
        layoutFooter(s)
    end
    if live then headTags(true) else headText() end
    layoutStage(s, live)
    layoutCenter(live)

    -- The grip takes input at all times here, not only while unlocked as a gameplay window's
    -- does; it is drawn on hover and while resizing (Workspace.UpdateGrip). It is left alone
    -- while held: Place hides it when locked, and a hidden grip never hears the release.
    if win.sizing then return end
    win.grip.Place()
    win.grip:Show()
    local reach = Geometry.Px(f, px(Workspace.GRIP_REACH))
    win.grip:SetHitRectInsets(-reach, 0, -reach, 0)
end

-- Each layout and redraw reads Daylight UI's options rows once (Daylight.KeepRows).
-- A grip drag's steps read each frame's pixel once as well.
function Workspace.Layout(live)
    if live and win and win.grab then return Geometry.KeepUnits(win.grab.units, Daylight.KeepRows, layoutNow, true) end
    return Daylight.KeepRows(layoutNow, live)
end

-- The inputs that change the preview's own colors.
local RECOLORS = { class = true, unit = true, form = true, look = true }

-- A preview input changed (WorkspacePreview.OnInput): the scene redraws the splash, every input
-- redraws the Settings Preview and the column's inputs, and Hit or Heal flashes the tab's
-- preview frame as its own setting says. Nothing is saved and no live frame is touched.
function Workspace.PreviewInput(kind)
    if not (win and win.specH) then return end
    if kind == "scene" then win.sheet:Scene(ns.WorkspacePreview.Scene()) end
    cause = "input"
    Workspace.Preview(kind ~= "scene")
    cause = nil

    -- A swatch whose setting follows the unit shows the preview's color.

    if RECOLORS[kind] and win.page then Daylight.KeepRows(Controls.RefreshAll, win.page.rows) end
    win.inputs:Refresh()
    local pv = previewOf()
    if pv and (kind == "hit" or kind == "heal") and pv.instance then ns.WorkspacePreview.Flash(pv.instance(), kind) end
end

-- Whether the grip is drawn: the pointer over the window (or the grip) or the grip held.
function Workspace.GripWanted()
    if not win then return false end
    local f = win.p.frame
    return win.sizing == true or (f:IsShown() and (f:IsMouseOver() or win.grip:IsMouseOver()))
end

-- Fades the grip in or out (public API.Fade) and keeps the hover check running only while it
-- is drawn.
function Workspace.UpdateGrip()
    if not win then return end
    local want = Workspace.GripWanted()
    win.grip:SetScript("OnUpdate", win.sizing and win.gripStep or want and win.gripCheck or nil)
    if want == (win.gripShown == true) then return end
    win.gripShown = want
    Daylight.Fade(win.grip, want and 1 or 0, "FAST")
end

-- == Resize ==

-- The grip's drag follows Daylight UI's own window grip (Windows/Frame.lua Win.Grip), not
-- StartSizing. The top left stays put. Each frame the size is the start size plus the
-- pointer's travel in whole px, and the window lays out live only when that size changed.
-- Release, the window hiding or the button found up ends it: the size is stored, the window
-- laid out in full and snapped, and its mover saves the spot.

-- The pointer in the window's own units.
local function cursor(f)
    local x, y = GetCursorPosition()
    local k = f:GetEffectiveScale()
    if type(k) ~= "number" or k <= 0 then k = 1 end
    return (tonumber(x) or 0) / k, (tonumber(y) or 0) / k
end

-- Sizes the window to the pointer, px clamped to the drag's bounds; a live layout when it changed.
local function follow()
    local g, f = win.grab, win.p.frame
    local x, y = cursor(f)
    local w = math.max(g.minW, math.min(g.maxW, g.w + math.floor((x - g.x) / g.unit + 0.5)))
    local h = math.max(g.minH, math.min(g.maxH, g.h + math.floor((g.y - y) / g.unit + 0.5)))
    if w == g.lastW and h == g.lastH then return end
    g.lastW, g.lastH, g.moved = w, h, true
    local s = Layout.Scale(f)
    win.live = { w = w / s, h = h / s }
    Workspace.Layout(true)
end

-- Takes hold: pins the top left on whole px and notes the pointer, the size and the bounds.
-- The smallest is what the content needs (Workspace.Required); the largest is MAX_W and
-- MAX_H, within the screen's right and bottom edges.
function Workspace.GripDown(button)
    if not win or win.grab or (button and button ~= "LeftButton") then return end
    local p = win.p
    local f = p.frame
    Panel.Snap(p)
    -- A glide under way ends at its row, so no held frame draws both.
    Spine.Settle(win.spine)
    local s, unit = Layout.Scale(f), Geometry.Px(f, 1)
    local minW, minH = Workspace.Required(store(), s)
    local maxW, maxH = Layout.Px(Workspace.MAX_W, s), Layout.Px(Workspace.MAX_H, s)
    local left, top = f:GetLeft(), f:GetTop()
    if type(left) == "number" and type(top) == "number" then
        local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
        maxW = math.min(maxW, math.floor(((tonumber(UIParent:GetWidth()) or 0) * k - left) / unit))
        maxH = math.min(maxH, math.floor(top / unit))
    end
    local x, y = cursor(f)
    win.grab = { units = {}, x = x, y = y, w = p.w, h = p.h, unit = unit, minW = minW, minH = minH,
        maxW = math.max(minW, maxW), maxH = math.max(minH, maxH), lastW = p.w, lastH = p.h }
    win.sizing = true
    Workspace.UpdateGrip()
end

-- One frame of the drag. A release the grip did not hear (the button is already up) ends it.
function Workspace.GripStep()
    if not (win and win.grab) then return end
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return Workspace.GripStop() end
    follow()
end

-- Lets go: the last size, each side stored only when it differs from the start (the window may be drawn
-- wider or taller than the player's stored size), then the full layout and the mover's save (its FramePlaced redraw reads the stored size).
function Workspace.GripStop()
    if not (win and win.grab) then return end
    follow()
    local g, f = win.grab, win.p.frame
    win.grab, win.live, win.sizing = nil, nil, false
    Workspace.UpdateGrip()
    local s = Layout.Scale(f)
    if g.lastW ~= g.w then save("w", math.floor(g.lastW / s + 0.5)) end
    if g.lastH ~= g.h then save("h", math.floor(g.lastH / s + 0.5)) end
    Workspace.Layout()
    Daylight.Mover.Save(Layout.MoverKey(Workspace.KEY))
end

-- Every control on the open page shows its value again (a setting changed elsewhere). A closed window is
-- laid whole as it opens, so it draws nothing here.
local function refreshNow()
    Workspace.News()
    if heldDraw() or not Workspace.IsOpen() then return end
    if win and win.switch then win.switch:Refresh() end
    -- A control shown or hidden moves the rows under it.
    if win and win.page and Controls.RefreshAll(win.page.rows) then return Workspace.Layout() end
    if win and win.inputs then win.inputs:Refresh() end
    if win and win.sections then win.sections:Refresh() end
    if win then
        for _, b in pairs(win.actions) do b:Refresh() end
    end
    if win then headText() end
    -- The module went on or off: the column takes its note and the preview its opacity.
    if win and win.specH and win.off ~= offNote() then return Workspace.Layout() end
    if win and win.pageTab and win.pageTab.specimen then
        local pl = placesFor(win.pageTab, moduleAt(win.module), win.p.w, win.p.h, Layout.Scale(win.p.frame), win.off)
        -- A setting that changes the preview's need moves the controls below it.
        if pl.world.h ~= win.specH then return Workspace.Layout() end
        drawPreview(true)
    end
end

function Workspace.Refresh() return Daylight.KeepRows(refreshNow) end

-- Redraws only the Settings Preview, at the height it has now (a preview input). measure: what it draws
-- past its body may have changed (heals past full health), so it is fitted again.
function Workspace.Preview(measure)
    if not (Workspace.IsOpen() and win.pageTab and win.pageTab.specimen and win.specH) then return end
    drawPreview(measure == true)
end

-- The key a held slider is storing, while its value draws (Workspace.Binder); else nil. A
-- preview that can draw one key's change alone reads it (WorkspaceSecondary WS.Preview).
local heldKey

function Workspace.HeldKey() return heldKey end

-- Refreshes (fn) after key's value was written, naming the key while its slider is held.
function Workspace.Changed(key, fn)
    if ns.Controls.Dragging() then heldKey = key end
    fn()
    heldKey = nil
end

-- The module the window shows when nothing asks for one: the saved one while it is listed, else
-- the one shown while it is still listed, else the first. A saved module that is not listed
-- stays saved.
local function settled()
    return indexOf(savedModule()) or indexOf(win.shown) or 1
end

-- Opens the window on module moduleId (when listed), else on the saved page. The window's list
-- is checked first: a module that came or went is reconciled by its id. Only a module asked for
-- that differs from the page the window would show is saved; an open alone writes nothing.
function Workspace.Open(moduleId)
    if Daylight.StoodDown() then return end
    local changed = apply(available())
    local fresh = not win
    if fresh then build() end
    -- An older store's retired keys go (Layout.Migrate); a missing store is not made.
    local s = Layout.Peek(Workspace.KEY)
    if s then Layout.Migrate(s, Workspace.FOLLOW) end
    local pick, asked = settled(), indexOf(moduleId)
    if asked and asked ~= pick then
        save("module", moduleId)
        pick = asked
    end
    local shown = not fresh and win.p.frame:IsShown()
    if shown and not ns.Passage.Shown(win.p.frame) then
        -- It was on its way out.
        ns.Moves.Frame(win.p.frame, true)
        Daylight.EscapeShown(win.esc, true)
    end
    if not shown then
        ns.Moves.From(win.p.frame, ns.Moves.Pressed())
        ns.Warm.Finish()
        win.opening = true
    end
    if shown and not changed then
        selectModule(pick)
    else
        -- The list, the page and the accordion in one reflow. A window that was closed opens
        -- the page's group and draws the marker at its target.
        local id = order[pick]
        Spine.Reconcile(win.spine, order, id, { open = not shown and id and Spine.GroupId(id) or nil, snap = not shown })
        win.p.frame:Show()
        selectModule(pick, nil, true)
    end
    Workspace.Raise()
end

-- Picks module id as a click on its spine row does, without taking the keyboard or moving the
-- spine's focus. False when it is not listed or no longer available.
function Workspace.Pick(id)
    if not (win and indexOf(id) and availableNow(id)) then return false end
    Spine.Select(win.spine, "item", id)
    return true
end

-- A switch that decides which modules are listed changed: an open window takes the new list
-- now. The page shown stays while it is listed; else the saved one, else the first, without
-- saving the fallback. The list, the page and the accordion change together before one reflow,
-- and the window takes the size the new list needs, keeping the tab and the scroll. Asked while
-- a tab's rows are built, it waits until that page is in place.
function Workspace.Relist()
    if not Workspace.IsOpen() then return end
    if win.building then
        win.relist = true
        return
    end
    if not apply(available()) then
        -- The same list: a switch that went on or off shows in the header and the preview.
        if win.switch then win.switch:Refresh() end
        if win.specH and win.off ~= offNote() then Workspace.Layout() end
        return
    end
    local i = indexOf(win.shown) or indexOf(savedModule()) or 1
    local was = win.shown
    Spine.Reconcile(win.spine, order, order[i])
    selectModule(i, true, true)
    if win.shown == was then Workspace.Layout() end
end

-- What the window shows, for Workspace.ShowView: its page, tab and scroll and the spine's
-- accordion and focus. Nil before a page is shown.
function Workspace.View()
    if not (win and win.shown) then return nil end
    return { shown = win.shown, tab = win.tab, scroll = win.scroll:GetVerticalScroll(), spine = Spine.State(win.spine) }
end

-- Shows view (Workspace.View) again without saving anything. The tab and the scroll come back
-- only once its page is shown again, and only a tab the page has. False, with nothing changed,
-- when its page is not listed now.
function Workspace.ShowView(view)
    if not (win and type(view) == "table") then return false end
    local i = indexOf(view.shown)
    if not i then return false end
    selectModule(i, true)
    if view.spine then Spine.Restore(win.spine, view.spine) end
    if win.shown ~= view.shown then return false end
    if type(view.tab) == "number" then selectTab(view.tab) end
    if type(view.scroll) == "number" then
        win.scroll:SetVerticalScroll(view.scroll)
        win.bar:Refresh()
    end
    return true
end

-- The page the window would show for saved id: that one while it is listed, else the first.
function Workspace.Fallback(id)
    return order[indexOf(id) or 1]
end

-- Forgets the page shown, so the next open shows the saved page or the first, as a window never
-- shown does. For a closed window.
function Workspace.Forget()
    if not win then return end
    win.shown, win.module, win.tab = nil, nil, 1
end

-- Holds the spine's keyboard off while on (a Studio capture). The spine's engagement stays as
-- the player left it (Spine.Hold).
function Workspace.HoldKeys(on)
    held = on and true or false
    if win then Spine.Hold(win.spine, held) end
end

-- Brings the window to the front with everything in it (Panel.Raise); a click inside raises
-- it again once another window may have covered it.
function Workspace.Raise()
    if win then Panel.Raise(win.p) end
end

-- Closes the window. It lets the keys go at once and then fades out.
function Workspace.Close()
    Controls.ClosePopup()
    if not Workspace.IsOpen() then return end
    Workspace.GripStop()
    letKeysGo(win.p.frame)
    Spine.Release(win.spine)
    Daylight.EscapeShown(win.esc, false)
    ns.Moves.Frame(win.p.frame, false)
end

-- Escape: an open dropdown list closes first, then the preview's options, then a search clears, and the window stays, with its
-- stand-in back on the game's Escape list; else the window closes. Nothing here is protected, so it also runs
-- in a fight.
function Workspace.Escape()
    if not win then return end
    local list = Controls.PopupShown()
    if list then Controls.ClosePopup() end
    if list or win.options:Close() or win.search:Clear() then
        if Workspace.IsOpen() then Daylight.EscapeShown(win.esc, true) end
        return
    end
    Workspace.Close()
end

function Workspace.Toggle()
    if Workspace.IsOpen() then Workspace.Close() else Workspace.Open() end
end

-- Whether the window is open. One that fades out is closed.
function Workspace.IsOpen() return win ~= nil and ns.Passage.Shown(win.p.frame) end
function Workspace.Window() return win end

-- == Page helpers ==

-- Control makers bound to one component's settings, for a module's pages. o: store() (the
-- settings table), set(key, v) (writes and redraws the component), redraw(key) (draws key from
-- what is stored, as set does after its write; an undo runs it on a value put back past set's own
-- checks), track() (optional: notes which saved tables exist as a gesture starts and returns the
-- function that drops the empty ones it made), missing() (true while the settings
-- cannot be stored: controls disable in place), changed() (redraws the workspace),
-- defaults (the component's registered defaults: each bound control gets a reset mark).
-- Returns bind, slider, check, dropdown, stepper, action, fadeBind, fadeSlider, fadeCheck and
-- rows, as the meter's pages use them.
-- Whether key of store s shows no reset mark: a followed key while nothing is stored for it, so
-- a value the player set equal to its default still shows one (Layout.Touched); any other key
-- while it holds its default.
function Workspace.AtDefault(s, defaults, key)
    if Layout.Follows(s, key) then return not Layout.Touched(s, key) end
    return Layout.IsDefault(s, defaults, key)
end

local secretValue = rawget(_G, "issecretvalue") or function() return false end

-- A color as a new table of its three channels; anything else as it is.
local function color3(v)
    if type(v) == "table" then return { v[1], v[2], v[3] } end
    return v
end

-- A saved value as it is, a table copied whole. A secret table is never walked.
local function copyRaw(v)
    if type(v) ~= "table" or secretValue(v) then return v end
    local t = {}
    for k, x in next, v do t[k] = copyRaw(x) end
    return t
end

-- Whether two plain stored values are the same: numbers within 1e-9, colors by channel.
local function sameRaw(a, b)
    if secretValue(a) or secretValue(b) then return false end
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-9 end
    if type(a) == "table" and type(b) == "table" then
        for i = 1, 3 do
            local x, y = a[i], b[i]
            if type(x) ~= "number" or type(y) ~= "number" or math.abs(x - y) > 1e-9 then return false end
        end
        return true
    end
    return type(a) ~= "table" and a == b
end

-- The profile a gesture belongs to: Daylight UI points the plugin's db at a new table when its
-- profile is replaced or switched.
local function profile() return ns.mod and ns.mod.db end

-- Binders holding values a gesture drew into a detached copy, each with its flush: at the
-- gesture's end each stores what changed (Workspace.Binder's write).
local drawnInto = {}
Controls.OnGestureEnd(function()
    local list = drawnInto
    drawnInto = {}
    for flush in pairs(list) do Daylight.Run(flush) end
end)

-- == Undo for settings outside a binder (Controls o.keep) ==
--
-- Each notes what is saved as a gesture starts; its undo saves exactly that again, runs after()
-- and says whether it is back.

local function undoing(back, after)
    if not back then return nil end
    return { undo = function()
        local ok = back()
        if after then after() end
        return ok
    end }
end

-- The reset mark of one of PenUltimate UI's own settings that get() reads and set(v) saves. default is as it is written, and a color at its
-- default reads as the color preset's (Palette.Read).
function Workspace.OwnReset(default, get, set)
    return {
        isDefault = function()
            local v = get()
            return sameRaw(v, default) or sameRaw(v, ns.Palette.Of(default))
        end,
        run = function() set(copyRaw(default)) end,
    }
end

-- One of PenUltimate UI's own module settings (Daylight.SetOwn). The undo writes only into the table
-- the gesture began on, so a profile replaced under it keeps its own.
function Workspace.OwnKeep(path, after)
    local function holder()
        local t, last = ns.mod and ns.mod.db, nil
        for part in path:gmatch("[^%.]+") do
            if last then t = t[last] end
            if type(t) ~= "table" or secretValue(t) then return nil end
            last = part
        end
        return t, last
    end
    return function()
        local at, key = holder()
        if not at then return nil end
        local raw = rawget(at, key)
        if secretValue(raw) then return nil end
        raw = copyRaw(raw)
        return undoing(function()
            if holder() ~= at then return false end
            return Daylight.SetOwn(path, copyRaw(raw))
        end, after)
    end
end

-- One of Daylight UI's settings.
function Workspace.SettingKeep(scope, path)
    return function() return undoing(Daylight.KeepSetting(scope, path), Workspace.Refresh) end
end

-- The own scale of the mover keyOf() names.
function Workspace.ScaleKeep(keyOf, after)
    return function() return undoing(Daylight.Mover.KeepScale(keyOf()), after) end
end

-- One source tag (Binder's B.source) for a control that holds several linked keys: "Local" while any of them is.
function Workspace.JoinSources(list)
    if #list == 0 then return nil end
    return {
        state = function()
            local all
            for _, s in ipairs(list) do
                local now = s.state()
                if now == "local" then return now end
                all = all or now
            end
            return all
        end,
        use = function()
            for _, s in ipairs(list) do s.use() end
        end,
    }
end

-- A binder on the settings of module id (Links.MODULES). before (optional) runs ahead of each write. B.key(key)
-- gives what a control of key takes: get, set, its reset mark, its undo and its source tag.
function Workspace.ModuleBinder(id, changed, before)
    local function settings() return ns.Links.Module(id) end
    local B = Workspace.Binder({ link = id, defaults = ns.DEFAULTS[id], changed = changed,
        store = function() return settings() or ns.DEFAULTS[id] end, missing = function() return settings() == nil end,
        read = function(key) return ns.Get(id .. "." .. key) end,
        set = function(key, v)
            if before then before() end
            if v == nil and not ns.Links.Of(id, key) then v = copyRaw(ns.DEFAULTS[id][key]) end
            return Daylight.SetOwn(id .. "." .. key, v)
        end,
        redraw = function(key) ns.Links.Tell(id, key) end })
    function B.key(key)
        local get, set = B.bind(key)
        local reset = B.reset(key)

        -- A stored secret, or a value the setting cannot have, shows as the default, so it has no reset mark.

        function reset.isDefault()
            local t = settings()
            local v = t and ns.Links.Held(id, t, key)
            return ns.Links.Whole(v, v) == nil
        end
        return get, set, reset, B.keep(key), B.source(key)
    end
    return B
end

function Workspace.Binder(o)
    local Controls = ns.Controls
    local st, missing, changed = o.store, o.missing, o.changed

    -- o.edit gives the table a write goes into, when it differs from the one reads come from (a
    -- unit's detached settings before its store is filled); o.raw the saved table itself, read
    -- without filling it. A binder with o.edit needs o.raw: a gesture only looks at the saved
    -- table until it commits, so opening and cancelling writes nothing.
    assert(o.raw or not o.edit, "Workspace.Binder: o.edit needs o.raw")
    local edit = o.edit or st
    local saved = o.raw or edit

    -- o.stored gives the saved table of a binder whose reads come from a view rebuilt at each
    -- write (Party): the gesture notes and restores what is stored there, and a key stored
    -- nowhere stays stored nowhere. Before anything is stored it reads as one empty table.
    -- o.storedId names which saved table that is when the table itself changes under a gesture
    -- (Raid's first write splits the sizes into their own tables).
    local none = {}
    local source = o.stored or o.raw
    if source then saved = function() return source() or none end end

    -- A gesture belongs to the profile it began in and the saved settings it began on: the ones
    -- with its id, the same table, or, begun with none saved, the one that profile has made since.
    local function home(t) return { profile = profile(), id = o.storedId and o.storedId(), t = t } end
    local function atHome(h)
        if profile() ~= h.profile then return false end
        if o.storedId then return o.storedId() == h.id end
        return h.t == none or saved() == h.t
    end
    local B = { store = st, missing = missing }

    -- Tells the previews which setting the player changed last, before it is drawn.
    local function edited(key)
        if ns.WorkspacePreview then ns.WorkspacePreview.Edited(key) end
    end

    -- Whether table t is the saved store itself, not a detached copy of it. Without o.raw reads
    -- and writes share one table.
    local function isSaved(t) return not o.raw or t == o.raw() end

    -- The table reads come from. With o.raw that is a detached copy until the store is filled.
    local view = o.raw and st or edit

    -- Stores key's value v through the component's set. While a gesture runs (Controls.Gesturing)
    -- on a detached copy, no live frame draws from the store (a live frame fills it), so v is
    -- drawn into the copy for the Settings Preview, and the gesture's end stores each key that
    -- changed (flush): a gesture that ends where it began leaves the saved store as it was. Its
    -- start is the stored value or the value the copy read then (a default from its metatable).
    -- A drawn value belongs to the profile it was drawn in, and a later value replaces it, stored
    -- or drawn into another copy.
    local pending
    local function pendingId(key, sub) return sub and key .. "\0" .. sub or key end
    local function flush()
        local p = pending
        pending = nil
        if not p then return end
        local wrote = false
        for _, e in pairs(p) do
            local now = rawget(e.t, e.key)
            rawset(e.t, e.key, e.raw)
            if profile() == e.profile and not missing() and not sameRaw(now, e.raw) and not sameRaw(now, e.read) then
                e.put(now)
                wrote = true
            end
        end
        if wrote then changed() else Workspace.Preview() end
    end

    -- Puts key's drawn value back and forgets it, so the flush does not store it, whichever table
    -- is the store by then.
    local function unpend(key, sub)
        local id = pendingId(key, sub)
        local p = pending and pending[id]
        if not p then return end
        rawset(p.t, p.key, p.raw)
        pending[id] = nil
    end

    -- draw is that part: false when v belongs in the store now. sub names a field of the table
    -- under key (a fade's), put stores the value at the gesture's end.
    local function draw(key, v, sub, put)
        edited(key)
        local t = o.raw and Controls.Gesturing() and view() or nil
        if t and isSaved(t) then t = nil end
        if t and sub then t = rawget(t, key) end
        if type(t) ~= "table" then t = nil end
        local at, id = sub or key, pendingId(key, sub)

        -- Reads moved to the store, or to another copy of it, since this key's last value.
        if pending and pending[id] and pending[id].t ~= t then unpend(key, sub) end
        if not t then return false end
        pending = pending or {}
        if not pending[id] then
            pending[id] = { t = t, key = at, raw = copyRaw(rawget(t, at)), read = copyRaw(t[at]),
                profile = profile(), put = put or function(x) o.set(key, x) end }
        end
        rawset(t, at, copyRaw(v))
        drawnInto[flush] = true
        return true
    end

    -- The links of these settings (Links.lua): o.link is their store id, or gives the id of the
    -- one shown now (a raid size). o.own gives the saved table for a component whose reads come
    -- from a view: its follow marks are there.
    local Links = ns.Links
    local function linkId()
        if type(o.link) == "function" then return o.link() end
        return o.link
    end
    local owned = o.own or edit

    -- A picked color's source goes with it (Links.Carried), after it: until the color is there the
    -- source reads the same value from the global one.
    local function write(key, v)
        local source, value
        if type(v) == "table" then source, value = Links.Carried(linkId(), st(), key) end
        if not draw(key, v) and o.set(key, v) == false then return end
        if source and not draw(source, value) then o.set(source, value) end
    end
    B.draw, B.write, B.edited = draw, write, edited

    -- A linked key's source tag: "Global" or "Local", and "Use global", which removes only this
    -- key's own value, and its pair's (Links.UseGlobal), through the component's set. Nil for a key with no link. keyOf may be a
    -- function (the selected text's key): its keys are all linked or none is, unless some says that some
    -- are, and the tag then shows while the key it gives has a link.
    function B.Linked(key) return Links.Of(linkId(), key) ~= nil end
    function B.source(keyOf, some)
        local function now() return type(keyOf) == "function" and keyOf() or keyOf end
        if not some and not Links.Of(linkId(), now()) then return nil end
        return {
            state = function()
                if missing() then return nil end
                return Links.Source(linkId(), st(), now())
            end,
            use = function()
                if missing() then return end
                local key = now()
                edited(key)
                Links.UseGlobal(linkId(), owned(), key, function(k) return o.set(k, nil) end)
                changed()
            end,
        }
    end

    -- The footer's Follow global and Reset section for a tab, or nil when the store has no
    -- sections: Follow global removes the linked values of the sections that have any; Reset
    -- section removes every value the sections hold. only names the one section the tab shows (every
    -- one when left out), and why the reason both rest while the links take no edit (Links.Editable).
    -- A component with o.own draws once at the end, any other after each key.
    function B.actions(only, why)
        local sections, linked = Links.Sections(linkId(), only)
        if #sections == 0 then return nil end
        local function rests() return not Links.Editable(linkId(), st()) end
        local function action(list, run, desc)
            return { desc = desc, disabled = function() return missing() or rests() end,
                reason = function() if not missing() and rests() then return why end end,
                run = function()
                    local t = owned()
                    local function reset(k)
                        if not o.own then
                            local own = o.defaults and not Links.Of(linkId(), k) and not Layout.Follows(st(), k)
                            if own then return o.set(k, Layout.Default(st(), o.defaults, k)) end
                            return o.set(k, nil)
                        end
                        t[k] = nil
                    end
                    for _, sec in ipairs(list) do run(linkId(), t, sec.id, reset) end
                    if o.own and t then o.redraw() end
                    changed()
                end }
        end
        return {
            follow = #linked > 0 and action(linked, Links.FollowSection, "Remove this page's own " .. Links.Titles(linked)
                .. " values for the settings Global appearance holds, so they follow it.") or nil,
            reset = action(sections, Links.ResetSection, "Put every " .. Links.Titles(sections)
                .. " setting on this page back to its default."),
        }
    end

    -- A gesture's key: keyOf, or what the function keyOf gives (a selected text's key).
    local function keyNow(keyOf)
        local key = type(keyOf) == "function" and keyOf() or keyOf
        if type(key) ~= "string" then return nil end
        return key
    end

    -- Where entry e of a gesture is in settings t: its table and key, or nil.
    local function slot(t, e)
        if not e.sub then return t, e[1] end
        local s = rawget(t, e[1])
        if type(s) ~= "table" or secretValue(s) then return nil end
        return s, e.sub
    end

    -- A gesture (Controls o.keep and o.hold) on the keys writes() gives as it starts: a list of
    -- { key, value }, value a constant, or nil for the value itself (a Solid picker stores its
    -- color and its source). An entry's sub names a field of the table under key. The gesture is
    -- bound to those keys and the saved table then, so a later selection or another profile is
    -- never written.
    --   keep() notes each key's stored value; undo() stores exactly those again, past the set's
    --   checks (nothing stored stays nothing stored, a value out of range stays itself), drops a
    --   table the gesture made, and redraws each key. It says whether they are back.
    --   hold() gives { get, set }: set(v) stores a value through the component's set.
    function B.gesture(writes)
        assert(o.redraw, "Workspace.Binder: a gesture's undo needs o.redraw")
        local function begin()
            if missing() then return nil end
            local list, t = writes(), saved()
            if type(list) ~= "table" or #list == 0 or type(t) ~= "table" then return nil end
            for _, e in ipairs(list) do
                if type(e[1]) ~= "string" then return nil end
            end
            return list, t, home(t)
        end
        local function valueOf(e, v)
            if e[2] ~= nil then return e[2] end
            return color3(v)
        end
        local function keep()
            local list, t, h = begin()
            if not list then return nil end
            local copy = view()
            local detached = not isSaved(copy)
            local from = detached and copy or t
            local raws = {}
            for i, e in ipairs(list) do
                local at, key = slot(from, e)
                local raw
                if at then raw = rawget(at, key) end
                if secretValue(raw) then return nil end
                raws[i] = copyRaw(raw)
            end
            local drop = o.track and o.track()
            local g = {}
            function g.undo()
                for _, e in ipairs(list) do
                    edited(e[1])
                    unpend(e[1], e.sub)
                end
                if missing() or not atHome(h) then return false end
                local now = saved()

                -- A detached copy draws nothing live, so only the saved table's keys redraw.

                local loose = detached and view() == copy
                local into = loose and copy or now
                local back = {}
                for i, e in ipairs(list) do
                    local at, key = slot(into, e)
                    if at and not (type(raws[i]) == "nil" and type(rawget(at, key)) == "nil") then
                        if at == none then return false end
                        rawset(at, key, copyRaw(raws[i]))
                        if not e.sub then back[#back + 1] = e[1] end
                    end
                end
                if drop then drop() end
                if not loose then
                    for _, key in ipairs(back) do o.redraw(key) end
                end
                changed()
                return true
            end
            return g
        end
        local function hold()
            local list, _, h = begin()
            if not list then return nil end
            return {
                get = function() return o.read and o.read(list[1][1]) or st()[list[1][1]] end,
                set = function(v)
                    if missing() or not atHome(h) then return end
                    for _, e in ipairs(list) do write(e[1], valueOf(e, v)) end
                    changed()
                end,
            }
        end
        return keep, hold
    end

    -- The gesture of one key, keyOf or what the function keyOf gives (a selected text's key). Its
    -- undo covers the source a pick stores beside it (write).
    function B.keep(keyOf)
        return (B.gesture(function()
            local key = keyNow(keyOf)
            if not key then return nil end
            local source = Links.Carried(linkId(), st(), key)
            return { { key }, source and { source } or nil }
        end))
    end
    function B.hold(keyOf)
        return select(2, B.gesture(function()
            local key = keyNow(keyOf)
            return key and { { key } } or nil
        end))
    end

    -- The undo of a fade field: key in the table under area ("fade" when not given).
    function B.fadeKeep(key, area)
        return (B.gesture(function() return { { area or "fade", sub = key } } end))
    end

    -- A key's reset mark: a followed key loses its stored value and follows its default again,
    -- any other key takes its default back, through the component's own set (ledger 1.9ai).
    function B.reset(key)
        if not o.defaults then return nil end
        return {
            isDefault = function() return missing() or Workspace.AtDefault(st(), o.defaults, key) end,
            run = function()
                if missing() then return end
                local s, v = st(), nil
                if not Layout.Follows(s, key) then v = Layout.Default(s, o.defaults, key) end
                edited(key)
                o.set(key, v)
                changed()
            end,
        }
    end

    -- A fade setting's reset mark (the fade table is filled, never followed).
    function B.fadeReset(key)
        if not (o.defaults and o.defaults.fade) then return nil end
        return {
            isDefault = function() return missing() or st().fade[key] == o.defaults.fade[key] end,
            run = function()
                if missing() then return end
                edited("fade")
                edit().fade[key] = o.defaults.fade[key]
                changed()
            end,
        }
    end

    -- A control bound to the component's setting key; scale 100 shows a 0-1 value as %.
    -- key's value for a control: a secret value reads as its default, so no control does
    -- arithmetic on it or compares it. o.read gives it for a store whose table can hold what the
    -- setting cannot.
    local function read(key)
        local v
        if o.read then v = o.read(key) else v = st()[key] end
        if not secretValue(v) then return v end
        if o.defaults then return Layout.Default(st(), o.defaults, key) end
        return nil
    end

    function B.bind(key, scale)
        local function get()
            local v = read(key)
            if scale and type(v) == "number" then return v * scale end
            return v
        end
        return get,
            function(v)
                if missing() then return end
                write(key, scale and v / scale or v)

                -- A held slider's preview draws this key's change alone (Workspace.HeldKey).
                Workspace.Changed(key, changed)
            end
    end

    function B.slider(label, key, lo, hi, step, scale, desc)
        local get, set = B.bind(key, scale)
        return function(parent)
            return Controls.Slider(parent, { label = label, desc = desc, min = lo, max = hi, step = step or 1, get = get, set = set,
                unit = scale == 100 and "%" or nil, keep = B.keep(key), disabled = missing, reset = B.reset(key), source = B.source(key) })
        end
    end

    function B.check(label, key)
        local get, set = B.bind(key)
        return function(parent)
            return Controls.Check(parent, { label = label, get = get, set = set, disabled = missing, reset = B.reset(key),
                source = B.source(key) })
        end
    end

    function B.dropdown(label, key, choices)
        local get, set = B.bind(key)
        return function(parent)
            return Controls.Dropdown(parent, { label = label, get = get, set = set, choices = choices, disabled = missing,
                reset = B.reset(key), source = B.source(key) })
        end
    end

    -- A choice drawn as a Transfer Seal (plan 2.4's segmented rows), bound as a dropdown is.
    function B.seal(label, key, choices)
        local get, set = B.bind(key)
        return function(parent)
            return Controls.Seal(parent, { label = label, get = get, set = set, choices = choices, disabled = missing,
                reset = B.reset(key), source = B.source(key) })
        end
    end

    function B.stepper(label, key, lo, hi)
        local get, set = B.bind(key)
        return function(parent)
            return Controls.Stepper(parent, { label = label, min = lo, max = hi, step = 1, get = get, set = set,
                keep = B.keep(key), disabled = missing, reset = B.reset(key) })
        end
    end

    function B.action(label, run, primary)
        return function(parent)
            return Controls.Action(parent, { label = label, alignBelowLabel = true, disabled = missing,
                primary = primary, run = function() run(); changed() end })
        end
    end
    function B.primaryAction(label, run) return B.action(label, run, true) end

    -- The fade settings live in a table under the component's settings.
    function B.fadeBind(key, scale)
        local function get() local v = st().fade[key]; return scale and v * scale or v end
        return get,
            function(v)
                if missing() then return end
                local function put(x) edit().fade[key] = x end
                v = scale and v / scale or v
                if not draw("fade", v, key, put) then put(v) end
                changed()
            end
    end

    function B.fadeSlider(label, key, lo, hi, step, scale)
        local get, set = B.fadeBind(key, scale)
        return function(parent)
            return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step, get = get, set = set,
                unit = scale == 100 and "%" or nil, keep = B.fadeKeep(key), reset = B.fadeReset(key),
                disabled = function() return missing() or st().fade.mode == "never" end })
        end
    end

    function B.fadeCheck(label, key, needs)
        local get, set = B.fadeBind(key)
        return function(parent)
            return Controls.Check(parent, { label = label, get = get, set = set, reset = B.fadeReset(key),
                disabled = function() return missing() or st().fade.mode == "never" or (needs and not st().fade[needs]) end })
        end
    end

    -- Builds a page's grid rows from a spec: { "Section title", { make, make, make }, ... }. A
    -- title may be a function, for a heading that follows the settings; { note = text } is a line of
    -- text in the card. Rows before the first title get a card with no heading (loose).
    function B.rows(spec)
        return function(page)
            local out = {}
            if type(spec[1]) == "table" then out[1] = { section = Controls.Section(page.child, {}), loose = true } end
            for _, entry in ipairs(spec) do
                if type(entry) == "string" or type(entry) == "function" then
                    out[#out + 1] = { section = Controls.Section(page.child, { title = entry }) }
                elseif entry.note then
                    out[#out + 1] = { note = Controls.Note(page.child, { text = entry.note }) }
                else
                    local list = {}
                    for i = 1, 3 do
                        local c = entry[i] and entry[i](page.child)
                        if c then list[#list + 1] = c end
                    end
                    if #list > 0 then
                        for i = #list + 1, 3 do list[i] = false end
                        out[#out + 1] = { controls = list }
                    end
                end
            end
            return out
        end
    end

    return B
end

-- Stored value v draws something: a number over 0. A secret one is never compared.
function Workspace.Over0(v) return not secret(v) and type(v) == "number" and v > 0 end

-- A control made by make, shown only while on() holds: one that would change nothing takes no row.
function Workspace.ShownWhen(on, make)
    return function(parent)
        local c = make(parent)
        local hidden = c.o.hidden
        c.o.hidden = function() return not on() or hidden ~= nil and hidden() end
        return c
    end
end

-- Every row of a page's rows, shown only while on() holds. A card with no row left is not drawn.
function Workspace.ShownRows(on, list)
    local out = {}
    for i, row in ipairs(list) do
        out[i] = row
        if type(row) == "table" then
            out[i] = {}
            for k, make in ipairs(row) do out[i][k] = Workspace.ShownWhen(on, make) end
        end
    end
    return out
end

-- Whether the prediction layers of note draw: your own heals while All units gives them one color, heal absorbs while
-- its switch is on.
function Workspace.PredictionOn(note)
    if note == "yours" then return ns.Daylight.Setting("UnitFrames", "colors.ownHealPaint") == "custom" end
    if note == "healAbsorbs" then return ns.Daylight.Setting("UnitFrames", "colors.healAbsorbs") == true end
    return true
end
local LAYERS = { heals = { "predictHeals" }, ownHeals = { "predictHeals", "yours" }, healAbsorbs = { "predictHeals", "healAbsorbs" },
    absorbs = { "predictAbsorbs" }, overshield = { "predictAbsorbs" } }

-- == What a group's rows wait for ==

-- Parts of a layer that draw without it.
local ALONE = { alpha = true, on = true, count = true, fillAlpha = true, grain = true }
local ROWS = { buff = true, debuff = true, cc = true, private = true }

-- Whether an icon row of settings s shows times, at anchor at when given.
local function timed(s, at)
    for _, kind in ipairs({ "buff", "debuff", "cc" }) do
        local anchor = s[kind .. ".anchor"] or "center"
        if Workspace.Over0(s[kind .. ".count"]) and s[kind .. ".timer"] ~= false and (not at or anchor == at) then return true end
    end
    return false
end

-- Whether setting key of the Party's or a raid's settings s (specs: their kinds) changes anything as they stand: a layer's
-- color, size and place wait for its opacity, its opacity for its size, and a part with a switch for that switch.
function Workspace.Draws(specs, s, key)
    local over = Workspace.Over0
    if key:find("^cast") and key ~= "cast.on" and specs["cast.on"] and s["cast.on"] ~= true then return false end
    if key == "auras.join" then
        for _, kind in ipairs({ "buff", "debuff" }) do
            if not over(s[kind .. ".count"]) or s[kind .. ".anchor"] ~= "tile" then return false end
        end
        return true
    end
    if key == "castFace.stop" then
        for _, state in ipairs(ns.PlayerTiming.STATES) do
            local color = ns.PlayerTiming.STATE_GROUP[state] .. ".color"
            local a, m, z = s[color .. 1], s[color .. 2], s[color .. 3]
            for i = 1, 3 do if a[i] ~= m[i] or m[i] ~= z[i] then return true end end
        end
        return false
    end
    if key == "auraInk.debuffTime" then return s["debuff.timer"] == true and over(s["debuff.count"]) end
    if key == "auraInk.buffTime" then return over(s["buff.count"]) end
    if key == "auraPaper.color" or key == "auraPaper.alpha" then return timed(s) end
    if key == "auraPaper.tag" or key == "auraPaper.text" then return timed(s, "tile") end
    local g, part = key:match("^(.+)%.([^.]+)$")
    if not g then return true end
    if g == "predict" then
        local l = LAYERS[(part:gsub("Alpha$", ""))]
        if not l then return s.predictHeals == true or part == "source" and s.predictAbsorbs == true end
        return s[l[1]] == true and Workspace.PredictionOn(l[2]) and (part:find("Alpha$") ~= nil or over(s[key .. "Alpha"]))
    end
    if g == "auraEdge" and not over(s["buff.count"]) then return false end
    if g == "stripe" then return over(s["fill.grain"]) end
    if g == "rail.divider" and s["rail.level.on"] ~= true then return false end
    if part == "dark" then return s[g .. ".source"] == "classdark" end
    if specs[g .. ".shadow"] and part:find("^shadow.") then
        if s[g .. ".shadow"] ~= true then return false end
        if part ~= "shadowAlpha" and not over(s[g .. ".shadowAlpha"]) then return false end
    end
    if part ~= "on" and specs[g .. ".on"] == "switch" and s[g .. ".on"] ~= true then return false end
    if ROWS[g] then
        local n, at = s[g .. ".count"], s[g .. ".anchor"]
        if part ~= "count" and not over(n) then return false end
        if part == "color" then return over(s[g .. ".wellAlpha"]) end
        if part == "side" then return at == "tile" end
        if part == "gap" then return at ~= "center" and at ~= "corner" end
        if (g == "cc" or g == "private") and (part == "grow" or part == "spacing") then return n > 1 end
    end
    if g == "dispel" and part ~= "size" then return true end
    local function none(k)
        local spec = specs[k]
        return type(spec) == "table" and spec.lo == 0 and not over(s[k])
    end
    local faint, thin = none(g .. ".alpha"), none(g .. ".size")
    if part == "on" and faint then return s[key] ~= true end
    if part == "alpha" then return not thin or faint end
    return ALONE[part] or not faint and (part == "size" or not thin)
end

-- == The body material's settings (Style.MATERIAL_PROPS) ==

-- Labels, choices, sections and tooltips for the material's settings, by name. Wording for the
-- ghost's style is Daylight UI's (Options.lua v2.8.4 colors.ghostDrain); the background's is the
-- owner's (2026-12-12). The blurred fill at the fill's edge is the internal vibrancy (Study 028;
-- its keys stay glow.*), the halo around the body the bloom.
Workspace.MATERIAL_LABELS = {
    cut = "Angle size (px)", tail = "Other end's angle (px)", mode = "Fill", source = "Fill colors", custom = "Custom fill color",
    custom2 = "Gradient end color", dark = "Dark fill color", both1 = "Three colors start",
    both2 = "Three colors middle", bothAt = "Three colors middle at %", low = "Low health", mid = "Half health",
    high = "Full health",
    ["missing.color"] = "Health background color", ["missing.alpha"] = "Health background opacity",
    ["ghost.on"] = "Ghost", ["ghost.color"] = "Ghost color", ["ghost.alpha"] = "Ghost opacity",
    ["ghost.delay"] = "Ghost wait", ["ghost.style"] = "Ghost goes by",
    ["glow.strength"] = "Vibrancy %", ["glow.source"] = "Vibrancy color",
    ["glow.custom"] = "Custom vibrancy color",
    ["bloom.alpha"] = "Bloom opacity", ["bloom.softness"] = "Bloom softness (px)", ["bloom.spread"] = "Bloom spread (px)",
    ["bloom.source"] = "Bloom color", ["bloom.custom"] = "Custom bloom color", ["bloom.saturation"] = "Bloom saturation",
    ["shadow.alpha"] = "Shadow opacity", ["shadow.color"] = "Shadow color", ["shadow.softness"] = "Shadow softness (px)",
    ["shadow.spread"] = "Shadow spread (px)", ["shadow.x"] = "Shadow X (px)", ["shadow.y"] = "Shadow Y (px)",
    ["fill.texture"] = "Bar texture", ["texture.kind"] = "Texture", ["texture.grainAlpha"] = "Grain opacity",
    ["identity.kind"] = "Class line", ["identity.source"] = "Class line color",
    ["identity.custom"] = "Custom class line color", ["identity.alpha"] = "Class line opacity",
    ["identity.weight"] = "Class line thickness (px)",
    ["tone.source"] = "Dots color", ["tone.custom"] = "Custom dots color", ["tone.alpha"] = "Dots opacity",
    ["tone.pitch"] = "Dots spacing (px)", ["fade.alpha"] = "Lost health dots opacity",
    ["fade.width"] = "Lost health dots width (px)",
    ["shine.color"] = "Shine color", ["shine.alpha"] = "Shine opacity", ["shine.size"] = "Shine size (px)",
    ["shine.y"] = "Shine distance from the top (px)",
    ["slant.color"] = "End line color", ["slant.alpha"] = "End line opacity", ["slant.size"] = "End line size (px)",
    ["keyline.color"] = "Outer line color", ["keyline.alpha"] = "Outer line opacity", ["keyline.size"] = "Outer line size (px)",
    ["plate.color"] = "Offset print color", ["plate.alpha"] = "Offset print opacity",
    ["plate.x"] = "Offset print X (px)", ["plate.y"] = "Offset print Y (px)",
    ["border.source"] = "Border color", ["border.color"] = "Custom border color", ["border.alpha"] = "Border opacity", ["border.size"] = "Border thickness (px)",
    ["border.damageFlash"] = "Damage flash", ["border.healFlash"] = "Healing flash", ["border.hitColor"] = "Hit flash color",
    ["border.hitSize"] = "Hit flash thickness (px)", ["border.hitFade"] = "Hit flash fade (ms)",
    ["border.healColor"] = "Heal flash color", ["border.healFade"] = "Heal flash fade (ms)",
}
Workspace.MATERIAL_CHOICES = {
    mode = { { "solid", "Solid" }, { "chromatic", "Gradient" }, { "dark", "Dark" }, { "both", "Three colors" }, { "value", "By health" } },
    source = { { "class", "Class colors" }, { "custom", "Custom colors" } },
    ["ghost.style"] = { { "drain", "Draining down" }, { "fade", "Fading out" } },
    ["glow.source"] = { { "auto", "Fill's end color" }, { "custom", "Custom color" } },
    ["bloom.source"] = { { "auto", "Class color" }, { "custom", "Custom color" } },
    ["tone.source"] = { { "auto", "Automatic" }, { "custom", "Custom color" } },
    ["border.source"] = { { "class", "Class color" }, { "custom", "Custom color" } },
    ["texture.kind"] = { { "grain", "Grain" }, { "smooth", "Smooth" } },
    ["identity.kind"] = { { "underline", "Underline" }, { "spine", "Spine" }, { "none", "None" } },
    ["identity.source"] = { { "auto", "Automatic" }, { "cream", "Cream" }, { "custom", "Custom color" } },
}
Workspace.MATERIAL_SECTIONS = { health = "Fill", missing = "Background", ghost = "Ghost", glow = "Vibrancy",
    bloom = "Bloom", shadow = "Shadow", texture = "Texture", identity = "Class line",
    dots = "Printed dots", shine = "Shine", slant = "End line", keyline = "Outer line", plate = "Offset print", border = "Border" }
Workspace.MATERIAL_SECTION_OF = { cut = "Angle", tail = "Angle" }
Workspace.MATERIAL_TIPS = {
    cut = "The angle cut off the bar's top left end. 0 is square.",
    tail = "The angle cut off the bar's other end. 0 is square.",
    source = "The fill's colors: the class's, or your own. Your own is also where a gradient starts.",
    ["missing.alpha"] = "How solid the empty part of the health bar is. Lower lets the world show through it.",
    ["glow.strength"] = "A soft blur of the fill inside the bar, seen past the fill's edge. 0 draws none.",
    ["bloom.alpha"] = "The soft halo around the whole bar. It stays at zero health. 0 draws none.",
    ["bloom.softness"] = "How far the halo fades out: the blur's size. 0 draws none.",
    ["bloom.spread"] = "How far the halo grows past the bar before it fades.",
    ["bloom.source"] = "The halo's color: the start of your health colors, or your own.",
    ["bloom.saturation"] = "How colorful the halo is. 0 is gray at the same brightness.",
    ["shadow.alpha"] = "A soft shadow behind the bar. 0 draws none.",
    ["shadow.softness"] = "How far the shadow fades out: the blur's size. 0 draws none.",
    ["shadow.spread"] = "How far the shadow grows past the bar before it fades.",
    ["shadow.y"] = "Moves the shadow up. Below 0 moves it down.",
    ["tone.source"] = "Automatic prints dark dots, and warm ones on a bright class.",
    ["tone.alpha"] = "The printed dots over the lower part of the fill. 0 draws none.",
    ["fade.alpha"] = "The dots past the end of the fill. 0 draws none.",
    ["shine.alpha"] = "The light line near the top of the fill. 0 draws none.",
    ["slant.alpha"] = "The ink line along the end of the fill. 0 draws none.",
    ["keyline.alpha"] = "The line outside the border. 0 draws none.",
    ["plate.alpha"] = "A flat color printed out of place under the bar. 0 draws none.",
    ["plate.y"] = "Moves the print up. Below 0 moves it down.",
    ["border.source"] = "The border's color: the start of your health colors, or your own.",
    ["border.damageFlash"] = "Flashes the border when the unit takes damage.",
    ["border.healFlash"] = "Flashes the border when the unit is healed.",
    ["border.hitFade"] = "How long the hit flash takes to fade back to the border. 0 draws no flash.",
    ["border.healFade"] = "How long the heal flash takes to fade back to the border. 0 draws no flash.",
}

-- What a material dropdown shows for a stored value, by name: every source of the
-- health color but "custom" draws the class pair.
Workspace.MATERIAL_SHOW = { source = function(v) return v == "custom" and "custom" or "class" end }

-- When a material row shows, by name: get(name) reads another of the material's settings. A row that would change nothing
-- now is not on the page: a layer's details while the layer is at 0 or off, a custom color while its source is another,
-- and the colors of a fill that is not picked.
local function drawn(key) return function(get) return Workspace.Over0(get(key)) end end
local function switched(key) return function(get) return get(key) ~= false end end
local function filled(mode) return function(get) return get("mode") == mode end end
local function paired(get) return get("mode") ~= "dark" and get("mode") ~= "value" end
local function also(on, source) return function(get) return on(get) and get(source) == "custom" end end
local function line(get) return get("identity.kind") ~= "none" and Workspace.Over0(get("identity.alpha")) end
Workspace.MATERIAL_WHEN = {
    source = paired, custom = also(paired, "source"),
    custom2 = function(get) return get("source") == "custom" and get("mode") == "chromatic" end,
    dark = filled("dark"), both1 = filled("both"), both2 = filled("both"), bothAt = filled("both"),
    low = filled("value"), mid = filled("value"), high = filled("value"),
    ["glow.source"] = drawn("glow.strength"), ["glow.custom"] = also(drawn("glow.strength"), "glow.source"),
    ["texture.grainAlpha"] = function(get) return get("texture.kind") == "grain" end,
    ["identity.alpha"] = function(get) return get("identity.kind") ~= "none" end, ["identity.weight"] = line, ["identity.source"] = line,
    ["identity.custom"] = also(line, "identity.source"),
    ["border.source"] = drawn("border.alpha"), ["border.color"] = also(drawn("border.alpha"), "border.source"), ["border.size"] = drawn("border.alpha"),
}
for switch, details in pairs({ ["ghost.on"] = "ghost.color ghost.alpha ghost.delay ghost.style",
    ["border.damageFlash"] = "border.hitColor border.hitSize border.hitFade", ["border.healFlash"] = "border.healColor border.healFade" }) do
    for name in details:gmatch("%S+") do Workspace.MATERIAL_WHEN[name] = switched(switch) end
end
for layer, details in pairs({ bloom = "softness spread source custom saturation", shadow = "color softness spread x y", tone = "source custom pitch",
    fade = "width", shine = "color size y", slant = "color size", keyline = "color size", plate = "color x y" }) do
    local on = drawn(layer .. ".alpha")
    for name in details:gmatch("%a+") do
        Workspace.MATERIAL_WHEN[layer .. "." .. name] = name == "custom" and also(on, layer .. ".source") or on
    end
end

-- A material slider's step: whole percent for a share, a tenth of a second for the wait, 5 ms
-- for a flash's fade, a quarter px for a stroke or a blur, whole steps otherwise.
local function materialStep(name, spec)
    if spec.lo == 0 and spec.hi == 1 then return 1, 100 end
    if name == "ghost.delay" then return 0.1 end
    if name == "tone.pitch" or name:find("%.[xy]$") and not name:find("^shadow") then return 0.5 end
    if name:find("Fade$") then return 5 end
    local low = name:lower()
    if low:find("size$") or low:find("weight$") or low:find("softness$") or low:find("spread$") then return 0.25 end
    return 1
end

-- Material keys drawn as a Transfer Seal (plan 2.4): the health color's source.
Workspace.SEALS = { ["health.source"] = true }

-- The material's rows for a module's page, through binder B (Workspace.Binder): a section per
-- layer, its controls in order, each bound to its key with its reset mark. prefix and layers name
-- the keys (Style.MaterialProps). o (optional): omit, a set of names drawn elsewhere on the page.
-- A row in Workspace.MATERIAL_WHEN shows only while its condition holds.
-- A consumer's own wording, by name, comes first: labels, choices and tips; labelPrefix starts
-- every other label. Ranges are the settings' own: 0 is in each range and hides its layer.
function Workspace.MaterialRows(B, prefix, layers, o)
    o = o or {}
    local Controls = ns.Controls
    local omit = o.omit or {}
    local labels, choiceOf, tips = o.labels or {}, o.choices or {}, o.tips or {}
    local function labelOf(name)
        if labels[name] then return labels[name] end
        local text = Workspace.MATERIAL_LABELS[name] or name
        if not o.labelPrefix then return text end
        return o.labelPrefix .. text:sub(1, 1):lower() .. text:sub(2)
    end
    local keyOf = {}
    for _, p in ipairs(ns.Style.MATERIAL_PROPS) do keyOf[p[1]] = (p.own and prefix or layers or "") .. p[1] end
    local function get(name)
        local v = B.store()[keyOf[name]]
        if not secret(v) then return v end
    end
    local out, row, section = {}, nil, nil
    for _, p in ipairs(ns.Style.MATERIAL_PROPS) do
        local name = p[1]
        if not omit[name] then
            local key = (p.own and prefix or layers or "") .. name
            local when = Workspace.MATERIAL_WHEN[name]
            local title = Workspace.MATERIAL_SECTION_OF[name] or Workspace.MATERIAL_SECTIONS[p[2]]
            if title ~= section then
                section = title
                out[#out + 1] = title
                row = nil
            end
            if not row or #row == 3 then
                row = {}
                out[#out + 1] = row
            end
            local spec, label = p[4], labelOf(name)
            local make
            if spec == "color" then
                make = function(parent)
                    local read = function()
                        local v = B.store()[key]
                        return type(v) == "table" and v or ns.Style.SWATCH_FALLBACK
                    end
                    local _, set = B.bind(key)
                    return Controls.Swatch(parent, { label = label, get = read, set = function(v) set({ v[1], v[2], v[3] }) end,
                        reset = B.reset(key), source = B.source and B.source(key), keep = B.keep and B.keep(key),
                        hold = B.hold and B.hold(key),
                        disabled = B.missing })
                end
            elseif spec == "switch" then
                make = function(parent)
                    local read, set = B.bind(key)
                    return Controls.Check(parent, { label = label, get = read, set = set, reset = B.reset(key),
                        source = B.source and B.source(key), disabled = B.missing })
                end
            elseif type(spec) == "table" and spec.lo then
                local step, scale = materialStep(name, spec)
                make = function(parent)
                    local read, set = B.bind(key, scale)
                    return Controls.Slider(parent, { label = label, min = spec.lo * (scale or 1), max = spec.hi * (scale or 1),
                        step = step, unit = scale == 100 and "%" or nil, get = read, set = set, keep = B.keep and B.keep(key),
                        reset = B.reset(key),
                        source = B.source and B.source(key), disabled = B.missing })
                end
            else
                local choices = choiceOf[name] or Workspace.MATERIAL_CHOICES[name] or {}
                local function list() return spec == "list" and ns.Media.BarChoices() or choices end
                local show = not choiceOf[name] and Workspace.MATERIAL_SHOW[name] or nil
                local build = Workspace.SEALS[key] and Controls.Seal or Controls.Dropdown
                make = function(parent)
                    local read, set = B.bind(key)
                    local shown = show and function() return show(read()) end or read
                    return build(parent, { label = label, get = shown, set = set,
                        choices = list, reset = B.reset(key), source = B.source and B.source(key),
                        disabled = B.missing })
                end
            end
            local tip = tips[name] or Workspace.MATERIAL_TIPS[name]
            local told = tip and function(parent)
                local c = make(parent)
                c.o.desc = tip
                return c
            end or make
            row[#row + 1] = when and Workspace.ShownWhen(function() return when(get) end, told) or told
        end
    end
    return out
end

-- == Daylight UI's settings, presented (docs/product.md 6.1) ==

-- Runs write (a Daylight UI write of the window's own) and redraws the page once after it: when
-- it took, or when the setting changed anyway.
local function writeOnce(write, ...)
    local outer, mine = writing, {}
    writing = mine
    local ok = write(...)
    writing = outer
    if ok or mine.changed then Workspace.Refresh() end
    return ok
end

-- The reset mark of one of Daylight UI's settings (ledger 1.9ai): shown while its row is off
-- Daylight UI's default (public API.IsDefault), reset through public me.ResetSetting, which
-- writes nothing else. A setting no row saves has no mark. path may be a function.
function Workspace.DaylightReset(scope, path)
    local function where() return type(path) == "function" and path() or path end
    return {
        isDefault = function() return Daylight.IsDefault(scope, where()) ~= false end,
        run = function()
            writeOnce(Daylight.ResetSetting, scope, where())
        end,
    }
end

-- The file of one of Daylight UI's bar texture choices, or nil for one that follows another setting.
local function theirBar(key)
    local pick = key == "daylight" and "lsm:" .. ns.Player.DAYLIGHT_OWN_BAR or ns.Player.DaylightBar(key)
    return pick and ns.Media.BarFile(pick) or nil
end

-- "scope.path" of each setting a page of PenUltimate UI's own presents, so the cards of Daylight UI's pages leave it out (WorkspaceTheirs.lua).
Workspace.Presented = {}

-- The control of src, a source of one of Daylight UI's settings, as Workspace.Consumed describes it: name(), info() (a row as
-- public API.SettingInfo gives it), set(v), keep() (its undo), default() and reset (a reset mark). o.tips: Daylight UI's own
-- words are its tooltip, at rest too.
local function presented(src, o)

    -- Inside one refresh of the control the row is read once.

    local memo, refreshing = nil, false
    local function info()
        if refreshing and memo ~= nil then return memo or nil end
        local v = src.info()
        if refreshing then memo = v or false end
        return v
    end
    local function get() local i = info(); return i and i.value end
    local function set(v)
        writeOnce(src.set, v)
    end
    local function off()
        local i = info()
        return i == nil or i.disabled == true or i.locked == true or (o.disabled ~= nil and o.disabled())
    end
    local function hidden()
        local i = info()
        return i ~= nil and i.hidden == true or src.gone ~= nil and src.gone()
    end
    local reset = src.reset
    local desc, reason = o.desc, o.reason
    if o.tips then
        desc = function() return (info() or {}).desc end
        reason = desc
    end
    local function keep()
        local back = src.keep()
        return undoing(back and function() return writeOnce(back) end)
    end

    local function make(parent)
        local i = info() or {}
        local kind = i.type or o.kind
        local fonts, bars = o.fonts or i.shows == "font", o.bars or i.shows == "bar"
        local label = (o.name or i.label or o.label or src.name()) .. (o.mark or "")
        if kind == "toggle" then
            return Controls.Check(parent, { label = label, get = function() return get() == true end, set = set,
                disabled = off, hidden = hidden, reset = reset, reason = reason, desc = desc })
        elseif kind == "dropdown" or kind == "ends" then     -- "ends": which way a bar's end leans
            return Controls.Dropdown(parent, { label = label, get = get, set = set, disabled = off, hidden = hidden,
                reset = reset, reason = reason, desc = desc,
                choices = function()
                    local out = {}
                    for _, c in ipairs((info() or {}).choices or {}) do
                        out[#out + 1] = { c.key, bars and ns.Media.TheirBarName(c.text) or c.text, bars and theirBar(c.key) or nil, fonts and c.key ~= "general" and c.key or nil }
                    end
                    return out
                end })
        elseif kind == "color" then
            return Controls.Swatch(parent, { label = label, get = function() return get() or Style.SWATCH_FALLBACK end,
                set = function(v) set({ v[1], v[2], v[3], i.alpha and (get() or v)[4] or nil }) end, disabled = off, hidden = hidden, reset = reset,
                keep = keep, reason = reason, desc = desc })
        end
        local scale = i.unit == "%" and 100 or 1
        if o.range then
            local function ends()
                local now = info() or i
                return o.range(now.min or 0, now.max or 1)
            end
            local function shown()
                local lo, hi = ends()
                return math.max(lo, math.min(hi, get() or 0))
            end
            local isDefault = reset.isDefault
            reset.isDefault = function() return isDefault() or shown() == src.default() end
            local lo, hi = ends()
            local c = Controls.Slider(parent, { label = label, min = lo * scale, max = hi * scale, step = (i.step or 1) * scale, unit = i.unit,
                disabled = off, hidden = hidden, reset = reset, reason = reason, desc = desc, keep = keep,
                get = function() return shown() * scale end, set = function(v) set(v / scale) end })
            local refresh = c.Refresh
            function c:Refresh(...)
                local from, to = ends()
                self.o.min, self.o.max = from * scale, to * scale
                refresh(self, ...)
            end
            return c
        end
        return Controls.Slider(parent, { label = label, min = (i.min or 0) * scale, max = (i.max or 1) * scale,
            step = (i.step or 1) * scale, unit = i.unit, disabled = off, hidden = hidden, reset = reset, reason = reason, desc = desc,
            keep = keep, onRelease = i.onRelease, get = function() return (get() or 0) * scale end, set = function(v) set(v / scale) end })
    end
    return function(parent)
        local c = make(parent)
        local refresh = c.Refresh
        function c:Refresh(...)
            refreshing, memo = true, nil
            refresh(self, ...)
            refreshing, memo = false, nil
        end
        return c
    end
end

-- A control for one of Daylight UI's settings in the kit: its options row (public
-- API.SettingInfo) is read as the control draws, so the label, range, choices and the hidden,
-- disabled and locked states are Daylight UI's own. A change the player makes saves it as theirs
-- (public me.SetSetting); nothing else writes it. path may be a function (the selected
-- window's). o: name, the label in place of Daylight UI's; label and kind ("toggle", "dropdown", "color", "slider"), Daylight UI's own, used
-- while the row cannot be read (its module off); fonts (dropdown choices draw in their font), bars (over their bar texture);
-- reason, a function giving the text the game tooltip shows over the control while it is
-- disabled, or nil for none; disabled, a function that rests it for a reason of the page's own.
-- The text never says who owns the setting (settings contract 5.9),
-- except where o asks for it: desc, the tooltip over the live control, and mark, text added to
-- its label (a shared Daylight UI setting whose reach goes past the page); range(lo, hi), the part of a slider's range that moves
-- something now. A value saved past it shows at its end, and stays saved until the player moves the slider.
function Workspace.Consumed(scope, path, o)
    local function where() return type(path) == "function" and path() or path end
    if type(path) == "string" then Workspace.Presented[scope .. "." .. path] = true end
    return presented({ name = where,
        info = function() return Daylight.SettingInfo(scope, where()) end,
        set = function(v) return Daylight.SetSetting(scope, where(), v) end,
        keep = function() return Daylight.KeepSetting(scope, where()) end,
        default = function() return Daylight.DefaultOf(scope, where()) end,
        gone = function() return Daylight.SettingGone(scope, where()) end,
        reset = Workspace.DaylightReset(scope, path) }, o or {})
end

-- The same control for a row of Daylight UI's pages (Daylight.Rows). Its tooltip is Daylight UI's own.
function Workspace.Row(row)
    local Rows = Daylight.Rows
    return presented({ name = function() return row.item.label or select(2, Rows.Setting(row)) end,
        info = function() return Rows.Read(row) end,
        set = function(v) return Rows.Set(row, v) end,
        keep = function() return Rows.Keep(row) end,
        reset = { isDefault = function()
            local info = Rows.Read(row)
            return info == nil or info.isDefault
        end, run = function() writeOnce(Rows.Reset, row) end } }, { tips = true })
end

-- One end of a row that saves a gradient ("lo", its dark end, or "hi", its light one), as a color named name.
function Workspace.GradientEnd(row, at, name)
    local Rows = Daylight.Rows
    return presented({ info = function()
            local whole = Rows.Read(row)
            if not whole then return nil end
            local info = {}
            for k, v in pairs(whole) do info[k] = v end
            info.type, info.value = "color", whole.value and whole.value[at]
            return info
        end,
        set = function(v)
            local pair = (Rows.Read(row) or {}).value
            if not pair then return false end
            return Rows.Set(row, { lo = at == "lo" and v or pair.lo, hi = at == "hi" and v or pair.hi })
        end,
        keep = function() return Rows.Keep(row) end,
        reset = { isDefault = function() return (Rows.Read(row) or { isDefault = true }).isDefault end,
            run = function() writeOnce(Rows.Reset, row) end } }, { tips = true, name = name })
end

-- X, Y and Reset position for the piece on Daylight UI's mover key: three controls' makers. X and Y are its center from the
-- screen's center, as /puui unlock's editor, and move it as they slide. o: name, what the labels start with; desc, the
-- tooltip over X and Y; why(), the page's reason they rest, or nil; moved(), run after each step of a slide. Moving waits for a
-- fight's end, and a piece locked in unlock mode stays where it is.
function Workspace.MoverRows(key, o)
    local Mover = Daylight.Mover
    local function reason()
        local why = o.why()
        if why then return why end
        if InCombatLockdown() then return "It cannot be moved in a fight." end
        local locked = Mover.Locked(key)
        if locked then return "Locked in unlock mode." end
        if locked == nil or Mover.Position(key) == nil then return "Its place on the screen is not known yet." end
        return nil
    end
    local function fixed() return reason() ~= nil end
    local function changed() Workspace.Refresh() end

    local function axis(label, i, most)
        return function(parent)
            local try                                   -- the move while its gesture runs
            return Controls.Slider(parent, { label = o.name .. " " .. label, min = -most, max = most, step = 1, disabled = fixed, reason = reason,
                desc = o.desc, get = function() return math.floor((select(i, Mover.Position(key)) or 0) + 0.5) end,
                set = function(v)
                    local x, y = Mover.Position(key)
                    if not x then return end
                    if i == 1 then x = v else y = v end
                    if try then
                        try.Show(x, y)
                        if o.moved then o.moved() end
                    else
                        Mover.SetExact(key, x, y)
                    end
                    changed()
                end,
                keep = function()
                    try = Mover.Try(key)
                    return { undo = function()
                        try.Cancel()
                        changed()
                    end, done = function()
                        local ended = try
                        try = nil
                        if ended.Done() then changed() end
                    end }
                end })
        end
    end

    return axis("X", 1, 2560), axis("Y", 2, 1440), function(parent)
        return Controls.Action(parent, { label = "Reset position", alignBelowLabel = true, disabled = fixed, reason = reason, run = function()
            Mover.Reset(key)
            changed()
        end })
    end
end

-- == General (ledger 1.9ah item 1) ==

-- PenUltimate UI's General font, numbers font and heading font (Media.GeneralStore). A change holds the
-- new font on Daylight UI's General font while PenUltimate UI is on (Media.ApplyGeneral) and redraws
-- every PenUltimate UI surface, so text set to General follows it.
function Workspace.GeneralChanged()
    ns.Media.ApplyGeneral()
    if ns.IsOn("enabled") then
        if ns.Meter then ns.Meter.Apply() end
        if ns.Threat then ns.Threat.Apply() end
        if ns.XPBar then ns.XPBar.Apply() end
        if ns.Player then ns.Player.Apply() end
        if ns.Player and ns.Player.Target then ns.Player.Target.Apply() end
        if ns.Player and ns.Player.TargetTarget then ns.Player.TargetTarget.Apply() end
        if ns.Player and ns.Player.Focus then ns.Player.Focus.Apply() end
        if ns.Player and ns.Player.FocusTarget then ns.Player.FocusTarget.Apply() end
        if ns.Player and ns.Player.Pet then ns.Player.Pet.Apply() end
        if ns.Player and ns.Player.Arena then ns.Player.Arena.Apply() end
        if ns.ChatPanel then ns.ChatPanel.Layout() end
        if ns.Buffs then ns.Buffs.Apply() end
        if ns.Druid then ns.Druid.Apply() end
        if ns.WindowText then ns.WindowText.Sync() end
    end
    Workspace.Layout()
end

local function generalSet(key, v)
    local st = ns.Media.GeneralStore(true)
    if st == ns.Media.GENERAL_DEFAULTS then return end
    st[key] = v
    Workspace.GeneralChanged()
end

-- Its reset mark removes the stored pick, so the curated font returns and the hold on Daylight
-- UI's General font follows it (Media.ApplyGeneral).
local function generalFont(label, key)
    return function(parent)
        return Controls.Dropdown(parent, { label = label,
            choices = function() return ns.Media.FontChoices("base") end,
            get = function() return ns.Media.GeneralStore()[key] end,
            set = function(v) generalSet(key, v) end,
            reset = {
                isDefault = function() return Workspace.AtDefault(ns.Media.GeneralStore(), ns.Media.GENERAL_DEFAULTS, key) end,
                run = function() generalSet(key, nil) end,
            } })
    end
end

-- make's control, at rest while a title tag is drawn in its place. shown(): whether its window has the tag, nil when always.
function Workspace.Untagged(make, shown)
    return function(parent)
        local c = make(parent)
        local off, why = c.o.disabled, c.o.reason
        local function tagged() return ns.Links.TitleTag() ~= nil and (shown == nil or shown()) end
        c.o.disabled = function() return off ~= nil and off() or tagged() end
        c.o.reason = function()
            if tagged() then return "The title tag is drawn instead. Turn off Title tags in Global appearance to use this." end
            if type(why) == "function" then return why() end
            return why
        end
        return c
    end
end

-- == Global appearance: the shared text and the unit frames', cast bars' and panels' looks (Links.lua) ==

-- Each row edits one global value; every key that follows it repaints through its module's
-- own redraw (in a fight too: paint at once, protected layout after it), and a key with its own
-- value keeps it. A reset mark removes the global value, so its followers draw their own
-- defaults again. A held slider stores each value it passes (D15), each repainting every
-- follower. Rows read through Links.Global, which checks the stored value before anything uses
-- it.
local function globalChanged(key)
    local drawn = ns.Links.Changed(key)
    if not Controls.Dragging() then return Workspace.Layout() end
    if not drawn then Workspace.Refresh() end
end

local function globalSet(key, v)
    if key == "color.preset" and v ~= nil then
        if not ns.Palette.Choose(v) then return false end
        Workspace.Layout()
        return true
    end
    if not ns.Links.SetGlobal(key, v) then return false end
    globalChanged(key)
    return true
end

local globalBinder = Workspace.Binder({ store = function() return ns.Media.GeneralStore() end,
    missing = function() return false end, changed = function() Workspace.Refresh() end, set = globalSet,
    defaults = ns.Media.GENERAL_DEFAULTS })

-- A gesture's undo on a global key: what is saved as the gesture starts, put back exactly (none
-- stays none), into the profile it began on only. Links.Stored brings an older store to the
-- schema first.
local function globalKeep(key)
    local id = ns.Links.STORE
    return function()
        ns.Links.Stored(key)
        local p, s = profile(), Layout.Peek(id)
        local raw = s and rawget(s, key)
        if secretValue(raw) then return nil end
        raw = copyRaw(raw)
        local drop = Layout.Track(id, ns.Media.GENERAL_DEFAULTS)
        return { undo = function()
            if profile() ~= p then return false end
            local now = Layout.Peek(id)
            if now then rawset(now, key, copyRaw(raw)) end
            drop()
            globalChanged(key)
            return true
        end }
    end
end

-- A global gesture's binding (Controls o.hold): writes reach the profile it began on only.
local function globalHold(key)
    return function()
        local p = profile()
        return { get = function() return ns.Links.Global(key) end,
            set = function(v) if profile() == p then globalSet(key, v) end end }
    end
end

local function globalRow(key)
    local g = ns.Links.GLOBAL[key]
    local spec, label = g.spec, g.label
    local function get() return g.shows and ns.Links.Stored(key) == nil and g.shows() or ns.Links.Global(key) end
    local function set(v) globalSet(key, v) end
    local reset = globalBinder.reset(key)
    local off = g.needs and function() return ns.Links.Global(g.needs[1]) ~= g.needs[2] end or nil
    return function(parent)
        if spec == "color" then
            return Controls.Swatch(parent, { label = label, desc = g.desc, reset = reset, keep = globalKeep(key), hold = globalHold(key),
                disabled = off,
                get = function()
                    local v = get()
                    return type(v) == "table" and v or Style.SWATCH_FALLBACK
                end,
                set = function(v) set({ v[1], v[2], v[3] }) end })
        end
        if spec == "switch" then return Controls.Check(parent, { label = label, get = get, set = set, reset = reset }) end
        if spec.lo then
            local share = spec.lo == 0 and spec.hi == 1
            local scale = share and 100 or 1
            return Controls.Slider(parent, { label = label, min = spec.lo * scale, max = spec.hi * scale,
                step = share and 1 or g.step or 0.25, desc = g.desc, unit = share and "%" or nil, reset = reset, keep = globalKeep(key),
                get = function()
                    local v = get()
                    return type(v) == "number" and v * scale or 0
                end,
                set = function(v) set(v / scale) end })
        end
        if g.choices then
            return Controls[g.list and "Dropdown" or "Seal"](parent, { label = label, get = get, set = set, reset = reset,
                choices = function() return g.choices end })
        end
        local choices = {}
        for _, c in ipairs(Workspace.MATERIAL_CHOICES["texture.kind"]) do choices[#choices + 1] = c end
        return Controls.Dropdown(parent, { label = label, get = get, set = set, reset = reset,
            choices = function() return choices end })
    end
end

-- The rows and footer actions of the tab holding sections (Links.GLOBAL_TABS). A section's fonts, { label, key }
-- of the General store, lead its rows. Reset section removes every stored global value of its cards; what names
-- them in its tooltip.
local function globalTab(sections, what)
    local spec = {}
    for _, sec in ipairs(sections) do
        spec[#spec + 1] = sec.title
        local row
        local function add(make)
            if not row or #row == 3 then
                row = {}
                spec[#spec + 1] = row
            end
            row[#row + 1] = make
        end
        for _, f in ipairs(sec.fonts or {}) do add(generalFont(f[1], f[2])) end
        for _, key in ipairs(sec.keys) do add(Workspace.ShownWhen(function() return ns.Links.Draws(key) end, globalRow(key))) end
    end
    local reset = { desc = "Remove every global " .. what .. " value on this page, so each setting takes its default again.",
        run = function()
            local n, fonts = 0, {}
            for _, sec in ipairs(sections) do
                for _, f in ipairs(sec.fonts or {}) do fonts[#fonts + 1] = f[2] end
                local _, _, gone = ns.Links.ResetGlobalSection(sec.id)
                for _, key in ipairs(gone) do ns.Links.Changed(key) end
                n = n + #gone
            end
            local st = ns.Media.GeneralStore()
            if #fonts > 0 and st ~= ns.Media.GENERAL_DEFAULTS then
                Layout.Reset(st, ns.Media.GENERAL_DEFAULTS, fonts)
                Workspace.GeneralChanged()
            elseif n ~= 0 then
                Workspace.Layout()
            end
        end }
    return globalBinder.rows(spec), { reset = reset }
end
local generalAppearance, typographyActions = globalTab(ns.Links.GLOBAL_TABS.text, "font, text size and text color")
local globalUnits, unitActions = globalTab(ns.Links.GLOBAL_TABS.units, ns.Links.Titles(ns.Links.GLOBAL_TABS.units))
local globalCasts, castActions = globalTab(ns.Links.GLOBAL_TABS.casts, "cast bar")
local globalPanels, panelActions = globalTab(ns.Links.GLOBAL_TABS.panels, "panel")
local globalColors, colorActions = globalTab(ns.Links.GLOBAL_TABS.colors, "color")
local globalEndings, endingActions = globalTab(ns.Links.GLOBAL_TABS.endings, "ending")
local globalBursts, burstActions = globalTab(ns.Links.GLOBAL_TABS.bursts, "burst")

-- The Global appearance specimens (WorkspacePreview), read when drawn: that file loads after this one.
local function typography(...) return ns.WorkspacePreview.Typography(...) end
local function typographyPx(s) return ns.WorkspacePreview.TypographyPx(s) end
local function actionBar(frame) return ns.WorkspaceBarPreview.Draw(frame) end
Workspace.BuildsWith(actionBar, function(frame) return ns.WorkspaceBarPreview.Build(frame) end)
Workspace.ActionBar = actionBar      -- one function, so the Action bars and Cooldown Manager pages share a preview
local function unitSample(frame) return ns.WorkspacePreview.UnitFrames(frame) end
local function sampleUnit() return ns.WorkspacePreview.Sample() end
local function castSample(frame) return ns.WorkspaceCastPreview.Draw(frame) end
local function castSamplePx(s) return ns.WorkspaceCastPreview.Px(s) end
local function panelSample(frame) return ns.WorkspacePanelPreview.Draw(frame) end
local function panelSamplePx(s) return ns.WorkspacePanelPreview.Px(s) end
local function endingSample(frame) return ns.WorkspaceEndingPreview.Draw(frame) end
local function burstSample(frame) return ns.WorkspaceBurstPreview.Draw(frame) end
local function burstSamplePx(s) return ns.WorkspaceBurstPreview.Px(s) end

-- Daylight UI's cards under own, a section's rows. WorkspaceTheirs.lua loads after this file and gives each its rows then.
local later = {}
local function theirs(cards, own)
    local at = { cards = cards, own = own }
    later[#later + 1] = at
    return function(page) return at.rows(page) end
end
function Workspace.PlaceTheirs(rows)
    for _, at in ipairs(later) do at.rows = rows(at.own, at.cards) end
end

-- The parts of the previews more than one section has. The action bar's fill in once its preview's file has loaded.
local PARTS = {
    units = Reveal.Unit(Reveal.One(sampleUnit), {
        health = { page = "general", section = "units", row = "Health" },
        power = { page = "general", section = "units", row = "Power" },
    }),
    panels = {
        Reveal.Part("general", "panels", "Background", function(add) ns.WorkspacePanelPreview.Ground(add) end),
        Reveal.Part("general", "panels", "Border", function(add) ns.WorkspacePanelPreview.Edges(add) end),
    },
    bar = {},
}
Workspace.BAR_PARTS = PARTS.bar

Workspace.AddModule({
    id = "general", label = "Global appearance", subtitle = "Fonts and the look every unit frame, cast bar and panel follows",
    tabs = { { id = "appearance", label = "Fonts", words = "typography text", rows = theirs({ { "appearance", "Font", "Names", labels = { windowFont = "Daylight UI's window font" } } }, generalAppearance), specimen = typography,
            specimenHeight = typographyPx, actions = typographyActions, preview = { note = "shared", parts = {
                { to = { page = "general", section = "appearance", row = "Body text" }, at = function(add) ns.WorkspacePreview.TypographyParts(add, "body") end },
                { to = { page = "general", section = "appearance", row = "Headings" }, at = function(add) ns.WorkspacePreview.TypographyParts(add, "heading") end },
                { to = { page = "general", section = "appearance", row = "Names and numbers" }, at = function(add) ns.WorkspacePreview.TypographyParts(add, "numbers") end },
            } } },
        { id = "units", label = "Unit frames", rows = globalUnits, specimen = unitSample, actions = unitActions,
            preview = { class = true, states = true, note = "material",
                instance = sampleUnit, parts = PARTS.units } },
        { id = "casts", label = "Cast bars", rows = globalCasts, specimen = castSample, specimenHeight = castSamplePx,
            actions = castActions, preview = { note = "cast", parts = {
                { to = { page = "general", section = "casts", row = "Fill and track" }, at = function(add) ns.WorkspaceCastPreview.Bars(add, true) end },
                { to = { page = "general", section = "casts", row = "States" }, at = function(add) ns.WorkspaceCastPreview.Bars(add, false) end },
            } } },
        { id = "panels", label = "Panels", rows = globalPanels, specimen = panelSample, specimenHeight = panelSamplePx,
            actions = panelActions, preview = { note = "panel", parts = PARTS.panels } },
        { id = "colors", label = "Colors", rows = globalColors, specimen = panelSample, specimenHeight = panelSamplePx,
            actions = colorActions, preview = { note = "panel", parts = {
                { to = { page = "general", section = "colors", row = "Title bars" }, at = function(add) ns.WorkspacePanelPreview.Edges(add) end },
                { to = { page = "general", section = "colors", row = "Background" }, at = function(add) ns.WorkspacePanelPreview.Ground(add) end },
            } } },
        { id = "endings", label = "Endings", rows = globalEndings, specimen = endingSample, actions = endingActions, preview = { note = "ending", parts = {
            { to = { page = "general", section = "endings", row = "When a timer runs out" }, at = function(add) ns.WorkspaceEndingPreview.Timers(add) end },
        } } },
        { id = "bursts", label = "Bursts", rows = globalBursts, specimen = burstSample, specimenHeight = burstSamplePx, actions = burstActions,
            preview = { note = "burst", parts = {
                { to = { page = "general", section = "bursts", row = "Burst" }, at = function(add) ns.WorkspaceBurstPreview.Star(add) end },
                { to = { page = "general", section = "bursts", row = "Big lettering" }, at = function(add) ns.WorkspaceBurstPreview.Number(add) end },
            } } },
        { id = "scale", label = "Scale and motion", specimen = panelSample, specimenHeight = panelSamplePx, preview = { note = "unseen", parts = PARTS.panels },
            rows = theirs({ { "appearance", "Language", "Bars", "Size", "Windows", "Motion", "Sound", "*",
                without = { ["Show NEW on options added since"] = true } } }) },
        { id = "borders", label = "Borders and glow", specimen = panelSample, specimenHeight = panelSamplePx, preview = { note = "unseen", parts = PARTS.panels },
            rows = theirs({ { "appearance", "Color", "Borders and shadows", "Border glow" } }) },
        { id = "gradients", label = "Gradients", specimen = unitSample, preview = { note = "unseen", parts = PARTS.units }, rows = theirs({ { "gradients", "*",
            shown = function(row) return ns.HeldRows.PairShown(row) end } }) },
        { id = "fading", label = "Fading", specimen = unitSample, preview = { note = "unseen", parts = PARTS.units }, rows = theirs({ { "fade", "*" } }) },
        { id = "moving", label = "Moving frames", specimen = unitSample, preview = { note = "unseen", parts = PARTS.units }, rows = theirs({ { "layout", "*" } }) } },
})

Workspace.AddModule({
    id = "actionbars", label = "Action bars", subtitle = "The border of Daylight UI's action buttons, and the panel behind a bar",
    enabled = "actionbars.enabled", switch = function(parent) return ns.ActionBars.Switch(parent) end, keeps = true,
    tabs = { { id = "look", label = "Look", rows = function(page) return ns.ActionBars.Rows(page) end, specimen = actionBar,
        preview = { note = "bar", parts = PARTS.bar } },
        { id = "bars", label = "Bars", rows = theirs({ { "ActionBars.barlayout", "Your bars", "Copy from", "", "Shape", "When it shows", "Paging" } }),
            specimen = actionBar, preview = { note = "bar", parts = PARTS.bar } },
        { id = "text", label = "Button text", rows = theirs({ { "ActionBars.bars", "Keybinds", "Text", "Spell costs" } }), specimen = actionBar, preview = { note = "bar", parts = PARTS.bar } },
        { id = "behavior", label = "Button behavior", rows = theirs({ { "ActionBars.bars", "Buttons", "Look", "Press and mouseover", "Active spell", "Range and cooldown",
            "Bar background", "*" } }), specimen = actionBar, preview = { note = "bar", parts = PARTS.bar } },
        { id = "menus", label = "Bag bar and menu", rows = theirs({ { "ActionBars.menus", "*" } }), specimen = actionBar, preview = { note = "unseenBar", parts = PARTS.bar } } },
})
