-- The combat edge: the health bar's offset print (Style.COMIC.plate) as the sign of a fight, a part of the unit factory (Player.New's
-- D.parts) on the Player and the Target. It glides out from behind the bar when the unit's fight begins and back in when it
-- ends, as the eye panel opens and closes. "plate.when" can keep it out, or away. Its color, opacity and offset are the material's own
-- "plate." settings. It moves no protected frame.

local _, ns = ...
if not ns.ready then return end

local Player, Render = ns.Player, ns.Render

local function secret(v) return issecretvalue and issecretvalue(v) == true end

local Edge = {}
ns.CombatEdge = Edge

function Edge.New(I, o)
    local P = {}
    local ticker, events
    local out, laid = 0, false

    -- The unit's own fight. The player's, and any preview's, is the instance's.
    local function fighting()
        if I.description.player or o.fixture or o.sealed then return I.InFight() == true end
        local on = I.Game("UnitAffectingCombat", I.unit)
        return not secret(on) and on == true
    end

    local function wants()
        local when = I.Store()["plate.when"]
        return (when == "always" or when == "fight" and fighting()) and 1 or 0
    end

    local function paint()
        local f = I.Frame()
        local m = f and f.health and f.health.material
        if m then Render.MaterialPlate(m, out) end
    end

    local function step(_, dt)
        local time, goal = ns.Daylight.MotionOn() and I.Store()["plate.time"] or 0, wants()
        local pace = time > 0 and dt / time or 1
        out = out < goal and math.min(goal, out + pace) or math.max(goal, out - pace)
        if out == goal then ticker:SetScript("OnUpdate", nil) end
        paint()
    end

    local function wake()
        if laid and ticker and out ~= wants() then ticker:SetScript("OnUpdate", step) end
    end

    P.Fighting, P.Colors = wake, paint

    -- Another unit's print comes out from behind its bar.
    function P.Swap()
        if not (laid and I.Present()) then return end
        out = 0
        paint()
        wake()
    end

    function P.Layout()
        local f = I.Frame()
        if not (f and f.frame) then return end
        ticker = ticker or CreateFrame("Frame", nil, f.frame)
        if laid then
            paint()
            return wake()
        end
        laid, out = true, wants()
        paint()
    end

    function P.Start()
        if not (I.description.player or o.fixture or o.sealed) then
            if not events then
                events = CreateFrame("Frame")
                events:SetScript("OnEvent", wake)
            end
            events:RegisterUnitEvent("UNIT_FLAGS", I.unit)
        end
        P.Layout()
    end

    function P.Stop()
        laid = false
        if events then events:UnregisterAllEvents() end
        if ticker then ticker:SetScript("OnUpdate", nil) end
    end

    -- 0 behind the bar to 1 out, as drawn.
    function P.Out() return out end
    return P
end

for _, name in ipairs({ "player", "target" }) do
    local D = Player.UNITS[name]
    local parts = { unpack(D.parts or {}) }
    parts[#parts + 1] = Edge
    D.parts = parts
end
