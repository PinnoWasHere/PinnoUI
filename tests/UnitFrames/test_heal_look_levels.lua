local stub = require("stub")
local W = require("raid_world")
require("former_look").Use()

-- A heal look picked while the frames are up draws in the order the next layout gives it: its parts
-- stand level with the heal bars from the first paint, whichever end it fills from.

local function levels(f)
    local k, heals = f.predict.lookParts, f.predict.heals:GetFrameLevel()
    return ("fit %d, others' %d, line %d, tip %d over the heal bar"):format(k.fit:GetFrameLevel() - heals, k.fitOther:GetFrameLevel() - heals,
        k.lineGate:GetFrameLevel() - heals, k.glowGate:GetFrameLevel() - heals)
end

-- The unit frames, the party's tiles and, with raid, the raid's, up in a flat heal look and then in
-- Flow: { [unit frame] = "in order", or "mirrored" where the fill grows from the right }.
local function flow(raid)
    local DUI, ns = W.Load({ party = true, on = false })
    local Player, made = ns.Player, {}
    local new = Player.New
    Player.New = function(...)
        local I = new(...)
        made[#made + 1] = I
        return I
    end
    DUI:Set("UnitFrames", "colors.healStyle", "flat")
    stub.units.target = { name = "Sapper", class = "MAGE", health = 64, maxHealth = 100, pct = 64, level = 58, guid = "Creature-0-1-1-1-1-T" }
    for _, unit in ipairs({ "targettarget", "focus", "pet" }) do stub.units[unit] = stub.units.target end
    for _, I in ipairs({ Player.Production, Player.Target, Player.TargetTarget, Player.Focus, Player.Pet }) do
        ns.mod.db[I.key].enabled = true
        I.Apply()
        made[#made + 1] = I
    end
    if raid then
        W.Raid(5)
        ns.Daylight.SetOwn("raid.enabled", true)
    end
    for i = 1, 4 do made[#made + 1] = ns.Party.Tile(i) end
    stub.RunTimers()
    DUI:Set("UnitFrames", "colors.healStyle", "flow")
    stub.RunTimers()
    local seen = {}
    for _, I in ipairs(made) do
        local f = I.Frame()
        if f and f.px and f.frame:IsVisible() then
            I.Colors()
            local name = I.description.name or I.key
            local first = levels(f)
            I.Layout()
            T.eq(first, levels(f), name)
            seen[name] = I.HealsLeft() and "mirrored" or "in order"
        end
    end
    return seen
end

T.test("heal look: every frame draws Flow in its settled order from its first paint", function()
    local seen = flow()
    for name, how in pairs(flow(true)) do seen[name] = seen[name] or how end
    local out = {}
    for name, how in pairs(seen) do out[#out + 1] = name .. " " .. how end
    table.sort(out)
    T.eq(table.concat(out, ", "), "focus in order, party mirrored, pet in order, player in order, raid mirrored, target mirrored, targettarget mirrored")
end)
