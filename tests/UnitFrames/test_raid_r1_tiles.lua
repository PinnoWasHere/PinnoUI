local stub = require("stub")
local W = require("raid_world")

local function near(a, b, label)
    T.truthy(math.abs(a - b) < 0.0001, (label or "") .. " expected " .. b .. ", got " .. a)
end

local function rgb(a, b)
    for i = 1, 3 do near(a[i], b[i]) end
end

local function ink(ns, fs)
    local r, g, b = fs:GetTextColor()
    return ns.Style.ToHex({ stub.Plain(r), stub.Plain(g), stub.Plain(b) })
end

T.test("raid R1: the comic tile at reference scale has a class face, slanted ends and an ink outline, with stripes, bloom and underline as options", function()
    local _, ns = W.Load({ raid = 10 })
    local R, RA = ns.Raid, ns.Style.RAID
    local tile = R.Tile(2)
    T.falsy(tile.Frame().health.material.accents.hatch and tile.Frame().health.material.accents.hatch:IsShown(), "no stripes as shipped")
    near(R.Soft(tile.Frame()).last.glow.alpha, 0, "no bloom as shipped")
    for key, value in pairs({ ["fill.grain"] = 0.065, ["underline.alpha"] = 0.78, ["bloom.alpha"] = 0.32 }) do
        T.truthy(R.Set(key, value))
    end
    T.eq(tile.description, ns.Player.UNITS.raid)
    T.eq(tile.unit, "raid2")
    local f = tile.Frame()
    local g, mat, m = f.px, f.material, f.health.material
    local class = stub.units.raid2.class
    local colors = ns.Style.M028.classes[class]
    local body = RA.tile.h - RA.strip.h
    T.eq(g.W, RA.tile.w)
    T.eq(g.H, body, "the body above the strip")
    T.eq(g.y2, body, "the strip sits inside the tile's foot")
    T.eq(g.P, RA.strip.h)
    T.eq(g.total, RA.tile.h)
    near(R.Rim(f).laidCut, RA.tile.bevel, "the set bevel over the whole tile")
    near(mat.cut, RA.tile.bevel * g.H / g.total, "the body's part of it")
    near(mat.tail.cut, mat.cut, "both ends slant")
    T.eq(mat.side, "right")
    T.eq(mat.fillFrom, "left")
    T.eq(mat.lean, "bottom")
    T.falsy(f.health:GetReverseFill(), "remaining health anchored left")
    rgb(mat.from, colors[1])
    rgb(mat.to, colors[1])
    near(R.Rim(f).last.border.size, RA.rim.size, "the tile's rim")
    rgb(R.Rim(f).last.border.color, ns.Style.COMIC.ink)
    -- R2: the bloom grows from the whole tile, so the body draws none.
    near(R.Soft(f).last.glow.alpha, 0.32)
    rgb(R.Soft(f).last.glow.color, colors[1])
    rgb(mat.well, RA.well)
    T.truthy(m.accents.hatch:IsShown())
    local n, area = 0, 0
    for _, item in ipairs(f.list) do
        if item.tint.a == "unitUnderline" then
            n, area = n + 1, area + item.alpha * item.w * item.h
            T.truthy(item.y >= body - 3 and item.y + item.h <= body, "underline at the body's foot")
        end
    end
    T.truthy(n > 0, "an underline")
    T.truthy(area > 0 and area < RA.tile.w * 0.78 * 1.01)
    T.isnil(f.railBox, "no rail")
    T.eq(tile.Store()["cast.on"], false, "no cast bar in R1")
    T.isnil(f.clickCast)
    W.Clean()
end)

