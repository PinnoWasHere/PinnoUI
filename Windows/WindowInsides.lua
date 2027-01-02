-- The insides of every window outside the 14 in the 14 windows' look (D19, D28; docs/tasks/windows-insides.yaml): section lines, picked rows,
-- row hover, item tiles and slots, rarity edges, progress bars, footers, the detail card and talent trees, in Daylight UI's windows, its
-- popups and its plugins'. It is on with every other box (Shells.lua), behind windows.otherOn. The 14 windows' own pages stay with Windows.lua,
-- WindowLists.lua, WindowBags.lua and WindowSocial.lua, each behind its window's switch.
--
-- No window is named here. The shared builders are followed for the session (Daylight.Insides.Follow), and a piece is known by the builder
-- that made it, so a window Daylight UI adds later is dressed and one with builders of its own is left alone. While the look is off a piece
-- is only noted. The painters and the way back are the 14 windows' own (Windows.Kit), on one route of their ledger.
--
-- Daylight UI keeps every word, icon, count and click, and every color that means something: an item's quality, a class, gold in and out, a
-- price, health.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Geometry = ns.Daylight, ns.Style, ns.Geometry
local DS, DW, DI = Daylight.Shells, Daylight.Windows, Daylight.Insides
local K, Shells = ns.Windows.Kit, ns.Shells

local Insides = {}
ns.WindowInsides = Insides

local WEAK = { __mode = "k" }
local ROUTE = "other"
local Fit = Daylight.Fit
local EDGES = { "top", "bottom", "left", "right" }

-- == What is left out ==
--
-- One row a reason, the first that matches. names: patterns for the global name of a frame the piece sits in. test(chain): anything else.

Insides.LEFT_OUT = {
    { id = "forbidden", why = "The client keeps it, or a frame it sits in, from addons.", test = function(chain) return Daylight.Controls.Forbidden(chain.top) end },
    { id = "window", why = "In one of the 14 windows. Their own files draw it, behind that window's switch.", test = function(chain) return Shells.Window(chain) ~= nil end },
    { id = "own", why = "PenUltimate UI's own frames, and the samples in its settings.", names = { "^PenUltimateUI" } },
    { id = "options", why = "Daylight UI's settings and setup keep its look.", names = { "^DaylightUIOptions$", "^DaylightUIInstaller$" } },
    { id = "banner", why = "The reputation banner's bar. Banners.lua draws it.", names = { "^DaylightUIRepBanner" } },
}

local function matches(row, chain)
    for _, p in ipairs(row.names or {}) do
        for _, name in ipairs(chain.names) do if name:find(p) then return true end end
    end
    return row.test ~= nil and row.test(chain)
end

-- One answer for all that sits on a frame: { chain, row, at }. A list's rows share theirs, and it is looked at again once a frame of the
-- game, for a frame can be moved to another window.
local answers = setmetatable({}, WEAK)

local OFF = { id = "changed", why = "Daylight UI changed what this piece is drawn from." }

-- The row that leaves record r out, or nil.
local function why(r)
    if r.part and not Fit.Ok(r.part) then return OFF end
    local a, now = answers[r.on], GetTime()
    if a and a.at == now then return a.row end
    if not (a and DS.SameChain(r.on, a.chain)) then
        a = { chain = DS.Chain(r.on) }
        answers[r.on] = a
        for _, row in ipairs(Insides.LEFT_OUT) do
            if matches(row, a.chain) then
                a.row = row
                break
            end
        end
    end
    a.at = now
    return a.row
end

-- == The pieces ==
--
-- Each painter takes a record: { kind, of = what Daylight UI made, at = the frame that shows it, on = the frame whose window counts } and
-- what Daylight UI last said of it.

local look = 0                                      -- counts the looks: a piece of an older one is drawn again

