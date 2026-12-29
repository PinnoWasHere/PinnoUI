local stub = require("stub")
local W = require("party_world")

local function near(a, b, label)
    T.truthy(math.abs(a - b) < 0.0001, (label or "") .. " expected " .. b .. ", got " .. a)
end

local function rgb(a, b)
    for i = 1, 3 do near(a[i], b[i]) end
end

local function textInk(ns, fs)
    local r, g, b = fs:GetTextColor()
    return ns.Style.ToHex({ stub.Plain(r), stub.Plain(g), stub.Plain(b) })
end

-- The percent wears an outline, so a Solid one keeps its ink on every class at every health.

T.test("party S1: without a color curve the percent keeps its ink, readable or not", function()
    local _, ns = W.Load()
    T.eq(ns.Party.Settings()["percent.source"], "custom", "a Solid percent")
    local solid = ns.Style.ToHex(ns.Style.PARTY.percent.ink)
    local fs = ns.Party.Tile(1).Frame().text.percent
    local member = W.Member("Quickblade", "ROGUE", 96)
    stub.units.party1 = member
    -- The pin otherwise marks every percent secret, even outside combat.
    local read = UnitHealthPercent
    _G.UnitHealthPercent = function(u, ...)
        if u == "party1" then return member.pct end
        return read(u, ...)
    end
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    _G.UnitHealthPercent = read
    T.eq(textInk(ns, fs), solid, "plain 96% without a curve")
    member.pct, member.health = stub.Secret(96), stub.Secret(960)
    stub.FireEvent("UNIT_HEALTH", "party1")
    T.eq(textInk(ns, fs), solid, "unreadable health without a curve")
    T.eq(stub.Text(fs), "96%")
    W.Clean()
end)

