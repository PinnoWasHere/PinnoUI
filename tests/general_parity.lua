local stub = require("stub")
local P = require("parity")
local U = require("unit_parity")
local G = require("group_parity")
local T = rawget(_G, "T")

-- Daylight UI's General settings under the parity comparer (D17): each alone, some of them with what else draws an icon
-- again, and a class picked on a page against a live player of that class, through every accent, border, shadow and glow.

local M = {}

local GREEN = { 0.1, 0.9, 0.1 }

-- The settings a unit or group frame could draw from, each { key, value }.
M.SETTINGS = { { "font", "game" }, { "fontScale", 1.3 }, { "textOutline", "" }, { "textShadow", false }, { "barTexture", "glass" },
    { "barBack", "glass" }, { "accent", "class" }, { "accent", "gradient" }, { "accent", "customGradient" }, { "accent", "custom" },
    { "accentSoftness", 0.4 }, { "softness", 0.6 }, { "brightness", 0.6 }, { "borderAlpha", 0.5 }, { "shadowAlpha", 0.8 },
    { "borderColor", "accent" }, { "borderColor", "class" }, { "borderColor", "custom" }, { "shadowColor", "accent" },
    { "shadowColor", "class" }, { "shadowColor", "custom" }, { "glow", "soft" }, { "glow", "neon" }, { "borderPx", 3 }, { "heavyBorder", false },
    { "gradientBorder", true }, { "cornerPx", 0 }, { "shadowPx", 9 }, { "numbers", "full" }, { "motion", false }, { "smoothBars", false },
    { "gridSnap", false }, { "palette", { ["unit.debuffBorder"] = GREEN } } }

-- What General holds before a sweep.
M.PLAIN = {}
M.LIT = { glow = "neon", glowColor = "accent" }
M.EDGED = { glow = "soft", glowColor = "border", borderColor = "accent", gradientBorder = true, shadowColor = "class" }

local function settle() for _ = 1, 4 do stub.RunTimers() end end
local function general(w, k, v)
    w.DUI:Set("general", k, v)
    settle()
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

