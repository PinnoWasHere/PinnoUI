-- PinnoUI's Chromatic window (Study 044-045 B Chromatic Workspace; docs/tasks/p3-window-shell.yaml,
-- docs/tasks/p3-window-reach.yaml): one builder per role, dressing the Daylight UI windows
-- Style.WINDOW.hosts names, each behind its own switch (windows.<id>On). Every window takes the one
-- shared look (D18, docs/tasks/windows-one-look.yaml); the quest tracker and its card have opacities of
-- their own. It ships off behind windows.enabled.
--
-- Routes, in D12's order, all behind the fit check (Daylight.Windows.Checked). A Daylight UI
-- the windows do not fit dresses nothing, and a fit lost while on gives everything back.
-- - Public me.Paint("window"), claiming nothing. Daylight UI's shell is hidden, and PinnoUI's
--   body frame draws the background, border, inner shadow and header tint under the window's
--   content. The top line and header rule are recolored after each of Daylight UI's own paints,
--   unless another painter claims them.
-- - Guarded hooks on the Character window's internals (Daylight.Windows.Character), made while its
--   switch is on, once the window is ready (its tabs and pages exist). Each piece below depends on its own hook:
--     tab    the picked tab's line, on Daylight UI's own tabs only, unless another painter claims tabs
--     line   section rules on Daylight UI's own pages
--     draw   list rows: the picked one's plate, their words and their headings
--     bar    list progress bars (progress): tracks under PinnoUI's stand-ins, own-progress fills,
--            standings' fills at the fill opacity, a fill's MOD-blend shading hidden at 0
--     pet    the Pet page's XP bar (progress), painted by the page itself
--     slot   the gear slots' rarity edge: Daylight UI's edge hidden under PinnoUI's
--     page   the side panes, PvP cards and footer rule: Daylight UI's piece hidden under PinnoUI's
--   A refused hook leaves its pieces Daylight UI's. Every hook callback, and each equipment
--   change, checks that the hooks still hear, once a sweep; one that ended gives back its own
--   pieces. An equipment change dresses nothing again unless the look changed since.
-- - The quest surfaces (docs/tasks/p3-quests.yaml), each behind its own switch: the journal
--   (043-A), its quest page (043-C), the tracker (043-B) and the tracker's card (043-E). Public
--   paints "questrow" (rows' hover wash and tag housing) and "questitem" (reward rarity edges),
--   then guarded hooks on the Quests internals (Daylight.Windows.Quests):
--     qlist  the journal's list page: body, zone rules, search housing, rows' hover and tags
--     qpage  the quest page: body, section rules, bars, footer rule and buttons
--     qrow   the tracker's header rule and header tint
--     qbox   the tracker's body, over Daylight UI's own box
--     qcard  the tracker's card: body and section rules
--     qlight the rows' hover washes' ease (the core's Parts.Light), with the journal, tracker or
--            NPC window on
-- - The NPC window's talk pages and scene (docs/tasks/p3-parts-npc.yaml), behind the NPC window's
--   switch: a guarded hook on the NPC internals (Daylight.Windows.Npc), and the "questitem" paint
--   for its reward tiles' rarity edges:
--     npage  section rules, reward tiles' housing, selection and hover, the rows' hover washes,
--            the footer rule and buttons, after each footer paint of the open talk page
-- - Its vendor and trainer pages (docs/tasks/p3-parts-shop.yaml), on the same switch and values:
--     nshop  item tiles' housing, hover and buy glow, the Shop and Buy back tabs' line, the last
--            sale's hover wash, the footer rule and buttons, after each footer paint of the page
--     ntrain section rules, lines' hover wash and pick, the skill bar, the footer rule and buttons
--   The quest page's reward tiles take the same tile housing on its qpage route. Only pieces inside
--   a Style.WINDOW.hosts window (Windows.Scope) or the journal's quest page are dressed.
-- - The Professions window and the Spellbook (docs/tasks/p3-parts-lists.yaml), behind their own
--   switches: WindowLists.lua, with this file's builders (Windows.Kit). Guild
--   and Social (docs/tasks/p3-parts-social.yaml) join them from WindowSocial.lua, and the Bags, Bank
--   and bank-and-alts windows (docs/tasks/p3-parts-bags.yaml) from WindowBags.lua.
--
-- What PinnoUI changed on a piece of Daylight UI's is noted per piece with how to give it back.
-- A hidden piece goes back to the shown state Daylight UI last asked for it: its Show, Hide and
-- SetShown are watched while PinnoUI holds it, and one Daylight UI shows again is hidden again.
-- A recolored piece goes back through the painter of Daylight UI's that drew it (its colors of
-- now), or, without the fit check, as Daylight UI last drew it (its own color writes are
-- recorded while PinnoUI dresses it). A palette-tracked piece (a bar track) is never recolored:
-- PinnoUI draws a stand-in over it. The header lines go back by Daylight UI's own repaint
-- (public API.Off). Whatever cannot go back now stays on the list: refused pieces, PinnoUI's own
-- pieces, the paint and hook handles, and the layout the paint's repaint moves. It is tried again
-- every Windows.RETRY seconds, Windows.TRIES times, then at each fight's end, equipment change,
-- window paint and Apply. In a fight a protected frame is left until the fight is over. Nothing of
-- Daylight UI's settings is written or held. Without the fit check no Daylight UI helper is
-- called: every call runs under PinnoUI's own guard (Daylight.Windows.Guard).

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local DW = Daylight.Windows
local Char = DW.Character
local readable = Geometry.Readable
local guard, SILENT = DW.Guard, DW.SILENT

local Windows = {}
ns.Windows = Windows

-- Seconds between tries at giving back what refused, and how many timed tries.
Windows.RETRY, Windows.TRIES = 1, 30

local function get(key) return ns.Get("windows." .. key) end

local function checked() return DW.Checked() end

-- Runs f to its end under PinnoUI's own guard: true when it ran without an error.
local function try(f, ...) return (guard(f, ...)) == true end

-- Raises a refusal the guard does not report: the piece stays on the list and is tried again.
local function check(ok) if not ok then error(SILENT, 0) end end

local function near(a, b) return readable(a) and readable(b) and math.abs(a - b) < 1e-3 end

local WEAK = { __mode = "k" }

local on = false                                    -- dressing now
local handle                                        -- the "window" paint while on
local stopping = {}                                 -- paint handle -> true while it waits to stop
local ended = setmetatable({}, WEAK)                -- handles PinnoUI saw stopped
local hooks = {}                                    -- hook name -> its handle, while it dresses
local noted = 0                                     -- counts notes made or rerouted, hooks ended and stops
local leaving = {}                                  -- hook name -> a handle that would not unhook yet
local hooksMade = false                             -- the hooks were made this time on
local filling = false                               -- the open page waits to be filled once (Char.FillOwnPage)
local dirty = false                                 -- a piece waits to be dressed again
local waiting = {}                                  -- window -> true while its shell waits to be dressed
local values = {}                                   -- Style.WindowValues at the last Apply, filled in place
local bodies = {}                                   -- window -> PinnoUI's body frame
local partsOf = {}                                  -- host window -> its last paint's parts
local idOf = setmetatable({}, WEAK)                 -- host window -> its id in Style.WINDOW.windows
local dressed = setmetatable({}, WEAK)              -- host window -> true while its public pieces are PinnoUI's
local asking = false                                -- a repaint asked of Daylight UI is running
local loose = false                                 -- a window was given back while on: its header lines may be owed
local overlays = {}                                 -- Daylight UI piece -> PinnoUI's piece over it
local outlines = {}                                 -- gear slot -> its rarity edge
local standins = setmetatable({}, WEAK)             -- Daylight UI bar track -> PinnoUI's stand-in

-- The quest surfaces (below): their ids, the quest hooks (hook name -> its handle) and paints
-- ("questrow", "questitem" -> its handle) while they dress, PinnoUI's quest pieces by the route
-- each depends on (own), and the entry points Internals, Redress, Stop, Dirty and Follows. working:
-- a pass of settle runs now, so a failure inside it waits for that pass's timed tries.
local QX = { ids = { journal = true, tracker = true, details = true, card = true }, hooks = {}, paints = {},
    own = setmetatable({}, WEAK) }

-- The guards of the parts those surfaces belong to (Daylight.Fit): an error of a quest surface or the NPC window counts for it alone.

QX.part, QX.quests, QX.npc = Daylight.Fit.Guard, Daylight.Fit.Guard("quests"), Daylight.Fit.Guard("npc")

-- The game's windows Daylight UI's Skins dress (docs/tasks/p3-gamewindow.yaml): each host's Paint
-- kind (kind), each kind's paint function (painter), the "gamewindow" paint's handle (paint) and
-- the hook on the map shell's hole (hook) while they dress, the kinds owed a repaint (owed), each
-- kind's claims at its windows' last dress (claims) and the claims a repaint was last asked for
-- (asked), the top lines PinnoUI paints on them (lines), each window's scale at its last
-- reconcile (scale), and the entry points below.
local MX = { kind = setmetatable({}, WEAK), painter = {}, owed = {}, claims = {}, lines = setmetatable({}, WEAK),
    asked = {}, scale = setmetatable({}, WEAK) }

-- Daylight UI's pieces the hooks dressed, with the arguments Daylight UI painted them with, so a
-- setting or scale change dresses them again without Daylight UI refilling anything.
local seen = { tab = setmetatable({}, WEAK), line = setmetatable({}, WEAK), draw = setmetatable({}, WEAK),
    bar = setmetatable({}, WEAK), pet = setmetatable({}, WEAK), stats = setmetatable({}, WEAK),
    week = setmetatable({}, WEAK) }

-- What WindowLists.lua shares with this file: its hooks (hook name -> its handle) while they dress,
-- the rows' hover washes it takes at their first hover (lazy: wash -> its hook's name), and the
-- builders and entry points set below. Windows.Kit is no public surface.
-- routes: the routes of WindowInsides.lua, which run on no hook of their own.
local LX = { hooks = {}, routes = {}, lazy = setmetatable({}, WEAK) }
Windows.Kit = LX

function Windows.State() return on and "on" or "off" end

-- The resolved look (Style.WindowValues), or nil while off. Read only.
function Windows.Values() return on and values or nil end

-- PinnoUI's body frame on window f, or nil. Read only.
function Windows.Body(f) return bodies[f] end

-- PinnoUI's piece over Daylight UI's piece, or nil. Read only.
function Windows.Overlay(piece)
    local o = overlays[piece]
    return o and o.tex or nil
end

-- A gear slot's rarity edge (Render.Outline), or nil. Read only.
function Windows.Outline(h) return outlines[h] end

-- PinnoUI's stand-in over a Daylight UI bar track, or nil. Read only.
function Windows.StandIn(tex) return standins[tex] end

-- The hooks running now, by name. Read only.
function Windows.Hooks() return hooks end

-- The quest hooks and paints running now, by name. Read only.
function Windows.QuestHooks() return QX.hooks end
function Windows.QuestPaints() return QX.paints end

-- The hooks of WindowLists.lua and WindowSocial.lua running now, by name. Read only.
function Windows.ListHooks() return LX.hooks end

-- Whether v is a secret value. Read only.
function Windows.Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) == true end

-- The host window id (Style.WINDOW.hosts) region r sits in: its parents walked to a frame of that
-- name, or nil for anything else (a window outside 043 to 051 keeps Daylight UI's look, D12).
-- Daylight UI's kit pieces are made on their window and never move to another (a Stack pools its
-- pieces per stack, Windows/Parts.lua 282), so the answer is kept per piece. A walk that cannot be
-- read is not kept.
do

local scopeOf = setmetatable({}, WEAK)
local SCOPE_DEPTH = 16

-- The window id r sits in, or false, and r's parent where it was asked.
local function walk(r)
    local hosts, p, first = Style.WINDOW.hosts, r, nil
    for _ = 1, SCOPE_DEPTH do
        if type(p) ~= "table" or type(p.GetParent) ~= "function" then break end
        if scopeOf[p] then return scopeOf[p], first end
        local name = type(p.GetName) == "function" and p:GetName()
        if type(name) == "string" and not Windows.Secret(name) and hosts[name] then return hosts[name], first end
        p = p:GetParent()
        first = first or p
    end
    return false, first
end

function Windows.Scope(r)
    if type(r) ~= "table" then return nil end
    local c = scopeOf[r]
    if c ~= nil then return c or nil end
    local ok, id, up = guard(walk, r)
    if not ok then return nil end
    scopeOf[r] = id

    -- What else is in the same frame finds its window one step up. A window's own parent, never asked, is outside it.

    if id and type(up) == "table" then scopeOf[up] = id end
    return id or nil
end

end

local function playerClass()
    local ok, _, token = guard(UnitClass, "player")
    if ok then return token end
end

