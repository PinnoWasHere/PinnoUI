-- PenUltimate UI's PvP frames (D31; docs/tasks/lane-look-pvp.yaml): the enemy players the game shows as arena1 to arena3, a
-- battleground's flag and orb carriers, standing in for Daylight UI's while arena.enabled is on. Each is the unit factory
-- in the focus's construction (Study 042-A B): the hatched body, the level and name on a rail with the raid marker, leader
-- crown and PvP flag, the percent, the power lane, and the class portrait (Portrait.lua). No cast bar, threat or auras, as
-- Daylight UI's PvP frames on Forever have none.
--
-- Player.Arena is arena1's instance and stands for all three: it holds the stand-in, the settings (store "arena"), and what
-- is done to it reaches the others. The three buttons hang in one holder, which carries the mover, at fixed places, so a
-- carrier who leaves early leaves a gap. Each is a secure button with a fixed unit and the game's unit watch, made and placed
-- out of combat, so one shows, targets (left) and sets the focus (right) in a fight.

local _, ns = ...
if not ns.ready then return end

local Player, Secondary, Layout, Daylight, Geometry = ns.Player, ns.Secondary, ns.Layout, ns.Daylight, ns.Geometry
local abs, floor = math.abs, math.floor

local Carriers = { COUNT = 3 }
ns.Carriers = Carriers

-- The focus's body, 210 x 30 reference px.
local SIZE = { w = 210, h = 30 }

-- == The stack ==

-- Which way the next frame goes from the one before.
local GROW = { down = { 0, 1 }, up = { 0, -1 }, right = { 1, 0 }, left = { -1, 0 } }
Carriers.DIRECTIONS = { { "down", "Down" }, { "up", "Up" }, { "right", "To the right" }, { "left", "To the left" } }

-- The places of n frames of geometry g (Player.Geometry) by settings st: the size of them all in px, and at(i), the i-th
-- one's top left from theirs in px, y down.
function Carriers.Shape(st, g, n)
    local way = GROW[st["stack.direction"]] or GROW.down
    local gap = floor(st["stack.gap"] * g.k + 0.5)
    local dx, dy = way[1] * (g.W + gap), way[2] * (g.frameH + gap)
    local last = n - 1
    return { w = g.W + abs(dx) * last, h = g.frameH + abs(dy) * last, at = function(i)
        local step = i - 1
        return dx < 0 and -dx * (last - step) or dx * step, dy < 0 and -dy * (last - step) or dy * step
    end }
end

-- == The description ==

