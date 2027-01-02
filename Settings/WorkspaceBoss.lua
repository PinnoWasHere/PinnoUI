-- The boss frames' page (Study 078, scene_boss.js): the switch, size, scale, place, which way the
-- stack runs and how far apart, the current target's outline, and every layer each of the five
-- frames draws. The rows are the secondary frames' (WorkspaceSecondary.lua) and the cast bar's own
-- (WorkspacePlayerTiming.Build) on Player.Boss. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end
-- Forever has no boss units; Boss.lua gates the same way and never sets Player.Boss there.
if not ns.Player.Boss then return end

local Workspace, Player, WS, WPv, Carriers = ns.Workspace, ns.Player, ns.WorkspaceSecondary, ns.WorkspacePreview, ns.Carriers
local Layout, Geometry = ns.Layout, ns.Geometry
local inst = Player.Boss

local P = WS.Binder(inst)
local B = P.B

-- Reset position waits for a fight's end and rests while the mover is locked (or its lock cannot be read).
local function fixed() return P.missing() or InCombatLockdown() or WS.Locked(inst) end

local SWITCH = { "boss.enabled", "PenUltimate UI boss frames",
    "PenUltimate UI's own five boss frames in place of Daylight UI's. Off gives Daylight UI's back as they were." }

local general = B.rows(WS.General(P, SWITCH[1], SWITCH[2], SWITCH[3], {
    { WS.ResetPosition(P, fixed) },
    "Stack",
    { P.dropdown("Direction", "stack.direction", Carriers.DIRECTIONS), P.px("Gap between frames (px)", "stack.gap", 0, 200, 1) },
}))

local text = {}
for _, part in ipairs({ WS.PercentRows(P), WS.NameRows(P, "Name inside the body (with the rail off)") }) do
    for _, row in ipairs(part) do text[#text + 1] = row end
end

-- The current target among the bosses: the outline GroupTarget.lua draws, the same mark.* keys
-- party and raid use.
local mark = B.rows({
    "Current target",
    { P.opacity("Outline opacity (%)", "mark.alpha"), P.ref("Outline thickness (px)", "mark.size", 0, 8, 0.25),
        P.ref("Outline distance (px)", "mark.offset", -8, 14, 0.25) },
})

-- The percent's low-health warning (Player.lua's I.Health). The game's own color curve can still
-- pick it up while the boss's health is hidden; only without that client feature (no C_CurveUtil)
-- does the color stay off then, since a hidden value is never compared to find out.
local body = WS.Body(P)
body[#body + 1] = "Low health"
body[#body + 1] = { P.ref("Percent or under (%)", "percent.lowAt", 0, 100, 1), P.swatch("Color", "percent.lowColor") }

local timing = ns.WorkspacePlayerTiming.Build(ns.WorkspacePlayer.Facade(inst))

-- == The preview: Study 078's own five bosses ==

local function boss(t)
    t.UnitIsPlayer, t.UnitReaction, t.UnitClassification, t.UnitLevel = false, 2, "worldboss", -1
    return WS.Fixture(t)
end
local function castFn(name, id)
    return function()
        local now = GetTime() * 1000
        return name, "", 136, now - 1200, now + 3000, false, "cast" .. id, false, id
    end
end
local SAMPLES = {
    { fixture = boss({ UnitName = "Odium", UnitPower = 60, UnitPowerMax = 100, UnitCastingInfo = castFn("Shadow Bolt", 1) }),
        bound = { other = true, hp = 72 } },
    { fixture = boss({ UnitName = "Moash", UnitPower = 85, UnitPowerMax = 100, UnitCastingInfo = castFn("Quaking Stomp", 2), targeted = true }),
        bound = { other = true, hp = 41 } },
    { fixture = boss({ UnitName = "Lezian", UnitPower = 20, UnitPowerMax = 100 }), bound = { other = true, hp = 88 } },
    { fixture = boss({ UnitName = "Sja-anat, Taker of Secrets", UnitPower = 100, UnitPowerMax = 100 }), bound = { other = true, hp = 12 } },
    { fixture = boss({ UnitName = "Nergaoul", UnitPower = 5, UnitPowerMax = 100 }), bound = { other = true, hp = 100 } },
}

-- Registers each of the five real frames for /dui test, the way Carriers.lua registers the arena
-- stack: a plain frame stands on an unused button and draws its fixture at the live settings.
ns.Boss.Each(function(one, i)
    local s = SAMPLES[i]
    if not s then return end
    WPv.Bind(s.fixture, s.bound)
    ns.UnitSamples.Fixture(one, s.fixture, s.bound, i > 1 and inst or nil)
end)

-- A preview of all five, at the live frames' scale and places, for the page's own tab specimens
-- (WorkspaceCarriers.lua's preview(), with five bosses instead of two carriers).
local function preview(key)
    local made, stage = {}, WPv.NewStage({ inst.key })
    local function sample(i)
        made[i] = made[i] or Player.New({ key = inst.key .. key .. i, unit = inst.unit, description = inst.description,
            store = function() return (inst.Settings()) end, fixture = SAMPLES[i].fixture, sample = true, events = false, sealed = true })
        made[i].stage = stage
        return made[i]
    end

    local function lay(held, n)
        local st = inst.Settings()
        local shape = Carriers.Shape(st, Player.Geometry(st, Layout.PxPerUnit() * Layout.Scale(stage.frame)), #SAMPLES)
        for i = 1, n or #SAMPLES do
            local p = sample(i)
            WPv.LayOut(p, held)
            local frame, x, y = p.Frame().frame, shape.at(i)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", stage.frame, "TOPLEFT", Geometry.Px(stage.frame, x), -Geometry.Px(stage.frame, y))
        end
        return shape.w, shape.h
    end

    local function draw(frame) stage.Draw(frame, lay, Workspace.HeldKey()) end

    local function build(frame)
        if #made == #SAMPLES then return false end
        stage.Show(frame)
        stage.At(lay, nil, #made + 1)
        return true
    end
    return draw, build, sample
end

local draw, build, sample = preview(".preview")
P.sample = function() return sample(1) end

local parts = WS.Parts("boss", nil, {
    rail = { page = "boss", section = "rail", row = "Name rail" },
    cast = { page = "boss", section = "cast", row = "Cast bar" },
})

Workspace.AddModule({
    id = "boss", label = "Boss frames", subtitle = "PenUltimate UI's five boss frames in place of Daylight UI's",
    enabled = SWITCH[1], switch = WS.Switch(P, SWITCH[1], SWITCH[2], SWITCH[3]),
    preview = { class = true, states = true, instance = P.sample, parts = parts },
    tabs = {
        { id = "general", label = "General", rows = general, specimen = draw, build = build },
        { id = "body", label = "Health", rows = B.rows(body), specimen = draw, build = build, actions = B.actions("health") },
        { id = "predict", label = "Predictions", rows = B.rows(WS.PredictionRows(P)), specimen = draw, build = build },
        { id = "rail", label = "Rail", rows = B.rows(WS.RailRows(P)), specimen = draw, build = build, actions = B.actions("rail") },
        { id = "text", label = "Text", rows = B.rows(text), specimen = draw, build = build, actions = B.actions("text") },
        { id = "power", label = "Power", rows = B.rows(WS.PowerRows(P)), specimen = draw, build = build, actions = B.actions("power") },
        { id = "target", label = "Current target", rows = mark, specimen = draw, build = build },
        { id = "cast", label = "Cast bar", rows = timing.cast, specimen = draw, build = build, actions = timing.actions(ns.WorkspacePlayer.ONLY.v2) },
    },
})