-- gen counts the looks dressed: a new look dresses everything again once. redo holds the hook
-- roles (CALLBACKS' names) a setting or a window repaint dresses again alone.
local gen, dressedGen = 0, -1
local pageGen = setmetatable({}, WEAK)              -- built page -> the gen it was dressed at
local redo = {}                                     -- hook role -> true while it waits to be dressed again

local switches = {}                                 -- window id -> its own switch, read at the last Apply

local function resolve()
    Style.WindowValues(get, playerClass(), nil, values)
    for _, w in ipairs(Style.WINDOW.windows) do
        switches[w[1]] = ns.Switch("windows." .. Style.WindowSwitch(w[1]), true)
    end
end

-- The set of layers read again and nothing painted: a setting changed in a fight, which Daylight UI tells the module of after it.
function Windows.Reread(layers)
    if on then Style.WindowValues(get, playerClass(), layers, values) end
end

-- Whether window id's own switch is on. A missing one reads as on, its default.
local function windowWanted(id) return id ~= nil and switches[id] == true end

-- Whether host window f is dressed now: the windows on and its own switch on.
local function hostOn(f) return on and windowWanted(idOf[f]) end

-- The border PinnoUI draws round the quest tracker's list, or nil while it draws none.
function Windows.TrackerBorder()
    return on and windowWanted("tracker") and not ns.Column.Joined() and DW.Quests.BoxReach() and values.tracker.border or nil
end

-- The look window f takes: the shared one, or the tracker's over it.
local function valuesFor(f)
    local surface = Style.WindowSurface(idOf[f])
    return surface and values[surface] or values
end

-- A layer's alpha as drawn: 0 when its size is 0.
local function shown(v)
    if v.size ~= nil and v.size <= 0 then return 0 end
    return v.alpha
end

-- == Fights ==

local function fighting() return type(InCombatLockdown) == "function" and InCombatLockdown() == true end

-- Pieces on a secure item button: each piece -> a function saying whether they take no change now. In a
-- fight such a piece waits like a protected frame, though the game does not call it one.
LX.onSlot = setmetatable({}, WEAK)
LX.slotWash = setmetatable({}, WEAK)                -- a list row's hover wash on such a button -> true

-- Whether obj takes no change now: in a fight a protected frame (or one holding a protected
-- frame) is changed only by the game's secure code.
local function restricted(obj)
    if type(obj) ~= "table" then return false end
    local locked = LX.onSlot[obj]
    if locked then return locked() end
    if not fighting() or type(obj.IsProtected) ~= "function" then return false end
    local ok, p = guard(obj.IsProtected, obj)
    return not ok or p == true
end

-- == Paint and hook handles ==
--
-- A handle's registration runs until PinnoUI saw API.Off or me.Unhook run on it, or, under the
-- fit check, Daylight UI ended it (Daylight.Windows.Ended). A hook hears only while its
-- dispatcher also sits where me.Hook put it (Daylight.Windows.Detached). A detached hook that is
-- still registered is retired through me.Unhook before its hook is made again.

local function live(h)
    if h == nil or h == false or ended[h] then return false end
    return not (checked() and DW.Ended(h))
end

local function hears(h) return live(h) and not DW.Detached(h) end

local function stopPaint(h)
    if not DW.Off(h) or (checked() and not DW.Ended(h)) then return false end
    ended[h] = true
    return true
end

local function unhook(h)
    if not DW.Unhook(h) or (checked() and not DW.Ended(h)) then return false end
    ended[h] = true
    return true
end

-- == PinnoUI's own writes ==
--
-- mine: PinnoUI is writing to a Daylight UI piece, so the recorders below keep nothing of it.
-- quiet: no hook callback dresses (PinnoUI is calling a painter of Daylight UI's).

local mine, quiet = 0, 0

local function afterQuietly(ok, ...)
    mine, quiet = mine - 1, quiet - 1
    return ok, ...
end

local function quietly(f, ...)
    mine, quiet = mine + 1, quiet + 1
    return afterQuietly(guard(f, ...))
end

local function afterCapture(ok, ...)
    quiet = quiet - 1
    return ok, ...
end

-- == Daylight UI's paints of a recolored piece, recorded ==
--
-- While PinnoUI dresses a piece or owes it back, each of Daylight UI's writes to its color is
-- kept: its last SetVertexColor, and the SetGradient after it, as plain numbers (Daylight UI
-- reuses its color objects). n counts the writes, and gn is n at the last SetGradient, so a flat
-- write after it (another painter's) does not hide that the gradient was written. A piece given
-- back is no longer recorded: its record goes, and the post-hooks return at once.

local recs = setmetatable({}, WEAK)
local tapped = setmetatable({}, WEAK)               -- texture -> { vc, grad }: the setters hooked

local function noteVertex(t, ...)
    if recs[t] == nil or mine > 0 then return end
    local r = recs[t]
    r.vn = select("#", ...)
    r.v1, r.v2, r.v3, r.v4 = ...
    r.grad, r.fresh, r.n, r.last = false, false, r.n + 1, "vc"
    if MX.lines[t] then MX.Wrote() end
end

local function noteGradient(t, o, lo, hi)
    if recs[t] == nil or mine > 0 then return end
    local r = recs[t]
    if type(lo) ~= "table" or type(hi) ~= "table" then return end
    r.go = o
    r.l1, r.l2, r.l3, r.l4 = lo.r, lo.g, lo.b, lo.a
    r.h1, r.h2, r.h3, r.h4 = hi.r, hi.g, hi.b, hi.a
    r.grad, r.fresh, r.n, r.last = true, false, r.n + 1, "grad"
    r.gn = r.n
    if MX.lines[t] then MX.Wrote() end
end

local function tapVertex(t) hooksecurefunc(t, "SetVertexColor", noteVertex) end
local function tapGradient(t) hooksecurefunc(t, "SetGradient", noteGradient) end

-- t's record, its setters watched first; nil when a setter could not be watched (tried again at
-- the next watch) or its color read.
local function watch(t)
    local tp = tapped[t]
    if not tp then
        tp = {}
        tapped[t] = tp
    end
    if not tp.vc then tp.vc = try(tapVertex, t) end
    if not tp.grad then tp.grad = type(t.SetGradient) ~= "function" or try(tapGradient, t) end
    if not (tp.vc and tp.grad) then return nil end
    local r = recs[t]
    if r then return r end
    local ok, a, b, c, d = guard(t.GetVertexColor, t)
    if not ok then return nil end
    r = { n = 0, fresh = true, vn = 4, v1 = a, v2 = b, v3 = c, v4 = d, grad = false }
    recs[t] = r
    return r
end

-- Whether t's paint by Daylight UI is kept. A piece seen for the first time was painted before it
-- was watched, so its own painter of Daylight UI's (paint, one piece) draws it once more.
local function keep(t, paint, a1, a2)
    local r = watch(t)
    if not r then return false end
    if not r.fresh then return true end
    quiet = quiet + 1
    local ok, done = afterCapture(guard(paint, a1, a2))
    return ok and done == true and not r.fresh
end

-- Draws t as Daylight UI last drew it, from a copy of its record, with nothing recorded.
local function replay(t)
    local r = recs[t]
    check(r ~= nil and not r.fresh)
    local s = {}
    for k, v in pairs(r) do s[k] = v end
    check(quietly(Render.Redraw, t, s))
    if not s.grad and s.vn >= 3 then
        local ok, a, b, c = guard(t.GetVertexColor, t)
        check(ok and near(a, s.v1) and near(b, s.v2) and near(c, s.v3))
    end
end

-- == What PinnoUI changed, and how each goes back ==
--
-- undo[obj][tag] = { route, obj, plain, p1, native, n1, n2 }. route is "public" (the paint's
-- pieces), a hook's name, or "away" (outstanding at once: PinnoUI's own pieces to hide, a layout
-- to put back). A piece whose route no longer runs is outstanding until it went back. native(n1,
-- n2), a Daylight UI painter, is used under the fit check and returns false when its
-- internals are not there; plain(obj, p1) uses only the piece's own methods. Each raises when the
-- piece did not go back. byRoute indexes the notes by route, so a pass reads only the notes whose
-- route no longer runs.

local queue, again, syncStand
local undo = {}
local byRoute = {}                                  -- route -> { note -> true }
local painted = setmetatable({}, WEAK)              -- header line -> { n, part, f } (unwritten, below)
local held = setmetatable({}, WEAK)                 -- hidden Daylight UI piece -> { want, route, cond, stand }

local function marked(obj, tag) return undo[obj] ~= nil and undo[obj][tag] ~= nil end

local function reroute(u, r)
    if u.route == r then return end
    local old = u.route and byRoute[u.route]
    if old then
        old[u] = nil
        if next(old) == nil then byRoute[u.route] = nil end
    end
    u.route = r
    if r == nil then return end
    local set = byRoute[r]
    if not set then
        set = {}
        byRoute[r] = set
    end
    set[u] = true
end

-- Notes how obj's tag goes back, or, noted already, takes it up for route r again.
local function mark(obj, tag, r, plain, p1, native, n1, n2)
    local t = undo[obj]
    if not t then
        t = {}
        undo[obj] = t
    end
    local u = t[tag]
    if u then
        if u.route ~= r then noted = noted + 1 end
        reroute(u, r)
        if native then u.native, u.n1, u.n2 = native, n1, n2 end
        return
    end
    u = { obj = obj, tag = tag, plain = plain, p1 = p1, native = native, n1 = n1, n2 = n2 }
    t[tag] = u
    reroute(u, r)
    noted = noted + 1
end

-- A piece that went back is no longer watched for PinnoUI.
local function settled(obj, tag)
    if tag == "color" and not painted[obj] then recs[obj] = nil end
    if tag == "shown" then held[obj] = nil end
end

-- Drops a note without running it: the piece is Daylight UI's again by other means.
local function forget(obj, tag)
    local t = undo[obj]
    if not (t and t[tag]) then return end
    reroute(t[tag], nil)
    t[tag] = nil
    if next(t) == nil then undo[obj] = nil end
    settled(obj, tag)
end

local running
running = function(route)
    if route == "away" then return false end
    if route == "public" then return on end
    return on and (hooks[route] ~= nil or QX.hooks[route] ~= nil or QX.paints[route] ~= nil or LX.hooks[route] ~= nil or LX.routes[route] == true)
end

-- Gives one note back: true when it went back; false and true when it waits for the fight's end.
-- A Daylight UI painter that fails leaves the piece to its own methods.
local function restore(u)
    if restricted(u.obj) then return false, true end
    if u.native and checked() then
        local ok, done = quietly(u.native, u.n1, u.n2)
        if ok and done then return true end
    end
    return try(u.plain, u.obj, u.p1), false
end

-- Gives back obj's tag now. One that refuses stays outstanding, and the next frame's pass starts
-- its tries (inside a pass, that pass's own).
local function giveBack(obj, tag)
    local u = undo[obj] and undo[obj][tag]
    if not u then return true end
    if restore(u) then
        forget(obj, tag)
        return true
    end
    reroute(u, "away")
    noted = noted + 1
    if not QX.working then queue() end
    return false
end

-- The notes whose route no longer runs, as a list.
local function outstanding()
    local list = {}
    for r, set in pairs(byRoute) do
        if not running(r) then
            for u in pairs(set) do list[#list + 1] = u end
        end
    end
    return list
end

-- Gives back every outstanding note. Returns whether some are left, and whether they wait for
-- the fight's end.
local function giveBackOutstanding()
    local left, wait = false, false
    for _, u in ipairs(outstanding()) do
        local t = undo[u.obj]
        if t and t[u.tag] == u and not running(u.route) then
            local done, later = restore(u)
            if done then
                if t[u.tag] == u then forget(u.obj, u.tag) end
            else
                left, wait = true, wait or later
            end
        end
    end
    return left, wait
end

-- == Hidden pieces ==
--
-- A Daylight UI piece PinnoUI hides is watched (its Show, Hide and SetShown) while it is held:
-- each call notes the state Daylight UI asks, a piece Daylight UI shows is hidden again, and a
-- stand-in follows it. It goes back to that state, never to one remembered from before.

local eyed = setmetatable({}, WEAK)                 -- piece -> { show, hide, shown }: the setters hooked

local function asked(obj, want)
    local s = held[obj]
    if s == nil or mine > 0 then return end
    s.want = want
    if s.stand then s.stand.follow = false end
    if not on then return end
    if not checked() then return queue() end
    if s.stand then again(syncStand, obj, s.stand) end
    if not want and s.stand and s.stand.top then QX.Dim(obj, s.stand) end
    if want and running(s.route) and (s.cond == nil or s.cond(obj)) then
        if restricted(obj) then dirty = true else quietly(obj.Hide, obj) end
    end
end

local function onShow(obj) if held[obj] ~= nil then asked(obj, true) end end
local function onHide(obj) if held[obj] ~= nil then asked(obj, false) end end
local function onShown(obj, v) if held[obj] ~= nil then asked(obj, v and true or false) end end
local function eyeShow(obj) hooksecurefunc(obj, "Show", onShow) end
local function eyeHide(obj) hooksecurefunc(obj, "Hide", onHide) end
local function eyeShown(obj) hooksecurefunc(obj, "SetShown", onShown) end

local function eye(obj)
    local e = eyed[obj]
    if not e then
        e = {}
        eyed[obj] = e
    end
    if not e.show then e.show = try(eyeShow, obj) end
    if not e.hide then e.hide = try(eyeHide, obj) end
    if not e.shown then e.shown = type(obj.SetShown) ~= "function" or try(eyeShown, obj) end
    return e.show and e.hide and e.shown
end

-- Puts a held piece in the shown state Daylight UI last asked for it, and sees it there.
local function putShown(obj)
    local s = held[obj]
    if not s then return end
    check(quietly(obj.SetShown, obj, s.want))
    local ok, now = guard(obj.IsShown, obj)
    check(ok and (now == true) == s.want)
end

-- Hides a piece of Daylight UI's for route. cond(obj), when given, says whether it stays hidden;
-- stand, PinnoUI's stand-in over it. False when it cannot be hidden now (it cannot be watched,
-- or a protected one in a fight): it is tried again.
local function hide(obj, route, cond, stand)
    if not eye(obj) then
        dirty = true
        return false
    end
    local ok, now = guard(obj.IsShown, obj)
    if not ok then
        dirty = true
        return false
    end
    local s = held[obj]
    if not s then
        s = { want = now == true }
        held[obj] = s
    end
    s.route, s.cond, s.stand = route, cond, stand
    mark(obj, "shown", route, putShown)
    if now ~= true then return true end
    if restricted(obj) then
        dirty = true
        return false
    end
    if not quietly(obj.Hide, obj) then
        dirty = true
        return false
    end
    return true
end

local function putWidth(obj, had)
    obj:SetWidth(had)
    check(near(obj:GetWidth(), had))
end

local function putHeight(obj, had)
    obj:SetHeight(had)
    check(near(obj:GetHeight(), had))
    QX.TabMoved(obj)
end

-- Daylight UI keeps where the picked tab's line lay at its pick, and the next pick's line travels
-- from there (Parts.PickWash, Windows/Parts.lua 979-1033). A tab's rest that took another height
-- has it noted again, so the line travels at the height it has now. rests: a line's rest -> its tab.
QX.rests = setmetatable({}, WEAK)

QX.TabMoved = function(rest)
    local b = QX.rests[rest]
    if b then DW.NotePick(b, b.line, rest) end
end

-- Sets a piece's height (or width) to px physical px on frame's grid, noting the size it had.
local function size(obj, route, px, frame, wide)
    if not (type(px) == "number" and px > 0) or restricted(obj) then return end
    local tag = wide and "w" or "h"
    if not marked(obj, tag) then
        local ok, had = guard(wide and obj.GetWidth or obj.GetHeight, obj)
        if not (ok and readable(had)) then return end
        mark(obj, tag, route, wide and putWidth or putHeight, had)
    else
        mark(obj, tag, route)
    end
    local n = Geometry.Px(frame or obj:GetParent(), px)
    if wide then return obj:SetWidth(n) end
    local moved = QX.rests[obj] and not near(obj:GetHeight(), n)
    obj:SetHeight(n)
    if moved then QX.TabMoved(obj) end
end

local function putAlpha(obj, had)
    obj:SetAlpha(had)
    check(near(obj:GetAlpha(), had))
end

-- An alpha set on a piece of Daylight UI's, noting the plain alpha it had (a secret one: left alone).
local function fade(obj, route, a)
    if not marked(obj, "alpha") then
        local ok, had = guard(obj.GetAlpha, obj)
        if not (ok and readable(had)) then return end
        mark(obj, "alpha", route, putAlpha, had)
    else
        mark(obj, "alpha", route)
    end
    obj:SetAlpha(a)
end

-- Notes a recolored piece: it goes back through native(n1, n2) under the fit check, else as
-- Daylight UI last drew it.
local function recolor(tex, route, native, n1, n2)
    mark(tex, "color", route, replay, nil, native, n1, n2)
end

-- PinnoUI's own piece shown, or noted to be hidden (tried until it is).
local function showOwn(t)
    forget(t, "away")
    t:Show()
end

local function hideOwn(t)
    t:Hide()
    check(not t:IsShown())
end

local function away(t)
    if type(t) == "table" then mark(t, "away", "away", hideOwn) end
end

-- A ground: PinnoUI's frame in host, which holds a housing's place, size and shown state and
-- draws nothing. Its art is host's own textures. The client can give a child frame another level
-- than it was set, so art on a child frame can come to lie over the controls it was put under; a
-- frame's own textures are under all its child frames. clear(ground) hides the art with it.
local function ground(host, clear)
    local g = CreateFrame("Frame", nil, host)
    g:EnableMouse(false)
    local hideFrame = g.Hide
    function g:Hide()
        clear(self)
        hideFrame(self)
    end
    return g
end

-- == The public paint: shell, body, top line, header rule ==

-- The header tint, down to the header rule while the rule shows. A window that hides its header
-- hides its rule (Bags' ApplyHeader, after its repaint), and the tint goes with it.
local function paintBand(f, b)
    local v = valuesFor(f)
    local r = b.rule
    local below
    if r and (v.header.alpha > 0 or v.titleBar or v.headerFoot) then
        local ok, shownNow = guard(r.IsShown, r)
        if ok and shownNow == true then below = select(5, r:GetPoint(1)) end
    end
    LX.LayBand(f, b, v, readable(below) and below or nil)
end

-- How far more a piece on frame f, at units from the body's edge, stands in to start inside the border of look v.
LX.Inset = function(f, v, at) return math.max(0, Geometry.Px(f, Render.EdgePx(v.border)) - at) end

-- Paints strip t as the title bar of window f, high units tall: in the title bar's color bar, else in layer v.
LX.TitleBar = function(t, v, bar, f, high)
    local ok, wide = guard(f.GetWidth, f)
    local px = Geometry.Px(f, 1)
    Render.TitlePaint(t, v, bar or nil, ok and readable(wide) and wide / px or nil, high / px, 1 / ns.Player.REF / px)
end

-- The header tint of body b on window f, down to below (units from its top, negative), and the line under it in a look that has one
-- (headerFoot); nil: none.
LX.LayBand = function(f, b, v, below)
    if below and (v.header.alpha > 0 or v.titleBar) then
        local d = LX.Inset(f, v, 0)
        b.band = b.band or Render.Solid(f, "BACKGROUND", Render.GROUND.tint)
        b.band:ClearAllPoints()
        b.band:SetPoint("TOPLEFT", b, "TOPLEFT", d, -d)
        b.band:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", -d, below)
        LX.TitleBar(b.band, v.header, v.titleBar, b, -below)
        b.band:Show()
    elseif b.band then
        Render.TitleAway(b.band)
    end
    local line = v.headerFoot
    local a = below and line and shown(line) or 0
    if a > 0 then
        local d = LX.Inset(f, v, 0)
        b.bandFoot = b.bandFoot or Render.Solid(f, "BACKGROUND", Render.GROUND.tint + 1)
        b.bandFoot:ClearAllPoints()
        b.bandFoot:SetPoint("TOPLEFT", b, "TOPLEFT", d, below)
        b.bandFoot:SetPoint("TOPRIGHT", b, "TOPRIGHT", -d, below)
        b.bandFoot:SetHeight(Geometry.Px(f, line.size))
        Render.Paint(b.bandFoot, line.color, a)
        b.bandFoot:Show()
    elseif b.bandFoot then
        b.bandFoot:Hide()
    end
end

-- Body b's background, border and inner shadow in the look v. noWell: MX.Back draws its background, and its shadow's
-- area ends at the hole.
LX.PaintShell = function(b, v, noWell)
    local w, h = Geometry.SizePx(b.measure or b.host)
    Render.HousingPaint(b.housing, { w = w, h = h, cut = 0,
        well = { color = v.body.color, alpha = noWell and 0 or v.body.alpha } })
    local px = Render.EdgePx(v.border)
    Render.EdgesLay(b.edges, v.border)
    Render.BoxEdge(b.edges, v.border.color, v.border.alpha)
    Render.InnerShadePaint(b.shade, v.shadow.color, v.shadow.alpha, v.shadow.size, px, noWell)
    LX.Glow(b, v)
end

-- Fill o (Render.Leaning) leans as Daylight UI's shell s does.
LX.Lean = function(o, s) Render.LeanLay(o, Daylight.Shells.Read(s, {})) end

-- How far button b's ends lean in px, 0 for one that is square or too narrow, and its size in px: nil while it is not laid out yet, or
-- when nothing asks for it (moves: ButtonMotion.lua does).
LX.LeanOf = function(b, moves)
    local slant = ns.Links.Global("panel.slant")
    if not (slant or moves) then return 0 end
    local ok, w, h = guard(b.GetSize, b)
    if not (ok and readable(w) and readable(h)) then return 0 end
    local px, B = Geometry.Px(b, 1), Style.COMIC.button
    w, h = w / px, h / px
    if h <= 0 or w <= 0 then return 0 end
    return slant and w >= B.wide * h and h * B.lean or 0, w, h
end

-- Daylight UI's border glow round body b: the one of the shell the body stands in for (b.shell).
LX.Glow = function(b, v) Daylight.Shells.Glow(b.host, b, b.shell, v.border.color, v.border.color) end

-- The body under window f: background (Render.Housing), border (Render.Edges), the inner shadow and the header
-- tint, all the window's own textures under its others (ground). A body with a hole (b.holeOf, the
-- world map's quest-log area) draws its background round it (MX.Back).
local function paintBody(f, b)
    if b.when and not b.when() then
        b:Hide()
        return
    end
    local v = valuesFor(f)
    showOwn(b)
    local hole = b.holeOf and b.holeOf() or nil
    LX.PaintShell(b, v, hole ~= nil)
    if b.holeOf then MX.Back(b, hole, v.body) end
    paintBand(f, b)
end

-- The header rule's Show, Hide and SetShown are watched once a rule, so the tint follows it.
local ruleOf = setmetatable({}, WEAK)               -- header rule -> its host window
local ruleWatched = setmetatable({}, WEAK)

local function onRuleShown(r)
    local f = ruleOf[r]
    local b = f and bodies[f]
    if not (on and b and b.rule == r and dressed[f] and hostOn(f)) then return end
    if not checked() then return queue() end
    again(paintBand, f, b)
end

local function watchRule(r)
    hooksecurefunc(r, "Show", onRuleShown)
    hooksecurefunc(r, "Hide", onRuleShown)
    if type(r.SetShown) == "function" then hooksecurefunc(r, "SetShown", onRuleShown) end
end

local stale, showHooked

local function clearBody(b)
    if b.back then
        for _, t in pairs(b.back) do t:Hide() end
    end
    if b.band then b.band:Hide() end
    if b.bandFoot then b.bandFoot:Hide() end
    LX.TitleAway(b)
    if b.shade then Render.InnerShadeAway(b.shade) end
    if b.housing then Render.HousingHide(b.housing) end
    if b.edges then Render.EdgesAway(b.edges) end
    Daylight.Shells.GlowAway(b)
end

-- A window's title on its tag (Links.TitleTag): Daylight UI's own title text recolored where it stands, over a cell from the window's top
-- left corner to under the text, behind the window's portrait. b.title: { fs, f, b, cell, had }, had the text's color
-- as Daylight UI last set it. Its text, color and place are watched, and the cell follows on the next frame.
LX.TitleAway = function(b)
    local t = b.title
    if not (t and t.on) then return end
    t.on, t.at = false, nil
    ns.Passage.Forget(t)
    Render.CellAway(t.cell)
    quietly(DW.PlainFace, t.fs, false)
    giveBack(t.fs, "spot")
    giveBack(t.fs, "rise")
    LX.TitleHome(t)
    if t.had then quietly(Render.TextColor, t.fs, t.had, t.had[4]) end
    LX.Sheet.Level(b)
end

-- Takes the title off body b and follows its text no more. TitleAway alone waits for the text to be fit for a tag again.
LX.TitleDrop = function(b)
    if not b.title then return end
    LX.TitleAway(b)
    b.spare, b.title = b.title.cell, nil
end

-- The hover of a housing or tile o: its heat, 0 to 1, eases to where the pointer asks (Passage.Light) and paint(heat) draws it.
-- No to: it is over.
LX.Heat = function(o, to, paint)
    if not to then return ns.Passage.Forget(o) end
    paint(ns.Passage.Lit(o))
    ns.Passage.Light(o, to > 0, function(_, heat) paint(heat) end)
end

-- Brings piece o to W units wide, eased from the width it has. o.lay(w) draws it, o.wide: the width it goes to, o.at: the one it has now.
-- px: a px in its units.
LX.EaseWide = function(o, W, px)
    if o.wide ~= W then
        o.from, o.wide = o.at, W
        ns.Passage.Forget(o)
    end
    if not o.at or math.abs(o.at - W) < px then return o.lay(W) end
    o.lay(o.at)
    ns.Passage.Light(o, true, function(_, share) o.lay(o.from + (o.wide - o.from) * share) end)
end

-- Lays the tag of title t on body b, W by H units and leaning lean, in look { color, alpha }. A tag that is there already eases to a new width.
-- t.wide: the width it goes to, t.at: the one it has now. Its opacity is t.alpha, the one Daylight UI last gave the text: while new words fade in
-- the client reads the fade's.
LX.LayTag = function(t, b, inset, W, H, lean, look)
    local px, line = Geometry.Px(t.f, 1), Style.COMIC.tag.line
    t.cell = t.cell or Render.Cell(t.f, "BACKGROUND", 6)
    t.cell.box:ClearAllPoints()
    t.cell.box:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
    t.lay = function(w)
        t.at = w
        t.cell.box:SetSize(w, H)
        Render.CellPaint(t.cell, w / px, H / px, lean / px, "corner", { color = look.color, alpha = look.alpha * t.alpha },
            { color = Style.COMIC.ink, alpha = t.alpha * (t.look and look.alpha or 1), size = line })
    end
    LX.EaseWide(t, W, px)
end

-- How far window title t stands over its place in Daylight UI's header.
LX.Lifted = function(t)
    return marked(t.fs, "rise") and select(5, t.fs:GetPoint(1)) == t.y and t.y - t.own or 0
end

-- How far words whose middle is mid units under the top of a tag H units high go up to stand in the middle of its color. px: a px in its units.
LX.TitleUp = function(H, mid, px)
    local C = Style.COMIC.tag
    return math.max(0, mid - (H * (1 - C.lift / 2) - C.line * px) / 2)
end

-- Stands window title t up units over its place in Daylight UI's header.
LX.LiftTitle = function(t, up)
    local fs = t.fs
    local p, to, at, x, y = fs:GetPoint(1)
    if fs ~= t.f.title or p ~= "TOPLEFT" or not readable(y) then return end
    local own = y - LX.Lifted(t)
    if up <= 0 and own == y then return end
    mark(fs, "rise", "public", function() fs:SetPoint(p, to, at, x, t.own) end)
    t.own, t.y = own, own + up
    quietly(fs.SetPoint, fs, p, to, at, x, t.y)
end

-- The words over t's own text show as strongly as the text would, in its row. The text stays unseen: its color brings an opacity too.
LX.OverAlpha = function(t)
    local row = t.fs:GetParent()
    quietly(t.fs.SetAlpha, t.fs, 0)
    t.b.words:SetAlpha(row:IsShown() and t.alpha * row:GetAlpha() or 0)
end

-- Draws title t on the window, up units over its own text, in color c. Daylight UI's list cuts off what stands over its first row, so the
-- text itself cannot go up. It stays where it is, unseen.
LX.TitleOver = function(t, up, c)
    local fs, b = t.fs, t.b
    b.words = b.words or Render.Text(t.f)
    Render.Face(b.words, fs:GetFont())
    b.words:SetShadowColor(fs:GetShadowColor())
    b.words:SetText(fs:GetText())
    b.words:ClearAllPoints()
    b.words:SetPoint("TOPLEFT", fs, "TOPLEFT", 0, up)
    Render.TextColor(b.words, c)
    local function follow() if b.title and b.title.over then LX.OverAlpha(b.title) end end
    for _, name in ipairs({ "SetAlpha", "Show", "Hide", "SetShown" }) do MX.HookOnce(fs:GetParent(), name, follow) end
    t.over = true
    LX.OverAlpha(t)
end

LX.TitleHome = function(t)
    if not t.over then return end
    t.over = nil
    t.b.words:SetAlpha(0)
    quietly(t.fs.SetAlpha, t.fs, t.alpha)
end

-- The title of a window built to its drawing: its words, wide units long, in a tag of one height in the window's corner.
LX.CornerTitle = function(t, b, look, wide)
    local fs, f, C = t.fs, t.f, Style.COMIC
    local inset, T, size = LX.Inset(f, valuesFor(f), 0), C.tag, Style.TYPE.title.size
    if not (readable(wide) and wide > 0) or fs:IsShown() == false then return LX.TitleAway(b) end
    local ref = 1 / ns.Player.REF
    if not t.on then
        local ok, r, g, bl, a = guard(fs.GetTextColor, fs)
        if ok and readable(r) and readable(g) and readable(bl) and readable(a) then t.had = { r, g, bl, a } end
        t.on = true
        quietly(DW.PlainFace, fs, true, ns.Media.FontFile(Style.TYPE.title.font), size)
        return LX.PaintTitle(b)                         -- its new font has another width
    end
    LX.KeepSpot(fs, "public")
    quietly(function()
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", b, "TOPLEFT", inset + (T.x - T.line) * ref, -(inset + T.high / 2 * ref))
    end)
    LX.LayTag(t, b, inset, wide + T.room * ref, T.high * ref, T.high * ref * T.lean, look)
    quietly(Render.TextColor, fs, look.text, 1)
    LX.Sheet.Level(b)
end

LX.PaintTitle = function(b)
    local t = b.title
    local look = t and (t.look or ns.Links.TitleTag())
    if not look then return LX.TitleAway(b) end
    local fs, f = t.fs, t.f
    local okW, wide = guard(fs.GetUnboundedStringWidth, fs)
    local okR, own = guard(fs.GetWidth, fs)
    local okT, top = guard(b.GetTop, b)
    local okL, left = guard(b.GetLeft, b)
    if Style.WINDOW.drawn[idOf[f]] or Style.WINDOW.pages[f:GetName()] then return LX.CornerTitle(t, b, look, okW and wide) end
    local okB, foot = guard(fs.GetBottom, fs)
    local okX, x = guard(fs.GetLeft, fs)
    if not (okW and okR and okT and okL and okB and okX and readable(wide) and readable(own) and readable(top) and readable(left)
        and readable(foot) and readable(x)) or wide <= 0 or own <= 0 or fs:IsShown() == false then
        return LX.TitleAway(b)
    end
    local C, px, inset = Style.COMIC, Geometry.Px(f, 1), LX.Inset(f, valuesFor(f), 0)
    local pad = C.tag.pad * px
    foot = foot - LX.Lifted(t)
    local H = top - foot + pad / 2 - inset
    if H <= 0 then return LX.TitleAway(b) end
    local lean = H * C.tag.lean
    local W = x - left + math.min(wide, own) + pad + lean - inset
    local up = LX.TitleUp(H, top - foot - fs:GetHeight() / 2 - inset, px)
    if not t.look then LX.LiftTitle(t, up) end
    LX.LayTag(t, b, inset, W, H, lean, look)
    local fresh = not t.on
    if fresh then
        local ok, r, g, bl, a = guard(fs.GetTextColor, fs)
        if ok and readable(r) and readable(g) and readable(bl) and readable(a) then t.had = { r, g, bl, a } end
        quietly(DW.PlainFace, fs, true, ns.Media.FontFile(Style.TYPE.title.font), t.px)
    end
    t.on = true
    if fresh then return LX.PaintTitle(b) end           -- its new font has another width
    if t.look then LX.TitleOver(t, up, look.text) end
    quietly(Render.TextColor, fs, look.text, t.over and 0 or 1)
    LX.Sheet.Level(b)
end

do

local titles, due = setmetatable({}, WEAK), {}      -- title text -> its body's title; the ones to follow
local function follow()
    for fs in pairs(due) do
        due[fs] = nil
        local t = titles[fs]
        if t and on and t.b.title == t and t.b:IsShown() then again(LX.PaintTitle, t.b) end
    end
end

local function moved(fs)
    if mine > 0 or not titles[fs] then return end
    due[fs] = true
    MX.Soon(follow)
end

local function recolored(fs, r, g, b, a)
    local t = titles[fs]
    if mine > 0 or not (t and t.on) then return end
    if readable(r) and readable(g) and readable(b) then t.had = { r, g, b, readable(a) and a or 1 } end
    if t.over then LX.OverAlpha(t) end
    moved(fs)
end

local function faded(fs, a)
    local t = titles[fs]
    if mine > 0 or not t then return end
    t.alpha = readable(a) and a or 1
    if t.over then LX.OverAlpha(t) end
    moved(fs)
end

-- The opacity text fs has with no animation over it, 1 while one runs.
local function still(fs)
    for _, g in ipairs({ fs:GetAnimationGroups() }) do if g:IsPlaying() then return 1 end end
    local ok, a = guard(fs.GetAlpha, fs)
    return ok and readable(a) and a or 1
end

-- Every title at Daylight UI's text scale as it is now.
ns.me.On("StyleChanged", function()
    for fs, t in pairs(titles) do
        if t.on and t.b.title == t then
            quietly(DW.PlainFace, fs, true, ns.Media.FontFile(Style.TYPE.title.font),
                Style.WINDOW.drawn[idOf[t.f]] and Style.TYPE.title.size or t.px)
            moved(fs)
        end
    end
end)

-- Title text fs of window f on body b, px reference px high (nil: Daylight UI's size). look: its tag's { color, alpha, text }, nil: the title
-- tags' own.
LX.Title = function(b, f, fs, px, look)
    if type(fs) ~= "table" or type(fs.GetUnboundedStringWidth) ~= "function" then return end
    if b.title and b.title.fs ~= fs then LX.TitleAway(b) end
    if not titles[fs] then
        for _, name in ipairs({ "SetText", "SetFormattedText", "SetPoint", "Show", "Hide", "SetShown" }) do MX.HookOnce(fs, name, moved) end
        MX.HookOnce(fs, "SetTextColor", recolored)
        MX.HookOnce(fs, "SetAlpha", faded)
    end
    if not (b.title and b.title.fs == fs) then
        b.title = { fs = fs, f = f, b = b, cell = b.title and b.title.cell or b.spare, alpha = titles[fs] and titles[fs].alpha or still(fs) }
        titles[fs] = b.title
    end
    b.title.px, b.title.look = px, look
    LX.PaintTitle(b)
    moved(fs)
end

end

-- PinnoUI's body on frame f, unpainted: over anchor (nil: f). apart: its shadow on an area of its own.
LX.MakeShell = function(f, anchor, apart)
    local b = ground(f, clearBody)
    b:SetAllPoints(anchor or f)
    b.measure, b.host = anchor, f
    Render.Housing(b, { id = "window", on = f })
    b.edges = Render.Edges(f, b)
    if apart then
        b.area = CreateFrame("Frame", nil, b)
        b.area:SetAllPoints(b)
        b.area:EnableMouse(false)
    end
    b.shade = Render.InnerShade(b, b.area, f)
    return b
end

-- anchor: the region the body covers (nil: f). The third argument has no effect. quiet: no script of
-- PinnoUI's on the body (a game window's, and the quest journal's, which Daylight UI puts inside the
-- world map in controller mode: a script inside the map runs inside the game's opening of it, Daylight
-- UI's test_mapopen); its inner shadow is laid on an area frame of its own, which a hole can end short
-- of the body's right (MX.Back).
local function bodyOf(f, anchor, _, quiet)
    local b = bodies[f]
    if b then return b end
    b = LX.MakeShell(f, anchor, quiet)
    if quiet then
        Render.WatchScreen(b)
        bodies[f] = b
        return b
    end
    local function follow()
        if not on then return end
        if not checked() then return queue() end
        if not b:IsShown() then return end
        if showHooked[f] == true and not f:IsShown() then
            stale[f] = true
        else
            again(paintBody, f, b)
        end
    end
    b:SetScript("OnSizeChanged", follow)
    Render.WatchScreen(b, follow)
    bodies[f] = b
    return b
end

-- The body painted on window f, with its header rule watched. A game window's body is quiet and
-- follows its shell's hole.
local function dressBody(f, parts)
    local game = (MX.kind[f] or "window") ~= "window"
    local b = bodyOf(f, nil, nil, game)
    if game and not b.holeOf then b.holeOf = function() return DW.Map.Hole(partsOf[f] and partsOf[f].shell) end end
    b.shell = type(parts.shell) == "table" and parts.shell or nil
    local r = type(parts.rule) == "table" and parts.rule.GetPoint and parts.rule or nil
    b.rule = r
    if r then
        ruleOf[r] = f
        if ruleWatched[r] == nil then ruleWatched[r] = try(watchRule, r) end
    end
    paintBody(f, b)
    if not game then LX.Title(b, f, parts.title) end
end

-- The top line or header rule, recolored after Daylight UI's paint, with Daylight UI's writes
-- counted then: off, each must be written again by Daylight UI's repaint (or another painter's)
-- before it counts as given back. Claimed by another painter: its look, and only PinnoUI's size
-- goes back. A claim list that cannot be read leaves the line as it is.
local function headerLine(f, r, part, v)
    if type(r) ~= "table" or not r.SetVertexColor then return end
    local claim = DW.Claimed(part, MX.kind[f])
    if claim == nil then return end
    if claim then
        painted[r] = nil
        recs[r] = nil
        MX.lines[r] = nil
        giveBack(r, "h")
        giveBack(r, "spot")
        return
    end
    local rec = watch(r)
    if not rec then
        dirty = true
        return
    end
    quietly(Render.Paint, r, v.color, shown(v))
    local at = painted[r]
    if not at then
        at = {}
        painted[r] = at
    end
    at.n, at.part, at.f = rec.n, part, f
    if part == "topLine" and (MX.kind[f] or "window") ~= "window" then MX.lines[r] = true end
    size(r, "public", v.size)
    if part == "topLine" then LX.Hang(f, r, valuesFor(f)) end
end

-- A window whose own switch went off while the windows stay on: its shell, PinnoUI's body and
-- the header lines' sizes go back now (what refuses is tried again), and its header lines'
-- colors by Daylight UI's repaint (unwritten, below). A shell noted while it waited to be hidden
-- goes back too.
local function undress(f, parts)
    waiting[f] = nil
    local was = dressed[f]
    dressed[f] = nil
    if type(parts.shell) == "table" then giveBack(parts.shell, "shown") end
    for _, r in ipairs({ parts.topLine or false, parts.rule or false }) do
        if type(r) == "table" then
            MX.lines[r] = nil
            giveBack(r, "h")
            giveBack(r, "spot")
        end
    end
    local b = bodies[f]
    if b and (was or b:IsShown()) then away(b) end
    if was then
        loose = true
        noted = noted + 1
    end
end

-- A closed window's body is painted as it shows (its Show and SetShown, watched once), not at each
-- look change, so a setting change paints only the open windows' bodies. Daylight UI builds most
-- of these windows at login. Its shell and header lines are taken in Daylight UI's paint, open or
-- closed, so a later painter's paint of a header line stays on top. Its own OnShow scripts are set
-- with SetScript, which would drop a script hook, so the methods are watched instead. A window
-- that cannot be watched is painted closed. A game window's opening only asks for reconcile, which
-- paints its stale body on the next frame.
stale = setmetatable({}, WEAK)                      -- closed host window -> its body painted as it shows
showHooked = setmetatable({}, WEAK)
local dress

local function onWindowShow(f)
    if not on then return end
    if (MX.kind[f] or "window") ~= "window" then return MX.Opened(f) end
    if not (stale[f] and partsOf[f]) then return end
    if not checked() then return queue() end
    if not (dressed[f] and hostOn(f)) then return end
    stale[f] = nil
    again(dressBody, f, partsOf[f])
end

local function onWindowShown(f, v) if v then onWindowShow(f) end end

local function hookShow(f)
    hooksecurefunc(f, "Show", onWindowShow)
    if type(f.SetShown) == "function" then hooksecurefunc(f, "SetShown", onWindowShown) end
end

local function closed(f)
    local ok, s = guard(f.IsShown, f)
    if not ok or s == true then return false end
    if showHooked[f] == nil then showHooked[f] = try(hookShow, f) end
    return showHooked[f] == true
end

dress = function(f, parts)
    local game = (MX.kind[f] or "window") ~= "window"
    if not hostOn(f) or (game and not MX.Live()) then return undress(f, parts) end
    local shell = parts.shell
    if type(shell) == "table" and shell.Hide and shell.IsShown and not hide(shell, "public") then
        waiting[f] = true
        return
    end
    waiting[f] = nil
    dressed[f] = true
    local v = valuesFor(f)
    headerLine(f, parts.topLine, "topLine", v.topLine)
    headerLine(f, parts.rule, "rule", v.rule)
    if game then return MX.Dressed(f) end
    if closed(f) then
        stale[f] = true
        return
    end
    stale[f] = nil
    dressBody(f, parts)
end

-- Whether header line r (noted at) waits for Daylight UI's repaint: it is not written since
-- PinnoUI painted it. A line another painter has claimed since is its own. Under the version
-- check a top line counts once its paint is whole: with a paired accent, once a gradient was
-- written since (Frame.lua 496), whatever another painter wrote after it.
local function owed(r, at, pairedOf)
    local rec = recs[r]
    local done = rec ~= nil and rec.n > at.n
    if done and at.part == "topLine" and checked() and pairedOf() then
        done = rec.gn ~= nil and rec.gn > at.n
    end
    if done or (checked() and DW.Claimed(at.part, MX.kind[at.f]) == true) then
        painted[r] = nil
        if not marked(r, "color") then recs[r] = nil end
        return false
    end
    return true
end

-- How many header lines wait for Daylight UI's repaint, on windows not dressed now, each line's
-- kind noted in MX.owed. While on, only a window given back since (loose) can leave one.
local function unwritten()
    if on and not loose then return 0 end
    wipe(MX.owed)
    local n, paired = 0, nil
    local function pairedOf()
        if paired == nil then paired = DW.AccentPaired() == true end
        return paired
    end
    for r, at in pairs(painted) do
        if not (dressed[at.f] and hostOn(at.f)) and owed(r, at, pairedOf) then
            n = n + 1
            MX.owed[MX.kind[at.f] or "window"] = true
        end
    end
    if on and n == 0 then loose = false end
    return n
end

-- Where the paint's API.Off repaint moves things: each tab's width, and the anchors of the tabs,
-- title and sub line (Windows/Frame.lua 357-366 fits the tabs at the kit's width, not the Character
-- window's 30 px least: Character/Window.lua 143-165).
--
-- Workaround: the layout is read right before each API.Off and put back after it, so the window
-- keeps Daylight UI's own layout. The real fix is Daylight UI's: its window repainter could leave
-- a window that lays out its own tabs alone.
local function pointsOf(r)
    local n = r:GetNumPoints()
    check(readable(n))
    local out = {}
    for i = 1, n do
        local p, rel, relP, x, y = r:GetPoint(i)
        check(readable(x) and readable(y))
        out[i] = { p, rel, relP, x, y }
    end
    return out
end

local function entryOf(r, wide)
    local e = { r = r, points = pointsOf(r) }
    if wide then
        local w = r:GetWidth()
        check(readable(w))
        e.w = w
    end
    return e
end

-- Every "window" host's layout, read now, or nil when one read failed: the stop waits then. A
-- region with a layout still to put back keeps that one: it was read before an earlier repaint.
-- A game window's layout is never read or written: the window repaint does not reach it.
local function layouts()
    local out = {}
    for f, parts in pairs(partsOf) do
        if (MX.kind[f] or "window") ~= "window" then parts = {} end
        local list = {}
        local function add(r, wide)
            if type(r) ~= "table" or not r.GetPoint or marked(r, "layout") then return true end
            local ok, e = guard(entryOf, r, wide)
            if ok then list[#list + 1] = e end
            return ok
        end
        if type(parts.tabs) == "table" then
            for _, b in ipairs(parts.tabs) do
                if not add(b, true) then return nil end
            end
        end
        if not (add(parts.title) and add(parts.sub)) then return nil end
        out[#out + 1] = list
    end
    return out
end

local function putOne(_, e)
    if e.w then
        e.r:SetWidth(e.w)
        check(near(e.r:GetWidth(), e.w))
    end
    e.r:ClearAllPoints()
    for _, p in ipairs(e.points) do e.r:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
    local n = e.r:GetNumPoints()
    check(not readable(n) or n == #e.points)
end

-- Notes each layout to put back; giveBackOutstanding puts it, and keeps trying what refuses.
local function putLayouts(ls)
    for _, l in ipairs(ls) do
        for _, e in ipairs(l) do
            if not marked(e.r, "layout") then mark(e.r, "layout", "away", putOne, e) end
        end
    end
end

-- Stops paint h: Daylight UI repaints its windows' pieces (public API.Off), and the layout read
-- before is noted to go back. True once h is stopped; false when the layout or the stop failed.
local function release(h)
    local l = layouts()
    if not l or not stopPaint(h) then return false end
    putLayouts(l)
    return true
end

local paint

-- The paint function of kind ("window" or "gamewindow"): the one paint, told its kind.
local function painterOf(kind)
    local p = MX.painter[kind]
    if not p then
        p = function(f, parts, info) return paint(f, parts, info, kind) end
        MX.painter[kind] = p
    end
    return p
end
MX.PainterOf = painterOf

-- Asks Daylight UI to repaint kind's windows by public routes only: a paint claiming nothing,
-- stopped at once (API.Off repaints every window of its kind). One that will not stop waits, and
-- on again takes it up.
local function ask(kind)
    local h = DW.Paint(painterOf(kind), kind)
    if not h then return end
    if kind ~= "window" then
        if not stopPaint(h) then stopping[h] = kind end
    elseif not release(h) then
        stopping[h] = true
    end
end

-- One repaint may be asked a pass that starts the work, of each kind owed: an Apply, a fight's end
-- or equipment change, or a timed try. A pass queued for the next frame asks none, so a repaint
-- that leaves a line owed is asked again only on the timed tries (Windows.TRIES).
local askable = true

local function repaintAsk()
    askable = false
    asking = true
    local kinds = {}
    for kind in pairs(MX.owed) do kinds[#kinds + 1] = kind end
    for _, kind in ipairs(kinds) do try(ask, kind) end
    asking = false
end

-- == The Character window's body roles (guarded internals) ==

-- Daylight UI's own pages and tabs. Another addon's page or tab in the window (Glowey's Gear's
-- advisor) keeps its own look.
local OWN_PAGES = { character = true, pet = true, reputation = true, skills = true, pvp = true, currency = true,
    statistics = true }

local function ownPages()
    local out = {}
    for id, p in pairs(Char.Pages()) do
        if OWN_PAGES[id] then out[p] = true end
    end
    return out
end

-- Whether region r sits on one of Daylight UI's own pages.
local function onOwnPage(r)
    local pages, f = ownPages(), r
    for _ = 1, 10 do
        if type(f) ~= "table" or not f.GetParent then return false end
        if pages[f] then return true end
        f = f:GetParent()
    end
    return false
end

local internals, settle, stop

-- The state brought in line on the next frame, outside Daylight UI's own call.
local queued = false
queue = function()
    if queued or type(C_Timer) ~= "table" then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        if on then internals() else settle() end
    end)
end

-- Runs f; a failure leaves its pieces to be dressed again, from the next frame's pass on (inside a
-- pass, from its timed tries).
again = function(f, ...)
    if not try(f, ...) then
        dirty = true
        if not QX.working then queue() end
    end
end

-- Work for the next frame, outside the game's and Daylight UI's calls: a signal heard inside them
-- (a size change, the map's hole, a footer laid out) only asks for a job, and each job runs once
-- on the next frame however often it was asked. Jobs run in the order of their rank (MX.Rank), so
-- a job that an earlier job asks for runs later on the same frame. A job asked with MX.Twice runs
-- again on the frame after, after the work Daylight UI leaves for its own next frame.
do

local jobs, place, rank = {}, {}, {}                -- jobs by rank; job -> its place; job -> rank
local wants, twice = {}, {}                         -- job -> asked; job -> runs once more after
local soonDue, at = false, nil                      -- a timer asked; the place running now

local function runSoon()
    soonDue = false
    at = 1
    while jobs[at] do
        local j = jobs[at]
        if wants[j] then
            wants[j] = false
            again(j)
            if twice[j] then
                twice[j] = nil
                MX.Soon(j)
            end
        end
        at = at + 1
    end
    at = nil
end

-- A new job goes after every job of its rank or lower.
local function add(j)
    local r = rank[j] or 0
    local i = #jobs + 1
    while i > 1 and (rank[jobs[i - 1]] or 0) > r do i = i - 1 end
    table.insert(jobs, i, j)
    for k = i, #jobs do place[jobs[k]] = k end
    if at and i <= at then at = at + 1 end
end

MX.Rank = function(j, r) rank[j] = r end

MX.Soon = function(j)
    if wants[j] or type(C_Timer) ~= "table" then return end
    if not place[j] then add(j) end
    wants[j] = true
    if (at and place[j] > at) or soonDue then return end
    soonDue = true
    C_Timer.After(0, runSoon)
end

MX.Twice = function(j)
    twice[j] = true
    MX.Soon(j)
end

end

-- Post-hooks method name on t with fn, once. Each hook made is noted on its own, so a refused one
-- is tried again at the next call and a made one is never made twice. True once it is made.
MX.made = setmetatable({}, WEAK)                    -- t -> { name -> true once hooked }

MX.HookOnce = function(t, name, fn)
    local m = MX.made[t]
    if not m then
        m = {}
        MX.made[t] = m
    end
    if not m[name] then m[name] = try(hooksecurefunc, t, name, fn) end
    return m[name]
end

-- PinnoUI's own pieces that depend on a hook, hidden when it ends.
local function awayOwn(name)
    if name == "page" then
        for _, o in pairs(overlays) do
            if o.route == "page" then away(o.tex) end
        end
        wipe(pageGen)
    elseif name == "slot" then
        for _, o in pairs(outlines) do
            for _, ring in ipairs({ o, o.ink }) do
                for _, k in ipairs({ "top", "bottom", "left", "right" }) do
                    if ring[k] and not QX.own[ring[k]] then away(ring[k]) end
                end
            end
        end
    elseif name == "bar" or name == "pet" then
        for _, s in pairs(standins) do
            if s.route == name then away(s) end
        end
    end
    for t, r in pairs(QX.own) do
        if r == name then away(t) end
    end
end

-- Ends one hook: its pieces go back to Daylight UI's look. The handle is noted as leaving before
-- anything is read of it, and stays noted until it is seen unhooked; it is tried again.
local function dropHook(name)
    local h = hooks[name]
    hooks[name] = nil
    noted = noted + 1
    if h ~= nil and h ~= false then leaving[name] = h end
    awayOwn(name)
    if seen[name] then wipe(seen[name]) end
    if leaving[name] == h and (not live(h) or unhook(h)) then leaving[name] = nil end
end

local function dropHooks()
    for name in pairs(hooks) do try(dropHook, name) end
    hooksMade, filling = false, false
end

-- Every hook still hearing, read once a sweep (Daylight.Windows.Sweep); one Daylight UI ended
-- (me.Unhook, its function or table replaced) gives back its pieces.
local hooksSeen = false

local function sweep()
    DW.Sweep()
    hooksSeen = false
end

local function checkHooks()
    if hooksSeen and DW.Sweeping() then return end
    local dropped = false
    for name, h in pairs(hooks) do
        if not hears(h) then
            try(dropHook, name)
            dropped = true
        end
    end
    hooksSeen = not dropped and DW.Sweeping()
    if dropped then queue() end
end

-- Whether hook name may dress now.
local function may(name)
    if quiet > 0 or not (on and hooks[name]) then return false end
    if not checked() then
        queue()
        return false
    end
    if not DW.Sweeping() then sweep() end
    checkHooks()
    if not hooks[name] then return false end
    if not Char.Available() then
        queue()
        return false
    end
    return true
end

-- A picked tab's line in layer v, over Daylight UI's own (native, n1, n2: its painter there), and the
-- rest it lies on (rest) v's size high on tab b.
QX.TabLine = function(line, rest, b, route, v, native, n1, n2)
    check(keep(line, native, n1, n2))
    recolor(line, route, native, n1, n2)
    quietly(Render.Paint, line, v.color, shown(v))
    if rest then
        QX.rests[rest] = b
        size(rest, route, v.size, b)
    end
end

local function tab(tex, a)
    if not may("tab") then return end
    if type(tex) ~= "table" or not tex.SetVertexColor then return end
    local b = tex:GetParent()
    if type(b) ~= "table" or not OWN_PAGES[b.id] then return end
    local claim = DW.Claimed("tabs")
    if claim == nil then return end
    if claim then
        LX.Sheet.TabAway(b)
        seen.tab[tex] = nil
        return
    end
    seen.tab[tex] = a
    LX.Sheet.Tab(b)
end

local function section(tex, a)
    if not may("line") or type(tex) ~= "table" or not tex.SetVertexColor or not onOwnPage(tex) then return end
    seen.line[tex] = a
    check(keep(tex, Char.PaintLine, tex, a))
    local row = tex:GetParent()
    local v = type(row) == "table" and row.pick and values.inkRule or values.section     -- a list's heading, or a stat group's
    recolor(tex, "line", Char.PaintLine, tex, a)
    quietly(Render.Paint, tex, v.color, shown(v))
    size(tex, "line", v.size)
end

-- List L's rows, after Daylight UI drew them.
local function draw(L)
    if not may("draw") or type(L) ~= "table" or type(L.rows) ~= "table" or not ownPages()[L.page] then return end
    seen.draw[L] = true
    LX.Sheet.Rows(L)
end

-- Whether a fill's shading is a MOD-blend texture (another addon's bar texture: Options/Widgets.lua
-- 2987-3000). The client draws those at full strength whatever their alpha (Style.lua 3835-3840),
-- so at a fill opacity of 0 it is hidden, and held hidden while it stays MOD.
local function modBlend(t)
    local ok, mode = guard(t.GetBlendMode, t)
    return ok and mode == "MOD"
end

-- A fill's shading at the fill's opacity a, held for the fill's own route.
local function shading(grain, route, a)
    if not modBlend(grain) then
        giveBack(grain, "shown")
        fade(grain, route, a)
        return
    end
    giveBack(grain, "alpha")
    if a <= 0 then hide(grain, route, modBlend) else giveBack(grain, "shown") end
end

-- PinnoUI's stand-in over a Daylight UI bar track: the same file, slices and masks, on the same
-- parent and layer, in the track layer's color. Daylight UI's track is hidden under it untouched,
-- so the palette keeps following it (Palette.lua 110-160), and it shows where Daylight UI shows
-- its track.
local function shape(s, tex)
    local ok, file = guard(tex.GetTexture, tex)
    if ok and file ~= nil and file ~= s.file then
        s:SetTexture(file)
        s.file = file
    end
    if not s.sliced and tex.GetTextureSliceMargins and s.SetTextureSliceMargins then
        local okM, l, t, r, b = guard(tex.GetTextureSliceMargins, tex)
        if okM and type(l) == "number" then s:SetTextureSliceMargins(l, t, r, b) end
        if tex.GetTextureSliceMode and s.SetTextureSliceMode then
            local okS, mode = guard(tex.GetTextureSliceMode, tex)
            if okS and mode ~= nil then s:SetTextureSliceMode(mode) end
        end
        s.sliced = true
    end
    if tex.GetNumMaskTextures and tex.GetMaskTexture and s.AddMaskTexture then
        local okN, n = guard(tex.GetNumMaskTextures, tex)
        if okN and type(n) == "number" then
            s.masks = s.masks or {}
            for i = 1, n do
                local m = tex:GetMaskTexture(i)
                if m and not s.masks[m] then
                    s:AddMaskTexture(m)
                    s.masks[m] = true
                end
            end
        end
    end
end

-- A stand-in follows its layer (s.layer, else the shared track's) where Daylight UI shows its
-- piece. A row's hover wash (s.top: the alpha Daylight UI eases its wash to) shows at s.frac of its
-- layer's alpha, the share of top Daylight UI's ease has reached (QX's light hook eases it as
-- Parts.Light eases the wash, Parts.lua 193-208).
QX.TintStand = function(tex, s)
    local h = held[tex]
    local v = s.layer and s.layer() or values.track
    local a = shown(v)
    local lit = h ~= nil and h.want
    if s.top then a, lit = a * (s.frac or 0), h ~= nil end
    if lit and a > 0 then
        Render.Paint(s, v.color, a)
        if s:IsShown() then forget(s, "away") else showOwn(s) end
    elseif s:IsShown() then
        s:Hide()
    end
    if s.top and LX.Page.Drawn(s) then LX.Page.Edge(s, lit and s.frac or 0) end
end

syncStand = function(tex, s)
    shape(s, tex)
    QX.TintStand(tex, s)
end

-- A wash taken while Daylight UI's own ease runs on it follows that ease to its end: the ease
-- keeps setting the hidden wash's alpha, and each value is read as the wash's share (s.follow).
-- Daylight UI's next Show, Hide or SetShown of the wash, or its next Parts.Light (QX's light
-- hook), ends the following.
do

local alphaWatched = setmetatable({}, WEAK)

local function onWashAlpha(tex, a)
    local s = standins[tex]
    if not (s and s.follow and s.top and held[tex]) or mine > 0 or not on then return end
    if not readable(a) then
        s.follow = false
        return
    end
    s.frac = math.max(0, math.min(1, a / s.top))
    again(syncStand, tex, s)
end

local function watchAlpha(tex) hooksecurefunc(tex, "SetAlpha", onWashAlpha) end

-- Whether wash tex, taken now, follows Daylight UI's ease running on it.
QX.Follows = function(tex)
    if not DW.Quests.Tweening(tex) then return false end
    if alphaWatched[tex] == nil then alphaWatched[tex] = try(watchAlpha, tex) end
    return alphaWatched[tex] == true
end

end

-- layer: the stand-in's layer (a function giving its values; nil: the track); top: the
-- alpha Daylight UI eases a hover wash to. A wash seen for the first time starts at the share of
-- top it shows now; one whose alpha cannot be read is left as it is.
local function stand(tex, route, layer, top)
    local frac, follow
    if top and not held[tex] then
        local okS, now = guard(tex.IsShown, tex)
        local okA, ta = guard(tex.GetAlpha, tex)
        if not (okS and okA and readable(ta)) then
            if standins[tex] then standins[tex]:Hide() end
            return
        end
        frac = now == true and math.max(0, math.min(1, ta / top)) or 0
        follow = QX.Follows(tex)
    end
    local s = standins[tex]
    if not s then
        local drawLayer, sub = tex:GetDrawLayer()
        s = Render.Solid(tex:GetParent(), drawLayer, sub)
        s:SetAllPoints(tex)
        s:Hide()
        standins[tex] = s
    end
    if frac then s.frac, s.follow = frac, follow end
    s.route, s.layer, s.top = route, layer, top
    if layer then QX.own[s] = route end
    if not hide(tex, route, nil, s) then
        s:Hide()
        return
    end
    syncStand(tex, s)
end

-- Daylight UI's own paint of fill t (its record) drawn again at alpha a: its colors and gradient
-- kept, its opacity the layer's.
local atAlpha

do

local lo3, hi3, rgb3 = {}, {}, {}

atAlpha = function(t, a)
    local r = recs[t]
    check(r ~= nil and not r.fresh)
    if r.grad then
        lo3[1], lo3[2], lo3[3] = r.l1, r.l2, r.l3
        hi3[1], hi3[2], hi3[3] = r.h1, r.h2, r.h3
        check(quietly(Render.PaintPair, t, lo3, hi3, a, r.go))
    else
        rgb3[1], rgb3[2], rgb3[3] = r.v1, r.v2, r.v3
        check(quietly(Render.Paint, t, rgb3, a))
    end
end

end

-- One progress bar, by the progress builder: the track (plain or textured: Daylight UI's bar
-- textures hide the track and show trackGrain) under a stand-in, and the fill by kind:
--   own   the player's own progress (Daylight UI's "accent" key): the class pair, or its color
--         with "Gradient bars" off
--   pet   the Pet page's XP bar: the class pair, as its own painter always draws a pair
--   rep   a standing or any other color of a list's own: Daylight UI's colors and gradient at the fill's opacity
--   nil   Daylight UI's own color and opacity
-- The fill's texture shading follows the fill's opacity wherever the fill does. painter and args
-- give the fill back as Daylight UI drew it.
--   pair  a quest objective's bar: the class pair
-- own: the bar's stand-ins go with its route (QX.own). The Character window's page keeps its own list.
local progress

do

local function track() return values.track end

progress = function(b, route, kind, painter, args, own)
    local layer = own and track or nil
    if type(b.track) == "table" and b.track.Hide then stand(b.track, route, layer) end
    if type(b.trackGrain) == "table" and b.trackGrain.Hide then stand(b.trackGrain, route, layer) end
    local grain = type(b.grain) == "table" and b.grain.SetAlpha and b.grain or nil
    local fillTex = type(b.fill) == "table" and b.fill.SetVertexColor and b.fill or nil
    if kind and fillTex then
        check(keep(fillTex, painter, b, args))
        local v = values.fill
        recolor(fillTex, route, painter, b, args)
        local a = shown(v)
        if kind == "rep" then
            atAlpha(fillTex, a)
        elseif kind == "pet" or kind == "pair" or Char.GradientBars() then
            quietly(Render.PaintPair, fillTex, v.pair[2], v.pair[1], a)
        else
            quietly(Render.Paint, fillTex, v.color, a)
        end
        if grain then shading(grain, route, a) end
    else

        -- Daylight UI has just painted this fill in its own color.

        if fillTex then forget(fillTex, "color") end
        if grain then
            giveBack(grain, "alpha")
            giveBack(grain, "shown")
        end
    end
end

end

local function kindOf(key)
    if key == "accent" then return "own" end
    return "rep"
end

-- A list bar painted by List.PaintBar.
local function bar(b, key, rgb)
    if not may("bar") or type(b) ~= "table" or not onOwnPage(b) then return end
    local args = seen.bar[b]
    if not args then
        args = {}
        seen.bar[b] = args
    end
    args[1], args[2] = key, rgb
    local kind = kindOf(key)
    progress(b, "bar", kind, kind == "own" and Char.PaintOwnFill or Char.PaintFill, args)

    -- The end takes the color the fill has there.

    local r, v = recs[b.fill], values.fill
    if kind == "own" then
        LX.Sheet.BarEnd(b, Char.GradientBars() and v.pair[1] or v.color, shown(v))
    elseif kind and r and r.grad and r.go ~= "VERTICAL" then
        LX.Sheet.BarEnd(b, { r.h1, r.h2, r.h3 }, shown(v))
    elseif kind and r then
        LX.Sheet.BarEnd(b, r.grad and Style.Mix({ r.l1, r.l2, r.l3 }, { r.h1, r.h2, r.h3 }, 0.5) or { r.v1, r.v2, r.v3 }, shown(v))
    end
end

-- The Pet page's XP bar, painted by the page's own Refresh (Widgets.BarAccent), not List.PaintBar.
local function pet(page)
    if not may("pet") or type(page) ~= "table" or Char.Pages().pet ~= page then return end
    local b = page.xp
    if type(b) ~= "table" then return end
    seen.pet[page] = true
    progress(b, "pet", "pet", Char.PaintPetXP)
end

-- A gear slot's edge: Daylight UI's outline hidden, PinnoUI's flat edge round the icon in the
-- item's quality color, and the button border round that. An empty slot is a dark well in the border alone.
-- route: the hook it depends on.
LX.Slot = function(h, e, route)
    local frame = type(h.edge) == "table" and h.edge.frame
    if type(frame) ~= "table" or not frame.Hide or type(h.icon) ~= "table" then return end
    local o = outlines[h]
    if not hide(frame, route) then
        if o then
            Render.OutlineAway(o)
            Render.OutlineAway(o.ink)
        end
        LX.Sheet.Empty(h, false)
        return
    end
    if not o then
        o = Render.Outline(h.icon, "OVERLAY", 7)
        o.ink = Render.Outline(h.icon, "OVERLAY", 6)
        outlines[h] = o
    end
    local v, ink = values.rarity, values.buttonEdge
    local c = v.color
    if type(e) == "table" and not e.empty then
        local own = Char.QualityColor(e.quality)

        -- The inspect window shows with the Character module off, too.

        if not own then
            local r, g, b = DW.Quests.Quality({ spec = e })
            own = r and { r, g, b }
        end
        c = Style.QualityInk(own or c)
    end
    local empty = type(e) == "table" and e.empty == true
    LX.Sheet.Empty(h, empty)
    Render.OutlinePaint(o, h.icon, c, empty and 0 or v.alpha, v.size)
    Render.OutlinePaint(o.ink, h.icon, ink.color, shown(ink), v.size + ink.size)
    for _, ring in ipairs({ o, o.ink }) do
        for _, k in ipairs({ "top", "bottom", "left", "right" }) do
            if ring[k] then
                if route ~= "slot" then QX.own[ring[k]] = route end
                forget(ring[k], "away")
            end
        end
    end
end

local function slot(h, e)
    if not (may("slot") and Char.OwnSlot(h)) then return end
    LX.Slot(h, e, "slot")
    LX.Sheet.Words(h, e)
end

-- PinnoUI's piece over a Daylight UI one, which is hidden: a fill over it, or a rule along its
-- top. Drawn on the piece's own parent and layer, so it shows and hides with the page. Placed again
-- on each paint, so a new scale measures again.
local function fill(t, piece)
    t:ClearAllPoints()
    t:SetAllPoints(piece)
end

local function topRule(t, piece, v)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", piece, "TOPLEFT", 0, 0)
    t:SetPoint("TOPRIGHT", piece, "TOPRIGHT", 0, 0)
    t:SetHeight(Geometry.Px(piece:GetParent(), v.size or 1))
end

local function paintOverlay(o)
    local v = values[o.role]
    o.place(o.tex, o.piece, v)
    local a = shown(v)
    if a > 0 then
        Render.Paint(o.tex, v.color, a)
        showOwn(o.tex)
    else
        o.tex:Hide()
    end
end

-- role: the layer or piece it draws. route: the hook it goes with (nil: the Character window's page route).
local function overlay(piece, role, place, route)
    if type(piece) ~= "table" or not piece.GetDrawLayer or not piece.Hide then return end
    local o = overlays[piece]
    if not o then
        local layer, sub = piece:GetDrawLayer()
        o = { piece = piece, role = role, place = place, tex = Render.Solid(piece:GetParent(), layer, sub) }
        overlays[piece] = o
    end
    o.route = route or "page"
    if route then QX.own[o.tex] = route end
    if not hide(piece, o.route) then
        o.tex:Hide()
        return
    end
    paintOverlay(o)
end

-- A built page's panes, cards and footer.
local function dressPage(p)
    if type(p) ~= "table" then return end
    for _, pane in ipairs({ p.pane or false, p.stats or false }) do
        if type(pane) == "table" and type(pane.bg) == "table" then hide(pane.bg, "page") end
        if pane then LX.Sheet.Pane(pane) end
    end
    if type(p.cards) == "table" then
        for _, c in pairs(p.cards) do
            if type(c) == "table" then overlay(c.fill, "side", fill) end
        end
    end
    if type(p.foot) == "table" and type(p.foot.line) == "table" then hide(p.foot.line, "page") end
end

-- Each own page not yet dressed in this look; a clean page is left as it is.
local function dressPages()
    for id, p in pairs(Char.Pages()) do
        if OWN_PAGES[id] and pageGen[p] ~= gen then
            if try(dressPage, p) then pageGen[p] = gen else dirty = true end
        end
    end
    if not try(LX.Sheet.Page, Char.Frame()) then dirty = true end
end

-- A page's stat groups, after Daylight UI filled them.
local function stats(p)
    if not may("stats") or type(p) ~= "table" or not ownPages()[p] then return end
    seen.stats[p] = true
    LX.Sheet.Stats(p)
end

-- Retail's week on the Character page, after Daylight UI filled it.
LX.Week = function(p)
    if not may("week") or type(p) ~= "table" or not ownPages()[p] then return end
    seen.week[p] = true
    LX.Sheet.Week(p)
end

local function page()
    if may("page") then dressPages() end
end

-- The header's words, and the tabs' places, as Daylight UI has just written them.
LX.Head = {
    header = function() if may("header") then LX.Sheet.Header(Char.Frame()) end end,
    tabs = function() if may("tabs") then LX.Sheet.Tabs(Char.Frame()) end end,
}

local CALLBACKS = { header = LX.Head.header, tabs = LX.Head.tabs, tab = tab, line = section, draw = draw, bar = bar, slot = slot, page = page, pet = pet, stats = stats,
    week = LX.Week }

-- A hook callback that fails (an error, or a piece it could not keep) is counted, and its pieces
-- are dressed again on a later try.
local failed = 0
local inChar = Daylight.Fit.Guard("character")
local function hear(cb)
    return function(...)
        if not inChar(cb, ...) then
            failed = failed + 1
            dirty = true
        end
    end
end

-- What the running hooks dress, dressed again from what is there now: the built pages, the gear
-- slots, the picked tab and every piece a hook saw, with the arguments Daylight UI gave. roles
-- (a set of CALLBACKS' names) limits it to those roles' pieces; nil dresses every role.
local function redress(roles)
    if not roles then
        dressedGen = gen
        wipe(redo)
    end
    local all = roles == nil
    if all or roles.page then
        wipe(pageGen)
        if hooks.page then dressPages() end
    end
    if (all or roles.slot) and hooks.slot then
        for _, h in pairs(Char.Slots()) do
            if type(h) == "table" and h.entry then inChar(again, slot, h, h.entry) end
        end
    end
    if all then
        inChar(again, LX.Head.header)
        inChar(again, LX.Head.tabs)
    end
    if (all or roles.tab) and hooks.tab then
        local f = Char.Frame()
        for _, b in ipairs(f and f.tabs or {}) do
            if type(b) == "table" and b.picked and type(b.line) == "table" and seen.tab[b.line] == nil then
                inChar(again, tab, b.line, 1)
            end
        end
        for tex, a in pairs(seen.tab) do inChar(again, tab, tex, a) end
    end
    if all or roles.stats then
        for p in pairs(seen.stats) do inChar(again, stats, p) end
    end
    if all or roles.week then
        for p in pairs(seen.week) do inChar(again, LX.Week, p) end
    end
    if all or roles.line then
        for tex, a in pairs(seen.line) do inChar(again, section, tex, a) end
    end
    if all or roles.draw then
        for L in pairs(seen.draw) do inChar(again, draw, L) end
    end
    if all or roles.bar then
        for b, args in pairs(seen.bar) do inChar(again, bar, b, args[1], args[2]) end
    end
    if all or roles.pet then
        for p in pairs(seen.pet) do inChar(again, pet, p) end
    end
end

local remake = {}                                   -- hook name -> made once its old handle is unhooked

local function makeHooks(names)
    local want = {}
    for name in pairs(names) do want[name] = hear(CALLBACKS[name]) end
    local made = Char.Hook(want)
    for name, h in pairs(made or {}) do hooks[name] = h end
    return made
end

-- The hooks start on the Character window's first paint while on once it is ready, and the pieces
-- there are dressed. A hook still waiting to unhook is taken up again, never made twice. Daylight
-- UI fills its own open page once (Char.FillOwnPage, the page alone) so the hooks see its rows,
-- rules and bars; until that fill has run with every callback it set off dressing its pieces, it
-- is tried again (never in a fight). A closed window fills as it opens. A detached handle still
-- registered is retired first; one that will not unhook yet is made again once it has.
local function startHooks()
    local want = {}
    for name in pairs(CALLBACKS) do
        local h = leaving[name]
        if h == nil then
            want[name] = true
        elseif hears(h) then
            leaving[name], hooks[name] = nil, h
        elseif not live(h) or unhook(h) then
            leaving[name] = nil
            want[name] = true
        else
            remake[name] = true
        end
    end
    local made = makeHooks(want)
    if not made and next(hooks) == nil then return end
    hooksMade = true
    filling = hooks.line ~= nil or hooks.draw ~= nil or hooks.bar ~= nil or hooks.pet ~= nil or hooks.stats ~= nil
    redress()
end

-- Fills the open page once the hooks are made. True when done; false and true while a fight lasts.
local function populate()
    if not filling then return true end
    if not (hooks.line or hooks.draw or hooks.bar or hooks.pet or hooks.stats) then
        filling = false
        return true
    end
    if fighting() then return false, true end
    failed = 0
    if select(2, inChar(Char.FillOwnPage, OWN_PAGES)) and failed == 0 then filling = false end
    return not filling, false
end

-- The internals' state brought in line: a lost fit check gives everything back, a hook that
-- ended gives back its own, and a ready window starts the hooks or is dressed again.
internals = function()
    if not on then return end
    if not checked() then return stop() end
    MX.Sync()
    LX.Sync()
    QX.Internals()
    if not windowWanted("character") then
        if next(hooks) or hooksMade then dropHooks() end
        return settle()
    end
    sweep()
    checkHooks()
    if not Char.Available() then
        if next(hooks) or hooksMade then dropHooks() end
        return settle()
    end
    if not hooksMade then
        startHooks()
    elseif dressedGen ~= gen then
        redress()
    elseif next(redo) ~= nil then
        local roles = redo
        redo = {}
        redress(roles)
    end
    settle()
end

-- == The quest surfaces (docs/tasks/p3-quests.yaml) ==
--
-- Each surface has its own switch and its own routes: the journal qlist, the quest page qpage and
-- the "questitem" paint, the tracker qrow, qbox and the "questrow" paint, the card qcard. The rows'
-- hover washes also need qlight (after the core's row hover ease), heard while the journal or the
-- tracker is on. A route whose switch goes off, or whose hook ends, gives its pieces back through
-- the notes above, and PinnoUI's own pieces on it are hidden (QX.own). A hook made now dresses
-- the pieces that are there (QX.Redress): nothing of Daylight UI's is refilled for it. Every quest
-- callback and paint runs under PinnoUI's guard (qhear): one that fails leaves its pieces to be
-- dressed again on the next frame and the timed tries. While the Quests internals are not all
-- there, every quest hook and paint ends and no quest piece is read. The section runs as its own
-- function, so its locals stay out of the file's.

;(function()

local Q, N = DW.Quests, DW.Npc
local qhooks, qpaints = QX.hooks, QX.paints

-- npage, nshop and ntrain: the NPC window's talk, vendor and trainer pages
-- (docs/tasks/p3-parts-npc.yaml, p3-parts-shop.yaml), after each footer paint of the open page
-- (Daylight.Windows.Npc). They share the light hook, and npage the "questitem" paint.
local QHOOK_OF = { qlist = "journal", qpage = "details", qrow = "tracker", qhover = "tracker", qdim = "tracker", qbox = "tracker", qcard = "card",
    npage = "npc", nshop = "npc", ntrain = "npc" }
local QNAMES = { "qlist", "qpage", "qrow", "qhover", "qdim", "qbox", "qcard", "qlight", "npage", "nshop", "ntrain" }
local QPAINT_IDS = { questrow = { "tracker" }, questitem = { "details", "npc" } }
local qseen = { header = setmetatable({}, WEAK), row = setmetatable({}, WEAK), item = setmetatable({}, WEAK) }
local qsettled = false                              -- the quest hooks and paints are as the switches want
local qtries, qwaiting = 0, false                   -- timed looks for missing internals, while a switch wants them
local PENDING = {}                                  -- a quest paint being made: its first paints run inside me.Paint
local qstale = false                                -- a look change found the tracker hidden
local qcheck, qok

-- The internals each route needs, read at the last check (qcheck) or QX.Internals: the Quests
-- module's (qavail), the NPC window's (navail) and the core's row hover ease (lavail).
local qavail, navail, lavail = false, false, false

local function availOf(name)
    if QHOOK_OF[name] == "npc" then return navail and N.Available(name) end
    if name == "qlight" then return lavail end
    return qavail
end

-- Whether quest hook name is wanted now: its surface's switch on (qlight: the journal's or the
-- tracker's with the Quests internals there, the NPC window's with its internals there, or a hook
-- of WindowLists.lua made).
local function qwanted(name)
    if name == "qlight" then
        return ((windowWanted("journal") or windowWanted("tracker")) and qavail)
            or (windowWanted("npc") and navail) or LX.light == true
    end
    return windowWanted(QHOOK_OF[name])
end

-- Whether paint kind is wanted now: a surface it serves on, with that surface's internals there.
local function paintWanted(kind)
    for _, id in ipairs(QPAINT_IDS[kind]) do
        if windowWanted(id) and (id == "npc" and navail and N.Available("npage") or id ~= "npc" and qavail) then
            return true
        end
    end
    return false
end

local function visible(r)
    if type(r) ~= "table" or not r.IsVisible then return false end
    local ok, v = guard(r.IsVisible, r)
    return ok and v == true
end

-- A quest callback or paint under PinnoUI's guard. One that fails, or leaves a piece refused
-- inside a guarded call (dirty), is dressed again from what is there on the next frame (the full
-- pass, then the timed tries).
local function qhear(cb, part)
    local run = QX.part(part)
    return function(...)
        if not run(cb, ...) then dirty = true end
        if dirty and not QX.working then queue() end
    end
end

-- A rule along a piece's bottom (a zone's or a section's line).
local function bottomRule(t, piece, v)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT", piece, "BOTTOMLEFT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", piece, "BOTTOMRIGHT", 0, 0)
    t:SetHeight(Geometry.Px(piece:GetParent(), v.size or 1))
end

-- A function giving a layer's values now.
local qlayers = {}

local function qlayer(key)
    local l = qlayers[key]
    if not l then
        l = function() return values[key] end
        qlayers[key] = l
    end
    return l
end

-- PinnoUI's own piece hidden now; one that refuses is noted and tried from the next frame.
local function ownAway(t)
    if try(hideOwn, t) then return forget(t, "away") end
    away(t)
    if not QX.working then queue() end
end

-- PinnoUI's own piece shown at layer v's alpha, or hidden at 0.
local function ownPaint(t, v)
    local a = shown(v)
    if a > 0 then
        Render.Paint(t, v.color, a)
        showOwn(t)
    else
        t:Hide()
    end
end

-- A piece Daylight UI paints with SetVertexColor alone (a tag's fill: Look.lua 194-206): its color
-- read now is its paint, so it is kept as it is read.
local function keepFlat(t)
    local r = watch(t)
    if not r then return false end
    r.fresh = false
    return true
end

-- A tag's housing in the layer's color; it goes back as Daylight UI last drew it.
local function tagFill(t, route, v)
    check(keepFlat(t))
    recolor(t, route)
    check(quietly(Render.Paint, t, v.color, shown(v)))
end

-- == Hover washes ==
--
-- A row's hover wash is held under PinnoUI's while the light hook hears and Daylight UI's ease
-- is there to follow (Quests.CanEase), else it is Daylight UI's. Daylight UI eases its wash from the alpha it shows to its top or to 0 (Parts.Light), and
-- reads where it starts from the wash itself, which PinnoUI holds hidden. So PinnoUI's wash
-- keeps that share itself (s.frac) and eases it the same way, on Daylight UI's own tween.

-- A held wash given back to Daylight UI, PinnoUI's ease on it ended.
local function unlight(hi)
    local s = standins[hi]
    if s and s.top then
        if s.easing then
            Q.Ease(s, 0, 0, true, function() end)
            s.easing = false
        end
        s.frac, s.follow = 0, false
        giveBack(hi, "shown")
        s:Hide()
    end
end

local function hover(hi, route)
    if type(hi) ~= "table" or not hi.Hide then return end
    local top = qhooks.qlight and Q.CanEase() and Q.HoverTop()
    if top then return stand(hi, route, qlayer("hover"), top) end
    unlight(hi)
end

-- Daylight UI shows its wash as each ease starts (Parts.lua 205), and that reads its shape (asked), so a
-- step sets the share alone.
local function ease(tex, s, lit, instant)
    local function step(v)
        s.frac = v
        again(QX.TintStand, tex, s)
    end
    s.easing, s.follow = true, false
    if not Q.Ease(s, s.frac or 0, lit and 1 or 0, instant, step, function() s.easing = false end) then
        s.easing = false
        step(lit and 1 or 0)
    end
end

-- A held wash Daylight UI hid outside its ease goes dark on the next frame. A hide inside the ease
-- (Parts.Light hides a wash at once when it starts from 0) is followed by the ease itself.
QX.Dim = function(tex, s)
    if s.dimming or type(C_Timer) ~= "table" then return end
    s.dimming = true
    C_Timer.After(0, function()
        s.dimming = false
        local h = held[tex]
        if on and h and not h.want and not s.easing and (s.frac or 0) > 0 then
            s.frac = 0
            again(syncStand, tex, s)
        end
    end)
end

-- == The journal ==

-- The journal's body, on the list page and on the quest page. Daylight UI's own background and edge (journalOpacity) are hidden under it
-- while that page's surface is on, and shown as found otherwise.
local journalBody

-- Either page shown (Journal.ShowList, ShowQuest: S.page is set first) brings the shared body to
-- that page's switch, whichever surface's hook is made, so a page whose switch is off never keeps
-- the other page's body.
local pageWatched = setmetatable({}, WEAK)
local journalWatched = setmetatable({}, WEAK)
local watchJournal

local function onPage()
    if quiet > 0 or not (on and (qhooks.qlist or qhooks.qpage)) then return end
    if not checked() then return queue() end
    if not qcheck() then return end
    local f = Q.Journal()
    if f then again(journalBody, f) end
end

local function watchPage(p) hooksecurefunc(p, "Show", onPage) end

journalBody = function(f)
    for _, p in ipairs({ f.list, f.quest }) do
        if type(p) == "table" and p.Show and not pageWatched[p] then pageWatched[p] = try(watchPage, p) end
    end
    local id = Q.JournalPage() == "quest" and "details" or "journal"
    local route = id == "details" and "qpage" or "qlist"
    local b = bodies[f]
    if not (qhooks[route] and windowWanted(id)) then
        giveBack(f.bg, "shown")
        giveBack(f.edge, "shown")
        if b and not try(hideOwn, b) then
            away(b)
            queue()
        end
        return
    end
    if type(f.edge) == "table" and f.edge.Hide then hide(f.edge, route) end
    if not (type(f.bg) == "table" and f.bg.Hide and hide(f.bg, route)) then
        if b then b:Hide() end
        return
    end
    idOf[f] = id
    b = bodyOf(f, nil, nil, true)
    QX.own[b] = route
    if not journalWatched[f] then journalWatched[f] = watchJournal(f) end
    paintBody(f, b)
end

-- A journal page's effective scale as its pieces were last laid, all together.
local laidAt = setmetatable({}, WEAK)

local function scaleNow(page)
    local ok, s = guard(page.GetEffectiveScale, page)
    return ok and readable(s) and s or nil
end

-- The list page (043-A): search housing, zone rules, rows' hover wash and tags. only: one group
-- of a look change ("search", "zone", "hover", "tag"), or "px" (what is laid in physical px), on the
-- pieces that show.
local function dressList(f, only)
    local list = f.list
    if only and not visible(list) then return end
    if not only or only == "px" then laidAt[list] = scaleNow(list) end
    if not only or only == "search" or only == "px" then LX.Search(list.search, "qlist", true) end
    if only == "search" then return end
    local st = list.stack
    for _, p in ipairs(type(st) == "table" and type(st.pieces) == "table" and st.pieces or {}) do
        if type(p) == "table" and (not only or visible(p)) then
            if p.zone ~= nil and type(p.line) == "table" then
                if not only or only == "zone" or only == "px" then overlay(p.line, "section", bottomRule, "qlist") end
            elseif p.quest ~= nil then
                if not only or only == "hover" then hover(p.hi, "qlist") end
                local tag = p.tag
                if (not only or only == "tag") and type(tag) == "table" and type(tag.fill) == "table"
                    and tag.fill.SetVertexColor then
                    tagFill(tag.fill, "qlist", values.chip)
                end
            end
        end
    end
end

-- A footer button (Widgets.Button): Daylight UI's outline, band, fill and lit line hidden under
-- PinnoUI's housing (background and border), in 043-C's states: the primary action's top edge in
-- its own color, the whole border in the hover border's color and the hover tint while the mouse
-- is over an enabled one, and the housing at 42% while it is disabled. The disabled words stay
-- Daylight UI's own off ink (gray at 70%, Options/Widgets.lua 503-517), as bright as the study's
-- words at 42%, so the button itself is not faded. Its trace and glow take the hover border's
-- color (WindowButtons.Light). Its text and clicks stay Daylight UI's. The hover is read again as
-- the button is dressed (a page reused under a still pointer) and cleared as it hides (no OnLeave
-- comes then, Options/Widgets.lua 530-539). A button that shows with an older look
-- than the page's is painted again then.
--
-- The housing is a flat well and a border inside the button's edge, on its physical pixel grid, in the
-- button's lowest background sublevels: Daylight UI's trace, glow, icon and words stay over it.
-- The button is a plain rectangle with no cut, so its border is four strips anchored to it, laid
-- again only when the border's size or the pixel changes. The primary and hover borders take the
-- button border's size.
local buttons = setmetatable({}, WEAK)              -- Daylight UI button -> PinnoUI's housing on it (ground)
local BUTTON_PARTS = { "outline", "band", "fill", "lit" }
local EDGES = { "top", "bottom", "left", "right" }
local OFF_DIM = 0.42                                -- 043-C's disabled action (.action.test-disabled)

-- An off button of the journal's footer stays enabled for a controller (Options/Widgets.lua 580-586, Daylight UI 3.5): b.off tells.
local function enabled(b)
    local ok, e = guard(b.IsEnabled, b)
    return ok and e == true and rawget(b, "off") ~= true
end

-- A border of four strips inside a region's edge (a button, a reward tile, a picked tile's wash),
-- d units deep. Laid again only when the depth or the region changes.
local function strips(parent, layer, sub)
    local e = {}
    for _, k in ipairs(EDGES) do e[k] = Render.Solid(parent, layer, sub) end
    return e
end

local function layStrips(e, r, d)
    if e.at == d and e.on == r then return end
    e.top:ClearAllPoints()
    e.top:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    e.top:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", 0, -d)
    e.bottom:ClearAllPoints()
    e.bottom:SetPoint("TOPLEFT", r, "BOTTOMLEFT", 0, d)
    e.bottom:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
    e.left:ClearAllPoints()
    e.left:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -d)
    e.left:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", d, d)
    e.right:ClearAllPoints()
    e.right:SetPoint("TOPLEFT", r, "TOPRIGHT", -d, -d)
    e.right:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, d)
    e.at, e.on = d, r
end

-- Every strip in layer v's color, or hidden at 0. show: false hides them all.
local function paintStrips(e, v, show)
    local a = show ~= false and shown(v) or 0
    for _, k in ipairs(EDGES) do
        local t = e[k]
        if a > 0 then
            Render.Paint(t, v.color, a)
            showOwn(t)
        else
            t:Hide()
        end
    end
end

-- The layer edge k takes at rest: the primary action's top edge, else the button border. A primary layer at 0 leaves the button border.
local function edgeLayer(v, k, main)
    if main and k == "top" and shown(v.buttonPrimary) > 0 then return v.buttonPrimary end
    return v.buttonEdge
end

-- Whether a quest, NPC or list route may dress now, its internals read again.
local function routeOk(route)
    if LX.hooks[route] then return LX.Ok(route) end
    return qhooks[route] ~= nil and qok(route)
end

-- A housing's texture in layer l, its opacity times k; hidden at 0. to, by: on its way to layer to by share by. A layer at 0 is nowhere to go.
local function paintPart(t, l, k, to, by)
    local a, color = l.alpha, l.color
    if to and by > 0 and to.alpha > 0 then a, color = a + (to.alpha - a) * by, ns.Style.Toward(color, to.color, by) end
    a = a * k
    if a > 0 then
        Render.Paint(t, color, a)
        t:Show()
    else
        t:Hide()
    end
end

local function clearButton(o)
    o.well:Hide()
    o.tint:Hide()
    if o.line then Render.InkAway(o.line) end
    if o.hotLine then Render.InkAway(o.hotLine) end
    LX.Heat(o)
    ns.ButtonMotion.Away(o)
    for _, k in ipairs(EDGES) do o.edges[k]:Hide() end
end

-- The housing's pieces o on button b in the look v: live (it can be clicked), main (the primary action), o.over (the pointer is on it).
-- fill: the well's own look (nil: the button layer's).
local function drawButton(b, o, v, live, main, fill)
    local k = live and 1 or OFF_DIM
    if fill then main = false end                       -- its fill says it
    paintPart(o.well, fill or v.button, k)
    local hot = o.over == true and live
    local px = v.buttonEdge.size or 0
    o.moves = ns.ButtonMotion.On()
    local hover, lit = v.hover, v.lit
    if o.moves then hover, lit = ns.ButtonMotion.Hover(hover, lit) end
    local lean, w, h = LX.LeanOf(b, o.moves)
    o.leans = lean > 0

    -- o.air: units left free over and under the housing, for buttons stacked with no gap.

    local at = b
    if o.air then
        local air = math.floor(o.air / Geometry.Px(b, 1) + 0.5)
        o.box = o.box or Render.Area(b, "BACKGROUND", -8)
        o.box:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -Geometry.Px(b, air))
        o.box:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, Geometry.Px(b, air))
        at, h = o.box, h and h - 2 * air
    end
    Render.Slab(o.well, b, at, w or 0, h or 0, lean, px)
    Render.Slab(o.tint, b, at, w or 0, h or 0, lean, px)
    if lean > 0 then
        local l = edgeLayer(v, "top", main)
        o.line = o.line or Render.Ink(b, "BACKGROUND", -7)
        Render.InkPaint(o.line, at, w, h, { { lean, 0 }, { w, 0 }, { w - lean, h }, { 0, h } }, -px, 0, l.color, l.alpha * k)
    else
        if o.line then Render.InkAway(o.line) end
        if px > 0 then layStrips(o.edges, at, Geometry.Px(b, px)) end
    end
    local edgeK = px > 0 and lean == 0 and k or 0
    o.hot = hot
    if lean > 0 then o.hotLine = o.hotLine or Render.Ink(b, "BACKGROUND", -5) elseif o.hotLine then Render.InkAway(o.hotLine) end
    ns.ButtonMotion.Lay(b, o, at, w, h, lean, px, live, hot, lit)
    LX.Heat(o, hot and 1 or 0, function(heat)
        ns.ButtonMotion.Heat(o, heat)
        paintPart(o.tint, hover, k * heat)
        for _, side in ipairs(EDGES) do paintPart(o.edges[side], edgeLayer(v, side, main), edgeK, lit, heat) end
        if lean == 0 then return end
        Render.InkPaint(o.hotLine, at, w, h, { { lean, 0 }, { w, 0 }, { w - lean, h }, { 0, h } }, -px, 0, lit.color, lit.alpha * k * heat)
    end)
end

-- A button's housing in the look v (nil: the windows').
local function paintButton(b, o, v)
    showOwn(o)
    local live = enabled(b)
    local fill = not v and o.route and LX.Page.Drawn(b) and LX.Page.Label(b, o.route, live) or nil
    drawButton(b, o, v or values, live, rawget(b, "main") == true, fill)
    if not v then ns.WindowButtons.Light(b, true, o.leans) end
end

-- Daylight UI's hover (b.Hover, from the button's OnEnter and OnLeave: Options/Widgets.lua 560-561)
-- repaints the button at once, once the quest internals are read there. The pointer's state is
-- read again as the button is dressed or follows a layout.
local function onButton(b, over)
    local o = buttons[b]
    if not o then return end
    if over ~= nil then o.over = over end
    if over == false and not o.hot then return end
    if not (QX.own[o] == o.route and running(o.route) and quiet == 0) then return end
    if not checked() then return queue() end
    if not routeOk(o.route) then return end
    if not o:IsShown() then return end
    again(paintButton, b, o)
end

-- The footer's buttons follow on the next frame: a button shown, turned off or on (Footer:Set,
-- b.SetOff: Windows/Parts.lua 1926-1932) or laid out at a new size or scale. No script of
-- PinnoUI's sits on a button: in controller mode Daylight UI puts the journal inside the world
-- map (Journal.lua 1426-1427, 1532-1538), and a script there runs inside the game's opening of it.
local laid = setmetatable({}, WEAK)                 -- button -> true while it waits to follow

