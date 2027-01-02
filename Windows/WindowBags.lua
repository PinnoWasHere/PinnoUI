-- The Bags, Bank and bank-and-alts windows on the shared window look (docs/tasks/p3-parts-bags.yaml),
-- in the Shelf, grid and list views, each window behind its own switch. Their shells and header lines
-- are Windows.lua's window paint; this file joins their parts to WindowLists.lua's routes (K.Add) and
-- dresses them with the shared builders. A slot's housing and edge are the one part made here.
--
-- Each window has its own routes, named by its id:
--   <id>Layout  after each layout: category rules, section lines, list rows, tabs, filters, search, tool
--               icons, buttons. <id>Rule (a rule colored) and <id>Open (an opening) help it
--   <id>Slot    the public "bagslot" paint, after each fill of a slot. <id>Ring (its ring colored) helps it
--   <id>Bar     the capacity bar
--   <id>Strip   the bags over the window (bags and bank)
--
-- A slot is a secure button. PenUltimate UI's textures on it are its own, under its icon. They are made and
-- placed out of combat only, and nothing else of PenUltimate UI's ever touches the slot: no script, attribute,
-- parent, level or point. In a fight a slot takes colors and shown states on PenUltimate UI's own textures,
-- and nothing of Daylight UI's under the slot is touched at any depth (K.onSlot): a list row's hover wash
-- goes back as the fight starts, filled with the hover layer's color, so the row shows Daylight UI's own
-- hover in it. It is taken again, its fill as Daylight UI made it, as the fight ends.
-- Everything else is owed (K.Owe) and done as the fight ends. A closed window is dressed ahead, a page a
-- frame, and at the latest as a fight starts, so one first opened in a fight wears the look.
--
-- Daylight UI keeps every item's art, count, text and mark, the cooldowns, the search dimming, the
-- lock, the group names and colors, and every click, drag and sort.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local K = ns.Windows.Kit
local Bags, Shell = Daylight.Windows.Bags, Daylight.Windows.Quests.Shell
local readable = Geometry.Readable
local values = K.values
local WEAK = { __mode = "k" }

local EDGES = { "top", "bottom", "left", "right" }

local entering = false                              -- a fight is starting: its lockdown is not on yet
local fought = false                                -- it started, its lockdown on or not, and has not ended

local function locked()
    if entering then return false end
    return fought or type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

local function share(v) return readable(v) and math.max(0, math.min(1, v)) or 0 end

local function blend(out, a, b, t)
    for i = 1, 3 do out[i] = a[i] + (b[i] - a[i]) * t end
    return out
end

-- == Slots (Study 047 on Study 033's flat graphite) ==
--
-- Daylight UI's shell round a slot (Items.Frame: the ring, its black backing and the empty slot's well)
-- is hidden under a flat housing the slot's size and an edge inside its rim. The edge takes the color
-- Daylight UI's ring has: the item's quality, a profession bag's or the Hearthstone's own color, or
-- new loot's flash. An empty slot takes the edge layer's own color. The hovered slot, and the slots of
-- a bag hovered in the strip, light in the highlight layer's color.

local slots = setmetatable({}, WEAK)                -- slot button -> its record
local byPieces = setmetatable({}, WEAK)             -- Daylight UI's pieces of a slot -> the same record
local looks = {}                                    -- route -> its look, counted: a slot of an older one is dressed again
local empty                                         -- Daylight UI's ring color of an empty slot

-- The edge's color, written only when it changed: a hover's ease asks at each of its steps.
local function tintSlot(rec, color, v)
    local p = rec.p
    v = v or values
    local c = color or p.color
    if c == nil or c == empty then c = v.rarity.color end
    local t = (p.lit and 1 or share(p.hoverT)) * K.Shown(v.lit)
    if t > 0 then c = blend(rec.mix, c, v.lit.color, t) end
    local line, a = rec.line, K.Shown(v.rarity)
    if line[1] == c[1] and line[2] == c[2] and line[3] == c[3] and line.alpha == a then return end
    if a > 0 then
        for i = 1, #EDGES do Render.Paint(rec.edges[EDGES[i]], c, a) end
    end
    line[1], line[2], line[3], line.alpha = c[1], c[2], c[3], a
