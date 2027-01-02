local stub = require("stub")
local W = require("threat_world")
require("former_look").Use()

-- The threat window on the meter's outlined body with Full Chromatic rows (Study 038 A; D10;
-- docs/tasks/p1-threat-window.yaml): one body code path with the meter, Overall on every layer,
-- the rows' behavior on the body, and the earlier look kept selectable.

local function hex(c) return ("%.4f,%.4f,%.4f"):format(c[1], c[2], c[3]) end

-- Whether view v shows any texture.
local function drawn(v)
    for _, t in pairs(v.jk) do if t:IsShown() then return true end end
    for _, t in pairs(v.tex) do if t:IsShown() then return true end end
    return false
end

-- PenUltimate UI's threat window up, free (no meter window in this world).
local function up(o)
    local ns, fx = W.fake(o)
    ns.Threat.Apply()
    local inst = ns.Threat.Instance()
    return ns, fx, inst, inst.p
end

-- The height of n rows on the body at local scale s, from the body's content top.
local function rowsHeight(ns, st, o, s, n)
    local g = ns.Panel.BodyFrame(st, s, ns.Threat.DEFAULTS)
    return g.contentTop + n * (o.rowHeight + o.rowGap) - o.rowGap + o.pad
end

T.test("threat body: the curated window is the meter's outlined body, drawn by the meter's own calls", function()
    local ns, _, inst, p = up()
    local st, s = inst.store, ns.Layout.Scale(p.frame)
    T.eq(st.windowStyle, "rail", "the outlined body, by the meter's stored name")
    T.isnil(rawget(st, "windowStyle"), "not stored until set")
    T.truthy(p.body and p.body:IsShown(), "the body draws")
    local h = p.body.housing.last
    T.eq(h.w .. "x" .. h.h, p.w .. "x" .. p.h, "the body fills the window")
    T.eq(h.border.size, 1.25)
    T.eq(hex(h.border.color), hex(ns.Style.RailPigment("class", nil, select(2, UnitClass("player")))), "class pigment")
    T.eq(hex(h.well.color), hex(ns.Former.STORES.threat["body.color"]), "the #1a2022 well")
    T.eq(h.well.alpha, 0.8)
    T.eq(h.shadow.alpha .. "/" .. h.shadow.sigma .. "/" .. h.shadow.y, "0.65/" .. st["shadow.softness"] .. "/" .. ns.Style.WINDOW_RAIL.shadow.y, "the construction's shadow")
    T.falsy(drawn(p.back), "no 009 shell under it")
    T.falsy(drawn(p.art), "no 009 corners")
    local g = ns.Panel.BodyFrame(st, s, ns.Threat.DEFAULTS)
    T.eq(p.band.h, g.head, "the header band at the window's top")
    local _, _, _, _, ty = p.title:GetPoint(1)
    T.eq(ty, -ns.Geometry.Px(p.frame, g.head / 2), "the title centered in the band")
    local _, _, _, _, yy = p.yours:GetPoint(1)
    T.eq(yy, ty, "your percent on the same line")
    T.truthy(p.yours:GetParent() == p.ink and p.title:GetParent() == p.ink, "both texts above the body")
    local rule = p.ruleView.last[p.ruleView.jk.rule]
    T.eq(rule.y .. "/" .. rule.h, g.rule .. "/" .. g.ruleSize, "the rule under the band")

    -- One code path: the meter's window and this one both call Panel.DrawBody.
    local calls, draw = {}, ns.Panel.DrawBody
    ns.Panel.DrawBody = function(q, ...) calls[#calls + 1] = q; return draw(q, ...) end
    ns.Threat.Layout()
    ns.Panel.DrawBody = draw
    T.truthy(calls[1] == p, "the threat window draws through Panel.DrawBody")
    T.truthy(ns.Meter.BodyFrame == nil or ns.Meter.BODY == ns.Panel.BODY, "the meter's body constants are Panel's")
end)

T.test("threat body: Full Chromatic rows with the meter's well, fill, edge and text rules", function()
    local ns, _, inst, p = up()
    local st, s = inst.store, ns.Layout.Scale(p.frame)
    T.eq(st.rowStyle, "chromatic")
    T.eq(p.o.rowHeight .. "/" .. p.o.rowGap, ns.Layout.Px(16, s) .. "/" .. ns.Layout.Px(3, s))
    T.eq(p.o.textSize .. "/" .. p.o.valueSize, ns.Layout.Px(12, s) .. "/" .. ns.Layout.Px(12, s))
    T.eq(st.material, "Flat")
    local bar = p.rows[1].bar
    local r, g, b, a = bar.back:GetVertexColor()
    T.eq(hex({ r, g, b }), hex(ns.Style.METER_CHROMATIC.well), "the row well #101416")
    T.near(a, 0.9, 1e-9)
    local grad = bar:GetStatusBarTexture().__gradient
    local pair = ns.Style.MaterialPair("class", "WARRIOR")
    T.eq(hex({ grad[2].r, grad[2].g, grad[2].b }) .. ">" .. hex({ grad[3].r, grad[3].g, grad[3].b }),
        hex(pair[1]) .. ">" .. hex(pair[2]), "the class pair along the fill")
    T.near(grad[2].a, 0.85, 1e-9, "fill opacity .85")
    local _, _, _, nx = p.rows[1].name:GetPoint(1)
    T.eq(nx, ns.Geometry.Px(p.content, ns.Layout.Px(4, s)), "the name 4 px in")
    ns.Threat.Set("fill.alpha", 0.5)
    T.near(bar:GetStatusBarTexture().__gradient[2].a, 0.5, 1e-9, "fill opacity is the player's")
    ns.Threat.Set("well.on", false)
    local _, _, _, wa = bar.back:GetVertexColor()
    T.eq(wa, 0, "the well off draws nothing")
    T.eq(rawget(st, "well.on"), false, "explicit false is kept")

    -- Standing colors stay a row mode on the gradient rows: flat, by standing.
    ns.Threat.Set("barColor", "level")
    local fr, fg, fb = bar:GetStatusBarTexture():GetVertexColor()
    T.eq(hex({ fr, fg, fb }), hex({ 1, 0, 0 }), "100%: Daylight UI's BAD, flat")
end)

-- The alpha view v draws its item key at, 0 while the item is hidden.
local function alphaDrawn(v, key)
    local t = v.jk[key]
    return t and t:IsShown() and t:GetAlpha() or 0
end

T.test("threat body: Overall scales every layer: body, rule, title, percent, rows, edge, text and marks", function()
    local ns, _, inst, p = up()
    for _, k in ipairs({ 0.5, 0 }) do
        ns.Threat.Set("overall", k)
        local h = p.body.housing.last
        T.near(h.well.alpha, 0.8 * k, 1e-9, k .. ": the well")
        T.near(h.border.alpha, k, 1e-9, k .. ": the perimeter")
        T.near(h.shadow.alpha, 0.65 * k, 1e-9, k .. ": the shadow")
        T.near(alphaDrawn(p.ruleView, "rule"), k, 1e-9, k .. ": the header rule")
        local _, _, _, ta = p.title:GetTextColor()
        T.near(ta, k, 1e-9, k .. ": the title")
        local _, _, _, ya = p.yours:GetTextColor()
        T.near(ya, k, 1e-9, k .. ": your percent")
        local bar = p.rows[1].bar
        local _, _, _, wa = bar.back:GetVertexColor()
        T.near(wa, 0.9 * k, 1e-9, k .. ": the row well")
        T.near(bar:GetStatusBarTexture().__gradient[2].a, 0.85 * k, 1e-9, k .. ": the fill")
        local _, _, _, ea = bar.edge.on:GetVertexColor()
        T.near(ea, k, 1e-9, k .. ": the row edge")
        for i = 1, 3 do
            local _, _, _, na = p.rows[i].name:GetTextColor()
            local _, _, _, va = p.rows[i].value:GetTextColor()
            T.near(na, k, 1e-9, k .. ": row " .. i .. " name")
            T.near(va, k, 1e-9, k .. ": row " .. i .. " value, yours in the accent too")
        end
        T.near(alphaDrawn(inst.pull, "pull"), k, 1e-9, k .. ": the pull line")
        T.near(alphaDrawn(inst.pull, "tank"), k, 1e-9, k .. ": the tank's mark")
    end
    T.eq(rawget(inst.store, "overall"), 0, "zero is kept")

    -- The row text's own opacity under Overall.
    ns.Threat.Set("overall", 0.5)
    ns.Threat.Set("rowText.alpha", 0.5)
    local _, _, _, na = p.rows[1].name:GetTextColor()
    T.near(na, 0.25, 1e-9, "row text at its opacity times Overall")
end)

T.test("threat body: Overall reaches the old look's rows too (the p1-meter gap)", function()
    local ns, _, _, p = up()
    ns.Threat.Set("windowStyle", "panel")
    ns.Threat.Set("rowStyle", "thin")
    ns.Threat.Set("overall", 0)
    local _, _, _, na = p.rows[1].name:GetTextColor()
    local _, _, _, ea = p.rows[1].bar.edge.on:GetVertexColor()
    local _, _, _, ta = p.title:GetTextColor()
    T.eq(na .. "/" .. ea .. "/" .. ta, "0/0/0", "row text, edge and title at Overall 0")
end)

T.test("threat body: five rows fit exactly on the body, the window shrinks from its top, the grip snaps", function()
    local ns, fx, inst, p = up({ list = W.SIX })
    local st, s = inst.store, ns.Layout.Scale(p.frame)
    T.eq(ns.Panel.RowsThatFit(p), 5)
    T.eq(p.h, rowsHeight(ns, st, p.o, s, 5), "five rows under the body's header, no spare room")
    T.eq(fx.collected, 5)
    fx.list = W.PLAIN
    ns.Threat.Draw()
    T.eq(p.h, rowsHeight(ns, st, p.o, s, 3), "three on the list: three rows tall")
    T.eq(p.body.housing.last.h, p.h, "the body follows the shrink")
    local g = ns.Panel.BodyFrame(st, s, ns.Threat.DEFAULTS)
    local _, _, _, _, ty = p.title:GetPoint(1)
    T.eq(ty, -ns.Geometry.Px(p.frame, g.head / 2), "the title stays on the band")
    T.truthy(p.titleX + p.title:GetWidth() / ns.Geometry.Px(p.frame, 1) <= p.w - p.o.pad - 2 - p.yoursW, "and ends before your percent")
    local pt, rel, rpt = p.frame:GetPoint(1)
    T.eq(pt .. "/" .. rpt, "TOPLEFT/TOPLEFT")
    T.truthy(rel == ns.Threat.Host(), "hung from the mover's frame")
    fx.list = {}
    ns.Threat.Draw()
    T.eq(p.h, rowsHeight(ns, st, p.o, s, 2), "never under two")

    -- The grip: the nearest whole count on the body's geometry.
    fx.list = W.SIX
    local host = ns.Threat.Host()
    local unit = ns.Geometry.Px(host, 1)
    local o = ns.Threat.SizesFor(st, 1)
    local pitch = o.rowHeight + o.rowGap
    inst.grip:GetScript("OnMouseDown")(inst.grip)
    host:SetSize(300 * unit, (rowsHeight(ns, st, o, 1, 7) + math.floor(pitch * 0.4)) * unit)
    inst.grip:GetScript("OnMouseUp")(inst.grip)
    T.eq(st.rows, 7, "a little past seven rows: seven")
    local _, minH, _, maxH = ns.Threat.GripBounds(st)
    T.eq(minH .. "/" .. maxH, rowsHeight(ns, st, o, 1, 2) .. "/" .. rowsHeight(ns, st, o, 1, 10))
    for _, sc in ipairs({ 0.5333, 0.8, 1.25 }) do
        local so = ns.Threat.SizesFor(st, sc)
        T.eq(ns.Panel.RowsThatFit({ o = so, h = so.h }), 7, "local scale " .. sc)
    end
end)

T.test("threat body: the old look stays selectable; switching puts the body away and back", function()
    local ns, _, inst, p = up()
    ns.Threat.Set("windowStyle", "panel")
    T.falsy(p.body:IsShown(), "the body put away")
    T.truthy(p.pure, "the 009 Pure Tonal panel")
    T.truthy(drawn(p.back) and drawn(p.art), "its shell and corners draw")
    T.eq(ns.Panel.Header(p), 24, "the curated 009 header")
    ns.Threat.Set("rowStyle", "thin")
    T.eq(p.o.rowHeight .. "/" .. inst.store.material, "22/Porcelain", "Thin Track with Porcelain, as before")
    ns.Threat.Set("windowStyle", nil)
    ns.Threat.Set("rowStyle", nil)
    T.truthy(p.body:IsShown(), "back on the body")
    T.falsy(drawn(p.back) or drawn(p.art), "the shell gone")
end)

T.test("threat body: a saved profile loses nothing: stored choices stay, untouched keys take the body", function()
    local ns = W.fake()
    ns.mod.db.instances = { threat = { schema = ns.Layout.SCHEMA, sizeRule = ns.Threat.SIZE_RULE, w = 212, rows = 4,
        rowStyle = "full", overall = 0, edge = 0, material = "Porcelain", barColor = "level", shown = true,
        ["well.on"] = false } }
    ns.Threat.Apply()
    local st, p = ns.Threat.Instance().store, ns.Threat.Panel()
    T.eq(st.w .. "/" .. st.rows, "212/4", "size kept")
    T.eq(rawget(st, "rowStyle"), "full", "a chosen row style stays")
    T.eq(rawget(st, "overall"), 0, "zero kept")
    T.eq(rawget(st, "edge"), 0)
    T.eq(rawget(st, "well.on"), false, "explicit false kept")
    T.eq(st.barColor, "level")
    T.isnil(rawget(st, "windowStyle"), "nothing written for the new look")
    T.truthy(p.body:IsShown(), "the untouched window style follows the curated body")
    T.eq(rawget(st, "dock"), "free", "a store sized before the dock stays free (Threat.DockRule)")
end)

T.test("threat body: Settings: the look's controls show or act only where they have an effect", function()
    local ns, _, inst = up()
    local st = inst.store
    local body = W.control(ns, 4, "Body opacity")
    T.truthy(body and W.live(body), "Body opacity live on the outlined window")
    ns.Controls.Set(body, 40)
    T.near(rawget(st, "body.alpha"), 0.4, 1e-9)
    T.near(inst.p.body.housing.last.well.alpha, 0.4, 1e-9, "the body draws it")
    local well = W.control(ns, 4, "Row background opacity")
    T.truthy(W.live(well), "the well on Full gradient rows")
    ns.Threat.Set("rowStyle", "thin")
    ns.Workspace.Refresh()
    well = W.control(ns, 4, "Row background opacity")
    T.falsy(W.live(well), "no well on Thin Track")
    T.truthy(type(well.o.reason()) == "string" and well.o.reason():find("Full gradient", 1, true), "its reason")
    T.truthy(W.live(W.control(ns, 4, "Row text opacity")), "row text opacity in every style")
    ns.Threat.Set("windowStyle", "panel")
    body = W.control(ns, 4, "Body opacity")
    T.falsy(body.frame:IsShown(), "no body on the panel")
    T.truthy(W.control(ns, 4, "Main corner thickness").frame:IsShown(), "the panel's corners")

    -- Resets: the curated value back, the key unstored.
    ns.Threat.Set("windowStyle", nil)
    body = W.control(ns, 4, "Body opacity")
    T.truthy(body.frame:IsShown(), "the body again")
    for _, label in ipairs({ "Main corner width", "Other corner thickness", "Background", "Accents" }) do
        T.falsy(W.control(ns, 4, label).frame:IsShown(), label .. ": the outlined window draws none of it")
    end
    T.falsy(W.live(W.control(ns, 4, "Custom border color")), "the custom color waits for Custom")
    body.o.reset.run()
    T.isnil(rawget(st, "body.alpha"), "reset follows the curated .8 again")
    local style = W.control(ns, 2, "Window style")
    ns.Controls.Set(style, "panel")
    T.eq(rawget(st, "windowStyle"), "panel")
    style.o.reset.run()
    T.isnil(rawget(st, "windowStyle"))
    ns.Workspace.Close()
end)

T.test("threat body: the Settings Preview draws the window's body and rows", function()
    local ns = up()
    ns.Workspace.Open("threat")
    local sp = ns.WorkspaceThreat.Specimen()
    T.truthy(sp.body and sp.body:IsShown(), "the preview on the outlined body")
    T.eq(sp.o.rowStyle, "chromatic")
    T.truthy(sp.marks.jk.pull:IsShown(), "pull line drawn")
    ns.Threat.Set("windowStyle", "panel")
    ns.Workspace.Refresh()
    T.falsy(sp.body:IsShown(), "the panel by choice")
    ns.Workspace.Close()
    T.truthy(stub ~= nil)
end)
