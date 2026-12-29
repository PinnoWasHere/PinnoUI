local stub = require("stub")
local H = require("hidden_world")
local TW, TT, SW, CW = require("target_world"), require("tot_world"), require("secondary_world"), require("carriers_world")
local RW = require("raid_world")
require("former_look").Use()

-- A player whose class the client hides keeps the class color (docs/tasks/lane-look-hidden.yaml): the lines and the
-- fill in the class's own pair, the glows and texts in the client's class color, the class portrait.

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

-- The textures view v draws whose key starts with name.
local function strokes(v, name)
    local out = {}
    for key, t in pairs(v.jk) do if key:find(name, 1, true) and t:IsShown() then out[#out + 1] = t end end
    return out
end

-- The lines outline ink draws.
local function inkLines(ink)
    local out = {}
    for _, t in ipairs(ink.quads) do if t:IsShown() then out[#out + 1] = t end end
    return out
end

-- The lines the name tag of rail draws.
local function tagLines(rail) return inkLines(rail.tag.ink) end

-- The lines of list in class token's line color, the start of its pair as for a plain class.
local function inClass(ns, list, token, what)
    T.truthy(#list > 0, what .. ": drawn")
    for _, t in ipairs(list) do sameColor(H.Line(ns, t), ns.Style.M028.classes[token][1], what) end
end

-- An ink line's soft art holds no color of a class's own, so a hidden class draws in the game's class color.
local function inGameColor(ns, list, token, what)
    T.truthy(#list > 0, what .. ": drawn")
    for _, t in ipairs(list) do sameColor(H.Line(ns, t), H.COLORS[token], what) end
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

-- Frame f's body for a hidden class token: the border, the glow and the fill.
local function body(ns, f, token, what)
    local m, pair = f.health.material, ns.Style.M028.classes[token]
    local lines = strokes(m.view, "border")
    if #lines == 0 and f.raidRim then lines = inkLines(f.raidRim.housing.ink.border.core) end
    inClass(ns, lines, token, what .. " border")
    local shown = H.Classes(ns, m, "fill")
    T.deq(shown, { token }, what .. ": one class's layer shows")
    local t = m.classes.fill.layers[token]
    local g = t.__gradient
    sameColor({ g[2].r, g[2].g, g[2].b }, pair[1], what .. ": the fill's start")
    sameColor({ g[3].r, g[3].g, g[3].b }, pair[2], what .. ": the fill's end")
    T.falsy(t.__wholeSheet, "the cell's size is given")
    sameColor(H.Ink(m.fill), H.COLORS[token], what .. ": the class color under it")
    clean()
end

local function carrier(ns)
    local found
    ns.Carriers.Each(function(one, n) if n == 1 then found = one end end)
    return found
end

local FRAMES = {
    { "target of target", function(unit)
        local _, ns = TT.load({ tot = unit, before = function() H.Colors() H.Hide("targettarget") end })
        return ns, ns.Player.TargetTarget
    end },
    { "target", function(unit)
        local _, ns = TW.load({ target = unit, before = function() H.Colors() H.Hide("target") end })
        return ns, ns.Player.Target
    end },
    { "focus", function(unit)
        local _, ns = SW.load({ focus = unit, on = "focus", before = function() H.Colors() H.Hide("focus") end })
        return ns, ns.Player.Focus
    end },
    { "carrier", function(unit)
        local _, ns = CW.load({ units = 0, before = function() H.Colors() H.Hide("arena1") end })
        CW.seen(1, unit)
        return ns, carrier(ns)
    end },
}

for _, e in ipairs(FRAMES) do
    T.test("hidden class: the " .. e[1] .. "'s body, rail and texts are in the class color, for every class", function()
        for token in pairs(H.COLORS) do
            local ns, I = e[2](TW.ally({ class = token }))
            local f, what = I.Frame(), e[1] .. " " .. token
            T.truthy(I.ClassHidden(), "hidden")
            body(ns, f, token, what)
            if f.railBox then inGameColor(ns, tagLines(f.rail), token, what .. " rail") end
        end
    end)
end

T.test("hidden class: party and raid tiles", function()
    local _, ns = RW.Load({ on = false, party = true })
    H.Colors()
    H.Hide("party1")
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    ns.Party.Apply()
    local I = ns.Party.Tile(1)
    body(ns, I.Frame(), "SHAMAN", "party")
end)

T.test("hidden class: a raid tile, its rim round the whole tile", function()
    local _, ns = RW.Load({ raid = 5, solo = true })
    H.Colors()
    H.Hide("raid4")
    ns.Raid.Tile(4).Colors()
    body(ns, ns.Raid.Tile(4).Frame(), "ROGUE", "raid")
end)

-- WCAG contrast of two colors.
local function contrast(a, b)
    local function light(c)
        local l, w = 0, { 0.2126, 0.7152, 0.0722 }
        for i = 1, 3 do l = l + w[i] * (c[i] <= 0.03928 and c[i] / 12.92 or ((c[i] + 0.055) / 1.055) ^ 2.4) end
        return l + 0.05
    end
    local x, y = light(a), light(b)
    return math.max(x, y) / math.min(x, y)
end

T.test("hidden class: a Class (dark) text reads over every class's fill, no worse than the class's own dark ink by much", function()
    local ns, I = FRAMES[1][2](TW.ally({ class = "SHAMAN" }))
    local f = I.Frame()
    local ink = H.Ink(f.text.percent)
    T.truthy(ns.Render.TextSplitOn(f.text.percent), "dark over the fill, cream past it")
    for token, pair in pairs(ns.Style.M028.classes) do
        for i = 1, 2 do
            local own = contrast(ns.Style.DarkInk(pair[2]), pair[i])
            local got = contrast(ink, pair[i])
            T.truthy(got >= math.min(4.5, own * 0.9), token .. " " .. i .. ": " .. got .. ", the class's own ink " .. own)
        end
    end
    clean()
end)

T.test("hidden class: Gradient texts and a class-colored level take the class color flat", function()
    local ns, I = FRAMES[3][2](TW.ally({ class = "WARLOCK" }))
    I.Set("percent.source", "class")
    I.Set("rail.name.source", "class")
    I.Set("levelColor", "class")
    local f = I.Frame()
    sameColor(H.Ink(f.text.percent), H.COLORS.WARLOCK, "the percent")
    T.falsy(ns.Render.TextGradientState(f.text.percent).on, "no gradient to one color")
    sameColor(H.Ink(f.rail.name), H.COLORS.WARLOCK, "the rail's name")
    if f.rail.level:IsShown() then sameColor(H.Ink(f.rail.level), H.COLORS.WARLOCK, "the level") end
    clean()
end)

T.test("hidden class: every fill, power and body choice draws, with no error", function()
    local ns, I = FRAMES[2][2](TW.ally({ class = "DRUID" }))
    local f = I.Frame()
    local m = f.health.material
    I.Set("health.mode", "both")
    T.deq(H.Classes(ns, m, "hi"), { "DRUID" }, "Both: the piece that ends in the class color")
    T.deq(H.Classes(ns, m, "fill"), {}, "and no layer over the whole fill")
    I.Set("health.mode", "dark")
    T.deq(H.Classes(ns, m, "hi"), {}, "Dark has no class color")
    inClass(ns, strokes(m.view, "border"), "DRUID", "Dark's border")
    I.Set("health.saturation", 0.5)
    sameColor(H.Line(ns, strokes(m.view, "border")[1]), H.COLORS.DRUID, "a changed saturation: the client's color")
    I.Set("health.saturation", 1)
    I.Set("health.mode", "value")
    T.deq(H.Classes(ns, m, "fill"), {}, "by health")
    I.Set("health.mode", "chromatic")
    I.Set("fill.texture", "SoftRelief")
    T.deq(H.Classes(ns, m, "fill"), {}, "a bar texture keeps its own art")
    sameColor(H.Ink(m.fill), H.COLORS.DRUID, "in the class color")
    I.Set("fill.texture", "Flat")
    I.Set("health.source", "custom")
    T.deq(H.Classes(ns, m, "fill"), {}, "the player's own colors win")
    T.truthy(m.fill.__gradient, "in their gradient")
    I.Set("health.source", "class")
    for _, look in ipairs({ "A", "D", "E", "porcelain" }) do
        I.Set("power.look", look)
        I.Set("power.source", "class")
    end
    I.Set("cast.on", true)
    I.Set("architecture", "porcelain")
    for _, k in ipairs({ "health.source", "signature.source", "tint.source", "amount.source" }) do I.Set(k, "class") end
    I.Set("tint.on", true)
    clean()
    I.Set("architecture", "v2")
    body(ns, f, "DRUID", "back on the default body")
end)

T.test("hidden class: a class that turns plain, and back, is drawn as it is on the next read", function()
    local u = TW.ally({ class = "MAGE" })
    local _, ns = TT.load({ tot = u, before = function() H.Colors() H.Hide("targettarget") end })
    local f = ns.Player.TargetTarget.Frame()
    body(ns, f, "MAGE", "hidden")
    H.Hide()
    TT.poll(ns, 6)
    T.deq(H.Classes(ns, f.health.material, "fill"), {}, "plain: no layers")
    T.eq(strokes(f.health.material.view, "border")[1].__texture, ns.Media.WHITE, "its lines plain white again, tinted")
    sameColor(H.Ink(strokes(f.health.material.view, "border")[1]), ns.Style.M028.classes.MAGE[1], "the pair's own start")
    H.Hide("targettarget")
    TT.poll(ns, 6)
    body(ns, f, "MAGE", "hidden again")

    -- Another hidden player of another class, whom nothing tells apart from the last.

    stub.units.targettarget = TW.ally({ class = "HUNTER" })
    TT.poll(ns, 6)
    body(ns, f, "HUNTER", "the next one")
    T.falsy(H.Classes(ns, f.health.material, "fill")[2], "one class only")
end)

T.test("hidden class: the portrait shows the class's art through its own window", function()
    local ns, I = FRAMES[2][2](TW.ally({ class = "PALADIN" }))
    ns.mod.db.portraits.enabled = true
    ns.Portrait.Apply()
    local box
    for _, p in ipairs(I.Parts()) do if p.Box and p.Box() then box = p.Box() end end
    local h, _, ids = box.housing, ns.Daylight.ClassCells()
    T.truthy(box:IsShown(), "shown")
    local k = h.classArt
    T.eq(stub.Plain(k.bar:GetValue()), ids.PALADIN, "the client places the windows by the secret id")
    local lo, hi = k.bar:GetMinMaxValues()
    local slot = k.bar:GetWidth() / (hi - lo)
    T.truthy(slot >= box:GetWidth(), "a window covers the portrait")
    for token, win in pairs(k.windows) do
        local _, _, _, x = win:GetPoint(1)

        -- The window's left end from the bar's start, as the client lays it.

        local left = ids.PALADIN * slot + x - win:GetWidth()
        if token == "PALADIN" then near(left, 0, "her window on the portrait", 1e-6)
        else T.truthy(left <= -slot + 1e-6 or left >= slot - 1e-6, token .. "'s window beside it") end
        T.eq(win.art.__texture, ns.Media.PortraitIcon(ns.Portrait.Get("collection"), token, box:GetWidth() / ns.Geometry.Px(box, 1)),
            token .. "'s art, in the size it is drawn at")
    end
    inClass(ns, strokes(h.view, "border"), "PALADIN", "the portrait's edge")
    clean()

    -- A plain class puts the windows away for its own art.

    H.Hide()
    I.Colors()
    T.falsy(k.bar:IsShown(), "the windows go")
    T.truthy(h.art:IsShown(), "the art itself")
    clean()
end)

T.test("hidden class: a cast bar's class-colored fill and texts", function()
    local ns, I = FRAMES[3][2](TW.ally({ class = "SHAMAN" }))
    I.Set("cast.on", true)
    I.Set("castSpell.source", "class")
    stub.units.focus.cast = { name = "Frostbolt", spellID = 116, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-1", 116)
    local b = I.cast.bar
    sameColor(H.Ink(b.label), H.COLORS.SHAMAN, "the spell's name")
    I.Set("cast.look", "porcelain")
    I.Set("castFill.source", "class")
    I.Set("castAccent.source", "class")
    stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-2", 1)
    sameColor(H.Ink(b.bar.onFill.stopsTop), H.COLORS.SHAMAN, "the fill")
    sameColor(H.Ink(b.acc.head), H.COLORS.SHAMAN, "the head")
    clean()
end)
