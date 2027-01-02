local G, P, H, stub = require("group_parity"), require("parity"), require("pu_harness"), require("stub")
local Client = require("aura_client")

-- The Party's and the Raid's settings that show only in a fight, as an icon or a cast comes or ends, with a spell list or in a
-- party (G.LATER): each is set to two values, what it is for is played under both, and the live tiles must differ.

local function signature(w) return P.Signature(P.Pieces(w:side("live"))) end

-- Passes n frames of dt seconds on PenUltimate UI's own frames, with a picture of the live tiles after each.
local function frames(w, n, dt)
    local out = {}
    for _ = 1, n do
        stub.Advance(dt)
        for _, d in ipairs(H.OnUpdateFrames()) do
            if d.ours and d.frame:GetScript("OnUpdate") then stub.RunOnUpdate(d.frame, dt) end
        end
        out[#out + 1] = signature(w)
    end
    return table.concat(out, "\n")
end

local function fight(w)
    stub.EnterCombat()
    stub.RunTimers()
    local inside = signature(w)
    stub.LeaveCombat()
    stub.RunTimers()
    return inside
end

-- A member's cast that ends as how says.
local function cast(how)
    return function(w)
        for _, e in ipairs(w:pairs_()) do
            if e.live.cast then
                w.casts = {}
                e.m.cast, e.m.castState = e.m.cast or "Frostbolt", how
                w:cast(e.live, e.m)
                w.casting = nil
                return frames(w, 8, 0.05)
            end
        end
    end
end

-- The spells of kind the group shows, on a list of the player's.
local function listed(mode)
    return function(w)
        local ids = {}
        for i = 1, mode == "only" and 1 or 60 do ids[i] = 900000 + i end
        if mode == "hide" then ids[61] = G.HEAL end
        w.DUI:Set("UnitFrames", "auraLists.hidden.mode", mode)
        w.DUI:Set("UnitFrames", "auraLists.hidden.spells", table.concat(ids, " "))
        w.neverSecret = true
    end
end

local function drawn(w)
    w:diff()
    return signature(w)
end

-- The seconds each icon takes to drop in, as the client plays it.
local function drop(w)
    local out = {}
    for _, e in ipairs(w:pairs_()) do
        local S = w.ns.PlayerAuras.For(e.live.key).Set()
        for _, kind in ipairs({ "buff", "debuff" }) do
            for _, btn in ipairs(S[kind] and Client.Placed(S[kind].container) or {}) do
                for _, g in ipairs(btn.__shownAnims or {}) do
                    for _, a in ipairs(g.__anims or {}) do out[#out + 1] = tostring(a:GetDuration()) end
                end
            end
        end
    end
    table.sort(out)
    return table.concat(out, " ")
end

local ALL, CASTS = { false, true }, { false }
-- { tab, label, the two values, play(w), before(w) }, for { the party, the raid }.
local LIST = {
    { ALL, "Icons", "Show leader crown in combat", { true, false }, fight },
    { ALL, "Icons", "Show role icon in combat", { true, false }, fight },
    { CASTS, "Cast", "Burst speed", { 0, 30 }, cast("normal") },
    { CASTS, "Cast", "Slash color", { { 1, 0, 0 }, { 0, 1, 0 } }, cast("interrupted") },
    { CASTS, "Cast", "Shard color", { { 1, 0, 0 }, { 0, 1, 0 } }, cast("interrupted") },
    { CASTS, "Cast", "Shatter speed", { 0.25, 3 }, cast("interrupted") },
    { ALL, "Auras", "Drop in time (ms)", { 0, 300 }, drop },
    { ALL, "Auras", "Buffs and debuffs", { "line", "stack" }, signature, function(w)
        for _, kind in ipairs({ "buff", "debuff" }) do
            for k, v in pairs({ anchor = "tile", side = "right", grow = "right" }) do w:key(kind .. "." .. k, v) end
        end
    end },
    { ALL, "Auras", "Debuff time size", { 6, 30 }, signature, function(w)
        w:key("auraLook.style", "quiet")
        w:key("debuff.timer", true)
    end },
    { ALL, "Auras", "Buff hide list", { "none", "hidden" }, drawn, listed("hide") },
    { ALL, "Auras", "Buff show-only list", { "none", "hidden" }, drawn, listed("only") },
    { ALL, "Auras", "Debuff hide list", { "none", "hidden" }, drawn, listed("hide") },
    { ALL, "Auras", "Crowd control hide list", { "none", "hidden" }, drawn, listed("hide") },
}

local held = { ["Use raid frames in a party"] = true }
for _, x in ipairs(LIST) do
    held[x[3]] = true
    for _, raid in ipairs(x[1]) do
        T.test(("effects: %s, %s / %s"):format(raid and "raid" or "party", x[2], x[3]), function()
            local w = G.load({ raid = raid })
            for _, kind in ipairs({ "buff", "debuff", "cc" }) do w:key(kind .. ".count", 3) end
            if x[6] then x[6](w) end
            w:open(w.id, x[2])
            local seen = {}
            for i = 1, 2 do
                w:put(w.id, x[2], x[3], x[4][i])
                w:diff()
                seen[i] = x[5](w)
            end
            T.truthy(type(seen[1]) == "string" and seen[1] ~= "", "something is drawn")
            T.truthy(seen[1] ~= seen[2], "the setting changes the frame")
        end)
    end
end

T.test("effects: raid, General / Use raid frames in a party", function()
    local w = G.load({})
    local function shown()
        stub.RunDrivers()
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        stub.RunTimers()
        return #w:pairs_()
    end
    T.truthy(shown() > 0, "the party shows")
    w:put("party", "General", "Use raid frames in a party", true)
    T.eq(shown(), 0, "the raid frames take its place")
end)

T.test("effects: every setting the sweeps leave to this file has its test", function()
    for label in pairs(G.LATER) do T.truthy(held[label], label) end
end)
