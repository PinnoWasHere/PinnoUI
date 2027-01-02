-- The Enemy nameplates page's Settings Preview (docs/tasks/p3-preview-surfaces.yaml): Daylight UI's own
-- sample plate (Daylight.Plates.NewSample) wearing PenUltimate UI's look through the live drawing code
-- (Plates.DrawSample, Combo.PlateSample) on fixture mobs. Exact by D17: tests/Parity/test_parity_plates*.lua
-- compare it with live plates of the same mobs. No live plate, unit or saved setting is touched.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Plates = ns.Daylight, ns.Geometry, ns.Plates

local PP = {}
ns.WorkspacePlatePreview = PP

local floor, max = math.floor, math.max
local NONE = {}

-- == The mobs ==
--
-- In the fields Daylight UI's sample reads (health a percent, healthValue the amount), and most the
-- maximum; power, powerToken and powerValue likewise, on a mob that has any). called and title: its name and what
-- it does, which Daylight UI may shorten or leave out. was: the health before the last hit, whose ghost holds. threat: the threat state it is in.
-- special: a boss or a rare one. full: it casts, has auras and marks, and has victim as its target. other: never the player's target.
-- quest: the quest's count, on a mob the player's quests need. hard: how hard it is for the player, as the server says
-- (Enum.RelativeContentDifficulty, 0 to 4).

local function mob(t)
    t.dry = t.power == nil
    t.key, t.reaction, t.heals, t.absorbs, t.dots, t.marker = "HOSTILE", 2, 0, 0, 0, 1
    t.debuffs, t.cc, t.defensives, t.buffs = NONE, NONE, NONE, NONE
    t.healthValue = floor(t.most * t.health / 100 + 0.5)
    t.was = t.was and t.most * t.was / 100
    return t
end

PP.MOBS = {
    elite = mob({ called = "Dark Iron Sapper", level = 58, hard = 2, classification = "elite", title = "Quartermaster", health = 62, was = 80, most = 5000,
        power = 70, powerToken = "MANA", powerValue = 2100 }),
    dummy = mob({ called = "Training Dummy", level = 58, hard = 2, classification = "normal", health = 62, most = 5000 }),
    threat = mob({ called = "Firegut Brute", level = 57, hard = 2, classification = "normal", health = 74, most = 3000, threat = "aggro" }),
    quest = mob({ called = "Quarry Slave", level = 55, hard = 1, classification = "normal", health = 100, most = 2600, questMob = true, quest = "4/10" }),
    full = mob({ called = "Dark Iron Sapper", level = 58, hard = 2, classification = "elite", title = "Quartermaster", health = 62, most = 5000,
        power = 70, powerToken = "MANA", powerValue = 2100, full = true, victim = "Kaladin" }),
    other = mob({ called = "Firegut Brute", level = 57, hard = 2, classification = "normal", health = 74, most = 3000, other = true }),
    boss = mob({ called = "Emperor Thaurissan", level = -1, hard = 4, classification = "worldboss", health = 88, most = 90000, special = "boss" }),
    rare = mob({ called = "Panzor", level = 57, hard = 2, classification = "rare", health = 70, most = 6000, special = "rare" }),
    low = mob({ called = "Twilight Emissary", level = 58, hard = 2, classification = "normal", health = 12, most = 3200,
        power = 40, powerToken = "MANA", powerValue = 900 }),
    warn = mob({ called = "Anvilrage Guard", level = 57, hard = 2, classification = "normal", health = 90, most = 3000, threat = "warn" }),
    lost = mob({ called = "Anvilrage Medic", level = 56, hard = 2, classification = "normal", health = 82, most = 2700, threat = "lost" }),
}

-- What each tab draws, top to bottom. target: always the player's target, whichever set is edited. page: the settings of Daylight UI's
-- the tab holds.
PP.TABS = {
    general = { "elite" },
    body = { "elite", "threat", "quest" },
    rail = { "elite" },
    combo = { "elite", target = true, points = true },
    place = { "full", "other", target = true, page = "plates" },
    texts = { "full", target = true, page = "bars" },
    mobs = { "boss", "rare", "quest", "low", page = "bars" },
    threat = { "threat", "warn", "lost", page = "threat" },
    cast = { "full", target = true, page = "cast" },
    auras = { "full", target = true, page = "auras" },
}
PP.POINTS = 3