end

local function paintSlot(rec, v)
    v = v or values
    K.OwnPaint(rec.well, rec.drawn and v.emptySlot or v.slotWell)
    tintSlot(rec, nil, v)
    for i = 1, #EDGES do
        local t = rec.edges[EDGES[i]]
        if rec.line.alpha > 0 then K.ShowOwn(t) else t:Hide() end
    end
end

-- PenUltimate UI's housing and edge on slot b, unpainted. p: Daylight UI's pieces of it.
local function newSlot(b, p)
    local rec = { p = p, line = {}, mix = {}, well = Render.Solid(b, "BACKGROUND", 0), edges = K.Strips(b, "BORDER", 1) }
    rec.well:SetAllPoints(b)
    return rec
end

local function laySlot(rec, b, v)
    local px = v.rarity.size or 0
    if px > 0 then K.LayStrips(rec.edges, b, Geometry.Px(b, px)) end
end

-- The builders the Settings Preview draws its own pieces with (WorkspaceWindowPreview.lua).
K.MakeSlot, K.LaySlot, K.PaintSlot = newSlot, laySlot, paintSlot

local function makeSlot(b, p, shell, route)
    local rec = newSlot(b, p)
    rec.shell, rec.route, rec.drawn = shell, route, K.Page.Drawn(b)
    K.own[rec.well] = route
    K.onSlot[shell], K.onSlot[rec.well] = locked, locked
    for _, k in ipairs(EDGES) do K.own[rec.edges[k]], K.onSlot[rec.edges[k]] = route, locked end
    slots[b], byPieces[p] = rec, rec
    return rec
end

-- p: the table that holds the slot's color, lit and hoverT.
local function dressSlot(b, p, route)
    local rec = slots[b]
    if locked() then
        if not (rec and K.held[rec.shell]) then return K.Owe() end
        if rec.look ~= looks[route] then K.Owe() end
        return paintSlot(rec)
    end
    local shell = p and Shell(b)
    if not shell then return end
    rec = rec or makeSlot(b, p, shell, route)
    if not K.Hide(shell, route) then
        rec.well:Hide()
        for _, k in ipairs(EDGES) do rec.edges[k]:Hide() end
        return
    end
    laySlot(rec, b, values)
    rec.look = looks[route]
    paintSlot(rec)
end

local function dressSlots(n, f, route)
    for _, b in ipairs(Bags.Buttons(f)) do dressSlot(b, Bags.Pieces(n, b), route) end
end

-- == The window's parts ==

local fresh = false                                 -- only the pieces not dressed yet

local function wants(piece) return type(piece) == "table" and not (fresh and K.held[piece]) end

-- Daylight UI's section lines are pooled and hidden one by one in another view, so PenUltimate UI's follow.
local function syncLines(f)
    for _, l in ipairs(f.lines or {}) do
        local t, h = ns.Windows.Overlay(l), K.held[l]
        if t and h then
            if not h.want then t:Hide() elseif not t:IsShown() then K.OwnPaint(t, K.Page.Drawn(f) and values.inkRule or values.section) end
        end
    end
end

-- A list row's hover wash, a piece of the slot: PenUltimate UI's stands over it out of combat only.
local washes = setmetatable({}, WEAK)               -- a row's wash -> its route
local rowed = setmetatable({}, WEAK)                -- every slot button with a list row, in use or not

-- Only the button is noted, in a fight too: nothing on it is asked.
Bags.FollowRows(function(b)
    rowed[b] = true
    if b.dluiRow then K.slotWash[b.dluiRow.hi] = true end
end)

