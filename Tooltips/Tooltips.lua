-- The tooltips' border (D13; docs/tasks/p3-tooltips.yaml): the shared Chromatic window border on
-- every tooltip Daylight UI draws, as thin as the windows' (its default size is theirs), in
-- their border's color and opacity. Daylight UI's background reaches out to it; its body, text,
-- rows, bars, icons, banner, corner curve, cut, shadow and glow stay its own. The colored light it
-- draws along the top lies in its border's width, so it goes with the border. It ships off
-- behind tooltips.enabled, and follows the windows: with PenUltimate UI's windows off, the tooltips
-- keep Daylight UI's border too.
--
-- Each tooltip shell (Daylight.Tooltips: a game tooltip's box and its compare tab, the Rich card,
-- the fight pill, a fading ghost) keeps every one of Daylight UI's pieces where Daylight UI lays
-- it. PenUltimate UI sets only the shell's opts.onPaint, the last step of each of Daylight UI's paints
-- (Style.lua 1948-1995), which follows every layout. It clears Daylight UI's border pieces and
-- lays PenUltimate UI's own thin ring along the same outer curve and cut, with a skirt in the
-- background's color between the ring and Daylight UI's background (Daylight.Tooltips.Thin).
-- Nothing of Daylight UI's is laid out again and no size is read, so a secret-sized tooltip (a
-- fight's frame-only card) is dressed as any other.
--
-- Off, a Daylight UI the part does not fit (Daylight.Fit), the windows off and PenUltimate UI off each hide
-- PenUltimate UI's pieces and give every shell its own onPaint back. Daylight UI paints its border's colors again
-- at once; when its shell code changed no internal is called, and the shell is laid out at its next show
-- (its dirty mark, Style.lua 1368-1370). A paint or give-back that fails is tried again at the
-- next Apply. Nothing of Daylight UI's settings is written or held.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local Tips = Daylight.Tooltips
local guard = Daylight.Fit.Guard("tooltips")

local Tooltips = {}
ns.Tooltips = Tooltips

local WEAK = { __mode = "k" }

local function secret(v)
    local is = rawget(_G, "issecretvalue")
    return type(is) == "function" and is(v) == true
end

local on = false
local hooks = {}                                    -- hook key -> its record (Tips.HookOne)
local recs = setmetatable({}, WEAK)                 -- Daylight UI shell -> its record
local pending = setmetatable({}, WEAK)              -- shell -> "paint" or "give", failed, tried again
local byOwner = setmetatable({}, WEAK)              -- the frame a shell dresses -> the shell
local border                                        -- the resolved border { color, alpha, size }

-- Game tooltips whose shells are dressed: Daylight UI keeps one box, tab, card and ghost a tooltip
-- (Tooltip.lua 210-211, 290; Rich/Panel.lua 209-212; Ghost.lua 51-63), so the calls Daylight UI
-- makes on each fill, layout and hide need nothing more once each is.
local boxed = setmetatable({}, WEAK)                -- tooltip -> true once its box (and tab) are
local carded = setmetatable({}, WEAK)               -- tooltip -> its card's record
local ghosted = setmetatable({}, WEAK)              -- tooltip -> true once its ghost's box (and tab) are
local tabbed = setmetatable({}, WEAK)               -- tooltip -> true when it has a compare tab
local pilled                                        -- the pill's record

function Tooltips.State() return on and "on" or "off" end

-- The settings table (ns.mod.db.tooltips), or false.
function Tooltips.Store()
    local db = ns.mod and ns.mod.db
    if type(db) ~= "table" or secret(db) then return false end
    local t = db.tooltips
    if secret(t) or type(t) ~= "table" then return false end
    return t
end

-- Whether Daylight UI shell s wears PenUltimate UI's border now. Read only.
function Tooltips.On(s)
    local r = recs[s]
    return r ~= nil and r.on == true
end

-- How many shells are dressed now. Read only.
function Tooltips.Dressed()
    local n = 0
    for _, r in pairs(recs) do
        if r.on then n = n + 1 end
    end
    return n
end

-- The border as resolved at the last Apply, or nil while off. Read only.
function Tooltips.Border() return on and border or nil end

-- The box PenUltimate UI's border is on at frame f and the border's px, or nil. Read only.
function Tooltips.Corner(f)
    local s = on and Daylight.Shells.Of(f)
    if s and border and Tooltips.On(s) then return s, ns.Render.EdgePx(border) end
end

local function playerClass()
    local ok, _, token = guard(UnitClass, "player")
    if ok and not secret(token) then return token end
