local stub = require("stub")

-- A settings slider's drawn parts (Study 091): the inked track and its fill, the paper handle and the number's box, at rest, under the
-- pointer, held, typed and keyed. Every slider is drawn by Controls.Slider and draws the same.

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.API.MotionOn = function() return o.motion ~= false end
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(600, 400)
    return ns, parent
end

local function bound(v)
    local b = { v = v }
    b.get = function() return b.v end
    b.set = function(x) b.v = x end
    return b
end

local function fuse(ns, parent, v, w, o)
    local b = bound(v)
    o = o or {}
    o.label, o.min, o.max, o.step, o.get, o.set = o.label or "Size", o.min or 0, o.max or 100, o.step or 1, b.get, b.set
    local c = ns.Controls.Slider(parent, o)
    c.font = "general"
    c:Layout(0, 0, w or 300, 1)
    return c, b
end

local function drive(c, ms)
    local fn = c.driver:GetScript("OnUpdate")
    if fn then fn(c.driver, ms / 1000) end
end

local function near3(t, want)
    local r, g, b = t:GetVertexColor()
    return math.abs(r - want[1]) < 0.01 and math.abs(g - want[2]) < 0.01 and math.abs(b - want[3]) < 0.01
end

-- An item's drawn rect in px, as Render placed it.
local function rect(v, key)
    local t = v.jk[key]
    local L = t and v.last[t]
    return L and { x = L.x, y = L.y, w = L.w, h = L.h }
end

-- Whether the accent line inside piece key's ink shows.
local function lit(v, key)
    local t = v.jk[key .. "LitT"]
    return t ~= nil and t:IsShown() and t:GetAlpha() > 0
end

T.test("slider art: at rest an inked track filled to the value, a paper handle on it and the number in an inked box", function()
    local ns, parent = load()
    local K, C, acc = ns.Style.KIT, ns.Style.COMIC, ns.Style.Accent()
    local c = fuse(ns, parent, 50, 300)
    local t = c.track
    local half = math.floor(K.gripW / 2)
    T.eq(t.x, half, "the handle at the least value stays inside the row")
    T.eq(c.entryRect.x + c.entryRect.w, 300 - K.unitGap - K.unitRoom, "the number ends before the unit's room")
    T.eq(t.x + t.w + half, c.entryRect.x - K.entryGap, "the track ends a gap before the number")

    local ink, fill = rect(c.ground, "trackInk"), rect(c.view, "lit")
    T.eq(ink.x, 0)
    T.eq(ink.w, t.w + 2 * half, "the track goes under the handle at both ends")
    T.eq(ink.h, K.bar)
    T.truthy(near3(c.ground.jk.trackInk, C.ink), "in ink")
    T.eq(fill.x, K.edge, "the fill starts inside the ink")
    T.eq(fill.h, K.bar - 2 * K.edge)
    T.truthy(near3(c.view.jk.lit, acc), "in the class accent")

    local grip, face = rect(c.gripView, "ink"), rect(c.gripView, "face")
    T.eq(grip.w, K.gripW)
    T.eq(grip.h, K.gripH)
    T.eq(face.w, K.gripW - 2 * K.edge, "the paper inside its ink")
    T.truthy(near3(c.gripView.jk.face, C.paper))
    T.eq(c.gripX, t.x + math.floor(t.w * 0.5 + 0.5), "at the value")
    T.eq(fill.x + fill.w, c.gripX, "the fill ends under the handle")

    T.eq(rect(c.ground, "entryInk").w, K.number)
    T.truthy(near3(c.ground.jk.entry, ns.Style.SHELL.field), "the number's ground")
    T.falsy(lit(c.ground, "entry"), "not lit at rest")
    T.falsy(c.gripView.jk.litT and c.gripView.jk.litT:IsShown(), "nor is the handle")
end)

