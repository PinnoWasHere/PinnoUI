-- PenUltimate UI's own boss frames (Study 078, retail only): the encounter's boss1 to boss5, standing in
-- for Daylight UI's boss frames while boss.enabled is on. Retail-only like Daylight UI's own Boss
-- module (Boss.lua: "if not DUI.IS_RETAIL then return end"); Forever has no boss units at all, so
-- nothing here is built there.
--
-- Built the way Carriers.lua builds the arena stack: one description (Player.UNITS.boss), one lead
-- instance that takes Daylight UI's switch and carries the mover, four followers that share its
-- store and are arranged under it. Unlike the arena carriers, each slot draws its own cast bar
-- (the Focus's castPiece/castMover/castWatch wiring) and its own debuff tags (Secondary's power
-- lane plus PlayerAuras' auraRules), and the eye panel is the shared Eyes.lua part (its "BOSS" face
-- follows automatically: Eyes.Key reads Style.RankOf). Each frame fades on its
-- own (Player.New's own fade option) since a boss can turn up or leave on its own, unlike arena
-- opponents who come and go as one.

local _, ns = ...
if not ns.ready then return end

-- Forever has no boss units; Daylight UI's own Boss module gates the same way (Boss.lua).
if not ns.Daylight.Retail() then return end

local Player, Secondary, Layout, Daylight, Geometry, Carriers, PlayerAuras, Style = ns.Player, ns.Secondary, ns.Layout, ns.Daylight, ns.Geometry, ns.Carriers, ns.PlayerAuras, ns.Style

local Boss = { COUNT = 5 }
ns.Boss = Boss

-- The body, 300 x 40 reference px (Study 078 scene_boss.js: "One row at real size is 300 x 40 for
-- the health bar").
local SIZE = { w = 300, h = 40 }

-- == The stack ==

Boss.DIRECTIONS = Carriers.DIRECTIONS

local PROPS = {
    { "stack", "stack", "stack.direction", "down", { "down", "up", "right", "left" } },
    -- 38: Carriers.Shape steps by frameH + stack.gap, and the drawing's own frameH (health, power
    -- and the cast lane it always reserves room for) is 80, for its 118 px step top to top.
    { "stack", "stack", "stack.gap", 38, { lo = 0, hi = 200 } },
    -- The current target's outline (GroupTarget.lua draw(), the same mark.* keys party and raid use;
    -- Style.lua PA.mark holds the same defaults).
    { "mark", "mark", "mark.alpha", 1, { lo = 0, hi = 1 } },
    { "mark", "mark", "mark.size", 2.5, { lo = 0, hi = 8 } },
    { "mark", "mark", "mark.offset", 1.9, { lo = -8, hi = 14 } },
    -- The percent's low-health warning (Study 078, D.lowHealthWarn in Player.lua's I.Health). The
    -- drawing's code turns it gold below 20%; the 12% a boss shows in the picture is only that
    -- boss's health, not the threshold.
    { "percent", "percent", "percent.lowAt", 20, { lo = 0, hi = 100 } },
    { "percent", "percent", "percent.lowColor", Style.COMIC.gold, "color" },
}
for _, p in ipairs(Secondary.PROPS) do PROPS[#PROPS + 1] = p end
for _, key in ipairs({ "stack.direction", "stack.gap", "mark.alpha", "mark.size", "mark.offset" }) do Player.LAYOUT_KEYS[key] = true end

-- == The description ==

-- Daylight UI's own choices for its boss frames win while PenUltimate UI's store holds none (Secondary.Follow).
local defaults = Secondary.Defaults("B", SIZE.w, SIZE.h, { power = true, cast = true })
defaults["stack.direction"], defaults["stack.gap"] = "down", 38
defaults["auras.maxDebuffs"], defaults["auras.debuffRows"], defaults["auras.debuffGrow"] = 5, 1, "right"
-- Study 078 draws the debuff row to the right of the bar, not above it like the other secondary
-- frames (PA.Plan's "beside" spot, added for this).
defaults["auras.debuffSpot"] = "beside"
-- Debuffs only (Study 078 draws no buff row); off, not just an empty group list, so PA.Plan never
-- wants a buff container at all (PlayerAuras.lua wantOf/maxOf: "auras.buffs" ~= true means want 0).
defaults["auras.buffs"] = false
-- Study 078 shows the health number at the bar's left, "92.4M" style, beside the percent on the
-- right (Secondary.Defaults turns showAmount off for the other secondary frames).
defaults["showAmount"], defaults["healthText"] = true, "value"
defaults["mark.alpha"], defaults["mark.size"], defaults["mark.offset"] = 1, 2.5, 1.9
-- Study 078's level chip is gold on every boss, not Daylight's own difficulty red (a world boss is
-- always "unconquerable" alone, so that color says nothing a player needs); custom wins over the
-- "levelColor"/"levelCustom" follow below, which would otherwise hand it Daylight's own pick.
defaults["levelColor"], defaults["levelCustom"] = "custom", Style.COMIC.gold
-- Study 078's own lean, 0.225 ref px each way per 1 px of height (the drawing's stated 0.45
-- total), shallower than the comic look's own share (Style.ComicSmall): the health and cast
-- bodies take their own cut and tail to match, instead of Secondary.Defaults' shared one.
defaults["health.cut"], defaults["health.tail"] = 9, 9
defaults["castShape.cut"], defaults["castShape.tail"] = 4.5, 4.5
-- Study 078 draws the power bar thinner (7 ref px) than the other secondary frames' lane (6),
-- so its own lean (7 x 0.225) differs from the fixed 2 the shared defaults give every power lane.
defaults.powerHeight, defaults["power.cut"], defaults["power.tail"] = 7 / Player.REF, 1.58, 1.58
-- Study 078's power fill is a fixed gold, not the power type's own color (mana blue, energy
-- yellow): a boss's power rarely means anything a player tracks, so the drawing gives it one
-- plain look instead of switching on whatever that boss happens to report.
defaults["power.source"], defaults["power.custom"] = "custom", Style.BOSS.power
-- Study 078 draws the percent at 30 ref px, bigger than Secondary.Defaults' own share-of-height
-- size (built for a slimmer secondary frame's body): the drawing's own number, not a share of this
-- one's height.
defaults["percent.size"] = 30 / Player.REF
-- Study 078 draws the name tag nearly half the health bar's own height, with bigger letters than
-- Secondary.Defaults' own rail (built for a slimmer secondary frame): the drawing's own tag height
-- and lean, and its own name text size, not the shared rail's. Secondary.RailLevel's own follow
-- always gives the level text this same size (its fallback is d["rail.name.size"], not a level
-- size of its own), so there is no separate level.size to set here.
defaults["rail.height"], defaults["rail.cut"] = 22, 8
defaults["rail.name.size"] = 17

local computed, follows = Secondary.Follow("boss", defaults, { ["rail.level.on"] = "showLevel",
    ["stack.direction"] = "direction", ["stack.gap"] = "spacing" }, {
    ["castSpell.show"] = "bossCastbar.spell.show", ["castTime.show"] = "bossCastbar.time.show",
    ["castTime.format"] = "bossCastbar.time.format" })
-- Study 078 always draws the power bar; Daylight UI's own boss frames default it off (world bosses
-- often carry no power players care about), so Secondary.Follow's showPower would otherwise hide it.
computed["showPower"] = function() return true end
-- Study 078 puts the health number at the body's start and the percent at its end, the arrangement
-- Player.lua's own amount.align follow otherwise keeps only for the Player frame itself ("every
-- other frame's keeps the end").
computed["amount.align"] = function() return "LEFT" end
-- Study 078 shows the amount and the percent at once; Secondary.Follow's healthText would
-- otherwise take Daylight UI's own boss frame choice (its default is "percent") for the one text
-- a Daylight boss frame has, which is not what either of boss's two texts draws.
computed["healthText"] = function() return "value" end
Secondary.RailName(computed, defaults)
local RAIL = Secondary.RailLevel("boss", defaults, computed, follows)

-- Debuffs only (Study 078: the row draws paper tags for debuffs, no buff row). An empty buff group
-- list wins over PlayerAuras' own default buff groups (PlayerAuras.lua groupsOf: "(R and R[kind])
-- or PA.GROUPS[kind]" - an empty table is still truthy, so nothing falls back to the player's own
-- buff groups).
PlayerAuras.RULES.boss = { debuff = { { key = "all", filter = "HARMFUL", index = 1 } }, buff = {} }