local PROPS = {
    { "stack", "stack", "stack.direction", "down", { "down", "up", "right", "left" } },
    { "stack", "stack", "stack.gap", 30, { lo = 0, hi = 200 } },
}
for _, p in ipairs(Secondary.PROPS) do PROPS[#PROPS + 1] = p end
Player.LAYOUT_KEYS["stack.direction"], Player.LAYOUT_KEYS["stack.gap"] = true, true

-- Daylight UI's own choices for its PvP frames win while PenUltimate UI's store holds none (Secondary.Follow).
local defaults = Secondary.Defaults("B", SIZE.w, SIZE.h, { power = true })
defaults["stack.direction"], defaults["stack.gap"] = "down", 30
local computed, follows = Secondary.Follow("arena", defaults, { ["rail.level.on"] = "showLevel", levelColor = "levelColor",
    levelCustom = "levelCustom", ["stack.direction"] = "direction", ["stack.gap"] = "spacing" })
Secondary.RailName(computed, defaults)
local RAIL = Secondary.RailLevel("arena", defaults, computed, follows)

-- The holder's first spot for store s, its center from UIParent's: its top right corner where Daylight UI's has it.
local function firstSpot(s)
    local scratch = {}
    for k, v in pairs(s) do scratch[k] = v end
    local D = Player.UNITS.arena
    local t = Player.Tables(D)
    local st, ppu = Layout.Fill(scratch, t.defaults, t.follow), Layout.PxPerUnit()
    local shape = Carriers.Shape(st, Player.Geometry(st, ppu * Daylight.Mover.Scale(D.daylightMover)), Carriers.COUNT)
    local right, top = Daylight.Carriers.Spot()
    return { x = right - shape.w / ppu / 2, y = top - shape.h / ppu / 2 }
end

-- Retail's arena opponents have their trinket, crowd control, diminishing returns, spec, casts and auras on Daylight
-- UI's frames, and PenUltimate UI's have none of them, so Daylight UI's stay there.
Carriers.STAYS = Daylight.Retail() and "Daylight UI's arena frames stay on retail" or nil

Player.UNITS.arena = Player.Describe({
    stays = Carriers.STAYS, name = "arena", unit = "arena1", player = false, key = "arena", label = "PenUltimate UI PvP frames",
    powerLabel = "PenUltimate UI PvP frame power bar", piece = "arena", enabled = "arena.enabled", noun = "PvP frame",
    watch = true, mirror = false, ownAmount = true, range = true, rightClick = "focus", textV2 = Secondary.TEXT,
    daylightMover = "unitframes.arena", firstSpot = firstSpot, ownMover = true, railLayout = RAIL,
    material = Secondary.Material, fill = Secondary.FillFrom("arena", "left"), follows = follows, healthText = true,
    draws = { cast = false, swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
        pvpTimer = false },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
    events = { "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_DISABLED" },
    props = PROPS,
    defaults = defaults,
    computed = computed,
})

-- == The frames ==

local holder
local function hold()
    if not holder then
        holder = CreateFrame("Frame", "PenUltimateUIArenaHolder", UIParent)
        holder:SetSize(1, 1)
    end
    return holder
end
function Carriers.Holder() return holder end

local lead = Player.New({ unit = "arena1", key = "arena", description = Player.UNITS.arena, name = "PenUltimateUIArenaFrame1",
    holder = hold, standIn = true, mover = true, secure = true, spot = true })
Player.Arena = lead

local all, rest = { lead }, {}
for i = 2, Carriers.COUNT do
    local inst = Player.New({ unit = "arena" .. i, key = "arena" .. i, description = Player.UNITS.arena,
        name = "PenUltimateUIArenaFrame" .. i, holder = hold, secure = true, store = function() return lead.Store() end })
    inst.StoodIn = lead.StoodIn
    all[i], rest[i - 1] = inst, inst
end
function Carriers.Each(fn) for i, inst in ipairs(all) do fn(inst, i) end end

-- Sizes the holder and stands each button made in its place. The buttons are protected.
local function arrange()
    if not holder or InCombatLockdown() then return end
    local st = lead.Store()
    local shape = Carriers.Shape(st, Player.Geometry(st, Layout.PxPerUnit() * Layout.Scale(holder)), Carriers.COUNT)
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

-- == With Daylight UI's fades ==

-- They go with Daylight UI's PvP frames in its scenes and on a flight, all as one.
local fades = false
local function registerFade()
    if fades then return end
    local shown, of = {}, {}
    fades = Daylight.RegisterFade({ key = "arena", scope = "PenUltimateUI", path = "instances.arena.fade", whole = true, float = false,
        frames = function()
            local n = 0
            for _, inst in ipairs(all) do
                local f = inst.Running() and inst.Frame()
                if f and f.frame:IsShown() then
                    n = n + 1
                    shown[n], of[f.frame] = f.frame, inst
                end
            end
            for i = #shown, n + 1, -1 do shown[i] = nil end
            return shown
        end,
        paint = function(frame, a) of[frame].FadePaint(frame, a) end,
        wake = function()
            for _, inst in ipairs(all) do
                local f = inst.Running() and inst.Frame()
                if f and f.frame:IsShown() and inst.FadeWake() then return true end
            end
            return false
        end }, "UnitFrames.arena")
end

-- == A carrier comes or goes ==

local function secret(v) return issecretvalue and issecretvalue(v) end

-- Whether an event's unit is the token own. One the client hides may be.
local function about(unit, own)
    if secret(unit) or type(unit) ~= "string" then return true end
    return unit == own
end

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(_, _, unit)
    Daylight.Carriers.HideGame()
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

-- The first frame took Daylight UI's piece or gave it back; the others follow. All three show or none does.
local function settle()
    if InCombatLockdown() then return end
    local on = lead.StoodIn() and lead.Running()
    if on then
        local ran, whole = Daylight.Run(startRest)
        if not (ran and whole) then
            on = false
            Daylight.Give("arena")
            lead.Stop()
        end
    end
    if on then
        for _, inst in ipairs(all) do hear(inst) end
        watch:RegisterEvent("ARENA_OPPONENT_UPDATE")
        Daylight.Carriers.HideGame()
        registerFade()
    else
        watch:UnregisterAllEvents()
        stopRest()
    end
end
reach("Apply", settle)
