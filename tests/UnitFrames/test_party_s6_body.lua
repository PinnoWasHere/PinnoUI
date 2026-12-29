local stub = require("stub")
local W = require("party_world")

local function checkFill(tile, right, reverse)
    local f = tile.Frame()
    right = right == true
    local p, fill = f.predict, f.health:GetStatusBarTexture()
    local near, far = right and "TOPRIGHT" or "TOPLEFT", right and "TOPLEFT" or "TOPRIGHT"
    T.eq(f.material.side, "right")
    T.eq(f.material.fillFrom, right and "right" or "left")
    T.eq(f.health:GetReverseFill() == true, right)
    T.eq(f.health.material.ghostBar:GetReverseFill() == true, right)
    T.truthy(f.power:GetReverseFill(), "independent power strip")
    T.eq(f.boxes.percent.align, right and "LEFT" or "RIGHT")
    local anchor = fill
    for _, bar in ipairs(p.split and { p.heals, p.others, p.absorbs } or { p.heals, p.absorbs }) do
        local point, host, rel = bar:GetPoint(1)
        T.eq(point, near)
        T.eq(rel, far)
        T.eq(host, anchor)
        T.eq(bar:GetReverseFill() == true, right)
        anchor = bar:GetStatusBarTexture()
    end
    T.eq(p.healAbsorbs:GetReverseFill(), not right)
    T.eq(p.healAbsorbs:GetPoint(1), far)
    T.eq(select(2, p.healAbsorbs:GetPoint(1)), fill)
    T.eq(p.over:GetReverseFill(), reverse == right)
    T.eq(select(3, p.glow:GetPoint(1)), reverse == right and "TOPLEFT" or "TOPRIGHT")
end