-- The outline for the current target among the bosses (GroupTarget.lua), parallel to the body's own
-- outline, the same box Secondary.Aggro draws its stroke from.
local function markBox(f, st)
    local m = f.material
    if not (m and m.w) then return nil end
    return { w = m.w, h = m.h, cut = (m.cut or 0) * m.scale, shape = f.health.material.shape, scale = m.scale,
        mirror = m.side == "right" }
end

-- The holder's first spot: its top right corner where Daylight UI's own boss frames have theirs.
local function firstSpot(s)
    local scratch = {}
    for k, v in pairs(s) do scratch[k] = v end
    local D = Player.UNITS.boss
    local t = Player.Tables(D)
    local st, ppu = Layout.Fill(scratch, t.defaults, t.follow), Layout.PxPerUnit()
    local shape = Carriers.Shape(st, Player.Geometry(st, ppu * Daylight.Mover.Scale(D.daylightMover)), Boss.COUNT)
    local right, top = Daylight.Carriers.Spot(true)
    return { x = right - shape.w / ppu / 2, y = top - shape.h / ppu / 2 }
end

Player.UNITS.boss = Player.Describe({
    stays = nil, name = "boss", unit = "boss1", player = false, key = "boss", label = "PenUltimate UI boss frames",
    powerLabel = "PenUltimate UI boss frame power bar", piece = "boss", enabled = "boss.enabled", noun = "boss frame",
    watch = true, mirror = false, ownAmount = true, range = true, textV2 = Secondary.TEXT,
    -- Study 078: the percent turns gold at 12% health, a boss-only warning (I.HealthText's
    -- lowHealthWarn branch).
    lowHealthWarn = true,
    daylightMover = "unitframes.boss", firstSpot = firstSpot, ownMover = true, railLayout = RAIL,
    -- No healthText flag: that writes the body's healthText format over the percent's own slot,
    -- for a unit with one text. Study 078 keeps both: the amount at the body's start (ownAmount,
    -- amount.align LEFT above) and the percent at its end, so the percent's slot stays the percent.
    material = Secondary.Material, fill = Secondary.FillFrom("boss", "left"), follows = follows,
    auraNames = false, auraRules = "boss", markBox = markBox,
    castPiece = false, castWatch = { "bossCastbar.", "boss." }, castClock = true,
    castName = "PenUltimateUIBossCastBar", castMover = "boss.cast",
    castLabel = "PenUltimate UI boss cast bar", castTest = "Boss cast bar",
    draws = { swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
        pvpTimer = false },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED" },
    events = { "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_DISABLED" },
    props = PROPS,
    defaults = defaults,
    computed = computed,
})