-- A world of page "party", "raid", "player" or "target", open on its icons. o: class, quiet (the icons' Quiet look, on
-- when nil), base (General's settings), portraits (the section of the Portraits page that draws it, in place of its own).
function M.world(id, o)
    local group = id == "party" or id == "raid"
    local function before(w)
        if o.portraits then w.ns.Daylight.SetOwn("portraits.enabled", true) end
        for k, v in pairs(o.base or {}) do general(w, k, v) end
        if group then
            if id == "party" then w:key("showPlayer", true) end
            w:key("buff.count", 3)
            w:key("debuff.count", 2)
            w:key("auraLook.on", o.quiet ~= false)
        elseif o.quiet == false then
            w:key(id, "auras.look", "daylight")
        end
    end
    local w = group and G.load({ raid = id == "raid", page = o.portraits and "portraits", class = o.class, before = before })
        or U.load({ class = o.class or "ROGUE", combo = true, before = before })
    if o.portraits then w:open("portraits", o.portraits) else w:open(id, group and "Auras" or nil) end
    w.found, w.count = {}, 0
    return w
end

function M.check(w, id, at)
    w.ns.Player.Fighting(true) -- Daylight UI's repaint reads the fight, and the fake game is in none
    w.count = w.count + 1
    local d = w:diff(id)
    if #d > 0 then w.found[#w.found + 1] = { at = at, d = d } end
end

-- Every setting set and put back.
function M.sweep(id, o)
    local w = M.world(id, o)
    M.check(w, id, "as it opens")
    for _, s in ipairs(M.SETTINGS) do
        local was = copy(w.DUI:Get("general", s[1]))
        general(w, s[1], copy(s[2]))
        M.check(w, id, s[1] .. " = " .. tostring(s[2]))
        general(w, s[1], was)
        M.check(w, id, s[1] .. " back")
    end
    return w
end

-- Settings an icon's texts and borders draw from, then each other thing that draws icons again.
local LATER = { { "accent", "class" }, { "borderColor", "custom" }, { "shadowAlpha", 0.8 }, { "fontScale", 1.4 }, { "cornerPx", 2 },
    { "accent", "customGradient" } }
local MOMENTS = {
    { "another scale", function(w, id, n)
        w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(id == "target" and w.ns.Player.Target.key or id), n % 2 == 1 and 1.3 or 1)
        settle()
    end },
    { "another glow", function(w, _, n) general(w, "glowPx", 5 + n) end },
    { "another icon size", function(w, id, n)
        if w.raid ~= nil or id == "party" then return w:put(id, "Auras", "Icon size", 20 + n, "Buffs") end
        w:put(id, "Layout", "Buff size", 20 + n)
    end },
    { "a class picked and let go", function(w, id)
        if id == "target" then return end
        w:pick("WARRIOR")
        settle()
        w:pick(id == "player" and "own" or nil)
        settle()
    end },
    { "a unit color", function(w) w.DUI:Set("UnitFrames", "colors.healStyle", "glow") settle() end },
    { "Settings closed and opened", function(w, id)
        local at = w.page
        w.ns.Workspace.Close()
        settle()
        w:open(id, at.tab)
    end },
}
function M.moments(id, o)
    local w = M.world(id, o)
    for n, s in ipairs(LATER) do
        for i, m in ipairs(MOMENTS) do
            general(w, s[1], i % 2 == 1 and copy(s[2]) or copy(w.DUI.DB.GENERAL_DEFAULTS[s[1]]))
            M.check(w, id, ("%s, %s, %s"):format(s[1], i % 2 == 1 and tostring(s[2]) or "back", "after " .. (MOMENTS[i - 1] or MOMENTS[#MOMENTS])[1]))
            m[2](w, id, n)
            M.check(w, id, ("%s, %s: %s"):format(s[1], tostring(s[2]), m[1]))
        end
    end
    return w
end

-- Each { words, settings }, kept on: what of General is the class's or the accent's.
M.LOOKS = {}
for _, accent in ipairs({ "class", "classGradient", "gradient", "customGradient", "custom" }) do
    for i, x in ipairs({
        { glow = "off", borderColor = "accent", gradientBorder = false, shadowColor = "accent" },
        { glow = "off", borderColor = "shell", gradientBorder = true, shadowColor = "class" },
        { glow = "neon", glowColor = "accent", borderColor = "class", gradientBorder = false, shadowColor = "black" },
        { glow = "soft", glowColor = "border", borderColor = "shell", gradientBorder = true, glowLit = false },
        { glow = "neon", glowColor = "border", borderColor = "shell", gradientBorder = false, glowLit = true },
        { glow = "soft", glowColor = "border", borderColor = "class", glowShadow = true, shadowColor = "class" },
        { glow = "neon", glowColor = "class", borderColor = "accent", gradientBorder = true, glowShadow = false },
        { glow = "soft", glowColor = "classGradient", borderColor = "custom", gradientBorder = true, shadowColor = "accent" },
        { glow = "soft", glowColor = "border", borderColor = "accent", gradientBorder = false },
    }) do
        local set, words = { accent = accent }, { "accent " .. accent }
        for k, v in pairs(x) do set[k], words[#words + 1] = v, k .. " " .. tostring(v) end
        table.sort(words)
        if accent:find("^class") or i % 3 == 1 then M.LOOKS[#M.LOOKS + 1] = { table.concat(words, ", "), set } end
    end
end

-- Page id with class picked on a page of another class's player, against a live player of it, after each of M.LOOKS.
-- late: the class is picked after each look and let go again before the next.
function M.picked(id, class, o)
    local function run(own)
        local w = M.world(id, { class = own, quiet = o.quiet, base = o.base, portraits = o.portraits })
        local side, seen = own == class and "live" or "preview", {}
        local function pick(on)
            if own ~= class then
                w:pick(on and class or id == "player" and "own" or nil)
                settle()
            end
        end
        if not o.late then pick(true) end
        for i, look in ipairs(M.LOOKS) do
            if not o.late or i % 4 == o.late then
                for k, v in pairs(look[2]) do w.DUI:Set("general", k, v) end
                settle()
                if o.late then
                    general(w, "accentSoftness", i % 3 / 10)
                    general(w, "shadowAlpha", 0.4 + i / 100)
                    pick(true)
                end
                w.ns.Player.Fighting(true)
                w:diff(id)
                seen[#seen + 1] = { look[1], P.Pieces(id == "player" and (side == "live" and w:live(id) or w:preview(w.ns.Workspace.PreviewOf().instance()))
                    or id ~= "player" and (side == "live" and w:side("live") or w:drawn())) }
                if o.late then pick(false) end
            end
        end
        return seen, w
    end
    local drawn = run(class == "MAGE" and "PRIEST" or "MAGE")
    local live, w = run(class)
    w.found, w.count = {}, #live
    for i, x in ipairs(live) do
        local out = {}
        for _, d in ipairs(P.Match(x[2], drawn[i][2])) do
            out[#out + 1] = U.excused(w, id, d, id == "player" and U.KNOWN or G.KNOWN)
        end
        if #out > 0 then w.found[#w.found + 1] = { at = x[1], d = out } end
    end
    T.truthy(w.count > 5, "it swept something")
    return w
end

-- Runs fn as test name.
function M.test(name, fn)
    T.test("parity: " .. name, function() U.clean(fn(), name) end)
end

return M
