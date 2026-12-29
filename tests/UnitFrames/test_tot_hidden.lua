local stub = require("stub")
local TW = require("tot_world")
local SW = require("secondary_world")
require("former_look").Use()

-- A group member the client hides (docs/tasks/p2-secondary.yaml, native fix ToT). In an instance
-- the client answers UnitClass, and may answer UnitIsPlayer and UnitReaction, with secrets for
-- the target's target. The frame reads the member's class from its group token, as Daylight UI's
-- UF.UnitColor and classOf do (UnitFrames.lua:3794-3820); outside the group a hidden player
-- takes the client's color for the hidden class (test_hidden_class.lua), Dark when it gives none, and a hidden unit Daylight UI's
-- neutral gray.

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

-- The game's reads named in which answer secrets for unit.
local CLASS = { "UnitClass", "UnitClassBase" }
local IDENTITY = { "UnitClass", "UnitClassBase", "UnitIsPlayer", "UnitReaction", "UnitIsTapDenied" }

-- The game's own reads, put back before each hide so no test sees another's.
local REAL = {}
for _, name in ipairs(IDENTITY) do REAL[name] = _G[name] end

local function hide(unit, which)
    for name, fn in pairs(REAL) do _G[name] = fn end
    for _, name in ipairs(which) do
        local real = REAL[name]
        _G[name] = function(u, ...)
            if u ~= unit then return real(u, ...) end
            local r = { real(u, ...) }
            for i = 1, math.max(#r, 1) do r[i] = stub.Secret(r[i]) end
            return unpack(r, 1, math.max(#r, 1))
        end
    end
end

local function pooter()
    local p = TW.ally({ class = "PALADIN", name = "Pooter", guid = "Player-1-0000POOTER" })
    p.health, p.pct = 920, 92
    return p
end

local function classFill(ns, f, token, what)
    local pair = ns.Style.M028.classes[token]
    sameColor(f.material.border.color, pair[1], what .. ": the border in the class pair's start")
    T.truthy(f.material.mode ~= "flat", what .. ": the fill in the class pair, not Dark: " .. tostring(f.material.mode))
    if f.railBox then sameColor(f.railBox.border.color, pair[1], what .. ": the rail's edge") end
end

local function shows92(f, what)
    local lo, hi = f.health:GetMinMaxValues()
    near(stub.Plain(f.health:GetValue()) / hi, 0.92, what .. ": 92% filled", 1e-6)
    T.eq(lo, 0, what .. ": from 0")
end

for _, set in ipairs({ { "class", CLASS }, { "identity", IDENTITY } }) do
    T.test("tot hidden " .. set[1] .. ": a party Paladin draws her class pair at 92%, both reversals", function()
        for _, reverse in ipairs({ false, true }) do
            local p = pooter()
            local DUI, ns = TW.load({ on = false, tot = p, before = function()
                stub.units.party1 = p
                hide("targettarget", set[2])
            end })
            DUI:Set("UnitFrames", "targettarget.reverseFill", reverse)
            ns.mod.db.targettarget.enabled = true
            ns.Player.TargetTarget.Apply()
            TW.poll(ns, 2)
            local f = ns.Player.TargetTarget.Frame()
            local what = set[1] .. " reverse " .. tostring(reverse)
            classFill(ns, f, "PALADIN", what)
            T.eq(f.material.fillFrom, reverse and "left" or "right", what .. ": Daylight UI's end")
            shows92(f, what)
            T.eq(table.concat(stub.errors, "\n"), "")
        end
    end)
end

T.test("tot hidden: the player as the target's target (tanking) draws the player's class", function()
    local DUI, ns = TW.load({ on = false, tot = nil })
    stub.units.targettarget = stub.units.player
    hide("targettarget", IDENTITY)
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    stub.UnitWatch()
    TW.poll(ns, 2)
    classFill(ns, ns.Player.TargetTarget.Frame(), "MAGE", "self")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("tot hidden: a member who arrives while shown repaints on the poll", function()
    hide("targettarget", {})
    local _, ns = TW.load({ tot = TW.mob({ reaction = 2 }) })
    local f = ns.Player.TargetTarget.Frame()
    sameColor(f.material.border.color, ns.Style.M028.reactions.HOSTILE[1], "a hostile NPC first")
    local p = pooter()
    stub.units.party1 = p
    hide("targettarget", IDENTITY)
    stub.units.targettarget = p
    TW.poll(ns, 2)
    classFill(ns, f, "PALADIN", "after the swap")
end)

T.test("tot hidden: a hidden player whose class color the client does not give stays Dark, and a hidden unit neutral", function()
    local _, ns = TW.load({ tot = TW.ally({ class = "PALADIN" }), before = function() hide("targettarget", CLASS) end })
    local f = ns.Player.TargetTarget.Frame()

    -- The fake game holds no color for a Paladin.

    T.eq(f.material.mode, "flat", "Dark")

    local _, ns2 = TW.load({ tot = TW.ally({ class = "PALADIN" }), before = function() hide("targettarget", IDENTITY) end })
    local g = ns2.Player.TargetTarget.Frame()
    sameColor(g.material.border.color, ns2.Style.NPC_NEUTRAL, "who it is hidden: Daylight UI's neutral")
end)

T.test("tot hidden: a hostile NPC keeps its reaction pair, both reversals", function()
    hide("targettarget", {})
    for _, reverse in ipairs({ false, true }) do
        local DUI, ns = TW.load({ on = false, tot = TW.mob({ reaction = 2, health = 92, pct = 92 }) })
        DUI:Set("UnitFrames", "targettarget.reverseFill", reverse)
        ns.mod.db.targettarget.enabled = true
        ns.Player.TargetTarget.Apply()
        local f = ns.Player.TargetTarget.Frame()
        sameColor(f.material.border.color, ns.Style.M028.reactions.HOSTILE[1], "hostile")
        T.eq(f.material.fillFrom, reverse and "left" or "right", "Daylight UI's end")
        shows92(f, "hostile")
    end
end)

T.test("focus hidden: a party Paladin on focus draws her class pair", function()
    local p = pooter()
    local _, ns = SW.load({ focus = p, on = "focus", before = function()
        stub.units.party1 = p
        hide("focus", IDENTITY)
    end })
    classFill(ns, ns.Player.Focus.Frame(), "PALADIN", "focus")
    shows92(ns.Player.Focus.Frame(), "focus")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("pet hidden: a pet whose identity is hidden reads Daylight UI's neutral, no error", function()
    local _, ns = SW.load({ pet = SW.beast(), on = "pet", before = function() hide("pet", IDENTITY) end })
    local f = ns.Player.Pet.Frame()
    T.truthy(f.material.mode ~= "flat", "never Dark: a pet is no player")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