T.test("slider art: under the pointer the handle lights over 150 ms and keeps its size", function()
    local ns, parent = load()
    local c = fuse(ns, parent, 50, 300)
    local wide = rect(c.gripView, "ink").w
    c.hit:GetScript("OnEnter")(c.hit)
    drive(c, 75)
    local a = c.gripView.jk.litT:GetAlpha()
    T.truthy(a > 0 and a < 1, "half way it is between")
    drive(c, 100)
    T.near(c.gripView.jk.litT:GetAlpha(), 1, 1e-6, "lit")
    T.truthy(near3(c.gripView.jk.litT, ns.Style.Accent()), "in the class accent")
    T.eq(rect(c.gripView, "ink").w, wide)
    T.falsy(lit(c.ground, "entry"), "hovering the track does not light the number")
    c.hit:GetScript("OnLeave")(c.hit)
    drive(c, 200)
    T.isnil(c.gripView.jk.litT, "and at rest again")

    local off = load({ motion = false })
    local c2 = fuse(off, parent, 50, 300)
    c2.hit:GetScript("OnEnter")(c2.hit)
    T.near(c2.gripView.jk.litT:GetAlpha(), 1, 1e-6, "with motion off it lights at once")
end)

T.test("slider art: the number's box lights under the pointer and while typed", function()
    local ns, parent = load()
    local c = fuse(ns, parent, 50, 300)
    c.field:GetScript("OnEnter")(c.field)
    T.truthy(lit(c.ground, "entry"), "under the pointer")
    c.field:GetScript("OnLeave")(c.field)
    T.falsy(lit(c.ground, "entry"), "and leaving puts it back")
    c.field:SetFocus()
    c.field:GetScript("OnEditFocusGained")(c.field)
    T.truthy(lit(c.ground, "entry"), "while typed")
end)

T.test("slider art: a key move draws a focus line around the track, not the number", function()
    local ns, parent = load()
    local c = fuse(ns, parent, 50, 300)
    T.falsy(rect(c.view, "focusT"), "none at rest")
    ns.Controls.Focus(c)
    c.keyShown = true
    c:Paint()
    local top, track = rect(c.view, "focusT"), rect(c.ground, "trackInk")
    T.truthy(top.x <= track.x and top.x + top.w >= track.x + track.w, "around the track")
    T.truthy(top.x + top.w <= c.entryRect.x, "short of the number")
    ns.Controls.Blur()
end)

T.test("slider art: every slider draws the same parts at the same sizes, whatever its range and value", function()
    local ns, parent = load()
    local a = fuse(ns, parent, 56, 300, { label = "Track height (%)" })
    local b = fuse(ns, parent, 0.9, 300, { label = "Health bar opacity (%)", min = 0, max = 1, step = 0.01 })
    for _, k in ipairs({ "ink", "face" }) do
        T.deq({ rect(a.gripView, k).w, rect(a.gripView, k).h }, { rect(b.gripView, k).w, rect(b.gripView, k).h }, k)
    end
    for _, k in ipairs({ "trackInk", "entryInk" }) do T.deq(rect(a.ground, k), rect(b.ground, k), k) end
end)

T.test("slider art: a drag draws the fill and leaves the boxes; a new width or color draws them again", function()
    local ns, parent = load()
    local color = { 1, 0, 0 }
    local c, b = fuse(ns, parent, 50, 300, { tint = { get = function() return color end, set = function() end } })
    local draws, real = 0, ns.Render.Execute
    ns.Render.Execute = function(v, ...)
        if v == c.ground then draws = draws + 1 end
        return real(v, ...)
    end
    for v = 51, 55 do
        b.v = v
        c:Refresh()
    end
    T.eq(draws, 0, "five steps leave the boxes")
    color[2] = 1
    c:Refresh()
    T.eq(draws, 1, "a color changed in place")
    T.truthy(near3(c.ground.jk.tint, color), "is shown")
    c:Layout(0, 0, 340, 1)
    T.eq(draws, 2, "a new width")
    ns.Render.Execute = real
end)
