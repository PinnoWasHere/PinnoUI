-- The shared window look on every box Daylight UI draws (D19, part 1; docs/tasks/global-shell.yaml): background, border, inner
-- shadow and square corner of Style.WINDOW's shared layers, on every shell but the ones LEFT_OUT names. It is on with the windows
-- (Windows.lua, which draws the 14 windows itself) behind windows.otherOn. A button's box (Daylight.Shells.Button) takes the size of the
-- buttons' border in place of the window border's.
--
-- windows.dataBarBorder gives the data bar's box the shared border, which Daylight UI leaves off it.
--
-- Daylight UI's own pieces of a shell are hidden, PenUltimate UI's box (Render.Box) lies in their place on the shell's own frame, and nothing is
-- moved. After each of Daylight UI's layouts the box is laid and painted, after each recolor its edge alone
-- (Daylight.Shells.Hook). A resting or accent border is PenUltimate UI's color, any other color stays (Daylight.Shells.Signal). Off shows Daylight
-- UI's pieces again at once, in a fight too.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local DS, DW = Daylight.Shells, Daylight.Windows
local guard = Daylight.Fit.Guard("boxes")

local Shells = {}
ns.Shells = Shells

local WEAK = { __mode = "k" }

-- == What is left out ==
--
-- One row a kind of box, the first that matches. A box is known by who made it: its frame, the frames it sits in, the shell's options.
-- why: the reason. names: patterns for the global name of the shell's frame or a frame it sits in. test(s, frame, chain): anything else
-- (chain: Daylight.Shells.Chain). held(chain): the row counts only while this holds, asked each time. It changes with PenUltimate UI's module of the
-- row's id, or the one module names. early(s): asked first, with no call on the shell or its frame. but(chain): not this one after all.

-- Whether a shell sits inside a frame of that name and is not that frame's own.
local function inside(chain, pattern)
    if chain.own and chain.own:find(pattern) then return false end
    for _, name in ipairs(chain.names) do if name:find(pattern) then return true end end
    return false
end

-- The quest surfaces are not "window" paint hosts (Style.WINDOW.hosts): the start of each one's global name, and its id.
local QUESTS = { { "^DaylightUIQuestJournal", "journal" }, { "^DaylightUIQuestTracker", "tracker" }, { "^DaylightUIQuestDetails", "card" } }

local function windowId(name)
    local id = Style.WINDOW.hosts[name]
    if id and id ~= "other" then return id end
    for _, q in ipairs(QUESTS) do if name:find(q[1]) then return q[2] end end
end

local function windowOf(chain)
    for i = 1, #chain do
        local name = chain.at[i]
        local id = name and windowId(name)
        if id then return id end
        if name and DS.Headed(chain[i]) then return false end
    end
    return false
end

-- The id of the window of the 14 (Style.WINDOW.windows) that the first frame of chain is or sits in, or nil. Boxes and buttons both ask here.
-- A window with a name of its own ends the walk: the equipment sets hang on the Character window and are no part of it.
function Shells.Window(chain)
    if chain.window == nil then chain.window = windowOf(chain) end
    if chain.window == "journal" and DW.Quests.OnPage(chain[1]) then return "details" end
    return chain.window or nil
end

-- Whether a box or control is Daylight UI's whispers': a tile, the conversation that slides out of the chat, or a new line's preview, a headed
-- button. They hang on the chat, and nothing of PenUltimate UI's stands in for them. The second answer: a frame of theirs cuts it at its edge.
function Shells.Whisper(chain)
    for _, name in ipairs(chain.names) do
        if name == "DaylightUIChatTiles" or name == "DaylightUIChatDrawer" then return true, true end
    end
    return DS.Headed(chain[1]) and DS.IsButton(chain[1]), false
end

-- Whether a box is a part of one of Daylight UI's unit frames that PenUltimate UI has none of its own for: Pet Target, and while PenUltimate UI's are off the
-- personal display's bars, Focus Target and the flag and orb carriers with their name tab. Its combo points and what docks to it are not.
local LONE = { "^DaylightUIFrame_focustarget$", "^DaylightUIFrame_pettarget$", "^DaylightUIFrame_arena%d+$" }

local function personalBars(_, _, chain) return chain.at[1] == false and chain.at[2] == "DaylightUIPersonal" end

local function loneUnit(chain)
    local near = chain.names[1]
    if not near then return false end
    for _, p in ipairs(LONE) do if near:find(p) then return true end end
    return personalBars(nil, nil, chain)
end

local function meterHeld(chain)
    for _, name in ipairs(chain.names) do
        local id = name:match("^DaylightUIMeterWindow_(.+)$") or name == "DaylightUIDamageMeter" and "main"
        if id then return Daylight.Holds("meter:" .. id) end
    end
    return false