local function layButtons()
    if not on then return end
    if not checked() then return queue() end
    for b in pairs(laid) do
        laid[b] = nil
        local o = buttons[b]
        if o and QX.own[o] == o.route and running(o.route) and routeOk(o.route) and visible(b) then
            local ok, over = guard(b.IsMouseOver, b)
            o.over = ok and over == true
            again(paintButton, b, o)
        end
    end
end

local function onLaid(b)
    local o = buttons[b]
    if not (o and running(o.route)) then return end
    laid[b] = true
    MX.Soon(layButtons)
end

-- True once every hook is made; a refused one is tried again as the button is dressed.
local function watchButton(b)
    local all = MX.HookOnce(b, "Show", onLaid)
    all = MX.HookOnce(b, "SetShown", onLaid) and all
    all = MX.HookOnce(b, "SetEnabled", onLaid) and all
    if type(b.Hover) == "function" then
        all = MX.HookOnce(b, "Hover", function(over) onButton(b, over == true) end) and all
    end
    if type(b.SetOff) == "function" then all = MX.HookOnce(b, "SetOff", function() onLaid(b) end) and all end
    return all
end

-- The housing's pieces, textures of button b's own, put in o.
local function buttonPieces(b, o)
    o.well = Render.Solid(b, "BACKGROUND", -8)
    o.well:SetAllPoints(b)
    o.edges = strips(b, "BACKGROUND", -7)
    o.tint = Render.Solid(b, "BACKGROUND", -6)
    o.tint:SetAllPoints(b)
    o.tint:Hide()
    return o
