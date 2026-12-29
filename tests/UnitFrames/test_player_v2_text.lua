local stub = require("stub")

-- The V2 Player's text assembly (docs/tasks/v2-text-assembly.yaml): the name over the body, the amount
-- on it at its slanted end and the percent at the other (Player.TEXT_V2, Study 068),
-- at UI scale 0.64 and 0.5333; the player's own values winning; Porcelain's arrangement kept.
-- The texts' Solid and Gradient colors (D9) are in test_player_v2_text_color.lua. These hold
-- the V2 body without the identity rail (rail.on false), the arrangement that keeps the floating
-- name; the rail's arrangement is in test_player_rail.lua.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "SHAMAN", isPlayer = true, health = o.health or 3900,
        maxHealth = o.maxHealth or 3900, pct = o.pct or 100, mana = 500, maxMana = 500, powerType = 0,
        powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
    end })
    if o.arch then ns.Player.Set("architecture", o.arch) end
    ns.Player.Set("rail.on", false)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

-- A text's anchor and point, and where the placement puts it: x from the body's left, top the
-- string's top in physical px below the body's top.
local function at(ns, fs, x, top)
    local f = ns.Player.Frame()
    local og = f.origin
    local p, rel, rp, px, py = fs:GetPoint(1)
    return p, rp, stub.Plain(px), stub.Plain(py), ns.Geometry.Px(f.frame, x - og.x), -ns.Geometry.Px(f.frame, top - og.y), rel
end

local function size(ns, fs) return select(2, fs:GetFont()) end

