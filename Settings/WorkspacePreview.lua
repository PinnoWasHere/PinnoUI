-- The Settings Preview's own inputs (Study 059-J: preview, previewControls, the Hit and Heal
-- buttons): the scene behind the preview, the fixture's class, type, reaction and rank, its health
-- state, Hit and Heal, and the "not game state" note. They change the preview's fixtures only. Nothing here is
-- saved and nothing reaches a live frame: the inputs start over each time Settings closes and
-- after a reload.
--
-- Also the Global appearance specimens: Typography (the shared text on a window sample) and
-- Unit frames (a player frame on an empty store of its own, so it shows the global values and
-- the unit defaults only).

local _, ns = ...
if not ns.ready then return end

local Controls, Render, Style, Layout, Geometry, Media = ns.Controls, ns.Render, ns.Style, ns.Layout, ns.Geometry, ns.Media

local WPv = {}
ns.WorkspacePreview = WPv

local floor, max, min = math.floor, math.max, math.min

-- The scenes behind the preview; their colors are Style.SHEET.splash's (Sheet.SplashColors).
WPv.SCENES = {
    { "mid", "Mid" },
    { "dark", "Dark" },
    { "bright", "Bright" },
}

-- 059-J's health states (#states: data-hp) and the step Hit and Heal take.
WPv.STATES = { { "full", "Full", 100 }, { "combat", "Combat", 74 }, { "low", "Low", 25 } }
WPv.STEP = 20

-- 059-J's fixture classes (const C.classes), in its order. "own" is the player's own class, the
-- preview as it was before these inputs.
WPv.CLASSES = {
    { "DRUID", "Druid" }, { "SHAMAN", "Shaman" }, { "MAGE", "Mage" }, { "PALADIN", "Paladin" },
    { "ROGUE", "Rogue" }, { "WARRIOR", "Warrior" }, { "WARLOCK", "Warlock" }, { "PRIEST", "Priest" },
    { "HUNTER", "Hunter" },
}
WPv.OWN = "own"

-- The class's resource, picked or the player's own, when it is not mana (059-J resourcePair): power type, token, and
-- the amount and its most. WPv.FORM: the same for the player's own druid's form. Every other class has
-- mana, in the fixture's own amounts.
WPv.RESOURCE = { ROGUE = { 3, "ENERGY", 60, 100 }, WARRIOR = { 1, "RAGE", 60, 100 } }
WPv.FORM = { cat = { 3, "ENERGY", 60, 100 }, bear = { 1, "RAGE", 60, 100 } }
local MANA = { 0, "MANA" }