-- How hard the first mob is, picked on the Rail tab and never saved: { id, label, hard, level }.
PP.HARD = { { "trivial", "Trivial", 0, 58 }, { "easy", "Easy", 1, 58 }, { "fair", "Fair", 2, 58 }, { "difficult", "Difficult", 3, 58 },
    { "impossible", "Impossible", 4, 58 }, { "skull", "Level unknown (??)", 4, -1 } }

local hard = "fair"
function PP.Hard() return hard end
function PP.SetHard(id)
    for _, h in ipairs(PP.HARD) do
        if h[1] == id then hard, PP.MOBS.elite.hard, PP.MOBS.elite.level = id, h[3], h[4] end
    end
end

-- The game's color for mob u's difficulty, as DaylightUI.LevelColor gives a live unit's; nil when the game has none.
local function gameColor(u)
    local f = rawget(_G, "GetDifficultyColor")
    if type(f) ~= "function" then return nil end
    local ok, c = Daylight.Guarded(f, u.hard)
    return ok and type(c) == "table" and c or nil
end

-- The game's answers for mob u, in the names the live code asks by.
local function gameOf(u)
    return {
        UnitIsPlayer = function() return false end,
        UnitReaction = function() return u.reaction end,
        UnitLevel = function() return u.level end,
        UnitClassification = function() return u.classification end,
        UnitHealth = function() return u.healthValue end,
        UnitHealthMax = function() return u.most end,
        UnitIsTapDenied = function() return false end,
        LevelColor = function()
            local c = gameColor(u)
            return c and { c.r, c.g, c.b }
        end,
    }
end

-- == Drawing ==

local function plateOf(host, u)
    if u.full then Daylight.Plates.FillSample(u) end
    local d = Daylight.Plates.NewSample(host, ns.WorkspacePreview.OwnClass())
    if not d then return nil end
    d.unit, d.pips = u, {}
    d.skin = Plates.NewSample(d.p, d.parts, gameOf(u))
    return d
end

local views, singles = {}, {}

-- Whether the player is a tank, whose own threat colors do not pulse, whether he is in a dungeon, where a mob's title does
-- not show, and whether his class shows points now (retail). Read as Settings opens and as the game tells of a change while
-- it shows, never as a draw goes, and asked of the game, since Daylight UI's own answer would be kept in its cache.
local facts = {}

local function readFacts()
    local tank, inside = Daylight.Plates.PlayerTank(), Daylight.Plates.PlayerInside()
    local pointed = Daylight.Retail() and Daylight.Plates.RetailPoints(ns.WorkspacePreview.OwnClass()) or false
    if tank == facts.tank and inside == facts.inside and pointed == facts.pointed then return end
    facts.tank, facts.inside, facts.pointed = tank, inside, pointed
    for _, v in pairs(views) do ns.WorkspacePreview.LookChanged(v.stage) end
end

local listener = CreateFrame("Frame")
listener:SetScript("OnEvent", readFacts)
local TOLD = { "PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" }
ns.WorkspacePreview.WhileOpen(function()
    for _, e in ipairs(TOLD) do listener:RegisterEvent(e) end
    if Daylight.Retail() then listener:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player") end
    readFacts()
end, function()
    listener:UnregisterAllEvents()
    for _, v in pairs(views) do
        for _, d in ipairs(v.plates) do Daylight.Plates.SampleMotion(d, true) end
    end
    for _, d in ipairs(singles) do Daylight.Plates.SampleMotion(d, true) end
end)

-- Whether the live row of points would show on the player's target: a rogue's always, a druid's in
-- cat form, on retail every class resource counted in points. The Combo points tab shows it on any class.
local function pointed(tab)
    local WPv = ns.WorkspacePreview
    if Daylight.Retail() then return tab.points or facts.pointed end
    return tab.points or WPv.OwnClass() == "ROGUE" or WPv.OwnForm() == "cat"
end