T.test("raid R1: name over percent, both centered, the name fitted clear of the dispel square", function()
    local _, ns = W.Load({ raid = 10 })
    local R, RA, A = ns.Raid, ns.Style.RAID, ns.Style.UNIT.ascent
    local f = R.Tile(1).Frame()
    local t = f.text
    T.eq(stub.Text(t.name), "Pinno")
    T.eq(stub.Text(t.percent), "95%")
    T.truthy(t.name:IsShown())
    T.truthy(t.percent:IsShown())
    local name, pct = f.boxes.name, f.boxes.percent
    T.eq(name.align, "CENTER")
    T.eq(pct.align, "CENTER")
    local np, pp, body = RA.name.size, RA.percent.size, RA.tile.h - RA.strip.h
    T.eq(name.x, RA.tile.w / 2)
    T.eq(pct.x, RA.tile.w / 2)
    near(name.px, np)
    near(pct.px, pp)
    local nameBase, pctBase = R.Baselines(R.Settings())
    near(nameBase, math.max(RA.name.floor, body * RA.name.base))
    near(pctBase, body - RA.percent.base)
    near(name.top + A * np, math.floor(nameBase + 0.5), "name baseline on the pixel grid")
    near(pct.top + A * pp, math.floor(pctBase + 0.5), "percent baseline on the pixel grid")
    T.truthy(name.top + A * np < pct.top, "the name sits over the percent")
    T.truthy(pct.top + A * pp <= body, "the percent stays in the body")
    -- The square stands at the top left. The name box starts after it.
    local inset = RA.dispel.x + RA.dispel.size + 1
    T.eq(R.NAME_INSET, inset)
    local width = t.name:GetWidth() / ns.Geometry.Px(f.frame, 1)
    near(width, RA.tile.w - 2 * inset, "fitted width")
    T.truthy(name.x - width / 2 >= RA.dispel.x + RA.dispel.size, "clear of the square")
    T.falsy(t.name:CanWordWrap(), "the client cuts a long name")
    T.eq(select(3, t.name:GetFont()), "OUTLINE")
    T.eq(ink(ns, t.name), ns.Style.ToHex(RA.name.ink))
    T.eq(ink(ns, t.percent), ns.Style.ToHex(RA.percent.ink))
    R.Set("text.outline", false)
    T.eq(select(3, t.name:GetFont()), "")
    R.Set("name.on", false)
    T.falsy(t.name:IsShown())
    R.Set("percent.on", false)
    T.falsy(t.percent:IsShown())
    W.Clean()
end)

T.test("raid R1: a secret name goes whole to the fitted text, and a departed member leaves an empty slot", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local tile = R.Tile(3)
    local f = tile.Frame()
    local member = stub.units.raid3
    for _, k in ipairs({ "name", "health", "maxHealth", "pct" }) do member[k] = stub.Secret(member[k]) end
    stub.EnterCombat()
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.truthy(issecretvalue(f.text.name:GetText()))
    T.eq(f.text.percent:GetText().secretFormat, "%.0f%%")
    W.Assign(R.Header(1):GetAttribute("child3"), nil)
    T.isnil(tile.unit)
    T.falsy(f.frame:IsShown())
    T.falsy(f.events:IsEventRegistered("UNIT_HEALTH"))
    stub.LeaveCombat()
    W.Clean()
end)

T.test("raid R1: every drawn layer follows its setting", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local f = R.Tile(1).Frame()
    R.Set("rim.source", "custom")
    R.Set("rim.color", { 0.1, 0.2, 0.3 })
    R.Set("rim.size", 2)
    rgb(R.Rim(f).last.border.color, { 0.1, 0.2, 0.3 })
    near(R.Rim(f).last.border.size, 2)
    R.Set("bloom.alpha", 0.5)
    near(R.Soft(f).last.glow.alpha, 0.5)
    R.Set("well.color", { 0.3, 0.2, 0.1 })
    rgb(f.material.well, { 0.3, 0.2, 0.1 })
    R.Set("fill.source", "custom")
    R.Set("fill.from", { 0.9, 0.1, 0.1 })
    rgb(f.material.from, { 0.9, 0.1, 0.1 })
    R.Set("percent.color", { 0.2, 0.3, 0.4 })
    T.eq(ink(ns, f.text.percent), ns.Style.ToHex({ 0.2, 0.3, 0.4 }))
    R.Set("name.size", 12)
    near(f.boxes.name.px, 12)
    R.Set("height", 30)
    T.eq(f.px.H, 30 - ns.Style.RAID.strip.h)
    R.Set("stripHeight", 0)
    T.eq(f.px.H, 30)
    T.falsy(f.power:IsShown(), "no strip")
    R.Set("lean", "bottom")
    T.eq(f.material.lean, "bottom")
    R.Set("fillFrom", "left")
    T.eq(f.material.fillFrom, "left")
    W.Clean()
end)