local function layRule(t, piece, v, tall)
    local px = Geometry.Px(piece:GetParent(), v.size or 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", piece, "TOPLEFT", 0, 0)
    if tall then
        t:SetPoint("BOTTOMLEFT", piece, "BOTTOMLEFT", 0, 0)
        t:SetWidth(px)
    else
        t:SetPoint("TOPRIGHT", piece, "TOPRIGHT", 0, 0)
        t:SetHeight(px)
    end
end

local PAINT = {}

-- A list's fill: its headings' lines, once a look, and its item tiles, which each fill gives other items.
function PAINT.stack(r)
    for _, p in ipairs(r.of.pieces) do
        if p.isSection then
            local inDrawn = K.Page.Drawn(p)
            if inDrawn then K.Page.Section(p, ROUTE) end           -- each fill writes its words again
            if r.lines[p] ~= look and type(p.line) == "table" then
                K.Overlay(p.line, inDrawn and "inkRule" or "section", K.BottomRule, ROUTE)
                r.lines[p] = look
            end
        elseif K.IsTile(p) then
            K.PickTile(p, ROUTE)
        end
    end
end

function PAINT.columns(r) K.Overlay(r.of.head.rule, "section", K.BottomRule, ROUTE) end

function PAINT.foot(r) K.Overlay(r.of.frame.line, "footer", K.TopRule, ROUTE) end

-- A divider. Daylight UI can show and hide it.
function PAINT.rule(r)
    local inDrawn = K.Page.Drawn(r.of)
    if inDrawn and r.tall then return K.Hide(r.of, ROUTE) end      -- the ground behind the page has its own
    K.Stand(r.of, ROUTE, K.Layer(inDrawn and "inkRule" or "section"))
    local t = ns.Windows.StandIn(r.of)
    if t then layRule(t, r.of, K.values[inDrawn and "inkRule" or "section"], r.tall) end
end

-- A bar in Daylight UI's accent takes the fill's pair. Any other color means something, and keeps its own at the fill's opacity.
function PAINT.bar(r)
    local kind = r.paint.how == "accent" and "pair" or not r.paint.secret and "rep" or nil
    K.Progress(r.of, ROUTE, kind, DI.PaintBar, r.paint, true)
end

function PAINT.pick(r)
    if K.IsTile(r.at) then K.PickTile(r.at, ROUTE) else K.Row(r.at, ROUTE, "tile", r.picked == true) end
end

function PAINT.icon(r) K.Ring(r.of, r.of.icon, r.color, ROUTE) end

function PAINT.slot(r) K.Slot(r.of, r.entry, ROUTE) end

function PAINT.card(r) K.Detail(r.of, ROUTE) end

function PAINT.tree(r)
    local box = r.of
    K.Overlay(box.glow, "section", K.TreeRule(r.head), ROUTE)
    for _, b in ipairs(box.tiles) do
        if b:IsShown() then K.Stand(b.well, ROUTE, K.Layer("slotWell")) end
    end
end

function PAINT.ground(r) K.Stand(r.of, ROUTE, K.Layer("side")) end

-- A reward's card is an item tile. Its icon's edge and its top line tell whether it is earned, so they stay.
function PAINT.reward(r)
    local b, v = r.of, K.values
    K.Stand(b.bg, ROUTE, K.Layer("tile"))
    if not r.edges then
        r.edges = K.Strips(b, "BACKGROUND", 1)
        for _, k in ipairs(EDGES) do K.own[r.edges[k]] = ROUTE end
    end
    local px = v.tileEdge.size or 0
    if px > 0 then K.LayStrips(r.edges, b, Geometry.Px(b, px)) end
    K.PaintStrips(r.edges, v.tileEdge, px > 0)
end

-- The layers of the look each kind draws (Style.WINDOW.layers).
local LAYERS = {
    stack = { "section", "tile", "tileEdge", "rarity", "hover", "wash" }, columns = { "section" }, foot = { "footer" }, rule = { "section" },
    bar = { "track", "fill" }, pick = { "wash" }, icon = { "rarity" }, slot = { "rarity" }, card = { "side", "section", "wash" },
    tree = { "section", "slotWell" }, ground = { "side" }, reward = { "tile", "tileEdge" },
}

local known = setmetatable({}, WEAK)                -- what Daylight UI made -> its record
local washes = setmetatable({}, WEAK)               -- a row's hover wash -> its record

local started = false                               -- the look was taken and not given back

local function on() return started and K.On() and K.Running(ROUTE) end

-- Read only: the row that leaves a piece out, or nil, and whether the look is on.
function Insides.Why(of) return known[of] and why(known[of]) end
function Insides.On() return on() end

-- once: drawn a look ago or since, it needs nothing.
local function bring(r, once)
    if once and r.look == look or why(r) then return end
    r.look = look
    Fit.Guard(r.part or "insides")(K.Again, PAINT[r.kind], r)
end

-- == The next frames ==
--
-- Nothing tells when a hidden piece shows, so the hidden ones are drawn once a change of the look has rested for REST seconds, EACH a frame.
-- A held slider asks at each step, and only what shows is drawn for it.

Insides.EACH, Insides.REST = 20, 0.3

local queue, asks = {}, 0                           -- asks counts the changes: only the last one's wait goes on

local function settle(mine)
    if mine ~= asks then return end
    if not on() then
        queue = {}
        return
    end
    if not K.Checked() then return K.Queue() end
    local n = 0
    for r in pairs(queue) do
        queue[r] = nil
        bring(r)
        n = n + 1
        if n == Insides.EACH then break end
    end
    K.Settle()
    if next(queue) then C_Timer.After(0, function() settle(mine) end) end
end

local function rest()
    asks = asks + 1
    local mine = asks
    C_Timer.After(Insides.REST, function() settle(mine) end)
end

-- == What Daylight UI tells ==

local function record(kind, of, at, home)
    local r = known[of]
    if not r then
        r = { kind = kind, part = Fit.Within("insides"), of = of, at = at, on = home or at, lines = kind == "stack" and setmetatable({}, WEAK) or nil }
        known[of] = r
    end
    return r
end

local function heard(r, once)
    if not on() then return end
    if not K.Checked() then return K.Queue() end
    bring(r, once)
    K.Settle()
end

local hears = {

    -- Daylight UI's painter runs for PenUltimate UI. While off there is no such call to tell.
    quiet = function() return started and K.Quiet() end,
    filled = function(stack) heard(record("stack", stack, stack.page)) end,
    columns = function(t) heard(record("columns", t, t.page), true) end,
    foot = function(foot) heard(record("foot", foot, foot.frame), true) end,
    rule = function(t, parent, tall)
        local r = record("rule", t, parent)
        r.tall = tall
        heard(r)
    end,
    bar = function(bar, paint)
        local r = record("bar", bar, bar, bar:GetParent())
        r.paint = paint
        heard(r)
    end,

    -- A row gives its wash back as its pick goes, for its frame goes to another row.
    picked = function(b, wash, is)
        local r = record("pick", wash, b, b:GetParent())
        r.picked = is
        heard(r)
    end,
    icon = function(b, color)
        if K.IsTile(b) then return end
        local r = record("icon", b, b, b:GetParent())
        local was = r.color
        if r.look == look and was and color and was[1] == color[1] and was[2] == color[2] and was[3] == color[3] then return end
        r.color = color
        heard(r)
    end,
    ground = function(t, parent) heard(record("ground", t, parent)) end,
    reward = function(b) heard(record("reward", b, b, b:GetParent()), true) end,
    slot = function(h, entry)
        local r = record("slot", h, h, h:GetParent())
        r.entry = entry
        heard(r)
    end,
    card = function(d) heard(record("card", d, d.frame)) end,
    tree = function(box, head)
        local r = record("tree", box, box)
        r.head = head
        heard(r)
    end,
}

-- The route a row's hover wash is held on, asked the first time the pointer lights it (Windows.lua's light hook). K.slotWash: a wash on a
-- bag or bank slot, which is asked nothing.
K.Claim = function(wash)
    if K.slotWash[wash] or not on() then return nil end
    local r = washes[wash]
    if not r then
        r = { on = wash:GetParent() }
        r.on = r.on:GetParent() or r.on
        washes[wash] = r
    end
    return why(r) == nil and ROUTE or nil