end

-- The Windows border's tokens (Style.WINDOW's "border" row) read from the tooltips' own settings, for a player of
-- class token.
local function bordered(token)
    local function get(name) return ns.Get("tooltips." .. name) end
    local v = Style.WindowLayerValue(get, token, "border")
    v.keyline, v.drop = ns.Links.Keyline(), ns.Links.FlatShadow()
    return v
end

local function resolve() border = bordered(playerClass()) end

-- Whether the tooltips are dressed: their switch, the windows' switch and PenUltimate UI on, and a
-- Daylight UI the part fits, whose Tooltip module draws them (not PrettyTooltip).
local function wanted()
    return ns.ModuleOn("tooltips") and ns.ModuleOn("windows") and Tips.Checked() and Tips.Available()
end

-- == One shell ==

-- The shells' opts.onPaint while dressed: the shell's own onPaint first, if it had one, then
-- PenUltimate UI's colors over Daylight UI's.
local function recolor(s)
    local r = recs[s]
    if not r then return end
    local prev = r.prevPaint
    if type(prev) == "function" then prev(s) end
    if not (on and r.on and border) then return end
    if not Tips.Checked() then return Tooltips.Apply() end
    guard(Tips.Thin, s, r.pieces, Render.Paint, border, r.tab)
    if r.kind ~= "box" or r.tab then return end
    local tip = s:GetParent()
    ns.ButtonMotion.Boxed(tip)
    ns.TipTitle.Stale(tip)
    if tip:IsShown() then guard(ns.TipTitle.Sync, tip) end
end

-- A new scale on shell s's frame changes the px of its ring. Daylight UI scales a card after its layout (Rich/Panel.lua 1191), with no paint
-- after it. Where a tooltip stands on the screen is not asked: the client can keep it secret, and the game places its own.
local function followScale(s)
    hooksecurefunc(s:GetParent(), "SetScale", function()
        local ring, r = Tips.Own(s), recs[s]
        if not ring or ring.unit == Geometry.Px(s, 1) then return end
        if on and r and r.on and border and Tips.Checked() then guard(Tips.Thin, s, r.pieces, Render.Paint, border, r.tab) end
    end)
end

-- Preview shell s (Tips.DrawSample) wears the border as a live one does, after each of Daylight UI's paints. It is
-- never among the live shells. token: the player's class.
local samples = setmetatable({}, WEAK)

local function sampleColor(s)
    guard(Tips.Thin, s, samples[s].pieces, Render.Paint, samples[s].border, false)
end

function Tooltips.PaintSample(s, token)
    local ok, pieces = guard(Tips.Pieces, s)
    if not ok then return false end
    samples[s] = { pieces = pieces, border = bordered(token) }
    rawset(s.opts, "onPaint", sampleColor)
    guard(Tips.Light, s, true)
    local p = s:GetParent()
    if type(p.items) == "table" then guard(ns.TipLook.Draw, p, samples[s].border.size) end
    return Tips.Paint(s)
end