local function dressWash(hi, route)
    K.onSlot[hi], washes[hi] = locked, route
    K.Hover(hi, route)
    local s = ns.Windows.StandIn(hi)
    if s then K.onSlot[s] = locked end
end

-- Daylight UI eases a row's wash to its whole opacity and gives it no color (Layout.lua 983-985, Parts.lua
-- 193-208), and that ease writes over a vertex alpha. So the layer's color and opacity are its fill in a
-- fight. A row made in one keeps Daylight UI's white fill until its end.
local function fileBack(hi, file) hi:SetTexture(file) end

local function fillWash(hi, route)
    local v, file = values.hover, hi:GetTexture()
    if file == nil and not K.Marked(hi, "fill") then return end
    K.Mark(hi, "fill", route, fileBack, file)
    Render.ColorFill(hi, v.color, K.Shown(v))
end

-- A category's line in its group's own color, a folded one's in the layer's.
local function tintRule(n, h, folded)
    local t, v = ns.Windows.Overlay(h.rule), values.groupRule
    local a = K.Shown(v)
    if not t or a <= 0 or folded then return end
    Render.Paint(t, Bags.GroupColor(n, h.key) or Style.Accent(), a)
end

local function dressRule(n, h, route, folded)
    if K.Page.Drawn(h) then
        K.Overlay(h.rule, "inkRule", K.TopRule, route)
        return K.Page.Shelf(h, route)
    end
    K.Overlay(h.rule, "groupRule", K.TopRule, route)
    tintRule(n, h, folded)
end

-- A tool icon stays bare, as 047 draws it. Daylight UI eases its color toward its accent (b.over, 0
-- to 1; whole while b.lit); PenUltimate UI writes the same share of the highlight layer after it.
local icons = setmetatable({}, WEAK)                -- tool button -> { route, color as Daylight UI last wrote it }
local writing = false

local function iconBack(icon, rec) Render.Paint(icon, rec, rec[4]) end

local function paintIcon(b, rec)
    local v, rest = values.lit, Bags.Label()
    local t = b.off and 0 or b.lit and 1 or share(b.over)
    if t <= 0 or not rest then return iconBack(b.icon, rec) end
    K.Mark(b.icon, "ink", rec.route, iconBack, rec)
    Render.Paint(b.icon, blend(rec.mix, rest, v.color, t * v.alpha), 1)
end

local function inkIcon(b, rec)
    writing = true
    local ok = K.Try(paintIcon, b, rec)
    writing = false
    if not ok then K.Owe() end
end

local function dressIcon(b, route)
    if type(b) ~= "table" or type(b.icon) ~= "table" then return end
    local rec = icons[b]
    if not rec then
        rec = { b.icon:GetVertexColor() }
        rec.mix = {}
        icons[b] = rec
    elseif fresh then
        return
    end
    rec.route = route
    if not rec.watched then
        rec.watched = K.HookOnce(b.icon, "SetVertexColor", function(_, r, g, bl, a)
            if writing then return end
            rec[1], rec[2], rec[3], rec[4] = r, g, bl, a or 1
            if K.Quiet() or not K.Running(rec.route) then return end
            if not K.Checked() then return K.Queue() end
            inkIcon(b, rec)
        end)
    end
    inkIcon(b, rec)
end

local BUTTONS = { "sellJunk", "dropShards", "move", "moveSell", "buyTab", "deposit", "withdraw" }
local TABS = { bank = "bankTabs", viewer = "viewTabs" }