end

Shells.LEFT_OUT = {
    { id = "slots", why = "A bag or bank slot. WindowBags.lua draws it, and touches a secure slot only out of a fight.", early = DS.Slot },
    { id = "window", why = "One of the 14 windows, or a piece inside one. Windows.lua draws it, behind that window's own switch.",
        test = function(_, _, chain) return Shells.Window(chain) ~= nil or Style.WINDOW.hosts[chain.own] ~= nil end },
    { id = "own", why = "PenUltimate UI's own frames, and the samples in its settings.", names = { "^PenUltimateUI" } },
    { id = "pretty", why = "PrettyTooltip's panels and Equipped tabs. Their border is the item's or both spell schools' color.",
        test = function(_, frame, chain) return DS.Pretty(frame, chain[2]) end },
    { id = "tooltip", why = "Tooltips take the border alone, behind their own switch (Tooltips.lua).",
        test = function(s) return DS.Section(s) == "Tooltip" end },
    { id = "sample", why = "A card that shows one of Daylight UI's themes must look like that theme.",
        test = function(s) return select(2, DS.Section(s)) == true end },
    { id = "options", why = "Inside Daylight UI's settings and setup: its controls, and samples of its own look. The window itself is not left out.",
        test = function(_, _, chain) return inside(chain, "^DaylightUIOptions$") or inside(chain, "^DaylightUIInstaller$") end },
    { id = "arena", why = "PenUltimate UI's PvP frames stand in for them.", names = { "^DaylightUIFrame_arena%d+$" },
        held = function() return Daylight.Holds("arena") end },
    { id = "focustarget", why = "PenUltimate UI's focus target stands in for it.", names = { "^DaylightUIFrame_focustarget$" },
        held = function() return Daylight.Holds("focustarget") end },
    { id = "personal", why = "The personal display's bars, which PenUltimate UI draws in a shell of their own.", test = personalBars,
        held = function() return ns.Personal.State() == "on" end },
    { id = "units", why = "PenUltimate UI has its own for these, or they stand on one. Party pets, party targets and raid pets stay as Daylight UI has them.",
        names = { "^DaylightUIFrame_", "^DaylightUIPortrait_", "^DaylightUIThreatTag_", "^DaylightUIParty", "^DaylightUIRaid", "^DaylightUIArena",
            "^DaylightUIPersonal", "^DaylightUICastBar_", "^DaylightUIPowerBar_", "^DaylightUIDruidBars", "^DaylightUIComboPoints", "^DaylightUISwing",
            "^DaylightUISweep" }, but = loneUnit },
    { id = "plates", why = "A nameplate's border is its threat, and a crowd repaints them all the time. PenUltimate UI has nameplates of its own.",
        names = { "^NamePlate%d" }, test = function(s) return DS.Section(s) == "Nameplates" end },
    { id = "ccalert", why = "The crowd control alert's icon. The Text banners page draws it.",
        test = function(_, frame) return Daylight.Banners.IsAlert(frame) end },
    { id = "icons", why = "A buff, cooldown or totem icon's thin ring. The client may own the button and hide its state.",
        names = { "^DaylightUIBuffReminder", "CooldownViewer$", "^DaylightUICdmLayout" }, test = function(s) return DS.Lean(s) end },
    { id = "panels", why = "A background behind an action bar. PenUltimate UI's Action bars page sets its border and fill while it holds them.",
        test = function(_, frame) return DS.BarPanel(frame) end, module = "actionbars",
        held = function() return ns.ActionBars.State() == "held" end },
    { id = "actions", why = "The action bars' buttons. PenUltimate UI's Action bars page sets their border. The pet, stance and bag bars and the micro menu are not left out.",
        names = { "^DaylightUIBar%d", "^DaylightUIPadBars" } },
    { id = "buffs", why = "PenUltimate UI's buff bars draw them.", test = function(s) return DS.Section(s) == "Buffs" end,
        held = function() return ns.Buffs.State() == "on" end },
    { id = "chat", why = "While PenUltimate UI's chat is drawn, it hides these or keeps them as its own look has them.",
        names = { "^DaylightUIChat$", "^DaylightUIChatPanel", "^DaylightUIChatSide", "^ChatFrame%d+EditBox$" },
        test = function(s) return DS.Section(s) == "Chat" end,
        but = Shells.Whisper, held = function() return ns.ChatPanel.State() == "taken" end },
    { id = "threat", why = "PenUltimate UI's threat window stands in for it.", names = { "^DaylightUIThreatMeter" },
        held = function() return Daylight.Holds("threat") end },
    { id = "meter", why = "PenUltimate UI's meter stands in for this window.", names = { "^DaylightUIMeterWindow_", "^DaylightUIDamageMeter$" }, held = meterHeld },
    { id = "rep", why = "The reputation bar wears the experience bar's look (RepBar.lua).", names = { "^DaylightUIReputationBar$" },
        held = function() return ns.RepBar.On() end },
    { id = "loot", why = "The loot feed's ribbons are placards (LootFeed.lua).", names = { "^DaylightUILootFeed$" },
        held = function() return ns.LootFeed.On() end },
    { id = "head", why = "Retail's talking head is a placard of its own (HeadLook.lua).", test = function(_, frame) return Daylight.Head.Owns(frame) end,
        held = function() return ns.HeadLook.On() end },
    { id = "minimap", why = "PenUltimate UI's minimap hides the box round the map.",
        test = function(s, _, chain) return inside(chain, "^DaylightUIInfoPanel$") and DS.MapBox(s) end,
        held = function() return ns.Minimap.State() == "on" end },
}

