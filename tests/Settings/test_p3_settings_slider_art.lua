local stub = require("stub")

-- The Fuse's drawn parts against 059-J (docs/tasks/p3-settings-slider-art.yaml): the track and
-- its ash, the lit line, the ember with its core and glow, the Engraved entry and its rule, at
-- rest, under the pointer, held, typed and keyed. Every slider is drawn by Controls.Slider and
-- draws the same.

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

local KIT

T.test("slider art: at rest the track, ash, lit line, ember and entry take 059-J's measures and colors", function()
    local ns, parent = load()
    KIT = ns.Style.KIT
    local F, acc = ns.Style.FUSE, ns.Style.Accent()
    local c = fuse(ns, parent, 50, 300)
    local t = c.track

    -- .track { left: 7px; right: 7px } and the entry right of it: .row-controls gap 9, width 46.
    T.eq(t.x, 8, "the track starts 7 x 1.2 px in")
    T.eq(c.entryRect.w, 55, "the entry is 46 x 1.2 px wide")
    -- .unit: min-width 14, 7 before it (8 + 20 at 1.2, room for "ms").
    T.eq(c.entryRect.x, 300 - 28 - 55, "at the right end, before the unit's room")
    T.eq(t.w, 300 - 28 - 55 - 11 - 2 * 8, "the track ends 7 x 1.2 px before the 9 x 1.2 px gap")

    -- .ash: repeating-linear-gradient(var(--edge) 0 2px, transparent 2px 5px).
    local d = c.ashFrame.dashes
    T.eq(d.shown, math.ceil(t.w / 6), "a dash every 5 x 1.2 px")
    local unit = ns.Geometry.Px(c.ashFrame, 1)
    for i = 1, 3 do
        local _, _, _, x = d[i]:GetPoint(1)
        T.near(x / unit, (i - 1) * 6, 1e-6, "dash " .. i .. " starts on the period")
        T.eq(d[i].len, 2, "each dash 2 x 1.2 px, rounded")
        T.eq(d[i].__color[1], F.edge[1])
        T.eq(d[i].__color[3], F.edge[3], "in 059-J's --edge")
    end
    T.eq(d[d.shown].len, math.min(2, t.w - (d.shown - 1) * 6), "the last dash is cut at the track's end")

    -- .lit: 2 px in the accent from the track's left to the value.
    local lit = rect(c.view, "lit")
    T.eq(lit.x, t.x)
    T.eq(lit.w, math.floor(t.w * 0.5 + 0.5), "to the value")
    T.eq(lit.h, 2)
    T.truthy(near3(c.view.jk.lit, acc), "in the class accent")

    -- .ember: 10 px accent disc, :after inset 3 px core in --text, box-shadow 0 0 8px #..6e.
    local disc, core, glow = rect(c.emberView, "disc"), rect(c.emberView, "core"), rect(c.emberView, "glow")
    T.eq(disc.w, 12, "the ember is 10 x 1.2 px")
    T.eq(core.w, 5, "its core 4 x 1.2 px, rounded")
    T.eq(glow.w, 32, "its glow spans the 8 px blur at 1.2")
    T.eq(disc.x + disc.w / 2, glow.x + glow.w / 2, "disc and glow share a center")
    T.truthy(near3(c.emberView.jk.disc, acc), "the disc is the accent")
    T.truthy(near3(c.emberView.jk.core, F.text), "the core is --text")
    T.truthy(near3(c.emberView.jk.glow, acc), "the glow is the accent")
    T.near(c.emberView.jk.glow:GetAlpha(), 0x6e / 255, 1e-6, "at the shadow's alpha")
    T.eq(c.emberView.jk.glow.__texture or c.emberView.jk.glow:GetTexture(), ns.Media.SHAPES.emberGlow)

    -- .engraved.number: 1 px --edge rule, number in --text, 14 x 1.2 px.
    local rule = rect(c.view, "rule")
    T.eq(rule.h, 1)
    T.eq(rule.w, 55)
    T.truthy(near3(c.view.jk.rule, F.edge), "the rule is --edge at rest")
    local r, g, b = c.field:GetTextColor()
    T.truthy(math.abs(r - F.text[1]) < 0.01 and math.abs(b - F.text[3]) < 0.01, "the number is --text")
    T.eq(select(2, c.field:GetFont()), ns.Geometry.Px(c.field, 17), "at 14 x 1.2 px, rounded")
    T.falsy(c.view.jk.focusT and c.view.jk.focusT:IsShown(), "no focus line")
end)

T.test("slider art: under the pointer the ember grows 1.18 times over 150 ms; the entry's rule stays unlit", function()
    local ns, parent = load()
    local F = ns.Style.FUSE
    local c = fuse(ns, parent, 50, 300)
    c.hit:GetScript("OnEnter")(c.hit)
    drive(c, 75)
    local mid = rect(c.emberView, "disc").w
    T.truthy(mid >= 12 and mid <= 14, "half way it is between")
    drive(c, 100)
    T.eq(rect(c.emberView, "disc").w, 14, "12 x 1.18, rounded")
    T.eq(rect(c.emberView, "core").w, 6, "the core grows with it")
    T.eq(rect(c.emberView, "glow").w, 38, "and the glow")
    T.truthy(near3(c.view.jk.rule, F.edge), "hovering the track does not light the entry's rule")
    c.hit:GetScript("OnLeave")(c.hit)
    drive(c, 200)
    T.eq(rect(c.emberView, "disc").w, 12, "it shrinks back on leave")

    local off = load({ motion = false })
    local c2 = fuse(off, parent, 50, 300)
    c2.hit:GetScript("OnEnter")(c2.hit)
    T.eq(rect(c2.emberView, "disc").w, 14, "with motion off it grows at once")
end)