local function near3(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
    return true
end

-- Checks the three texts against Player.TEXT_V2 at px per unit k: reference px r map to round(r x k / 1.2).
local function assembly(ns, what)
    local f = ns.Player.Frame()
    local k, W, H = f.px.k, f.px.W, f.px.H
    local function q(r) return math.floor(r * k / 1.2 + 0.5) end
    local t = f.text
    local function check(fs, name, point, x, base, px)
        T.near(size(ns, fs), ns.Geometry.Px(fs, px), 1e-6, what .. ": " .. name .. " size")
        local p, rp, gx, gy, wx, wy = at(ns, fs, x, base - 0.8 * px)
        T.eq(p, point, what .. ": " .. name .. " anchor")
        T.eq(rp, "TOPLEFT", what .. ": " .. name .. " on the layer's top-left")
        T.near(gx, wx, 1e-6, what .. ": " .. name .. " x")
        T.near(gy, wy, 1e-6, what .. ": " .. name .. " baseline")
    end
    local V = ns.Player.TEXT_V2
    check(t.name, "name", "TOPLEFT", q(V.name.inset), q(V.name.base), V.name.size / 1.2 * k)
    local left = ns.Player.Settings()["amount.align"] == "LEFT"
    check(t.amount, "amount", left and "TOPLEFT" or "TOPRIGHT", left and q(V.amount.inset) or W - q(V.amount.inset), q(V.amount.base),
        V.amount.size / 1.2 * k)
    check(t.percent, "percent", "TOPRIGHT", W - q(V.percent.inset), math.floor(H / 2 + V.percent.middle * k / 1.2 + 0.5),
        V.percent.size / 1.2 * k)
end

T.test("v2 text: a fresh V2 store draws the name, the amount and the percent at 0.64", function()
    local _, ns = load()
    local f, st, S = ns.Player.Frame(), ns.Player.Settings(), ns.Style
    T.eq(f.px.W .. "x" .. f.px.H, S.COMIC.width .. "x" .. S.COMIC.height)
    assembly(ns, "0.64")

    -- At 1.2 px a unit the reference px are the drawn px: the name's baseline 10 px over the
    -- bar's top at x 10; the amount and the percent on the bar, the percent the larger.

    local _, _, nx = at(ns, f.text.name, 0, 0)
    T.near(nx, ns.Geometry.Px(f.frame, 10 - f.origin.x), 1e-6, "name at x 10")
    for _, name in ipairs({ "amount", "percent" }) do
        local b = f.boxes[name]
        local base = b.top + S.UNIT.ascent * b.px
        T.truthy(base > 0 and base <= f.px.H, name .. "'s baseline on the bar")
    end
    T.truthy(f.boxes.percent.px > 2 * f.boxes.amount.px, "the percent leads")

    T.eq(st.healthText, "full", "the amount reads the current health alone, in full")
    T.eq(stub.Text(f.text.amount), "3,900")
    T.eq(stub.Text(f.text.percent), "100%")
    local r, g, b, a = f.text.amount:GetTextColor()
    T.truthy(near3({ r, g, b }, S.COMIC.white), "the amount in white, as the percent")
    T.eq((f.text.amount:GetFont()), (f.text.percent:GetFont()), "in the percent's font")
    T.near(a, 1, 1e-6, "whole")
    T.truthy(near3({ f.text.name:GetTextColor() }, S.COMIC.text), "the name too")
    T.truthy(near3({ f.text.percent:GetTextColor() }, S.COMIC.white), "the percent in white")
    T.eq(select(3, f.text.amount:GetFont()), "OUTLINE", "the amount outlined")
    T.eq(select(3, f.text.percent:GetFont()), "THICKOUTLINE", "the percent the more")
    for _, name in ipairs({ "name", "amount", "percent" }) do
        T.eq((f.text[name].__shadowOffset or { 0 })[1], 0, name .. ": no shadow beside its outline")
    end
    T.eq(#stub.errors, 0)
end)

T.test("v2 text: the untouched amount stands opposite the percent, with the name tag on, off or at the other end", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    for _, case in ipairs({ { true, nil }, { false, nil }, { true, false } }) do
        T.truthy(P.Set("rail.on", case[1]))
        if type(case[2]) == "nil" then P.Reset("rail.flip") else P.Set("rail.flip", case[2]) end
        T.truthy(f.boxes.amount.align ~= f.boxes.percent.align,
            ("the tag %s, flip %s: the amount and the percent at one end"):format(tostring(case[1]), tostring(case[2])))
    end
end)

T.test("v2 text: at UI scale 0.5333 every text maps through the effective scale once", function()
    local _, ns = load({ scale = 0.5333 })
    local f = ns.Player.Frame()
    local C, k = ns.Style.COMIC, f.px.k / 1.2
    T.truthy(math.abs(f.px.W - C.width * k) <= 1 and math.abs(f.px.H - C.height * k) <= 1, "the body at the scale")
    assembly(ns, "0.5333")
    T.near(size(ns, f.text.percent), ns.Geometry.Px(f.text.percent, ns.Player.TEXT_V2.percent.size / 1.2 * f.px.k), 1e-6,
        "its reference px, scaled once")
end)

-- The client keeps one alpha per text: SetTextColor's fourth value and SetAlpha, the later
-- winning (stub.AlphaRule).
T.test("v2 text: a health update keeps each text's opacity", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local _, ns = load()
        local f = ns.Player.Frame()
        T.truthy(ns.Player.Set("amount.alpha", 0.74))
        stub.FireEvent("UNIT_HEALTH", "player")
        T.near(f.text.amount:GetAlpha(), 0.74, 1e-6, "the amount at its own opacity")
        T.truthy(ns.Player.Set("percent.alpha", 0.5))
        stub.FireEvent("UNIT_HEALTH", "player")
        T.near(f.text.percent:GetAlpha(), 0.5, 1e-6, "the percent at its own opacity")
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

T.test("v2 text: the percent's baseline follows a height the player sets", function()
    local _, ns = load()
    T.truthy(ns.Player.Set("h", 60 / 1.2))
    T.eq(ns.Player.Frame().px.H, 60)
    assembly(ns, "h 60")
end)

T.test("v2 text: values the player set win, reset returns the defaults, and Porcelain keeps its arrangement", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("percent.size", 30))
    T.truthy(P.Set("amount.align", "RIGHT"))
    T.truthy(P.Set("amount.alpha", 0.6))
    T.truthy(P.Set("healthText", "value"))
    T.near(size(ns, f.text.percent), ns.Geometry.Px(f.text.percent, 36), 1e-6, "30 units at 1.2")
    T.eq(select(1, f.text.amount:GetPoint(1)), "TOPRIGHT", "the amount's own alignment")
    T.near(select(4, f.text.amount:GetTextColor()), 0.6, 1e-6, "its own opacity")
    T.eq(stub.Text(f.text.amount), "3.9K", "its own format")
    T.truthy(P.Set("architecture", "porcelain"))
    T.truthy(P.Set("architecture", "v2"))
    T.eq(P.Settings()["percent.size"], 30, "kept through a switch")
    for _, k in ipairs({ "percent.size", "amount.align", "amount.alpha", "healthText" }) do P.Reset(k) end
    assembly(ns, "after reset")

    T.truthy(P.Set("architecture", "porcelain"))
    local st, T0 = P.Settings(), P.TEXT
    T.eq(st["percent.size"], T0.percent.size / 1.2, "Porcelain's percent size")
    T.eq(st["amount.align"], "LEFT")
    T.eq(st.healthText, "value")
    local k = f.px.k
    local px = T0.percent.size / 1.2 * k
    local _, _, gx, gy, wx, wy = at(ns, f.text.percent, f.px.W - T0.percent.inset, T0.percent.base - 0.8 * px)
    T.near(gx, wx, 1e-6, "Porcelain's percent inset")
    T.near(gy, wy, 1e-6, "and baseline")
    local r, g, b = f.text.amount:GetTextColor()
    T.truthy(near3({ r, g, b }, ns.Style.READOUT.muted), "Porcelain's amount stays muted")
end)

-- Render.Font keeps a text's color across a font change (the client's font object resets it)
-- from what Render.TextColor set, never from a read of the client's color.
T.test("v2 text: a font change keeps each text's color without reading it back", function()
    local _, ns = load({ unit = { class = "PRIEST" } })
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("percent.custom", { 0.25, 0.5, 0.75 }))
    T.truthy(P.Set("percent.source", "custom"))
    local fs = f.text.percent
    local reads = 0
    local get = fs.GetTextColor
    fs.GetTextColor = function(self) reads = reads + 1 return get(self) end
    T.truthy(P.Set("percent.size", 20), "a font change")
    ns.Render.Font(fs, P.Settings()["percent.font"], 30)
    T.eq(reads, 0, "no color read back")
    fs.GetTextColor = get
    T.truthy(near3({ fs:GetTextColor() }, { 0.25, 0.5, 0.75 }), "the color kept")
    T.eq(#stub.errors, 0)
end)

-- Round 1, finding 10: a name update or a color change leaves the percent's opacity as the
-- health update set it (I.HealthAlphas follows every color). The full-health curve is a plain
-- step the stand-in evaluates at the unit's percent.
T.test("v2 text: a name update or a color change leaves a percent hidden at full health hidden", function()
    stub.AlphaRule = true
    local was = { cu = _G.C_CurveUtil, uhp = _G.UnitHealthPercent }
    _G.C_CurveUtil = { CreateCurve = function()
        local c = { points = {} }
        function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
        function c:SetType() end
        return c
    end }
    _G.UnitHealthPercent = function(u, predicted, curve)
        local x = stub.Plain(was.uhp(u, predicted)) / 100
        if type(curve) ~= "table" then return was.uhp(u, predicted, curve) end
        local y = curve.points[1][2]
        for _, p in ipairs(curve.points) do if x >= p[1] then y = p[2] end end
        return y
    end
    local ok, err = pcall(function()
        local _, ns = load({ unit = { class = "PRIEST", pct = 100 } })
        local P, f = ns.Player, ns.Player.Frame()
        T.truthy(P.Set("hideFullHealth", true))
        T.truthy(P.Set("name.source", "class"))
        stub.FireEvent("UNIT_HEALTH", "player")
        T.eq(stub.Plain(f.text.percent:GetAlpha()), 0, "hidden at full health")
        stub.units.player.name = "Pinnochio"
        stub.FireEvent("UNIT_NAME_UPDATE", "player")
        T.eq(stub.Plain(f.text.percent:GetAlpha()), 0, "still hidden after the name update")
        T.eq(stub.Plain(f.text.name:GetAlpha()), 1, "the name at its opacity")
        T.truthy(P.Set("percent.source", "class"))
        T.eq(stub.Plain(f.text.percent:GetAlpha()), 0, "still hidden after a color change")
        T.eq(stub.Plain(ns.Render.TextGradientState(f.text.percent).top:GetAlpha()), 0, "its twin too")
    end)
    _G.C_CurveUtil, _G.UnitHealthPercent = was.cu, was.uhp
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)