local function named(names, patterns)
    for _, name in ipairs(names) do
        for _, p in ipairs(patterns or {}) do if name:find(p) then return true end end
    end
    return false
end

local on = false
local values                                        -- the shared look (Windows.Values)
local hooks, paints                                 -- while on
local answers = setmetatable({}, WEAK)              -- shell -> its chain, with row: the kind it is, or false
local draw
local boxes = setmetatable({}, WEAK)                -- shell -> { box, hid, drawn, on, cut }
local worn = setmetatable({}, WEAK)                 -- shell -> a look of its own in place of the shared one, false: Daylight UI's (Shells.Wear)
local owns = setmetatable({}, WEAK)                 -- shell -> the look the player gave its part alone (Daylight.OwnLook), false: the shared one
local lines = setmetatable({}, WEAK)                -- a line of Daylight UI's -> what it is and how Daylight UI last drew it (below)

local function classify(s)
    for _, row in ipairs(Shells.LEFT_OUT) do if row.early and row.early(s) then return { row = row, early = true } end end
    local frame = s:GetParent()
    local a = DS.Chain(frame)
    a.row, a.unit, a.cut = false, loneUnit(a), select(2, Shells.Whisper(a))

    -- A unit frame is a button to the game, and a box to the player.

    a.button = not a.unit and DS.Button(s, a)
    for _, row in ipairs(Shells.LEFT_OUT) do
        if (named(a.names, row.names) or (row.test and row.test(s, frame, a))) and not (row.but and row.but(a)) then
            a.row = row
            break
        end
    end
    return a
end

local PLAIN = { id = "list", why = "The open list of a control that keeps Daylight UI's look (WindowControls.lua)." }

-- The row that leaves shell s out now, or nil. A frame moved to another parent is told anew.
function Shells.Why(s)
    if worn[s] == false then return PLAIN end
    local a = answers[s]
    if not a or not (a.early or DS.SameChain(s:GetParent(), a)) then
        a = classify(s)
        answers[s] = a
    end
    local row = a.row
    if row and (not row.held or row.held(a)) then return row end
    return nil
end

function Shells.State() return on and "on" or "off" end

-- Whether shell s wears the look now. Read only.
function Shells.On(s) return boxes[s] ~= nil and boxes[s].on == true end

-- The box PenUltimate UI draws on frame f and its border's px, or nil: none, a button's, or one whose right corners are cut. Read only.
function Shells.Corner(f)
    local s = DS.Of(f)
    local r = s and boxes[s]
    if not (r and r.on) or answers[s] and answers[s].button or r.drawn.right or (r.drawn.corner or 0) > 0 then return end
    return s, r.box.edge or 0
end

-- PenUltimate UI's box on shell s, or nil. Read only.
function Shells.Box(s) return boxes[s] and boxes[s].box end

-- PenUltimate UI's drawing (ns.Bubble) of the speech bubble shell s is, or nil. Read only.
function Shells.Bubble(s)
    local b = boxes[s] and boxes[s].bubble
    return b and b.on and b.ours or nil
end

-- Draws every bubble on the screen again: one of their settings changed.
function Shells.Bubbles()
    for s, r in pairs(boxes) do
        if r.on and r.bubble then guard(draw, s, r) end
    end
end

-- How many shells wear the look now. Read only.
function Shells.Dressed()
    local n = 0
    for _, r in pairs(boxes) do if r.on then n = n + 1 end end
    return n
end

-- == One shell ==

local young = setmetatable({}, WEAK)                -- shell -> "made" or "sized": looked at again on the next frame (settle)
local soon

