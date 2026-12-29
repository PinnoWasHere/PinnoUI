local stub = require("stub")
local W = require("plates_world")

-- Hostile players' faction crest and guild line beside the rail (docs/tasks/p2-plates.yaml
-- "pvp crest", owner 2026-12-17). Daylight UI centers the name above the bar and hangs its
-- faction crest left of the name's text (Plate.PlaceFaction), so the crest's place follows the
-- name's length and fell on the rail's level compartment for short names. A guild line sat
-- under the rail, between it and the bar. Now the crest stands left of the rail, whole, and a
-- guild line the set shows (guild C) stands over the rail with no gap under it.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- Letters 0.55 of the font's size wide; color codes take no room.
local EM = 0.55
local function plainOf(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function sized(fs)
    local _, size = fs:GetFont()
    local t = fs:GetText()
    if type(t) ~= "string" then return 0 end
    return #plainOf(t) * (size or 10) * EM, size or 10
end

-- == Where a region stands, worked out from its anchors ==
--
-- Screen px from the bar holder's bottom left, y up: left, right, bottom, top. Offsets and sizes
-- are in each region's own units. A text with no width set is as wide as its string and as tall
-- as its font.

local function scaleOf(r) return r:GetEffectiveScale() end

local function sizeOf(r)
    local w, h = rawget(r, "__w"), rawget(r, "__h")
    if rawget(r, "__type") == "FontString" then
        local tw, size = sized(r)
        if not w or w == 0 then w = tw end
        if not h or h == 0 then h = size end
    end
    return w or 0, h or 0
end

local rect
local function at(R, where, axis)
    if axis == "x" then
        if where:find("LEFT") then return R[1] elseif where:find("RIGHT") then return R[2] end
        return (R[1] + R[2]) / 2
    end
    if where:find("TOP") then return R[4] elseif where:find("BOTTOM") then return R[3] end
    return (R[3] + R[4]) / 2
end

rect = function(r, base, depth)
    depth = depth or 0
    assert(depth < 30, "anchor chain too deep")
    if r == base then
        local e = scaleOf(base)
        return { 0, base:GetWidth() * e, 0, base:GetHeight() * e }
    end
    local e = scaleOf(r)
    local x, y = {}, {}
    for _, p in ipairs(rawget(r, "__points")) do
        if p[1] == "ALL" then return rect(p[2] or rawget(r, "__parent"), base, depth + 1) end
        local point, rel, relPoint, ox, oy = p[1], p[2], p[3], p[4], p[5]
        if type(rel) == "number" then rel, relPoint, ox, oy = nil, point, rel, relPoint end
        rel = rel or rawget(r, "__parent")
        relPoint = relPoint or point
        local R = rect(rel, base, depth + 1)
        local ax, ay = at(R, relPoint, "x") + (ox or 0) * e, at(R, relPoint, "y") + (oy or 0) * e
        x[point:find("LEFT") and "l" or point:find("RIGHT") and "r" or "c"] = ax
        y[point:find("TOP") and "t" or point:find("BOTTOM") and "b" or "c"] = ay
    end
    local w, h = sizeOf(r)
    w, h = w * e, h * e
    local l = x.l or (x.r and x.r - w) or (x.c and x.c - w / 2)
    local rr = x.r or (l and l + w)
    local b = y.b or (y.t and y.t - h) or (y.c and y.c - h / 2)
    local t = y.t or (b and b + h)
    if x.l and x.r then rr = x.r end
    if y.b and y.t then t = y.t end
    return { l, rr, b, t }
end

local function overlap(a, b)
    return a[1] < b[2] - 1e-6 and b[1] < a[2] - 1e-6 and a[3] < b[4] - 1e-6 and b[3] < a[4] - 1e-6
end

local function hordeWorld(settings)
    local DUI, ns = W.load()
    stub.units.player.faction = "Horde"
    for key, v in pairs(settings or {}) do DUI:Set("Nameplates", key, v) end
    stub.RunTimers()
    return DUI, ns
end

local function alliance(name, level, guild)
    local u = W.hostilePlayer(name, "MAGE")
    u.faction, u.level, u.guild = "Alliance", level, guild
    return u
end

local function run(name, fn)
    T.test(name, function()
        stub.measure = sized
        local ok, err = pcall(fn)
        stub.measure = nil
        if not ok then error(err, 0) end
    end)
end

-- The owner's plates (temp/reviews/plates-pvp-crest-1.png, -2.png, -3.png, plates-guild.png)
-- and the level widths around them: a one-, two- and three-character level, a long and a short
-- name, with and without a guild line.
local CASES = {
    { "Magebe Withyou", 26 },
    { "Cellest Lunetooth", 40, "Ticklemonsters" },
    { "RyanocerosThornweaver", 60, "Pandemonium" },
    { "Geheran Loruum", 44 },
    { "Bizran Bigsmoke", 32, "Adventurers of Azeroth" },
    { "Bo", 7 },
    { "Bo", 100, "Ticklemonsters" },
    { "Magebe Withyou", 100 },
}

for _, set in ipairs({ "other", "target" }) do
    run("pvp crest: Daylight UI's faction crest stands whole left of the rail, " .. set, function()
        local _, ns = hordeWorld()
        for i, c in ipairs(CASES) do
            local unit = "nameplate" .. i
            local p = W.show(unit, alliance(c[1], c[2], c[3]))
            if set == "target" then W.target(unit) end
            local s = skin(ns, p)
            local what = c[1] .. " " .. c[2] .. (c[3] and " <" .. c[3] .. ">" or "")
            T.eq(s.set, set, what .. ": set")
            T.truthy(s.rail:IsShown(), what .. ": the rail shows (" .. tostring(s.railWhy) .. ")")
            local icon = p.factionIcon
            T.truthy(icon:IsShown() and p.factionOn, what .. ": Daylight UI shows the crest")
            T.falsy(s.held[icon], what .. ": the crest is never held")
            local hp = s.pieces.hp
            local crest = rect(icon, hp)
            local w, h = sizeOf(icon)
            T.truthy(w > 0 and h > 0, what .. ": the crest keeps Daylight UI's size")
            for _, f in ipairs({ s.levelBox, s.rail }) do
                if f:IsShown() then
                    T.falsy(overlap(crest, rect(f, hp)), what .. ": the crest clear of the rail ("
                        .. table.concat(crest, ", ") .. " vs " .. table.concat(rect(f, hp), ", ") .. ")")
                end
            end
            local box = rect(s.levelBox:IsShown() and s.levelBox or s.rail, hp)
            T.truthy(crest[2] <= box[1] + 1e-6, what .. ": the crest's right " .. crest[2] .. " left of the rail " .. box[1])

            -- Centered on the rail's face.

            local face = (s.railBase + s.railTop) / 2
            local barTop = select(3, ns.Plates.BarBox(s))
            local mid = (crest[3] + crest[4]) / 2 / icon:GetEffectiveScale()
            local want = hp:GetHeight() - barTop + face
            T.truthy(math.abs(mid - want) < 0.01, what .. ": the crest on the rail's face, " .. mid .. " vs " .. want)
            if set == "target" then W.target(nil) end
        end
        noErrors()
    end)

    run("pvp crest: a shown guild line stands on the rail, no gap, under the aura rows, " .. set, function()
        local _, ns = hordeWorld()
        ns.mod.db.plates.showGuild = true
        ns.Plates.Repaint()
        for i, c in ipairs(CASES) do
            local unit = "nameplate" .. i
            local p = W.show(unit, alliance(c[1], c[2], c[3]))
            if set == "target" then W.target(unit) end
            local s = skin(ns, p)
            local what = c[1] .. " " .. c[2]
            T.truthy(s.rail:IsShown(), what .. ": the rail shows (" .. tostring(s.railWhy) .. ")")

            -- The rail stands on the bar as it does with no guild line.

            local lift = ns.Daylight.Plates.ComboLift(p)
            T.eq(s.railBase, lift > 0 and select(3, ns.Plates.BarBox(s)) + lift or 0, what .. ": the rail on the bar")
            if c[3] then
                T.truthy(p.sub:IsShown(), what .. ": Daylight UI shows the guild line")
                T.eq(p.sub:GetAlpha(), 1, what .. ": the guild line shown")
                local hp = s.pieces.hp
                local g = rect(p.sub, hp)
                local e = hp:GetEffectiveScale()
                local barTop = select(3, ns.Plates.BarBox(s))
                local railTop = (hp:GetHeight() - barTop + s.railTop) * e
                T.truthy(g[3] >= railTop - 1e-6, what .. ": the guild line over the rail's top")
                T.truthy(g[3] - railTop <= 1 * e + 1e-6, what .. ": no gap under the guild line: " .. (g[3] - railTop))
                local ceiling = (hp:GetHeight() - barTop + s.nameTop) * e
                T.truthy(g[4] <= ceiling + 1e-6, what .. ": the guild line under the aura rows")
                T.falsy(overlap(g, rect(s.rail, hp)), what .. ": the guild line clear of the rail")
                T.falsy(overlap(g, rect(s.levelBox, hp)), what .. ": the guild line clear of the level box")
            end

            -- The name's box ends inside the rail, before its bevel.

            local nb = rect(s.nameText, s.pieces.hp)
            local rb = rect(s.rail, s.pieces.hp)
            local cut = ns.Style.PLATES.rail.cut * s.k * s.u * s.pieces.hp:GetEffectiveScale()
            T.truthy(nb[2] <= rb[2] - cut + 1e-6, what .. ": the name ends before the bevel")
            if set == "target" then W.target(nil) end
        end
        noErrors()
    end)
end

run("pvp crest: the rail standing down gives the crest and the guild line back to Daylight UI", function()
    local DUI, ns = hordeWorld()
    local p = W.show("nameplate1", alliance("Magebe Withyou", 26, "Ticklemonsters"))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown())
    T.truthy(rawget(p.factionIcon, "__points")[1][2] ~= p.nameEdge, "the crest moved by the rail")
    DUI:Set("Nameplates", "namePos", "outtopleft")
    stub.RunTimers()
    T.falsy(s.rail:IsShown(), "no rail at a corner")
    T.eq(rawget(p.factionIcon, "__points")[1][2], p.nameEdge, "the crest by Daylight UI's name again")
    local _, rel = p.sub:GetPoint(1)
    T.truthy(rel ~= s.pieces.hp or select(5, p.sub:GetPoint(1)) ~= nil, "the guild line placed by Daylight UI")
    DUI:Set("Nameplates", "namePos", "above")
    stub.RunTimers()
    T.truthy(s.rail:IsShown(), "the rail again")
    W.switch(ns, false)
    T.eq(rawget(p.factionIcon, "__points")[1][2], p.nameEdge, "plates off: the crest by Daylight UI's name")
    T.eq(select(2, p.name:GetPoint(1)), p.sub, "plates off: the name over the guild line, as Daylight UI placed it")
    noErrors()
end)