-- What a fixture that is not the player can be (D15's Target type), an NPC's reactions, each with its UnitReaction,
-- and its ranks, by UnitClassification's answer. A tapped one is hostile and someone else's.
WPv.TYPES = { { "npc", "NPC" }, { "player", "Player" } }
WPv.REACTIONS = { { "hostile", "Hostile", unit = 2 }, { "neutral", "Neutral", unit = 4 }, { "friendly", "Friendly", unit = 5 },
    { "tapped", "Tapped", unit = 2 } }
WPv.RANKS = { { "normal", "Normal" }, { "rare", "Rare" }, { "elite", "Elite" }, { "rareelite", "Rare elite" }, { "worldboss", "Boss" } }

-- The notes under the preview (059-J previewNote).
WPv.NOTE = {
    unit = "Preview fixtures only, not game state.",

    -- The Player and Target draw what their frames would; what they cannot know is named (D17).

    frame = "A sample, never faded. An NPC's portrait is a stand-in. No spell lists or moved parts.",
    player = "A sample, never faded. Weapon icons stand in. No spell lists, druid bars or moved parts.",
    points = "The points always show here, dimmed while off. An NPC's portrait is a stand-in.",
    signals = "Full: close to pulling it. Combat: it is on you. Low: your damage over time kills it.",

    -- The nameplates' mobs carry none of what Daylight UI alone draws, and their points show on any class.

    plate = "No cast, auras or marks. A still ghost. Others as beside a target.",
    map = "Stills and sample texts. Quest list and panel place not shown.",
    tooltip = "A sample item. In the two Simple looks its size and line spacing are estimates.",
    banner = "A still of made-up words. Place and motion are Daylight UI's.",
    flight = "A still of a made-up flight. Its place and the welcome on landing are not shown.",
    druid = "Sample values. The player frame and the bars' place are not shown.",
    druidOther = "Only druids see these bars. Sample values, place not shown.",
    druidOff = "Daylight UI's druid form bars are off: turn them on under What shows.",
    databar = "Sample texts. Its place, fade and hover light are not shown.",
    databarOff = "The data bar is off: changes apply when you turn it on.",
    afk = "A still with sample texts and your class.",
    combattext = "Made-up numbers on a training dummy and on your character.",
    combatmessages = "Sample messages where they come: over your character and beside it.",
    combatgame = "The game's own numbers on a training dummy, as in a group or an instance.",
    bar = "Bar 1 and sample icons, at rest, no spell costs. Touching bars share a panel.",
    buffs = "Sample buffs. Times stand still; the bars' places are not shown.",
    totems = "Sample totems. Times stand still. Place and fading are not shown.",
    totemsOff = "Daylight UI's totem timers are off: changes apply when you turn them on.",
    totemsNone = "Daylight UI's action bars are off, and its totem timers with them.",
    plateWhole = "A sample. Its cast, auras and marks are where a plate in play has them.",
    plateKinds = "Sample enemies, one of each kind. A color shows while its switch is on.",
    platePoints = "A sample. The points always show here, on any class.",
    healermana = "Three sample healers. The list shows players whose group role is Healer. Its place and fade are not shown.",
    shared = "Shared appearance sample. Local overrides remain independent.",
    material = "Shared health material.",
    cast = "One bar for each state. A cast bar's own settings remain its own.",
    panel = "A meter and an experience bar with no settings of their own.",
    burst = "A sample. Each burst keeps its own size and color.",
    ending = "Totem timers. The middle one goes each time you change a setting.",
    profiles = "What the picked profile holds.",
    texts = "Sample texts under a still of the map. The panel's place is not shown.",
    loot = "Sample loot. Its place and how it moves are not shown.",
    rolls = "Sample rolls: one still open, one just won.",
    theirMeters = "The main meter's look. Daylight UI draws the summary and threat windows.",
    theirs = "Daylight UI's own sample, without PenUltimate UI's look.",
    theirPets = "Daylight UI's own party member, for the bar of their pet.",
    window = "A sample window. Its colors and borders are set in Global appearance.",
    unseen = "A sample. These settings show only in the game.",
    unseenIcons = "Sample icons. Their places, groups and fading are not shown.",
    unseenBar = "Bar 1 and sample icons. The bag bar and the menu are not shown.",
    details = "Sample fight. Its tabs work here; Report and Close do not.",
    native = "Live sample. Native layout and behavior are not simulated.",
    none = "This page has no preview.",
    parts = "Click a part to open its settings.",
    -- A module that is off (D15 Q4): its own switch, or PenUltimate UI's.
    off = "Off: changes apply when you turn it on.",
    windows = "PenUltimate UI windows are off: changes apply when you turn them on.",
    master = "PenUltimate UI is off: changes apply when you turn it on.",
}

-- The padding and line gaps of the Typography and Profiles samples, and the Profiles sample's title and body, px
-- at scale 1. The Typography sample's text sizes are the shared ones.
WPv.TYPE = { title = 18, body = 14, pad = 16, gap = 11 }

-- == State ==

-- type: the picked Target type, false while each page shows the one it starts with.
local DEFAULT = { scene = "mid", class = WPv.OWN, health = "combat", hp = 74, type = false, reaction = "hostile", rank = "elite" }
local UNIT = { "class", "type", "reaction", "rank" }
local state = {}
local classStamp = 0   -- counts changes of the fixtures' unit and of Daylight UI's style, so an instance knows to read its colors again
local lastEdit         -- the key of the setting changed last, false for one without a key here

function WPv.Reset()
    for _, k in ipairs(UNIT) do
        if state[k] ~= nil and state[k] ~= DEFAULT[k] then classStamp = classStamp + 1 end
    end
    for k, v in pairs(DEFAULT) do state[k] = v end
    lastEdit = false
end
WPv.Reset()

function WPv.Scene() return state.scene end
function WPv.Class() return state.class end
function WPv.Reaction() return state.reaction end
function WPv.Rank() return state.rank end

-- The type a page shows that starts with first ("npc" or "player").
function WPv.Type(first) return state.type or first end

-- Whether that unit is one you cannot attack: a player, or a friendly NPC.
function WPv.Friendly(first) return WPv.Type(first) == "player" or state.reaction == "friendly" end
function WPv.Health() return state.health end
function WPv.Percent() return state.hp end
function WPv.ClassStamp() return classStamp end
function WPv.Reclass() classStamp = classStamp + 1 end

-- Daylight UI's style or its unit colors changed: every preview reads its colors again at its next draw.
function WPv.Restyle()
    classStamp = classStamp + 1
    if ns.Player then ns.Player.PredictionChanged() end
end

-- A setting is being changed: its key, nil for a reset. No preview drawn before it is kept (Workspace.News), whoever stores it.
local edits = {}
function WPv.Edited(key)
    lastEdit = key or false
    ns.Workspace.News()
    for _, fn in ipairs(edits) do fn() end
end

-- fn() hears each of those, before the setting is stored.
function WPv.OnEdited(fn) edits[#edits + 1] = fn end
function WPv.LastEdit() return lastEdit end

-- One of Daylight UI's settings changed.
function WPv.Set(scope, path)
    lastEdit = false
    ns.Workspace.News()
    if scope == "UnitFrames" and type(path) == "string" and path:find("^colors%.") then WPv.Restyle() end
end

-- The picked class token, or nil for the player's own.
local function picked(s)
    local c = (s or state).class
    if c == WPv.OWN then return nil end
    return c
end
WPv.Picked = picked

local function nameOf(token)
    for _, c in ipairs(WPv.CLASSES) do
        if c[1] == token then return c[2] end
    end
end
WPv.ClassName = nameOf

-- The player's own class, read as this file loads, so drawing a preview asks the game nothing.
local ownClass = ns.Player and ns.Player.OwnClass()
function WPv.OwnClass() return ownClass end

-- The character being played, for a sample's own row or line: first, last (nil without one), name (the two), level, race, class (its word),
-- token, and health and most, which may be secret: for a text's setter only. What the game does not say has a stand-in.
function WPv.Me()
    local D = ns.Daylight
    local first, last = D.FullName("player")
    local function read(name, fallback, i)
        local v = select(i or 1, D.Read(name, "player"))
        if type(v) == "nil" or issecretvalue and issecretvalue(v) then return fallback end
        return v
    end
    first = first or "Pinno"
    local token = ownClass or "SHAMAN"
    return { first = first, last = last, name = last and first .. " " .. last or first, level = read("UnitLevel", 60), race = read("UnitRace", "Orc"),
        class = read("UnitClass", nameOf(token)), token = token, health = D.Read("UnitHealth", "player"), most = D.Read("UnitHealthMax", "player") }
end

local listeners = {}

-- fn(kind) hears each input: "scene", "class", "unit", "health", "form", "scale", "look", "hit" or "heal".
function WPv.OnInput(fn) listeners[#listeners + 1] = fn end

local function told(kind)
    for _, fn in ipairs(listeners) do fn(kind) end
end

function WPv.SetScene(v)
    for _, s in ipairs(WPv.SCENES) do
        if s[1] == v and v ~= state.scene then
            state.scene = v
            return told("scene")
        end
    end
end

function WPv.SetClass(v)
    if v == state.class then return end
    if v ~= WPv.OWN and not nameOf(v) then return end
    state.class = v
    classStamp = classStamp + 1
    told("class")
end

local function setter(key, list)
    return function(v)
        if v == state[key] then return end
        for _, c in ipairs(list) do
            if c[1] == v then
                state[key] = v
                classStamp = classStamp + 1
                return told("unit")
            end
        end
    end
end
WPv.SetType, WPv.SetReaction, WPv.SetRank = setter("type", WPv.TYPES), setter("reaction", WPv.REACTIONS), setter("rank", WPv.RANKS)

-- Something a preview reads changed in the game: the open one is drawn again.
function WPv.Again(kind)
    if ns.Workspace and ns.Workspace.IsOpen() then told(kind) end
end

-- Runs f on the next frame, once however often key is asked for till then, and never once Settings has closed.
local soon = {}
function WPv.Soon(key, f)
    if soon[key] or not (ns.Workspace and ns.Workspace.IsOpen()) then return end
    soon[key] = C_Timer.NewTimer(0, function()
        soon[key] = nil
        f()
    end)
end

local function dropSoon()
    for key, timer in pairs(soon) do
        timer:Cancel()
        soon[key] = nil
    end
end

-- What the preview on stage (WPv.NewStage) draws from changed where no setting is told of: if it shows, it is
-- drawn again on the next frame, once however many changes came. Any other page's preview is drawn as its page opens.
function WPv.LookChanged(stage)
    if stage.host and stage.host:IsVisible() then
        WPv.Soon("look", function() WPv.Again("look") end)
    elseif ns.Workspace then
        ns.Workspace.News()
    end
end

local stages = {}      -- every WPv.NewStage
local held = {}        -- every WPv.WhileOpen

-- What a preview follows while Settings shows: start() runs as it opens, before a preview is drawn, and stop() as it
-- closes, so nothing of a preview's hears the game or Daylight UI with Settings closed.
function WPv.WhileOpen(start, stop) held[#held + 1] = { start, stop } end

-- Settings shows or closes: the form the player's own druid is in (Player.Form) is followed while it shows, and
-- the movers of the previews drawn. A class picked in the column has no part in it.
function WPv.Watch(on)
    for _, h in ipairs(held) do
        if (h.on == true) ~= on then
            h.on = on
            ns.Daylight.Run(h[on and 1 or 2])
        end
    end
    for _, s in ipairs(on and {} or stages) do s.Rest() end
    if not on then dropSoon() end
    if ownClass == "DRUID" then ns.Player.WatchForm(on and function() WPv.Again("form") end or nil) end
end

-- That form: "cat", "bear" or "caster", as any other class is.
function WPv.OwnForm() return ns.Player and ns.Player.Form() or "caster" end

-- The form of the druid a page shows. A Druid picked on it stands in caster form.
function WPv.Form(classPage)
    if classPage and picked() then return "caster" end
    return WPv.OwnForm()
end

function WPv.SetHealth(v)
    for _, s in ipairs(WPv.STATES) do
        if s[1] == v then
            state.health, state.hp = v, s[3]
            return told("health")
        end
    end
end

function WPv.Hit()
    state.hp = max(0, state.hp - WPv.STEP)
    told("hit")
end

function WPv.Heal()
    state.hp = min(100, state.hp + WPv.STEP)
    told("heal")
end

-- == Fixtures ==

-- Each bound fixture's own values, the ones the inputs stand in for.
local own = setmetatable({}, { __mode = "k" })

-- A curve read at share p, as the client's UnitHealthPercent(unit, true, curve) answers.
local function percent(p, curve)
    if type(curve) == "table" or type(curve) == "userdata" then
        if curve.Evaluate then return curve:Evaluate(p / 100) end
        return nil
    end
    return p
end

local REACTION = {}
for _, r in ipairs(WPv.REACTIONS) do REACTION[r[1]] = r.unit end

-- What an NPC has in place of a player fixture's own values: Study 029's specimen, its name, a boss's level hidden
-- as the game hides it. Its class art stands for the game's picture of it (Portrait.Fallback).
-- Its rank and reaction are the inputs s'.
local function npcOf(s)
    return {
        UnitIsPlayer = false, UnitName = "Dark Iron Sapper", UnitLastName = false, portraitClass = "MAGE", portraitOwn = false,
        UnitLevel = function() return s.rank == "worldboss" and -1 or 58 end,
        UnitClassification = function() return s.rank end,
        UnitCreatureType = function() return "Humanoid", 7 end,
        UnitIsTapDenied = function() return s.reaction == "tapped" end,
        UnitReaction = function() return REACTION[s.reaction] end,
    }
end
WPv.NPC = npcOf(state)
local NPC_POWER = { 1, "RAGE", 30, 100 }

-- Makes fixture fx (Player.New's fixture table) read its health from the preview's state, its missing
-- health and its power's share from what it holds, and, with o.class, its class, portrait and
-- resource from the picked class. On "Your class" the portrait is the player's own, as the live
-- frame draws it (portraitOwn, Portrait.Token), the resource the player's class's, and the class
-- fx's own UnitClass, else the instance's own read. o.type: fx, a player, also stands for the NPC, and its page
-- starts with this type. o.hp: its health in percent, whatever is picked. o.fixed: it stays at what the inputs start with, whatever is picked. fx keeps its other
-- values. Returns fx.
function WPv.Bind(fx, o)
    o = o or {}
    local state = o.fixed and DEFAULT or state
    local mine = { health = fx.UnitHealth, most = fx.UnitHealthMax, portrait = fx.portraitClass,
        powerType = fx.UnitPowerType, power = fx.UnitPower, powerMax = fx.UnitPowerMax, class = o.class,
        unitClass = fx.UnitClass, person = {} }
    own[fx] = mine
    local most = type(mine.most) == "number" and mine.most or 10000
    local function hp() return o.hp or state.hp end
    fx.UnitHealth = function() return floor(most * hp() / 100 + 0.5) end
    fx.UnitHealthPercent = function(_, _, curve) return percent(hp(), curve) end
    fx.UnitHealthMissing = function() return most - fx.UnitHealth() end
    local heals, shield = fx.UnitGetIncomingHeals, fx.UnitGetTotalAbsorbs
    if type(heals) == "number" or type(shield) == "number" then
        fx.healCalculator = WPv.HealCalculator({ others = heals, shield = shield }, fx.UnitHealth, function() return most end)
    end
    local function held(v, ...)
        if type(v) == "function" then return v(...) end
        return v
    end
    if fx.castCost then
        fx.SpellCost = function() return held(fx.UnitPowerMax) * fx.castCost end
    end
    if mine.power ~= nil and mine.powerMax ~= nil then
        fx.UnitPowerPercent = function(u, kind, _, curve)
            return percent(held(fx.UnitPower, u, kind) / held(fx.UnitPowerMax, u, kind) * 100, curve)
        end
    end
    if not o.class then return fx end

    -- Through __index, so an unpicked class leaves fx's own UnitClass, or the instance's own
    -- read, in place.
    local NPC, person = o.fixed and npcOf(state) or WPv.NPC, mine.person
    local function npc() return (state.type or o.type) == "npc" end
    fx.portraitClass, fx.UnitClass = nil, nil
    if o.type then
        for k in pairs(NPC) do person[k], fx[k] = fx[k], nil end
    end
    setmetatable(fx, { __index = function(_, k)
        if o.type then
            if npc() then return NPC[k] end
            if person[k] ~= nil then return person[k] end
        end
        local c = picked(state)
        if k == "portraitClass" then return c or mine.portrait end
        if k == "portraitOwn" then return c == nil end
        if k == "UnitClass" then
            if c then return function() return nameOf(c), c end end
            return mine.unitClass
        end
    end })
    local function resource()
        if o.type and npc() then return NPC_POWER end
        local c = picked(state)
        if c then return WPv.RESOURCE[c] or MANA end
        if o.other then return nil end
        return WPv.RESOURCE[ownClass] or WPv.FORM[WPv.Form(true)]
    end
    fx.UnitPowerType = function(...)
        local r = resource()
        if r then return r[1], r[2] end
        return held(mine.powerType, ...)
    end
    fx.UnitPower = function(...)
        local r = resource()
        if r and r[3] then return r[3] end
        return held(mine.power, ...)
    end
    fx.UnitPowerMax = function(...)
        local r = resource()
        if r and r[4] then return r[4] end
        return held(mine.powerMax, ...)
    end
    return fx
end

-- A fixture's healCalculator: the client's heal prediction calculator (UnitHealPredictionCalculator) for amounts
-- { mine, others, absorb, shield }, in the modes Player.lua sets on the live one. A heal absorb eats heals first, heals
-- stop at the missing health and the overflow over it, and a shield at what the heals leave missing. health() and
-- most() are the fixture's.
function WPv.HealCalculator(amounts, health, most)
    local calc = {}
    local mine, all = amounts.mine or 0, (amounts.mine or 0) + (amounts.others or 0)
    local absorb = amounts.absorb or 0
    local eaten = min(all, absorb)
    local function incoming() return min(all - eaten, max(0, most() - health()) + (calc.overflow - 1) * most()) end
    function calc:GetIncomingHeals()
        local fits = incoming()
        local yours = min(mine, fits)
        return fits, yours, fits - yours, all - eaten > fits
    end
    function calc:GetDamageAbsorbs()
        local shield, room = amounts.shield or 0, max(0, most() - health() - incoming())
        return min(shield, room), shield > room
    end
    function calc:GetHealAbsorbs() return min(absorb - eaten, health()) end
    return function(overflow)
        calc.overflow = overflow
        return calc
    end
end

-- A fresh unbound copy of a bound fixture's values, for another preview instance.
function WPv.Copy(fx)
    local mine = own[fx]
    local c = {}
    for k, v in next, fx do c[k] = v end
    if mine then
        c.UnitHealth, c.UnitHealthMax, c.portraitClass = mine.health, mine.most, mine.portrait
        c.UnitPowerType, c.UnitPower, c.UnitPowerMax = mine.powerType, mine.power, mine.powerMax
        c.UnitClass = mine.unitClass
        for k, v in pairs(mine.person) do c[k] = v end
    end
    return c
end

-- == Fit (D15) ==
--
-- A preview that draws past the world less its inset is shown smaller, as a preview only. The
-- window gives the world a scale f, never above 1, and the preview lays out at s * f, so its
-- edges snap to whole px at its own scale. A preview of a live frame or surface lays out at the live
-- scale instead (WPv.NewStage) and is then shown f times its size. Each takes its place through WPv.Place,
-- which centers its body and its overhang (what it draws past its body: bloom, portrait, crest,
-- status icons) on whole px, and notes the frame for the window's fit. A preview that lays
-- itself out to the world (Chat, Typography) never calls Place and stays at 1.

WPv.FIT_MIN = 0.001      -- one step of the fit, so the largest preview still fits whole
WPv.APART = 8          -- px between what two parts of one preview draw

local NONE = { l = 0, r = 0, t = 0, b = 0 }
local fit = { W = 0, H = 0, f = 1, over = {}, at = {}, drawn = {} }

-- Turns to the preview last drawn into a world W x H px at scale f. over, at and drawn are its
-- own: each frame's overhang (l, r, t, b in px at scale 1), its last place, and the frames its
-- last draw placed.
function WPv.FitOn(W, H, f, over, at, drawn)
    fit.W, fit.H, fit.f, fit.over, fit.at, fit.drawn = W, H, f, over, at, drawn or fit.drawn
end

-- Starts a draw of it. refit: only the scale changed since its last draw.
function WPv.FitBegin(W, H, f, over, at, drawn, refit)
    WPv.FitOn(W, H, f, over, at, drawn)
    fit.refit = refit == true
    local d = fit.drawn
    for i = #d, 1, -1 do d[i] = nil end
end

-- Whether only the scale changed since the last draw, so a preview need not read its settings again.
function WPv.Refit() return fit.refit end

-- Whether the draw going on will be made again at another scale, from the frames placed so far.
function WPv.FitAsk(fn) fit.again = fn end
function WPv.FitAgain() return fit.again ~= nil and fit.again() ~= nil end

local function place(root, world, bw, bh)
    local o, f = fit.over[root] or NONE, fit.f
    local ol, orr, ot, ob = o.l * f, o.r * f, o.t * f, o.b * f
    local x = floor((fit.W - bw - ol - orr) / 2 + ol + 0.5)
    local y = floor((fit.H - bh - ot - ob) / 2 + ot + 0.5)
    local last, px = fit.at[root], Geometry.Px(root, 1)
    if last and last[1] == x and last[2] == y and last[3] == f and last[4] == world and last[5] == px then return end
    fit.at[root] = { x, y, f, world, px }
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", world, "TOPLEFT", Geometry.Px(root, x), -Geometry.Px(root, y))
end

-- Places preview frame root, bw x bh px, in world: what it draws centered, its top left on whole
-- px. axes "x" fits its width only, for a preview whose height follows the world's. beside: frames
-- that hang from root in the same world, measured with it. settle(): run before root is measured, answers its
-- size again.
function WPv.Place(root, world, bw, bh, axes, beside, settle)
    place(root, world, bw, bh)
    local d = fit.drawn
    d[#d + 1] = { root = root, world = world, w = bw, h = bh, axes = axes, beside = beside, settle = settle }
end

-- The world's height for a preview h px tall at the live scale, so it is shown at its own size where the
-- column has the room: its inset, and round it px for what is drawn past its body.
function WPv.Tall(h, round, s) return h + 2 * round + 2 * Layout.Px(WPv.COLUMN.inset, s) end

-- Measures what each placed frame draws past its body (Geometry.Drawn) and places it again
-- around it. A frame that can't be measured keeps the overhang it had. False, with nothing changed, while a bar's
-- fill has no place yet (Geometry.Unplaced), unless trust is set.
function WPv.FitMeasure(trust)
    local f = fit.f
    for _, d in ipairs(trust and NONE or fit.drawn) do
        if Geometry.Unplaced(d.root) then return false end
        for _, frame in ipairs(d.beside or NONE) do if Geometry.Unplaced(frame) then return false end end
    end
    for _, d in ipairs(fit.drawn) do
        if d.settle then d.w, d.h = d.settle() end
        local l, r, t, b = Geometry.Drawn(d.root)
        for _, frame in ipairs(d.beside or NONE) do
            local fl, fr, ft, fb = Geometry.Drawn(frame)
            if l and fl then
                l, r, t, b = min(l, fl), max(r, fr), max(t, ft), min(b, fb)
            elseif fl then
                l, r, t, b = fl, fr, ft, fb
            end
        end
        local rl, rr, rt, rb = Geometry.ScreenRect(d.root)
        if l and rl then
            fit.over[d.root] = { l = max(0, rl - l) / f, r = max(0, r - rr) / f, t = max(0, t - rt) / f, b = max(0, rb - b) / f }
            place(d.root, d.world, d.w, d.h)
        end
    end
    return true
end

-- The scale to draw at next so every placed frame fits aw x ah px whole: at most ceil (1 when
-- nil), at least FIT_MIN, down to a thousandth, and whether a frame overflows at the scale it
-- has now. A body snapped to whole px is at least (w - 0.5) / f px at scale 1, so the guess may
-- grow; one that overflows shrinks to fit what is drawn now. Nil when nothing was placed. Third, the guess before it
-- is rounded and held to ceil: the smaller, the more room the preview needs.
function WPv.FitScale(aw, ah, ceil)
    local f, guess, spill = fit.f, nil, false
    local function axis(size, o1, o2, room)
        local body = max(0, size - 0.5) / f + o1 + o2
        local k = body > 0 and room / body or 1
        local now = size + (o1 + o2) * f
        if now > room + 1e-6 then
            spill = true
            k = min(k, f * room / now)
        end
        return k
    end
    for _, d in ipairs(fit.drawn) do
        local o = fit.over[d.root] or NONE
        local k = axis(d.w, o.l, o.r, aw)
        if d.axes ~= "x" then k = min(k, axis(d.h, o.t, o.b, ah)) end
        guess = min(guess or k, k)
    end
    if not guess then return nil, false end
    return max(WPv.FIT_MIN, min(ceil or 1, floor(guess * 1000 + 1e-6) / 1000)), spill, guess
end

-- The world took scale f: each frame placed in it goes back to its px, so it never draws from
-- a spot the scale moved it to (a unit frame reads its grid origin from its spot).
function WPv.FitRescale(at, f)
    for root, a in pairs(at) do
        a[3], a[5] = f, Geometry.Px(root, 1)
        root:ClearAllPoints()
        root:SetPoint("TOPLEFT", a[4], "TOPLEFT", Geometry.Px(root, a[1]), -Geometry.Px(root, a[2]))
    end
end

-- == The stage ==
--
-- A preview is laid out at the scale its live frame has on the screen, so all it rounds to whole px falls
-- where the live frame's does. The finished picture is then shown at that scale times the world's fit
-- (D15 option C). Every preview of a live frame or surface goes through here.

local function none() end

-- movers: the movers whose scales the preview draws from, its live frame's first; nil for one that lays out
-- at the world's own scale. applied: movers are Daylight UI's own ({} for a surface on none), and the draw gives
-- its parts their scales as Daylight UI does, General's in them; the stage then has the screen's scale, so each
-- counts once. The stage's host takes the place the window gives the preview, in whole px at any scale. Its
-- frame, in the host's corner, holds what the preview draws.
function WPv.NewStage(movers, applied)
    local s = {}
    local scaleOf = applied and ns.Daylight.Mover.Scale or Layout.MoverScale
    local inside = false
    local saw = {}         -- mover -> the scale it had as the last draw began
    local watches          -- the movers' watches, while Settings shows

    -- The live frame's scale on the screen.
    local function live() return movers and (applied and 1 or saw[movers[1]]) or nil end

    local function shown(f)
        if not movers then return end
        local k = live() / Layout.Scale(s.host) * f
        if s.frame:GetScale() ~= k then s.frame:SetScale(k) end
    end

    -- Runs fn(...) with the preview at its live frame's scale, and answers what it does. All that measures
    -- or places the preview's parts runs here.
    function s.At(fn, ...)
        if inside or not s.host then return fn(...) end
        inside = true
        shown(1)
        Layout.Staged(live())
        local _, a, b = ns.Daylight.Run(fn, ...)
        Layout.Staged(nil)
        shown(s.world:GetScale())
        inside = false
        return a, b
    end

    -- Whether a mover has another scale than the last draw had.
    local function stale()
        for _, key in ipairs(movers) do
            if saw[key] ~= scaleOf(key) then return true end
        end
        return false
    end

    -- The open preview is drawn again once a mover it draws from has another scale (unlock mode, General's
    -- scale), unless its page did so already (the Scale control). Movers scaled together draw it once.
    local function follow()
        local function check()
            if s.host:IsVisible() and stale() then WPv.Again("scale") end
        end
        watches = {}
        for i, key in ipairs(movers) do
            watches[i] = Layout.Watch(not applied and key or nil, function()
                if stale() then WPv.Soon(s, check) end
            end)
        end
    end

    -- Settings closed: nothing watches until the next draw.
    function s.Rest()
        for _, w in ipairs(watches or NONE) do Layout.Unwatch(w) end
        watches = nil
    end
    stages[#stages + 1] = s

    -- A mover's scale next to the live frame's, and all of them as one string, as the draw began.
    function s.Part(key) return saw[key] / saw[movers[1]] end
    function s.Scales() return s.scales end

    -- Starts a draw into world.
    function s.Show(world)
        if not s.host then
            s.host = CreateFrame("Frame", nil, world)
            s.host:SetPoint("TOPLEFT", world, "TOPLEFT", 0, 0)
            s.host:SetSize(1, 1)
            ns.Daylight.ShownShrunk(s.host)
            s.frame = CreateFrame("Frame", nil, s.host)
            s.frame:SetFrameLevel(s.host:GetFrameLevel() + 1 + ns.Layers.ROOM)        -- a piece on a layer behind it stays over the page
            s.frame:SetPoint("TOPLEFT", s.host, "TOPLEFT", 0, 0)
            s.frame:SetSize(1, 1)
        elseif s.host:GetParent() ~= world then
            s.host:SetParent(world)
        end
        if movers and not watches then follow() end
        s.world = world
        s.host:Show()
        if not movers then return end
        s.scales = ""
        for _, key in ipairs(movers) do
            saw[key] = scaleOf(key)
            s.scales = s.scales .. saw[key] .. ":"
        end
    end

    -- The frame w x h px, for a preview that hangs from another corner than the top left.
    local function fill(w, h) s.frame:SetSize(Geometry.Px(s.frame, w), Geometry.Px(s.frame, h)) end

    -- == Several in one preview ==
    --
    -- Parts one under another, no part over what the one before it draws, however far a setting moves a piece of
    -- it. What each draws past its body is measured with the preview (WPv.FitMeasure), and kept for its next draw.

    local pile, past, wants

    -- The parts at their places, and the size of them all in px.
    local function stand()
        local wide, y = 1, 0
        for i, p in ipairs(pile) do
            local o = past[p.frame] or NONE
            if i > 1 then
                local last = past[pile[i - 1].frame] or NONE
                y = y + floor(max(wants, last.b + o.t + WPv.APART) + 0.5)
            end
            p.frame:ClearAllPoints()
            p.frame:SetPoint(p.point, s.frame, p.point, 0, -Geometry.Px(p.frame, y))
            wide, y = max(wide, floor(p.w + 0.5)), y + floor(p.h + 0.5)
        end
        return wide, y
    end

    -- parts: { { frame, w, h in px, point = the corner it hangs from (TOPLEFT when nil) }, ... }, top to bottom, each at
    -- least apart px under the one before. Returns the size of them all.
    function s.Stack(parts, apart)
        past, pile, wants = past or {}, parts, apart
        for _, p in ipairs(parts) do p.point = p.point or "TOPLEFT" end
        return stand()
    end

    -- Measures what each part draws past its body, and places them again.
    local function settle()
        local f = s.world:GetScale()
        for _, p in ipairs(pile) do
            local _, _, t, b = Geometry.Drawn(p.frame)
            local _, _, top, bottom = Geometry.ScreenRect(p.frame)
            if t and top then past[p.frame] = { t = max(0, t - top) / f, b = max(0, bottom - b) / f } end
        end
        s.w, s.h = s.At(stand)
        return s.Fitted()
    end

    -- The preview now drawn is w x h px at the scale it was laid out at: its place in the world.
    local wide, tall, at, screen
    function s.Fitted()
        local w, h = s.w, s.h
        local now = applied and UIParent:GetEffectiveScale()
        if wide ~= w or tall ~= h or at ~= s.scales or screen ~= now then
            wide, tall, at, screen = w, h, s.scales, now
            s.At(fill, w, h)
        end
        local f = movers and s.world:GetScale() or 1
        w, h = floor(w * f + 0.5), floor(h * f + 0.5)
        s.host:SetSize(Geometry.Px(s.host, w), Geometry.Px(s.host, h))
        return w, h
    end
    function s.Place(w, h)
        s.w, s.h = w, h
        w, h = s.Fitted()
        WPv.Place(s.host, s.world, w, h, nil, nil, pile and #pile > 1 and settle or nil)
    end

    -- Draws the preview into world: lay(...) lays it out and answers its size in px, false when it cannot be
    -- drawn. Another fit alone changes nothing that was laid out at the live scale: it is shown at the new one.
    function s.Draw(world, lay, ...)
        local was = s.scales
        s.Show(world)
        if fit.refit and movers and s.w and s.scales == was then
            s.At(none)
        else
            local w, h = s.At(lay, ...)
            if w == false then
                s.w = nil
                return s.host:Hide()
            end
            if w then s.w, s.h = w, h end
        end
        if s.w then s.Place(s.w, s.h) end
    end
    return s
end

-- == Preview instances ==
--
-- Each preview instance p (Player.New) has a stage, p.stage, that holds its frame and all that stands beside
-- it. p.opts.movers are the stage's.

-- Lays p out on its stage, and answers its size in px.
local function layOut(p, key)
    local f, stage = p.Frame(), p.stage.frame
    if f then
        f.frame:Show()
        if p.previewStamp ~= classStamp then
            p.previewStamp = classStamp
            if p.Colors then p.Colors() end
        end
        if key and p.Redraw then p.Redraw(key) else p.Layout() end
    else
        p.Build(stage)
        f = p.Frame()
        f.frame:ClearAllPoints()
        f.frame:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
        p.Start(stage)
        p.previewStamp = classStamp
    end
    return Geometry.SizePx(f.frame)
end
WPv.LayOut = layOut

-- Draws preview instance p into world frame at its own size, on its stage: built
-- on first use, then laid out again, which reads the fixture again. With key (a held slider's,
-- Workspace.HeldKey) it draws that key's change alone, as the live frame does. A change of class or of
-- Daylight UI's style since its last draw reads its colors again.
function WPv.DrawInstance(p, frame, key)
    local stage = p.stage or WPv.NewStage(p.opts.movers)
    p.stage = stage
    stage.Draw(frame, layOut, p, key)
end

-- Hit or Heal flashes preview instance p as its own setting says (Player I.Flash).
function WPv.Flash(p, kind)
    if not (p and p.Flash and (kind == "hit" or kind == "heal")) then return end
    local what = kind == "hit" and "WOUND" or "HEAL"
    if p.stage then p.stage.At(p.Flash, what) else p.Flash(what) end
end

-- == The preview's room and its inputs ==

-- world: the height asked for a preview that names none, inset: the room a default preview keeps from its edge. In px at scale 1.
WPv.COLUMN = { world = 271, inset = 12 }

-- The inputs (Study 091 A): in the slanted panel beside the preview, or under Preview options in a small window (width px wide there). They
-- stand in one column whose left side follows the panel's slant. In px at scale 1: heading the middle of "Live preview", top the first
-- row's top, pitch from one row of buttons to the next, field from one field to the next, after the gap under the buttons, gap between two
-- buttons, label from a field's name to the field, left and right the room at the sides, note the room over the text and foot under it.
WPv.INPUTS = { width = 340, heading = 23, top = 47, pitch = 38, field = 41, after = 5, gap = 5, label = 12, left = 13, right = 16, note = 9,
    foot = 12 }

WPv.LABEL = { class = "Class", type = "Target type", reaction = "Reaction", rank = "Rank", scene = "Scene" }

local classChoices = { { WPv.OWN, "Your class" } }
for _, c in ipairs(WPv.CLASSES) do classChoices[#classChoices + 1] = c end
local sceneChoices, stateChoices = {}, {}
for _, s in ipairs(WPv.SCENES) do sceneChoices[#sceneChoices + 1] = { s[1], s[2] } end
for _, s in ipairs(WPv.STATES) do stateChoices[#stateChoices + 1] = { s[1], s[2] } end

local function choicesOf(list) return function() return list end end

-- The fields a page's inputs o stand in now, top to bottom, and the most they take whatever Target type is picked.
local function fieldsOf(o)
    local out, most = {}, o.class and 2 or 1
    if o.type then
        out[1], most = "type", o.rank and 4 or 3
        if WPv.Type(o.type) == "npc" then
            out[2], out[3] = "reaction", o.rank and "rank" or nil
        elseif o.class then
            out[2] = "class"
        end
    elseif o.class then
        out[1] = "class"
    end
    out[#out + 1] = "scene"
    return out, most
end

-- What the inputs o say of the preview: a WPv.NOTE by its name or their own words, then desc.
local function noteOf(o)
    local text = WPv.NOTE[o.note or (o.states and "unit") or "native"] or o.note
    return o.desc and text .. " " .. o.desc or text
end

-- The inputs on parent. The o of Layout and Need are the page's (Workspace.PreviewOf): class, type (the Target type the page starts with:
-- an NPC has a Reaction, and with rank its Rank, in place of Class), states (Full, Combat and Low, Hit and Heal), note (a WPv.NOTE name),
-- desc (one more line) and parts (what a click opens, WorkspaceReveal.lua). Every page has Scene.
function WPv.Column(parent)
    local frame = CreateFrame("Frame", nil, parent)
    local col, measured = { frame = frame, labels = {} }, {}
    col.title = Render.Text(frame, "GameFontHighlight", Style.SHELL.text)
    col.title:SetText("Live preview")
    for _, name in ipairs({ "note", "hint" }) do
        local fs = Render.Text(frame, "GameFontHighlightSmall", Style.SHELL.muted)
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetWordWrap(true)
        col[name] = fs
    end
    col.hint:SetText(WPv.NOTE.parts)
    col.health = Controls.Seal(frame, { label = "Health", bare = true, boxes = WPv.INPUTS.gap, choices = choicesOf(stateChoices),
        get = WPv.Health, set = WPv.SetHealth })
    col.hit = Controls.Button(frame, { label = "Hit", run = function() WPv.Hit() end })
    col.heal = Controls.Button(frame, { label = "Heal", run = function() WPv.Heal() end })

    -- A field: its control, and its name as col.labels[name].
    local function input(name, make, choices, get, set)
        local label = Render.Text(frame, "GameFontHighlightSmall", Style.SHELL.text)
        label:SetText(WPv.LABEL[name])
        col.labels[name] = label
        col[name] = make(frame, { label = WPv.LABEL[name], bare = true, boxed = true, boxes = WPv.INPUTS.gap,
            choices = choicesOf(choices), get = get, set = set })
    end
    input("scene", Controls.Dropdown, sceneChoices, WPv.Scene, WPv.SetScene)
    input("class", Controls.Dropdown, classChoices, WPv.Class, WPv.SetClass)
    input("type", Controls.Seal, WPv.TYPES, function() return WPv.Type(col.laid and col.laid.o.type) end, WPv.SetType)
    input("reaction", Controls.Dropdown, WPv.REACTIONS, WPv.Reaction, WPv.SetReaction)
    input("rank", Controls.Dropdown, WPv.RANKS, WPv.Rank, WPv.SetRank)
    col.all = { col.scene, col.health, col.hit, col.heal, col.type, col.class, col.reaction, col.rank }

    -- The px text fs takes down, wrapped in w px, its font set.
    local function tall(fs, w, s)
        local unit, N = Geometry.Px(frame, 1), Style.SHELL.note
        local wide = unit > 0 and (fs:GetUnboundedStringWidth() or 0) / unit or 0
        return max(1, math.ceil(wide / (w * N.fill))) * Layout.Px(N.line, s)
    end

    -- Sets the text under the fields for inputs o. Returns the px it takes in w px, with the room over and under it.
    local function words(o, w, s, font)
        local I = WPv.INPUTS
        Render.Font(col.note, font, Layout.Px(Style.KIT.small, s))
        Render.Font(col.hint, font, Layout.Px(Style.KIT.small, s))
        col.note:SetText(noteOf(o))
        col.noteH = tall(col.note, w, s)
        col.hintH = o.parts and tall(col.hint, w, s) or 0
        return Layout.Px(I.note, s) + col.noteH + col.hintH + Layout.Px(I.foot, s)
    end

    -- Where the first field stands, and the px the text has across in a panel w px wide that leans lean px.
    local function places(o, w, s, lean)
        local I = WPv.INPUTS
        local y = Layout.Px(I.top, s) + (o.states and 2 * Layout.Px(I.pitch, s) + Layout.Px(I.after, s) or 0)
        return y, max(1, w - lean - Layout.Px(I.left, s) - Layout.Px(I.right, s))
    end

    -- The least height for inputs o, whatever Target type is picked, in a panel w px wide that leans lean px.
    function col:Need(w, s, o, font, lean)
        local y, across = places(o, w, s, lean)
        local _, most = fieldsOf(o)
        local fields = y + most * Layout.Px(WPv.INPUTS.field, s)

        -- The text is measured once for its words, font and width: a held grip asks each frame.

        local key = table.concat({ noteOf(o), tostring(o.parts ~= nil), across, s, tostring(Media.FontFile(font)), Geometry.Px(frame, 1) }, "|")
        if not measured[key] then
            measured[key] = words(o, across, s, font)
            if self.laid then words(self.laid.o, self.laid.across, self.laid.s, self.laid.font) end
        end
        return fields + measured[key]
    end

    -- How far right of its left inset a row y px down stands in a panel high px tall that leans lean px.
    local function slant(y, high, lean) return max(0, floor(lean * (1 - y / high))) end

    -- The panel's side slants anew as it grows (a grip drag step): moves each row that no longer stands by it, at the width it has. The
    -- layout on release fits the widths.
    function col:Follow(high)
        local l = self.laid
        for _, row in ipairs(l.rows) do
            local x = slant(row.y, high, l.lean)
            if x ~= row.x then
                row.x = x
                row.put(x + Layout.Px(WPv.INPUTS.left, l.s), true)
            end
        end
    end

    -- Lays control c out w px wide at x, y at scale s. live: only moves it there, as it was laid out.
    local function stand(c, x, y, w, s, live)
        if not live then
            c:Layout(x, y, w, s, Layout.Px(Style.KIT.control, s))
            c.stood = w
            return
        end
        c.frame:ClearAllPoints()
        Geometry.At(c.frame, frame, x, y, c.stood, Layout.Px(Style.KIT.control, s))
    end

    -- Lays the inputs o out in a panel w by high px at local scale s whose left side stands lean px further in at its top than at its foot.
    -- Returns the height they take. The window places col.frame.
    function col:Layout(w, s, o, font, high, lean)
        local K, I = Style.KIT, WPv.INPUTS
        local P = function(n) return Layout.Px(n, s) end
        local unit, right, cp = Geometry.Px(frame, 1), w - P(I.right), P(K.control)
        local rows = {}

        -- Puts what stands y px down in its place: put(x, live) places it with its left end at x.

        local function row(y, put)
            local x = slant(y, high, lean)
            rows[#rows + 1] = { y = y, x = x, put = put }
            put(x + P(I.left))
        end
        local y, across = places(o, w, s, lean)
        self.laid = { w = w, s = s, o = o, font = font, high = high, lean = lean, across = across, rows = rows }
        for _, c in ipairs(self.all) do c.font = font end

        local mid = P(I.heading)
        Render.Font(self.title, Media.HeadingKey(), P(K.heading))
        row(mid, function(x)
            self.title:ClearAllPoints()
            self.title:SetPoint("LEFT", frame, "TOPLEFT", x * unit, -mid * unit)
        end)

        for _, c in ipairs({ self.health, self.hit, self.heal }) do ns.Passage.Frame(c.frame, o.states == true) end
        if o.states then
            local top, gap = P(I.top), P(I.gap)
            local under = top + P(I.pitch)
            row(top, function(x, live) stand(self.health, x, top, right - x, s, live) end)
            row(under, function(x, live)
                local half = live and self.hit.stood or floor((right - x - gap) / 2)
                stand(self.hit, x, under, half, s, live)
                stand(self.heal, x + half + gap, under, right - x - half - gap, s, live)
            end)
        end

        -- The fields start on one slant, past the widest name.

        local fields, stands, widest = fieldsOf(o), {}, 0
        for _, name in ipairs(fields) do
            local label = self.labels[name]
            stands[name] = true
            Render.Font(label, font, P(K.text))
            widest = max(widest, unit > 0 and math.ceil((label:GetUnboundedStringWidth() or 0) / unit) or 0)
        end
        for name, label in pairs(self.labels) do
            ns.Passage.Frame(label, stands[name] == true)
            ns.Passage.Frame(self[name].frame, stands[name] == true)
        end
        for _, name in ipairs(fields) do
            local label, at = self.labels[name], y
            row(at, function(x, live)
                label:ClearAllPoints()
                label:SetPoint("LEFT", frame, "TOPLEFT", x * unit, -(at + cp / 2) * unit)
                local fx = x + widest + P(I.label)
                stand(self[name], fx, at, max(1, right - fx), s, live)
            end)
            y = y + P(I.field)
        end

        local text = words(o, across, s, font)
        ns.Passage.Frame(self.hint, o.parts ~= nil)
        local ny = y + P(I.note)
        for _, part in ipairs({ { self.note, self.noteH }, { self.hint, self.hintH } }) do
            local at = ny
            row(at, function(x)
                part[1]:ClearAllPoints()
                part[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", x * unit, -at * unit)
            end)
            part[1]:SetWidth(across * unit)
            part[1]:SetHeight(part[2] * unit)
            ny = ny + part[2]
        end
        return y + text
    end

    -- Every shown input shows its value again, with the fields of the type now picked.
    function col:Refresh()
        local l = self.laid
        if l and l.o.type then self:Layout(l.w, l.s, l.o, l.font, l.high, l.lean) end
        for _, c in ipairs(self.all) do
            if c.frame:IsShown() then c:Refresh() end
        end
    end

    return col
end

-- == Global appearance specimens ==

-- Typography: a window sample in the shared text (059-J globalSpecimen Typography): a title in the accent, a
-- name, a line of body text, a muted one and a value. Each line: its text (nil: the character's own, typoMe), its font, its shared
-- size and color, and the section a click on it opens.
local typo
local TYPO = {
    { "title", "Character", Media.GENERAL_HEADING, "text.heading", nil, "heading" },
    { "name", nil, Media.GENERAL, "text.name", "text.color", "numbers" },
    { "body", "Your equipment and stats", Media.GENERAL, "text.body", "text.color", "body" },
    { "muted", nil, Media.GENERAL, "text.body", "text.muted", "body" },
    { "value", nil, Media.GENERAL_NUMBERS, "text.number", "text.value", "numbers" },
}

local function typoLines(frame)
    if typo and typo.parent == frame then return typo end
    local host = CreateFrame("Frame", nil, frame)
    typo = { parent = frame, host = host, view = Render.NewView(host, { id = "typo", on = host }) }
    for i, l in ipairs(TYPO) do
        typo[l[1]] = Render.Text(host, i == 1 and "GameFontHighlightLarge" or "GameFontHighlightSmall", Style.PANEL.text)
        if l[2] then typo[l[1]]:SetText(l[2]) end
    end
    return typo
end

local function typoMe(t)
    local me = WPv.Me()
    t.name:SetText(me.name)
    t.muted:SetText(ns.Daylight.Text("Level %d"):format(me.level) .. " · " .. me.race .. " " .. me.class)
    if type(me.health) == "nil" or type(me.most) == "nil" then return t.value:SetText("4,315 / 4,315") end
    t.value:SetFormattedText("%s / %s", BreakUpLargeNumbers(me.health), BreakUpLargeNumbers(me.most))
end

-- Adds the sample's lines that show section's settings ("body", "heading" or "numbers").
function WPv.TypographyParts(add, section)
    for _, l in ipairs(typo and TYPO or {}) do
        if l[6] == section then add(typo[l[1]]) end
    end
end

-- The sample's height (px) at local scale s, with the strip's margin.
function WPv.TypographyPx(s)
    local T = WPv.TYPE
    local P = function(n) return Layout.Px(n, s) end
    local h = 2 * P(T.pad) + (#TYPO - 1) * P(T.gap) + P(16)
    for _, l in ipairs(TYPO) do h = h + P(ns.Links.Global(l[4])) end
    return h
end

function WPv.Typography(frame, w, h, s)
    local t = typoLines(frame)
    typoMe(t)
    local T = WPv.TYPE
    local P = function(n) return Layout.Px(n, s) end
    local bw = max(1, floor(w * 0.9))
    local bh = WPv.TypographyPx(s) - P(16)
    local bx, by = floor((w - bw) / 2), max(0, floor((h - bh) / 2))
    t.host:ClearAllPoints()
    Geometry.At(t.host, frame, bx, by, bw, bh)
    t.host:Show()
    local ctx = Style.PanelContext()
    local list = {
        { key = "back", host = "typo", role = "body", layer = "BACKGROUND", sub = 0, x = 0, y = 0, w = bw, h = bh,
            alpha = 0.85, tint = { a = "body" } },
        { key = "top", host = "typo", role = "body", layer = "BORDER", sub = 0, x = 0, y = 0, w = bw, h = 1, alpha = 1, tint = { a = "rail" } },
        { key = "bottom", host = "typo", role = "body", layer = "BORDER", sub = 0, x = 0, y = bh - 1, w = bw, h = 1, alpha = 1, tint = { a = "rail" } },
        { key = "left", host = "typo", role = "body", layer = "BORDER", sub = 0, x = 0, y = 0, w = 1, h = bh, alpha = 1, tint = { a = "rail" } },
        { key = "right", host = "typo", role = "body", layer = "BORDER", sub = 0, x = bw - 1, y = 0, w = 1, h = bh, alpha = 1, tint = { a = "rail" } },
    }
    for i, it in ipairs(list) do ctx[i] = it end
    Render.Execute(t.view, ctx)
    local pad = P(T.pad)
    local y = pad
    local function line(fs, key, px, color)
        Render.Font(fs, key, px)
        Render.TextColor(fs, color)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", t.host, "TOPLEFT", Geometry.Px(t.host, pad), -Geometry.Px(t.host, y))
        fs:Show()
    end
    for _, l in ipairs(TYPO) do
        local px = P(ns.Links.Global(l[4]))
        line(t[l[1]], l[3], px, l[5] and ns.Links.Global(l[5]) or Style.AccentInk())
        y = y + px + P(T.gap)
    end
end

-- Unit frames: a player frame on a store of its own that is never saved and never written, so
-- every linked key reads the global value or the unit's default (Links stage), on the player's
-- fixture with the preview's inputs.
local sample, sampleStore

function WPv.Sample() return sample end

function WPv.UnitFrames(frame)
    local Player, WP = ns.Player, ns.WorkspacePlayer
    if not (Player and WP and WP.FIXTURE) then return end
    if not sample then
        sampleStore = {}
        sample = Player.New({ key = Player.KEY .. ".global", unit = "player", store = function() return sampleStore end,
            fixture = WPv.Bind(WPv.Copy(WP.FIXTURE), { class = true }), sample = true, events = false })
    end
    WPv.DrawInstance(sample, frame)
end

-- The settings window redraws the preview for each input.
WPv.OnInput(function(kind) if ns.Workspace then ns.Workspace.PreviewInput(kind) end end)