T.test("party S1: the percent keeps its ink on the bright classes at every health, with a client curve too", function()
    local _, ns = W.Load()
    local P = ns.Party
    T.eq(P.Settings()["percent.source"], "custom", "a Solid percent")
    local solid = ns.Style.ToHex(ns.Style.PARTY.percent.ink)
    local fs = P.Tile(1).Frame().text.percent
    -- The pin only models ScaleTo100. Evaluate the step curve on the game side and
    -- return secret channels, just as the client can even for a readable unit token.
    local cu, types, read = C_CurveUtil, Enum.LuaCurveType, UnitHealthPercent
    stub.onReset[#stub.onReset + 1] = function()
        _G.C_CurveUtil, Enum.LuaCurveType, _G.UnitHealthPercent = cu, types, read
    end
    Enum.LuaCurveType = { Linear = 0, Step = 1 }
    _G.C_CurveUtil = { CreateColorCurve = function()
        local c = { points = {} }
        function c:SetType(kind) self.kind = kind end
        function c:AddPoint(x, col) self.points[#self.points + 1] = { x, col } end
        return c
    end }
    _G.UnitHealthPercent = function(u, predicted, curve)
        local pct = read(u, predicted, curve)
        if type(curve) ~= "table" or not curve.points then return pct end
        if curve.kind ~= Enum.LuaCurveType.Step then return nil end
        local col
        for _, point in ipairs(curve.points) do
            if stub.Plain(pct) / 100 >= point[1] then col = point[2] end
        end
        return { GetRGB = function() return stub.Secret(col.r), stub.Secret(col.g), stub.Secret(col.b) end }
    end
    local function ink() return textInk(ns, fs) end
    local member = W.Member("Quickblade", "ROGUE", 96)
    stub.units.party1 = member
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(ink(), solid, "Quickblade at 96%")
    -- A client that returns an opaque scalar instead of a color can't supply RGB.
    local evaluate = UnitHealthPercent
    _G.UnitHealthPercent = read
    stub.FireEvent("UNIT_HEALTH", "party1")
    _G.UnitHealthPercent = evaluate
    T.eq(ink(), solid, "no color comes back")
    P.Set("percent.alpha", 0.45)
    stub.EnterCombat()
    for _, class in ipairs({ "ROGUE", "MAGE", "PRIEST" }) do
        member.class = class
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        for _, pct in ipairs({ 85, 85.1, 86, 100, 31 }) do
            member.pct, member.health = stub.Secret(pct), stub.Secret(pct * 10)
            stub.FireEvent("UNIT_HEALTH", "party1")
            T.eq(ink(), solid, class .. " at " .. pct)
            T.near(stub.Plain(fs:GetAlpha()), 0.45)
        end
    end
    member.pct, member.class = stub.Secret(96), "SHAMAN"
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(ink(), solid, "another class")
    member.class, member.classHidden = "ROGUE", true
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(ink(), solid, "unreadable class")
    stub.LeaveCombat()
    member.classHidden = false
    P.Set("percent.color", ns.Style.Hex("214365"))
    T.eq(ink(), "#214365", "an explicit ink wins")
    P.Set("percent.color", nil)
    T.eq(ink(), solid, "reset restores it")
    P.Set("fill.source", "custom")
    T.eq(ink(), solid, "over a custom gradient")
    W.Clean()
end)

T.test("party S1: the comic tile at reference scale has an ink rim on two slanted ends, and its stripes and underline as options", function()
    local _, ns = W.Load()
    local P, PA, INK = ns.Party, ns.Style.PARTY, ns.Style.COMIC.ink
    local f = P.Tile(1).Frame()
    local g, mat, m = f.px, f.material, f.health.material
    local colors = ns.Style.M028.classes.SHAMAN
    T.eq(g.W, PA.body.w)
    T.eq(g.H, PA.body.h)
    T.eq(g.y2, PA.body.h + PA.strip.gap)
    T.eq(g.P, PA.strip.h)
    T.eq(mat.cut, PA.body.bevel)
    T.eq(mat.tail.cut, PA.body.bevel, "both ends slant")
    T.eq(mat.side, "right")
    T.eq(mat.fillFrom, "left")
    T.falsy(f.health:GetReverseFill())
    rgb(mat.from, colors[1])
    rgb(mat.to, colors[1])
    rgb(mat.border.color, INK)
    near(mat.border.size, PA.rim.size)
    near(mat.bloom.alpha, 0)
    near(mat.shadow.alpha, 0)
    rgb(mat.well, PA.well)
    T.truthy(m.mirror)
    T.falsy(m.accents.hatch and m.accents.hatch:IsShown(), "no stripes as shipped")
    for _, item in ipairs(f.list) do T.falsy(item.tint.a == "unitUnderline" and item.alpha > 0, "no underline as shipped") end
    T.truthy(P.Set("fill.grain", 0.065))
    T.truthy(P.Set("underline.alpha", 0.78))
    f = P.Tile(1).Frame()
    T.truthy(m.accents.hatch:IsShown())
    T.eq(m.accents.hatch:GetTexture(), ns.Media.SHAPES.hatch)
    T.eq(select(2, m.accents.frame:GetPoint(1)), m.fill, "clip follows the fill, texture has a fixed pitch")
    T.truthy(m.accents.frame:DoesClipChildren())
    T.falsy(m.grain:IsShown())
    local n, area = 0, 0
    for _, item in ipairs(f.list) do
        if item.tint.a == "unitUnderline" then
            n, area = n + 1, area + item.alpha * item.w * item.h
            T.truthy(item.x >= PA.body.bevel and item.x + item.w <= PA.body.w - PA.body.bevel)
            T.truthy(item.y >= PA.body.h - 3 and item.y + item.h <= PA.body.h - 1)
        end
    end
    T.truthy(n > 0)
    near(area, (PA.body.w - 2 * PA.body.bevel) * 1.25 * 0.78, "fractional coverage")
    T.truthy(f.power:GetReverseFill())
    rgb(f.powerMat.border.color, INK)
    near(f.powerMat.border.size, PA.strip.rim)
    near(f.powerMat.border.alpha, PA.strip.rimAlpha)
    W.Clean()
end)

T.test("party S1: the underline tracks a changed angle and stays inside a square rim", function()
    local _, ns = W.Load()
    local P = ns.Party
    local f = P.Tile(1).Frame()
    P.Set("rim.size", 4)
    P.Set("underline.alpha", 0.78)
    for _, cut in ipairs({ 3, 0, 6 }) do
        P.Set("bevel", cut)
        local left, right = f.px.W, 0
        for _, item in ipairs(f.list) do
            if item.tint.a == "unitUnderline" then
                left, right = math.min(left, item.x), math.max(right, item.x + item.w)
            end
        end
        T.eq(left, math.max(2, cut))
        T.eq(right, f.px.W - left)
    end
    W.Clean()
end)

T.test("party S1: the name tag stands on the left end with the level in its box, the percent alone inside the right end", function()
    local _, ns = W.Load()
    local f = ns.Party.Tile(1).Frame()
    local box, PA, TAG = f.railBox, ns.Style.PARTY, ns.Construct.TAG
    local RL = PA.rail
    local lift, out = math.floor(TAG.lift * RL.h + 0.5), math.floor(TAG.out * RL.h + 0.5)
    T.eq(box.l, -out)
    T.eq(box.t, -RL.h - lift)
    T.eq(box.b, -lift)
    T.truthy(box.r - box.l >= RL.minW and box.r <= PA.body.w - PA.body.bevel)
    T.eq(box.geo.cut, RL.cut)
    T.eq(box.geo.level.x, RL.level.x)
    T.eq(box.geo.name.l, RL.name.x)
    T.eq(box.geo.box, RL.divider.x, "the level's box")
    rgb(box.border.color, ns.Style.COMIC.ink)
    near(box.border.size, RL.rim)
    T.truthy(f.rail.frame:GetFrameLevel() > f.health.material.view.layer:GetFrameLevel(), "the tag lies on the body's top border")
    T.eq(stub.Text(f.rail.level), "60")
    T.truthy(f.rail.name:IsShown())
    T.falsy(f.rail.divider and f.rail.divider:IsShown(), "no line, the box parts the two")
    T.falsy(f.level:IsShown())
    T.falsy(f.text.name:IsShown())
    T.falsy(f.text.classLabel:IsShown())
    T.falsy(f.text.amount:IsShown())
    T.falsy(f.text.powerText:IsShown())
    T.eq(f.boxes.percent.align, "RIGHT")
    near(f.boxes.percent.x, PA.body.w - PA.body.bevel - PA.percent.x)
    near(f.boxes.percent.px, PA.percent.size)
    near(f.boxes.percent.top + ns.Style.UNIT.ascent * PA.percent.size, PA.body.h * PA.percent.base)
    T.truthy(ns.Party.Set("rail.level.on", false))
    T.falsy(f.rail.level:IsShown())
    T.falsy(f.rail.divider and f.rail.divider:IsShown())
    T.eq(f.railBox.geo.name.l, RL.level.x)
    T.truthy(ns.Party.Set("percent.on", false))
    T.falsy(f.text.percent:IsShown())
    W.Clean()
end)

T.test("party S1: a member's button runs from its tag's top to its power strip's foot, so the spacing is the gap drawn", function()
    local _, ns = W.Load()
    local P = ns.Party
    local h, f = P.Header(), P.Tile(1).Frame()
    local function check(spacing)
        local g = f.px
        local _, ht = ns.Geometry.SizePx(h:GetAttribute("child1"))
        near(ht, g.y2 + g.P - f.railBox.t, "the button's height")
        near(select(5, f.frame:GetPoint(1)) / ns.Geometry.Px(f.frame, 1), f.railBox.t, "the body under the tag")
        near(h:GetAttribute("yOffset") / ns.Geometry.Px(h, 1), -spacing)
    end
    check(ns.Style.PARTY.spacing)
    for key, value in pairs({ height = 44, railHeight = 21, stripHeight = 8, stripGap = 5, spacing = 19 }) do
        T.truthy(P.Set(key, value))
    end
    check(19)
    W.Clean()
end)

T.test("party S1: size and spacing are stable in combat and survive button reuse", function()
    local _, ns = W.Load()
    local P, PA = ns.Party, ns.Style.PARTY
    local h, f = P.Header(), P.Tile(1).Frame()
    local b = h:GetAttribute("child1")
    local w, ht = ns.Geometry.SizePx(b)
    near(w, PA.body.w)
    near(h:GetAttribute("yOffset") / ns.Geometry.Px(h, 1), -PA.spacing)
    stub.EnterCombat()
    for key, value in pairs({ width = 310, height = 44, railHeight = 21, bevel = 9, stripHeight = 8,
            stripGap = 5, spacing = 19 }) do T.truthy(P.Set(key, value)) end
    stub.FireEvent("UNIT_DISPLAYPOWER", "party1")
    W.Assign(b, "party2")
    T.eq(f.px.W, PA.body.w)
    T.eq(f.material.cut, PA.body.bevel)
    local _, still = ns.Geometry.SizePx(b)
    near(still, ht, "the button waits for the fight's end")
    stub.LeaveCombat()
    w = ns.Geometry.SizePx(b)
    near(w, 310)
    near(h:GetAttribute("yOffset") / ns.Geometry.Px(h, 1), -19)
    T.eq(f.px.H, 44)
    T.eq(f.px.P, 8)
    T.eq(f.px.y2, 49)
    T.eq(f.material.cut, 9)
    T.eq(f.railBox.t, -21 - math.floor(ns.Construct.TAG.lift * 21 + 0.5))
    T.eq(P.Tile(2).Frame().px.W, 310)
    W.Clean()
end)

T.test("party S1: the class edges are independent of a custom fill, and the rail and strip can be recolored separately", function()
    local _, ns = W.Load()
    local P = ns.Party
    local f = P.Tile(1).Frame()
    local red, green = { 1, 0, 0 }, { 0, 1, 0 }
    P.Set("fill.source", "custom")
    P.Set("fill.from", red)
    P.Set("fill.to", green)
    rgb(f.material.from, red)
    rgb(f.material.to, green)
    rgb(f.material.border.color, ns.Style.COMIC.ink)
    P.Set("rim.source", "class")
    rgb(f.material.border.color, ns.Style.M028.classes.SHAMAN[1])
    P.Set("rim.source", "custom")
    P.Set("rim.color", green)
    rgb(f.material.border.color, green)
    rgb(f.railBox.border.color, ns.Style.COMIC.ink)
    P.Set("rail.rim.source", "class")
    rgb(f.railBox.border.color, ns.Style.M028.classes.SHAMAN[1])
    P.Set("rail.rim.source", "custom")
    P.Set("rail.rim.color", red)
    rgb(f.railBox.border.color, red)
    P.Set("strip.source", "custom")
    P.Set("strip.color", green)
    rgb(f.powerMat.border.color, green)
    P.Set("fill.grain", 0.065)
    T.truthy(f.health.material.accents.hatch:IsShown())
    P.Set("fill.grain", 0)
    T.falsy(f.health.material.accents.hatch:IsShown())
    P.Set("underline.alpha", 0.78)
    P.Set("underline.size", 0)
    for _, item in ipairs(f.list) do T.falsy(item.tint.a == "unitUnderline") end
    W.Clean()
end)

T.test("party S1: custom strip fill leaves the resource rim and its live resource changes independent", function()
    local _, ns = W.Load()
    local P, colors = ns.Party, ns.Style.COMIC.resources
    local f = P.Tile(1).Frame()
    P.Set("strip.source", "resource")
    local from, to = { 0.8, 0.6, 0.4 }, { 0.2, 0.3, 0.4 }
    P.Set("strip.fill.source", "custom")
    P.Set("strip.fill.from", from)
    P.Set("strip.fill.to", to)
    rgb(f.powerMat.from, from)
    rgb(f.powerMat.to, to)
    rgb(f.powerMat.border.color, colors.MANA[2])
    local member = stub.units.party1
    member.powerType, member.powerToken = 1, "RAGE"
    stub.FireEvent("UNIT_DISPLAYPOWER", "party1")
    rgb(f.powerMat.to, to)
    rgb(f.powerMat.border.color, colors.RAGE[2])
    P.Set("strip.fill.alpha", 0.35)
    near(f.powerMat.alpha, 0.35)
    near(f.powerMat.border.alpha, ns.Style.PARTY.strip.rimAlpha)
    W.Clean()
end)

T.test("party S1: large text on a short tile and a narrow rail draws at its set size and overhangs (D14)", function()
    local _, ns = W.Load()
    local P, ascent = ns.Party, ns.Style.UNIT.ascent
    local f = P.Tile(1).Frame()
    stub.units.party1.name = stub.Secret("Thousandwind the Unreadable")
    stub.units.party1.pct = stub.Secret(100)
    for _, kv in ipairs({ { "width", 120 }, { "height", 16 }, { "railHeight", 10 }, { "bevel", 20 },
            { "rail.level.size", 24 }, { "rail.name.size", 24 }, { "percent.size", 30 }, { "percent.x", 60 },
            { "private.count", 0 } }) do
        T.truthy(P.Set(kv[1], kv[2]))
    end
    local tops = {}
    for _, dy in ipairs({ 20, -20 }) do
        P.Set("percent.y", dy)
        local box, geo = f.boxes.percent, f.railBox.geo
        near(box.px, 30, "the percent at its set size")
        T.truthy(box.top < 0 or box.top + box.px > f.px.H, "the percent overhangs the body")
        tops[#tops + 1] = box.top
        T.eq(f.material.cut, 8, "the bevel's half-height cap (U1)")
        T.eq(geo.w, 112, "secret names get all the available room")
        local lev, name = f.rail.level, f.rail.name
        local lp, np = select(2, lev:GetFont()) * ns.Layout.PxPerUnit(), select(2, name:GetFont()) * ns.Layout.PxPerUnit()
        near(lp, 24, "the level at its set size")
        near(np, 24, "the name at its set size")
        for _, pair in ipairs({ { lp, geo.level.base }, { np, geo.name.base } }) do
            local top = pair[2] - pair[1] * ascent
            near(top + pair[1] / 2, geo.h / 2, "rail text centered on the tab")
        end
        T.eq(P.Settings()["percent.size"], 30)
        T.eq(P.Settings()["percent.y"], dy)
        T.eq(P.Settings()["rail.name.size"], 24)
    end
    near(tops[1] - tops[2], -40, "the percent's Y offset moves it by the set 40 px")
    P.Set("height", 60)
    P.Set("railHeight", 30)
    P.Set("width", 400)
    near(f.boxes.percent.px, 30)
    T.truthy(f.railBox.geo.box > ns.Style.PARTY.rail.divider.x, "a larger level has a wider box")
    W.Clean()
end)

T.test("party S1: changing the scale keeps the body, its power strip and the spacing at their sizes", function()
    local _, ns = W.Load()
    local P = ns.Party
    local h, b = P.Header(), P.Header():GetAttribute("child1")
    local f = P.Tile(1).Frame()
    local holder = h:GetParent()
    for _, scale in ipairs({ 0.77, 1.3, 1 }) do
        holder:SetScale(scale)
        stub.FireEvent("UI_SCALE_CHANGED")
        local w, ht = ns.Geometry.SizePx(b)
        local g = f.px
        near(w, g.W)
        T.truthy(ht >= g.y2 + g.P, "the power strip in the click target")
        near(h:GetAttribute("yOffset") / ns.Geometry.Px(h, 1), -ns.Layout.Px(ns.Style.PARTY.spacing, g.k / ns.Player.REF))
        T.eq(g.W, ns.Layout.Px(ns.Style.PARTY.body.w, scale))
        T.eq(f.pg.W, ns.Layout.Px(ns.Style.PARTY.body.w - ns.Style.PARTY.strip.lane, scale))
        local point, parent, rel, x, y = f.frame:GetPoint(1)
        T.eq(point, "TOPLEFT")
        T.eq(parent, b)
        T.eq(rel, "TOPLEFT")
        near(x, 0)
        local px = ns.Geometry.Px(f.frame, 1)
        near(y / px, -ns.Player.TagRoom(ns.Layout.Px(ns.Style.PARTY.rail.h, g.k / ns.Player.REF)), "the body under the tag")
    end
    W.Clean()
end)