end

-- PinnoUI's housing on button b, unpainted.
local function makeButton(b)
    local o = ground(b, function(g)
        clearButton(g)
        ns.WindowButtons.Light(b, false)
    end)
    o:SetAllPoints(b)
    return buttonPieces(b, o)
end

-- route: the hook the button is dressed by. A protected button takes its textures out of a fight only.
local function dressButton(b, route)
    if type(b) ~= "table" or not (b.CreateTexture and b.Show) then return end
    local o = buttons[b]
    if not o and restricted(b) then
        dirty = true
        return
    end
    if not o then ns.WindowButtons.Leave(b) end
    for _, k in ipairs(BUTTON_PARTS) do
        local t = b[k]
        if type(t) == "table" and t.Hide then hide(t, route) end
    end
    if not o then
        o = makeButton(b)
        buttons[b] = o
    end
    o.route = route
    if not o.watched then o.watched = watchButton(b) end
    local ok, over = guard(b.IsMouseOver, b)
    o.over = ok and over == true
    QX.own[o] = route
    paintButton(b, o)
end

-- == Reward tiles' rarity ==
--
-- A reward tile's rarity edge (the public "questitem" paint, its icon part): Daylight UI's ring
-- hidden under PinnoUI's, in the color Daylight UI drew its ring in, else the game's for the item.
-- A quality neither knows yet takes the layer's own and is painted again as the game sends the
-- item (GET_ITEM_INFO_RECEIVED). The quest page's tiles and the NPC window's (Windows.Scope) take it
-- each while its own switch is on.
--
-- qseen.item keeps each paint of a tile on either page ({ icon, id, spec }), whichever switch is on,
-- so a switch turned on dresses the tiles that are already filled. A record is the tile's only while
-- the tile holds the spec it was painted with: Stack:Items gives a tile a new spec at each fill
-- (Windows/Parts.lua 1227), and a tile refilled with no item gets no paint.
local itemEdges = setmetatable({}, WEAK)