-- The data bar's box is the shell of the unnamed body inside its frame.
local function dataBar(s)
    local at = answers[s] and answers[s].at
    return at ~= nil and at[1] == false and at[2] == "DaylightUIDataBar"
end

-- A button's box takes the window border's color and opacity at the size of the buttons' border, inside its edge as every button's lies.

local thin = { inside = true }

-- The whispers' own boxes are cut at their edge, so their border lies inside it too.

local clipped = { inside = true }

-- The look shell s draws in.
local function lookOf(s) return worn[s] or owns[s] or values end

-- The player's own look for shell s's part, on the shared one: its box, with that border, flat shadow and background.
local function ownLook(s)
    local scope, path = DS.Part(s)
    local o = scope and Daylight.OwnLook(scope, path)
    if not o then return false end
    local b, print = values.border, values.border.drop or {}
    local color, line = o.border or b.color, b.keyline
    return setmetatable({
        body = { color = o.back or values.body.color, alpha = o.backAlpha },
        border = { color = color, pair = o.pair, swept = o.pair ~= nil, alpha = o.borderAlpha, size = o.borderPx, inside = b.inside,
            keyline = line and { color = line.color, alpha = line.alpha * o.borderAlpha, size = line.size },
            drop = { color = o.shadow or print.color, alpha = s.opts.shadowAlpha == 0 and 0 or o.shadowAlpha, size = o.shadowPx } },
    }, { __index = values })
end

local function isThin(s) return not worn[s] and answers[s] ~= nil and answers[s].button == true end

local function borderOf(s)
    local v = lookOf(s).border
    if not isThin(s) then
        if worn[s] or not answers[s] or not answers[s].cut then return v end
        clipped.color, clipped.pair, clipped.alpha, clipped.size = v.color, v.pair, v.alpha, v.size
        return clipped
    end
    thin.color, thin.pair, thin.alpha, thin.size = v.color, v.pair, v.alpha, values.buttonEdge.size
    return thin
end

local function edge(s, r)
    local values = lookOf(s)
    local c, pair, lit
    if not r.own then c, pair, lit = DS.Signal(s) end
    Render.BoxEdge(r.box, c or values.border.color, c and r.drawn.alpha or lit and 1 or values.border.alpha, c and pair or not c and values.border.swept and values.border.pair)
    c = c or values.border.color
    DS.Glow(s, s, s, pair and pair[1] or c, pair and pair[2] or c)
end

-- How far under its bubble Daylight UI has the tail's tip, in its units (Chat Bubbles.lua 24-25), and the size a bubble pops up from.
local TIP, POP = 10, 0.3

-- Draws speech bubble s (Bubble.lua) in place of the box and Daylight UI's words, accent line and tail. A new one pops up from the speaker while
-- Daylight UI fades it in.
local function drawBubble(s, r)
    local b = r.bubble
    local new = b.new
    if new then b.who, b.new = ns.BubbleTalk.Of(b.text, unpack(b.color)), false end
    b.ours = b.ours or ns.Bubble.New(s)
    local done = guard(ns.Bubble.Draw, b.ours, b.text, b.who, DS.BubbleWords(b), b.frame, -Geometry.Snap(TIP / Geometry.Px(b.frame, 1)))
    if not done then
        ns.Bubble.Away(b.ours)
        DS.BubbleOwn(b, true)
        return false
    end
    Render.BoxAway(r.box)
    DS.BubbleOwn(b, false)
    b.on = true
    if new and b.frame:GetAlpha() == 0 then ns.Passage.Grow(b.frame, POP, "BOTTOM") end
    return true
end

-- Whether shell s is a speech bubble, now drawn. Daylight UI paints one after each layout, and it is drawn again then.
local function takeBubble(s, r)
    if r.bubble == nil then
        r.bubble = DS.Bubble(s)
        if r.bubble then
            DS.OnBubble(r.bubble, function() if on and r.on then guard(draw, s, r) end end)
        end
    end
    return r.bubble and drawBubble(s, r)
end

local titles = setmetatable({}, WEAK)               -- shell -> the title Daylight UI's paint of its window told

-- The title of the game's own window f, for those whose title is on a tag: the game menu, and those with a page (GamePage.lua).
local function gameTitle(f)
    if f == rawget(_G, "GameMenuFrame") then return type(f.Header) == "table" and f.Header.Text or nil end
    if ns.GamePage.Of(f) then return type(f.TitleContainer) == "table" and f.TitleContainer.TitleText or nil end
end

