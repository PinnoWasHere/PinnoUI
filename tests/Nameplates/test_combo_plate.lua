local stub = require("stub")
local H = require("pu_harness")
local W = require("plates_world")

-- Combo points on the target's nameplate (PenUltimateUI/UnitFrames/Combo.lua, "On the nameplate";
-- docs/tasks/p2-combo.yaml): Daylight UI's own nameplate row, on every plate PenUltimate UI draws, leaning
-- and seated under the bar's border. Daylight UI keeps the count and the height; PenUltimate UI's plates
-- turned off give its look back. The fixture starts with them off.

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ class = o.class or "ROGUE", on = o.plates == true, scale = o.scale, module = o.module })
    return DUI, ns
end

local function row() return stub.nameplates.Combo.row end

local function plateOn(ns, v)
    W.switch(ns, v ~= false)
    ns.Combo.Repaint()
    stub.RunTimers()
end

-- A hostile mob on nameplate1, targeted, with n points.
local function targeted(n)
    local p = W.show("nameplate1", W.mob())
    W.target("nameplate1")
    stub.comboPoints = n or 3
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
    stub.RunTimers()
    return p
end

local function pieces(ns, pip) return ns.Combo.PlatePieces()[pip] end

-- Every region under the row but PenUltimate UI's pieces, as one string: shown, alpha, vertex color,
-- texture, points, and each bar's value and masks.
local function snapshot(ns, r)
    local mine = {}
    for _, t in pairs(ns.Combo.PlatePieces()) do
        for _, k in ipairs({ "skin", "lit", "fullLit", "track" }) do if t[k] then mine[t[k]] = true end end
    end
    local function num(v) return type(v) == "number" and string.format("%.4f", v) or tostring(v) end
    local function describe(x)
        local parts = {}
        if x.IsShown then parts[#parts + 1] = tostring(x:IsShown()) end
        if x.GetAlpha then parts[#parts + 1] = num(x:GetAlpha()) end
        if x.GetVertexColor then
            local a, b, c = x:GetVertexColor()
            parts[#parts + 1] = num(a) .. num(b) .. num(c)
        end
        if x.GetNumPoints then
            for i = 1, x:GetNumPoints() do
                local p, rel, rp, dx, dy = x:GetPoint(i)
                parts[#parts + 1] = tostring(p) .. tostring(rp) .. num(dx) .. num(dy) .. tostring(rel)
            end
        end
        if x.GetNumMaskTextures then parts[#parts + 1] = "masks" .. x:GetNumMaskTextures() end
        return table.concat(parts, ",")
    end
    local out, seen = {}, {}
    -- A mask nothing wears draws nothing: Daylight UI keeps the ones a lean made.

    local function mask(x) return x.IsObjectType and x:IsObjectType("MaskTexture") end
    local function walk(f)
        if seen[f] or mine[f] then return end
        seen[f] = true
        out[#out + 1] = describe(f)
        if f.GetStatusBarTexture then out[#out + 1] = "fill " .. describe(f:GetStatusBarTexture()) end
        for _, x in ipairs({ f:GetRegions() }) do
            if not (mine[x] or mask(x)) then out[#out + 1] = describe(x) end
        end
        for _, c in ipairs({ f:GetChildren() }) do walk(c) end
    end
    walk(r)
    return table.concat(out, "\n")
end

T.test("combo plate: every plate PenUltimate UI draws has the one look, with no switch of its own", function()
    local _, ns = load({ plates = true })
    T.isnil(ns.DEFAULTS.combo.plate)
    ns.mod.db.combo.plate = false
    local p = targeted()
    T.eq(row().plate, p, "fixture: Daylight UI's row is on the target's plate")
    T.truthy(ns.Plates.Drawn(p), "fixture: PenUltimate UI draws the plate")
    T.eq(ns.Combo.PlateState(), "on")
    T.eq(row().pips[1].body.holder:GetAlpha(), 0)
    noErrors()
end)

-- Where the row's outline runs at its middle height against the body's black border along its bottom,
-- in units from the bar's left, and the row's lean.
local function placed(ns, p)
    local r, s = row(), ns.Plates.States()[p]
    local bar, x, w, out, T0, slope = ns.Plates.Border(s, false)
    local pt, to, rp, left, y = r:GetPoint(1)
    T.eq(pt, "TOPLEFT"); T.eq(to, bar); T.eq(rp, "BOTTOMLEFT")
    local n, lean = #r.pips, slope * r.pipH
    local span = n * r.pipW + (n - 1) * r.pipGap
    return { from = left + lean / 2, to = left + span - lean / 2, x = x, w = w, y = -y, out = out, T = T0, slope = slope }
end

T.test("combo plate: the row is centered under the bottom border and as wide, at every size, slant and edge", function()
    local DUI, ns = load({ plates = true })
    local p = targeted(3)
    local function check(what)
        stub.RunTimers()
        local g = placed(ns, p)
        T.truthy(math.abs(g.from - g.x) < 1e-6 and math.abs(g.to - g.x - g.w) < 1e-6,
            what .. ": " .. g.from .. " to " .. g.to .. ", the border " .. g.x .. " to " .. g.x + g.w)
        T.truthy(g.y >= g.out, what .. ": clear of the outer line")
    end
    check("as shipped")
    local db = ns.mod.db.plates
    db.target = db.target or {}
    for _, cut in ipairs({ 0, 6, 24 }) do
        for _, edge in ipairs({ 0, 2.5, 6 }) do
            for _, line in ipairs({ 0, 1.25, 6 }) do
                db.target.bodyCut, db.target.edgeSize, db.target.keylineSize = cut, edge, line
                ns.Plates.Repaint()
                check(cut .. "/" .. edge .. "/" .. line)
            end
        end
    end
    for _, v in ipairs({ { "width", 90 }, { "height", 22 }, { "scale", 0.7 }, { "target.width", 1.6 }, { "target.scale", 1.3 }, { "comboHeight", 12 },
        { "comboGap", 0 }, { "comboWidth", 0.95 } }) do
        DUI:Set("Nameplates", v[1], v[2])
        check(v[1])
    end
    T.eq(W.measureErrors, 0)
    noErrors()
end)

T.test("combo plate: Row width is a share of the border, still centered", function()
    local _, ns = load({ plates = true })
    local p = targeted(3)
    ns.mod.db.combo.plateWidth = 0.5
    ns.Combo.Repaint()
    local g = placed(ns, p)
    T.truthy(math.abs((g.to - g.from) - g.w / 2) < 1e-6)
    T.truthy(math.abs((g.to + g.from) / 2 - (g.x + g.w / 2)) < 1e-6)
    noErrors()
end)

T.test("combo plate: each pip leans as the body's ends do, its fill cut to match", function()
    local _, ns = load({ plates = true })
    local p = targeted(3)
    local slope = placed(ns, p).slope
    T.truthy(slope > 0, "fixture: the body leans")
    for _, pip in ipairs(row().pips) do
        local t = pieces(ns, pip)
        local pts = t.d.pts
        T.truthy(math.abs((pts[1][1] - pts[4][1]) / t.d.H - slope) < 1e-9, "the left end")
        T.truthy(math.abs((pts[2][1] - pts[3][1]) / t.d.H - slope) < 1e-9, "the right end")
        T.truthy(pip.bar:GetStatusBarTexture():GetNumMaskTextures() > 0, "the fill is cut")
        T.truthy(pip.bar:GetStatusBarTexture():GetNumMaskTextures() <= 3, "by no more masks than the client takes")
    end
    noErrors()
end)

-- Daylight UI's full-row bar shown. The unit frames are not loaded here, so their combo
-- settings are handed to Daylight UI's paint directly. Returns the undo.
local function fullRow(DUI)
    local get = DUI.Get
    DUI.Get = function(self, scope, key, ...)
        if scope == "UnitFrames" and key == "combo" then return { colorMode = "color", fullRed = true, fullAll = true } end
        return get(self, scope, key, ...)
    end
    return function() DUI.Get = get end
end

-- An empty fill has no width, and the client can draw up to a pixel of it either side of its edge
-- while the camera moves (owner report, 2026-12-28: yellow and red at the left of every empty pip).
T.test("combo plate: an empty fill, either color, ends where nothing draws", function()
    local DUI, ns = load({ plates = true })
    for _, all in ipairs({ true, false }) do
        local undo = all and fullRow(DUI) or function() end
        for _, cut in ipairs({ 0, 12 }) do
            ns.mod.db.plates.target = { bodyCut = cut }
            ns.Plates.Repaint()
            targeted(0)
            stub.nameplates.Combo.Paint(row())
            stub.RunTimers()
            for i, pip in ipairs(row().pips) do
                local t = pieces(ns, pip)
                local what = "pip " .. i .. (all and ", full row" or "") .. ", cut " .. cut
                local px = ns.Geometry.Px(pip, 1)
                local _, _, _, start = pip.bar:GetPoint(1)
                local _, _, _, track = t.track:GetPoint(1)
                T.truthy(track - start >= 3 * px - 1e-6, what .. ": both fills start clear of the track")
                local function wears(bar, mk)
                    local fill = bar:GetStatusBarTexture()
                    T.truthy(fill:GetNumMaskTextures() <= 3, what .. ": no more masks than the client takes")
                    for n = 1, fill:GetNumMaskTextures() do if fill:GetMaskTexture(n) == mk then return true end end
                end
                T.truthy(wears(pip.bar, t.under), what .. ": the fill keeps to the track")
                if all then
                    T.truthy(wears(pip.full, t.fullTrack), what .. ": the full color keeps to the track")
                    local _, rel, rp, x = t.under:GetPoint(1)
                    T.truthy(pip.full:IsShown(), what .. ": fixture: shown"); T.eq(rel, pip.full:GetStatusBarTexture(), what); T.eq(rp, "TOPRIGHT")
                    T.truthy(math.abs(x - (track - start)) < 1e-6, what .. ": an empty full color cuts at the track's start")
                    local _, _, _, kx = t.keep:GetPoint(1)
                    T.truthy(kx > 0, what .. ": a full one leaves none of the first stroke")
                end
            end
        end
        undo()
    end
    noErrors()
end)

T.test("combo plate: the row fades in on a new target", function()
    stub.timeAnimations = true
    local DUI, ns = load({ plates = true })
    W.show("nameplate2", W.mob("Defias Thug"))
    DUI:Set("general", "motion", true)
    targeted(3)
    stub.Advance(1)
    stub.units.target = stub.units.nameplate2
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.truthy(stub.AnimatedAlpha(row()) < 0.1, "coming in, not at once")
    stub.Advance(1)
    T.eq(stub.AnimatedAlpha(row()), 1)
    stub.timeAnimations = nil
    noErrors()
end)

-- The rows PenUltimate UI made that stand shown on plate p.
local function twins(p)
    local out = {}
    for _, c in ipairs({ p:GetChildren() }) do if c.pips and c ~= row() and c:IsShown() then out[#out + 1] = c end end
    return out
end

-- Your target changed, with no timer run: one ends the fade.
local function aim(unit)
    stub.units.target = unit and stub.units[unit] or nil
    stub.FireEvent("PLAYER_TARGET_CHANGED")
end

local function moving(o)
    stub.timeAnimations = true
    local DUI, ns = load(o or { plates = true })
    DUI:Set("general", "motion", true)
    return DUI, ns
end

T.test("combo plate: the row fades out on the plate it leaves, with the points it had", function()
    local _, ns = moving()
    local p = targeted(3)
    stub.Advance(1)
    T.eq(#twins(p), 0, "none while it stands there")
    local at = { row():GetPoint(1) }
    stub.comboPoints = 0
    aim(nil)
    T.falsy(row():IsShown(), "fixture: Daylight UI hides its row at once")
    local t = twins(p)[1]
    T.truthy(t, "a row stays")
    T.eq(#twins(p), 1)
    T.eq(t.pips[3].bar:GetValue(), 3)
    T.eq(t.pips[4].bar:GetValue(), 3, "the fourth is empty")
    T.near(({ t:GetPoint(1) })[4], at[4], 1, "where it stood")
    T.eq(t.pips[1].body.holder:GetAlpha(), 0, "in PenUltimate UI's look")
    T.eq(t:GetAlpha(), 1)
    H.StepFile("Passage%.lua$", 0.05)
    local mid = t:GetAlpha()
    T.truthy(mid > 0 and mid < 1, "fading: " .. mid)
    H.StepFile("Passage%.lua$", 1)
    T.eq(#twins(p), 0, "gone")
    stub.timeAnimations = nil
    noErrors()
end)

T.test("combo plate: a new target takes the row, and a second one fades on the old plate", function()
    local _, ns = moving()
    local other = W.show("nameplate2", W.mob("Defias Thug"))
    local p = targeted(3)
    stub.Advance(1)
    stub.comboPoints = 0
    aim("nameplate2")
    T.eq(row().plate, other)
    T.eq(#twins(p), 1)
    T.eq(#twins(other), 0)
    T.eq(ns.Combo.PlateState(), "on")
    stub.comboPoints = 2
    aim("nameplate1")
    T.eq(#twins(other), 1, "the same second row again")
    T.eq(#twins(p), 0)
    T.eq(twins(other)[1]:GetAlpha(), 1, "whole again")
    H.StepFile("Passage%.lua$", 1)
    T.eq(#twins(other), 0)
    stub.timeAnimations = nil
    noErrors()
end)

T.test("combo plate: a plate the client takes keeps no row for the next unit, and motion off leaves none", function()
    local DUI = moving()
    local p = targeted(3)
    stub.Advance(1)
    aim(nil)
    T.eq(#twins(p), 1)
    p:Hide()
    p:Show()
    T.eq(#twins(p), 0, "gone with its plate")
    aim("nameplate1")
    stub.nameplates.Combo.Leave(p)
    aim(nil)
    T.eq(#twins(p), 0, "the unit left the plate first")
    aim("nameplate1")
    stub.Advance(1)
    DUI:Set("general", "motion", false)
    aim(nil)
    T.eq(#twins(p), 0, "motion off")
    stub.timeAnimations = nil
    noErrors()
end)

T.test("combo plate: on dresses every pip in the C look at Daylight UI's size", function()
    local _, ns = load()
    local p = targeted(3)
    plateOn(ns)
    T.eq(ns.Combo.PlateState(), "on")
    local r = row()
    local S = DaylightUI.Style
    for i, pip in ipairs(r.pips) do
        local t = pieces(ns, pip)
        T.truthy(t, "pieces on pip " .. i)
        T.truthy(t.skin:IsShown()); T.truthy(t.housing:IsShown())
        T.eq(pip.body.holder:GetAlpha(), 0, "Daylight UI's border hidden")
        T.falsy(S.BarBack(pip.bar):IsShown(), "its empty part hidden")
        local _, rel = t.lit:GetPoint(1)
        T.eq(rel, pip.bar:GetStatusBarTexture(), "lit follows the fill")
        local pt, to = pip.bar:GetPoint(1)
        T.eq(pt, "BOTTOMLEFT"); T.eq(to, pip, "the fill is the track along the pip's bottom")
    end
    T.eq(r:GetParent(), p, "the row stays where Daylight UI put it")
    T.eq(r.pips[2].bar:GetValue(), 3, "the count is Daylight UI's")
    noErrors()
end)

-- Daylight UI's own border layout reads back the size it gave a pip (Body.lua); PenUltimate UI reads none.
T.test("combo plate: PenUltimate UI measures nothing on the row", function()
    local _, ns = load()
    targeted()
    local r = row()
    local function refuse(self)
        if debug.traceback():find("DaylightUI_Nameplates[/\\]Body.lua") then return self.__width or 1 end
        error("measured a pip on a restricted plate", 2)
    end
    for _, pip in ipairs(r.pips) do
        for _, m in ipairs({ "GetWidth", "GetHeight", "GetSize", "GetRect", "GetPoint", "GetLeft", "GetTop" }) do
            rawset(pip, m, refuse)
        end
    end
    rawset(r, "GetWidth", refuse); rawset(r, "GetHeight", refuse)
    plateOn(ns)
    T.eq(ns.Combo.PlateState(), "on")
    T.eq(W.measureErrors, 0)
    noErrors()
end)

T.test("combo plate: a power tick on the same plate leaves the pieces; a new target takes them along", function()
    local _, ns = load()
    local p1 = targeted(2)
    plateOn(ns)
    local t = pieces(ns, row().pips[1])
    local painted = 0
    local paint = ns.Render.ComboPaint
    ns.Render.ComboPaint = function(...) painted = painted + 1; return paint(...) end
    stub.comboPoints = 4
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    stub.RunTimers()
    T.eq(painted, 0, "a tick repaints nothing")
    T.eq(row().pips[4].bar:GetValue(), 4)
    local p2 = W.show("nameplate2", W.mob("Defias Thug"))
    W.target("nameplate2")
    T.eq(row().plate, p2)
    T.truthy(painted > 0, "the new plate's row is dressed")
    T.truthy(t.skin:IsShown())
    T.eq(ns.Combo.PlateState(), "on")
    ns.Render.ComboPaint = paint
    T.truthy(p1 ~= p2)
    noErrors()
end)

T.test("combo plate: off gives Daylight UI's look back exactly", function()
    local _, ns = load()
    targeted(3)
    local before = snapshot(ns, row())
    plateOn(ns)
    T.truthy(snapshot(ns, row()) ~= before, "fixture: the look changed the row")
    plateOn(ns, false)
    T.eq(ns.Combo.PlateState(), "off")
    for pip, t in pairs(ns.Combo.PlatePieces()) do
        T.falsy(t.skin:IsShown()); T.falsy(t.lit:IsShown())
        T.eq(pip.body.holder:GetAlpha(), 1)
    end
    T.eq(snapshot(ns, row()), before)
    noErrors()
end)

T.test("combo plate: angled pips come back angled after the look", function()
    local DUI, ns = load()
    DUI:Set("Nameplates", "comboSlant", true)
    stub.RunTimers()
    targeted(5)
    local before = snapshot(ns, row())
    plateOn(ns)
    plateOn(ns, false)
    T.eq(snapshot(ns, row()), before)
    noErrors()
end)

T.test("combo plate: a plate PenUltimate UI does not draw keeps Daylight UI's look", function()
    local _, ns = load({ plates = false })
    local p = targeted()
    ns.Combo.Repaint()
    T.falsy(ns.Plates.Drawn(p))
    T.eq(ns.Combo.PlateState(), "off")
    T.eq(ns.Combo.PlateWhy(), "PenUltimate UI's nameplates are off.")
    T.eq(row().pips[1].body.holder:GetAlpha(), 1)
    noErrors()
end)

T.test("combo plate: PenUltimate UI's plates turned off give the row back; on again dresses it", function()
    local _, ns = load()
    targeted(3)
    local before = snapshot(ns, row())
    plateOn(ns)
    W.switch(ns, false)
    T.eq(ns.Combo.PlateState(), "off")
    T.eq(snapshot(ns, row()), before)
    W.switch(ns, true)
    T.eq(ns.Combo.PlateState(), "on")
    noErrors()
end)

T.test("combo plate: the target's plate going away takes the look off", function()
    local _, ns = load()
    targeted(3)
    plateOn(ns)
    W.target(nil)
    T.isnil(row().plate)
    T.eq(ns.Combo.PlateState(), "off")
    noErrors()
end)

T.test("combo plate: takes its own look settings and follows Daylight UI's colors and size", function()
    local DUI, ns = load()
    targeted(3)
    plateOn(ns)
    local pip = row().pips[2]
    local t = pieces(ns, pip)
    ns.mod.db.combo.plateEdgeColor = { 0.5, 0.25, 0 }
    ns.Combo.Repaint()
    local r, g, b = t.edgeInk.quads[1]:GetVertexColor()
    T.eq(r, 0.5); T.eq(g, 0.25); T.eq(b, 0)
    ns.mod.db.combo.plateTrack = 5 / 18
    ns.Combo.Repaint()

    -- The unit frames are not loaded here, so their combo colors are handed to Daylight UI's
    -- repaint directly.

    local get = DUI.Get
    DUI.Get = function(self, scope, key, ...)
        if scope == "UnitFrames" and key == "combo" then return { colorMode = "color", color = { 0, 1, 0 } } end
        return get(self, scope, key, ...)
    end
    stub.nameplates.Combo.Paint(row())
    DUI.Get = get
    local c = pip.color
    r, g, b = t.glowInk.quads[1]:GetVertexColor()
    T.eq(r, c[1]); T.eq(g, c[2]); T.eq(b, c[3])
    T.truthy(c[2] > c[1], "fixture: Daylight UI painted the new color")
    DUI:Set("Nameplates", "comboHeight", 14)
    stub.RunTimers()
    T.eq(row().pipH, 14, "fixture: Daylight UI's new height")
    local pt, to = pip.bar:GetPoint(1)
    T.eq(pt, "BOTTOMLEFT"); T.eq(to, pip, "still dressed after Daylight UI's layout")
    noErrors()
end)

T.test("combo plate: a class with no combo points says why", function()
    local _, ns = load({ class = "MAGE" })
    T.isnil(row())
    plateOn(ns)
    T.eq(ns.Combo.PlateState(), "off")
    T.eq(ns.Combo.PlateWhy(), "Only rogues and druids have combo points.")
    noErrors()
end)

-- == Fix pass 1 (temp/reviews/p2-plate-combo-round1.md) ==

local function dressedOn(ns, label)
    T.eq(ns.Combo.PlateState(), "on", label)
    for i, pip in ipairs(row().pips) do
        local t = pieces(ns, pip)
        T.truthy(t and t.dressed, "pip " .. i .. " dressed: " .. label)
        local pt, to = pip.bar:GetPoint(1)
        T.eq(pt, "BOTTOMLEFT", "pip " .. i .. " track: " .. label); T.eq(to, pip)
        T.eq(pip.body.holder:GetAlpha(), 0)
    end
end

-- The ComboPaint calls f makes.
local function paints(ns, f)
    local n, paint = 0, ns.Render.ComboPaint
    ns.Render.ComboPaint = function(...) n = n + 1; return paint(...) end
    f()
    ns.Render.ComboPaint = paint
    return n
end

T.test("combo plate fix1 B1: on before the first target dresses the first target's row", function()
    local _, ns = load()
    plateOn(ns)
    T.isnil(row().pipW, "fixture: Daylight UI has not laid the row out yet")
    T.eq(ns.Combo.PlateState(), "off")
    targeted(3)
    dressedOn(ns, "first target")
    stub.comboPoints = 4
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
    stub.RunTimers()
    dressedOn(ns, "a point gained")
    noErrors()
end)

T.test("combo plate fix1 A2: one dress per pip on a target swap", function()
    local _, ns = load()
    targeted(2)
    plateOn(ns)
    W.show("nameplate2", W.mob("Defias Thug"))
    local n = paints(ns, function() W.target("nameplate2") end)
    T.eq(n, #row().pips, "one paint per pip")
    dressedOn(ns, "swapped")
    n = paints(ns, function() W.target("nameplate1") end)
    T.eq(n, #row().pips, "one paint per pip, back")
    noErrors()
end)

local function form(cat)
    stub.units.player.powerToken = cat and "ENERGY" or "MANA"
    stub.units.player.powerType = cat and 3 or 0
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    stub.RunTimers()
end

T.test("combo plate fix1 B2: a druid leaving and re-entering Cat Form keeps the look", function()
    local DUI, ns = load({ class = "DRUID" })
    DUI:Set("Nameplates", "comboSlant", true)
    stub.RunTimers()
    form(true)
    targeted(3)
    plateOn(ns)
    dressedOn(ns, "in Cat Form")
    form(false)
    T.isnil(row().plate, "fixture: no row outside Cat Form")
    T.eq(ns.Combo.PlateState(), "off")
    form(true)
    T.truthy(row().plate ~= nil, "fixture: the row is back")
    dressedOn(ns, "back in Cat Form")
    local main = row().pips[1].bar:GetStatusBarTexture():GetNumMaskTextures()
    stub.comboPoints = 4
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
    stub.RunTimers()
    dressedOn(ns, "a point gained")
    T.eq(row().pips[1].bar:GetStatusBarTexture():GetNumMaskTextures(), main, "no mask added by a tick")
    noErrors()
end)

T.test("combo plate fix1 B2: Daylight UI's height changed outside Cat Form is taken on return", function()
    local DUI, ns = load({ class = "DRUID" })
    form(true)
    targeted(3)
    plateOn(ns)
    ns.mod.db.combo.plateTrack = 5 / 18
    form(false)
    DUI:Set("Nameplates", "comboHeight", 14)
    stub.RunTimers()
    form(true)
    dressedOn(ns, "back at the new height")
    T.eq(row().pipH, 14)
    local pip = row().pips[2]
    local px = ns.Geometry.Px(pip, 1)
    local H = ns.Geometry.Snap(14 / px)
    local want = (1 + math.max(1, ns.Geometry.Snap((H - 2) * 5 / 18))) * px
    local _, _, _, _, y1 = pip.bar:GetPoint(2)
    T.truthy(math.abs(y1 - want) < 1e-6, "the track is laid out for the new height: " .. y1 .. " against " .. want)
    noErrors()
end)

T.test("combo plate fix1 B3: plates turned on later take the look, druid outside Cat Form", function()
    local _, ns = load({ class = "DRUID", plates = false })
    form(false)
    plateOn(ns)
    ns.Daylight.SetOwn("plates.enabled", true)
    stub.RunTimers()
    T.truthy(ns.IsOn("plates.enabled"), "fixture: the settings path turned plates on")
    local p = targeted(3)
    T.truthy(ns.Plates.Drawn(p), "fixture: PenUltimate UI draws the target")
    form(true)
    T.eq(row().plate, p)
    dressedOn(ns, "Cat Form after plates were turned on")
    noErrors()
end)

T.test("combo plate fix1 B4: nothing is called on a refused plate; the give-back runs once it answers", function()
    local DUI, ns = load()
    local p = targeted(3)
    local before = snapshot(ns, row())
    plateOn(ns)
    -- Daylight UI's own claim walk reads every plate's parents; only PenUltimate UI's calls are tested.
    local recheck = DUI.BarFx.RecheckClaims
    DUI.BarFx.RecheckClaims = function() end
    W.forbid(p)
    T.falsy(ns.Daylight.Plates.Usable(p), "fixture: Daylight UI's test refuses the plate")
    plateOn(ns, false)
    T.eq(ns.Combo.PlateState(), "off")
    noErrors()
    T.eq(row().plate, p, "Daylight UI's row not moved")
    T.eq(row().pips[1].body.holder:GetAlpha(), 0, "nothing touched yet")
    W.allow(p)
    DUI.BarFx.RecheckClaims = recheck
    ns.Combo.PlateApply()
    stub.RunTimers()
    T.eq(snapshot(ns, row()), before, "given back once the plate answers")
    noErrors()
end)

T.test("combo plate fix1 B5: a refused pip is not built on; it dresses once it answers", function()
    local _, ns = load()
    targeted(3)
    local pip = row().pips[2]
    W.forbid(pip.bar)
    plateOn(ns)
    T.eq(ns.Combo.PlateState(), "off")
    T.eq(next(ns.Combo.PlatePieces()), nil, "nothing made")
    noErrors()
    W.allow(pip.bar)
    plateOn(ns)
    dressedOn(ns, "after the pip answers")
    noErrors()
end)

T.test("combo plate fix1 B5: a build that fails part way stays tracked and hidden, and finishes later", function()
    local _, ns = load()
    targeted(3)
    local pip = row().pips[2]
    local make = pip.bar.CreateMaskTexture
    rawset(pip.bar, "CreateMaskTexture", function() error("refused", 0) end)
    plateOn(ns)
    stub.errors = {}
    T.eq(ns.Combo.PlateState(), "off")
    local t = pieces(ns, pip)
    T.truthy(t, "the part built is tracked")
    T.falsy(t.built)
    T.falsy(t.skin:IsShown(), "its housing is hidden")
    T.falsy(t.lit:IsShown())
    for i, other in ipairs(row().pips) do
        T.eq(other.body.holder:GetAlpha(), 1, "pip " .. i .. " given back")
    end
    rawset(pip.bar, "CreateMaskTexture", nil)
    T.truthy(pip.bar.CreateMaskTexture == make)
    plateOn(ns)
    dressedOn(ns, "built in full")
    T.truthy(pieces(ns, pip) == t and t.built, "the same pieces, finished")
    noErrors()
end)

T.test("combo plate fix1 B6: a failed give-back stays owed and finishes on the next try", function()
    local DUI, ns = load()
    DUI:Set("Nameplates", "comboSlant", true)
    stub.RunTimers()
    targeted(5)
    local before = snapshot(ns, row())
    plateOn(ns)
    local t = pieces(ns, row().pips[3])
    local hide = t.lit.Hide
    rawset(t.lit, "Hide", function() error("refused", 0) end)
    plateOn(ns, false)
    stub.errors = {}
    T.eq(ns.Combo.PlateState(), "off")
    rawset(t.lit, "Hide", nil)
    T.truthy(t.lit.Hide == hide)
    ns.Combo.PlateApply()
    stub.RunTimers()
    T.falsy(t.lit:IsShown())
    T.eq(snapshot(ns, row()), before, "Daylight UI's look back exactly")
    noErrors()
end)

T.test("combo plate fix1 B6: a relayout that raises releases the guard and stays owed", function()
    local _, ns = load()
    targeted(3)
    local before = snapshot(ns, row())
    plateOn(ns)
    local PC = ns.Daylight.PlateCombo
    local relayout = PC.Relayout
    PC.Relayout = function() error("raised", 0) end
    local get = _G.geterrorhandler
    _G.geterrorhandler = function() return function(e) error("the handler raised too: " .. tostring(e), 0) end end
    plateOn(ns, false)
    _G.geterrorhandler = get
    PC.Relayout = relayout
    stub.errors = {}
    ns.Combo.PlateApply()
    stub.RunTimers()
    T.eq(snapshot(ns, row()), before, "the give-back ran to its end")
    plateOn(ns)
    dressedOn(ns, "on again")
    noErrors()
end)

T.test("combo plate fix1 A1: a refused hook stands the look down", function()
    local _, ns = load()
    targeted(3)
    local me = ns.me
    local hook = me.Hook
    me.Hook = function(tbl, name, f)
        if name == "Place" then return false end
        return hook(tbl, name, f)
    end
    plateOn(ns)
    me.Hook = hook
    T.eq(ns.Combo.PlateState(), "off")
    T.eq(row().pips[1].body.holder:GetAlpha(), 1)
    T.eq(ns.Combo.PlateWhy(), "Daylight UI refused a hook PenUltimate UI needs for its nameplate combo points.")
    plateOn(ns)
    dressedOn(ns, "the hook taken on the next setting change")
    noErrors()
end)

T.test("combo plate fix1 C1: the Enemy nameplates page has the row's settings with the Target off, each name short enough to read", function()
    local _, ns = load()
    T.falsy(ns.IsOn("target.enabled"), "fixture: PenUltimate UI's Target is off, as shipped")
    local p = targeted(3)
    ns.Workspace.Open("plates")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    local found = {}
    for _, r in ipairs(win.page.rows) do
        for _, c in ipairs(r.controls or {}) do
            local l = type(c) == "table" and c.label and T.label(c)
            if l then found[l] = c end
        end
    end
    T.isnil(found["On the nameplate"], "no switch that only changes the look")
    for _, l in ipairs({ "Row width (%)", "Height", "Spacing", "Plate X (px)", "Plate Y (px)" }) do T.truthy(found[l], l) end
    local sw = found["Show combo points"]
    T.truthy(sw, "the switch is on the page's Combo points tab")
    T.eq(row().plate, p)
    sw.hit:GetScript("OnClick")(sw.hit)
    stub.RunTimers()
    T.falsy(row():IsShown(), "Daylight UI's own switch: the points are gone")
    ns.Workspace.Close()
    noErrors()
end)

-- == Fix pass 2 (temp/reviews/p2-plate-combo-round2.md) ==

-- The calls f made on a region the client refuses, and where.
local function locks(f)
    local before = stub.lockErrors
    stub.lockSites = {}
    f()
    local sites = {}
    for s in pairs(stub.lockSites) do sites[#sites + 1] = s end
    table.sort(sites)
    return stub.lockErrors - before, table.concat(sites, "; ")
end

T.test("combo plate fix2 B8: a refused empty part is never touched; the row dresses once it answers", function()
    local _, ns = load()
    targeted(3)
    local pip = row().pips[2]
    T.isnil(pip.body.shell, "fixture: the default opaque border has no shell")
    local back = DaylightUI.Style.BarBack(pip.bar)
    W.forbid(back)
    local n, at = locks(function() plateOn(ns) end)
    T.eq(n, 0, at)
    T.eq(ns.Combo.PlateState(), "off")
    W.allow(back)
    plateOn(ns)
    dressedOn(ns, "after the empty part answers")
    noErrors()
end)

T.test("combo plate fix2 B8: a refused full-row fill is never touched", function()
    local _, ns = load()
    targeted(3)
    local fill = row().pips[4].full:GetStatusBarTexture()
    W.forbid(fill)
    local n, at = locks(function() plateOn(ns) end)
    T.eq(n, 0, at)
    T.eq(ns.Combo.PlateState(), "off")
    W.allow(fill)
    plateOn(ns)
    dressedOn(ns, "after the fill answers")
    noErrors()
end)

-- Dressed, a region of the row refused, then the look off: nothing refused is called and the
-- give-back waits; once it answers Daylight UI's look comes back exactly.
local function refusedGiveBack(what, pick, full)
    T.test("combo plate fix2 B8: a refused " .. what .. " waits for the give-back", function()
        local DUI, ns = load()
        local undo = full and fullRow(DUI)
        targeted(3)
        local before = snapshot(ns, row())
        plateOn(ns)
        dressedOn(ns, "fixture")
        local r = pick(ns)
        W.forbid(r)
        local n, at = locks(function() plateOn(ns, false) end)
        T.eq(n, 0, at)
        T.eq(ns.Combo.PlateState(), "off")
        W.allow(r)
        ns.Combo.PlateApply()
        stub.RunTimers()
        T.eq(snapshot(ns, row()), before, "given back once it answers")
        if undo then undo() end
        noErrors()
    end)
end
refusedGiveBack("main fill under the full row", function() return row().pips[2].bar:GetStatusBarTexture() end, true)
refusedGiveBack("row", function() return row() end)
refusedGiveBack("lit frame of PenUltimate UI's", function(ns) return pieces(ns, row().pips[2]).lit end)
refusedGiveBack("empty part", function() return DaylightUI.Style.BarBack(row().pips[3].bar) end)

T.test("combo plate fix2 B9: the full-row callbacks call nothing refused, look on or given back", function()
    local DUI, ns = load()
    local undo = fullRow(DUI)
    targeted(5)
    plateOn(ns)
    dressedOn(ns, "fixture")
    local pip = row().pips[3]
    T.truthy(pip.full:IsShown(), "fixture: Daylight UI shows the full-row bar")
    W.forbid(pip.bar)
    local n, at = locks(function() W.target(nil) end)
    T.eq(n, 0, "look on, target cleared: " .. at)
    W.allow(pip.bar)
    stub.errors = {}
    targeted(5)
    dressedOn(ns, "a new target")
    W.forbid(pip.bar)
    n, at = locks(function() plateOn(ns, false) end)
    T.eq(n, 0, "look off: " .. at)
    n, at = locks(function() W.target(nil) end)
    T.eq(n, 0, "look off, target cleared: " .. at)
    W.allow(pip.bar)
    stub.errors = {}
    ns.Combo.PlateApply()
    stub.RunTimers()
    T.falsy(pieces(ns, pip).dressed)
    undo()
    noErrors()
end)

T.test("combo plate fix2 B9: a druid leaving Cat Form with a refused pip calls nothing refused", function()
    local DUI, ns = load({ class = "DRUID" })
    local undo = fullRow(DUI)
    form(true)
    targeted(5)
    plateOn(ns)
    dressedOn(ns, "fixture")
    local pip = row().pips[2]
    T.truthy(pip.full:IsShown(), "fixture: Daylight UI shows the full-row bar")
    W.forbid(pip.bar)
    plateOn(ns, false)
    local n, at = locks(function() form(false) end)
    T.eq(n, 0, at)
    W.allow(pip.bar)
    undo()
    stub.errors = {}
end)

-- Bytes PenUltimate UI's Place callback allocates per call, measured with the JIT off.
local function placeBytes(ns)
    local f = ns.Combo.PlateFollow
    local jitOn = jit and jit.status()
    if jit then jit.off() end
    for _ = 1, 200 do f("Place", true) end
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    for _ = 1, 5000 do f("Place", true) end
    local kib = collectgarbage("count") - before
    collectgarbage("restart")
    if jitOn then jit.on() end
    return kib * 1024 / 5000
end

T.test("combo plate fix2 C4: a same-target Place allocates nothing of PenUltimate UI's, look on or off", function()
    local _, ns = load()
    targeted(3)
    plateOn(ns)
    dressedOn(ns, "fixture")
    local on = placeBytes(ns)
    T.truthy(on < 1, "look on: " .. on .. " bytes a call")
    dressedOn(ns, "still dressed")
    plateOn(ns, false)
    local off = placeBytes(ns)
    T.truthy(off < 1, "look off: " .. off .. " bytes a call")
    T.eq(ns.Combo.PlateState(), "off")
    noErrors()
end)

-- == Plate readable (owner, 2026-12-18: "these are unreadable"; brief
-- temp/briefs/p2-plate-combo-readable.md) ==

local SCALES = { 0.64, 0.5333 }

-- A color's relative luminance and two colors' contrast ratio (WCAG 2).
local function luminance(r, g, b)
    local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end
local function contrast(a, b)
    local la, lb = luminance(a[1], a[2], a[3]), luminance(b[1], b[2], b[3])
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

T.test("plate readable: a lit pip is mostly pigment and an unlit one stays dark, at 0.64 and 0.5333", function()
    for _, scale in ipairs(SCALES) do
        local _, ns = load({ scale = scale })
        targeted(2)
        plateOn(ns)
        local r = row()
        T.eq(r.pipH, 5, "fixture: Daylight UI's default pip height")
        for i, pip in ipairs(r.pips) do
            local t = pieces(ns, pip)
            local px = ns.Geometry.Px(pip, 1)
            local H = r.pipH / px
            local _, _, _, _, y0 = pip.bar:GetPoint(1)
            local _, _, _, _, y1 = pip.bar:GetPoint(2)
            local track = (y1 - y0) / px
            local what = scale .. " pip " .. i .. ": "
            T.truthy(track >= 3 - 1e-6, what .. "the track is " .. track .. " px tall")
            T.truthy(track / H >= 0.5, what .. "the track fills " .. track / H .. " of the pip's height")
            local lo = pip.bar:GetMinMaxValues()
            if i <= 2 then
                T.truthy(pip.bar:GetValue() >= i, what .. "fixture: lit")
            else
                T.truthy(pip.bar:GetValue() <= lo, what .. "unlit: Daylight UI's fill is empty")
            end
            local hr, hg, hb = t.housing:GetVertexColor()
            local ratio = contrast({ hr, hg, hb }, pip.color)
            T.truthy(ratio >= 3, what .. "pigment against the housing " .. ratio .. ":1 (WCAG non-text)")
            T.isnil(t.label, what .. "no number")
        end
        noErrors()
    end
end)

-- D14: the shadow's spread and drop are drawn as set, past Daylight UI's gap around the row
-- onto the bar, the cast bar and the next pip when the player sets them so.
T.test("D14 plate shadow: spread and drop are drawn as set, at 0.64 and 0.5333", function()
    for _, scale in ipairs(SCALES) do
        for _, shadow in ipairs({ { 4, 4 }, { 0, 4 }, { 4, 0 }, { 3, 1 } }) do
            local _, ns = load({ scale = scale })
            targeted(2)
            ns.mod.db.combo.plateShadowSpread, ns.mod.db.combo.plateShadowDrop = shadow[1], shadow[2]
            plateOn(ns)
            local what = scale .. " shadow " .. shadow[1] .. "/" .. shadow[2] .. ": "
            for i, pip in ipairs(row().pips) do
                local t = pieces(ns, pip)
                local px = ns.Geometry.Px(pip, 1)
                local _, _, _, x0, y0 = t.drop:GetPoint(1)
                local _, _, _, x1, y1 = t.drop:GetPoint(2)
                local s, d = shadow[1], shadow[2]
                T.truthy(math.abs(-x0 / px - s) < 1e-6 and math.abs(x1 / px - s) < 1e-6,
                    what .. "pip " .. i .. " spread " .. -x0 / px .. " px")
                T.truthy(math.abs(y0 / px - (s - d)) < 1e-6 and math.abs(-y1 / px - (s + d)) < 1e-6,
                    what .. "pip " .. i .. " drop " .. (-y1 / px - s) .. " px")
            end
        end
    end
    noErrors()
end)

T.test("plate readable: the plate's look and the Target's are set apart", function()
    local DUI, ns = load({ module = true })
    targeted(3)
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    ns.mod.db.combo.enabled = true
    ns.Combo.Apply()
    stub.RunTimers()
    plateOn(ns)
    T.eq(ns.Combo.State(), "on", "fixture: the Target's row is dressed")
    T.eq(ns.Combo.PlateState(), "on", "fixture: the plate's row is dressed")
    local ufRow = DUI:GetModule("UnitFrames").ns.combo
    local tPip, pPip = ufRow.pips[2], row().pips[2]
    local tt, pt = ns.Combo.Pieces()[tPip], pieces(ns, pPip)
    local function edge(t) local a, b, c = (t.edgeInk and t.edgeInk.quads[1] or t.edge.top):GetVertexColor(); return a .. "/" .. b .. "/" .. c end
    local function track(pip)
        local _, _, _, _, y0 = pip.bar:GetPoint(1)
        local _, _, _, _, y1 = pip.bar:GetPoint(2)
        return (y1 - y0) / ns.Geometry.Px(pip, 1)
    end

    -- The Target's fill takes its own default height.

    local S = ns.Style.COMBO
    local H = ns.Geometry.Snap(tPip:GetHeight() / ns.Geometry.Px(tPip, 1))
    local E = ns.Render.ComboInsets(1e9, H, S.edgeSize, 0)
    local want = math.max(1, ns.Geometry.Snap((H - 2 * E) * S.track))
    T.truthy(math.abs(track(tPip) - want) < 1e-6, "the Target's fill is its own default: " .. track(tPip) .. " px")
    local tEdge, tTrack = edge(tt), track(tPip)

    ns.mod.db.combo.plateEdgeColor = { 0.5, 0.25, 0 }
    ns.mod.db.combo.plateTrack = 0.5
    ns.Combo.Repaint()
    stub.RunTimers()
    T.eq(edge(pt), "0.5/0.25/0", "a plate setting changes the plate's row")
    T.eq(edge(tt), tEdge, "and not the Target's")
    T.truthy(math.abs(track(tPip) - tTrack) < 1e-9)

    local pEdge, pTrack = edge(pt), track(pPip)
    ns.mod.db.combo.edgeColor = { 0, 0.5, 1 }
    ns.mod.db.combo.track = 0.6
    ns.Combo.Repaint()
    stub.RunTimers()
    T.eq(edge(tt), "0/0.5/1", "a Target setting changes the Target's row")
    T.eq(edge(pt), pEdge, "and not the plate's")
    T.truthy(math.abs(track(pPip) - pTrack) < 1e-9)
    noErrors()
end)

T.test("plate readable: Plate X and Y move the row by plain values", function()
    local _, ns = load({ plates = true })
    local p = targeted(2)
    local was = placed(ns, p)
    ns.mod.db.combo.plateX, ns.mod.db.combo.plateY = 4, -3
    ns.Combo.Repaint()
    stub.RunTimers()
    local now, px = placed(ns, p), ns.Geometry.Px(row().pips[1], 1)
    T.truthy(math.abs(now.from - was.from - 4 * px) < 1e-6, "4 px right")
    T.truthy(math.abs(now.y - was.y - 3 * px) < 1e-6, "3 px down")
    T.eq(W.measureErrors, 0)
    noErrors()
end)