-- The window whose page tile b sits on, its switch on or off, or nil.
local function itemPage(b)
    if Windows.Scope(b) == "npc" then return "npc" end
    if Q.OnPage(b) then return "details" end
    return nil
end

-- The same while that window dresses it, or nil: the ring is Daylight UI's.
local function itemSurface(b)
    local id = itemPage(b)
    if id == nil or not windowWanted(id) then return nil end
    if id == "npc" then return navail and N.Available("npage") and id or nil end
    return qavail and id or nil
end

local function qualityColor(b, id)
    local r, g, bl = Q.Quality(b)
    if r then return { r, g, bl } end
    local C = rawget(_G, "C_Item")
    if type(id) ~= "number" or type(C) ~= "table" or type(C.GetItemQualityByID) ~= "function"
        or type(C.GetItemQualityColor) ~= "function" then
        return nil
    end
    local ok, q = guard(C.GetItemQualityByID, id)
    if not (ok and readable(q)) then return nil end
    local okC, cr, cg, cb = guard(C.GetItemQualityColor, q)
    if okC and readable(cr) and readable(cg) and readable(cb) then return { cr, cg, cb } end
    return nil
end

-- route: the paint or hook the ring depends on (nil: the "questitem" paint). color: the item's own, when b does not say it.
local function dressItem(b, icon, id, route, color)
    route = route or "questitem"
    local edge = b.edge
    if type(edge) ~= "table" or not edge.Hide or type(icon) ~= "table" then return end
    local o = itemEdges[b]
    if not hide(edge, route) then
        if o then Render.OutlineAway(o) end
        return
    end
    if not o then
        o = Render.Outline(b, "OVERLAY", 1)
        itemEdges[b] = o
    end
    local v = values.rarity
    local c = color or qualityColor(b, id)
    local s = qseen.item[b]
    if s then s.wait = c == nil end
    Render.OutlinePaint(o, icon, c or v.color, v.alpha, v.size)
    for _, k in ipairs({ "top", "bottom", "left", "right" }) do
        if o[k] then
            QX.own[o[k]] = route
            forget(o[k], "away")
        end
    end
end

-- Tile b's ring is Daylight UI's again. Its record stays.
local function undressItem(b)
    local o = itemEdges[b]
    if not o then return end
    giveBack(b.edge, "shown")
    Render.OutlineAway(o)
end

-- A tile that no longer holds the item it was painted with loses its record and its ring.
local function dropStaleItem(b)
    local a = qseen.item[b]
    if a == nil or a.spec == rawget(b, "spec") then return false end
    qseen.item[b] = nil
    undressItem(b)
    return true
end

-- A seen tile dressed again from its record, or given back while no dressed surface takes it.
local function redressItem(b, a)
    if dropStaleItem(b) then return end
    if not itemSurface(b) then return undressItem(b) end
    dressItem(b, a[1], a[2])
end