T.test("raid R1: /dui test shows a plain twenty-tile layout over hidden live art", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    T.truthy(DUI.TestPartShown("plugin.PenUltimateUI.raid") ~= nil)
    DUI.SetTestMode(true)
    stub.RunTimers()
    stub.RunTickers()
    local first = R.Sample(1)
    T.truthy(first, "samples shown")
    -- R2: forty fixtures, twenty shown by default, the player first.
    T.eq(R.SAMPLES, 40)
    T.truthy(R.Sample(20))
    T.isnil(R.Sample(21))
    T.eq(stub.Text(first.Frame().text.name), stub.units.player.name)
    T.eq(stub.Text(R.Sample(2).Frame().text.name), W.Named("Dawnguard Hale"))
    T.eq(stub.Text(R.Sample(6).Frame().text.name), W.Named("Frostweaver Brightwater"))
    T.falsy(R.Tile(1).Frame().frame:IsVisible(), "live art hidden")
    local holder = R.Holder()
    local px = ns.Geometry.Px(holder, 1)
    local p, rel, _, x, y = R.Sample(7).Frame().frame:GetPoint(1)
    T.eq(p, "TOPLEFT")
    local RA = ns.Style.RAID
    T.eq(math.floor(x / px + 0.5), RA.tile.w + RA.groupSpacing, "group two")
    T.eq(math.floor(-y / px + 0.5), RA.tile.h + RA.spacing, "member two")
    T.truthy(rel:IsMouseEnabled(), "the preview covers the live buttons")
    DUI.SetTestMode(false)
    stub.RunTimers()
    stub.RunTickers()
    T.isnil(R.Sample(1))
    T.truthy(R.Tile(1).Frame().frame:IsVisible())
    W.Clean()
end)

-- The lost health's dots on tile: how far apart they stand across and down, in px, and the image's name.
local function dotsOf(ns, tile)
    local f = tile.Frame()
    local t = f.health.material.print.fade
    local file = t:GetTexture()
    for across, image in pairs(ns.Media.COMIC.fades) do
        if image.file == file then
            local u0, u1, v0, v1 = t:GetTexCoord()
            T.near(math.abs(u1 - u0), 1, 1e-6, "every column shows")
            return ns.Geometry and t:GetWidth() / ns.Geometry.Px(f.health, 1) / across,
                f.health.material.laidH / (math.abs(v1 - v0) * image.rows)
        end
    end
end

T.test("raid R1: the lost health's dots are round and one size at every tile size", function()
    local _, ns = W.Load({ raid = 10 })
    local R, tile = ns.Raid, ns.Raid.Tile(2)
    local size
    for _, box in ipairs({ { 104, 36 }, { 72, 30 }, { 122, 45 }, { 120, 50 }, { 200, 80 }, { 60, 60 } }) do
        R.Set("width", box[1])
        R.Set("height", box[2])
        local across, down = dotsOf(ns, tile)
        local what = box[1] .. " x " .. box[2]
        T.near(down, across, 0.01, what .. ": as far apart down as across")
        size = size or across
        T.near(across, size, 0.01, what .. ": the same size")
    end
    for _, wide in ipairs({ 20, 80, 160 }) do
        R.Set("fade.width", wide)
        local across, down = dotsOf(ns, tile)
        T.near(down, across, 0.01, "dots " .. wide .. " px long: round")
    end
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("raid R1: a roster event that reaches a tile after the header emptied its slot reads no unit", function()
    local _, ns = W.Load({ raid = 10 })
    local tile = ns.Raid.Tile(3)
    local f = tile.Frame()
    W.Assign(ns.Raid.Header(1):GetAttribute("child3"), nil)
    T.isnil(tile.unit)
    local asked, max = 0, UnitPowerMax
    _G.UnitPowerMax = function(unit, ...)
        if type(unit) ~= "string" then asked = asked + 1 end
        return max(unit, ...)
    end
    -- The retail simulator hands the event even to a tile that stopped listening while it went out.
    f.events:GetScript("OnEvent")(f.events, "GROUP_ROSTER_UPDATE")
    _G.UnitPowerMax = max
    T.eq(asked, 0, "power asked for with no unit")
    T.falsy(f.events:IsEventRegistered("UNIT_HEALTH"), "an empty slot listens to no unit")
    W.Clean()
end)
