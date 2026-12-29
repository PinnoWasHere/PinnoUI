-- Raid R3 round 2 (docs/tasks/raid-r3.yaml corrections.round2): the size paths test a secret
-- before any compare, and a raid crossing ten or twenty applies only what differs.
local stub = require("stub")
local P = require("party_world")
local W = require("raid_world")
local S = require("secret_scan")

local function roster(n)
    stub.groupSize = n
    stub.FireEvent("GROUP_ROSTER_UPDATE")
end

local function join(n)
    local u = "raid" .. n
    stub.units[u] = P.Member("Raider" .. n, "MAGE", 90)
    stub.raidOrder[n] = { unit = u, group = math.floor((n - 1) / 5) + 1 }
    roster(n)
end

-- A raid of n - 1 on the live raid, settled.
local function before(n)
    local _, ns = W.Load({ raid = n - 1 })
    roster(n - 1)
    stub.RunTimers()
    return ns
end

local function done()
    stub.groupSize = nil
    W.Clean()
end

-- Counts each tile's layouts until the returned function stops it.
local function countLayouts(R)
    local counts, olds = {}, {}
    for i = 1, R.GROUPS * R.PER_GROUP do
        local tile = R.Tile(i)
        local old = tile.Layout
        olds[i] = old
        counts[i] = 0
        tile.Layout = function(...)
            counts[i] = counts[i] + 1
            return old(...)
        end
    end
    return counts, function()
        for i, old in ipairs(olds) do R.Tile(i).Layout = old end
    end
end

-- What the fake client holds for a tile's frame and everything under it: each widget's
-- recorded state (points, size, colors, alphas, textures, fonts, shown), widgets by identity.
local SKIP = { __scripts = true, __events = true, __unitEvents = true, __hookParts = true, __refreshes = true,
    __animGroups = true, __shownAnims = true, __playing = true, __assignedAnims = true, __motion = true }

