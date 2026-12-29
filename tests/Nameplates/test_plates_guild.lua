local stub = require("stub")
local W = require("plates_world")

-- The guild line on skinned enemy plates (docs/tasks/p2-plates.yaml "guild C", D11, owner
-- 2026-12-17: "go with C. i just dont want it cut off"). Study 040-R2 draws none, so Daylight
-- UI's guild line is held at alpha 0 by default. A set's Show guild brings it back whole: its
-- left on the rail's left edge, 1 over the rail, free to run past the rail's right end, clear of
-- the faction crest and the rank crest. Release gives Daylight UI its own placement back.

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
-- Screen px from the bar holder's bottom left, y up: left, right, bottom, top. A text with no
-- width set is as wide as its string and as tall as its font.

local function sizeOf(r)
    local w, h = rawget(r, "__w"), rawget(r, "__h")
    if rawget(r, "__type") == "FontString" then
        local tw, size = sized(r)
        if not w or w == 0 then w = tw end
        if not h or h == 0 then h = size end
    end
    return w or 0, h or 0
end

local function at(R, where, axis)
    if axis == "x" then
        if where:find("LEFT") then return R[1] elseif where:find("RIGHT") then return R[2] end
        return (R[1] + R[2]) / 2
    end
    if where:find("TOP") then return R[4] elseif where:find("BOTTOM") then return R[3] end
    return (R[3] + R[4]) / 2
end

local function rect(r, base, depth)
    depth = depth or 0
    assert(depth < 30, "anchor chain too deep")
    if r == base then
        local e = base:GetEffectiveScale()
        return { 0, base:GetWidth() * e, 0, base:GetHeight() * e }
    end
    local e = r:GetEffectiveScale()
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

local function run(name, fn)
    T.test(name, function()
        stub.measure = sized
        local ok, err = pcall(fn)
        stub.measure = nil
        if not ok then error(err, 0) end
    end)
end

-- A Horde player's world, so an Alliance player's plate shows Daylight UI's faction crest.
local function hordeWorld(settings)
    local DUI, ns = W.load()
    stub.units.player.faction = "Horde"
    for key, v in pairs(settings or {}) do DUI:Set("Nameplates", key, v) end
    stub.RunTimers()
    return DUI, ns
end

local function alliance(name, level, guild, class)
    local u = W.hostilePlayer(name, class or "MAGE")
    u.faction, u.level, u.guild = "Alliance", level, guild
    return u
end

local function showIn(ns, set, v)
    local all = ns.mod.db.plates
    all[set] = all[set] or {}
    all[set].showGuild = v
    ns.Plates.Repaint()
    stub.RunTimers()
end

