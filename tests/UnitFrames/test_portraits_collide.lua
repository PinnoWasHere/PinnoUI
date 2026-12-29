local stub = require("stub")
local W = require("target_world")
local PW = require("party_world")
local drawn = require("drawn")

-- At the owner's defaults the portraits keep clear of what the frames draw beside them
-- (docs/tasks/p3-portraits.yaml): the name and level on the rails, the rank rail and crest, the
-- bar texts, the aura rows and the Party's dispel cue, with long names. The status icons ride on
-- the portrait by design (D12), so they are not counted. Nothing moves to keep them clear: a
-- portrait the player sets larger or moves may cover a neighbor. PinnoUI's frames draw no raid
-- marker.

local LONG = "Wolfeschlegelsteinhausenbergerdorff"

local function overlap(a, b)
    return a.l < b.r - 1e-6 and b.l < a.r - 1e-6 and a.b < b.t - 1e-6 and b.b < a.t - 1e-6
end

local function boxOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p.Box() end
    end
end

-- Every drawn region of the frame's texts, rails and aura rows: name -> region.
local function neighbours(ns, inst, f)
    local out = {}
    for name, fs in pairs(f.text or {}) do
        if type(fs) == "table" and fs.GetObjectType and fs:GetObjectType() == "FontString" then out["text." .. name] = fs end
    end
    for _, key in ipairs({ "rail", "rankRail" }) do
        local r = f[key]
        if r and r.frame then out[key] = r.frame end
    end
    local A = ns.PlayerAuras.For(inst.key, inst.unit, inst.description.auraRules)
    local S = A and A.Set and A.Set()
    for _, kind in ipairs({ "buff", "debuff", "dispel", "private" }) do
        local row = S and S[kind]
        local c = type(row) == "table" and (row.container or (row.GetObjectType and row))
        if c then out["auras." .. kind] = c end
    end

    -- Each private slot, and the dispel cue's square and tint as drawn.

    for i, slot in ipairs(S and S.private and S.private.slots or {}) do out["auras.private" .. i] = slot end
    local d = S and S.dispel
    if d then
        for _, key in ipairs({ "square", "tint" }) do
            if d[key] then out["auras.dispel." .. key] = d[key] end
        end
    end
    return out
end

local function clear(ns, inst, what)
    local f = inst.Frame()
    local box = boxOf(inst)
    T.truthy(box and box:IsShown(), what .. ": the portrait shows")
    local pr = drawn.rect(box)
    T.truthy(pr, what .. ": the portrait has a place")
    local checked = 0
    for name, r in pairs(neighbours(ns, inst, f)) do
        if r:IsVisible() then
            local rr = drawn.rect(r)
            if rr then
                checked = checked + 1
                T.falsy(overlap(pr, rr), what .. ": the portrait clears " .. name)
            end
        end
    end
    return checked
end

T.test("portraits clear the player's and target's rails, texts and auras, long names too", function()
    local _, ns = W.load({ target = W.ally({ name = LONG, class = "WARLOCK" }), before = function()
        stub.units.player.name = LONG
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.units.target.pvp, stub.units.target.leader = true, true
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.mod.db.portraits.enabled, ns.mod.db.portraits.player, ns.mod.db.portraits.target = true, true, true
    ns.Portrait.Apply()
    W.retarget(stub.units.target)
    local n = clear(ns, ns.Player.Production, "player")

    -- The rail and the buffs: an empty debuff row takes no room.

    T.truthy(n >= 2, "the player's neighbours checked: " .. n)
    n = clear(ns, ns.Player.Target, "target")
    T.truthy(n >= 3, "the target's neighbours checked: " .. n)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits: the clearance check finds a portrait moved over the target's name rail", function()
    local _, ns = W.load({ target = W.ally({ name = LONG }) })
    ns.mod.db.portraits.enabled, ns.mod.db.portraits.player, ns.mod.db.portraits.target = true, true, true
    ns.mod.db.portraits.targetX = 60
    ns.Portrait.Apply()
    W.retarget(stub.units.target)
    local inst = ns.Player.Target
    local pr = drawn.rect(boxOf(inst))
    local hit = {}
    for name, r in pairs(neighbours(ns, inst, inst.Frame())) do
        local rr = r:IsVisible() and drawn.rect(r)
        if rr and overlap(pr, rr) then hit[#hit + 1] = name end
    end
    table.sort(hit)
    T.truthy(#hit > 0, "an overlap is found: " .. table.concat(hit, ", "))
end)

T.test("portraits clear a ranked mob's rank rail and crest and its name rail", function()
    local _, ns = W.load({ target = W.mob({ name = LONG, classification = "rareelite" }) })
    ns.mod.db.portraits.enabled, ns.mod.db.portraits.player, ns.mod.db.portraits.target = true, true, true
    ns.Portrait.Apply()
    W.retarget(stub.units.target)
    T.truthy(ns.Player.Target.Frame().rankRail, "the rank rail")
    T.truthy(clear(ns, ns.Player.Target, "rare elite") >= 3)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("party portraits clear the member's rail, percent, aura rows and dispel cue, rows on either side", function()
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    for _, side in ipairs({ "right", "left" }) do
        ns.Party.Set("buff.side", side)
        ns.Party.Set("debuff.side", side)
        for i = 1, 2 do
            local tile = ns.Party.Tile(i)
            if tile and tile.Present() then
                -- The fake header assigns units but places no button: put each on the screen.
                local b = tile.Frame().health
                for _ = 1, 10 do
                    local p = (rawget(b, "__points") or {})[1]
                    if not p or b == UIParent then break end
                    b = type(p[2]) == "table" and p[2] or b:GetParent()
                end
                if b ~= UIParent and #(rawget(b, "__points") or {}) == 0 then
                    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 600, -300 * i)
                    b:SetSize(200, 40)
                end
                T.truthy(clear(ns, tile, "party " .. i .. " rows " .. side) >= 2)
            end
        end
    end
    PW.Clean()
end)