T.test("party S6: the health origin changes independently of the cut, power, split and overshield direction", function()
    local DUI, ns = W.Load()
    local P, u = ns.Party, stub.units.party1
    stub.HealCalc()
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    u.health, u.incoming, u.incomingMine, u.absorbs = stub.Secret(730), 100, 65, stub.Secret(350)
    local tile = P.Tile(1)
    checkFill(tile, false, false)
    T.truthy(P.Set("fillFrom", "right"))
    checkFill(tile, true, false)
    T.truthy(P.Set("fillFrom", nil))
    checkFill(tile, false, false)
    T.near(stub.Plain(tile.Frame().predict.heals:GetValue()), 65)
    T.near(stub.Plain(tile.Frame().predict.others:GetValue()), 35)
    T.near(stub.Plain(tile.Frame().predict.over:GetValue()), 350)
    DUI:Set("UnitFrames", "colors.overshieldReverse", true)
    checkFill(tile, false, true)
    stub.EnterCombat()
    P.Set("fillFrom", "right")
    W.Assign(tile.opts.button, "party2")
    checkFill(tile, false, true)
    stub.LeaveCombat()
    checkFill(tile, true, true)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

local function hit(list, x, y)
    for _, item in ipairs(list) do
        if x >= item.x and x < item.x + item.w and y >= item.y and y < item.y + item.h and item.alpha > 0 then
            return true
        end
    end
    return false
end

-- The corners of the ink border's right side: its top one and its bottom one, in px from the body's top left.
local function inkSide(m)
    local v, top, foot = {}, 0, 0
    T.truthy(m.ink.border.on, "the ink border draws")
    for n in m.ink.border.key:gmatch("[^:]+") do v[#v + 1] = tonumber(n) end
    for i = 6, #v - 1, 2 do
        if v[i + 1] == 0 then top = math.max(top, v[i]) else foot = math.max(foot, v[i]) end
    end
    return top, foot
end

-- The tile the px below are measured on.
local function sized(P)
    for key, v in pairs({ width = 224, height = 30, bevel = 14, ["aggro.offset"] = 4 }) do T.truthy(P.Set(key, v)) end
end

local function checkCut(ns, tile, bottom)
    local f = tile.Frame()
    local m = f.health.material
    local paths = ns.Media.SHAPES
    local image = (bottom and paths.slantBR or paths.slantMirror)[ns.Construct.SlantSize(30)]
    T.truthy(image)
    for _, mask in ipairs(m.masks) do T.eq(mask:GetTexture(), image, "clip at the chosen right corner") end
    T.eq(m.underMask:GetTexture(), (bottom and paths.slantOutBR or paths.slantOutMirror)[ns.Construct.SlantSize(30)])
    local p = f.predict
    for _, bar in ipairs({ p.heals, p.others, p.absorbs, p.healAbsorbs, p.over }) do
        local s = bar.segment
        if s and not s.mirror then T.eq(s.far:GetTexture(), image, "a prediction stops at the same corner") end
    end
    local top, foot = inkSide(m)
    local W, cut = f.px.W, f.material.cut
    T.truthy(cut > 0, "the end slants")
    T.eq(top, bottom and W or W - cut, "border follows the cut")
    T.eq(foot, bottom and W - cut or W)
    local _, _, v0, v1 = m.accents.hatch:GetTexCoord()
    T.eq(v0 > v1, bottom, "stripes follow the outline")
    T.eq(m.accents.hatch:GetMaskTexture(1):GetTexture(), image)
    T.eq(select(2, m.accents.frame:GetPoint()), m.fill)
    T.truthy(hit(f.aggro.strokes, 225, bottom and 4 or 25), "parallel aggro stroke")
    T.falsy(hit(f.aggro.strokes, 225, bottom and 25 or 4))
    local d = ns.PlayerAuras.For(tile.key, tile.unit, "party").Set().dispel
    local point, host, rel, x, y = d.square:GetPoint()
    T.eq(d.square:GetNumPoints(), 1)
    T.eq(host, f.health)
    T.eq(point, bottom and "BOTTOMLEFT" or "TOPLEFT")
    T.eq(rel, point)
    local at = ns.Style.PARTY.dispel
    T.near(x * ns.Player.REF, at.x)
    T.near(y * ns.Player.REF, bottom and at.y or -at.y)
    T.truthy(d.level > f.aggro.layer:GetFrameLevel())
end

T.test("party S6: both right-end slopes reach the masks, stripes, aggro and square on live tiles", function()
    local _, ns = W.Load()
    local P, tile = ns.Party, ns.Party.Tile(1)
    sized(P)
    P.Set("fill.grain", 0.065)      -- the stripes, off as shipped
    checkCut(ns, tile, true)
    T.truthy(P.Set("lean", "top"))
    checkCut(ns, tile, false)
    checkFill(tile, false, false)
    P.Set("fillFrom", "right")
    checkCut(ns, tile, false)
    checkFill(tile, true, false)
    P.Set("lean", nil)
    checkCut(ns, tile, true)
    W.Clean()
end)

T.test("party S6: predicted heals and shields stay inside both slanted ends", function()
    local DUI, ns = W.Load()
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    local f = ns.Party.Tile(1).Frame()
    local m, p = f.health.material, f.predict
    T.truthy(f.material.tail.cut > 0, "both ends slant")
    local function ends(t)
        local seen = {}
        for i = 1, t:GetNumMaskTextures() do seen[t:GetMaskTexture(i):GetPoint(1)] = true end
        return T.count(seen)
    end
    T.eq(ends(m.fill), 2, "the fill")
    for _, k in ipairs({ "heals", "others", "absorbs", "healAbsorbs", "over" }) do
        local s = p[k].segment
        T.truthy(s, k)
        T.eq(p[k]:GetStatusBarTexture():GetTexture(), ns.Media.COMIC.clear, k .. ": the bar only measures")
        for _, name in ipairs({ "base", "stripes", "ink" }) do
            T.eq(s[name]:GetNumMaskTextures(), 3, k .. ": its start, its end and the body's end")
            T.eq(select(2, s[name]:GetMaskTexture(3):GetPoint(1)), f.health, k .. ": cut where the body ends")
        end
    end
    T.falsy(p.glow:IsShown(), "no upright glow on a slant")
    W.Clean()
end)

T.test("party S6: the preview uses both flips and draws the percent and state at their set size and offset", function()
    local DUI, ns = W.Load({ solo = true })
    local P = ns.Party
    P.Set("showPlayer", true)
    sized(P)
    P.Set("fill.grain", 0.065)      -- the stripes, off as shipped
    DUI.SetTestMode(true)
    T.truthy(P.Set("fillFrom", "left"))
    T.truthy(P.Set("lean", "bottom"))
    for i = 1, 5 do
        checkFill(P.Sample(i), false, false)
        checkCut(ns, P.Sample(i), true)
    end
    T.eq(stub.Text(P.Sample(3).Frame().text.percent), ns.Daylight.Text("DEAD"))
    local dawn = P.Sample(3)
    T.truthy(ns.PlayerAuras.For(dawn.key, dawn.unit, "party").Set().dispel.sample:IsVisible())
    P.Set("width", 120)
    P.Set("height", 16)
    P.Set("percent.x", 60)
    P.Set("state.size", 30)
    local at
    for i = 1, 5 do
        local f = P.Sample(i).Frame()
        local b = f.boxes.percent
        T.eq(b.align, "RIGHT")
        at = at or b.x
        T.eq(b.x, at, "every sample's percent at the same set offset")
        if not stub.Text(f.text.percent):find("%%") then
            T.near(b.px, 30, 1e-6, "the state word at its set size (D14)")
            T.truthy(b.top < 0 or b.top + b.px > f.px.H, "the word overhangs the 16 px member")
        else
            T.near(b.px, P.Settings()["percent.size"], 1e-6, "the percent at its set size")
        end
    end
    W.Clean()
end)