-- The row of points of d as the target's plate. d.seated: PenUltimate UI seats it, so the next draw needs no layout of Daylight UI's own for it.
local function points(d, target)
    d.seated = false
    local row = target and Daylight.Plates.SampleRow(d)
    if not (row and d.skin) then return end
    Daylight.Privately(d.frame, ns.WorkspacePreview.OwnClass(), function() d.seated = ns.Combo.PlateSample(row, d.p, d.skin, d.pips) end)
end

local function drawPlate(d, tab)
    local u = d.unit
    local target = not u.other and (tab.target or Plates.Editing() == "target")
    u.combo = PP.POINTS
    d.frame:Show()

    -- A slider of PenUltimate UI's own held (Workspace.HeldKey) changes nothing of Daylight UI's plate.

    if d.drawn == target and ns.Workspace.HeldKey() then
        if d.skin then Daylight.Run(Plates.DrawSample, d.skin, u.was) end
        points(d, target)
        return true
    end
    d.drawn = target
    local o = { unit = u, target = target, page = tab.page, full = u.full, levelColor = function() return gameColor(u) end, threat = u.threat, quest = u.questMob,
        combo = target and pointed(tab), always = tab.points, seats = d.seated, tank = facts.tank, inside = facts.inside, class = ns.WorkspacePreview.OwnClass() }
    if not Daylight.Plates.DrawSample(d, o) then return false end
    if d.skin then Daylight.Run(Plates.DrawSample, d.skin, u.was) end
    points(d, target)

    -- A row PenUltimate UI seats no more goes back to Daylight UI's place.

    if o.seats and not d.seated then return drawPlate(d, tab) end
    return true
end

-- The least room between two plates' bars in a stack, px at scale 1.
PP.APART = 54

-- Tab id's preview: its draw(frame), and what it holds (tests).
local function previewOf(id)
    local tab = PP.TABS[id]

    -- A live plate has the screen's scale times its own settings', and the draw gives it both
    -- (Nameplates Plate.lua:857). General's scale is no part of it.

    local V = { plates = {}, stage = ns.WorkspacePreview.NewStage({}, true) }
    views[id] = V
    local made = false
    local function lay()
        local host = V.stage.frame
        if not made then
            made = true
            for i, key in ipairs(tab) do V.plates[i] = plateOf(host, PP.MOBS[key]) end
        end
        local parts = {}
        for _, d in ipairs(V.plates) do
            if drawPlate(d, tab) then
                local w, h = Geometry.SizePx(d.frame)
                parts[#parts + 1] = { frame = d.frame, w = w, h = h }
            end
        end
        return V.stage.Stack(parts, PP.APART)
    end
    return function(frame) V.stage.Draw(frame, lay) end
end

-- A plate of mob key as the player's target under host, for another page's preview: draw(), its frame's width and height in px or nil,
-- and its frame. Nil when it cannot be made.
local ONE = { target = true }
function PP.One(host, key)
    local d = plateOf(host, PP.MOBS[key])
    if not d then return nil end
    singles[#singles + 1] = d

    -- The first-time setup shows one with Settings closed.

    if facts.tank == nil then readFacts() end
    return function()
        if drawPlate(d, ONE) then return Geometry.SizePx(d.frame) end
    end, d.frame
end

PP.Draw = {}
for id in pairs(PP.TABS) do PP.Draw[id] = previewOf(id) end
function PP.View(id) return views[id] end

-- The parts of the plates in sight (WorkspaceReveal.lua): region(d) gives one's, of plate d.
local function part(to, region)
    return { to = to, at = function(add)
        for _, v in pairs(views) do
            for _, d in ipairs(v.plates) do add(region(d)) end
        end
    end }
end
PP.PARTS = {
    part({ page = "plates", section = "body", row = "Health face" }, function(d) return d.skin and d.skin.pieces.hp end),
    part({ page = "plates", section = "rail", row = "Name rail" }, function(d) return d.skin and d.skin.rail end),
    part({ page = "plates", section = "rail", row = "Level color" }, function(d) return d.skin and d.skin.levelBox end),
    part({ page = "plates", section = "combo", row = Daylight.Plates.PointsRow(ns.WorkspacePreview.OwnClass()) }, Daylight.Plates.SampleRow),
}