-- == The frames ==

local holder
local function hold()
    if not holder then
        holder = CreateFrame("Frame", "PenUltimateUIBossHolder", UIParent)
        holder:SetSize(1, 1)
    end
    return holder
end
function Boss.Holder() return holder end

local lead = Player.New({ unit = "boss1", key = "boss", description = Player.UNITS.boss, name = "PenUltimateUIBossFrame1",
    holder = hold, standIn = true, mover = true, secure = true, spot = true, auras = true, fade = true })
Player.Boss = lead

local all, rest = { lead }, {}
for i = 2, Boss.COUNT do
    local inst = Player.New({ unit = "boss" .. i, key = "boss" .. i, description = Player.UNITS.boss,
        name = "PenUltimateUIBossFrame" .. i, holder = hold, secure = true, auras = true, fade = true,
        store = function() return lead.Store() end })
    inst.StoodIn = lead.StoodIn
    all[i], rest[i - 1] = inst, inst
end
function Boss.Each(fn) for i, inst in ipairs(all) do fn(inst, i) end end

-- Sizes the holder and stands each button made in its place. The buttons are protected.
local function arrange()
    if not holder or InCombatLockdown() then return end
    local st = lead.Store()
    local shape = Carriers.Shape(st, Player.Geometry(st, Layout.PxPerUnit() * Layout.Scale(holder)), Boss.COUNT)
    holder:SetSize(Geometry.Px(holder, shape.w), Geometry.Px(holder, shape.h))
    for i, inst in ipairs(all) do
        local f = inst.Frame()
        if f then
            local x, y = shape.at(i)
            f.frame:ClearAllPoints()
            f.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", Geometry.Px(holder, x), -Geometry.Px(holder, y))
        end
    end
end

-- The places come first: a frame reads its pixel grid from where it stands.
do
    local own = lead.Layout
    lead.Layout = function()
        arrange()
        return own()
    end