-- Daylight UI's own say over the guild line: its alpha, width, justify and anchors.
local function placement(fs)
    local out = { tostring(fs:GetAlpha()), tostring(rawget(fs, "__w")), tostring(fs:GetJustifyH()) }
    for i = 1, fs:GetNumPoints() do
        local p, rel, rp, x, y = fs:GetPoint(i)
        out[#out + 1] = table.concat({ tostring(p), tostring(rel), tostring(rp), tostring(x), tostring(y) }, " ")
    end
    return table.concat(out, " | ")
end

local LONG_GUILD = "The Exceedingly Long Brotherhood of Booty Bay"

-- == Hidden by default ==

for _, set in ipairs({ "other", "target" }) do
    run("guild C: the guild line is held at 0 by default, " .. set, function()
        local _, ns = hordeWorld()
        local p = W.show("nameplate1", alliance("Cellest Lunetooth", 40, "Ticklemonsters"))
        if set == "target" then W.target("nameplate1") end
        local s = skin(ns, p)
        T.eq(s.set, set, "the set")
        T.truthy(s.rail:IsShown(), "the rail shows (" .. tostring(s.railWhy) .. ")")
        T.truthy(p.sub:IsShown(), "Daylight UI shows the guild line")
        T.eq(p.sub:GetAlpha(), 0, "the guild line held")
        T.eq(s.held[p.sub], 1, "Daylight UI's alpha kept for release")
        T.eq(ns.Plates.Opt("showGuild", set), false, "Show guild is off by default")

        -- A Daylight UI write while held is kept for release and held at 0 again.

        p.sub:SetAlpha(1)
        T.eq(p.sub:GetAlpha(), 0, "held again after Daylight UI's write")
        noErrors()
    end)
end

run("guild C: a hidden class's guild copies are held with the guild line, and given back", function()
    local _, ns = hordeWorld({ nameColor = "classGradient" })
    local u = alliance("Shade", 50, "Night Watch", "ROGUE")
    u.classHidden = true
    local p = W.show("nameplate1", u)
    local s = skin(ns, p)
    local ct = p.classText
    T.truthy(ct, "Daylight UI made the copies")
    T.truthy(s.rail:IsShown(), "the rail shows")
    T.eq(p.sub:GetAlpha(), 0, "Daylight UI's guild line (0 under its copies)")
    for token, fs in pairs(ct.sub) do T.eq(fs:GetAlpha(), 0, token .. " guild copy held") end
    for token, win in pairs(ct.wins) do T.eq(win:GetAlpha(), 1, token .. " window untouched") end
    showIn(ns, "other", true)
    for token, fs in pairs(ct.sub) do T.eq(fs:GetAlpha(), 1, token .. " guild copy back") end
    T.eq(p.sub:GetAlpha(), 0, "the guild line keeps the 0 Daylight UI gave it")
    showIn(ns, "other", false)
    W.switch(ns, false)
    for token, fs in pairs(ct.sub) do T.eq(fs:GetAlpha(), 1, token .. " guild copy back, plates off") end
    T.eq(p.sub:GetAlpha(), 0, "plates off: the guild line as Daylight UI set it")
    noErrors()
end)

-- == Shown whole ==

for _, set in ipairs({ "other", "target" }) do
    run("guild C: Show guild draws the line whole from the rail's left, past its right, " .. set, function()
        local _, ns = hordeWorld()
        local cases = {
            { "Bizran Bigsmoke", 32, LONG_GUILD },
            { "Bo", 7, LONG_GUILD },
            { "RyanocerosThornweaver", 60, "Pandemonium" },
        }
        showIn(ns, set, true)
        for i, c in ipairs(cases) do
            local unit = "nameplate" .. i
            local u = alliance(c[1], c[2], c[3])
            if i == 2 then u.classification = "elite" end
            local p = W.show(unit, u)
            if set == "target" then W.target(unit) end
            local s = skin(ns, p)
            local what = c[1] .. " <" .. c[3] .. ">"
            T.eq(s.set, set, what .. ": set")
            T.truthy(s.rail:IsShown(), what .. ": the rail shows (" .. tostring(s.railWhy) .. ")")
            T.eq(p.sub:GetAlpha(), 1, what .. ": the guild line shown")
            T.eq(rawget(p.sub, "__w"), 0, what .. ": no width cap, so never cut off")

            local hp = s.pieces.hp
            local e = hp:GetEffectiveScale()
            local g = rect(p.sub, hp)
            local railLeft = rect(s.levelBox:IsShown() and s.levelBox or s.rail, hp)
            local rail = rect(s.rail, hp)
            local whole = sized(p.sub) * p.sub:GetEffectiveScale()
            T.truthy(math.abs((g[2] - g[1]) - whole) < 1e-6, what .. ": as wide as its text, " .. (g[2] - g[1]) .. " vs " .. whole)
            T.truthy(math.abs(g[1] - railLeft[1]) < 1e-6, what .. ": its left on the rail's left, " .. g[1] .. " vs " .. railLeft[1])

            local barTop = select(3, ns.Plates.BarBox(s))
            local railTop = (hp:GetHeight() - barTop + s.railTop) * e
            T.truthy(math.abs(g[3] - (railTop + e)) < 1e-6, what .. ": 1 over the rail, " .. (g[3] - railTop))
            local ceiling = (hp:GetHeight() - barTop + s.nameTop) * e
            T.truthy(g[4] <= ceiling + 1e-6, what .. ": under the aura rows")
            if c[3] == LONG_GUILD then
                T.truthy(g[2] > rail[2], what .. ": runs past the rail's right end")
            end

            T.falsy(overlap(g, rail), what .. ": clear of the rail")
            if s.levelBox:IsShown() then T.falsy(overlap(g, rect(s.levelBox, hp)), what .. ": clear of the level box") end
            if p.factionIcon:IsShown() then
                T.falsy(overlap(g, rect(p.factionIcon, hp)), what .. ": clear of the faction crest")
            end
            if s.crest:IsShown() then T.falsy(overlap(g, rect(s.crest, hp)), what .. ": clear of the rank crest") end
            if set == "target" then W.target(nil) end
        end
        T.truthy(skin(ns, stub.nameplates.Manager.byUnit.nameplate2).crest:IsShown(), "the elite case drew its rank crest")
        noErrors()
    end)
end

run("guild C: each set shows the guild line by its own setting", function()
    local _, ns = hordeWorld()
    showIn(ns, "target", true)
    local p1 = W.show("nameplate1", alliance("Cellest Lunetooth", 40, "Ticklemonsters"))
    local p2 = W.show("nameplate2", alliance("Geheran Loruum", 44, "Pandemonium"))
    W.target("nameplate1")
    T.eq(p1.sub:GetAlpha(), 1, "the targeted plate shows it")
    T.eq(p2.sub:GetAlpha(), 0, "the other plate holds it")
    W.target("nameplate2")
    T.eq(p1.sub:GetAlpha(), 0, "no longer the target: held")
    T.eq(p2.sub:GetAlpha(), 1, "the new target shows it")
    noErrors()
end)

-- == Release ==

run("guild C: release gives Daylight UI its own guild placement back", function()
    local DUI, ns = hordeWorld()
    W.switch(ns, false)
    local p = W.show("nameplate1", alliance("Bizran Bigsmoke", 32, LONG_GUILD))
    local native = placement(p.sub)
    local before = W.snapshot(ns, p)
    W.switch(ns, true)
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown(), "the rail shows")
    T.eq(p.sub:GetAlpha(), 0, "held by default")
    showIn(ns, "other", true)
    T.eq(p.sub:GetAlpha(), 1, "shown")
    T.truthy(placement(p.sub) ~= native, "moved over the rail")
    W.switch(ns, false)
    T.eq(placement(p.sub), native, "plates off: Daylight UI's alpha, width, justify and anchors")
    T.eq(W.snapshot(ns, p), before, "plates off: the plate as Daylight UI drew it")

    -- The rail standing down gives the line back too.

    W.switch(ns, true)
    T.truthy(s.rail:IsShown(), "the rail again")
    DUI:Set("Nameplates", "namePos", "outtopleft")
    stub.RunTimers()
    T.falsy(s.rail:IsShown(), "no rail at a corner")
    T.truthy(s.on, "the body still draws")
    local corner = placement(p.sub)
    W.switch(ns, false)
    T.eq(corner, placement(p.sub), "no rail: the guild line as Daylight UI places it at the corner")
    noErrors()
end)