-- Shell r's opts take recolor as their onPaint. What the opts held is kept, and the shell's
-- border pieces listed, once per opts table (a new table is Daylight UI's again).
local function take(r)
    local o = rawget(r.shell, "opts")
    if type(o) ~= "table" then return false end
    if r.opts ~= o then
        local ok, pieces = guard(Tips.Pieces, r.shell)
        if not ok then return false end
        local prev = rawget(o, "onPaint")
        r.opts, r.prevPaint, r.pieces = o, prev ~= recolor and prev or nil, pieces
    end
    if rawget(o, "onPaint") ~= recolor then rawset(o, "onPaint", recolor) end
    return true
end

-- Daylight UI paints shell s's colors again, and with them PenUltimate UI's while it is dressed. A
-- failed paint is kept as what to try again.
local function paint(s, what)
    if Tips.Paint(s) then
        pending[s] = nil
        return true
    end
    pending[s] = what
    return false
end

-- Shell s (kind, base and tab as Daylight.Tooltips.Kind) takes PenUltimate UI's border. Its record, or
-- nil when s or its tooltip is forbidden.
local function dress(s, kind, base, tab)
    if not (on and s) then return nil end
    local r = recs[s]
    if r and r.on and rawget(s, "opts") == r.opts then return r end
    if Tips.Forbidden(s) or (base and Tips.Forbidden(base)) then return nil end
    if not r then
        r = { shell = s, kind = kind, tab = tab == true }
        recs[s] = r
        byOwner[s:GetParent()] = s
        guard(followScale, s)
    end
    if not take(r) then return nil end
    r.on = true
    paint(s, "paint")
    return r
end

local function dressed(s, kind, base, tab)
    local ok, r = guard(dress, s, kind, base, tab)
    return ok and r or nil
end

-- Shell r gets Daylight UI's own colors back, painted again now. When Daylight UI's shell code cannot be called
-- (readable), its dirty mark is set, so Daylight UI lays it out at its next show, with no internal called.
local function give(r, readable)
    local s, o = r.shell, r.opts
    r.on = false
    pending[s] = "give"
    guard(Tips.Unthin, s)
    if type(o) == "table" and rawget(o, "onPaint") == recolor then rawset(o, "onPaint", r.prevPaint) end
    r.opts, r.prevPaint = nil, nil
    if rawget(s, "opts") ~= o then
        pending[s] = nil
    elseif readable then
        paint(s, "give")
    else
        s.dirty = true
        pending[s] = nil
    end
end

-- Tries again each paint and give-back that failed.
local function retry()
    if next(pending) == nil then return end
    local readable = Tips.Readable()
    for s, what in pairs(pending) do
        local r = recs[s]
        local dressedNow = r and r.on
        if (what == "paint") ~= (dressedNow == true) then
            pending[s] = nil
        elseif not readable then
            if what == "give" then s.dirty = true end
            pending[s] = nil
        else
            paint(s, what)
        end
    end
end

-- == Finding shells ==

local function dressBoxes(tip)
    local box, tab = Tips.BoxShells(tip)
    if tab then tabbed[tip] = true end
    local r = box and dressed(box, "box", tip)
    if tab then dressed(tab, "box", tip, true) end
    if r then boxed[tip] = true end
end

local function current(r) return r ~= nil and r.on and rawget(r.shell, "opts") == r.opts end

-- Each callback stops first once the part no longer fits, so a cached tooltip is given back too.
local CALLBACKS = {
    skin = function(tip)
        if not on then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        if not boxed[tip] then dressBoxes(tip) end
    end,
    -- Daylight UI's settings previews call For with a plain frame; only a game tooltip's card is dressed.
    card = function(tip)
        if not on then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        if current(carded[tip]) or not Tips.IsTooltip(tip) then return end
        local s = Tips.CardShell(tip)
        if s then carded[tip] = dressed(s, "card", tip) end
    end,
    pill = function()
        if not on then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        if current(pilled) then return end
        local s, f = Tips.PillShell()
        if s then pilled = dressed(s, "pill", f) end
    end,
    ghost = function(tip)
        if not on then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        guard(ns.TipTitle.Ghost, tip)
        if ghosted[tip] then return end
        local s, box, ts = Tips.GhostShells(tip)
        if s then dressed(s, "ghost", box) end
        if ts then dressed(ts, "ghost", box, true) end
        if s and (ts or not tabbed[tip]) then ghosted[tip] = true end
    end,
    -- Very simple's light, made or shown on a dressed shell.
    light = function(s)
        local t = rawget(s, "tipLight")
        if not t or Tips.home[t] then return end
        local r = recs[s]
        if not (on and r and r.on) then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        guard(Tips.Light, s, true)
    end,
    -- A card laid out: the comic look over it (TipLook.lua).
    wash = function(p)
        if not on or not Tips.IsTooltip(p.tip) then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        guard(ns.TipLook.Draw, p, border.size)
        ns.ButtonMotion.Boxed(p.tip)
    end,
    -- A card's header added, before the card is laid out.
    header = function(p)
        if on and Tips.IsTooltip(p.tip) and Tips.Checked() then guard(ns.TipLook.Room, p) end
    end,
    -- A tooltip's fill or show done, and one emptied: a plain one's name (TipTitle.lua).
    settle = function(tip)
        if not on or not boxed[tip] or ns.TipTitle.Settled(tip) or not tip:IsShown() then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        guard(ns.TipTitle.Sync, tip)
    end,
    reset = function(tip)
        if on then ns.TipTitle.Stale(tip) end
    end,
    bar = function(bar)
        if on then guard(ns.TipLook.Bar, bar) end
    end,
    -- A dressed card's or pill's cut changed with no paint after it (Rich/Panel.lua 75-78).
    cut = function(frame)
        if not on then return end
        local s = byOwner[frame]
        local r = s and recs[s]
        if not (r and r.on) then return end
        if not Tips.Checked() then return Tooltips.Apply() end
        paint(s, "paint")
    end,
}

-- Every hook in place: one refused, unhooked by another hand or no longer the table's function
-- is made again. One that still runs is kept, so a failed unhook never doubles it.
local function connect()
    for _, h in ipairs(Tips.HOOKS) do
        local key = h[3]
        local rec = hooks[key]
        if not Tips.Hooked(rec) then
            if rec then Daylight.Windows.Unhook(rec.handle) end
            hooks[key] = Tips.HookOne(h, Daylight.Fit.Heard("tooltips", CALLBACKS[key]))
        end
    end
end

-- Every hook taken off. One whose unhook fails stays listed and is tried again at the next Apply;
-- its callback does nothing while off.
local function disconnect()
    for key, rec in pairs(hooks) do
        if Daylight.Windows.Unhook(rec.handle) or not Tips.Hooked(rec) then hooks[key] = nil end
    end
end

-- How many hooks are listed now. Read only.
function Tooltips.Hooks()
    local n = 0
    for _ in pairs(hooks) do n = n + 1 end
    return n
end

-- == On and off ==

local function start()
    on = true
    resolve()
    connect()
    ns.TipLook.Hook()
    Tips.EachShell(dressed)
end

local function stop()
    local readable = Tips.Readable()
    on = false
    for _, t in ipairs({ boxed, carded, ghosted }) do
        for tip in pairs(t) do t[tip] = nil end
    end
    pilled = nil
    ns.TipLook.Away()
    guard(ns.TipTitle.Away)
    ns.TipLook.Unhook()
    Tips.Forget()
    disconnect()
    for _, r in pairs(recs) do
        if r.on then guard(give, r, readable) end
    end
end

-- Paints every dressed shell again with the border of now.
local function repaint()
    resolve()
    connect()
    for s, r in pairs(recs) do
        if r.on then
            if rawget(s, "opts") ~= r.opts then take(r) end
            paint(s, "paint")
        end
    end
end

-- == Settings schema ==

-- The tooltips settings' schema, stored as tooltips.schema. 1: the switch, off for every profile,
-- and the border's tokens. 2: the border's settings are PenUltimate UI's to default (Links.Settle). 3: the border is Global
-- appearance's alone (D42), so what a tooltip's own had is removed.
-- A later step that changes a shipped value stores the earlier one on
-- each table marked before it, as Windows.SCHEMA does, so nothing changes on a player by itself
-- (D13). Daylight UI saves only what differs from the defaults, and the mark has no default.
Tooltips.SCHEMA = 3

local function markSchema(t)
    local v = rawget(t, "schema")
    if type(v) == "number" and not secret(v) and v >= Tooltips.SCHEMA then return ns.Links.Settle("tooltips", t) end
    for k in pairs(ns.Links.MAP.tooltips) do rawset(t, k, nil) end
    rawset(t, "schema", Tooltips.SCHEMA)
end

-- A profile Daylight UI builds (Daylight.OnProfileBuilt), as it came. A profile with no PenUltimate UI
-- or tooltips settings is a fresh one, and fills from the defaults.
function Tooltips.Upgrade(p)
    if type(p) ~= "table" or secret(p) then return end
    local mods = rawget(p, "modules")
    local mod = type(mods) == "table" and not secret(mods) and rawget(mods, "PenUltimateUI")
    local t = type(mod) == "table" and not secret(mod) and rawget(mod, "tooltips")
    if type(t) == "table" and not secret(t) then markSchema(t) end
end

-- Registered only on a Daylight UI the part fits (D13). Elsewhere, the profile in use is marked
-- at each Apply and before each write of the Tooltips page (Tooltips.Migrate).
Tooltips.Upgrading = Tips.Checked() and Daylight.OnProfileBuilt(Tooltips.Upgrade) or false

-- The profile in use. Runs at each Apply and before the Tooltips page writes a setting.
function Tooltips.Migrate()
    local t = Tooltips.Store()
    if t then markSchema(t) end
end

-- Takes the tooltips' border, gives it back, or paints it again after a setting changed. Each
-- paint, give-back and unhook that failed before is tried again.
function Tooltips.Apply()
    Tooltips.Migrate()
    if not wanted() then
        if on then stop() else disconnect() end
    elseif on then
        repaint()
    else
        start()
    end
    retry()
end

-- Takes or gives back the border when the windows' switch changed since the last look. Run on every
-- Windows setting.
local seenOn

function Tooltips.Reconcile()
    local wo = ns.ModuleOn("windows")
    if wo == seenOn then return end
    seenOn = wo
    if (wanted() == true) ~= on then Tooltips.Apply() end
end
