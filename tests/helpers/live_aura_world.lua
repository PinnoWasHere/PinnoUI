-- A world with one frame's live aura icons, and what each of them draws. For the live aura style tests.
local stub = require("stub")
local W = require("party_world")
local R = require("raid_world")
local PW = require("player_world")

-- The client says whether a text took its font, which the fake one does not.
local function answering(fn)
    local Widget = stub.Widget
    local set = Widget.SetFont
    Widget.SetFont = function(...) set(...) return true end
    local ok, err = pcall(fn)
    Widget.SetFont = set
    if not ok then error(err, 0) end
end

local function settle() for _ = 1, 4 do stub.RunTimers() end end
local function num(v)
    v = stub.Plain(v)
    return type(v) == "number" and ("%.3f"):format(v) or tostring(v)
end

-- Whether o is seen: shown, and not at opacity 0 (Paper tags hides Daylight UI's border that way).
local function seen(o)
    if not stub.Plain(o:IsShown()) then return false end
    local a = stub.Plain(o:GetAlpha())
    return type(a) ~= "number" or a > 0
end

-- What of frame f and all in it is seen, as lines. A mask is made as a border first needs it.
local function drawn(f, out)
    local regions = {}
    for _, t in ipairs({ f:GetRegions() }) do
        if seen(t) and t:GetObjectType() ~= "MaskTexture" then regions[#regions + 1] = t end
    end
    for _, t in ipairs(regions) do
        local line = { t:GetObjectType(), num(t:GetAlpha()), num((t:GetWidth())), num((t:GetHeight())) }
        local text = t:GetObjectType() == "FontString"
        for _, get in ipairs(text and { "GetFont", "GetTextColor", "GetShadowColor" } or { "GetTexture", "GetVertexColor" }) do
            for _, v in ipairs({ t[get](t) }) do line[#line + 1] = num(v) end
        end
        for i = 1, t:GetNumPoints() do
            local _, _, _, x, y = t:GetPoint(i)
            line[#line + 1] = num(x) .. "," .. num(y)
        end
        out[#out + 1] = table.concat(line, " ")
    end
    for _, c in ipairs({ f:GetChildren() }) do
        if seen(c) then drawn(c, out) end
    end
    return out
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end
local function general(DUI, set)
    for k, v in pairs(set) do DUI:Set("general", k, copy(v)) end
    settle()
end

local function rowsOf(ns, kind)
    if kind == "party" then return ns.PlayerAuras.For(ns.Party.Tile(1).key).Set() end
    if kind == "raid" then return ns.PlayerAuras.For(ns.Raid.Tile(2).key).Set() end
    if kind == "target" then return ns.PlayerAuras.For(ns.Player.Target.key).Set() end
    return ns.PlayerAuras.Set()
end

-- What each icon of the world's live rows draws: { name, lines }.
local function snapshot(ns, kind)
    local out, S = {}, rowsOf(ns, kind)
    for _, row in ipairs({ "buff", "debuff" }) do
        for key, g in pairs((S[row].container or S[row]).__groups) do
            for i, b in ipairs(g.buttons) do out[#out + 1] = { row .. " " .. key .. " " .. i, drawn(b, {}) } end
        end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

-- A world whose icons are made with General's settings set. quiet: true, false (Daylight UI's look) or "paper" (Paper tags). restriction: one it is made in (a group's).
local function world(kind, quiet, set, restriction)
    local DUI, ns
    if kind == "party" or kind == "raid" then
        local group = kind == "raid" and R or W
        DUI, ns = group.Load({ on = false, raid = kind == "raid" and 10 or nil, restriction = restriction })
        general(DUI, set)
        local at = kind == "raid" and ns.Raid or ns.Party
        at.Set("auraLook.on", quiet ~= false)
        if quiet == "paper" then at.Set("auraLook.style", "paper") end
        if kind == "raid" then at.Set("buff.count", 2) at.Set("debuff.count", 2) end
        ns.Daylight.SetOwn(kind .. ".enabled", true)
    else
        DUI, ns = PW.load({ on = false, before = function()
            stub.units.target = { name = "Kobold Miner", class = "WARRIOR", isPlayer = false, health = 40, maxHealth = 100, pct = 40,
                power = 10, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 12, guid = "Creature-0-1-1-1-1-0000TEST" }
        end })
        general(DUI, set)
        local at = kind == "target" and ns.Player.Target or ns.Player
        if quiet == "paper" then at.Set("auras.look", "paper") end
        if not quiet then
            at.Set("auras.look", "daylight")
            at.Set("auras.borderBuff", "accent")
        end
        ns.mod.db[kind].enabled = true
        at.Apply()
    end
    settle()
    return DUI, ns
end

-- Each { words, General's settings }.
local STYLES = {
    { "the font, its scale, outline and shadow", { font = "game", fontScale = 1.3, textOutline = "", textShadow = false } },
    { "the accent", { accent = "custom", accentColor = { 0.1, 0.9, 0.2 } } },
    { "the accent on a border and shadow", { accent = "custom", accentColor = { 0.1, 0.9, 0.2 }, accentSoftness = 0.4, borderColor = "accent", shadowColor = "accent" } },
    { "a border's size and opacity", { borderPx = 3, borderAlpha = 0.5, cornerPx = 0, gradientBorder = true, softness = 0.6, brightness = 0.6 } },
    { "the shadow", { shadowAlpha = 0.8, shadowPx = 9 } },
    { "the glow, in the border's color", { glow = "neon", borderColor = "class" } },
    { "a theme's debuff border", { palette = { ["unit.debuffBorder"] = { 0.1, 0.9, 0.1 } } } },
}

local function same(live, made, words, bad)
    T.eq(#live, #made, "the same icons")
    local compared = 0
    for i, x in ipairs(live) do
        T.eq(#x[2], #made[i][2], words .. ", " .. x[1] .. ": as many pieces")
        for n, line in ipairs(made[i][2]) do
            compared = compared + 1
            if x[2][n] ~= line then
                bad[#bad + 1] = ("%s, %s: live %s; made with it %s"):format(words, x[1], tostring(x[2][n]), line)
            end
        end
    end
    return compared
end

-- The test that each of those reaches kind's live icons as it does new ones. quiet: as world's; words: its look.
local function styles(kind, quiet, words)
    T.test(("live aura style: Daylight UI's General style on the %s's icons, %s"):format(kind, words), function() answering(function()
        local bad, compared = {}, 0
        for _, style in ipairs(STYLES) do
            local DUI, ns = world(kind, quiet, {})
            general(DUI, style[2])
            T.eq(stub.lockErrors, 0)
            local live = snapshot(ns, kind)
            local _, other = world(kind, quiet, style[2])
            local made = snapshot(other, kind)
            compared = compared + same(live, made, style[1], bad)
        end
        T.truthy(compared > 500, "it compared something: " .. compared)
        T.eq(#bad, 0, table.concat(bad, "\n", 1, math.min(#bad, 6)))
    end) end)
end

-- The test that kind's live icons, given each of those in Paper tags and then another look, are drawn as icons made with
-- it in that look. off: { the look's key, its value } of kind's settings.
local function leaves(kind, off)
    T.test(("live aura style: the %s's icons out of Paper tags wear Daylight UI's General style of now, %s %s"):format(kind, off[1], tostring(off[2])), function() answering(function()
        local bad = {}
        for _, style in ipairs(STYLES) do
            local DUI, ns = world(kind, "paper", {})
            general(DUI, style[2])
            local function leave(n) (kind == "raid" and n.Raid or n.Party).Set(off[1], off[2]) settle() end
            leave(ns)
            local live = snapshot(ns, kind)
            local _, other = world(kind, "paper", style[2])
            leave(other)
            same(live, snapshot(other, kind), style[1], bad)
        end
        T.eq(#bad, 0, table.concat(bad, "\n", 1, math.min(#bad, 6)))
    end) end)
end

return { styles = styles, leaves = leaves, answering = answering, settle = settle, num = num, general = general, rowsOf = rowsOf, snapshot = snapshot, world = world }