T.test("slider art: held, the ember is --hot with the hot glow; the entry's rule is not lit by the hold", function()
    local ns, parent = load()
    local F = ns.Style.FUSE
    local c = fuse(ns, parent, 50, 300)
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local was = rawget(_G, "IsMouseButtonDown")
    _G.IsMouseButtonDown = function() return true end
    stub.cursorPos = { 200 * c.hit:GetEffectiveScale(), 500 }
    c.hit:GetScript("OnEnter")(c.hit)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    drive(c, 200)
    T.eq(F.hot[1], 0xe9 / 255)
    T.truthy(near3(c.emberView.jk.disc, F.hot), "the disc is 059-J's --hot #e97532")
    T.truthy(near3(c.emberView.jk.glow, F.hot), "the glow is hot")
    T.near(c.emberView.jk.glow:GetAlpha(), 0x77 / 255, 1e-6, "at the held shadow's alpha")
    T.eq(rect(c.emberView, "glow").w, 42, "the 9 px blur's glow, 36 x 1.18 under the pointer")
    T.truthy(near3(c.emberView.jk.core, F.text), "the core keeps --text")
    T.truthy(near3(c.view.jk.rule, F.edge), "the rule stays --edge")
    T.eq(rect(c.view, "rule").h, 1)
    _G.IsMouseButtonDown = function() return false end
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    T.truthy(near3(c.emberView.jk.disc, ns.Style.Accent()), "released, the accent again")
    _G.IsMouseButtonDown = was
end)

T.test("slider art: the entry's rule lights under the pointer and is 2 px with a white number while typed", function()
    local ns, parent = load()
    local F, acc = ns.Style.FUSE, ns.Style.Accent()
    local c = fuse(ns, parent, 50, 300)
    c.field:GetScript("OnEnter")(c.field)
    T.truthy(near3(c.view.jk.rule, acc), ".number:hover lights the rule")
    c.field:GetScript("OnLeave")(c.field)
    T.truthy(near3(c.view.jk.rule, F.edge), "and leaving puts it back")
    c.field:SetFocus()
    c.field:GetScript("OnEditFocusGained")(c.field)
    T.eq(rect(c.view, "rule").h, 2, ".number:focus: 2 px")
    T.truthy(near3(c.view.jk.rule, acc), "in the accent")
    local r, g, b = c.field:GetTextColor()
    T.truthy(r > 0.99 and g > 0.99 and b > 0.99, "the number is white while typed")
end)

T.test("slider art: a key move draws a 1 px --text line 4 x 1.2 px around the track, not the entry", function()
    local ns, parent = load()
    local F = ns.Style.FUSE
    local c = fuse(ns, parent, 50, 300)
    ns.Controls.Focus(c)
    c.keyShown = true
    c:Paint()
    local t = c.track
    local top, left = rect(c.view, "focusT"), rect(c.view, "focusL")
    T.eq(top.h, 1)
    T.eq(top.x, t.x - 5 - 1, "offset 4 x 1.2 px, rounded, outside the track")
    T.eq(top.w, t.w + 2 * 6, "around the track only")
    T.truthy(top.x + top.w <= c.entryRect.x, "short of the entry")
    T.eq(left.h, KIT.trackBox + 2 * 6, "the track's 14 x 1.2 px height plus the offset")
    T.truthy(near3(c.view.jk.focusT, F.text), "in --text")
    ns.Controls.Blur()
end)

T.test("slider art: every slider draws the same parts at the same sizes, whatever its range and value", function()
    local ns, parent = load()
    local a = fuse(ns, parent, 56, 300, { label = "Quiet track height (%)" })
    local b = fuse(ns, parent, 0.9, 300, { label = "Face opacity (%)", min = 0, max = 1, step = 0.01 })
    for _, k in ipairs({ "disc", "core", "glow" }) do
        T.eq(rect(a.emberView, k).w, rect(b.emberView, k).w, k)
        T.truthy(near3(a.emberView.jk[k], { b.emberView.jk[k]:GetVertexColor() }), k .. " color")
    end
    T.eq(a.ashFrame.dashes.shown, b.ashFrame.dashes.shown)
    T.eq(rect(a.view, "rule").h, rect(b.view, "rule").h)
    T.truthy(near3(a.view.jk.rule, { b.view.jk.rule:GetVertexColor() }), "the same rule")
end)

T.test("slider art: a new width shows or hides dashes at the end and moves none", function()
    local ns, parent = load()
    local c = fuse(ns, parent, 50, 300)
    local d = c.ashFrame.dashes
    local first = d[1]
    local _, _, _, x1 = first:GetPoint(1)
    c:Layout(0, 0, 200, 1)
    T.eq(d.shown, math.ceil(c.track.w / 6))
    T.falsy(d[d.shown + 1]:IsShown(), "the dashes past the end hide")
    local _, _, _, x2 = first:GetPoint(1)
    T.eq(x1, x2, "the first dash stays")
    c:Layout(0, 0, 300, 1)
    T.truthy(d[d.shown]:IsShown(), "and show again")
end)
