local stub = require("stub")
require("former_look").Quiet()
local L = require("live_aura_world")
local settle, general, rowsOf, snapshot, world = L.settle, L.general, L.rowsOf, L.snapshot, L.world

-- The live aura icons keep no value of Daylight UI's that can go stale, take its dispel colors, and are each dressed once
-- a change (docs/tasks/live-aura-style.yaml, fix_1).

local function same(live, made, words)
    T.eq(#live, #made, words .. ": the same icons")
    local bad = {}
    for i, x in ipairs(live) do
        for n = 1, math.max(#x[2], #made[i][2]) do
            if x[2][n] ~= made[i][2][n] then
                bad[#bad + 1] = ("%s, %s: live %s; made with it %s"):format(words, x[1], tostring(x[2][n]), tostring(made[i][2][n]))
            end
        end
    end
    T.eq(#bad, 0, table.concat(bad, "\n", 1, math.min(#bad, 6)))
end

local function buttons(box)
    local out = {}
    for _, g in pairs(box.__groups or {}) do
        for _, b in ipairs(g.buttons) do out[#out + 1] = b end
    end
    return out
end

-- The Magic color each live debuff of the world's rows hands the client.
local function magic(ns, kind, box)
    local out = {}
    for _, b in ipairs(buttons(box or rowsOf(ns, kind).debuff.container)) do
        for _, d in ipairs(b.__dispels or {}) do
            local c = d.opts.customDispelColorMap.Magic
            out[#out + 1] = ("%.2f %.2f %.2f"):format(c.r, c.g, c.b)
        end
    end
    T.truthy(#out > 0, "fixture: debuff edges")
    return out
end
local function soft(ns, c) return ("%.2f %.2f %.2f"):format(ns.DUI.Style.Soften(c[1], c[2], c[3])) end
local function allMagic(ns, kind, want, words, box)
    if type(want) == "table" then want = soft(ns, want) end
    for _, c in ipairs(magic(ns, kind, box)) do T.eq(c, want, words) end
end

-- Runs fn and gives the dressings of each live icon of kind: { most, least, icons, borders (the most any had drawn) }.
local function dressings(ns, kind, fn)
    local Render, group = ns.Render, kind == "party" or kind == "raid"
    local looks, borders, all = {}, {}, {}
    local S = rowsOf(ns, kind)
    for _, row in ipairs({ "buff", "debuff" }) do
        local c = S[row]
        for _, b in ipairs(buttons(c.container or c)) do all[b] = group and b or c.buttons[b] end
    end
    local name = group and "GroupAuraLook" or "AuraInk"
    local was, clear = Render[name], stub.Widget.ClearDispelTypeTextures
    Render[name] = function(at, ...) looks[at] = (looks[at] or 0) + 1 return was(at, ...) end
    stub.Widget.ClearDispelTypeTextures = function(b, ...) borders[b] = (borders[b] or 0) + 1 return clear(b, ...) end
    local ok, err = pcall(fn)
    Render[name], stub.Widget.ClearDispelTypeTextures = was, clear
    if not ok then error(err, 0) end
    local out = { most = 0, least = math.huge, icons = 0, borders = 0 }
    for b, key in pairs(all) do
        local n = looks[key] or 0
        out.icons, out.most, out.least = out.icons + 1, math.max(out.most, n), math.min(out.least, n)
        out.borders = math.max(out.borders, borders[b] or 0)
    end
    T.truthy(out.icons > 4, "fixture: icons")
    return out
end

local BORDER = { borderColor = "custom", borderCustom = { 0.2, 0.8, 0.3 }, cornerPx = 0, shadowAlpha = 0.9, shadowPx = 9 }

for _, kind in ipairs({ "party", "raid" }) do
    T.test(("live aura style: a %s row made in a restriction takes a border changed before it lifts"):format(kind), function() L.answering(function()
        local DUI, ns = world(kind, false, {}, "PvPMatch")
        general(DUI, BORDER)
        T.eq(stub.lockErrors, 0)
        stub.SetRestriction("PvPMatch", false)
        settle()
        local live = snapshot(ns, kind)
        local _, other = world(kind, false, BORDER)
        same(live, snapshot(other, kind), kind)
    end) end)
end

-- Each { the look's key, its value, General's settings before and after }, General's new value the look's own.
for _, case in ipairs({
    { "auraInk.outline", "THICKOUTLINE", { textOutline = "OUTLINE" }, { textOutline = "THICKOUTLINE" } },
    { "auraInk.font", "archivo", { font = "expressway" }, { font = "archivo" } },
}) do
    T.test(("live aura style: %s given back to General takes General's value of now"):format(case[1]), function() L.answering(function()
        local key, value, before, after = unpack(case)
        local DUI, ns = world("party", true, before)
        T.truthy(ns.Party.Set(key, value))
        settle()
        general(DUI, after)
        ns.Party.Set(key, nil)
        settle()
        local live = snapshot(ns, "party")
        local _, other = world("party", true, after)
        same(live, snapshot(other, "party"), key)
    end) end)
end

T.test("live aura style: the look turned off gives the text color of a theme picked meanwhile", function() L.answering(function()
    local theme = { palette = { ["ink.value"] = { 0.9, 0.5, 0.1 } } }
    local DUI, ns = world("party", true, {})
    general(DUI, theme)
    ns.Party.Set("auraLook.on", false)
    settle()
    local q = ns.GroupHeader.AuraIcons.Made(rowsOf(ns, "party").buff.container)
    for _, x in pairs(q) do
        local r, g, b = x.parts.duration:GetTextColor()
        T.eq(("%.1f %.1f %.1f"):format(r, g, b), "0.9 0.5 0.1")
        T.eq((x.parts.count:GetTextColor()), 1, "the count stays white")
    end
end) end)

for _, kind in ipairs({ "party", "raid", "player", "target" }) do
    T.test(("live aura style: one change dresses each %s icon once, an unrelated one none"):format(kind), function()
        local group = kind == "party" or kind == "raid"
        for _, quiet in ipairs({ true, false }) do
            local DUI, ns = world(kind, quiet, {})
            local words = quiet and "Quiet" or "Daylight UI's look"
            for _, set in ipairs({ { fontScale = 1.2 }, { accent = "custom", accentColor = { 0.1, 0.9, 0.2 }, borderColor = "accent" },
                { glow = "neon" }, { fontScale = 1, borderPx = 3, shadowPx = 7 } }) do
                local n = dressings(ns, kind, function() general(DUI, set) end)
                T.eq(n.least .. " to " .. n.most, "1 to 1", words .. ", " .. next(set))
                if group then T.eq(n.borders, 1, words .. ", " .. next(set) .. ": borders") end
            end
            local reborder, asked = ns.Daylight.GroupAuras.Reborder, 0
            ns.Daylight.GroupAuras.Reborder = function(...) asked = asked + 1 return reborder(...) end
            local n = dressings(ns, kind, function()
                general(DUI, { motion = false })
                general(DUI, { barTexture = "lsm:Other", numbers = "full", windowFont = "archivo", sounds = false, windowAlpha = 0.4, gridSnap = false })
                general(DUI, { ["gradients.colors.MANA"] = { lo = { 0.1, 0.9, 0.1 }, hi = { 0.9, 0.1, 0.1 } } })
            end)
            ns.Daylight.GroupAuras.Reborder = reborder
            T.eq(n.most, 0, words .. ": unrelated settings")
            T.eq(n.borders + asked, 0, words .. ": unrelated settings, borders")
            local d = dressings(ns, kind, function()
                DUI:Set("UnitFrames", "colors.dispelMagic", { 0.9, 0.1, 0.6 })
                settle()
            end)
            T.eq(d.most, 1, words .. ": a dispel color")
        end
    end)
end

for _, kind in ipairs({ "party", "raid" }) do
    T.test(("live aura style: one change dresses each %s icon in Paper tags once, and draws no border under it"):format(kind), function()
        local DUI, ns = world(kind, "paper", {})
        for _, set in ipairs({ { fontScale = 1.2 }, { accent = "custom", accentColor = { 0.1, 0.9, 0.2 }, borderColor = "accent" }, { glow = "neon" } }) do
            local n = dressings(ns, kind, function() general(DUI, set) end)
            T.eq(n.least .. " to " .. n.most, "1 to 1", tostring(next(set)))
            T.eq(n.borders, 0, tostring(next(set)) .. ": borders")
        end
    end)

    T.test(("live aura style: a border drawn again over a %s icon in Paper tags gives way to the look"):format(kind), function()
        local _, ns = world(kind, "paper", {})
        local was = snapshot(ns, kind)
        local n = dressings(ns, kind, function()
            for _, row in ipairs({ "buff", "debuff" }) do ns.Daylight.GroupAuras.Reborder(rowsOf(ns, kind)[row].container) end
            settle()
        end)
        T.truthy(n.borders > 0 and n.least > 0, "fixture: borders drawn, " .. n.borders .. ", dressed, " .. n.least)
        same(snapshot(ns, kind), was, "after a border")
    end)
end

T.test("live aura style: no icon reads a General setting the style leaves out", function()
    for _, kind in ipairs({ "party", "target" }) do
        local DUI, ns = world(kind, false, { glow = "neon", borderColor = "accent", shadowColor = "class" })
        local GA, G = ns.Daylight.GroupAuras, DUI.DB.General
        local seen, reads = {}, 0
        local inner = 0

        -- A redraw looks the profile up once and keeps it, so the table tells who reads it.

        DUI.DB.General = function()
            local g = G()
            return setmetatable({}, { __newindex = g, __index = function(_, k)
                if inner > 0 then seen[k], reads = true, reads + 1 end
                return g[k]
            end })
        end
        local R, name = ns.Render, kind == "party" and "GroupAuraLook" or "AuraInk"
        local was, border, start = R[name], R.AuraBorder, GA.Reborder
        local function watched(fn) return function(...) inner = inner + 1 fn(...) inner = inner - 1 end end
        R[name], R.AuraBorder, GA.Reborder = watched(was), watched(border), watched(start)
        local size = GA.SizeText
        GA.SizeText = watched(size)
        general(DUI, { fontScale = 1.3, borderAlpha = 0.7 })
        R[name], R.AuraBorder, GA.Reborder, GA.SizeText, DUI.DB.General = was, border, start, size, G
        if kind == "party" then T.truthy(seen.fontScale and seen.shadowAlpha and seen.glow, "fixture: it watched the drawing") end
        for k in pairs(seen) do T.falsy(GA.STYLE_UNREAD[k], kind .. " reads " .. tostring(k)) end
    end
    local _, ns = world("party", false, {})
    for k in pairs(ns.Daylight.GroupAuras.STYLE_UNREAD) do
        T.truthy(ns.DUI.DB.GENERAL_DEFAULTS[k] ~= nil, k .. " is one of General's")
    end
end)

for _, kind in ipairs({ "party", "raid" }) do
    T.test(("live aura style: a dispel color reaches the %s's debuffs at once, alone, in a batch and after a held step"):format(kind), function()
        local DUI, ns = world(kind, true, {})
        DUI:Set("UnitFrames", "colors.dispelMagic", { 0.9, 0.1, 0.6 })
        allMagic(ns, kind, { 0.9, 0.1, 0.6 }, "at once")
        DUI.Batch(function() DUI:Set("UnitFrames", "colors.dispelMagic", { 0.1, 0.9, 0.6 }) end)
        allMagic(ns, kind, { 0.1, 0.9, 0.6 }, "a batch")
        DUI.Options.sliderHeld = true
        DUI:Set("UnitFrames", "colors.dispelMagic", { 0.1, 0.2, 0.9 })
        settle()
        DUI.Options.sliderHeld = false
        allMagic(ns, kind, { 0.1, 0.2, 0.9 }, "a held step")
    end)
end

T.test("live aura style: a dispel color waits for a fight and a restriction, and reaches a row kept for later", function()
    local DUI, ns = world("party", true, {})
    local P = ns.Party
    local old = magic(ns, "party")[1]
    stub.EnterCombat()
    DUI:Set("UnitFrames", "colors.dispelMagic", { 0.9, 0.1, 0.6 })
    settle()
    allMagic(ns, "party", old, "in the fight")
    stub.LeaveCombat()
    settle()
    allMagic(ns, "party", { 0.9, 0.1, 0.6 }, "after it")
    stub.SetRestriction("PvPMatch", true)
    DUI:Set("UnitFrames", "colors.dispelMagic", { 0.1, 0.9, 0.6 })
    settle()
    allMagic(ns, "party", { 0.9, 0.1, 0.6 }, "in the match")
    stub.SetRestriction("PvPMatch", false)
    settle()
    allMagic(ns, "party", { 0.1, 0.9, 0.6 }, "after the match")
    T.eq(stub.lockErrors, 0)

    local first, box = P.Settings()["debuff.size"], rowsOf(ns, "party").debuff.container
    P.Set("debuff.size", first + 4)
    settle()
    T.truthy(rowsOf(ns, "party").debuff.container ~= box, "fixture: another row")
    DUI:Set("UnitFrames", "colors.dispelMagic", { 0.3, 0.2, 0.9 })
    allMagic(ns, "party", { 0.3, 0.2, 0.9 }, "the row in use")
    P.Set("debuff.size", first)
    settle()
    T.eq(rowsOf(ns, "party").debuff.container, box, "fixture: the first row again")
    allMagic(ns, "party", { 0.3, 0.2, 0.9 }, "the row kept")
end)