local function dressLayout(id, route, n, only)
    if locked() then return K.Owe() end
    local f = Bags.Frame(n, id)
    local function on(group) return not only or only == group end
    if on("section") then
        local line = K.Page.Drawn(f) and "inkRule" or "section"
        for _, l in ipairs(f.lines or {}) do
            if wants(l) then K.Overlay(l, line, K.TopRule, route) end
        end
        syncLines(f)
        local head = f.listHead
        if head and wants(head.rule) then K.Overlay(head.rule, line, K.TopRule, route) end
    end
    if on("rule") then
        for _, h in ipairs(f.headings or {}) do
            if wants(h.rule) then dressRule(n, h, route, h.folded) end
        end
    end
    if on("hover") and Daylight.Fit.Ok("slots") then
        for b in pairs(rowed) do
            local row = b.dluiRow
            if row and wants(row.hi) and ns.Windows.Scope(b) == id then dressWash(row.hi, route) end
        end
    end
    if on("lit") then
        for _, b in ipairs(f.tools or {}) do dressIcon(b, route) end
        dressIcon(f.bankButton, route)
    end
    if fresh then return end
    if on("tab") then
        if f.chips then K.Tabs(f.chips, route) end
        if TABS[id] and f[TABS[id]] then K.Tabs(f[TABS[id]], route, true) end
    end
    if on("search") then K.Search(f.search, route) end
    if on("button") then
        for _, k in ipairs(BUTTONS) do
            local b = rawget(f, k)
            if type(b) == "table" and (not only or K.Visible(b)) then K.Button(b, route) end
        end
    end
end

local SLOT = { slot = true, rarity = true, lit = true }

local function dressStrip(id, route, n, only)
    if locked() then return K.Owe() end
    local strip = Bags.Strip(n, id)
    if not strip then return end
    if not only or only == "pane" then
        local s, b = Shell(strip), K.bodies[strip]
        if s and K.Hide(s, route) then
            K.idOf[strip] = id
            b = K.Body(strip)
            b.shell = s
            K.own[b] = route
            K.PaintBody(strip, b)
        elseif b then
            b:Hide()
        end
    end
    if only and not SLOT[only] then return end
    looks[route] = (looks[route] or 0) + 1
    for _, b in ipairs(strip.slots) do dressSlot(b, b, route) end
end

local roles = setmetatable({}, WEAK)                -- window -> the capacity bar's role at its last coloring

local function dressBar(id, route, n, only)
    if only and only ~= "bar" then return end
    local f = Bags.Frame(n, id)
    local b = f.freeBar
    if type(b) ~= "table" then return end
    if locked() and not K.held[b.track] then return K.Owe() end
    local role = roles[f] or Bags.Role(n, f)
    local warns = role == "BAD" or role == "WARN"
    K.Progress(b, route, role and (warns and "rep" or "pair"), Bags.PaintFree, role, true)
end

-- == Dressed ahead of a fight ==

local asks = 0
local AHEAD_AFTER = 0.5                             -- seconds a look rests before closed windows take it

local function step()
    if not locked() and K.Ahead() then C_Timer.After(0, step) end
end

local function ahead()
    if type(C_Timer) ~= "table" then return end
    asks = asks + 1
    local mine = asks
    C_Timer.After(AHEAD_AFTER, function()
        if mine == asks then step() end
    end)
end

local fights = CreateFrame("Frame")
fights:RegisterEvent("PLAYER_REGEN_DISABLED")
fights:RegisterEvent("PLAYER_REGEN_ENABLED")
fights:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        fought = false
        for hi, route in pairs(washes) do
            K.GiveBack(hi, "fill")
            if K.Running(route) then K.Again(dressWash, hi, route) end
        end
        return
    end
    entering = true
    while K.Ahead() do end
    for hi, route in pairs(washes) do
        if K.Running(route) then K.Try(fillWash, hi, route) end
        K.Try(K.Unlight, hi)
    end
    entering, fought = false, true
end)

-- == Joining the routes ==