-- The title on a box, on a tag as every window's (Windows.lua): a window's, or one of those. on false: as it was.
local function title(s, r, on)
    local f, K = s:GetParent(), ns.Windows.Kit
    local fs = f and gameTitle(f) or titles[s]
    local page = f and ns.GamePage.Of(f)
    if page and s == DS.Of(f) then page.Stand(f, on) end
    if on and fs and (fs ~= titles[s] or DW.Claimed("title", "window") == false) then
        if not r.tag then
            r.tag = CreateFrame("Frame", nil, s)
            r.tag:SetAllPoints(s)
        end
        K.Title(r.tag, f, fs)
        if page and page.Titled then page.Titled(r.tag.title) end
    elseif r.tag then
        K.TitleAway(r.tag)
        if page and page.Titled then page.Titled(nil) end
    end
end

draw = function(s, r)
    owns[s] = worn[s] == nil and ownLook(s)
    local d, v = DS.Read(s, r.drawn), lookOf(s)
    if not r.sample and not worn[s] and takeBubble(s, r) then return end

    -- own: the border is PenUltimate UI's alone, whatever Daylight UI has there. In a look of its own the background is too.

    r.own = worn[s] ~= nil or (not d.border and (r.sample or dataBar(s)) and ns.Switch("windows.dataBarBorder", false))
    if r.own then d.border = true end
    if worn[s] then d.back, d.own = true, nil end

    -- A flat shadow stays with no border over it.

    if owns[s] then d.border = v.border.alpha > 0 or Render.BoxDrops(v.border.drop) end
    local border = borderOf(s)
    Render.BoxLay(r.box, d, border)
    if d.corner > 0 or r.cut then
        r.cut = true
        DS.Cut(s, d.corner, { r.box.back })
    end
    Render.BoxFill(r.box, d, v.body.color, d.own or v.body.alpha, v.shadow, border)
    edge(s, r)
    title(s, r, true)
    ns.ButtonMotion.Boxed(s:GetParent())

    -- An angled end is as steep as the box is high, which one with no place yet cannot say.

    if (d.left or d.right) and not d.high and boxes[s] == r and not young[s] then
        young[s] = "sized"
        soon()
    end
end

local function give(s, r)
    r.on = false
    Render.BoxAway(r.box)
    title(s, r, false)
    ns.ButtonMotion.Boxed(s:GetParent())
    DS.GlowAway(s)
    DS.Show(s, r.hid)
    if not (r.bubble and r.bubble.on) then return end
    r.bubble.on = false
    ns.Bubble.Away(r.bubble.ours)
    DS.BubbleOwn(r.bubble, true)
end

-- A box of its own on the screen, not a piece of one: its frame, or the frame round that, stands on UIParent. A unit frame is protected, so
-- its place is not followed.
local function alone(s)
    local at = answers[s].at
    return not isThin(s) and not answers[s].unit and (at[2] == "UIParent" or at[3] == "UIParent")
end

-- cut: Daylight UI just laid the shell's cut corner. fresh: Daylight UI is making the shell now.
local function dress(s, cut, fresh)
    local r = boxes[s]
    if Shells.Why(s) then
        if r and r.on then give(s, r) end
        return
    end
    if not r then
        r = { box = Render.Box(s), hid = {}, drawn = {} }
        boxes[s] = r
        young[s] = fresh and "made" or "sized"
        soon()
        if alone(s) then
            Render.WatchScreen(s, function()
                if on and r.on then guard(draw, s, r) end
            end)
        end
    end
    r.on = true
    DS.Hide(s, r.hid, cut)

    -- A box that cannot be drawn is never left bare.
    if not guard(draw, s, r) then give(s, r) end
end

-- Shell s in line with its answer. A hidden one is dressed as it shows.
local function bring(s)
    local worn = Shells.On(s)
    if worn ~= (Shells.Why(s) == nil) and (worn or not DS.Later(s)) then dress(s) end
end

-- Shell s draws in look v (body, border and shadow, as the shared look has them), stays Daylight UI's (false), or draws in the shared look
-- again (nil).
function Shells.Wear(s, v)
    worn[s] = v
    if not on then return end
    if v ~= false and Shells.On(s) then guard(draw, s, boxes[s]) else bring(s) end
end

-- == The accent lines beside a box ==
--
-- Lines Daylight UI draws in its accent on a box's own frame: the top line and header rule of its other windows and of the game's it dresses,
-- and the data bar's line and middle tab. Each: { its name in the public paint's parts, the look's layer }, sized: it takes the layer's size,
-- top: it lies under the box's border, plain: it is no accent line, bar: the data bar's (lineLook). A line goes with its
-- box, and is left out with it.
--
-- While a line is recolored, each of Daylight UI's writes to its color and height is kept, so it goes back as Daylight UI last drew it.