-- == Reward tiles' housing (Parts.Stack:Items tiles; 043-D, 043-E reuse) ==
--
-- A tile's own background (bg, Parts.lua 1148) is hidden under PinnoUI's housing: the tile
-- fill, a border inside the tile's edge and the hover tint over the fill. The hover is read from
-- Daylight UI's own writes to the hidden background (SetVertexColor at 0.07 on enter and 0.03 on
-- leave, Parts.lua 1176-1180), so no script of PinnoUI's sits on a tile. A tile hidden under the
-- pointer keeps the lit write, so a tile dressed lit is hot only while the pointer is on it, read as
-- it is dressed and again on the next frame, once it is laid out. A tile that can be
-- picked (the NPC window's choices) keeps Daylight UI's wash (pick, Parts.PaintPick, which
-- travels from the last pick through Motion.Stretch) recolored to the wash layer, and an inset
-- edge anchored to that wash, so it travels with it and shows while the wash shows. An unpicked
-- tile's hidden wash keeps Daylight UI's paint. A picked tile shows its wash and edge alone, as the study draws it.
local tileParts = setmetatable({}, WEAK)            -- tile -> PinnoUI's housing on it
local tileOfBg = setmetatable({}, WEAK)             -- a tile's hidden background -> its tile
local tileOfPick = setmetatable({}, WEAK)           -- a tile's wash -> its tile

local function isTile(p)
    return type(p.bg) == "table" and type(p.pick) == "table" and type(p.edge) == "table"
        and type(p.well) == "table" and p.bg.Hide ~= nil and p.pick.SetVertexColor ~= nil
end

-- Daylight UI's hover alpha on a tile's background: lit above the midpoint of its two writes.
local function lit(bg)
    local ok, _, _, _, a = guard(bg.GetVertexColor, bg)
    return ok and readable(a) and a > 0.05
end

local function hovered(b)
    if not lit(b.bg) then return false end
    local ok, over = guard(b.IsMouseOver, b)
    return ok and over == true
end

local function ringShows(b, o)
    if not (on and o.pickable and running(o.route)) then return false end
    local ok, s = guard(b.pick.IsShown, b.pick)
    return ok and s == true
end

-- A shown pick wash (a tile's or a line's, Parts.PaintPick, Parts.PickLine) in layer v.
local function paintWash(pick, route, v)
    check(keep(pick, DW.PaintAccent, pick, 0.16))
    recolor(pick, route, DW.PaintAccent, pick, 0.16)
    check(quietly(Render.Paint, pick, v.color, shown(v)))
end

-- A vendor tile's buy glow: Daylight UI's wash over the housing for a moment (Npc/Shop.lua 414-417).
local function paintGlow(b, o)
    if rawget(b, "picked") == true then
        paintWash(b.pick, o.route, values.wash)
    else
        giveBack(b.pick, "color")
    end
end

-- The soft light behind a tile's icon, for an item a vendor has few of (Daylight UI 3.1, Parts.PaintItemGlow, Parts.lua 1213-1231). It is
-- drawn additively and Daylight UI eases its alpha, so the layer's opacity is in its color.
local function paintRare(b, o, v)
    local g = rawget(b, "glow")
    if type(g) ~= "table" or not g:IsShown() then return end
    check(keep(g, DW.PaintAccent, g, 1))
    recolor(g, o.route, DW.PaintAccent, g, 1)
    local c, a = v.lit.color, shown(v.lit)
    check(quietly(Render.Paint, g, { c[1] * a, c[2] * a, c[3] * a }, 1))
end

-- A tile's fill, border and hover tint in the look v. picked: its wash shows in their place. A tile of a drawn window is a flat card in an
-- ink line, which turns to the hover edge's color under the pointer.
local function paintHousing(b, o, v, picked)
    local edge, well = v.tileEdge, v.tile
    if o.drawn then edge, well = v.boxEdge, v.strip end
    local px = edge.size or 0
    if px > 0 then layStrips(o.edges, b, Geometry.Px(b, px)) end
    paintStrips(o.edges, edge, not picked and px > 0)
    if picked then o.well:Hide() else ownPaint(o.well, well) end
    if picked then
        LX.Heat(o)
        return o.tint:Hide()
    end
    LX.Heat(o, o.hot and 1 or 0, function(heat)
        if o.route and not (on and running(o.route)) then return end
        if o.drawn and px > 0 then
            paintStrips(o.edges, { color = ns.Style.Toward(edge.color, v.lit.color, heat), alpha = shown(edge) }, true)
        end
        if heat > 0 then ownPaint(o.tint, { color = v.hover.color, alpha = v.hover.alpha * heat }) else o.tint:Hide() end
    end)
end

local function paintTile(b, o)
    local v = values
    local picked = o.pickable and rawget(b, "picked") == true
    paintHousing(b, o, v, picked)
    paintRare(b, o, v)
    local pick = b.pick
    if picked then
        paintWash(pick, o.route, v.wash)
    elseif not o.glow then
        giveBack(pick, "color")
    end
    if not o.pickable then
        if o.glow then paintGlow(b, o) end
        return
    end
    local d = v.edge.size or 0
    if d > 0 then layStrips(o.ring, pick, Geometry.Px(b, d)) end
    paintStrips(o.ring, v.edge, d > 0 and ringShows(b, o))
end

local rereads = setmetatable({}, WEAK)              -- tile dressed lit -> true until its hover is read again

local function rereadHovers()
    if not on then return wipe(rereads) end
    if not checked() then return queue() end
    for b in pairs(rereads) do
        rereads[b] = nil
        local o = tileParts[b]
        if o and held[b.bg] and running(o.route) then
            local hot = hovered(b)
            if hot ~= o.hot then
                o.hot = hot
                again(paintTile, b, o)
            end
        end
    end
end

local function onTileBg(bg)
    local b = tileOfBg[bg]
    local o = b and tileParts[b]
    if not (o and on and held[bg] and running(o.route)) then return end
    local hot = lit(bg)
    if hot == o.hot then return end
    o.hot = hot
    again(paintTile, b, o)
end

local function onPick(pick)
    local b = tileOfPick[pick]
    local o = b and tileParts[b]
    if not (o and o.pickable) then return end
    local d = values.edge.size or 0
    again(paintStrips, o.ring, values.edge, d > 0 and ringShows(b, o))
end

-- True once every hook is made; a refused one is tried again as the tile is dressed.
local function watchTile(b, pickable)
    local all = MX.HookOnce(b.bg, "SetVertexColor", onTileBg)
    if pickable then
        for _, name in ipairs({ "Show", "Hide", "SetShown" }) do all = MX.HookOnce(b.pick, name, onPick) and all end
    end
    return all
end

-- PinnoUI's housing on tile b, unpainted.
local function makeTile(b)
    local o = { well = Render.Solid(b, "BACKGROUND", 0), edges = strips(b, "BACKGROUND", 1),
        tint = Render.Solid(b, "BACKGROUND", 2) }
    o.well:SetAllPoints(b)
    o.tint:SetAllPoints(b)
    return o
end

-- route: the hook the tile's page is dressed by; pickable: the NPC window's choices, picked by
-- Daylight UI.
local function dressTile(b, route, pickable)
    local o = tileParts[b]
    if not o then
        o = makeTile(b)
        tileParts[b] = o
        tileOfBg[b.bg], tileOfPick[b.pick] = b, b
    end
    o.route, o.pickable, o.drawn = route, pickable == true, LX.Page.Drawn(b)
    for _, t in ipairs({ o.well, o.tint }) do QX.own[t] = route end
    for _, k in ipairs(EDGES) do QX.own[o.edges[k]] = route end

    -- Only a tile that can be picked has a selection edge.

    if o.pickable then
        o.ring = o.ring or strips(b, "BORDER", 1)
        for _, k in ipairs(EDGES) do QX.own[o.ring[k]] = route end
    end
    dropStaleItem(b)
    if not o.watched or (o.pickable and not o.picks) then
        o.watched = watchTile(b, o.pickable)
        o.picks = o.pickable and o.watched
    end
    o.hot = hovered(b)
    if lit(b.bg) then
        rereads[b] = true
        MX.Soon(rereadHovers)
    end
    if not hide(b.bg, route) then
        giveBack(b.pick, "color")
        LX.Heat(o)
        o.well:Hide()
        o.tint:Hide()
        for _, k in ipairs(EDGES) do o.edges[k]:Hide() end
        return
    end
    paintTile(b, o)
end

-- A vendor tile: the housing with no pick, and its buy glow. The glow comes and goes between fills
-- through the kind-wide Parts.PaintPick, so it is heard on the tile's own wash: painted, then hidden.
local function onGlow(pick)
    local b = tileOfPick[pick]
    local o = b and tileParts[b]
    if quiet > 0 or not (o and o.glow and on and running(o.route)) then return end
    if not checked() then return queue() end
    again(paintGlow, b, o)
end

local function dressShopTile(b, route)
    dressTile(b, route, false)
    local o = tileParts[b]
    if o.glow then return end
    local all = true
    for _, name in ipairs({ "SetVertexColor", "SetGradient", "Hide" }) do
        if type(b.pick[name]) == "function" then all = MX.HookOnce(b.pick, name, onGlow) and all end
    end
    o.glow = all
    if all then paintGlow(b, o) end
end

-- The journal's body and footer buttons follow its size and scale on the next frame: after the
-- map's size signals (QX.Moved) and the journal's own moves (Journal.Follow places it: Journal.lua
-- 1529-1555). The body is quiet, so nothing of PinnoUI's runs inside the map in controller mode.
-- The footer's buttons are laid again only when the journal's size or scale changed since the last
-- follow; their own changes reach them through their hooks. They are laid after the follow, on the
-- same frame (MX.Rank), so a frame lays each button once.
--
-- Every other piece laid in physical px (rules, tile borders, rarity rings, bars) is laid again on
-- the open page when that page's scale is not the one they were laid at (QX.Relay).
local followed                                      -- the journal's size and scale at the last follow

local function geometry(f) return f:GetWidth(), f:GetHeight(), f:GetEffectiveScale() end

local function follow()
    if not on then return end
    if not checked() then return queue() end
    if not qcheck() then return end
    local f = Q.Journal()
    local b = f and bodies[f]
    local route = b and QX.own[b]
    if route and qhooks[route] and visible(b) and visible(f) then again(paintBody, f, b) end
    if not f then return end
    local searched = QX.Relay(f)
    local ok, w, h, s = guard(geometry, f)
    local key = ok and readable(w) and readable(h) and readable(s) and (w .. ":" .. h .. ":" .. s) or nil
    if key and key == followed then return end
    followed = key
    if qhooks.qlist and not searched then again(dressList, f, "search") end
    if not qhooks.qpage then return end
    for btn in pairs(buttons) do laid[btn] = true end
    MX.Soon(layButtons)
end

MX.Rank(follow, 2)
MX.Rank(layButtons, 3)

local function journalFollows()
    if not on then return end
    local f = Q.Journal()
    local b = f and bodies[f]
    if b and QX.own[b] and visible(b) then MX.Soon(follow) end
end

-- A journal page shows with pieces laid in physical px; changed: at another scale than its own now.
QX.Laid = function(changed)
    local f = on and Q.Journal()
    if not f then return false end
    for _, p in ipairs({ f.quest, f.list }) do
        if laidAt[p] and visible(p) and not (changed and laidAt[p] == scaleNow(p)) then return true end
    end
    return false
end

-- The map's size or scale changed: the journal follows on the next frame and the frame after, as
-- it inherits the map's geometry through its anchors and holder, with no setter of its own.
QX.Moved = function()
    if not on then return end
    local f = Q.Journal()
    local b = f and bodies[f]
    if b and QX.own[b] and visible(b) then MX.Twice(follow) end
end

-- The journal's moves, and its holder's scale (Journal.Follow sets it in the holder's OnUpdate,
-- Journal.lua 1566-1569, before or after this file's timers). True once every hook is made; a
-- refused one is tried again as the journal is dressed.
watchJournal = function(j)
    local all = true
    for _, name in ipairs({ "SetPoint", "SetAllPoints", "SetParent", "SetSize", "SetScale" }) do
        all = MX.HookOnce(j, name, journalFollows) and all
    end
    local holder = Q.Holder()
    return holder ~= nil and MX.HookOnce(holder, "SetScale", journalFollows) and all
end

-- The quest page (043-C): section rules, objective bars (5 px, the class pair), reward tiles' housing, the footer rule and its buttons. An objective's bar is the k-th objective piece; its done flag is the
-- quest's k-th objective's (Quests.Done), so it goes back in Daylight UI's ready pair when done.
-- The flag is read as Daylight UI fills the page (filled) and kept with the bar, so a later redraw
-- or give-back follows the fill the bar shows, never newer quest data. A bar with no kept flag is
-- read once while the page shows, and left Daylight UI's while it is hidden.
-- only: one group of a look change ("section", "bar", "tile", "footer", "button"), or "px" (what is laid in physical px
-- but the buttons, which layButtons lays), on the pieces that show.
local doneOf = setmetatable({}, WEAK)               -- objective bar -> its done flag at its fill

local OBJ_BAR = 5                                   -- px

local function dressPage(f, only, filled)
    local q = f.quest
    if only and not visible(q) then return end
    if not only or only == "px" then laidAt[q] = scaleNow(q) end
    local st = q.stack
    local done, k = nil, 0
    if filled or ((not only or only == "bar") and visible(q)) then done = Q.Done() end
    for _, p in ipairs(type(st) == "table" and type(st.pieces) == "table" and st.pieces or {}) do
        if type(p) == "table" then
            if p.isSection and type(p.line) == "table" then
                if not only or ((only == "section" or only == "px") and visible(p)) then
                    overlay(p.line, "section", bottomRule, "qpage")
                end
            elseif type(p.bar) == "table" and p.count ~= nil then
                k = k + 1
                local bar = p.bar
                if filled then
                    if done then doneOf[bar] = done[k] == true else doneOf[bar] = nil end
                elseif doneOf[bar] == nil and done then
                    doneOf[bar] = done[k] == true
                end
                local d = doneOf[bar]
                if d ~= nil and (not only or ((only == "bar" or only == "px") and visible(p))) and type(bar.fill) == "table" and bar.SetHeight then
                    progress(bar, "qpage", "pair", Q.PaintObjBar, d, true)
                    size(bar, "qpage", OBJ_BAR)
                end
            elseif isTile(p) then
                if not only or ((only == "tile" or only == "px") and visible(p)) then dressTile(p, "qpage", false) end
            end
        end
    end
    local foot = q.footer
    if type(foot) ~= "table" then return end
    local fr = foot.frame
    if (not only or only == "footer" or only == "px") and type(fr) == "table" and type(fr.line) == "table" then
        overlay(fr.line, "footer", topRule, "qpage")
    end
    if not only or only == "button" then
        for _, b in ipairs(type(foot.buttons) == "table" and foot.buttons or {}) do
            if not only or visible(b) then dressButton(b, "qpage") end
        end
    end
end

-- The journal's open page laid again at its scale now, once a scale. The other page is laid as
-- Daylight UI fills it to show it. Returns whether the list was laid, its search box with it.
QX.Relay = function(f)
    local listed = qhooks.qlist and visible(f.list) and laidAt[f.list] ~= scaleNow(f.list)
    if listed then again(dressList, f, "px") end
    if not visible(f.quest) or laidAt[f.quest] == scaleNow(f.quest) then return listed end
    if qhooks.qpage then again(dressPage, f, "px") end
    if not qpaints.questitem or qpaints.questitem == PENDING then return listed end
    for t, a in pairs(qseen.item) do
        if visible(t) and itemPage(t) == "details" then again(redressItem, t, a) end
    end
    return listed
end

-- == The NPC window's pages (043-D B; 043-E reuse) ==
--
-- The vendor and trainer pages are dressed as the talk page is, each after its own footer paint, with
-- the pieces of their own below (dressShop, dressTrain).
--
-- The open talk page (the window's or the scene's: gossip, greeting, accept, progress and reward) is
-- dressed after each of its footer paints, which end every fill, pick and confirm
-- (Daylight.Windows.Npc). The other one is dressed at the fill that opens it. Section rules sit over Daylight UI's hidden lines, the reward tiles take
-- the housing above with the pick, the rows' hover washes are held under PinnoUI's (the light
-- hook), and the footer takes its rule and 043-C's buttons. Daylight UI keeps the
-- page: its words, rows, tiles, picks, keys, controller aim and every click. only: one group of a look change
-- ("section", "tile", "hover", "footer", "button", "tag"), on the pieces that show.
--
-- tile: the page's tile builder (dressTile, dressShopTile).
local dressLine

local function shownPage(p)
    local ok, s = guard(p.IsShown, p)
    return ok and s == true
end

local function dressParts(page, route, only, tile)
    local st = page.stack
    for _, p in ipairs(type(st.pieces) == "table" and st.pieces or {}) do
        if type(p) == "table" and (not only or visible(p)) then
            if p.isSection and type(p.line) == "table" then
                if not only or only == "section" then
                    local drawn = LX.Page.Drawn(p)
                    overlay(p.line, drawn and "inkRule" or "section", bottomRule, route)
                    if drawn then LX.Page.Section(p, route) end
                end
            elseif isTile(p) then
                if not only or only == "tile" or only == "hover" then tile(p, route, true) end
            elseif type(p.hi) == "table" and type(p.Lit) == "function" then
                dressLine(p, route, only)
            end
        end
    end
    LX.Footer(page.foot, route, only)
end

-- A page's footer (Parts.Footer): its rule and its buttons.
LX.Footer = function(foot, route, only)
    if type(foot) ~= "table" then return end
    local fr = foot.frame
    if (not only or only == "footer") and type(fr) == "table" and type(fr.line) == "table" then
        LX.Page.Rule(fr.line, route, "footer", topRule)
    end
    if not only or only == "button" then
        for _, b in ipairs(type(foot.buttons) == "table" and foot.buttons or {}) do
            if not only or visible(b) then dressButton(b, route) end
        end
    end
end

-- A quest's tag beside its row or under its title, in the tracker's tag color: Daylight UI's slanted box (Widgets.Tag) is hidden under
-- PinnoUI's fill, which leans as it does. The word keeps its color.
LX.tags = setmetatable({}, WEAK)                    -- tag -> PinnoUI's fill
LX.Tag = function(tag, route)
    local s = Q.Shell(tag)
    local o = LX.tags[tag]
    if not (s and hide(s, route)) then
        if o then ownAway(o.back) end
        return
    end
    if not o then
        o = Render.Leaning(tag)
        LX.tags[tag] = o
    end
    QX.own[o.back] = route
    LX.Lean(o, s)
    ownPaint(o.back, values.tracker.chip)
end

local function dressTalk(page, only)
    dressParts(page, "npage", only, dressTile)
    if only and only ~= "tag" then return end
    for _, p in ipairs(type(page.stack.pieces) == "table" and page.stack.pieces or {}) do
        if type(p) == "table" and type(p.tag) == "table" and (not only or visible(p.tag)) then LX.Tag(p.tag, "npage") end
    end
end

-- A Stack row or line: its hover wash, and a picked line's wash (Parts.PickLine) in the wash layer
-- with Daylight UI's own edge, which rides it, in its edge piece. A list window's page can hold
-- hundreds of rows, so a row's hover wash is taken at its first hover (LX.lazy, the light hook).
dressLine = function(p, route, only)
    if not only or only == "hover" then
        if LX.hooks[route] and not held[p.hi] then LX.lazy[p.hi] = route else hover(p.hi, route) end
    end
    if only and only ~= "tile" then return end
    local pick, edge = p.pick, p.pickEdge
    if type(pick) ~= "table" or type(edge) ~= "table" then return end
    if type(p.GetRegions) == "function" and LX.Page.Drawn(p) then
        return LX.Page.Pick(p, pick, edge, route, type(p.lineSpec) == "table" and p.lineSpec.picked == true, p.stackKey)
    end
    if type(p.lineSpec) == "table" and p.lineSpec.picked == true then
        local v = values
        paintWash(pick, route, v.wash)
        check(keep(edge, DW.PaintPickEdge, edge))
        recolor(edge, route, DW.PaintPickEdge, edge)
        check(quietly(Render.Paint, edge, v.edge.color, shown(v.edge)))
        size(edge, route, v.edge.size, p, true)
    elseif undo[pick] or undo[edge] then
        giveBack(pick, "color")
        giveBack(edge, "color")
        giveBack(edge, "w")
    end
end

-- Tabs (Widgets.Tab: the Shop and Buy back tabs, a window's header tabs, the talent sets): the
-- picked one's line in the tab layer. Daylight UI paints that line on each hover and each step of
-- a pick's ease through the tab's own Paint (Options/Widgets.lua 2646-2658), which is heard on the
-- tab. head: a window's header tab, left to a painter that claims the windows' tabs.
local tabs = setmetatable({}, WEAK)                 -- tab -> { route, head, watched }

local function dressTab(b, o)
    local line, rest = b.line, b.lineRest
    if type(line) ~= "table" or type(rest) ~= "table" then return end
    local claim = o.head and DW.Claimed("tabs")
    if claim == nil then return end
    local drawn = LX.Page.Drawn(b)
    if claim then
        if drawn then return LX.Page.TabAway(b) end
        forget(line, "color")
        return giveBack(rest, "h")
    end
    if drawn then return LX.Page.Tab(b, o.route) end
    local v = values.tab
    if rawget(b, "picked") then
        QX.TabLine(line, rest, b, o.route, v, DW.PaintTabLine, line, b)
    else
        giveBack(line, "color")
        QX.rests[rest] = b
        size(rest, o.route, v.size, b)
    end
end

LX.Tabs = function(list, route, head)
    for _, b in ipairs(list) do
        if type(b) == "table" then
            local o = tabs[b]
            if not o then
                ns.WindowControls.Leave(b)
                o = {}
                tabs[b] = o
            end
            o.route, o.head = route, head == true
            if not o.watched and type(b.Paint) == "function" then
                o.watched = MX.HookOnce(b, "Paint", function()
                    if quiet > 0 or not running(o.route) then return end
                    if not checked() then return queue() end
                    again(dressTab, b, o)
                    if o.head and LX.Tabbed then LX.Tabbed() end
                end)
            end
            dressTab(b, o)
        end
    end
end

local function dressShop(page, only)
    dressParts(page, "nshop", only, dressShopTile)
    if not only or only == "tab" then LX.Tabs({ page.tabShop or false, page.tabBack or false }, "nshop") end
    if not only or only == "search" then LX.Search(page.search, "nshop") end
    local last = type(page.last) == "table" and page.last.stack
    for _, p in ipairs(type(last) == "table" and type(last.pieces) == "table" and last.pieces or {}) do
        if type(p.hi) == "table" and (not only or visible(p)) then dressLine(p, "nshop", only) end
    end
end

-- The trainer's skill bar (Widgets.Bar) keeps its height (docs/tasks/p3-window-parts-plan.md, Q4).
local function dressTrain(page, only)
    dressParts(page, "ntrain", only, dressTile)
    local bar = type(page.skill) == "table" and page.skill.bar
    if (not only or only == "bar") and type(bar) == "table" and shownPage(page.skill) then
        progress(bar, "ntrain", "pair", Char.PaintPetXP, nil, true)
    end
end

-- == The tracker and its card ==

-- The tracker's body (043-B) over Daylight UI's own box, which is hidden: under the list,
-- shown while the list has a height. It reaches round the list as Daylight UI's box does at the
-- sides and bottom, and above it only as far as Daylight UI keeps clear (Quests.BoxReach: the box's
-- top pad with Daylight UI's box on, else none), so the fold tab and what the list hangs from keep
-- their room. The list and its secure item buttons are never moved.
local holderWatched = setmetatable({}, WEAK)

local function onHolderShow()
    if quiet > 0 or not (on and qstale) then return end
    if not checked() then return queue() end
    if not qcheck() then return end
    qstale = false
    QX.Redress("tracker")
end

local function watchHolder(h) h:HookScript("OnShow", onHolderShow) end

-- A joined window's box (Column.lua) keeps the box's top pad clear, though Daylight UI's own is held off.
local function boxReach() return Q.BoxReach(ns.Column.Joined()) end

local function dressBox()
    local T = Q.Tracker()
    if not T then return end
    if not holderWatched[T.holder] then holderWatched[T.holder] = try(watchHolder, T.holder) end
    local b = bodies[T.holder]
    local px, top, bottom = boxReach()
    if not px then
        giveBack(T.box, "shown")
        if b then
            LX.Tracker.Strip(b)
            away(b)
        end
        return
    end
    local joined = ns.Column.Joined()
    if not joined and not hide(T.box, "qbox") then
        if b then b:Hide() end
        return
    end
    idOf[T.holder] = "tracker"
    b = bodyOf(T.holder, T.box)
    b.shell = Q.Shell(T.box)
    QX.own[b] = "qbox"
    local reach = px .. ":" .. top .. ":" .. bottom
    if b.reach ~= reach then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", T.view, "TOPLEFT", -px, top)
        b:SetPoint("BOTTOMRIGHT", T.view, "BOTTOMRIGHT", px, -bottom)
        b.reach, b.measure = reach, b
    end

    -- Column.lua draws a joined window's box. This body stays as the place the title's tag is laid on.

    if joined then
        giveBack(T.box, "shown")
        if b:IsShown() then b:Hide() end
        return
    end
    local view = T.view
    b.when = b.when or function()
        local ok, h = guard(view.GetHeight, view)
        return ok and readable(h) and h > 1
    end
    paintBody(T.holder, b)
end

-- How far the tint of tracker header hf stands in from its sides and top to start inside the body's border. The first
-- header lies along the body's top (TrackerLook.lua Tops); the others lie lower.
LX.HeaderInset = function(hf, v)
    local T, px, top = Q.Tracker(), boxReach()
    if not (T and px) then return 0, 0 end
    return LX.Inset(hf, v, px), LX.Tracker.Tops(hf) and LX.Inset(hf, v, top) or 0
end

-- The tracker's header (Rows.Paint's header block): its rule in its badge's color beside the badge (TrackerLook.lua), and a tint
-- from its top down to where Daylight UI has the rule.
local headerTints = setmetatable({}, WEAK)

local function dressHeader(hf)
    local r = hf.rule
    if type(r) ~= "table" or not r.SetVertexColor then return end
    qseen.header[hf] = true
    local v = values.tracker
    local T = Q.Tracker()
    LX.Tracker.Header(hf, T and bodies[T.holder])
    check(keep(r, Q.PaintHeaderRule, r))
    recolor(r, "qrow", Q.PaintHeaderRule, r)
    check(quietly(Render.Paint, r, LX.Tracker.Badge(hf.block and hf.block.id, v).color, shown(v.rule)))
    size(r, "qrow", v.rule.size)
    local t = headerTints[hf]
    if not t then
        t = Render.Solid(hf, "BACKGROUND", 0)
        headerTints[hf] = t
    end
    QX.own[t] = "qrow"
    local x, y = LX.HeaderInset(hf, v)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", hf, "TOPLEFT", x, -y)
    t:SetPoint("BOTTOMRIGHT", hf, "TOPRIGHT", -x, -Q.HeaderFoot(hf.block or {}))
    ownPaint(t, v.header)
end

LX.TrackerHeaders = function() return qseen.header end

-- The header blocks among the tracker's content.
local function seeHeaders(T)
    local content = T and T.content
    if type(content) ~= "table" or not content.GetChildren then return end
    for _, c in ipairs({ content:GetChildren() }) do
        if type(c) == "table" and c.kind == "header" then qseen.header[c] = true end
    end
end

-- A tracker objective's progress bar (Style.Bar): its fill in the class pair and its empty part in the
-- track layer. Daylight UI colors the fill through the bar itself (SetStatusBarColor), which is heard as
-- a write to the fill.
local fillOf = setmetatable({}, WEAK)               -- tracker bar -> its fill

local function onBarColor(bar, ...)
    local t = fillOf[bar]
    if t then noteVertex(t, ...) end
end

-- The fill as Daylight UI last drew it, in the file it had.
local function fillBack(t, file)
    replay(t)
    if file ~= nil then t:SetTexture(file) end
end

local function giveBar(bar)
    local t, back = fillOf[bar], Q.BarBack(bar)
    if t then giveBack(t, "color") end
    if back and standins[back] then
        giveBack(back, "shown")
        standins[back]:Hide()
    end
end

local function dressTrackerBar(bar)
    local t = type(bar) == "table" and Q.BarFill(bar)
    if not t then return end
    fillOf[bar] = t
    if not MX.HookOnce(bar, "SetStatusBarColor", onBarColor) then return end
    local ok, file = guard(t.GetTexture, t)
    check(keep(t, Q.PaintTrackerBar, bar))
    mark(t, "color", "questrow", fillBack, ok and file or nil, Q.PaintTrackerBar, bar)
    local v = values.fill
    check(quietly(Q.PlainBar, bar))
    check(quietly(Render.PaintPair, t, v.pair[2], v.pair[1], shown(v)))
    local back = Q.BarBack(bar)
    if back then stand(back, "questrow", qlayer("track")) end
end

-- The bars PinnoUI dressed in each row, with their lines. A line that leaves its row goes to the row's spares
-- with its bar still shown (Rows.lua 143-158: parts' list starts with nil), and may come back later.
local rowBars = setmetatable({}, WEAK)              -- tracker row -> { bar -> its line }

-- Gives back row f's bars whose line is gone, or every one (all).
local function giveBars(f, all)
    local bars = rowBars[f]
    if not bars then return end
    for bar, l in pairs(bars) do
        if all or type(f.lines) ~= "table" or f.lines[l.key] ~= l then
            bars[bar] = nil
            giveBar(bar)
        end
    end
end

local function dressBars(f)
    giveBars(f)
    for _, l in pairs(type(f.lines) == "table" and f.lines or {}) do
        if type(l) == "table" and l.kind == "bar" and type(l.bar) == "table" and l.key ~= nil then
            rowBars[f] = rowBars[f] or {}
            rowBars[f][l.bar] = l
            dressTrackerBar(l.bar)
        end
    end
end

-- A tracker row (the public "questrow" paint): its hover wash, its title's tag and its progress bars.
-- only: "hover", "tag" or "bar" for a look change.
local rowTags = setmetatable({}, WEAK)              -- tracker row -> the tag fill PinnoUI recolored

local function dressRow(f, only)
    if not only or only == "hover" then hover(f.hi, "questrow", "tracker") end
    if not only or only == "bar" then dressBars(f) end
    if only and only ~= "tag" then return end
    local title = type(f.lines) == "table" and f.lines.title
    local tag = type(title) == "table" and title.tag
    if type(tag) == "table" and type(tag.fill) == "table" and tag.fill.SetVertexColor then
        rowTags[f] = tag.fill
        tagFill(tag.fill, "questrow", values.tracker.chip)
    end
end

-- Daylight UI pools its tracker frames by kind (Layout.lua 136-141, Rows.lua 163-173), and a
-- quest-offer popup takes a quest frame without a "questrow" report (Tracker.lua 655-668). A
-- dressed frame painted as anything but a reported quest gives back its wash, tag and bars.
local function reported(blk)
    return blk.kind == "quest" and type(blk.quest) == "table" and blk.quest.state ~= "popup"
end

local function retireRow(f)
    qseen.row[f] = nil
    if type(f.hi) == "table" then unlight(f.hi) end
    local t = rowTags[f]
    rowTags[f] = nil
    if t then giveBack(t, "color") end
    giveBars(f, true)
end

-- The tracker's card (043-E): its shell hidden under PinnoUI's body, and a section rule under
-- each heading (Objectives, Rewards). Without the shell's accessor, or with a shell that will not
-- hide, the card keeps Daylight UI's shell and PinnoUI draws nothing on it. The shell PinnoUI
-- hid is held by reference, so it goes back when the accessor is lost or names another shell.
local cardRules = {}
local cardShells = setmetatable({}, WEAK)           -- card -> the shell PinnoUI holds hidden

local function dressCard()
    local card = Q.Card()
    if not card then return end
    local s = Q.Shell(card)
    local had = cardShells[card]
    if had and had ~= s then
        cardShells[card] = nil
        giveBack(had, "shown")
    end
    local b = bodies[card]
    if not (s and hide(s, "qcard")) then
        if b then ownAway(b) end
        for _, t in ipairs(cardRules) do ownAway(t) end
        return
    end
    cardShells[card] = s
    idOf[card] = "card"
    b = bodyOf(card)
    b.shell = s
    QX.own[b] = "qcard"
    paintBody(card, b)
    local v = values.section
    local heads, n = Q.Heads(), 0
    for _, fs in ipairs(card.texts) do
        local ok, vis = guard(fs.IsShown, fs)
        local okT, text = guard(fs.GetText, fs)
        if ok and vis == true and okT and type(text) == "string" and not Windows.Secret(text) and heads[text] then
            n = n + 1
            local t = cardRules[n]
            if not t then
                t = Render.Solid(card, "ARTWORK", 0)
                cardRules[n] = t
            end
            QX.own[t] = "qcard"
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -1)
            t:SetPoint("TOPRIGHT", fs, "BOTTOMRIGHT", 0, -1)
            t:SetHeight(Geometry.Px(card, v.size or 1))
            ownPaint(t, v)
        end
    end
    for i = n + 1, #cardRules do cardRules[i]:Hide() end
end

-- == Hooks and paints ==

-- Ends a quest hook: its pieces go back, PinnoUI's own on its route are hidden (qlight: every
-- hover wash goes back to Daylight UI). The handle is noted as leaving until it is seen unhooked.
local function dropQHook(name)
    local h = qhooks[name]
    qhooks[name] = nil
    noted = noted + 1
    qsettled = false
    if h ~= nil and h ~= false then leaving[name] = h end
    if name == "qlight" then
        for tex, s in pairs(standins) do
            if s.top and held[tex] then
                s.frac = 0
                giveBack(tex, "shown")
                s:Hide()
            end
        end
    else
        awayOwn(name)
        if name == "qrow" then LX.Tracker.Away() end
    end
    if leaving[name] == h and (not live(h) or unhook(h)) then leaving[name] = nil end
end

-- Stops a quest paint: Daylight UI paints its rows or tiles again (public API.Off); its pieces go
-- back and PinnoUI's own on its route are hidden.
local function dropQPaint(kind)
    local h = qpaints[kind]
    qpaints[kind] = nil
    noted = noted + 1
    qsettled = false
    awayOwn(kind)
    if h and h ~= PENDING then stopping[h] = kind end
end

-- Every quest hook still hearing, and the internals there, read once a frame: a hook Daylight UI
-- ended or whose function was replaced gives back its pieces, and is made again on the next
-- frame; internals that came or went since the last QX.Internals bring the hooks and paints in
-- line on the next frame. Any quest callback or paint checks them all, so a replaced journal
-- function is caught by a tracker paint too. The Character window's sweep (Daylight.Windows.Sweep)
-- is its own. Returns whether the Quests internals are there.
local qswept = false
local seenQ, seenN, seenL                           -- the internals QX.Internals last settled on
local lookAgain

qcheck = function()
    if qswept then return qavail end
    local dropped = false
    for name, h in pairs(qhooks) do
        if not hears(h) then
            try(dropQHook, name)
            dropped = true
        end
    end
    qavail, navail, lavail = Q.Available(), N.Available(), Q.CanLight()
    if type(C_Timer) == "table" then
        qswept = true
        C_Timer.After(0, function() qswept = false end)
    end
    if dropped or qavail ~= seenQ or navail ~= seenN or lavail ~= seenL then
        qsettled = false
        queue()
    end
    return qavail
end

-- Whether the internals route name needs are there, checked now.
qok = function(name)
    qcheck()
    return availOf(name)
end

-- Whether quest hook name may dress now.
local function qmay(name)
    if quiet > 0 or not (on and qhooks[name]) then return false end
    if not checked() then
        queue()
        return false
    end
    return qok(name) and qhooks[name] ~= nil
end

-- The NPC window's pages by their hook: the page's id and its builder.
local NPC_PAGES = { npage = { "talk", dressTalk }, nshop = { "shop", dressShop }, ntrain = { "train", dressTrain } }

local function onNpcPage(name)
    local at = NPC_PAGES[name]
    local p = N.Page(at[1])
    if not (p and shownPage(p)) then return end
    again(at[2], p)
    if type(p.win) == "table" then again(LX.Page.Stand, p.win, "npc", name) end
end

local QCALLBACKS = {
    qlist = function()
        if not qmay("qlist") then return end
        local f = Q.Journal()
        if not f then return end
        journalBody(f)
        dressList(f)
    end,
    qpage = function()
        if not qmay("qpage") then return end
        local f = Q.Journal()
        if not f then return end
        journalBody(f)
        dressPage(f, nil, true)
    end,
    qrow = function(f, blk)
        if type(f) ~= "table" or type(blk) ~= "table" or not qmay("qrow") then return end
        if blk.kind == "header" then return dressHeader(f) end
        if blk.kind == "zone" then return LX.Tracker.Zone(f) end
        if f.ring then LX.Tracker.Row(f) end
        if qseen.row[f] and not reported(blk) then retireRow(f) end
    end,
    qhover = function(f, lit)
        if type(f) == "table" and qmay("qhover") then LX.Tracker.Hover(f, lit) end
    end,
    qdim = function(f)
        if type(f) == "table" and qmay("qdim") then LX.Tracker.Dim(f) end
    end,
    qbox = function()
        if qmay("qbox") then dressBox() end
    end,
    qcard = function()
        if qmay("qcard") then dressCard() end
    end,

    -- Every Parts.Light call comes here; only a wash PinnoUI holds is read.

    qlight = function(t, lit, instant)
        local s = standins[t]
        if not (s and s.top and held[t]) then
            local route = lit == true and (LX.lazy[t] or LX.Claim and LX.Claim(t))
            if route and running(route) and qmay("qlight") then again(hover, t, route) end
            return
        end
        if not qmay("qlight") then return end
        if not Q.CanEase() then return unlight(t) end
        ease(t, s, lit == true, instant == true)
    end,

    -- The open page's footer was painted: its fill, a pick or a confirm step.

    npage = function() if qmay("npage") then onNpcPage("npage") end end,
    nshop = function() if qmay("nshop") then onNpcPage("nshop") end end,
    ntrain = function() if qmay("ntrain") then onNpcPage("ntrain") end end,
}

local function qpaintMay(kind, f)
    if quiet > 0 or not (on and qpaints[kind]) or type(f) ~= "table" then return false end
    if not checked() then
        queue()
        return false
    end
    qcheck()
    return qpaints[kind] ~= nil and paintWanted(kind)
end

local QPAINTS = {
    questrow = function(f)
        if not qpaintMay("questrow", f) then return end
        qseen.row[f] = true
        dressRow(f)
    end,
    questitem = function(f, parts, info)
        if not qpaintMay("questitem", f) then return end
        if not itemPage(f) then return end
        local icon = type(parts) == "table" and parts.icon or nil
        local id = type(info) == "table" and info.id or nil
        local a = { icon, id, spec = rawget(f, "spec") }
        qseen.item[f] = a
        redressItem(f, a)
    end,
}

-- The game sent an item: a reward ring painted without its quality is painted again, and a tile
-- no dressed surface takes is given back.
local function itemInfo(id)
    if not (on and qpaints.questitem and qpaints.questitem ~= PENDING) then return end
    if not checked() then return queue() end
    qcheck()
    for t, a in pairs(qseen.item) do
        if held[t.edge] and (not itemSurface(t) or (a.wait and (not readable(id) or a[2] == id))) then
            QX.quests(again, redressItem, t, a)
        end
    end
end

local itemEvents = CreateFrame("Frame")
itemEvents:RegisterEvent("GET_ITEM_INFO_RECEIVED")
itemEvents:SetScript("OnEvent", function(_, _, id) again(itemInfo, id) end)

-- What a look change of each layer redraws on each quest surface and on the NPC window's pages: groups of
-- that surface's pieces. The NPC window's shell layers are its window paint's (Windows.Repaint).
local ACTS = { button = { "button" }, buttonEdge = { "button" }, buttonPrimary = { "button" }, lit = { "button" } }
local BARS = { track = { "bar" }, fill = { "bar" } }

local function groups(t, ...)
    for i = 1, select("#", ...) do
        for k, v in pairs((select(i, ...))) do t[k] = v end
    end
    return t
end

local FIELD = {}
for _, key in ipairs(ns.Style.FIELD) do FIELD[key] = { "search" } end

local GROUP = {
    journal = groups({ body = { "body" }, border = { "body" }, shadow = { "body" }, section = { "zone" }, chip = { "tag" }, hover = { "hover" } }, FIELD),
    details = groups({ body = { "body" }, border = { "body" }, shadow = { "body" }, section = { "section" },
        footer = { "footer" }, rarity = { "item" }, tile = { "tile" }, tileEdge = { "tile" }, hover = { "tile", "button" } },
        ACTS, BARS),
    npc = groups({ section = { "section" }, tile = { "tile" }, tileEdge = { "tile" }, wash = { "tile" },
        hover = { "hover", "button" }, rarity = { "item" }, footer = { "footer" }, tab = { "tab" }, trackerTag = { "tag" } }, ACTS, BARS, FIELD,
        { lit = { "tile", "button" }, strip = { "tile" }, stroke = { "tile" } }),
    tracker = groups({ body = { "box" }, border = { "box", "header" }, shadow = { "box" }, trackerBody = { "box" }, trackerBorder = { "box", "header" },
        trackerShadow = { "box" }, header = { "header" }, rule = { "header" }, trackerRule = { "header" },
        trackerQuests = { "header", "tracked" }, trackerCampaign = { "header", "tracked" }, trackerWorld = { "header", "tracked" },
        trackerBonus = { "header", "tracked" }, trackerPlate = { "tracked" }, trackerPoint = { "tracked" }, trackerTracked = { "tracked" },
        trackerTight = { "tight" }, trackerOther = { "header" }, trackerMark = { "mark" }, trackerTag = { "tag" }, trackerZone = { "zone" }, hover = { "hover" } }, BARS),
    card = { body = { "card" }, border = { "card" }, shadow = { "card" }, trackerBody = { "card" },
        trackerBorder = { "card" }, trackerShadow = { "card" }, section = { "card" } },
}

-- The hooks' pieces dressed again from what is there now. surface limits it to one surface's;
-- only (a look change) to one group of its pieces, on the pieces that show now. A
-- hidden piece takes the look at Daylight UI's next fill or paint of it: the journal fills each page
-- as it shows (Journal.lua 1107-1140, 1242-1248), the card as it opens, the NPC window each of its
-- pages as it shows, and a footer button or the tracker that shows with an older look is dressed
-- again then. Internals that came or went since the last QX.Internals bring the hooks and paints in
-- line first (QX.Internals).
local redressPieces

-- Whether the internals are as QX.Internals last settled on. False once it ran again, for every piece.
local function steady()
    qavail, navail, lavail = Q.Available(), N.Available(), Q.CanLight()
    if qavail == seenQ and navail == seenN and lavail == seenL then return true end
    qsettled = false
    QX.Internals()
    return false
end

QX.Redress = function(surface)
    if on and checked() and steady() then QX.quests(redressPieces, surface) end
end

-- The quest list joined the map's window or left it (Column.lua).
function Windows.TrackerJoined() QX.Redress("tracker") end

-- The layers of a look change (a set) dressed again on every quest surface and the NPC window's pages. The
-- item pass reaches every page's tiles, so it runs once.
QX.Layers = function(layers)
    if not (on and checked()) or not steady() then return end
    local items = false
    for surface, of in pairs(GROUP) do
        local done = { item = items }
        for layer in pairs(layers) do
            for _, only in ipairs(of[layer] or {}) do
                if not done[only] then
                    done[only] = true
                    items = items or only == "item"
                    QX.quests(redressPieces, surface, only)
                end
            end
        end
    end
end

redressPieces = function(surface, only)
    local all = surface == nil
    if qavail and (all or surface == "journal" or surface == "details") then
        local f = Q.Journal()
        if f and (qhooks.qlist or qhooks.qpage) then
            if not only then
                QX.quests(again, journalBody, f)
                if qhooks.qlist and (all or surface == "journal") then QX.quests(again, dressList, f) end
                if qhooks.qpage and (all or surface == "details") then QX.quests(again, dressPage, f) end
            elseif only == "body" then
                local page = Q.JournalPage() == "quest" and "details" or "journal"
                if page == surface and visible(f) then QX.quests(again, journalBody, f) end
            elseif surface == "journal" then
                if qhooks.qlist then QX.quests(again, dressList, f, only) end
            elseif only ~= "item" and qhooks.qpage then
                QX.quests(again, dressPage, f, only)
            end
        end
    end
    if qpaints.questitem and qpaints.questitem ~= PENDING
        and (all or surface == "details" or surface == "npc") and (not only or only == "item") then
        for t, a in pairs(qseen.item) do
            if not only or visible(t) then QX.quests(again, redressItem, t, a) end
        end
    end
    if navail and (all or surface == "npc") and only ~= "item" then
        for name, at in pairs(NPC_PAGES) do
            local p = qhooks[name] and N.Page(at[1])
            if p and shownPage(p) and (not only or visible(p)) then
                QX.npc(again, at[2], p, only)
                if type(p.win) == "table" then QX.npc(again, LX.Page.Stand, p.win, "npc", name) end
            end
        end
    end
    if qavail and (all or surface == "tracker") then
        local T = Q.Tracker()
        if only and not (T and visible(T.holder)) then
            qstale = true
        else
            if qhooks.qbox and (not only or only == "box") then QX.quests(again, dressBox) end
            if qhooks.qrow and (not only or only == "header") then
                if not only then
                    QX.quests(again, seeHeaders, T)
                    Q.Redraw()
                end
                for hf in pairs(qseen.header) do
                    if not only or visible(hf) then QX.quests(again, dressHeader, hf) end
                end
            end
            if qhooks.qrow and only == "zone" then QX.quests(again, LX.Tracker.Zones) end
            if qhooks.qrow and only == "mark" then QX.quests(again, LX.Tracker.Marks) end
            if qhooks.qrow and only == "tracked" then QX.quests(again, LX.Tracker.Tracked) end
            if qhooks.qrow and (not only or only == "tight") then QX.quests(again, LX.Tracker.Tight) end
            if qpaints.questrow and qpaints.questrow ~= PENDING and (not only or only == "tag" or only == "hover" or only == "bar") then
                for f in pairs(qseen.row) do
                    if not only or visible(f) then QX.quests(again, dressRow, f, only) end
                end
            end
            if not only then qstale = false end
        end
    end
    if qavail and (all or surface == "card") and qhooks.qcard then
        local card = Q.Card()
        if card then
            local ok, vis = guard(card.IsShown, card)
            if ok and vis == true then QX.quests(again, dressCard) end
        end
    end
end

-- A timed look for internals a switch wants: only the internals missing at the last QX.Internals
-- are read, and only ones that came bring the hooks and paints in line again. Internals that go
-- are caught by the hooks' own checks (qcheck).
lookAgain = function()
    if qtries >= Windows.TRIES or type(C_Timer) ~= "table" then return end
    qwaiting, qtries = true, qtries + 1
    C_Timer.After(Windows.RETRY, function()
        qwaiting = false
        if not on then return end
        local came = (not seenQ and Q.Available()) or (not seenN and N.Available()) or (not seenL and Q.CanLight())
        if not came then return lookAgain() end
        qsettled = false
        QX.Internals()
    end)
end

-- The quest and NPC hooks and paints brought in line with the switches and the internals: what is
-- not wanted, or whose internals are not all there, is dropped; what is wanted and missing is
-- made, and what is there is dressed. Runs once a change (a start, an Apply, a dropped hook, an
-- internal that came or went); an equipment change finds it settled. While a switch wants
-- internals that are not there it looks again every Windows.RETRY seconds, Windows.TRIES times.
QX.Internals = function()
    if qsettled or not on then return end
    qsettled = true
    qavail, navail, lavail = Q.Available(), N.Available(), Q.CanLight()
    seenQ, seenN, seenL = qavail, navail, lavail
    for name, h in pairs(qhooks) do
        if not (availOf(name) and qwanted(name) and hears(h)) then try(dropQHook, name) end
    end
    for kind, h in pairs(qpaints) do
        if not paintWanted(kind) or (h ~= PENDING and not live(h)) then dropQPaint(kind) end
    end
    qsettled = true
    local missing = false
    for _, name in ipairs(QNAMES) do
        if qwanted(name) and not availOf(name) then missing = true end
    end
    if not missing then
        qtries = 0
    elseif not qwaiting then
        lookAgain()
    end
    if not (qavail or navail or lavail) then return end
    local want, nwant = {}, {}
    for _, name in ipairs(QNAMES) do
        if qwanted(name) and availOf(name) and not qhooks[name] and leaving[name] == nil then
            local into = QHOOK_OF[name] == "npc" and nwant or want
            into[name] = qhear(QCALLBACKS[name], into == nwant and "npc" or name == "qlight" and "windows" or "quests")
        end
    end
    if next(want) ~= nil then
        for name, h in pairs(Q.Hook(want) or {}) do qhooks[name] = h end
    end
    if next(nwant) ~= nil then
        for name, h in pairs(N.Hook(nwant) or {}) do qhooks[name] = h end
    end
    for _, set in ipairs({ want, nwant }) do
        for name in pairs(set) do
            if not qhooks[name] then qsettled = false end
        end
    end
    for kind in pairs(QPAINT_IDS) do
        if paintWanted(kind) and not qpaints[kind] then
            for h, k in pairs(stopping) do
                if k == kind and live(h) then
                    stopping[h] = nil
                    qpaints[kind] = h
                    break
                end
            end
            if not qpaints[kind] then
                qpaints[kind] = PENDING
                local h = Q.Paint(kind, qhear(QPAINTS[kind], "quests"))
                qpaints[kind] = h
                if not h then qsettled = false end
            end
        end
    end
    QX.Redress()
end

-- Every quest hook and paint ended (the windows off, a lost fit check).
QX.Stop = function()
    for name in pairs(qhooks) do try(dropQHook, name) end
    for kind in pairs(qpaints) do dropQPaint(kind) end
end

-- The quest hooks and paints are brought in line again at the next QX.Internals.
QX.Dirty = function() qsettled = false end

-- The NPC window or its scene painted (made, a new title, a style change, which repaints its
-- palette-tracked pieces): its open page is dressed again over Daylight UI's paint.
QX.Painted = function()
    if not on then return end
    if qhooks.npage or qhooks.nshop or qhooks.ntrain then return QX.Redress("npc") end
    if windowWanted("npc") then MX.Soon(QX.Late) end
end

-- A window painted with no page hook: Daylight UI built it after the timed looks ran out. It is
-- painted before its host is stored (Npc/Window.lua 1317-1318), so the internals are read on the
-- next frame.
QX.Late = function()
    if on and checked() and N.Available() then QX.Redress("npc") end
end

-- The builders WindowLists.lua dresses with. Each takes its hook's name (route).
LX.Overlay, LX.TopRule, LX.Hover, LX.Button, LX.Parts = overlay, topRule, hover, dressButton, dressParts
LX.Unlight, LX.GiveBack = unlight, giveBack
LX.Line, LX.Visible, LX.OwnPaint, LX.Layer = dressLine, visible, ownPaint, qlayer
LX.Strips, LX.LayStrips, LX.PaintStrips = strips, layStrips, paintStrips
LX.Tile = function(b, route)
    dressTile(b, route, false)
    dressItem(b, b.icon, nil, route)
end

-- The same tile where Daylight UI can pick it, and an item icon's rarity edge alone, in color.
LX.PickTile = function(b, route)
    dressTile(b, route, true)
    dressItem(b, b.icon, nil, route)
end
LX.Ring = function(b, icon, color, route) dressItem(b, icon, nil, route, color) end
LX.IsTile = isTile

-- The same housing for every other button (WindowButtons.lua), and whether this file dressed button b.
LX.ButtonPieces, LX.DrawButton, LX.ClearButton = buttonPieces, drawButton, clearButton
LX.HasButton = function(b) return buttons[b] ~= nil end
LX.HasTab = function(b)
    return tabs[b] ~= nil or (OWN_PAGES[rawget(b, "id") or false] == true and Windows.Scope(b) == "character")
end

-- The builders the Settings Preview draws its own pieces with (WorkspaceWindowPreview.lua).
LX.MakeButton, LX.PaintButton, LX.MakeTile, LX.PaintHousing = makeButton, paintButton, makeTile, paintHousing
LX.BottomRule, LX.OBJ_BAR = bottomRule, OBJ_BAR

-- The public paints a list window runs as routes: route -> its Paint kind.
LX.paints = {}

-- Starts route name's paint, or takes up its last one while that still waits to stop. A handle, or nil.
LX.Paint = function(name, cb)
    for h, k in pairs(stopping) do
        if k == name and live(h) then
            stopping[h] = nil
            return h
        end
    end
    return DW.Paint(cb, LX.paints[name])
end

-- A list hook or paint ended: its pieces go back, PinnoUI's own on it are hidden, and its handle is
-- noted as leaving (a paint's as stopping) until it is seen ended.
LX.Drop = function(name)
    local h = LX.hooks[name]
    LX.hooks[name] = nil
    noted = noted + 1
    awayOwn(name)
    if h and LX.paints[name] then
        stopping[h] = name
        return
    end
    if h then leaving[name] = h end
    if h and (not live(h) or unhook(h)) then leaving[name] = nil end
end

end)()

LX.StartRoute = function(route) LX.routes[route] = true end

-- Ends a route: its pieces go back now, and what refuses is tried again.
LX.EndRoute = function(route)
    if not LX.routes[route] then return end
    LX.routes[route] = nil
    noted = noted + 1
    awayOwn(route)
    if giveBackOutstanding() then queue() end
end

LX.values, LX.held, LX.own, LX.bodies, LX.idOf = values, held, QX.own, bodies, idOf
LX.Checked, LX.Queue, LX.Again, LX.Try, LX.Running, LX.Shown = checked, queue, again, try, running, shown
LX.Hide, LX.Mark, LX.Marked, LX.Stand, LX.Progress, LX.ShowOwn = hide, mark, marked, stand, progress, showOwn
LX.Owe = function() dirty = true end                -- a piece waits for the fight's end (or the next pass)
LX.Settle = function() if dirty and not QX.working then queue() end end
LX.Body, LX.PaintBody, LX.Wanted, LX.Hears = bodyOf, paintBody, windowWanted, hears
LX.Ground = ground
LX.Quietly, LX.Forget = quietly, forget
LX.OwnPage = function(id) return OWN_PAGES[id or false] == true end

-- Hides a row's stripe under PinnoUI's. Whether Daylight UI has it shown.
LX.Stripe = function(t, route)
    if type(t) ~= "table" or not hide(t, route) then return false end
    return held[t].want == true
end
LX.Inside = function(f) return LX.Inset(f, valuesFor(f), 0) end
LX.On = function() return on end
LX.Quiet = function() return quiet > 0 end
LX.Leaving = function(name) return leaving[name] ~= nil end
LX.Soon, LX.HookOnce = MX.Soon, MX.HookOnce
LX.LightChanged = function()
    QX.Dirty()
    QX.Internals()
end

-- Marks a region's anchors to go back, once a route's time.
LX.KeepSpot = function(r, route)
    if marked(r, "spot") then return mark(r, "spot", route) end
    local ok, e = guard(entryOf, r)
    check(ok)
    mark(r, "spot", route, putOne, e)
end

-- Window f's top line r under its body's border in look v, or where Daylight UI has it when that is lower.
LX.Hang = function(f, r, v)
    if restricted(r) then return end
    local d, noted = Geometry.Px(f, Render.EdgePx(v.border)), marked(r, "spot")
    local ok, points = true, noted and undo[r].spot.p1.points
    if not noted then ok, points = guard(pointsOf, r) end
    if not ok then return end
    local over = false
    for _, p in ipairs(points) do over = over or p[5] > -d end
    if not over then return giveBack(r, "spot") end
    LX.KeepSpot(r, "public")
    Render.HangUnder(r, points, d)
end

-- The "gamewindow" paint's handle and the hole hook's, while they dress. Read only.
function Windows.GamePaint() return MX.paint end
function Windows.MapHook() return MX.hook end

-- == The game's windows (docs/tasks/p3-gamewindow.yaml) ==
--
-- The world map, as Daylight UI's Skins dress it, reached by the public "gamewindow" paint: its
-- shell hidden under PinnoUI's body, its top line recolored, through the shell's dress, give-back
-- and retries. The paint runs only while a game window is wanted (the windows and its switch on).
-- The map is dressed only while its paint is live and the hook on its shell's hole hears: while
-- Daylight UI's journal covers the quest log the body leaves that area free, as Daylight UI's own
-- background does. No script of PinnoUI's sits inside the map: its body is quiet. Every signal
-- heard inside the game's or Daylight UI's code (the hole, the size signals, the map opening, a
-- Skins setting, a plugin's paint, a write on the top line) only asks for reconcile on the next
-- frame, which paints. The section runs as its own function, so its locals stay out of the file's.

;(function()

-- Whether a host of a kind other than "window" is wanted now.
local function gameWanted()
    if not on then return false end
    for id in pairs(Style.WINDOW.kinds) do
        if windowWanted(id) then return true end
    end
    return false
end

local function isGame(f) return (MX.kind[f] or "window") ~= "window" end

-- Every game window host, dressed again (or given back: dress reads the switch, the paint and the
-- hook).
local function redressGames()
    for f, parts in pairs(partsOf) do
        if isGame(f) then again(dress, f, parts) end
    end
end

-- Whether the hole hook hears, and whether a game window may be dressed: the hook hears and the
-- paint is live (or being made: its first paints run inside me.Paint).
MX.Hears = function() return hears(MX.hook) end
MX.Live = function() return hears(MX.hook) and (MX.making == true or live(MX.paint)) end

-- Each claim another painter holds on kind's windows now, as one string; nil when one cannot be
-- read. A claim made or given up repaints the kind without PinnoUI's paint (API.lua 815-824,
-- Kit.lua 638-643), so the windows are dressed again when it changes.
local CLAIMS = { "shell", "topLine", "title", "close" }

MX.Claims = function(kind)
    local out = ""
    for _, part in ipairs(CLAIMS) do
        local c = DW.Claimed(part, kind)
        if c == nil then return nil end
        out = out .. (c and "1" or "0")
    end
    return out
end

local function shownNow(f)
    local ok, v = guard(f.IsShown, f)
    return ok and v == true
end

-- Whether a game window is dressed (shown: and open now).
local function anyDressed(open)
    for f in pairs(partsOf) do
        if isGame(f) and dressed[f] and (not open or shownNow(f)) then return true end
    end
    return false
end

-- The top line's thickness and place on window f at its scale now, its color left as it is.
local function lineSize(f, parts)
    local r = parts.topLine
    if type(r) ~= "table" or not MX.lines[r] or DW.Claimed("topLine", MX.kind[f]) ~= false then return end
    size(r, "public", valuesFor(f).topLine.size)
    LX.Hang(f, r, valuesFor(f))
end

local function scaleOf(f)
    local ok, s = guard(f.GetScale, f)
    return ok and readable(s) and s or nil
end

-- Asks Daylight UI to repaint kind's windows after a claim changed: its look, then every painter
-- in the order they registered, so a later painter's paint stays on top (API.lua 763-793). Once a
-- claim set: a repaint that leaves the claims unnoted asks no second one, and the next dress
-- clears the note.
local function repaintFor(kind, claims)
    if claims == nil or MX.asked[kind] == claims then return end
    MX.asked[kind] = claims
    ask(kind)
end

-- The game windows brought in line on the frame after a signal. A paint that is no longer live or
-- a hook that no longer hears is taken up by a pass (MX.Sync); a claim made or given up since
-- their last dress asks Daylight UI's ordered repaint; a dressed, open window's body and top line
-- follow its size and scale now. Signals heard before Daylight UI places a window on its next
-- frame (MapMove's show and layout, MapMove.lua 325-344) ask for it twice (MX.Twice), so the
-- window is followed to its last place.
local reconcile

reconcile = function()
    if not on then return end
    if not checked() then return queue() end
    if not anyDressed(false) then return end
    if not MX.Live() then return queue() end
    for f, parts in pairs(partsOf) do
        if isGame(f) and dressed[f] and hostOn(f) then
            local kind = MX.kind[f]
            local claims = MX.Claims(kind)
            if claims ~= MX.claims[kind] then
                repaintFor(kind, claims)
            elseif shownNow(f) then
                if stale[f] then
                    stale[f] = nil
                    again(dressBody, f, parts)
                elseif bodies[f] then
                    again(paintBody, f, bodies[f])
                end
                again(lineSize, f, parts)
                MX.scale[f] = scaleOf(f)
            end
        end
    end
end

MX.Rank(reconcile, 1)

-- A game window f dressed (inside Daylight UI's paint, which may run inside the game's opening of
-- it, Kit.lua 749-753): its claims noted, its Show watched, open or closed, so each opening is
-- followed, and its body painted by reconcile on the next frame, never inside the paint.
MX.Dressed = function(f)
    local kind = MX.kind[f]
    MX.claims[kind] = MX.Claims(kind)
    MX.asked[kind] = nil
    if showHooked[f] == nil then showHooked[f] = try(hookShow, f) end
    stale[f] = true
    if shownNow(f) then MX.Soon(reconcile) end
end

-- The map opened: followed on the next two frames, after Daylight UI placed it.
MX.Opened = function(f)
    if dressed[f] then MX.Twice(reconcile) end
end

-- A Skins setting changed (Skins sized the map before it fired): the map and the journal beside
-- it follow on the next two frames, the journal also while the map's own switch is off.
local function onSkins(scope)
    if scope ~= "Skins" or not on then return end
    QX.Moved()
    if anyDressed(false) then MX.Twice(reconcile) end
end

-- Daylight UI's border glow changed, General's or a section's. A window that is closed takes it as it shows.
local function onGlow(path)
    if not on or type(path) ~= "string" or not path:lower():find("glow", 1, true) then return end
    for f, b in pairs(bodies) do
        if b:IsShown() then
            again(LX.Glow, b, valuesFor(f))
        end
    end
end

-- A plugin started or stopped a paint, or another write landed on a top line PinnoUI paints (a
-- repaint of Daylight UI's with no paint of PinnoUI's after it: the paint stopped).
local function onClaims()
    if on and anyDressed(false) then MX.Soon(reconcile) end
end

MX.Wrote = function()
    if mine == 0 and on then MX.Soon(reconcile) end
end

-- After Style.BackHole(s, hole): the body whose shell it is follows the hole on the next frame.
local function onHole(s)
    if not (on and type(s) == "table") then return end
    for f, parts in pairs(partsOf) do
        if isGame(f) and dressed[f] and rawequal(parts.shell, s) then return MX.Soon(reconcile) end
    end
end

-- The map grew or shrank (maximized, minimized, the quest log beside a maximized map, the game's
-- panels laid out again): an open, dressed map and the journal follow on the next two frames. The
-- signals come before the game writes its own size, and MapMove places the map again on its next
-- frame (MapMove.lua 338-343), so the second pass runs after that placement whatever job already
-- holds the next frame's timer. A closed map, or one whose switch is off, asks for nothing.
local function onSize()
    if not on then return end
    if anyDressed(true) then MX.Twice(reconcile) end
    QX.Moved()
end

-- A mouse button released: MapMove's right-click reset (MapMove.lua 224-227, 305-306) and the
-- grip's release set the map's scale with no signal. On the next frame an open, dressed window
-- whose scale changed since its last reconcile follows it, and the journal's page one whose own
-- scale changed, the map dressed or not. A grip step is not a release.
local function scaleMoved()
    if not on then return end
    if QX.Laid(true) then QX.Moved() end
    for f in pairs(partsOf) do
        if isGame(f) and dressed[f] and shownNow(f) and scaleOf(f) ~= MX.scale[f] then
            MX.Soon(reconcile)
            QX.Moved()
            return
        end
    end
end

MX.Rank(scaleMoved, 0)

local function onMouseUp()
    if on and (anyDressed(true) or QX.Laid()) then MX.Soon(scaleMoved) end
end

-- The signals, each made once a session and tried again at each pass until it is: the size
-- signals Daylight UI's MapMove follows (MapMove.lua 328-344), a mouse release, a Skins setting
-- (public SettingChanged) and a plugin's paint started or stopped.
local signaled = {}

local function signals()
    local reg = rawget(_G, "EventRegistry")
    if type(reg) == "table" and type(reg.RegisterCallback) == "function" then
        if not signaled.max then signaled.max = try(reg.RegisterCallback, reg, "WorldMapMaximized", onSize, MX) end
        if not signaled.min then signaled.min = try(reg.RegisterCallback, reg, "WorldMapMinimized", onSize, MX) end
    end
    if not signaled.panels and type(rawget(_G, "UpdateUIPanelPositions")) == "function" then
        signaled.panels = try(hooksecurefunc, "UpdateUIPanelPositions", onSize)
    end
    if not signaled.mouse then
        signaled.mouse = try(function()
            local ev = CreateFrame("Frame")
            ev:RegisterEvent("GLOBAL_MOUSE_UP")
            ev:SetScript("OnEvent", function() guard(onMouseUp) end)
        end)
    end
    if not signaled.setting then signaled.setting = DW.OnSetting(function(scope, path)
        guard(onSkins, scope)
        guard(onGlow, path)
    end) end
    if not signaled.plugins then signaled.plugins = DW.OnPlugins(function() guard(onClaims) end) end
end
MX.Signals = signals

-- The hole hook ended: its handle is noted as leaving until it is seen unhooked.
local function dropHole()
    local h = MX.hook
    MX.hook = nil
    noted = noted + 1
    if h == nil or h == false then return end
    leaving.maphole = h
    if not live(h) or unhook(h) then leaving.maphole = nil end
end

-- The game windows' paint and hole hook brought in line with the switches: made while a game
-- window is wanted, else ended. A paint that is no longer live is dropped and made again; a paint
-- waiting to stop is taken up again, never a second; a hook still leaving is waited for. A new
-- paint dresses the windows in its first paints. Anything else that changed dresses them again
-- here, which gives them back while the paint or hook is missing. True when all is in line.
MX.Sync = function()
    if on then signals() end
    if not (gameWanted() and checked()) then
        if MX.paint then
            stopping[MX.paint] = "gamewindow"
            MX.paint = nil
            noted = noted + 1
        end
        if MX.hook then dropHole() end
        return true
    end
    local changed = false
    if MX.paint and not live(MX.paint) then
        MX.paint = nil
        noted = noted + 1
        changed = true
    end
    if MX.hook and not hears(MX.hook) then
        dropHole()
        changed = true
    end
    if not MX.hook and leaving.maphole == nil then
        MX.hook = DW.Map.Hook(function(s) guard(onHole, s) end)
        if MX.hook then changed = true end
    end
    if not MX.paint then
        for h, k in pairs(stopping) do
            if k == "gamewindow" and live(h) then
                stopping[h] = nil
                MX.paint = h
                changed = true
                break
            end
        end
        if not MX.paint then
            MX.making = true
            MX.paint = DW.Paint(MX.PainterOf("gamewindow"), "gamewindow")
            MX.making = false
            changed = MX.paint == nil
        end
    end
    if changed then redressGames() end
    return MX.hook ~= nil and MX.paint ~= nil
end

local BACK = { "main", "top", "right", "bottom" }

-- The background of body b round hole (Daylight UI's own layout of it, Style.lua 2277-2299): one
-- piece left of the hole's region, from top px below its top to its bottom; strips above, below
-- and right of it, the right and bottom ones only where the window reaches past the region. The
-- inner shadow's area ends at the region's left. No hole: the pieces hidden, the area the body's.
MX.Back = function(b, hole, v)
    local p = b.back
    if not hole then
        if p then
            for _, k in ipairs(BACK) do p[k]:Hide() end
        end
        if b.holeAt ~= nil then
            b.area:ClearAllPoints()
            b.area:SetAllPoints(b)
            b.holeAt, b.holeTop = nil, nil
        end
        return
    end
    if not p then
        p = {}
        for _, k in ipairs(BACK) do p[k] = Render.Solid(b.host, "BACKGROUND", Render.GROUND.well) end
        b.back = p
    end
    local r, top = hole.region, hole.top
    if b.holeAt ~= r or b.holeTop ~= top then
        for _, k in ipairs(BACK) do p[k]:ClearAllPoints() end
        p.main:SetPoint("LEFT", b, "LEFT", 0, 0)
        p.main:SetPoint("TOPRIGHT", r, "TOPLEFT", 0, -top)
        p.main:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", 0, 0)
        p.top:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
        p.top:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
        p.top:SetPoint("BOTTOM", r, "TOP", 0, -top)
        p.bottom:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
        p.bottom:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
        p.bottom:SetPoint("TOP", r, "BOTTOM", 0, 0)
        p.right:SetPoint("TOPLEFT", r, "TOPRIGHT", 0, -top)
        p.right:SetPoint("BOTTOMLEFT", r, "BOTTOMRIGHT", 0, 0)
        p.right:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        b.area:ClearAllPoints()
        b.area:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
        b.area:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
        b.area:SetPoint("RIGHT", r, "LEFT", 0, 0)
        b.holeAt, b.holeTop = r, top
    end
    local drawn = v.alpha > 0
    for _, k in ipairs(BACK) do Render.Paint(p[k], v.color, v.alpha) end
    p.main:SetShown(drawn)
    p.top:SetShown(drawn)
    p.right:SetShown(drawn and hole.right > 0)
    p.bottom:SetShown(drawn and hole.bottom > 0)
end

end)()

-- == Giving back, and trying again ==

-- One pass over everything outstanding. Returns whether some is left, and whether it waits for
-- the fight's end.
local function work()
    local mark0 = noted
    local left, wait = giveBackOutstanding()
    local busy = next(stopping) ~= nil

    -- The paint stops once Daylight UI's pieces went back, so its repaint takes its colors of now.
    -- Daylight UI repaints its windows after a fight (Core.lua RepaintStyle), and so does this.

    for h, kind in pairs(stopping) do
        if not live(h) then
            stopping[h] = nil
        elseif fighting() then
            left, wait = true, true
        elseif (kind == true and release(h)) or (kind ~= true and stopPaint(h)) then
            stopping[h] = nil
        else
            left = true
        end
    end
    if next(stopping) == nil and unwritten() > 0 then
        if fighting() then
            left, wait = true, true
        elseif not askable then
            left = true
        else
            busy = true
            repaintAsk()
            if next(stopping) ~= nil or unwritten() > 0 then left = true end
        end
    end

    -- A second pass only when the paint's stop ran, or a note, a hook or on changed since the first.

    if busy or noted ~= mark0 then
        local l2, w2 = giveBackOutstanding()
        left, wait = left or l2, wait or w2
    end
    for name, h in pairs(leaving) do
        if live(h) then try(unhook, h) end
        if live(h) then left = true else leaving[name] = nil end
    end
    if on and hooksMade and next(remake) ~= nil then
        local names = {}
        for name in pairs(remake) do
            if leaving[name] == nil then
                remake[name] = nil
                names[name] = true
            end
        end
        if next(names) ~= nil then
            makeHooks(names)
            redress()
        end
    end
    if on then
        if fighting() then
            if filling or dirty or next(waiting) ~= nil then left, wait = true, true end
        else
            for f in pairs(waiting) do
                if partsOf[f] then again(dress, f, partsOf[f]) else waiting[f] = nil end
            end
            if dirty then
                dirty = false
                for f, parts in pairs(partsOf) do
                    if not waiting[f] then again(dress, f, parts) end
                end
                if hooksMade then redress() end
                QX.Redress()
                LX.Redress()
                if LX.Rest then LX.Rest() end
            end
            if not MX.Sync() then left = true end
            if not populate() or dirty or next(waiting) ~= nil then left = true end
        end
    end
    return left, wait
end

local tries, retrying = 0, false

-- Gives back what is outstanding now; what refuses is tried again every Windows.RETRY seconds,
-- Windows.TRIES times. Work that waits for a fight's end is taken up when it ends. A fit check
-- lost since gives everything back first.
settle = function()
    if on and not checked() then return stop() end
    if LX.Sheet then LX.Sheet.Sync() end
    QX.working = true
    local ran, left, wait = guard(work)
    QX.working = false
    left = left or not ran
    if not left then
        tries = 0
        return
    end
    if wait or retrying or tries >= Windows.TRIES or type(C_Timer) ~= "table" then return end
    retrying, tries = true, tries + 1
    C_Timer.After(Windows.RETRY, function()
        retrying = false
        askable = true
        settle()
    end)
end

-- How many pieces and handles wait to be given back or stopped, with what waits to be dressed
-- (the open page's first fill, a refused piece, a protected shell). Read only.
function Windows.Pending()
    local n = 0
    for _, t in pairs(undo) do
        for _, u in pairs(t) do
            if not running(u.route) then n = n + 1 end
        end
    end
    for _ in pairs(leaving) do n = n + 1 end
    for _ in pairs(stopping) do n = n + 1 end
    n = n + unwritten()
    if on then
        if filling then n = n + 1 end
        if dirty then n = n + 1 end
        for _ in pairs(waiting) do n = n + 1 end
    end
    return n
end

-- How many Daylight UI pieces PinnoUI records or watches the shown state of now. Read only.
function Windows.Watched()
    local r, h = 0, 0
    for _ in pairs(recs) do r = r + 1 end
    for _ in pairs(held) do h = h + 1 end
    return r, h
end

-- A fight's end, an equipment change: outstanding work is taken up again with a fresh count of
-- tries, after Daylight UI's own handlers. Events in one frame are taken up once.
do

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
local due = false

local function go()
    due = false
    tries, askable = 0, true
    if on then internals() else settle() end
end

events:SetScript("OnEvent", function()
    if due then return end
    if type(C_Timer) ~= "table" then return go() end
    due = true
    C_Timer.After(0, go)
end)

end

-- == The paint, on, off, repaint ==

-- Every host window's parts are kept, on or off, so a window built while the paint waits to stop
-- keeps its layout and is dressed when on again takes the paint up. One function paints every
-- kind (painterOf): a host is taken only from the kind Style.WindowKind names for it.
--
-- A window whose own switch is off is given back (undress), its header lines by Daylight UI's
-- repaint on the next pass. While that repaint runs (asking), the Character window's internals
-- wait for the next frame, so the repaint never starts another.
paint = function(f, parts, info, kind)
    if type(parts) ~= "table" then return end
    kind = kind or "window"
    local name = DW.Name(f, info)
    local id = name ~= nil and Style.WINDOW.hosts[name] or nil
    if id and Style.WindowKind(id) ~= kind then id = nil end
    if id then
        partsOf[f], idOf[f], MX.kind[f] = parts, id, kind
    end
    if not on then
        if next(undo) or next(stopping) or next(leaving) then queue() end
        return
    end
    if not checked() then return queue() end
    if not (id and values.body) then return end
    local was = dressed[f]
    again(dress, f, parts)
    if was and not dressed[f] then queue() end
    if id == "npc" then again(QX.Painted) end
    if LX.ids[id] then again(LX.Painted, id) end
    if name == "DaylightUICharacter" then

        -- Daylight UI's window repaint paints the tabs through Colors.Tab, which the tab hook
        -- dresses before the later painters run, so the tab role is left as they leave it.

        for role in pairs(CALLBACKS) do
            if role ~= "tab" then redo[role] = true end
        end
        if asking then queue() else internals() end
    end
end

stop = function()
    on = false
    noted = noted + 1
    wipe(remake)
    wipe(redo)
    dropHooks()
    QX.Stop()
    LX.Stop()
    for route in pairs(LX.routes) do LX.EndRoute(route) end
    dirty = false
    wipe(waiting)
    wipe(dressed)
    for _, b in pairs(bodies) do away(b) end
    if handle then
        stopping[handle] = true
        handle = nil
    end
    MX.Sync()
    settle()
end

local function start()
    if not checked() then return settle() end
    resolve()
    gen = gen + 1
    on = true
    MX.Signals()

    -- A paint that never stopped is taken up again (never a second), and the windows it saw
    -- dressed now.

    QX.Dirty()
    LX.Dirty()
    for h, kind in pairs(stopping) do
        if kind == true and live(h) then
            stopping[h] = nil
            handle = h
            break
        end
    end
    if handle then
        MX.Sync()
        local char = false
        for f, parts in pairs(partsOf) do
            again(dress, f, parts)
            char = char or idOf[f] == "character"
        end
        if char then return internals() end
        LX.Sync()
        QX.Internals()
        return settle()
    end
    handle = DW.Paint(painterOf("window"), "window")
    if not handle then
        on = false
        noted = noted + 1
    end
    MX.Sync()
    LX.Sync()
    QX.Internals()
    settle()
end

do

-- What a windows setting reaches: a window's switch ({ id }), or the layers it changes ({ layers }, a set:
-- Style.WindowReach) with the hook roles (CALLBACKS) of the Character window's that draw them (roles):
-- only those roles' pieces are dressed again, so a later painter's other pieces stay as it left them.
-- Anything else reaches every window.
local BODY = { body = true, border = true, shadow = true, header = true, strip = true, stroke = true }
local LINES = { topLine = "topLine", rule = "rule" }
local ROLES = { tab = { "tab", "draw" }, section = { "line", "page" }, track = { "bar", "pet" },
    fill = { "bar", "pet" }, rarity = { "slot" }, emptySlot = { "slot" }, buttonEdge = { "slot" }, footer = { "page" }, side = { "page", "stats" },
    strip = { "page", "stats" }, stripHead = { "stats" }, stroke = { "page", "stats", "line" }, stage = { "page" }, controlText = { "stats", "slot" },
    quietText = { "slot" } }
local reach

-- Built as the file loads, so no setting's first change pays for it.
local function build()
    reach = {}
    for _, w in ipairs(Style.WINDOW.windows) do reach[Style.WindowSwitch(w[1])] = { id = w[1] } end
    reach.dataBarBorder = { none = true }           -- Shells.lua's alone
    for key in pairs(Style.WindowDefaults()) do
        local layers = Style.WindowReach(key)
        if layers then
            local r = { layers = layers }
            for layer in pairs(layers) do
                r.body = r.body or BODY[layer]
                for _, role in ipairs(ROLES[layer] or {}) do
                    r.roles = r.roles or {}
                    r.roles[role] = true
                end
            end
            reach[key] = r
        end
    end
end
build()

-- Layers painted again on every dressed window: the body's on its body (a closed window's as it shows), a
-- header line on that line, and the rest by the hooks that draw them.
local function repaintLayers(r)
    for f, parts in pairs(partsOf) do
        if dressed[f] and hostOn(f) then
            if r.body then
                local b = bodies[f]
                if closed(f) then
                    stale[f] = true
                elseif b and b:IsShown() then
                    again(paintBody, f, b)
                else
                    again(dressBody, f, parts)
                end
            end
            for layer, part in pairs(LINES) do
                if r.layers[layer] or (layer == "topLine" and r.layers.border) then again(headerLine, f, parts[part], part, valuesFor(f)[layer]) end
            end
        end
    end
    LX.Redress(r.layers)
    QX.Layers(r.layers)
    if not r.roles then return settle() end
    for role in pairs(r.roles) do redo[role] = true end
    internals()
end

-- The pieces a windows setting reaches painted again, by PinnoUI alone: nothing of Daylight
-- UI's is refilled or repainted for it, and a window or layer the setting does not reach is left
-- as it is, with what a later painter wrote on it. path: the setting's path; nil repaints every
-- dressed piece.
function Windows.Repaint(path)
    if not on then return settle() end
    if not checked() then return stop() end
    local key = type(path) == "string" and path:match("^windows%.(.+)$")
    local r = key and reach[key]
    if r and r.none then return settle() end
    if r and r.layers then
        Style.WindowValues(get, playerClass(), r.layers, values)
        return repaintLayers(r)
    end
    resolve()
    if r and r.id and QX.ids[r.id] then
        QX.Dirty()
        QX.Internals()
        return settle()
    end
    if r and r.id then
        if Style.WindowKind(r.id) ~= "window" then MX.Sync() end
        for f, parts in pairs(partsOf) do
            if idOf[f] == r.id then again(dress, f, parts) end
        end
        if r.id == "character" then return internals() end
        if LX.ids[r.id] then
            LX.Dirty()
            LX.Sync()
        end
        if r.id == "npc" then
            QX.Dirty()
            QX.Internals()
        end
        return settle()
    end
    gen = gen + 1
    QX.Dirty()
    LX.Dirty()
    MX.Sync()
    for f, parts in pairs(partsOf) do again(dress, f, parts) end
    internals()
end

end

ns.Links.Section("windows", "ground", { "bodyColor", "bodyAlpha" })
ns.Links.Section("windows", "border", { "borderSource", "borderColor", "borderAlpha", "borderSize",
    "keylineColor", "keylineAlpha", "keylineSize" })
ns.Links.Section("windows", "shadow", { "dropColor", "dropAlpha" })
ns.Links.Section("windows", "text", { "controlTextColor", "controlTextAlpha" })

-- The windows settings' schema, stored as windows.schema. 2: each window has its own switch. 3:
-- the quest surfaces' switches. 4: the world map's switch. 5: one shared look (D18). 6: the settings Global
-- appearance has are PinnoUI's to default (Links.Settle). 7: the control text's color too. 8: a new player's
-- windows a test version turned off are on again (rouse). Daylight UI saves only
-- what differs from the defaults (DB.lua 1191-1204), and the mark has no default, so it stays saved.
Windows.SCHEMA = 8

do

local secret = Windows.Secret

local whole = ns.Links.Whole

-- Brings the settings of a table saved before schema 5 to the one shared look. What the Shared parts tab saved
-- (kitHoverAlpha) goes to the shared layer it feeds (hoverAlpha), the selected row's edge size to washSize, and
-- then the size of a layer that shares another's now (ruleSize, kitTileEdgeSize) to that one (sectionSize,
-- buttonEdgeSize), General's first. A key that holds a value of the player's keeps it. Then every key with no
-- setting now is removed: a look of one kind of window alone (D18). A secret is dropped unread.
LX.OneLook = function(w)
    local defaults, gone = ns.DEFAULTS.windows, {}
    for k in pairs(w) do
        if k ~= "enabled" and k ~= "schema" and defaults[k] == nil then gone[#gone + 1] = k end
    end
    local function hand(k, new)
        local default = defaults[new]
        local v, now = rawget(w, k), rawget(w, new)
        if v == nil or default == nil then return end
        v = whole(v, default)
        if v == nil or secret(now) then return end
        if now ~= nil then
            now = whole(now, default)
            if now == nil or not ns.Layout.Alike(now, default) then return end
        end
        rawset(w, new, v)
    end
    for _, k in ipairs(gone) do
        local kit = type(k) == "string" and k:match("^kit(%u.*)$")
        if kit then hand(k, kit:sub(1, 1):lower() .. kit:sub(2)) end
    end
    hand("edgeSize", "washSize")
    for _, from in ipairs({ "", "kit" }) do
        for _, l in ipairs(Style.WINDOW.layers) do
            if l.sizeOf then
                local key = from == "" and l[1] or from .. l[1]:sub(1, 1):upper() .. l[1]:sub(2)
                hand(key .. "Size", l.sizeOf .. "Size")
            end
        end
    end
    for _, k in ipairs(gone) do rawset(w, k, nil) end
end

-- Test versions 2 and 3 stored every switch from schema 2 on as off for a new player. Exactly those off, and no
-- other, are turned on again.
local function rouse(w)
    for _, win in ipairs(Style.WINDOW.windows) do
        local off = rawget(w, Style.WindowSwitch(win[1]))
        if secret(off) or (off == false) ~= (Style.WindowSince(win[1]) > 1) then return end
    end
    for _, win in ipairs(Style.WINDOW.windows) do rawset(w, Style.WindowSwitch(win[1]), true) end
end

-- Marks one profile's windows table w. A table saved by an older schema, with the windows on,
-- keeps the windows it had: every switch a later schema brought (Style.WindowSince) is stored
-- off, so nothing changes on the player by itself (D13). A table with no mark was saved before
-- the per-window switches (schema 1: the Character window alone), or is a new player's (new), whose windows
-- are on by default. Off or fresh, it takes the shipped switches. Reads w as it was saved, so it runs before
-- any write can reach it.
local function markSchema(w, new)
    local v = rawget(w, "schema")
    local had = 1
    if type(v) == "number" and not secret(v) then had = v end
    if had >= Windows.SCHEMA then return ns.Links.Settle("windows", w) end
    local was = rawget(w, "enabled")
    if not (new and v == nil) and not secret(was) and was == true then
        for _, win in ipairs(Style.WINDOW.windows) do
            if Style.WindowSince(win[1]) > had then rawset(w, Style.WindowSwitch(win[1]), false) end
        end
    end
    if had < 5 then LX.OneLook(w) end
    ns.Links.Settle("windows", w, had < 7, had == 6 and { controlTextColor = true } or nil)
    if new and had == 7 then rouse(w) end
    rawset(w, "schema", Windows.SCHEMA)
end

-- t[key] as a table: a missing value, or one of the wrong kind (which Daylight UI would drop and
-- fill as a fresh table after the upgrades), becomes a new empty table. A secret is left alone.
local function tableOf(t, key)
    local v = rawget(t, key)
    if secret(v) then return nil end
    if type(v) ~= "table" then
        v = {}
        rawset(t, key, v)
    end
    return v
end

-- A profile Daylight UI builds (an import, a copy, a ready-made one), as it came and before the
-- module is pointed at it (Daylight.OnProfileBuilt). A profile with no PinnoUI settings, or with
-- a windows value that is not a table, is a fresh one.
function Windows.Upgrade(p)
    if type(p) ~= "table" or secret(p) then return end
    local mods = tableOf(p, "modules")
    local mod = mods and tableOf(mods, "PinnoUI")
    local w = mod and tableOf(mod, "windows")
    if w then markSchema(w, ns.Former.New(mod)) end
end

-- Registered only on a checked Daylight UI version (D13). Elsewhere, and when the registration
-- fails, the profile in use is marked at each Apply and before each write of the Windows page
-- (Windows.Migrate), from its settings as they were before that write. Read only.
Windows.Upgrading = checked() and Daylight.OnProfileBuilt(Windows.Upgrade) or false

-- The profile in use, as it loaded or was replaced. Runs at each Apply and before the Windows
-- page writes a setting, so it reads the settings before any change of the player's.
function Windows.Migrate()
    local db = ns.mod and ns.mod.db
    if type(db) ~= "table" or secret(db) then return end
    local w = rawget(db, "windows")
    if type(w) ~= "table" or secret(w) then return end
    markSchema(w, ns.Former.New(db))
end

end

local function apply(path)
    Windows.Migrate()
    tries, askable = 0, true
    if not ns.ModuleOn("windows") then
        if on then return stop() end
        return settle()
    end
    if on then return Windows.Repaint(path) end
    start()
end

-- Takes the windows, gives them back, or paints again after the setting at path changed (nil:
-- every setting).
function Windows.Apply(path)
    apply(path)
    if ns.WindowMap then ns.WindowMap.Sync() end
end
