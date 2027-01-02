-- The target of target's page (docs/tasks/p2-secondary.yaml, first docs/tasks/p1-tot.yaml): its
-- switch, size, scale and place from the Target, and every layer it draws, each with its color,
-- opacity and size. The rows are the secondary frames' (WorkspaceSecondary.lua) on
-- Player.TargetTarget. The focus target's page is built here too (WorkspaceFocusTarget.lua). Opening
-- a page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls = ns.Workspace, ns.Controls
local WS = ns.WorkspaceSecondary

local WT = {}
ns.WorkspaceTargetTarget = WT

-- The parts of the page of TT, a frame TT.Frame built (TargetTarget.lua): { switch, preview, tabs } for Workspace.AddModule.
-- o: id (its module), noun, host (what it stands beside, in words) and fixture (the unit its preview shows).
function WT.Page(TT, o)
    local P = WS.Binder(TT.inst)
    local B = P.B

    -- A move waits for the fight's end, and a mover locked in unlock mode stays where it is.
    local function fixed() return P.missing() or InCombatLockdown() or TT.Locked() end

    -- X or Y from the host's top left, in reference px (i 1: right, 2: down), read from both spots.
    -- Its reset puts that axis alone back on the dock, beside where the host stands now.
    local function offset(label, i)
        return function(parent)
            local axis = i == 1 and "x" or "y"
            local function get() return math.floor(select(i, TT.Offset()) + 0.5) end
            return Controls.Slider(parent, { label = label, min = -800, max = 800, step = 1,
                disabled = fixed,
                get = get,
                keep = function()
                    local g = TT.KeepSpot()
                    return g and { undo = function()
                        local ok = g.undo()
                        P.changed()
                        return ok
                    end }
                end,
                set = function(v)
                    local x, y = TT.Offset()
                    if i == 1 then x = v else y = v end
                    TT.SetOffset(x, y)
                    P.changed()
                end,
                reset = { isDefault = function() return P.missing() or math.abs(get() - TT.At()[axis]) < 1 end,
                    run = function() if not fixed() then TT.ResetAxis(i); P.changed() end end } })
        end
    end

    local SWITCH = { o.id .. ".enabled", "PenUltimate UI " .. o.noun,
        "PenUltimate UI's " .. o.noun .. " in place of Daylight UI's. Off gives Daylight UI's back as it was." }

    local general = B.rows(WS.General(P, SWITCH[1], SWITCH[2], SWITCH[3], {
            { offset("X from " .. o.host .. " (px)", 1), offset("Y below " .. o.host .. "'s top (px)", 2),
                WS.ResetPosition(P, fixed) },
        }))

    -- The unit is read by polling, so it never starts a ghost wait or a hit flash; those
    -- rows are left out.
    local OMIT = {}
    for _, name in ipairs({ "ghost.on", "ghost.color", "ghost.alpha", "ghost.delay", "ghost.style", "border.damageFlash",
        "border.healFlash", "border.hitColor", "border.hitSize", "border.hitFade", "border.healColor", "border.healFade" }) do
        OMIT[name] = true
    end
    local body = B.rows(WS.Body(P, OMIT))

    local rail = B.rows(WS.RailRows(P))

    local text = {}
    for _, part in ipairs({ WS.PercentRows(P), WS.NameRows(P, "Name inside the body (with the rail off)"), {
        "Caption",
        { B.check("Show caption", "caption.show"), P.swatch("Caption color", "caption.color"),
            P.opacity("Caption opacity (%)", "caption.alpha") },
        { P.px("Caption size (px)", "caption.size", 4, 30, 0.5) },
    } }) do
        for _, row in ipairs(part) do text[#text + 1] = row end
    end

    local draw, preview = WS.Preview(P, WS.Fixture(o.fixture), { class = true, type = "player" })
    Workspace.RaisePreviewCeil(draw)

    return {
        switch = WS.Switch(P, SWITCH[1], SWITCH[2], SWITCH[3]),
        preview = { class = true, type = "player", states = true, instance = preview,
            parts = WS.Parts(o.id, preview, { rail = { page = o.id, section = "rail", row = "Name rail" } }) },
        tabs = {
            { id = "general", label = "General", rows = general, specimen = draw },
            { id = "body", label = "Health", rows = body, specimen = draw, actions = B.actions("health") },
            { id = "predict", label = "Predictions", rows = B.rows(WS.PredictionRows(P)), specimen = draw },
            { id = "rail", label = "Rail", rows = rail, specimen = draw, actions = B.actions("rail") },
            { id = "text", label = "Text", rows = B.rows(text), specimen = draw, actions = B.actions("text") },
            { id = "power", label = "Power", rows = B.rows(WS.PowerRows(P)), specimen = draw, actions = B.actions("power") },
        },
    }
end

-- 042-A's target of target, Pinno the Druid, with mana.
local page = WT.Page(ns.TargetTarget, { id = "targettarget", noun = "target of target", host = "target",
    fixture = { UnitName = "Pinno", UnitLastName = "Ashford", UnitClass = function() return "Druid", "DRUID" end,
        UnitIsPlayer = true, UnitReaction = 5, UnitPower = 7000, UnitPowerMax = 10000 } })

Workspace.AddModule({
    id = "targettarget", label = "Target of target",
    enabled = "targettarget.enabled", switch = page.switch,
    subtitle = "PenUltimate UI's target of target in place of Daylight UI's",
    preview = page.preview, tabs = page.tabs,
})