local function value(v, depth)
    local t = type(v)
    if t == "number" then return ("%.5f"):format(v) end
    if t == "string" or t == "boolean" or t == "nil" then return tostring(v) end
    if t ~= "table" then return t end
    if rawget(v, "__type") then return "W:" .. tostring(v) end
    if depth > 3 then return "{...}" end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. value(v[k], depth + 1) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function fingerprint(root)
    local lines, seen = {}, {}
    local function walk(w, path)
        if seen[w] then return end
        seen[w] = true
        local keys = {}
        for k in pairs(w) do
            if type(k) == "string" and k:sub(1, 2) == "__" and not SKIP[k] then keys[#keys + 1] = k end
        end
        table.sort(keys)
        for _, k in ipairs(keys) do lines[#lines + 1] = path .. " " .. k .. " " .. value(rawget(w, k), 1) end
        for i, r in ipairs({ w:GetRegions() }) do walk(r, path .. "/r" .. i) end
        for i, c in ipairs({ w:GetChildren() }) do walk(c, path .. "/c" .. i) end
    end
    walk(root, "tile")
    return lines
end

local function prints(R, n)
    local all = {}
    for i = 1, n do
        local tile = R.Tile(i)
        T.truthy(tile.unit, "tile " .. i .. " runs")
        all[i] = fingerprint(tile.Frame().frame)
    end
    return all
end

-- The first line where a and b part, or nil.
local function parting(a, b)
    for i = 1, math.max(#a, #b) do
        if a[i] ~= b[i] then return ("line %d: %s | %s"):format(i, tostring(a[i]), tostring(b[i])) end
    end
end

-- A value of key's own kind that differs from its default.
local function other(R, key)
    local spec, d = R.SETTINGS[key], R.DEFAULTS[key]
    if spec == "color" then return { 0.91, 0.23, 0.37 } end
    if type(spec) == "table" and spec.lo then
        local v = spec.lo + (spec.hi - spec.lo) * 0.37
        if v == d then v = spec.lo end
        return v
    end
    if type(spec) == "table" then
        for _, choice in ipairs(spec) do
            if choice ~= d then return choice end
        end
    end
    if spec == "switch" then return not d end
end

-- Every look-only setting: the colors, opacities and sources a tile's roster swap draws.
local LOOK = { "fill.source", "fill.from", "fill.to", "fill.alpha", "fill.texture", "fill.grain", "stripe.color", "stripe.pitch",
    "well.color", "well.alpha", "rim.source", "rim.color", "rim.alpha", "underline.color", "underline.alpha",
    "bloom.source", "bloom.color", "bloom.alpha", "bloom.softness", "bloom.spread", "shadow.color", "shadow.alpha",
    "shadow.softness", "shadow.y", "name.color", "name.alpha", "percent.color", "percent.alpha", "strip.fill.source",
    "strip.fill.from", "strip.fill.to", "strip.fill.alpha", "strip.fill.texture", "strip.well.color", "strip.well.alpha", "state.color",
    "state.alpha", "state.fillAlpha", "state.dead.color", "state.dead.alpha", "state.ghost.color",
    "state.ghost.alpha", "state.offline.color", "state.offline.alpha" }

T.test("raid R3 round 2: the look-only settings are exactly Raid.PAINT", function()
    local _, ns = W.Load({ raid = 10 })
    local want, got = {}, {}
    for _, key in ipairs(LOOK) do want[#want + 1] = key end
    for key in pairs(ns.Raid.PAINT or {}) do got[#got + 1] = key end
    table.sort(want)
    table.sort(got)
    T.eq(table.concat(got, " "), table.concat(want, " "))
    W.Clean()
end)

T.test("raid R3 round 2: every size path tests a secret before it compares", function()
    T.eq(table.concat(S.run("raidsize"), "\n"), "", "a size from any caller is tested for secrecy first")
end)

T.test("raid R3 round 2: a secret size reads nothing and changes nothing", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local hidden = stub.Secret(20)
    T.isnil(R.SetupKey(hidden), "SetupKey")
    T.isnil(R.Settings(hidden), "Settings")
    T.falsy(R.Set("width", 90, hidden), "Set")
    T.falsy(R.Copy(hidden, 10), "Copy from")
    T.falsy(R.Copy(10, hidden), "Copy to")
    T.falsy(R.Reset(hidden), "Reset")
    T.falsy(R.SetEditing(hidden), "SetEditing")
    T.isnil(R.StoreKey(hidden), "StoreKey")
    T.eq(R.SizeFor(hidden), 10, "SizeFor reads a secret count as the smallest raid")
    T.isnil(ns.mod.db.raidSizes, "no split mark")
    W.Clean()
end)

T.test("raid R3 round 2: forty tiles on one snapshot fill it once", function()
    local ns = before(11)
    local R, L = ns.Raid, ns.Layout
    local fills, real = 0, L.Fill
    L.Fill = function(...)
        fills = fills + 1
        return real(...)
    end
    R.Apply()
    L.Fill = real
    T.truthy(fills >= 1, "the apply fills its snapshot")
    T.truthy(fills <= 2, ("one fill for the snapshot and at most one for the settings view: got %d"):format(fills))
    done()
end)

for _, n in ipairs({ 11, 21 }) do
    local from, to = n == 11 and 10 or 20, n == 11 and 20 or 40

    T.test("raid R3 round 2: member " .. n .. " joining repaints a look-only difference without a layout", function()
        local ns = before(n)
        local R = ns.Raid

        -- An untouched text's source follows whether its color is set (text-classdark.yaml), and
        -- its shadow with it, so both sizes hold a Solid source: the color alone then differs.

        for _, size in ipairs({ from, to }) do
            for _, t in ipairs({ "name", "percent" }) do T.truthy(R.Set(t .. ".source", "custom", size)) end
        end
        for _, key in ipairs(LOOK) do T.truthy(R.Set(key, other(R, key), to), "Raid " .. to .. " takes " .. key) end
        local grid = R.Layout()
        local was = prints(R, n - 1)
        local counts, restore = countLayouts(R)
        join(n)
        restore()
        local laid, joined = 0, nil
        for i, c in ipairs(counts) do
            if R.Tile(i).unit == "raid" .. n then joined = i else laid = laid + c end
        end
        T.eq(laid, 0, "tiles already running laid out again")
        T.eq(counts[joined], 1, "the new member's tile lays out as it starts")
        T.truthy(R.Layout() == grid, "the grid stays as it was")
        T.eq(R.Tile(1).Store()["rim.color"][1], 0.91, "the tiles draw Raid " .. to .. "'s settings")
        local swapped = prints(R, n)
        T.truthy(parting(was[1], swapped[1]), "the new look shows on the tiles")
        for i = 1, n do R.Tile(i).Layout() end
        local laidOut = prints(R, n)
        for i = 1, n do
            local diff = parting(swapped[i], laidOut[i])
            T.isnil(diff, "tile " .. i .. ": a full layout after the switch changes nothing drawn: " .. tostring(diff))
        end
        done()
    end)

    T.test("raid R3 round 2: member " .. n .. " joining lays a width change out once per tile", function()
        local ns = before(n)
        local R = ns.Raid
        R.Set("width", 60, from)
        R.Set("width", 110, to)
        local counts, restore = countLayouts(R)
        join(n)
        restore()
        for i = 1, n do T.eq(counts[i], 1, "tile " .. i .. " layouts") end
        T.eq(R.Tile(1).Store().width, 110, "the tiles take Raid " .. to .. "'s width")
        done()
    end)

    T.test("raid R3 round 2: member " .. n .. " joining in a fight keeps the old look until it ends", function()
        local ns = before(n)
        local R = ns.Raid
        R.Set("rim.color", { 0.91, 0.23, 0.37 }, to)
        local old = R.Tile(1).Store()["rim.color"][1]
        stub.EnterCombat()
        join(n)
        T.eq(R.Tile(1).Store()["rim.color"][1], old, "the fight keeps Raid " .. from .. "'s look")
        T.truthy(R.Pending(), "the switch waits")
        stub.LeaveCombat()
        T.eq(R.Tile(1).Store()["rim.color"][1], 0.91, "the fight's end takes Raid " .. to .. "'s look")
        done()
    end)
end
