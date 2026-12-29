local stub = require("stub")
local Face = require("rail_face")

-- The Player's name tag (Construct.TAG) and its body (docs/tasks/p1-player-rail.yaml): the
-- unit-free construction, the rail on the V2 Player with its defaults, flip, secret
-- level and name, truncation, every layer's controls, the amount opposite, the mover's room and
-- the click area.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "DRUID", isPlayer = true, health = 2624, maxHealth = 3200,
        pct = 82, mana = 500, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST",
        level = o.level or 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function near3(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
    return true
end

-- The tag's px over the body's top line and out past its end, its height h px.
local function tagAt(ns, h)
    local TAG = ns.Construct.TAG
    return math.floor(TAG.lift * h + 0.5), math.floor(TAG.out * h + 0.5)
end

local function point(region, i)
    local p, rel, rp, x, y = region:GetPoint(i or 1)
    return { p = p, rel = rel, rp = rp, x = x, y = y }
end

-- The rail as Study 030 G draws it, k reference px a px.
local function desc(o)
    local IR = {
        level = { x = 8, base = 6 }, divider = { x = 31, top = 5, bottom = 16, size = 1 },
        name = { x = 39, base = 5.5, pad = 8 },
    }
    local d = { k = 1, height = 21, cut = 6, flip = false, level = IR.level, divider = IR.divider, name = IR.name,
        nameW = 40, maxW = 178 }
    for key, v in pairs(o or {}) do d[key] = v end
    return d
end

-- == The construction ==

T.test("rail: the construction places level, divider and name as Study 030 G, unflipped and flipped", function()
    local _, ns = load()
    local C = ns.Construct
    local g = C.IdentityRail(desc())
    T.eq(g.w, 39 + 40 + 8 + 6, "width: the name + 39 + 8, plus the 6 px bevel")
    T.eq(g.h, 21)
    T.eq(g.side, "right", "unflipped: the bevel cuts the right end")
    T.eq(g.level.x .. " " .. g.level.align, "8 LEFT")
    T.near(g.level.base, 15, 1e-9, "the level's baseline 6 over the bottom")
    T.eq(g.divider.x .. "," .. g.divider.y .. "," .. g.divider.w .. "," .. g.divider.h, "31,5,1,11", "x 31 from -16 to -5")
    T.eq(g.name.l .. " " .. g.name.align, "39 LEFT")
    T.near(g.name.base, 15.5, 1e-9, "the name's baseline 5.5 over the bottom")
    local f = C.IdentityRail(desc({ flip = true }))
    T.eq(f.w, g.w, "the same width")
    T.eq(f.side, "left", "flipped: the bevel cuts the left end")
    T.eq(f.level.x .. " " .. f.level.align, (g.w - 8) .. " RIGHT", "the level mirrors and anchors at its right")
    T.eq(f.divider.x, g.w - 31 - 1, "the divider mirrors")
    T.eq(f.name.r .. " " .. f.name.align, (g.w - 39) .. " RIGHT", "the name ends 39 from the square end")
    T.eq(f.name.r - f.name.l, g.name.r - g.name.l, "the same box")
end)

T.test("rail: a name that cannot be measured takes the widest box; a long one truncates in it", function()
    local _, ns = load()
    local C = ns.Construct
    local d = desc()
    d.nameW = nil
    local g = C.IdentityRail(d)
    T.eq(g.w, 39 + 178 + 8 + 6, "no measure: the widest box")
    T.eq(g.name.r - g.name.l, 178)
    g = C.IdentityRail(desc({ nameW = 300 }))
    T.eq(g.name.r - g.name.l, 178, "a longer name: the box at its widest")
    T.eq(g.w, 39 + 178 + 8 + 6)
    g = C.IdentityRail(desc({ nameW = 40, maxW = 0 }))
    T.eq(g.name.r - g.name.l, 0, "no room: an empty box")
    g = C.IdentityRail(desc({ k = 1.2, nameW = 48 }))
    T.eq(g.h, 25, "21 reference px at 1.2")
    T.eq(g.w, 47 + 48 + 10 + 7, "each part in whole px at the scale")
    g = C.IdentityRail(desc({ trail = 22 }))
    T.eq(g.trail.l .. "," .. g.trail.r, "79,101", "a trailing cap after the name's box")
    T.eq(g.w, 39 + 40 + 22 + 8 + 6)
    g = C.IdentityRail(desc({ divider = { x = 31, top = 5, bottom = 16, size = 0 } }))
    T.eq(g.divider, nil, "size 0: no divider")
end)

T.test("rail: Render builds and paints a rail on a plain frame with no Player", function()
    local _, ns = load()
    local R, C, St = ns.Render, ns.Construct, ns.Style
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(200, 40)
    local rail = R.IdentityRail(host, { id = "test:rail" })
    T.falsy(rail.frame:IsMouseEnabled(), "the rail takes no mouse")
    rail.level:SetText("60")
    rail.name:SetText("Pinno")
    local w = R.TextWidth(rail.measure, St.TYPE.body.font, 15, "", "Pinno")
    T.truthy(type(w) == "number" and w > 0, "a plain name measures")
    T.eq(R.TextWidth(rail.measure, St.TYPE.body.font, 15, "", stub.Secret("Pinno")), nil, "a secret one does not")
    local v = St.IdentityRailValues({}, "", "DRUID")
    local g = C.IdentityRail(desc({ nameW = w }))
    local text = { on = true, font = St.TYPE.body.font, px = 15, outline = "", alpha = 1, ink = St.IDENTITY_RAIL.ink }
    R.IdentityRailPaint(rail, { g = g, scale = 1, housing = v.housing, divider = v.divider, level = text, name = text })
    T.truthy(rail.frame:IsShown())
    local h = rail.housing
    T.eq(h.last.cut, St.IDENTITY_RAIL.cut)
    T.eq(h.last.side, "right")
    T.eq(h.last.w .. "x" .. h.last.h, g.w .. "x21")
    T.truthy(rail.tag.well:IsShown(), "the paper")
    T.truthy(rail.tag.ink.on and rail.tag.ink.quads[1]:IsShown(), "the outline")
    T.truthy(rail.divider and rail.divider:IsShown(), "the divider")
    T.truthy(rail.level:IsShown() and rail.name:IsShown(), "both texts")
    R.IdentityRailAway(rail)
    T.falsy(rail.frame:IsShown(), "put away")
    T.eq(#stub.errors, 0)
end)

-- == The Player ==

T.test("rail: the V2 body at its size and bevel; the rail is on, flipped, at the right end", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local s = P.Settings()
    local V2, IR = ns.Style.COMIC, ns.Style.IDENTITY_RAIL
    T.near(s.w, V2.width / 1.2, 1e-9, "its width")
    T.near(s.h, V2.height / 1.2, 1e-9, "its height")
    T.eq(s["health.cut"], V2.cut, "its bevel")
    T.eq(s["rail.on"], true)
    T.eq(s["rail.flip"], true, "flipped by curated default")
    local rail = f.rail
    T.truthy(rail.frame:IsShown(), "drawn")
    local pt = point(rail.frame)
    T.eq(pt.p .. " " .. pt.rp, "BOTTOMRIGHT TOPLEFT", "its bottom right on the body's top")
    T.eq(pt.rel, f.frame)
    local lift, out = tagAt(ns, rail.face.h)
    T.near(pt.x, ns.Geometry.Px(f.frame, f.px.W + out - f.origin.x), 1e-6, "out past the body's right end")
    T.near(pt.y, ns.Geometry.Px(f.frame, lift + f.origin.y), 1e-6, "lifted over its top line")
    local h = rail.housing.last
    local k = f.px.k / 1.2
    T.eq(h.side, "left", "the bevel on the left when flipped")
    T.near(Face.cut(rail), IR.cut, 1e-9, "its bevel")
    T.near(h.scale, k, 1e-9)
    T.eq(rail.face.h, math.floor(IR.height * k + 0.5), "its height")
    T.eq(h.h, rail.face.h, "the whole of it")
    local tag = rail.tag
    T.truthy(near3({ tag.well:GetVertexColor() }, IR.well.color), "the paper")
    T.truthy(near3({ tag.box:GetVertexColor() }, IR.box.color), "the level's box in gold")
    T.truthy(tag.box:IsShown() and tag.well:IsShown(), "both drawn")
    T.truthy(near3({ tag.ink.quads[1]:GetVertexColor() }, IR.border.color), "the outline in ink")
    T.eq(f.railBox.border.size, IR.border.size, "its thickness")
    T.near(h.glow.alpha, IR.glow.alpha, 1e-9, "no glow")
    T.eq(f.railBox.r, f.px.W + out, "it ends out past the frame's right edge")
    T.eq(stub.Text(rail.level), "60")
    T.eq(stub.Text(rail.name), "Pinno")
    T.eq(rail.name:GetJustifyH(), "RIGHT", "flipped glyphs keep their order, anchored right")
    for _, t in ipairs({ "level", "name" }) do
        T.near(select(2, rail[t]:GetFont()), ns.Geometry.Px(rail[t], IR[t].size * k), 1e-6, t .. ": its size")
    end
    T.eq(#stub.errors, 0)
end)

T.test("rail: at UI scale 0.5333 the rail maps through the effective scale once", function()
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.5333)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local f = ns.Player.Frame()
    local k, V2, IR = f.px.k / 1.2, ns.Style.COMIC, ns.Style.IDENTITY_RAIL
    T.eq(f.px.W .. "x" .. f.px.H, math.floor(V2.width * k + 0.5) .. "x" .. math.floor(V2.height * k + 0.5))
    local h = f.rail.housing.last
    T.eq(f.rail.face.h, math.floor(IR.height * k + 0.5), "its height")
    T.near(h.scale, k, 1e-9, "strokes and glow through the same scale")
    T.near(select(2, f.rail.name:GetFont()), ns.Geometry.Px(f.rail.name, IR.name.size * k), 1e-6)
    T.eq(f.railBox.r, f.px.W + select(2, tagAt(ns, f.rail.face.h)), "at the right end")
    T.eq(#stub.errors, 0)
end)

T.test("rail: unflipped it starts over the body's angle; the flip is its own setting", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("rail.flip", false))
    local k = f.px.k / 1.2
    local pt = point(f.rail.frame)
    T.eq(pt.p, "BOTTOMLEFT")
    local _, out = tagAt(ns, f.rail.face.h)
    T.near(pt.x, ns.Geometry.Px(f.frame, math.floor(ns.Style.COMIC.cut * k + 0.5) - out - f.origin.x), 1e-6,
        "from the angle's top, out past it")
    T.eq(f.rail.housing.last.side, "right", "the bevel on the right")
    T.eq(f.rail.name:GetJustifyH(), "LEFT")
    T.eq(P.Settings()["amount.align"], "LEFT", "the amount stays opposite the percent")
    T.truthy(P.Set("health.cut", 0))
    T.eq(f.rail.housing.last.side, "right", "the body's angle does not move the rail's bevel")
    T.eq(#stub.errors, 0)
end)

T.test("rail: no class icon and no room for one; the width is the name's and its fixed parts", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local k = f.px.k / 1.2
    local nb = f.rail.measure
    local w = ns.Render.TextWidth(nb, ns.Style.IDENTITY_RAIL.font, ns.Style.IDENTITY_RAIL.name.size * k, "", "Pinno")
    local geo = f.railBox.geo
    local function q(n) return math.floor(n * k + 0.5) end
    local IR = ns.Style.IDENTITY_RAIL
    T.eq(geo.w, q(IR.name.x) + math.ceil(w - 1e-9) + q(IR.name.pad) + q(IR.cut), "nothing beyond the name, the pad and the bevel")
    T.eq(geo.trail, nil, "no trailing slot on the Player")
end)

T.test("rail: the level keeps the secret level, ?? and the level color", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local IR = ns.Style.IDENTITY_RAIL
    T.truthy(near3({ f.rail.level:GetTextColor() }, IR.ink), "ink over the box")
    T.truthy(P.Set("levelColor", "custom"))
    T.truthy(P.Set("levelCustom", { 1, 0, 0 }))
    T.truthy(near3({ f.rail.tag.box:GetVertexColor() }, { 1, 0, 0 }), "the level color setting reaches the box")
    T.truthy(near3({ f.rail.level:GetTextColor() }, IR.ink), "the number still in ink")
    T.truthy(P.Set("rail.box.on", false))
    T.falsy(f.rail.tag.box:IsShown(), "no box")
    T.truthy(near3({ f.rail.level:GetTextColor() }, { 1, 0, 0 }), "with no box, the number takes the color")
    stub.units.player.level = stub.Secret(61)
    stub.FireEvent("PLAYER_LEVEL_UP", 61)
    ns.Player.Refresh()
    T.eq(stub.Plain(stub.Text(f.rail.level)), "61", "a secret level is written whole by the client")
    stub.units.player.level = 0
    ns.Player.Refresh()
    T.eq(stub.Text(f.rail.level), "??")
    T.eq(#stub.errors, 0)
end)

T.test("rail: a secret name goes whole to the text and the rail takes its widest width", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local k = f.px.k / 1.2
    local function q(n) return math.floor(n * k + 0.5) end
    stub.units.player.name = stub.Secret("Pinnochio")
    stub.FireEvent("UNIT_NAME_UPDATE", "player")
    local shown = f.rail.name.__text
    T.truthy(issecretvalue(shown), "the secret string itself")
    T.eq(stub.Plain(shown), "Pinnochio", "whole")
    local geo, IR = f.railBox.geo, ns.Style.IDENTITY_RAIL
    T.eq(geo.name.r - geo.name.l, math.floor(IR.name.max * k), "the widest box, from no secret")
    T.eq(geo.w, q(IR.name.x) + math.floor(IR.name.max * k) + q(IR.name.pad) + q(IR.cut))
    T.eq(#stub.errors, 0, "nothing compared, measured or joined")
end)

T.test("rail: a long name truncates inside the rail's maximum width, which is a setting", function()
    local LONG = ("Pinnochiothelongestnameofall"):rep(2)
    local _, ns = load({ unit = { name = LONG } })
    local P, f = ns.Player, ns.Player.Frame()
    local k = f.px.k / 1.2
    local geo = f.railBox.geo
    local IR = ns.Style.IDENTITY_RAIL
    local w = ns.Render.TextWidth(f.rail.measure, IR.font, IR.name.size * k, "", LONG)
    T.truthy(w > IR.name.max * k, "wider than the box")
    T.eq(geo.name.r - geo.name.l, math.floor(IR.name.max * k), "held to the widest box")
    local p1, p2 = point(f.rail.name, 1), point(f.rail.name, 2)
    T.eq(p1.p .. " " .. p2.p, "TOPLEFT TOPRIGHT", "the text spans the box, so the client truncates it")
    T.truthy(P.Set("rail.maxWidth", 60))
    geo = f.railBox.geo
    T.eq(geo.name.r - geo.name.l, math.floor(60 * k), "the setting sets the box")
    P.Reset("rail.maxWidth")
    T.eq(f.railBox.geo.name.r - f.railBox.geo.name.l, math.floor(IR.name.max * k), "reset")
end)

T.test("rail: the amount sits opposite the rail; the percent keeps its place; a wide amount leaves the name's box as set", function()
    local _, ns = load({ unit = { name = "Pinnochiothelongestnameofall" } })
    local P, f = ns.Player, ns.Player.Frame()
    local k = f.px.k
    local ab = f.boxes.amount
    T.eq(ab.align, "LEFT", "flipped: the amount at the start")
    T.eq(ab.x, math.floor(P.TEXT_V2.amount.inset * k / 1.2 + 0.5), "its inset in")
    local pb = f.boxes.percent
    T.eq(pb.align, "RIGHT")
    T.eq(pb.x, f.px.W - math.floor(P.TEXT_V2.percent.inset * k / 1.2 + 0.5), "the percent ends its inset from the end")
    T.truthy(f.railBox.l > ab.x, "the rail clear of the amount")

    -- A very wide amount: the rail keeps its box; the amount stays at the body's start and the
    -- two overlap (D14 U4).

    local w0 = f.railBox.r - f.railBox.l
    stub.units.player.maxHealth = 123456789
    stub.units.player.health = 123456789
    T.truthy(P.Set("amount.size", 30))
    T.eq(f.railBox.r - f.railBox.l, w0, "the rail's width as before")
    T.truthy(f.rail.frame:IsShown(), "drawn")
    T.truthy(f.boxes.amount.x + (f.boxes.amount.shift or 0) >= 0, "the amount on the body")
    T.eq(#stub.errors, 0)
end)

-- Option A (owner, 2026-12-13): the rail replaces the floating name, the class label and the
-- level text. They are not drawn while it is on, their stored values wait, and they return with
-- the rail off.
T.test("rail: the floating name, class label and level text are not drawn under the rail and return without it", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.eq(P.Settings().showName, true, "the name's own default is untouched")
    T.falsy(f.text.name:IsShown(), "the rail on: no floating name")
    for _, key in ipairs({ "showName", "showClassLabel", "showLevel" }) do T.truthy(P.Set(key, true)) end
    T.truthy(P.Set("name.size", 24))
    T.falsy(f.text.name:IsShown(), "a stored on: still not drawn")
    T.falsy(f.text.classLabel:IsShown(), "nor the class label")
    T.falsy(f.level:IsShown(), "nor the level text: the rail carries the level")
    T.eq(stub.Text(f.rail.level), "60", "the rail's level")
    local st = ns.Layout.Peek("player")
    for _, key in ipairs({ "showName", "showClassLabel", "showLevel" }) do
        T.eq(rawget(st, key), true, key .. ": the stored value kept")
    end
    T.eq(rawget(st, "name.size"), 24, "and the name's look")
    T.truthy(P.Set("rail.on", false))
    T.falsy(f.rail.frame:IsShown(), "rail off: nothing drawn")
    T.truthy(f.text.name:IsShown(), "the floating name back")
    T.truthy(f.text.classLabel:IsShown(), "the class label back")
    T.truthy(f.level:IsShown(), "the level text back")
    T.eq(P.Settings()["amount.align"], "LEFT", "and the amount stays opposite the percent")
    T.truthy(P.Set("rail.on", true))
    T.falsy(f.text.name:IsShown() or f.text.classLabel:IsShown() or f.level:IsShown(), "the rail again: none drawn")
    T.truthy(P.Set("rail.height", 0))
    T.truthy(f.text.name:IsShown(), "a rail with no height is off")
    P.Reset("rail.height")
    T.truthy(P.Set("architecture", "porcelain"))
    T.truthy(f.text.name:IsShown() and f.level:IsShown(), "Porcelain has no rail")
    T.eq(#stub.errors, 0)
end)

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

-- The control labelled label on the player page's tab, or nil.
local function control(ns, tab, label)
    ns.Workspace.Open("player")
    ns.Workspace.SelectTab(tab)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

T.test("rail: the controls of the texts the rail replaces are off with a reason while it is on and keep their values", function()
    local _, ns = load()
    local P, WP = ns.Player, ns.WorkspacePlayer
    T.truthy(P.Set("showClassLabel", true))
    local cases = { { 3, "Show name", "name" }, { 3, "Show class label", "classLabel" }, { 3, "Show level", "level" } }
    for _, c in ipairs(cases) do
        local ctl = control(ns, c[1], c[2])
        T.truthy(ctl, c[2])
        T.truthy(ctl.o.disabled(), c[2] .. ": off under the rail")
        T.eq(ctl.o.reason(), WP.RAIL[c[3]], c[2] .. ": its reason")
        T.truthy(ctl.o.reason():find("identity rail", 1, true), c[2] .. ": names the rail")
    end
    T.eq(control(ns, 3, "Show class label").o.get(), true, "the stored value still shows")
    T.falsy(control(ns, 3, "Name length").o.disabled(), "the name's length still cuts the rail's name")
    T.falsy(control(ns, 3, "Level color").o.disabled(), "the level color still colors the rail's level")

    -- The Fonts section follows the selected text: the name, class label and level are off, the
    -- amount is live.

    for _, t in ipairs({ "name", "classLabel", "level" }) do
        WP.SelectText(t)
        for _, label in ipairs({ "Font", "Size", "X", "Y", "Text opacity", "Shadow" }) do
            local ctl = control(ns, 4, label)
            T.truthy(ctl.o.disabled(), t .. " " .. label .. ": off under the rail")
            T.eq(ctl.o.reason(), WP.RAIL[t], t .. " " .. label .. ": its reason")
        end
    end
    WP.SelectText("amount")
    for _, label in ipairs({ "Font", "Size", "X", "Y", "Text opacity", "Shadow", "Alignment" }) do
        T.falsy(control(ns, 4, label).o.disabled(), "amount " .. label .. ": live")
    end

    -- The rail off: every one is live again, with its value.

    T.truthy(P.Set("rail.on", false))
    for _, c in ipairs(cases) do
        local ctl = control(ns, c[1], c[2])
        T.falsy(ctl.o.disabled(), c[2] .. ": live without the rail")
        T.eq(ctl.o.reason and ctl.o.reason() or nil, nil, c[2] .. ": no reason")
    end
    WP.SelectText("name")
    T.falsy(control(ns, 4, "Size").o.disabled(), "the name's size live")
    T.truthy(control(ns, 3, "Show class label").o.get(), "the class label's value as stored")
    ns.Workspace.Close()
    T.eq(#stub.errors, 0)
end)

T.test("rail: the mover's room covers the rail; the click area stays the health housing", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local g, frame = f.px, f.frame
    T.truthy(g.railH > 0)
    T.truthy(g.head >= -f.railBox.t, "the head room holds the rail")
    T.near(f.head:GetHeight(), ns.Geometry.Px(frame, g.head), 1e-6, "the mover's cap area")
    T.falsy(f.rail.frame:IsMouseEnabled(), "the rail takes no clicks")
    T.falsy(f.rail.layer:IsMouseEnabled())
    local hit = frame.__hitRect
    T.eq(hit[1] .. "," .. hit[2] .. "," .. hit[3], "0,0,0", "the button's hit rect is the housing")
    T.near(frame:GetHeight(), ns.Geometry.Px(frame, g.frameH), 1e-6, "the button keeps the body's height")
    T.truthy(ns.Player.Set("rail.height", 40))
    T.truthy(f.px.head >= -f.railBox.t and -f.railBox.t > math.floor(40 * g.k / 1.2 + 0.5), "a taller rail: more room")
end)

T.test("rail: every layer and text has color, opacity, size and on/off; off and 0 draw nothing", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local rail = f.rail
    for _, k in ipairs({ "rail.well.color", "rail.well.alpha", "rail.border.color", "rail.border.alpha",
        "rail.border.size", "rail.glow.color", "rail.glow.alpha", "rail.glow.size", "rail.divider.color",
        "rail.divider.alpha", "rail.divider.size", "rail.level.custom", "rail.level.alpha", "rail.level.size",
        "rail.name.custom", "rail.name.alpha", "rail.name.size", "rail.well.on", "rail.border.on", "rail.glow.on",
        "rail.divider.on", "rail.level.on", "rail.name.on", "rail.height" }) do
        T.truthy(P.SETTINGS[k] ~= nil, k .. " is a setting")
        T.truthy(P.DEFAULTS[k] ~= nil, k .. " has a curated default")
    end
    local tag = rail.tag
    T.truthy(P.Set("rail.well.on", false))
    T.falsy(tag.well:IsShown(), "well off")
    T.truthy(P.Set("rail.box.alpha", 0))
    T.falsy(tag.box:IsShown(), "box at 0")
    T.truthy(P.Set("rail.border.alpha", 0))
    T.falsy(tag.ink.on or tag.ink.quads[1]:IsShown(), "border at 0")
    T.truthy(P.Set("rail.glow.alpha", 1))
    T.truthy(rail.housing.last.glow.alpha > 0, "a glow turned up")
    T.truthy(P.Set("rail.glow.size", 0))
    T.eq(rail.housing.last.glow.alpha, 0, "glow size 0")
    T.truthy(P.Set("rail.divider.size", 1))
    T.truthy(rail.divider:IsShown(), "a divider with a size")
    T.truthy(P.Set("rail.divider.on", false))
    T.falsy(rail.divider:IsShown(), "divider off")
    P.Reset("rail.divider.on")
    T.truthy(rail.divider:IsShown())
    T.truthy(P.Set("rail.divider.size", 0))
    T.falsy(rail.divider:IsShown(), "divider size 0")
    T.truthy(P.Set("rail.level.on", false))
    T.falsy(rail.level:IsShown(), "level off")
    T.truthy(P.Set("rail.name.size", 0))
    T.falsy(rail.name:IsShown(), "name size 0")
    P.Reset("rail.name.size")
    T.truthy(P.Set("rail.name.alpha", 0))
    T.falsy(rail.name:IsShown(), "name opacity 0")
    P.Reset("rail.name.alpha")
    T.truthy(rail.name:IsShown())
    T.truthy(P.Set("rail.divider.color", { 1, 0, 0 }))
    T.truthy(P.Set("rail.divider.size", 1))
    T.truthy(near3({ rail.divider:GetVertexColor() }, { 1, 0, 0 }), "the divider's color")
    T.truthy(P.Set("rail.border.source", "custom"))
    T.truthy(P.Set("rail.border.color", { 0, 1, 0 }))
    P.Reset("rail.border.alpha")
    local edge = tag.ink.quads[1]
    T.truthy(edge:IsShown() and near3({ edge:GetVertexColor() }, { 0, 1, 0 }), "the border's own color")
    P.Reset("rail.border.color")
    P.Reset("rail.border.source")
    T.truthy(near3({ edge:GetVertexColor() }, ns.Style.IDENTITY_RAIL.border.color), "reset: ink")
    T.eq(#stub.errors, 0)
end)

T.test("rail: rail text is Solid or Gradient (D9) with no automatic ink", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local name = f.rail.name
    T.truthy(near3({ name:GetTextColor() }, ns.Style.IDENTITY_RAIL.ink), "Solid ink by default")
    T.falsy(ns.Render.TextGradientState(name).on)
    T.truthy(P.Set("rail.name.source", "custom"))
    T.truthy(P.Set("rail.name.custom", { 0.2, 0.4, 0.6 }))
    T.truthy(near3({ name:GetTextColor() }, { 0.2, 0.4, 0.6 }), "a picked Solid color")
    T.truthy(P.Set("rail.name.source", "class"))
    local gs = ns.Render.TextGradientState(name)
    T.truthy(gs.on, "Gradient")
    local from, to = P.TextPair(P.Settings(), "rail.name", f.values, "DRUID")
    T.truthy(near3({ gs.top:GetTextColor() }, from), "from the bar's pair start")
    T.truthy(near3({ name:GetTextColor() }, to), "to its end")
    T.truthy(P.Set("rail.name.from", { 1, 1, 0 }))
    T.truthy(near3({ ns.Render.TextGradientState(name).top:GetTextColor() }, { 1, 1, 0 }), "its own start")
    P.Reset("rail.name.source")
    T.falsy(ns.Render.TextGradientState(name).on, "reset: Solid again")
    T.truthy(near3({ name:GetTextColor() }, ns.Style.IDENTITY_RAIL.ink))
    T.eq(#stub.errors, 0)
end)

T.test("rail: Porcelain draws no rail; power keeps its place under the health", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local g = f.px
    local _, _, _, px, py = f.power:GetPoint(1)
    local _, _, _, rx = f.power:GetPoint(2)
    -- The row's power strip, right-aligned under the health; the rail moves none of it.

    T.truthy(g.row, "the row")
    local inset = math.floor(P.UNDER.inset * g.k / 1.2 + 0.5)
    T.eq(g.x2 .. " " .. g.PW, (g.W - g.PW - inset) .. " " .. math.floor(P.Settings().powerWidth * g.k + 0.5), "at the row's place")
    T.near(rx - px, ns.Geometry.Px(f.frame, g.PW), 1e-6, "the power strip at its row width")
    T.near(py, -ns.Geometry.Px(f.frame, g.y2 - f.origin.y), 1e-6, "under the health, as before")
    T.near(px, ns.Geometry.Px(f.frame, g.x2 - f.origin.x), 1e-6)
    T.truthy(P.Set("architecture", "porcelain"))
    T.falsy(f.rail.frame:IsShown(), "no rail on Porcelain")
    T.eq(f.px.railH, nil)
    T.eq(#stub.errors, 0)
end)

T.test("rail: a material power look with no inset piece on makes no inset masks", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local m = f.power.material
    T.truthy(m ~= nil, "the strip draws the material")
    T.eq(m.inset, nil, "no inset pieces, no masks")
    T.truthy(P.Set("power.innerGlow.on", true))
    T.truthy(m.inset and m.inset.rise and m.inset.box, "made when a piece first turns on")
    P.Reset("power.innerGlow.on")
    T.truthy(m.inset ~= nil, "kept for reuse")
    T.eq(#stub.errors, 0)
end)