local LINES = {
    window = { { "topLine", "topLine", sized = true, top = true }, { "rule", "rule", sized = true, plain = true } },
    gamewindow = { { "topLine", "topLine", sized = true, top = true } },
    infopanel = { { "line", "border", bar = true }, { "tab", "hover" } },
}

-- The look { color, alpha, size } of row's line. The data bar's line takes the border's color and opacity and shows with no border too: it
-- has a size of its own, and Daylight UI's opacity while the border's is 0.
local function lineLook(row)
    local v = values[row[2]]
    if not row.bar then return v end
    return { color = v.color, alpha = v.alpha > 0 and v.alpha or select(2, Daylight.DataBar.LineLook()) }
end

local tapped = setmetatable({}, WEAK)               -- line -> true once its setters are watched
local mine = false                                  -- PenUltimate UI is writing to a line

local function noteColor(r, ...)
    local at = lines[r]
    if not at or mine then return end
    at.vn, at.grad = select("#", ...), false
    at.v1, at.v2, at.v3, at.v4 = ...
end

local function noteGradient(r, o, lo, hi)
    local at = lines[r]
    if not at or mine then return end
    at.grad, at.go = true, o
    at.l1, at.l2, at.l3, at.l4 = lo.r, lo.g, lo.b, lo.a
    at.h1, at.h2, at.h3, at.h4 = hi.r, hi.g, hi.b, hi.a
end

local function noteHeight(r, h)
    local at = lines[r]
    if at and not mine then at.high = h end
end

local function tap(r)
    if tapped[r] then return end
    hooksecurefunc(r, "SetVertexColor", noteColor)
    hooksecurefunc(r, "SetGradient", noteGradient)
    hooksecurefunc(r, "SetHeight", noteHeight)
    tapped[r] = true
end

local function write(f, ...)
    mine = true
    local ok = guard(f, ...)
    mine = false
    return ok
end

local function spotOf(r)
    local out = {}
    for i = 1, r:GetNumPoints() do out[i] = { r:GetPoint(i) } end
    return out
end

local function colorLine(r, at, v)
    Render.Paint(r, v.color, (v.size or 1) > 0 and v.alpha or 0)
    if at.row.sized and (v.size or 0) > 0 and at.high then r:SetHeight(Geometry.Px(r:GetParent(), v.size)) end
    if at.row.top then
        at.spot = at.spot or spotOf(r)
        Render.HangUnder(r, at.spot, Geometry.Px(r:GetParent(), Render.EdgePx(values.border)))
    end
end

local function putLine(r, at)
    Render.Redraw(r, at)
    if at.row.sized and at.high then r:SetHeight(at.high) end
    if at.spot then Render.HangUnder(r, at.spot, -math.huge) end
end

-- Whether a line is PenUltimate UI's to color: its box is not left out and no other plugin holds it.
local function free(at) return not Shells.Why(at.s) and DW.Claimed(at.row[1], at.kind) == false end

local function paintLine(r, at)
    if not free(at) then
        if at.on then
            at.on = false
            write(putLine, r, at)
        end
        return
    end
    at.on = true
    write(colorLine, r, at, lineLook(at.row))
end

-- Line r of kind's row, on the box of shell s, just drawn by Daylight UI.
local function takeLine(r, kind, row, s)
    if not (s and type(r) == "table" and r.SetVertexColor and r.SetGradient) then return end
    local at = lines[r]
    if not at then
        at = { kind = kind, row = row, s = s, on = false, vn = 4, grad = false, high = r:GetHeight() }
        if not free(at) then return end
        tap(r)
        at.v1, at.v2, at.v3, at.v4 = r:GetVertexColor()
        lines[r] = at

        -- A gradient drawn before the line was watched cannot be read: Daylight UI draws it again.

        if not row.plain and DW.AccentPaired() then DW.PaintAccent(r, at.v4) end
    end
    guard(paintLine, r, at)
end

-- The look { color, alpha } line r of Daylight UI's is drawn in now, nil while it is Daylight UI's own.
function Shells.LineLook(r)
    local at = lines[r]
    return at and at.on and lineLook(at.row) or nil
end

-- Draws line r in that look again.
function Shells.Relight(r)
    if Shells.LineLook(r) then guard(paintLine, r, lines[r]) end
end

local samples = setmetatable({}, WEAK)              -- the data bar's sample in Settings -> as boxes

