local G = require("group_parity")
local P = require("parity")
local stub = require("stub")

-- Members' icons in the group previews, for a class picked for yourself and for private ones.

local function same(w, what)
    local d = w:diff()
    T.eq(#d, 0, what .. ":\n" .. P.Text(d, 8))
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

-- The preview's tiles as pieces.
local function drawn(w) return P.Pieces(w:drawn()) end

T.test("parity: a class picked on the Player page is the subject's when Party and Raid open", function()
    for _, raid in ipairs({ false, true }) do
        local w = G.load({ raid = raid })
        w:open("player")
        w:pick("ROGUE")
        w:open(w.id, "General")
        same(w, w.id)
    end
end)

T.test("parity: a private icon's tint is excused, another opacity than the live row's is not", function()
    for _, raid in ipairs({ false, true }) do
        local w = G.load({ raid = raid, before = function(w) w:key("private.count", 2) end })
        w:open(w.id, "Auras")
        same(w, w.id)
        local live = w.live
        T.eq(#w:since(live), 0, w.id .. ", alike at one opacity")
        w:key("private.alpha", 0.5)
        w.ns.Workspace.Refresh()
        stub.RunTimers()
        w:frames()
        local d = w:since(live)
        T.truthy(#d >= 2, w.id .. ", the icons differ: " .. #d)
        for _, x in ipairs(d) do
            T.truthy(x.name:find("%.private%["), w.id .. ": " .. x.name)
            T.eq(x.what, "color", x.name)
        end
    end
end)

T.test("parity: a class picked for yourself leaves every member's icons as yourself is hidden, and comes back with you", function()
    for _, quiet in ipairs({ false, true }) do
        local function world(class)
            return G.load({ class = class, before = function(w)
                w:key("showPlayer", true)
                w:key("buff.count", 3)
                w:key("debuff.count", 2)
                w:key("auraLook.on", quiet)
                w.DUI:Set("general", "borderColor", "class")
                w.DUI:Set("general", "shadowColor", "class")
                stub.RunTimers()
            end })
        end
        local w = world("MAGE")
        w:open("party", "General")
        w:pick("WARRIOR")
        w:diff()

        -- The comparison made the live player a Warrior. The game has the Mage back.

        stub.units.player.class, stub.units.player.className = "MAGE", "MAGE"
        w:put("party", "General", "Show yourself", false)
        same(w, "yourself hidden, Quiet look " .. tostring(quiet))
        w:put("party", "General", "Show yourself", true)
        w:diff()
        local seen = drawn(w)
        w = world("WARRIOR")
        w:open("party", "General")
        w:put("party", "General", "Show yourself", false)
        w:put("party", "General", "Show yourself", true)
        w:diff()
        local d = P.Match(w.live, seen)
        T.eq(#d, 0, "yourself back, Quiet look " .. tostring(quiet) .. ":\n" .. P.Text(d, 6))
    end
end)

T.test("parity: with the Quiet look off, a class picked for yourself lights the buffs as that class's player sees", function()
    local function world(class, set)
        return G.load({ class = class, before = function(w)
            w:key("showPlayer", true)
            w:key("buff.count", 3)
            w:key("auraLook.on", false)
            for k, v in pairs(set) do w.DUI:Set("general", k, v) end
            stub.RunTimers()
        end })
    end
    local function buffs(list)
        local out = {}
        for _, p in ipairs(list) do if p.name:find("%.buffs%[") then out[#out + 1] = p end end
        return out
    end
    for i, set in ipairs({ { glow = "neon", glowColor = "class" }, { glow = "soft", glowColor = "accent", accent = "classGradient" },
        { glow = "neon", glowColor = "classGradient" }, { glow = "soft", accent = "class", accentSoftness = 0.4 },
        { borderColor = "class", shadowColor = "class" }, { borderColor = "accent", accent = "classGradient" } }) do
        local w = world("MAGE", set)
        w:open("party", "Auras")
        w:pick("WARRIOR")
        w:diff()
        local drawn = buffs(P.Pieces(w:drawn()))
        w = world("WARRIOR", set)
        w:open("party", "Auras")
        w:diff()
        local live = buffs(w.live)
        local d = P.Match(live, drawn)
        T.truthy(#live > 20, "the buffs are drawn")
        T.eq(#d, 0, "case " .. i .. ":\n" .. P.Text(d, 6))
    end
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