end

-- == On and off ==

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil and DI.Available()
end

local function reaches(kind, layers)
    for _, l in ipairs(LAYERS[kind]) do if layers[l] then return true end end
    return false
end

-- Every piece the layers reach drawn again (nil: all of them).
local function redraw(layers)
    look = look + 1
    for _, r in pairs(known) do
        local a = answers[r.on]
        if a and a.row and layers then
            r.look = nil                            -- left out at its last asking: its next fill asks again
        elseif (r.kind ~= "pick" or r.picked) and (not layers or reaches(r.kind, layers)) then
            if K.Visible(r.at) then bring(r) else queue[r] = true end
        elseif r.look == look - 1 then
            r.look = look                           -- the change does not reach it
        end
    end
    if not layers or layers.hover then
        for wash, r in pairs(washes) do
            if K.held[wash] and why(r) == nil then K.Again(K.Hover, wash, ROUTE) end
        end
    end
    if next(queue) then rest() end
end

-- Windows.lua draws again what refused.
K.Rest = function() if on() then redraw() end end

function Insides.Stop()
    queue, started = {}, false
    K.EndRoute(ROUTE)
    K.Light()
end

-- Off is heard at once, in a fight too, as the boxes hear it (Shells.lua listen).
local listening = false
local function rescaled() if on() then redraw() end end
local function listen()
    if listening then return end
    ns.me.On("StyleChanged", rescaled)
    listening = DW.OnSetting(function(scope, path)
        if not on() then return end
        if type(path) == "string" and path:lower():find("scale$") then
            Daylight.AfterCombat(function() Daylight.Buttons.AfterScale(rescaled, "insides.scaled") end, "insides.scale")
        end
        if scope == "PenUltimateUI" and not wanted() then Insides.Stop() end
    end)
end

-- Takes the pieces, gives them back, or draws them again after the windows setting at path changed (nil: any).
function Insides.Apply(path)
    if not wanted() then
        if started then Insides.Stop() end
        return
    end
    if not on() then
        started = true
        K.StartRoute(ROUTE)
        K.Light()
        listen()
        redraw()
        return K.Settle()
    end
    local key = type(path) == "string" and path:match("^windows%.(.+)$")
    local layers = key and Style.WindowReach(key) or nil
    if key and not layers then return end               -- a window's own switch, or the data bar's border
    local reached = layers == nil
    for kind in pairs(LAYERS) do reached = reached or reaches(kind, layers) end
    if not reached then return end
    redraw(layers)
    K.Settle()
end

DI.Follow(hears)