-- The data bar's sample (Daylight.DataBar.DrawSample), just drawn by Daylight UI's code, in the look the live bar has now: its box's shell s,
-- its accent line and its middle tab's fill. Returns the line's look, nil while it is Daylight UI's own.
function Shells.PaintSample(s, line, tab)
    local r = samples[s]
    if not on then
        if r and r.on then give(s, r) end
        return
    end
    if not r then
        r = { box = Render.Box(s), hid = {}, drawn = {}, sample = true }
        samples[s] = r
    end
    r.on = true
    DS.Hide(s, r.hid)
    draw(s, r)
    local look
    for i, t in ipairs({ line, tab }) do
        local row = LINES.infopanel[i]
        if DW.Claimed(row[1], "infopanel") == false then
            local v = lineLook(row)
            colorLine(t, { row = row }, v)
            if t == line then look = v end
        end
    end
    return look
end

-- PenUltimate UI's box on the sample's shell s, or nil. Read only.
function Shells.SampleBox(s) return samples[s] and samples[s].box end

local asked = {}                                    -- a box whose answer may have changed -> true (settle)

local function ask(s)
    if answers[s] then asked[s] = true soon() end
end

local function painter(kind)
    local function take(f, parts)
        if not on or type(parts) ~= "table" then return end
        local s, tab = parts.shell or DS.Of(f), nil
        if kind == "infopanel" then

            -- The info panel moves its boxes between frames in its layout.
            for _, v in pairs(parts) do ask(v) end
            local bar = parts.dataBar
            if type(bar) ~= "table" then return end
            s, tab = bar.body, bar.tab and DS.Of(bar.tab)
            parts = { line = bar.line, tab = bar.tab and bar.tab.fill }
        end
        if kind == "window" and s and type(parts.title) == "table" then
            titles[s] = parts.title
            if boxes[s] and boxes[s].on then guard(title, s, boxes[s], true) end
        end
        for _, row in ipairs(LINES[kind]) do takeLine(parts[row[1]], kind, row, row[1] == "tab" and tab or s) end
    end
    return Daylight.Fit.Heard("boxes", take)
end

-- == On and off ==

local stop

local function hear(f)
    return Daylight.Fit.Heard("boxes", function(s)
        if not on then return end
        if not DS.Fits() then return stop() end
        f(s)
    end)
end

local function laid(s) dress(s, false, true) end

local function recolor(s)
    local r = boxes[s]
    if not (r and r.on and DS.Held(s, r.hid)) then return end
    DS.HideLit(s)
    if r.bubble then return draw(s, r) end
    edge(s, r)
end

local function cut(frame)
    local s = DS.Of(frame)
    if s and boxes[s] and boxes[s].on then dress(s, true) end
end

-- == The next frame ==
--
-- An answer can change with no layout of the box: a module or a stand-in switched (Shells.Stale), the info panel's boxes moved. A box just made
-- can lack its size, and what its maker sets after Style.Shell.

local due = false
local watched = setmetatable({}, WEAK)              -- shell -> true once its size is watched
local unwatched = setmetatable({}, WEAK)            -- shell -> true while that waits for a fight's end

local function sized(s)
    local r = boxes[s]
    if not (on and r and r.on) or r.bubble then return end
    local d = r.drawn
    if (d.left or d.right) and d.high ~= DS.High(s) then return guard(draw, s, r) end
    guard(Render.BoxShade, r.box, d, lookOf(s).shadow, true)
end

local function watch(s)
    if not watched[s] then watched[s] = DS.OnSized(s, sized) or nil end
end

local function watchWaiting()
    for s in pairs(unwatched) do
        unwatched[s] = nil
        watch(s)
        sized(s)
    end
end

local function grown(s, how)
    if how == "made" then
        answers[s] = nil
        bring(s)
    end
    local r = boxes[s]
    if not r.on then return end
    local d = r.drawn
    local back, own, high = d.back, d.own, d.high
    DS.Read(s, d)
    if d.back ~= back or d.own ~= own or (d.left or d.right) and d.high ~= high then draw(s, r) else sized(s) end
    if not InCombatLockdown() then return watch(s) end
    unwatched[s] = true
    Daylight.AfterCombat(watchWaiting, "shells.size")
end

local function settle()
    due = false
    if not on then return end
    if not DS.Fits() then return stop() end
    for s, how in pairs(young) do
        young[s] = nil
        guard(grown, s, how)
    end
    if next(asked) == nil then return end
    for s in pairs(asked) do guard(bring, s) end
    for r, at in pairs(lines) do
        if asked[at.s] and at.on ~= free(at) then guard(paintLine, r, at) end
    end
    asked = {}
end

soon = function()
    if due then return end
    due = true
    C_Timer.After(0, settle)
end