local function join(id)
    local layout, slot, bar, strip = id .. "Layout", id .. "Slot", id .. "Bar", id .. "Strip"
    local rule, open, ring = id .. "Rule", id .. "Open", id .. "Ring"
    local function own(f) return ns.Windows.Scope(f) == id end

    -- A slot not seen before is not read in a fight, not even for its window.

    local function mineOf(route)
        return function(b)
            local rec = slots[b]
            if rec then return rec.route == route end
            if not locked() then return own(b) end
            K.Owe()
            return false
        end
    end
    local scales = setmetatable({}, WEAK)           -- window -> its scale as its slots were last measured

    local w = { head = TABS[id] and layout, hovers = { layout }, ahead = ahead,
        routes = { slot, ring, layout, rule, open, bar },
        helps = { [ring] = slot, [rule] = layout, [open] = layout },
        paints = { [slot] = "bagslot" },
        page = {},
        mine = {
            [slot] = mineOf(slot),
            [layout] = own, [open] = own, [bar] = own, [rule] = own,
            [ring] = function(p)
                local rec = byPieces[p]
                return rec ~= nil and rec.route == slot
            end,
        },
        dress = {
            [layout] = function(n, only) dressLayout(id, layout, n, only) end,
            [bar] = function(n, only) dressBar(id, bar, n, only) end,
            [slot] = function(n, only)
                if only and not SLOT[only] then return end
                empty = Bags.Empty(n)
                looks[slot] = (looks[slot] or 0) + 1
                local f = Bags.Frame(n, id)
                if not locked() then scales[f] = f:GetEffectiveScale() end
                dressSlots(n, f, slot)
            end },
    }
    w.heard = {

        -- A fill keeps the slot's color through the ring's hook, so only a slot that is new or wears an
        -- older look is dressed.

        [slot] = function(n, b)
            local rec = slots[b]
            if rec and rec.look == looks[slot] and K.held[rec.shell] and K.hooks[ring] then return end
            dressSlot(b, Bags.Pieces(n, b), slot)
        end,
        [ring] = function(_, p, color)
            local rec = byPieces[p]
            if K.held[rec.shell] then tintSlot(rec, color) end
        end,

        -- Daylight UI lays a window of plain slots (the bank-and-alts window) out in a fight too.

        [layout] = function(n, f)
            if locked() then
                syncLines(f)
                return K.Owe()
            end
            local rescaled = scales[f] ~= nil and scales[f] ~= f:GetEffectiveScale()
            fresh = not rescaled
            local ok = K.Try(dressLayout, id, layout, n)
            fresh = false
            if not ok then K.Owe() end
            if rescaled then
                w.dress[slot](n)
                if w.dress[strip] then w.dress[strip](n) end
            end
        end,
        [rule] = function(n, r, color)
            local h = r:GetParent()
            if K.held[r] then
                if not locked() then return dressRule(n, h, layout, color == nil) end
                if K.Page.Drawn(h) then
                    local t = ns.Windows.Overlay(r)
                    if t then K.OwnPaint(t, values.inkRule) end
                    return K.Page.Shelf(h, layout)
                end
                local v = values.groupRule
                local t = ns.Windows.Overlay(r)
                if t then K.OwnPaint(t, v) end
                return tintRule(n, h, color == nil)
            end
            if locked() then return K.Owe() end
            dressRule(n, h, layout, color == nil)
        end,
        [open] = function() K.Flush(id, true) end,
        [bar] = function(n, f, _, total, role)
            if readable(total) and total > 0 then roles[f] = role end
            dressBar(id, bar, n)
        end,
    }
    if id ~= "viewer" then
        w.routes[#w.routes + 1] = strip
        w.dress[strip] = function(n, only) dressStrip(id, strip, n, only) end
        w.mine[strip] = mineOf(strip)
        w.heard[strip] = function(_, b) dressSlot(b, b, strip) end
    end
    for name in pairs(w.dress) do
        w.page[name] = function(n) return Bags.Frame(n, id) end
    end
    K.Add(id, w)
end

for _, id in ipairs({ "bags", "bank", "viewer" }) do join(id) end

-- A slot's record: PenUltimate UI's textures on it (well, edges) and the shell of Daylight UI's they stand
-- for, or nil. Read only.
function ns.Windows.BagSlot(b) return slots[b] end