end

-- What is done to the first frame reaches the others: after(...) runs once the outermost call ended, with its answer first.
local inside = false
local function reach(name, after)
    local own = lead[name]
    lead[name] = function(...)
        if inside then return own(...) end
        inside = true
        local _, answer = Daylight.Run(own, ...)
        inside = false
        after(answer, ...)
        return answer
    end
end
local function others(name, ...)
    for _, inst in ipairs(rest) do
        if inst.Running() then inst[name](...) end
    end
end
reach("Layout", function() others("Layout") end)
reach("Redraw", function(_, key) others("Redraw", key) end)
reach("Reset", function(done, key) if done then others("Redraw", key) end end)
reach("Set", function(done, key) if done then others("Redraw", key) end end)
reach("ResetPart", function() others("Layout") end)

-- == A boss comes or goes ==

local function secret(v) return issecretvalue and issecretvalue(v) end

-- Whether an event's unit is the token own. One the client hides may be.
local function about(unit, own)
    if secret(unit) or type(unit) ~= "string" then return true end
    return unit == own
end

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(_, event, unit)
    -- A hidden unit may be a boss (about's own rule below); only a plain one that plainly
    -- isn't rules the event out early.
    if event == "UNIT_TARGETABLE_CHANGED" and not secret(unit) and type(unit) == "string"
        and not unit:find("^boss%d") then return end
    for _, inst in ipairs(all) do
        if inst.Running() and about(unit, inst.unit) then Daylight.Run(inst.Swap) end
    end
end)

-- The unit watch can show a button with no event told of its unit, in a fight too.
local heard = {}
local function hear(inst)
    if heard[inst] then return end
    heard[inst] = true
    inst.Frame().frame:HookScript("OnShow", function()
        local f = inst.Frame()
        if f.running and f.px then Daylight.Run(inst.Swap) end
    end)
end

-- == On and off ==

local function stopRest()
    for _, inst in ipairs(rest) do inst.Stop() end
end

local function startRest()
    for _, inst in ipairs(rest) do inst.Build() end
    arrange()
    for _, inst in ipairs(rest) do
        inst.Start()
        if not inst.Frame().clickCast then return false end
    end
    return true
end

-- The first frame took Daylight UI's piece or gave it back; the others follow. All five show or none does.
local function settle()
    if InCombatLockdown() then return end
    local on = lead.StoodIn() and lead.Running()
    if on then
        local ran, whole = Daylight.Run(startRest)
        if not (ran and whole) then
            on = false
            Daylight.Give("boss")
            lead.Stop()
        end
    end
    if on then
        for _, inst in ipairs(all) do hear(inst) end
        watch:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
        watch:RegisterEvent("UNIT_TARGETABLE_CHANGED")
    else
        watch:UnregisterAllEvents()
        stopRest()
    end
end
reach("Apply", settle)

-- == Daylight's own switch can still read on when PenUltimate UI should hold it ==

-- Daylight UI's own boss module builds and lays out before PenUltimate UI's does, and it puts every
-- override back at PLAYER_LOGOUT before anything saves, so this can happen at any login,
-- reconnects included, not only the first time boss frames turn on. The takeover can also simply
-- not have landed yet (still in combat when the player logged in). Checked again whenever a boss
-- appears or a fight ends, since neither side can touch Daylight UI's secure buttons mid-fight;
-- until then the player sees Daylight UI's own boss frame.
--
-- Daylight.Take reads this the ordinary way: a taken piece whose real setting reads on again
-- looks like the player switched Daylight UI's own copy back on by hand, so it yields rather than
-- fight back (Player.lua's own "why", "something switched Daylight UI's X back on"). Boss never
-- earns that read: its own saved value never means a choice, only the logout restore. Daylight.Give
-- clears the stale yield so the next Apply takes it fresh instead of standing down.
local function stillDaylightsOwn()
    return ns.IsOn("enabled") and ns.IsOn("boss.enabled") and Daylight.Setting("UnitFrames", "boss.enabled") == true
end

local function retake()
    if InCombatLockdown() then return end
    if not stillDaylightsOwn() then return end
    Daylight.Give("boss")
    lead.Apply()
end

local recheck = CreateFrame("Frame")
recheck:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
recheck:RegisterEvent("PLAYER_REGEN_ENABLED")
recheck:SetScript("OnEvent", retake)