-- PenUltimate UI's module of that name took or gave back what it draws. On the next frame the boxes its rows can leave out are asked again, and one
-- whose answer changed is drawn.
function Shells.Stale(module)
    if module == "chat" then ns.WindowControls.Stale() end
    if not (on and module) then return end
    for s, a in pairs(answers) do
        if a.row and a.row.held and (a.row.module or a.row.id) == module then ask(s) end
    end
end

stop = function()
    on, asked = false, {}
    for _, h in ipairs(hooks or {}) do DW.Unhook(h) end
    -- Daylight UI repaints those frames whole for it, which waits for a fight's end.
    local gone = paints or {}
    Daylight.AfterCombat(function() for _, h in ipairs(gone) do DW.Off(h) end end, "shells")
    hooks, paints = nil, nil
    for s in pairs(young) do young[s] = nil end
    for r, at in pairs(lines) do
        lines[r] = nil
        if at.on then write(putLine, r, at) end
    end
    for s, r in pairs(boxes) do
        if r.on then guard(give, s, r) end
    end
    ns.BubbleTalk.Listen(false)
    DS.RedrawBubbles()
end

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil and DS.Available()
end

local function drawDataBar()
    for s, r in pairs(boxes) do
        if r.on and dataBar(s) and not DS.Later(s) then guard(draw, s, r) end
    end
end

-- Daylight UI holds a module's own setting callback until a fight ends (Core.lua 1050). It fires SettingChanged at once, so off and
-- the data bar's switch are heard here.
local listening = false

-- What a part's own look starts from: what its box, or the loot feed's placards, show now.
local function started(scope, path)
    if path == "lootFeedFrame" then return ns.LootFeed.On() and ns.LootFeed.Start() or nil end
    if not on then return nil end
    local b, drop = values.border, values.border.drop
    return { borderPx = math.max(1, math.floor(b.size + 0.5)), borderAlpha = b.alpha, shadowPx = drop and drop.size or 0, shadowAlpha = drop and drop.alpha or 0,
        windowAlpha = values.body.alpha }
end

local function listen()
    if listening then return end
    listening = DW.OnSetting(function(scope, path)
        if not (on and scope == "PenUltimateUI") then return end
        if not wanted() then return stop() end
        if path == "windows.dataBarBorder" then drawDataBar() end
    end)
    Daylight.OnOwnLook(started, function(scope, path)
        for s, r in pairs(boxes) do
            local at, part = DS.Part(s)
            if on and r.on and at == scope and part == path and not DS.Later(s) then guard(draw, s, r) end
        end
    end)
    Daylight.OnHeld(function(what) Shells.Stale(what:match("^%a+")) end)     -- "threat", "meter:main"
end

local function start()
    values = ns.Windows.Values()
    hooks = DS.Hook(hear(laid), hear(recolor), hear(cut))
    if not hooks then return end
    on = true
    listen()
    ns.BubbleTalk.Listen(true)
    for _, s in ipairs(DS.All()) do guard(bring, s) end
    paints = {}
    for kind in pairs(LINES) do paints[#paints + 1] = DW.Paint(painter(kind), kind) end
end

-- One box drawn again for the layers a setting changed (nil: all of it). shape: a size changed, so its edges are laid again. A hidden one waits
-- until it shows.
local function redraw(s, r, layers, shape)
    if layers and not (layers.body or layers.border or layers.shadow or isThin(s)) then return end
    if DS.Later(s) or worn[s] then return end
    if r.bubble or owns[s] then return draw(s, r) end
    local edged = layers and (layers.border or layers.buttonEdge) and r.drawn.border and r.box.edge ~= Render.EdgePx(borderOf(s))
    if not layers or edged or (layers.border and shape) then return draw(s, r) end
    if layers.shadow then
        Render.BoxShade(r.box, r.drawn, values.shadow)
    elseif layers.body then
        Render.Paint(r.box.back, values.body.color, r.drawn.own or values.body.alpha)
    end
    if layers.border then edge(s, r) end
end

-- Takes the boxes, gives them back, or draws them again after the windows setting at path changed (nil: any).
function Shells.Apply(path)
    if not wanted() then
        if on then stop() end
        return
    end
    if not on then return start() end
    local key = type(path) == "string" and path:match("^windows%.(.+)$")
    local layers = key and Style.WindowReach(key) or nil

    -- A window's own switch, or a setting of the quest tracker's alone.
    if key and not layers then return end
    if not layers or layers.body or layers.border or layers.shadow or layers.buttonEdge then
        local shape = key and key:sub(-4) == "Size"
        for s, r in pairs(boxes) do
            if r.on then guard(redraw, s, r, layers, shape) end
        end
    end
    for r, at in pairs(lines) do
        if not layers or layers[at.row[2]] or (at.row.top and layers.border) then guard(paintLine, r, at) end
    end
end
