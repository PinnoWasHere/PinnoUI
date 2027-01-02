-- The PvP frames' page (docs/tasks/lane-look-pvp.yaml): the flag and orb carriers' switch, size, scale, place, which way they
-- stack and how far apart, and every layer they draw. The rows are the secondary frames' (WorkspaceSecondary.lua) on
-- Player.Arena, whose settings all three share. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Player, WS, WPv, Carriers = ns.Workspace, ns.Player, ns.WorkspaceSecondary, ns.WorkspacePreview, ns.Carriers
local Layout, Geometry = ns.Layout, ns.Geometry
local inst = Player.Arena

local WC = {}
ns.WorkspaceCarriers = WC

local P = WS.Binder(inst)
local B = P.B

-- Reset position waits for a fight's end and rests while the mover is locked (or its lock cannot be read).
local function fixed() return P.missing() or InCombatLockdown() or WS.Locked(inst) end

local SWITCH = { "arena.enabled", "PenUltimate UI PvP frames",
    "PenUltimate UI's frames for a battleground's flag and orb carriers in place of Daylight UI's. Off gives Daylight UI's back as they were." }
if Carriers.STAYS then
    SWITCH[3] = "No effect on retail: Daylight UI's arena frames stay, with their trinkets, diminishing returns, casts and auras."
end

local general = B.rows(WS.General(P, SWITCH[1], SWITCH[2], SWITCH[3], {
    { WS.ResetPosition(P, fixed) },
    "Stack",
    { P.dropdown("Direction", "stack.direction", Carriers.DIRECTIONS), P.px("Gap between frames (px)", "stack.gap", 0, 200, 1) },
}))

local text = {}
for _, part in ipairs({ WS.PercentRows(P), WS.NameRows(P, "Name inside the body (with the rail off)") }) do
    for _, row in ipairs(part) do text[#text + 1] = row end
end

-- == The preview ==

-- Two carriers, as Daylight UI's own test shows: the first takes the column's class, health, Hit and Heal.
local function carrier(t)
    t.UnitIsPlayer, t.UnitReaction = true, 2
    return WS.Fixture(t)
end
local ICONS = ns.WorkspaceIcons.Sample
local SAMPLES = {
    { fixture = carrier({ UnitName = "Dalinar", UnitLastName = "Ashford", UnitPower = 30, UnitPowerMax = 100, portraitClass = "WARRIOR",
        UnitClass = function() return "Warrior", "WARRIOR" end, UnitPowerType = function() return 1, "RAGE" end,
        icons = ICONS({ marker = 8, leader = true, pvp = true, faction = "Horde" }) }), bound = { class = true, other = true } },
    { fixture = carrier({ UnitName = "Vivenna", UnitLastName = "Hale", UnitPower = 6400, UnitPowerMax = 10000, portraitClass = "DRUID",
        UnitClass = function() return "Druid", "DRUID" end, icons = ICONS({ pvp = true, faction = "Horde" }) }),
        bound = { other = true, hp = 86 } },
}
Carriers.Each(function(one, i)
    local s = SAMPLES[i]
    if not s then return end
    WPv.Bind(s.fixture, s.bound)
    ns.UnitSamples.Fixture(one, s.fixture, s.bound, i > 1 and inst or nil)
end)

-- A preview of both, at the live frames' scale and places. Returns its draw(frame), its build(frame), which makes one of them,
-- sample(i), the i-th frame's instance made on first use, and each(fn), fn on every one drawn.
local function preview(key, portraits)
    local made, stage = {}, WPv.NewStage({ inst.key })
    local function sample(i)
        made[i] = made[i] or Player.New({ key = inst.key .. key .. i, unit = inst.unit, description = inst.description,
            store = function() return (inst.Settings()) end, fixture = SAMPLES[i].fixture, sample = true, events = false,
            sealed = true, portraits = portraits })
        made[i].stage = stage
        return made[i]
    end

    -- Lays out n of them (both when nil) and answers the size of both in px.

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

    -- A held setting of the portraits' page is none of the frames' own, so the whole preview is drawn for it.

    local function draw(frame) stage.Draw(frame, lay, not portraits and Workspace.HeldKey() or nil) end

    -- Makes the next one not made yet, ahead of the page (Workspace.StepAhead). False with none left.

    local function build(frame)
        if #made == #SAMPLES then return false end
        stage.Show(frame)
        stage.At(lay, nil, #made + 1)
        return true
    end
    return draw, build, sample, function(fn)
        for _, p in ipairs(made) do if p.Frame() then fn(p) end end
    end
end

-- Not raised: a slider that changes its own footprint (Gap between frames, Height) only
-- finishes the resize on release, not every held step, and the bigger draw costs too many Lua
-- instructions on some sliders (owner, 2026-12-31; test_live_drag_s, the build thread's slider
-- budgets). PvP frames stay at native size until the live redraw is made to keep up at the
-- larger scale.
local draw, build, sample, each = preview(".preview")
local function subject() return sample(1) end
P.sample = subject

local places = ns.WorkspaceIcons.Places("arena", {
    rail = { page = "arena", section = "rail", row = "Name rail" },
    portrait = { page = "portraits", section = "arena" },
})
local parts = WS.Parts("arena", nil, places, each)

-- The page's preview for another page: key names it, portraits() gives the portraits' settings it draws with. Returns its draw,
-- its build and its inputs.
function WC.PreviewOf(key, portraits)
    local show, make, one, every = preview(key, portraits)
    return show, make, { class = true, states = true, instance = function() return one(1) end, parts = WS.Parts("arena", nil, places, every) }
end

Workspace.AddModule({
    id = "arena", label = "PvP frames",
    enabled = SWITCH[1], switch = WS.Switch(P, SWITCH[1], SWITCH[2], SWITCH[3]),
    subtitle = "PenUltimate UI's flag and orb carriers in place of Daylight UI's",
    preview = { class = true, states = true, instance = subject, parts = parts },
    tabs = {
        { id = "general", label = "General", rows = general, specimen = draw, build = build },
        { id = "body", label = "Health", rows = B.rows(WS.Body(P)), specimen = draw, build = build, actions = B.actions("health") },
        { id = "predict", label = "Predictions", rows = B.rows(WS.PredictionRows(P)), specimen = draw, build = build },
        { id = "rail", label = "Rail", rows = B.rows(WS.RailRows(P)), specimen = draw, build = build, actions = B.actions("rail") },
        { id = "text", label = "Text", rows = B.rows(text), specimen = draw, build = build, actions = B.actions("text") },
        { id = "power", label = "Power", rows = B.rows(WS.PowerRows(P)), specimen = draw, build = build, actions = B.actions("power") },
        { id = "icons", label = "Icons", rows = B.rows(ns.WorkspaceIcons.Rows("arena")), specimen = draw, build = build,
            preview = { class = true, states = true, instance = subject, parts = parts, lineup = "icons" } },
    },
})
