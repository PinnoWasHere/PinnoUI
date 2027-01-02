local stub = require("stub")
local W = require("player_world")
local player, load, setting, shown = W.player, W.load, W.setting, W.shown

-- The player frame's appearance (PenUltimateUI/UnitFrames/Player.lua), split from test_player.lua to keep each
-- file under the runner's CPU budget: instances, presets as recipes and resets (P4a), the
-- property groups (P4b), and the textures.

-- == P4a: instances, presets as recipes, resets (ledger 1.9bi, 1.9bj, 1.9bm) ==

local function rects(list)
    local out = {}
    for _, it in ipairs(list) do out[#out + 1] = ("%s %d,%d,%d,%d %.4f"):format(it.key, it.x, it.y, it.w, it.h, it.alpha) end
    table.sort(out)
    return table.concat(out, "\n")
end

local function near3(a, b) return math.abs(a[1] - b[1]) < 1e-9 and math.abs(a[2] - b[2]) < 1e-9 and math.abs(a[3] - b[3]) < 1e-9 end

-- Today's draw at 0.64 (P1 to S3): the 4.1 border, the 4.4 signature, the 4.5 power border.
local TODAY = table.concat({
    "player:borderBottom 0,39,348,1 0.5500", "player:borderLeft 0,1,1,38 0.5500", "player:borderRight 347,1,1,38 0.5500",
    "player:borderTop 0,0,348,1 0.5500", "player:powerBottom 0,55,348,1 0.6500", "player:powerLeft 0,43,1,12 0.6500",
    "player:powerRight 347,43,1,12 0.6500", "player:powerTop 0,42,348,1 0.6500", "player:signature1 0,0,139,2 0.9600",
    "player:signature2 0,2,2,11 0.9600" }, "\n")

T.test("player P4a: an untouched store draws Dark with exactly the values P1 to S3 drew", function()
    local DUI, ns = load()
    local f = ns.Player.Frame()
    local want = ns.Style.UnitColors("dark", ns.Style.ClassColor("MAGE"))
    local c = f.colors
    for _, k in ipairs({ "missing", "base", "field", "border", "signature", "text", "muted" }) do
        T.truthy(near3(c[k], want[k]), k)
    end
    for _, k in ipairs({ "missingAlpha", "fieldAlpha", "borderAlpha", "signatureAlpha" }) do T.eq(c[k], want[k], k) end
    T.isnil(c.tint, "no tint")
    T.eq(c.baseAlpha, 1)
    T.eq(rects(f.list), TODAY, "rectangles and alphas")
    T.eq(f.health:GetStatusBarTexture():GetTexture(), ns.Media.BarFile("Porcelain"), "the Porcelain field")
    T.eq(f.health.back:GetTexture(), ns.Media.WHITE, "a flat missing region")
    local pw = ns.Style.PowerColors(ns.Style.FloatBytes({ DUI.Style.PowerColor("MANA") }), "dark")
    for i = 1, 3 do T.truthy(near3(f.powerColors.stops[i], pw.stops[i]), "power stop " .. i) end
    T.eq(f.powerColors.fillAlpha, pw.fillAlpha)
    T.truthy(near3(f.powerColors.track, pw.track) and f.powerColors.trackAlpha == pw.trackAlpha, "track")
end)

T.test("player P4a: a saved pre-P4 profile draws Quiet Class as before and keeps every value", function()
    local fixture = dofile(stub.PLUGIN_DIR .. "tests/data/player_pre_p4.lua")
    fixture.architecture = "porcelain"
    local DUI, ns = load({ on = false })
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = fixture
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local f = ns.Player.Frame()
    local want = ns.Style.UnitColors("quiet", ns.Style.ClassColor("MAGE"))
    T.truthy(near3(f.colors.tint, want.tint) and f.colors.tintAlpha == want.tintAlpha, "the Quiet tint")
    T.truthy(f.health.onFill.over:IsShown())
    local pw = ns.Style.PowerColors(ns.Style.FloatBytes({ DUI.Style.PowerColor("MANA") }), "quiet")
    for i = 1, 3 do T.truthy(near3(f.powerColors.stops[i], pw.stops[i]), "Quiet power stop " .. i) end
    T.eq(f.px.W, 348, "w 290 units at 0.64")
    local s = ns.Layout.Peek("player")
    T.eq(rawget(s, "predictHeals"), false, "the saved switch")
    T.eq(rawget(s, "auras.buffSize"), 20)
    T.isnil(rawget(s, "health.source"), "no P4 key stored")
    T.isnil(rawget(s, "tint.on"))
end)

T.test("player P4a: a preset switch moves untouched keys and keeps the player's own", function()
    local _, ns = load()
    local P = ns.Player
    local st = P.Settings()
    T.eq(st["tint.on"], false, "Dark")
    T.truthy(P.Set("tint.alpha", 0.3))
    T.truthy(P.Set("preset", "quiet"))
    st = P.Settings()
    T.eq(st["tint.on"], true, "Quiet's recipe")
    T.eq(st["tint.alpha"], 0.3, "kept")
    T.eq(st["power.base"], "quiet")
    T.truthy(P.Set("tint.on", true))
    T.truthy(P.Set("preset", "class"))
    st = P.Settings()
    T.eq(st["health.source"], "class", "Full Class's body")
    T.eq(st["health.ceiling"], ns.Style.MATERIAL_CEILING)
    T.eq(st["tint.on"], true, "a set key stays set")
    T.eq(st["power.base"], "dark", "Full Class follows Dark")
end)

T.test("player P4a: Full Class draws the class color under the ceiling; the player's brightness lifts it", function()
    local _, ns = load()
    local P = ns.Player
    T.truthy(P.Set("preset", "class"))
    local f = P.Frame()
    local mage = ns.Style.ClassColor("MAGE")
    local want = ns.Style.Ceiling(mage, ns.Style.MATERIAL_CEILING)
    T.truthy(near3(f.colors.base, want), "ceiling 0.72")
    T.isnil(f.colors.tint)
    T.truthy(P.Set("health.brightness", 1))
    T.truthy(near3(f.colors.base, mage), "a set brightness overrides the ceiling")
end)

T.test("player P4a: reset per key restores one property; Reset to Preset keeps size, switches, auras and the preset", function()
    local _, ns = load()
    local P = ns.Player
    local s = ns.Layout.Peek("player")
    T.truthy(P.Set("preset", "quiet"))
    T.truthy(P.Set("w", 250))
    T.truthy(P.Set("border.color", { 1, 0, 0 }))
    T.truthy(P.Set("name.size", 20))
    T.truthy(P.Set("showResting", false))
    T.truthy(P.Set("auras.buffSize", 30))
    T.truthy(P.Set("healthText", "both"))
    T.truthy(P.Reset("border.color"))
    T.isnil(rawget(s, "border.color"))
    T.eq(rawget(s, "name.size"), 20, "one key only")
    T.truthy(P.ResetPart("appearance"))
    T.isnil(rawget(s, "name.size"), "every appearance key follows the preset again")
    T.eq(rawget(s, "preset"), "quiet")
    T.eq(rawget(s, "w"), 250, "size kept")
    T.eq(rawget(s, "showResting"), false, "switch kept")
    T.eq(rawget(s, "auras.buffSize"), 30, "aura setting kept")
    T.eq(rawget(s, "healthText"), "both", "content kept")
    T.eq(P.Settings()["tint.on"], true, "the preset's recipe shows again")
end)

-- Every drawn value of an instance's regions, for a before-and-after comparison.
local function drawn(f)
    local out = {}
    local function add(name, ...) out[#out + 1] = name .. "=" .. table.concat({ ... }, ",") end
    add("field", f.health:GetStatusBarTexture():GetVertexColor())
    add("under", f.health.onFill.under:GetVertexColor())
    add("missing", f.health.back:GetVertexColor())
    for _, it in ipairs(f.list) do add(it.key, it.x, it.y, it.w, it.h, it.alpha) end
    for _, name in ipairs({ "name", "amount", "percent" }) do add(name, f.text[name]:GetTextColor()) end
    add("size", f.frame:GetSize())
    return table.concat(out, ";")
end

T.test("player P4a: two instances on separate stores; a write to one changes no region of the other", function()
    local _, ns = load()
    local labStore = { architecture = "porcelain" }
    local lab = ns.Player.New({ key = "player.test", store = function() return labStore end })
    lab.Start(UIParent)
    local prod = ns.Player.Frame()
    local before = drawn(prod)
    T.truthy(lab.Set("health.source", "custom"))
    T.truthy(lab.Set("health.custom", { 0.8, 0.1, 0.1 }))
    T.truthy(lab.Set("signature.place", "right"))
    T.truthy(lab.Set("h", 52 / 1.2))
    T.eq(drawn(prod), before, "the production frame unchanged")
    T.truthy(near3(lab.Frame().colors.base, { 0.8, 0.1, 0.1 }), "the lab drew its own")
    T.isnil(rawget(ns.Layout.Peek("player"), "health.source"), "nothing written to the production store")
    local labBefore = drawn(lab.Frame())
    T.truthy(ns.Player.Set("border.alpha", 0.2))
    T.eq(drawn(lab.Frame()), labBefore, "and the other way round")
end)

-- == P4b: the property groups (unit.md 7.1; pre-flight (c) to (r)) ==

local function items(f, prefix)
    local out = {}
    for _, it in ipairs(f.list) do
        if it.key:find("^player:" .. prefix) then out[#out + 1] = ("%s %d,%d,%d,%d %.4f"):format(it.key, it.x, it.y, it.w, it.h, it.alpha) end
    end
    table.sort(out)
    return table.concat(out, ";")
end

T.test("player P4b: each property changes only its own regions", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local sig, pow = items(f, "signature"), items(f, "power")
    local field = { f.health:GetStatusBarTexture():GetVertexColor() }
    T.truthy(P.Set("border.alpha", 0.2))
    T.eq(items(f, "signature"), sig, "the signature unchanged")
    T.eq(items(f, "power"), pow, "the power border unchanged")
    T.truthy(items(f, "border"):find("0.2000"), "the border at 0.2")
    T.eq(table.concat({ f.health:GetStatusBarTexture():GetVertexColor() }, ","), table.concat(field, ","), "the field unchanged")
    local border = items(f, "border")
    T.truthy(P.Set("signature.alpha", 0.5))
    T.eq(items(f, "border"), border, "the border unchanged by the signature")
    local _, _, _, a = f.health.back:GetVertexColor()
    T.truthy(P.Set("missing.alpha", 0.4))
    local _, _, _, a2 = f.health.back:GetVertexColor()
    T.near(a2, 0.4, 1e-6)
    T.eq(items(f, "border"), border)
    T.truthy(a ~= a2)
    local nr = { f.text.name:GetTextColor() }
    T.truthy(P.Set("percent.alpha", 0.5))
    T.eq(table.concat({ f.text.name:GetTextColor() }, ","), table.concat(nr, ","), "the name unchanged")
    local _, _, _, pa = f.text.percent:GetTextColor()
    T.near(pa, 0.5, 1e-6, "the percent's own opacity")
end)

-- Everything drawn under the frame and the detached bar's holder: every frame's and region's
-- type, shown, alpha, size, points, colors, gradient, texture, value and font, and the draw list.
local function everything(f)
    local out = {}
    local function v(x)
        if issecretvalue(x) then return "secret " .. tostring(stub.Plain(x)) end
        if type(x) == "table" then
            if x.r then return ("%s/%s/%s/%s"):format(tostring(x.r), tostring(x.g), tostring(x.b), tostring(x.a)) end
            local parts = {}
            for i = 1, #x do parts[i] = v(x[i]) end
            return "{" .. table.concat(parts, ",") .. "}"
        end
        return tostring(x)
    end
    local function line(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = v((select(i, ...))) end
        return table.concat(parts, ",")
    end
    local function walk(w, path)
        local t = w:GetObjectType()
        out[#out + 1] = path .. " " .. t .. " " .. line(w:IsShown(), w:GetAlpha(), w:GetSize())
        for i = 1, w:GetNumPoints() do out[#out + 1] = path .. " point " .. line(w:GetPoint(i)) end
        if t == "Texture" then
            out[#out + 1] = path .. " tex " .. line(w:GetTexture(), w.__gradient, w:GetVertexColor())
        elseif t == "FontString" then
            out[#out + 1] = path .. " text " .. line(stub.Text(w), w:GetFont(), w:GetTextColor())
        elseif t == "StatusBar" then
            out[#out + 1] = path .. " bar " .. line(w:GetValue(), w:GetStatusBarColor())
        end
        if w.GetRegions then for i, r in ipairs({ w:GetRegions() }) do walk(r, path .. "." .. i) end end
        if w.GetChildren then for i, c in ipairs({ w:GetChildren() }) do walk(c, path .. "/" .. i) end end
    end
    walk(f.frame, "frame")
    if f.powerHolder then walk(f.powerHolder, "holder") end
    for _, it in ipairs(f.list) do out[#out + 1] = "list " .. line(it.key, it.x, it.y, it.w, it.h, it.alpha, it.color) end
    return out
end

T.test("player A2: a paint-only property repaints in place, and a full layout after it changes nothing", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local places = 0
    local layout = P.Layout
    local tried = 0
    for _, key in ipairs(P.FOLLOW.keys) do
        if P.KIND[key] == "appearance" and P.PAINT_GROUPS[P.GROUP[key]] then
            local spec, now = P.SETTINGS[key], P.Settings()[key]
            local value
            if spec == "color" then value = { 0.3, 0.6, 0.9 }
            elseif spec == "switch" then value = not now
            elseif spec == "list" then value = now == "Flat" and "lsm:Smooth" or "Flat"
            elseif spec.lo then value = now == spec.hi and spec.lo or spec.hi
            else for _, c in ipairs(spec) do if c ~= now then value = c; break end end end
            T.truthy(P.Set(key, value), key)
            local painted = everything(f)
            layout()
            local laid = everything(f)
            local diff = {}
            for i = 1, math.max(#painted, #laid) do
                if painted[i] ~= laid[i] then diff[#diff + 1] = tostring(painted[i]) .. " | " .. tostring(laid[i]) end
                if #diff >= 3 then break end
            end
            T.eq(table.concat(diff, "\n"), "", key .. ": the repaint draws what a full layout draws")
            tried = tried + 1
        end
    end
    T.truthy(tried > 30, "paint-only properties tried: " .. tried)
end)

T.test("player P4b: border thickness and sides, signature placement, weight and the supporting stroke", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("border.size", 2))
    T.truthy(P.Set("border.sides", "topBottom"))
    T.eq(items(f, "border"), "player:borderBottom 0,38,348,2 0.5500;player:borderTop 0,0,348,2 0.5500")
    T.truthy(P.Set("signature.place", "right"))
    T.eq(items(f, "signature"), "player:signature1 209,0,139,2 0.9600;player:signature2 346,2,2,11 0.9600",
        "unit.md 4.4's mirrored rectangles")
    T.truthy(P.Set("signature.support", true))
    T.eq(items(f, "support"), "player:support 265,40,83,1 0.8000", "1 px at 80%, 60% of the run, under the health")
    T.truthy(P.Set("signature.on", false))
    T.eq(items(f, "signature") .. items(f, "support"), "", "off")
end)

T.test("player P4b: every health material draws with every color source, every power construction with every source", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local M = ns.Media
    for _, mat in ipairs({ "Porcelain", "SoftRelief", "Flat" }) do
        for _, src in ipairs({ "neutral", "class", "custom", "value" }) do
            T.truthy(P.Set("health.material", mat))
            T.truthy(P.Set("health.source", src))
            local tex = f.health:GetStatusBarTexture()
            T.eq(tex:GetTexture(), M.BarFile(mat), mat .. " " .. src)
            if mat == "Flat" then
                local _, _, _, a = tex:GetVertexColor()
                T.eq(a, 0, "Flat draws no field")
            end
            T.truthy(f.health.onFill.under:IsShown(), "the base under it")
        end
    end
    T.truthy(P.Set("health.source", "custom"))
    T.truthy(P.Set("health.custom", { 0.5, 0.1, 0.1 }))
    T.truthy(near3(f.colors.base, { 0.5, 0.1, 0.1 }))
    for _, build in ipairs({ "C", "A", "Flat" }) do
        for _, src in ipairs({ "power", "class", "custom" }) do
            T.truthy(P.Set("power.build", build))
            T.truthy(P.Set("power.source", src))
            T.eq(#f.powerColors.stops, 3, build .. " " .. src)
        end
    end
    T.truthy(near3(f.powerColors.stops[1], f.powerColors.stops[3]), "Flat: one color")
    T.truthy(P.Set("power.build", "A"))
    T.truthy(P.Set("power.source", "power"))
    local want = ns.Style.PorcelainStops(f.resource.bytes, "A", "dark", 35)
    T.near(f.powerColors.stops[2][3] * 255, want[2][3], 1e-9, "formula A from the resource color")
end)

-- The client's curves, faked: a color curve answers with a color object, a plain curve with a
-- number, each read at the unit's health fraction.
local function curves()
    local made = {}
    _G.C_CurveUtil = {
        CreateColorCurve = function()
            local c = { color = true, points = {} }
            function c:AddPoint(x, col) self.points[#self.points + 1] = { x, col } end
            function c:SetType() end
            made[#made + 1] = c
            return c
        end,
        CreateCurve = function()
            local c = { points = {} }
            function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
            function c:SetType() end
            made[#made + 1] = c
            return c
        end,
    }
    local seen = {}
    local was = _G.UnitHealthPercent
    _G.UnitHealthPercent = function(u, scaled, curve)
        if type(curve) == "table" then
            seen[#seen + 1] = curve
            if curve.color then
                local p = curve.points[2][2]
                return { GetRGB = function() return stub.Secret(p.r or 0), stub.Secret(p.g or 0), stub.Secret(p.b or 0) end }
            end
            return stub.Secret(curve.points[1][2])
        end
        return was(u, scaled, curve)
    end
    return made, seen, function()
        _G.C_CurveUtil = nil
        _G.UnitHealthPercent = was
    end
end

T.test("player P4b: color by health value goes through color curves; the default stops are Health.GRADIENT's", function()
    local made, seen, undo = curves()
    local S = stub.Secret
    local ok, err = pcall(function()
        local _, ns = load({ unit = { health = S(400), maxHealth = S(1000), pct = S(40) } })
        local P, f = ns.Player, ns.Player.Frame()
        T.truthy(P.Set("health.source", "value"))
        local st = P.Settings()
        T.truthy(near3(st["health.low"], { 0.85, 0.2, 0.2 }) and near3(st["health.mid"], { 0.95, 0.8, 0.25 })
            and near3(st["health.high"], { 0.35, 0.8, 0.35 }), "Health.GRADIENT")
        local cv = P.Curves().value
        T.truthy(cv and cv.base and cv.field and cv.ghost, "a curve per layer")
        T.eq(#cv.base.points, 3)
        stub.FireEvent("UNIT_HEALTH", "player")
        local r = f.health.onFill.under:GetVertexColor()
        T.truthy(issecretvalue(r), "the curve's secret answer went to the setter")
        T.truthy(#seen > 0)
        local mid = cv.base.points[2][2]
        T.truthy(P.Set("health.saturation", 0.5))
        local mid2 = P.Curves().value.base.points[2][2]
        T.truthy(mid2 ~= mid, "saturation acts on the stops")
        T.truthy(P.Set("health.brightness", 0.5))
        local mid3 = P.Curves().value.base.points[2][2]
        T.truthy(mid3 ~= mid2, "and brightness")
    end)
    undo()
    if not ok then error(err, 0) end
end)

T.test("player P4b: secret health and power through every text format and hide at full reach only setters", function()
    local made, seen, undo = curves()
    local S = stub.Secret
    local ok, err = pcall(function()
        local _, ns = load({ unit = { health = S(400), maxHealth = S(1000), pct = S(40), mana = S(200), maxMana = S(500) } })
        local P, f = ns.Player, ns.Player.Frame()
        T.truthy(P.Set("showPowerText", true))
        T.truthy(P.Set("hideFullHealth", true))
        T.truthy(P.Set("hideFullPower", true))
        for _, fmt in ipairs(P.HEALTH_FORMATS) do
            T.truthy(P.Set("healthText", fmt))
            T.truthy(P.Set("percentSign", fmt == "percent"))
            T.truthy(P.Set("bigNumber", fmt ~= "both"))
            stub.FireEvent("UNIT_HEALTH", "player")
        end
        for _, fmt in ipairs(P.POWER_FORMATS) do
            T.truthy(P.Set("powerFormat", fmt))
            T.truthy(P.Set("powerPercentSign", fmt == "percent"))
            stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
        end
        T.truthy(issecretvalue(f.text.amount:GetAlpha()), "hide at full through the curve's answer")
    end)
    undo()
    if not ok then error(err, 0) end
end)

T.test("player P4b: health and power numbers follow Daylight UI's General numbers style, secrets included", function()
    local DUI, ns = load({ unit = { health = 1234, maxHealth = 2000, mana = 1234, maxMana = 2000 } })
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("showPowerText", true))
    local function texts() return stub.Text(f.text.amount) .. " " .. stub.Text(f.text.powerText) end
    T.eq(texts(), "1.2K 1.2K", "short, Daylight UI's default")
    for style, want in pairs({ exact = "1.23K 1.23K", full = "1,234 1,234", upto = "1234 1234", short = "1.2K 1.2K" }) do
        DUI:Set("general", "numbers", style)
        T.eq(texts(), want, style .. ": the texts follow at once")
    end
    T.truthy(P.Set("healthText", "valuemax"))
    DUI:Set("general", "numbers", "full")
    T.eq(stub.Text(f.text.amount), "1,234 / 2,000", "both numbers of a format")
    local S = stub.Secret
    stub.units.player.health, stub.units.player.maxHealth = S(1234), S(2000)
    DUI:Set("general", "numbers", "exact")
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(stub.Text(f.text.amount), "1.23K / 2K", "a secret in the style through the client's formatter")
    T.eq(type(f.text.amount.__text), "table", "and the text stays secret")
end)

T.test("player P4b: the name's limit and switch, and the percent's size from bigNumber", function()
    local _, ns = load({ unit = { name = "Abcdefghijklmnopqrstuvwxyz" } })
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("nameLimitLen", 5))
    T.eq(f.text.name:GetText(), "Abcde")
    T.truthy(P.Set("nameLimitLen", 0))
    T.eq(f.text.name:GetText(), "Abcdefghijklmnopqrstuvwxyz", "0: no limit")
    T.truthy(P.Set("showName", false))
    T.falsy(f.text.name:IsShown())
    T.truthy(P.Set("showPercent", false))
    T.falsy(f.text.percent:IsShown())
    T.truthy(P.Set("powerText.align", "CENTER"))
    T.truthy(P.Set("showPowerText", true))
    local point = f.text.powerText:GetPoint(1)
    T.eq(point, "TOP", "the middle placement")
end)

T.test("player P4b: the frame fade paints setFaded's results with and without the full waits", function()
    local made, seen, undo = curves()
    local ok, err = pcall(function()
        local _, ns = load({ unit = { health = 1000, maxHealth = 1000, mana = 300, maxMana = 500 } })
        local P, f = ns.Player, ns.Player.Frame()
        local fr = f.frame
        T.eq(P.FadePaint(fr, 0.3), 0.3, "no wait: the fade's alpha")
        T.truthy(P.SetFade("fade", "fullHealth", true))
        local a = P.FadePaint(fr, 0.3)
        T.truthy(issecretvalue(a), "the health wait through the curve")
        T.truthy(P.SetFade("fade", "fullMana", true))
        T.eq(P.FadePaint(fr, 0.3), 1, "plain mana short: held at the frame's opacity")
        stub.units.player.mana = 500
        T.truthy(issecretvalue(P.FadePaint(fr, 0.3)), "mana full: the health curve decides")
        T.eq(P.FadePaint(fr, 1), 1, "at the opacity no wait")
        T.falsy(P.SetFade("fade", "mode", "loud"), "a refused value")
        T.truthy(P.SetFade("fade", "mode", "float"))
    end)
    undo()
    if not ok then error(err, 0) end
end)

-- Daylight UI's fade engine driven as its own fade tests drive it (test_xpbar.lua's pattern): the
-- login fade-in settles; then each call moves the clock, runs one check and two seconds of frames,
-- and returns frame's alpha.
local function engine(DUI, frame)
    local F = DUI.Fade
    F.StartIntro()
    for _ = 1, 600 do stub.RunOnUpdate(F.settler, 1 / 60) end
    return function(seconds)
        stub.Advance(seconds or 2)
        F.Step()
        for _ = 1, 120 do stub.RunOnUpdate(F.driver, 1 / 60) end
        return frame:GetAlpha()
    end
end

local function quietFade(P)
    T.truthy(P.SetFade("fade", "alpha", 0.25))
    T.truthy(P.SetFade("fade", "delay", 0))
    T.truthy(P.SetFade("fade", "mouseover", false))
    T.truthy(P.SetFade("fade", "target", false))
end

T.test("player P4b: in float the frame hides out of combat, and a health change wakes it", function()
    local DUI, ns = load()
    local P = ns.Player
    local settle = engine(DUI, P.Frame().frame)
    quietFade(P)
    T.truthy(P.SetFade("fade", "mode", "float"))
    T.eq(settle(), 0.25, "hidden out of combat")
    stub.units.player.health = 600
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(settle(0.1), 1, "a health change wakes it")
    T.eq(settle(), 0.25, "and it floats away after its delay")
end)

T.test("player P4b: in float a health change does not wake the frame during Daylight UI's flight hush", function()
    local DUI, ns = load()
    local P = ns.Player
    local settle = engine(DUI, P.Frame().frame)
    quietFade(P)
    T.truthy(P.SetFade("fade", "mode", "float"))
    local taxi = rawget(_G, "UnitOnTaxi")
    rawset(_G, "UnitOnTaxi", function(u) return u == "player" end)
    local ok, err = pcall(function()
        DUI.DB.General().fadeOnFlight = true
        DUI.Fade.CheckFlight()
        local hushed = settle(5)
        T.truthy(hushed < 0.25, "the flight hush takes it below its faded opacity")
        stub.units.player.health = 600
        stub.FireEvent("UNIT_HEALTH", "player")
        T.truthy(settle(0.1) <= hushed, "a health change keeps it hidden, as Daylight UI's own frame stays")
    end)
    rawset(_G, "UnitOnTaxi", taxi)
    if not ok then error(err, 0) end
end)

T.test("player P4: a repaint keeps the built bars' fill textures, so pieces anchored to them follow the fill", function()
    local _, ns = load()
    local P = ns.Player
    local f = P.Frame()
    local calls = 0
    for _, bar in ipairs({ f.health, f.power }) do
        local set = bar.SetStatusBarTexture
        bar.SetStatusBarTexture = function(...) calls = calls + 1; return set(...) end
    end
    local fill = f.health:GetStatusBarTexture()
    T.truthy(P.Set("health.source", "custom"))
    T.truthy(P.Set("health.material", "Flat"))
    T.truthy(P.Set("health.material", "SoftRelief"))
    T.eq(calls, 0, "no SetStatusBarTexture on a built bar (it froze the anchored pieces in game)")
    T.eq(f.health:GetStatusBarTexture(), fill, "the same fill texture")
    T.eq(fill:GetTexture(), ns.Media.BarFile("SoftRelief"), "the new material's file on it")
end)

T.test("player P4b: the frame's fade area registers paint, wake and whole, float left unset; the bar's has a cap", function()
    local _, ns = load({ on = false })
    local defs = {}
    ns.me.RegisterFade = function(def) defs[def.key] = def; return true end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local d = defs.player
    T.eq(d.scope .. " " .. d.path, "PenUltimateUI instances.player.fade", "the store's fade table")
    T.eq(type(d.paint), "function", "paint: the full-health and full-mana waits")
    T.eq(type(d.wake), "function", "wake")
    T.eq(d.whole, true, "whole")
    T.isnil(d.float, "float unset, as Daylight UI leaves it for the player")
    T.isnil(d.cap, "no cap on the frame's area")
    T.eq(d.frames()[1], ns.Player.Frame().frame)
    local p = defs[ns.Player.POWER_MOVER]
    T.eq(type(p.cap), "function", "the bar's area: cap")
    T.eq(type(p.paint), "function")
    T.eq(p.whole, true)
    T.eq(p.float, false)
end)

T.test("player P4b: without the undocumented fields the frame fades by its mode alone; only float stays hidden", function()
    local DUI, ns = load({ on = false })
    local register = ns.me.RegisterFade
    ns.me.RegisterFade = function(def)
        local copy = {}
        for k, v in pairs(def) do copy[k] = v end
        copy.paint, copy.wake, copy.cap, copy.whole = nil, nil, nil, nil
        return register(copy)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P = ns.Player
    local settle = engine(DUI, P.Frame().frame)
    quietFade(P)
    T.truthy(P.SetFade("fade", "fullHealth", true))
    local want = { ooc = 0.25, never = 1, always = 0.25, combat = 1, float = 0.25 }
    for _, mode in ipairs({ "ooc", "never", "always", "combat", "float" }) do
        T.truthy(P.SetFade("fade", "mode", mode))
        T.eq(settle(), want[mode], mode .. ", the full-health wait ignored")
    end
    stub.units.player.health = 600
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(settle(0.1), 0.25, "float: no wake without the field")
    T.truthy(P.SetFade("fade", "mode", "never"))
    T.eq(settle(), 1, "out of float, nothing stays hidden")
end)

T.test("player P4b: a secret mana change in a fight wakes the combined health-and-mana wait", function()
    local S = stub.Secret
    local _, ns = load({ unit = { mana = 300, maxMana = 500 } })
    local P = ns.Player
    T.truthy(P.SetFade("fade", "fullHealth", true))
    T.truthy(P.SetFade("fade", "fullMana", true))
    stub.EnterCombat()
    stub.units.player.mana, stub.units.player.maxMana = S(320), S(500)
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    stub.Advance(8)
    T.falsy(P.FadeWake(), "secret mana gone quiet past MANA_QUIET")
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    T.truthy(P.FadeWake(), "a secret change wakes it")
    stub.LeaveCombat()
end)

T.test("player P4b: the fade registers with Daylight UI's engine on the store's fade table", function()
    local DUI, ns = load()
    local got
    local _, ns2 = DUI, ns
    T.truthy(ns.Player.Frame().fadeOn, "registered at start")
    local st = ns.Player.Settings()
    T.eq(st.fade.mode, "never", "Daylight UI's player default")
    T.eq(st.fade.target, true)
    T.truthy(ns.Player.ResetPart("fade"))
end)

T.test("player P4b: the P4 replacements adopt once when Daylight UI's row is off its default, by meaning", function()
    local DUI, ns = load({ on = false })
    local function set(path, v) DUI:Set("UnitFrames", "player." .. path, v) end
    set("healthText", "both")
    set("colorHealth", "gradient")
    set("colorPower", "custom")
    set("colorPowerCustom", { 0.2, 0.4, 0.6 })
    set("nameColor", "white")
    set("percentColor", "custom")
    set("percentCustom", { 0.9, 0.1, 0.1 })
    set("powerTextPos", "center")
    set("backHealth", "custom")
    set("backHealthAlpha", 0.5)
    local s = { showName = false }
    ns.Player.AdoptLook(s)
    T.eq(s.healthText, "both")
    T.eq(s["health.source"], "value", "gradient: by health value")
    T.eq(s["power.source"], "custom")
    T.truthy(near3(s["power.custom"], { 0.2, 0.4, 0.6 }))
    T.isnil(s["name.source"], "white adopts nothing")
    T.eq(s["percent.source"], "custom")
    T.eq(s["powerText.align"], "CENTER", "center: the middle placement")
    T.eq(s["missing.alpha"], 0.5)
    T.eq(s.showName, false, "never over a value set here")
    T.truthy(s.lookAdopted)
    set("healthText", "full")
    ns.Player.AdoptLook(s)
    T.eq(s.healthText, "both", "once")
    local s2 = {}
    set("colorHealth", "classGradient")
    ns.Player.AdoptLook(s2)
    T.isnil(s2["health.source"], "a gradient mode adopts nothing (Q-018)")
    T.eq(setting(DUI, "player.healthText"), "full", "Daylight UI untouched")
end)

T.test("player P4b: fonts, the class and custom health sources, the name color, the power text's ends and the back colors adopt by meaning", function()
    local DUI, ns = load({ on = false })
    local function set(path, v) DUI:Set("UnitFrames", "player." .. path, v) end
    set("media.nameFont", "lsm:Arial")
    set("media.healthFont", "expressway")
    set("media.powerFont", "lsm:Roboto")
    set("media.levelFont", "lsm:Lato")
    set("colorHealth", "class")
    set("nameColor", "class")
    set("powerTextPos", "inner")
    set("backHealth", "custom")
    set("backHealthColor", { 0.1, 0.2, 0.3 })
    set("backHealthAlpha", 0.4)
    set("backPower", "custom")
    set("backPowerColor", { 0.4, 0.5, 0.6 })
    set("backPowerAlpha", 0.7)
    local s = {}
    ns.Player.AdoptLook(s)
    T.eq(s["name.font"], "lsm:Arial", "the name's font")
    T.eq(s["amount.font"] .. " " .. s["percent.font"], "expressway expressway", "the health font on both health texts")
    T.eq(s["powerText.font"], "lsm:Roboto")
    T.eq(s["level.font"], "lsm:Lato")
    T.eq(s["health.source"], "class", "class: the class source")
    T.isnil(s["health.custom"], "no custom color outside custom mode")
    T.eq(s["name.source"], "class", "the name in its class color")
    T.isnil(s["powerText.align"], "inner is Daylight UI's default: nothing adopted")
    T.eq(ns.Player.DEFAULTS["powerText.align"], "RIGHT", "and PenUltimate UI's default is the same end placement")
    T.truthy(near3(s["missing.color"], { 0.1, 0.2, 0.3 }), "the missing region's color")
    T.eq(s["missing.alpha"], 0.4)
    T.truthy(near3(s["track.color"], { 0.4, 0.5, 0.6 }), "the track's color")
    T.eq(s["track.alpha"], 0.7)
    set("colorHealth", "custom")
    set("colorHealthCustom", { 0.9, 0.8, 0.7 })
    set("powerTextPos", "outer")
    set("nameColor", "custom")
    set("nameCustom", { 0.3, 0.3, 0.9 })
    local s2 = {}
    ns.Player.AdoptLook(s2)
    T.eq(s2["health.source"], "custom", "custom: the custom source")
    T.truthy(near3(s2["health.custom"], { 0.9, 0.8, 0.7 }), "with its color")
    T.eq(s2["powerText.align"], "LEFT", "outer: the start placement")
    T.eq(s2["name.source"], "custom")
    T.truthy(near3(s2["name.custom"], { 0.3, 0.3, 0.9 }))
end)

T.test("player P4b: material depth is 0 to 100 (unit contract 7), so the field's opacity never passes 1", function()
    local _, ns = load()
    local P = ns.Player
    T.eq(P.SETTINGS["field.depth"].lo .. " " .. P.SETTINGS["field.depth"].hi, "0 100")
    T.truthy(P.Set("field.depth", 110))
    T.eq(P.Settings()["field.depth"], 100, "a deeper value is held at 100")
    T.eq(P.Values(P.Settings()).fieldAlpha, 1)
end)

-- A SharedMedia library for one test: Register, Fetch and List over a table of its own.
local function sharedMedia()
    local media = {}
    local lib = { LOCALE_BIT_western = 1, LOCALE_BIT_ruRU = 2 }
    function lib:Register(kind, name, file)
        media[kind] = media[kind] or {}
        media[kind][name] = file
        return true
    end
    function lib:Fetch(kind, name) return media[kind] and media[kind][name] end
    function lib.RegisterCallback() end
    function lib:List(kind)
        local out = {}
        for name in pairs(media[kind] or {}) do out[#out + 1] = name end
        table.sort(out)
        return out
    end
    function lib:RegisterCallback() end
    return lib
end

T.test("player P4b: back textures adopt as Media.lua reads them, a shared bar as saved and a Daylight UI bar by its shared name", function()
    local lib = sharedMedia()
    local was = rawget(_G, "LibStub")
    local ok, err = pcall(function()
        local DUI, ns = load({ on = false, before = function()
            _G.LibStub = function(name) if name == "LibSharedMedia-3.0" then return lib end end
            lib:Register("statusbar", "Smooth", "Interface\\Smooth")
        end })
        local function set(path, v) DUI:Set("UnitFrames", "player." .. path, v) end
        set("media.healthBack", "lsm:Smooth")
        set("media.powerBack", "silk")
        local s = {}
        ns.Player.AdoptLook(s)
        T.eq(s["missing.texture"], "lsm:Smooth", "a shared pick kept as saved")
        T.eq(s["track.texture"], "lsm:DaylightUI Silk", "Daylight UI's own fill by the name it registers")
        T.eq(ns.Media.BarFile(s["missing.texture"]), "Interface\\Smooth", "the shared bar draws")
        T.eq(ns.Media.BarFile(s["track.texture"]), DUI.MEDIA .. "bar-silk.tga", "Daylight UI's silk draws")
        set("media.healthBack", "daylight")
        set("media.powerBack", "lsm:Smooth")
        local s2 = {}
        ns.Player.AdoptLook(s2)
        T.isnil(s2["missing.texture"], "Daylight UI's own backing adopts nothing")
        T.eq(s2["track.texture"], "lsm:Smooth")
        T.isnil(ns.Player.DaylightBar("lsm:"), "an empty shared name adopts nothing")
    end)
    _G.LibStub = was
    if not ok then error(err, 0) end
end)

-- The client throws on == nil and ~= nil against a secret value, and the fake game cannot trap
-- that, so the source is scanned, as Daylight UI's tests/test_secrets.lua (v2.8.3) scans
-- CastBar.lua. Player.lua reads health, power, names, levels and curve answers that may be
-- secret, so it compares with nil only through type(x), as UnitFrames.lua's UF.Heals does.
T.test("player: Player.lua compares a value with nil only through type()", function()
    local path = require("pu_harness").ROOT .. "UnitFrames/Player.lua"
    local bad, i = {}, 0
    for line in io.lines(path) do
        i = i + 1
        if line:find("== nil", 1, true) or line:find("~= nil", 1, true) then bad[#bad + 1] = ("%d: %s"):format(i, line) end
    end
    T.eq(table.concat(bad, "\n"), "", "bare nil comparisons in Player.lua")
end)

T.test("player P4b: no illumination key; the level and an extra text", function()
    local _, ns = load({ unit = { level = 60 } })
    local P = ns.Player
    for key in pairs(P.SETTINGS) do T.falsy(key:lower():find("illumin") or key:lower():find("light%."), key) end
    local fs = P.Frame().level
    T.falsy(fs:IsShown(), "off by default, as Daylight UI's")
    T.truthy(P.Set("showLevel", true))
    T.eq(stub.Text(fs), "60")
    T.truthy(P.Set("levelColor", "class"))
    local r = fs:GetTextColor()
    local mage = ns.Style.ClassColor("MAGE")
    T.near(r, mage[1] + (1 - mage[1]) * 0.3, 1e-6)
    T.truthy(P.Set("t1.show", true))
    T.truthy(P.Set("t1.kind", "name"))
    T.truthy(P.Set("t1.kind2", "level"))
    T.truthy(P.Set("t1.sep", "dash"))
    local text = stub.Text(P.Frame().extra[1]):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    T.eq(text, "Pinno - 60")
end)

T.test("player P4b: a hidden power bar takes no room", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("showPower", false))
    T.falsy(f.power:IsShown())
    T.eq(f.px.total, f.px.H)
    T.eq(items(f, "power"), "", "no power border")
end)

-- == P4b continued: detached power, its own fade, the heal looks, the buff border glow ==

T.test("player P4b: detaching and reattaching power leave the frame's size and the body in place", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local w, h = f.frame:GetSize()
    local top = select(5, f.health:GetPoint(1))
    local inset = 0
    local setInsets = f.frame.SetHitRectInsets
    f.frame.SetHitRectInsets = function(self, l, r, t, b) inset = b; return setInsets(self, l, r, t, b) end
    T.truthy(P.Set("powerAt", "free"))
    local w2, h2 = f.frame:GetSize()
    T.eq(w2 .. "x" .. h2, w .. "x" .. h, "the frame keeps the attached height, as Daylight UI's does")
    T.eq(select(5, f.health:GetPoint(1)), top, "the body's top stays")
    T.truthy(inset > 0, "the empty strip below the body takes no clicks")
    T.truthy(P.Set("powerAt", "inside"))
    local w3, h3 = f.frame:GetSize()
    T.eq(w3 .. "x" .. h3, w .. "x" .. h, "reattached: the same size")
    T.eq(inset, 0, "the whole frame clicks again")
end)

T.test("player P4b: a grip release with power detached keeps the stored height", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("powerAt", "free"))
    local s = ns.Layout.Peek("player")
    local h = s.h
    f.grip:GetScript("OnMouseUp")(f.grip)
    T.near(s.h, h, 1e-6, "no growth by the gap and power height")
    T.truthy(P.Set("powerAt", "inside"))
    f.grip:GetScript("OnMouseUp")(f.grip)
    T.near(s.h, h, 1e-6, "attached, the same")
end)

T.test("player P4b: detached power takes its own mover and width, draws no signature, and keeps its values", function()
    local DUI, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local H = f.px.H
    T.truthy(P.Set("powerWidth", 200))
    T.truthy(P.Set("powerAt", "free"))
    local h = f.powerHolder
    T.truthy(h and h:IsShown(), "the bar's own holder shows")
    T.eq(f.power:GetParent(), h, "the power bar on it")
    T.eq(f.text.powerText:GetParent(), f.powerLayer, "its value text too")
    T.eq(f.px.total, H, "the frame keeps only the health")
    T.truthy(DUI.Movers.Get(ns.Layout.MoverKey(P.POWER_MOVER)), "its own PenUltimate UI mover")
    local own = {}
    for _, it in ipairs(f.list) do
        if it.host == "player:power" then own[#own + 1] = ("%s %d,%d,%d,%d"):format(it.key, it.x, it.y, it.w, it.h) end
    end
    table.sort(own)
    T.eq(table.concat(own, ";"), "player:powerBottom 0,13,240,1;player:powerLeft 0,1,1,12;player:powerRight 239,1,1,12;"
        .. "player:powerTop 0,0,240,1", "the power border on the holder at 200 units")
    for _, it in ipairs(f.list) do
        T.falsy(it.host == "player:power" and it.key:find("signature"), "no signature on the detached bar (Q-027)")
    end
    local home = rawget(ns.Layout.Peek("player"), "powerHome")
    T.truthy(type(home) == "table", "its first spot adopted once")
    T.truthy(P.Set("powerAt", "inside"))
    T.eq(f.power:GetParent(), f.frame, "back on the frame")
    T.falsy(h:IsShown(), "the holder hidden")
    T.truthy(f.px.total > H, "the frame holds the bar again")
    T.eq(P.Settings().powerWidth, 200, "re-attaching keeps its width")
    T.eq(rawget(ns.Layout.Peek("player"), "powerHome"), home, "and its spot")
    T.truthy(P.Set("powerAt", "free"))
    T.truthy(P.ResetPart("position"))
    T.eq(P.Settings().powerAt, "inside", "Reset position puts it back inside")
    T.eq(P.Settings().powerWidth, 200, "and keeps its width")
end)

T.test("player P4b: detached power waits for the fight's end to move", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    stub.EnterCombat()
    T.truthy(P.Set("powerAt", "free"))
    T.eq(f.power:GetParent(), f.frame, "held in a fight")
    stub.LeaveCombat()
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(f.power:GetParent(), f.powerHolder, "moved at the fight's end")
end)

T.test("player P4b: the detached bar fades with the frame, or alone with its empty and full waits in mode never", function()
    local _, ns = load({ on = false, unit = { mana = 0, maxMana = 500, power = 0, maxPower = 500 } })
    local defs = {}
    ns.me.RegisterFade = function(def) defs[def.key] = def; return true end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P, f = ns.Player, ns.Player.Frame()
    local main, power = defs.player, defs[P.POWER_MOVER]
    T.truthy(main and power, "both areas registered")
    T.eq(power.float, false, "the bar's own area never floats")
    T.eq(power.path, "instances.player.powerFade")
    T.truthy(P.Set("powerAt", "free"))
    local h = f.powerHolder
    T.eq(main.frames()[2], h, "attached to the frame's fade")
    T.isnil(power.frames()[1])
    T.truthy(P.Set("powerOwnFade", true))
    T.isnil(main.frames()[2], "its own fade takes it out of the frame's")
    T.eq(power.frames()[1], h)
    T.isnil(power.cap(), "no end wait set: no cap")
    T.truthy(P.SetFade("powerFade", "empty", true))
    T.truthy(P.SetFade("powerFade", "alpha", 0.2))
    T.isnil(power.cap(), "empty, but not yet its delay")
    stub.Advance(5)
    T.eq(power.cap(), 0.2, "empty past the delay: the faded opacity, mode never")
    stub.units.player.power = 250
    T.isnil(power.cap(), "between the ends: shown")
    T.eq(P.PowerPaint(h, 0.4), 0.4, "plain power paints the fade's alpha")
    T.truthy(P.Set("powerOwnFade", false))
    T.isnil(power.cap(), "back with the frame: no cap")
end)

T.test("player P4b: a fade that asks about a frame that is off saves no settings for it", function()
    local _, ns = load({ on = false })
    local defs = {}
    ns.me.RegisterFade = function(def) defs[def.key] = def; return true end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    ns.Layout.Drop("player")
    T.isnil(defs[ns.Player.POWER_MOVER].cap())
    T.isnil((ns.Layout.Peek("player")))
end)

T.test("player P4b: the detached bar's own fade fades it at the full end too, in mode never", function()
    local _, ns = load({ on = false, unit = { mana = 500, maxMana = 500, power = 500, maxPower = 500 } })
    local defs = {}
    ns.me.RegisterFade = function(def) defs[def.key] = def; return true end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P = ns.Player
    local power = defs[P.POWER_MOVER]
    T.truthy(P.Set("powerAt", "free"))
    T.truthy(P.Set("powerOwnFade", true))
    T.truthy(P.SetFade("powerFade", "alpha", 0.2))
    T.truthy(P.SetFade("powerFade", "empty", true))
    stub.Advance(5)
    T.isnil(power.cap(), "full, but only the empty end asked")
    T.truthy(P.SetFade("powerFade", "full", true))
    T.isnil(power.cap(), "full, but not yet its delay")
    stub.Advance(5)
    T.eq(power.cap(), 0.2, "full past the delay: the faded opacity, mode never")
    stub.units.player.power = 250
    T.isnil(power.cap(), "between the ends: shown")
end)

T.test("player P4b: secret power at an end leaves the bar's alpha to the game's curve", function()
    local S = stub.Secret
    _G.C_CurveUtil = { CreateCurve = function()
        local c = { points = {} }
        function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
        function c:SetType() end
        return c
    end }
    local was = _G.UnitPowerPercent
    local asked
    _G.UnitPowerPercent = function(u, kind, scaled, curve)
        if type(curve) == "table" then
            asked = curve
            return S(curve.points[1][2])
        end
        return was(u, kind, scaled, curve)
    end
    local ok, err = pcall(function()
        local _, ns = load({ unit = { mana = 0, maxMana = 500, power = 0, maxPower = 500 } })
        local P, f = ns.Player, ns.Player.Frame()
        T.truthy(P.Set("powerAt", "free"))
        T.truthy(P.Set("powerOwnFade", true))
        T.truthy(P.SetFade("powerFade", "empty", true))
        stub.EnterCombat()
        stub.units.player.power, stub.units.player.maxPower = S(0), S(500)
        stub.Advance(10)
        T.eq(P.PowerCap(), 0, "secret power gone quiet past its delay")
        local a = P.PowerPaint(f.powerHolder, 0)
        T.truthy(issecretvalue(a), "the curve's answer")
        T.eq(asked.points[1][2], 0, "faded at the empty end")
        T.eq(asked.points[2][2], 1, "the bar's opacity between the ends")
        stub.LeaveCombat()
    end)
    _G.C_CurveUtil, _G.UnitPowerPercent = nil, was
    if not ok then error(err, 0) end
end)

T.test("player P4b: detached power and its fade adopt once from Daylight UI's rows", function()
    local DUI, ns = load({ on = false })
    local function set(path, v) DUI:Set("UnitFrames", "player." .. path, v) end
    set("powerAt", "free")
    set("powerWidth", 150)
    set("powerOwnFade", true)
    set("powerFade.empty", true)
    local s = {}
    ns.Player.AdoptLook(s)
    T.eq(s.powerAt, "free")
    T.eq(s.powerWidth, 150)
    T.eq(s.powerOwnFade, true)
    T.eq(s.powerFade.empty, true)
    T.eq(s.powerFade.mode, "never", "the rest of its fade at PenUltimate UI's defaults")
    T.eq(setting(DUI, "player.powerAt"), "free", "Daylight UI untouched")
end)

T.test("player P4b: the glow look clears the heal's block, lays its fit bars and gate, and turns gold on an overheal", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.isnil(f.predict.lookParts, "nothing made until a look is picked")
    T.truthy(P.Set("predict.look", "glow"))
    local k = f.predict.lookParts
    T.eq(k.look, "glow")
    T.truthy(k.fit:IsShown() and k.lineGate:IsShown() and k.glowGate:IsShown())
    T.falsy(k.fitOther:IsShown(), "one fit bar unless your heals are apart")
    local _, _, _, a = f.predict.heals:GetStatusBarColor()
    T.eq(a, 0, "the heal's own block is clear under the glow")
    T.eq(select(2, k.fit:GetPoint(1)), f.health:GetStatusBarTexture(), "the fit bar starts at the health's edge")
    P.Production.FeedLook(k, 1000, 120, 0, 120, false)
    T.eq(k.fit:GetValue(), 120)
    T.eq(k.lineGate:GetValue(), 120)
    T.falsy(k.spill:IsShown(), "no overheal known: no spill")
    ns.Render.HealTip(k, true)
    T.truthy(k.spill:IsShown(), "an overheal spills")
    T.truthy(P.Set("predict.look", "flat"))
    T.falsy(k.fit:IsShown() or k.lineGate:IsShown(), "flat puts the look away")
    local _, _, _, b = f.predict.heals:GetStatusBarColor()
    T.eq(b, ns.Style.PREDICTION.healsAlpha, "the block back")
end)

T.test("player P4b: the glow look stops at full health while the health still glides, and a heal that fits shows no gold", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("predict.look", "glow"))
    local k = f.predict.lookParts

    -- How far past the health bar's right end the first frame that cuts t lets it show, or nil.

    local function reach(t)
        local c = t:GetParent()
        while c and c ~= f.frame do
            if c:DoesClipChildren() then
                local p, to, at, x = c:GetPoint(2)
                T.truthy(p == "BOTTOMRIGHT" and to == f.health and at == "BOTTOMRIGHT", "it ends with the health bar")
                return x
            end
            c = c:GetParent()
        end
    end
    for what, t in pairs({ fade = k.fit.fade, others = k.fitOther.fade, line = k.line }) do T.eq(reach(t), 0, what) end
    T.eq(reach(k.glow), ns.Style.HEAL_LOOK.glow.ahead, "the tip keeps its reach")
    T.isnil(reach(k.spill), "an overheal runs past the end")

    -- The client draws a gradient at its colors' own alpha.

    k.spill.SetAlphaFromBoolean = function() end
    ns.Render.HealTip(k, false)
    T.eq(k.spill:GetParent():GetAlpha(), 0, "fits: no gold")
    ns.Render.HealTip(k, true)
    T.eq(k.spill:GetParent():GetAlpha(), 1, "overheals: gold")
    T.truthy(P.Set("predict.look", "flow"))
    T.isnil(reach(k.line), "Flow's line runs past it")
end)

T.test("player P4b: the flow look plays its template's motion, and draws still with motion off or no template", function()
    local _, ns = load()
    ns.API.MotionOn = function() return true end
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("predict.look", "flow"))
    local k = f.predict.lookParts
    local t = k.arrows
    T.truthy(t:IsShown(), "the arrows over the heal")
    T.truthy(t:GetHorizTile(), "tiled along the fill")
    local g = t.drift
    T.truthy(g, "the drift from PenUltimate UI's Motion.xml")
    local anim = g:GetAnimations()
    T.eq(anim:GetObjectType(), "TextureCoordTranslation")
    T.eq(anim:GetOffset(), -1, "one tile a loop")
    T.near(anim:GetDuration(), 64 / 16.7, 1e-9, "a tile in tile / speed seconds")
    T.eq(g:GetLooping(), "REPEAT")
    T.truthy(g:IsPlaying(), "the game animates it")
    local _, _, _, a = f.predict.heals:GetStatusBarColor()
    T.eq(a, ns.Style.HEAL_LOOK.flow.base, "the block dim under the arrows")
    ns.API.MotionOn = function() return false end
    P.DriveLook()
    T.falsy(g:IsPlaying(), "motion off: still")
    local _, ns2 = load()
    ns2.Render.DRIFT = "PenUltimateUINoSuchTemplate"
    T.truthy(ns2.Player.Set("predict.look", "flow"))
    local k2 = ns2.Player.Frame().predict.lookParts
    T.isnil(k2.arrows.drift, "no template: no motion")
    T.truthy(k2.arrows:IsShown(), "the arrows still drawn")
end)

T.test("player P4b: the heal look follows Daylight UI's colors.healStyle until the instance picks one", function()
    local DUI, ns = load()
    local f = ns.Player.Frame()
    DUI:Set("UnitFrames", "colors.healStyle", "glow")
    T.eq(f.predict.look, "glow", "Daylight UI's look by default")
    T.truthy(ns.Player.Set("predict.look", "flat"))
    T.eq(f.predict.look, "flat", "the instance's own")
end)

T.test("player auras: the buff border glow lights a plain buff border in its two ends; off and Light off leave it", function()
    local DUI, ns = load()
    local PA = ns.PlayerAuras
    local st = { ["auras.glowPart"] = "soft", ["auras.glowColor"] = "custom2", ["auras.glowCustom"] = { 1, 0, 0 },
        ["auras.glowCustom2"] = { 0, 0, 1 } }
    local lit = PA.GlowEnds(st)
    T.truthy(near3(lit[1], { 1, 0, 0 }) and near3(lit[2], { 0, 0, 1 }), "the part's own two ends")
    st["auras.glowPart"] = "off"
    T.isnil(PA.GlowEnds(st), "off")
    st["auras.glowPart"] = "general"
    T.isnil(PA.GlowEnds(st), "General's glow is off by default")
    DUI:Set("general", "glow", "soft")
    DUI:Set("general", "glowColor", "custom")
    DUI:Set("general", "glowCustom", { 0, 1, 0 })
    lit = PA.GlowEnds(st)
    T.truthy(lit and near3(lit[1], { 0, 1, 0 }), "General's glow in General's color")
    DUI:Set("general", "glowLit", false)
    T.isnil(PA.GlowEnds(st), "Light the border off")
    local btn = CreateFrame("Button", nil, UIParent)
    btn:SetSize(24, 21)
    local parts = ns.Render.AuraParts(btn, { w = 24, h = 21, timeSize = 10, countSize = 9, buff = true })
    ns.Render.AuraBorder(btn, parts, { px = 2, edge = { 0, 0, 0 }, alpha = 1, lit = { { 1, 0, 0 }, { 0, 0, 1 } } })
    T.truthy(near3({ parts.outline[3]:GetVertexColor() }, { 1, 0, 0 }), "the left side in the first end")
    T.truthy(near3({ parts.outline[4]:GetVertexColor() }, { 0, 0, 1 }), "the right side in the second")
    T.eq(ns.Player.KIND["auras.glowPart"], "appearance", "Reset to Preset puts the glow back")
end)

-- == Textures (ledger 1.9bo): every material and bar offered; the picked file reaches its texture ==

local function appearanceControl(ns, label)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.label and T.label(c) == label then return c end
        end
    end
end

T.test("player textures: each picker lists every PenUltimate UI material and every SharedMedia bar, health's curated three first", function()
    local ok, err = pcall(function()
        local _, ns = load({ before = function()
            _G.LibStub = function(name)
                if name ~= "LibSharedMedia-3.0" then return nil end
                local lib = { LOCALE_BIT_western = 128, LOCALE_BIT_ruRU = 2 }
                function lib:Fetch(kind, n) return kind == "statusbar" and "Interface\\" .. n or nil end
                function lib:List(kind) return kind == "statusbar" and { "Smooth", "Wide" } or {} end
                function lib:Register() return true end
                function lib:RegisterCallback() end
                return lib
            end
        end })
        local want = {}
        for _, c in ipairs(ns.Media.BarChoices()) do want[#want + 1] = c[1] end
        T.truthy(#want >= #ns.Media.MATERIALS + 2, "materials and both bars")
        for _, label in ipairs({ "Health material", "Health background texture", "Power texture", "Power track texture" }) do
            local c = appearanceControl(ns, label)
            T.truthy(c, label .. " is on the page")
            local got = {}
            for _, ch in ipairs(c.o.choices()) do got[ch[1]] = true end
            for _, key in ipairs(want) do T.truthy(got[key], label .. " offers " .. key) end
        end
        local health = appearanceControl(ns, "Health material").o.choices()
        T.eq(health[1][1] .. " " .. health[2][1] .. " " .. health[3][1], "Porcelain SoftRelief Flat", "curated first")
        local missing = appearanceControl(ns, "Health background texture").o.choices()
        for _, ch in ipairs(missing) do
            if ch[1] == "Porcelain" then T.eq(ch[3], ns.Media.Backs.Porcelain, "Porcelain previews its background field") end
        end
        ns.Workspace.Close()
    end)
    _G.LibStub = nil
    if not ok then error(err, 0) end
end)

T.test("player textures: a picked material or bar reaches the health fill, the missing region and the power track", function()
    local _, ns = load()
    local P, M, f = ns.Player, ns.Media, ns.Player.Frame()
    T.eq(f.health:GetStatusBarTexture():GetTexture(), M.Bars.Porcelain, "default health material")
    T.eq(f.health.back:GetTexture(), M.WHITE, "default missing region is flat")
    T.eq(f.power.back:GetTexture(), M.WHITE, "default track is flat")
    T.truthy(P.Set("health.material", "Glass"))
    T.eq(f.health:GetStatusBarTexture():GetTexture(), M.Bars.Glass, "Glass on health")
    T.truthy(P.Set("missing.texture", "Porcelain"))
    T.eq(f.health.back:GetTexture(), M.Backs.Porcelain, "Porcelain's background field under the missing region")
    T.truthy(P.Set("missing.texture", "Inlay"))
    T.eq(f.health.back:GetTexture(), M.Bars.Inlay, "a material's own file")
    T.truthy(P.Set("track.texture", "Porcelain"))
    T.eq(f.power.back:GetTexture(), M.Backs.Porcelain, "Porcelain's background field under the track")
    T.truthy(P.Reset("missing.texture"))
    T.truthy(P.Reset("track.texture"))
    T.truthy(P.Reset("health.material"))
    T.eq(f.health.back:GetTexture(), M.WHITE, "reset: flat again")
    T.eq(f.power.back:GetTexture(), M.WHITE, "reset: flat again")
    T.eq(f.health:GetStatusBarTexture():GetTexture(), M.Bars.Porcelain, "reset: Porcelain again")
end)

T.test("player textures: power.texture puts a file under the fill's stops, Flat keeps the flat pieces, every construction tints it", function()
    local _, ns = load()
    local P, M, f = ns.Player, ns.Media, ns.Player.Frame()
    T.eq(P.DEFAULTS["power.texture"], "Flat", "the default")
    T.eq(f.power.onFill.stopsTop:GetTexture(), M.WHITE, "flat pieces by default")
    T.eq(f.power.onFill.stopsLow:GetTexture(), M.WHITE)
    for _, build in ipairs({ "C", "A", "Flat" }) do
        T.truthy(P.Set("power.build", build))
        T.truthy(P.Set("power.texture", "SoftRelief"))
        T.eq(f.power.onFill.stopsTop:GetTexture(), M.Bars.SoftRelief, build .. ": the file on the top piece")
        T.eq(f.power.onFill.stopsLow:GetTexture(), M.Bars.SoftRelief, build .. ": the file on the low piece")
        local g = f.power.onFill.stopsTop.__gradient
        T.truthy(g == nil or g[1] == "VERTICAL", build .. ": still tinted by the construction's gradient")
    end
    T.truthy(P.Reset("power.texture"))
    T.truthy(P.Reset("power.build"))
    T.eq(f.power.onFill.stopsTop:GetTexture(), M.WHITE, "reset: flat pieces")
end)
