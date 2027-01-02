local stub = require("stub")
local W = require("player_world")
local player, load, setting, shown = W.player, W.load, W.setting, W.shown

-- PenUltimate UI's player frame (PenUltimateUI/UnitFrames/Player.lua) on the real pinned Daylight UI unit frames:
-- shipped off; the Developer Studio's switch takes the stand-in at enable and gives Daylight
-- UI's frame back; the secure button and its click-casting; combat waits; first adoption; the
-- approved health and power construction (unit contract 4.1 to 4.5, timing-power 4.5) drawn
-- from the game's values through setters only, secret values included.

-- == Lifecycle (P1) ==

T.test("player: ships off; nothing is taken and Daylight UI's frame stays the player's", function()
    local DUI, ns = load({ on = false })
    T.eq(ns.mod.db.player.enabled, false, "the module's default")
    T.falsy(ns.Player.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("player"))
    T.eq(setting(DUI, "player.enabled"), true)
    T.isnil(ns.Player.Frame(), "no frame built")
end)

T.test("player: the switch takes the stand-in and Daylight UI's frame turns off", function()
    local DUI, ns = load()
    T.truthy(ns.Player.StoodIn(), "held")
    T.truthy(DUI.APIReport.StoodIn("player"), "Daylight UI records PenUltimate UI standing in")
    T.eq(setting(DUI, "player.enabled"), false, "Daylight UI's frame is off")
    T.truthy(shown(ns), "PenUltimate UI's frame shows")
end)

T.test("player: a secure unit button that targets, opens the menu and pings", function()
    local _, ns = load()
    local b = ns.Player.Frame().frame
    T.truthy(b:IsProtected(), "protected")
    T.eq(b:GetAttribute("unit"), "player")
    T.eq(b:GetAttribute("*type1"), "target")
    T.eq(b:GetAttribute("*type2"), "togglemenu")
    T.eq(b:GetAttribute("ping-receiver"), true, "the game's ping template")
end)

T.test("player: click-casting goes on the button and comes off when the frame is let go", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    T.truthy(f.clickCast, "me.ClickCast took the button")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.isnil(f.clickCast, "released")
end)

T.test("player A4: a preview or lab frame takes no stand-in and no bindings", function()
    local DUI, ns = load({ on = false })
    local calls = 0
    local real = ns.me.ClickCast
    ns.me.ClickCast = function(...) calls = calls + 1 return real(...) end
    local inst = ns.Player.New({ key = "player.a4", store = function() return {} end, events = false })
    local f = inst.Start(UIParent)
    T.truthy(f.frame:IsShown(), "it draws")
    T.eq(calls, 0, "no click-cast registration")
    T.isnil(f.clickCast)
    T.falsy(DUI.APIReport.StoodIn("player"))
    T.eq(setting(DUI, "player.enabled"), true)
    T.eq(ns.mod.db.player.enabled, false, "and the module stays off")
    inst.Stop()
end)

T.test("player: off gives Daylight UI's frame back at once, and on again takes it", function()
    local DUI, ns = load()
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.falsy(ns.Player.StoodIn())
    T.falsy(shown(ns))
    T.eq(setting(DUI, "player.enabled"), true, "the player's value back")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "taken again without a reload")
end)

T.test("player: PenUltimate UI's Enabled off gives Daylight UI's frame back", function()
    local DUI, ns = load()
    ns.mod.db.enabled = false
    ns.Player.Apply()
    T.falsy(ns.Player.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("player"))
    T.eq(setting(DUI, "player.enabled"), true)
    T.falsy(shown(ns))
end)

T.test("player: a frame the player had off in Daylight UI stays off and nothing is held", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "player.enabled", false)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.falsy(ns.Player.StoodIn())
    T.falsy(shown(ns))
    T.eq(setting(DUI, "player.enabled"), false, "as the player left it")
end)

T.test("player: the player switching Daylight UI's frame back on ends PenUltimate UI's until it is given back", function()
    local DUI, ns = load()
    T.truthy(ns.me.SetSetting("UnitFrames", "player.enabled", true), "the player's own switch")
    T.falsy(ns.Player.StoodIn(), "yielded")
    T.falsy(shown(ns))
    ns.Player.Apply()
    T.falsy(ns.Player.StoodIn(), "not taken again while yielded")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn(), "taken after the module's give")
    T.eq(setting(DUI, "player.enabled"), false)
end)

T.test("player: taking, giving back and laying out in a fight wait for its end", function()
    local DUI, ns = load({ on = false })
    stub.secure = true
    stub.EnterCombat()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.falsy(ns.Player.StoodIn(), "not taken in the fight")
    T.eq(setting(DUI, "player.enabled"), true, "Daylight UI's frame stays")
    T.truthy((ns.Player.Pending()), "waits")
    stub.LeaveCombat()
    T.truthy(ns.Player.StoodIn() and shown(ns), "taken when the fight ends")

    stub.EnterCombat()
    T.truthy(ns.Player.Set("w", 200), "a size change in the fight is stored")
    local _, layout = ns.Player.Pending()
    T.truthy(layout, "its layout waits")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "giving back waits too")
    stub.LeaveCombat()
    T.falsy(ns.Player.StoodIn())
    T.falsy(shown(ns))
    T.eq(setting(DUI, "player.enabled"), true)
    stub.secure = false
end)

T.test("player: health and power update in a fight", function()
    local _, ns = load()
    stub.secure = true
    stub.EnterCombat()
    stub.units.player.health = 250
    stub.units.player.mana = 100
    stub.FireEvent("UNIT_HEALTH", "player")
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    local f = ns.Player.Frame()
    T.eq(stub.Plain(f.health:GetValue()), 250)
    T.eq(stub.Plain(f.power:GetValue()), 100)
    stub.LeaveCombat()
    stub.secure = false
end)

T.test("player: its mover handle shows only while the frame is PenUltimate UI's", function()
    local DUI, ns = load()
    local key = ns.Layout.MoverKey(ns.Player.KEY)
    T.truthy(DUI.Movers.InUse(key))
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.falsy(DUI.Movers.InUse(key))
end)

-- == First adoption ==

T.test("player: an untouched profile keeps the approved 348 x 40 + 2 + 14 composition", function()
    local _, ns = load()
    local st = ns.Player.Settings()
    T.near(st.w, 290, 1e-9, "348 reference px in units")
    T.near(st.h, 40 / 1.2, 1e-9)
    T.near(st.gap, 2 / 1.2, 1e-9)
    T.near(st.powerHeight, 14 / 1.2, 1e-9)
    local s = ns.Layout.Peek("player")
    T.isnil(rawget(s, "w"), "followed, not stored")
    T.isnil(rawget(s, "powerHeight"))
end)

-- == First adoption keeps false and zero (A3; visual report F1) ==

-- Raw keys and plain values of a table, for a before and after comparison.
local function snapshot(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return "seen" end
    seen[v] = true
    local out = {}
    for k, x in next, v do out[tostring(k)] = snapshot(x, seen) end
    return out
end

-- Daylight UI's fade rows of path, set to values that all differ from PenUltimate UI's defaults
-- (never, 0, 4.5, on, on): a mode, a share, a zero, and two switches off.
local function customFade(DUI, path)
    DUI:Set("UnitFrames", path .. ".fade.mode", "always")
    DUI:Set("UnitFrames", path .. ".fade.alpha", 0.25)
    DUI:Set("UnitFrames", path .. ".fade.delay", 2)
    DUI:Set("UnitFrames", path .. ".fade.mouseover", false)
    DUI:Set("UnitFrames", path .. ".fade.target", false)
end

local function adopted(fade, what)
    T.eq(fade.mode, "always", what .. ": mode")
    T.eq(fade.alpha, 0.25, what .. ": alpha")
    T.eq(fade.delay, 2, what .. ": delay")
    T.eq(fade.mouseover, false, what .. ": a switch that is off stays off")
    T.eq(fade.target, false, what .. ": and so does the second")
    T.eq(fade.targetEnemy, false, what .. ": a row on its default keeps PenUltimate UI's default")
end

for _, point in ipairs({ false, true }) do
    local with = point and "with a saved mover point" or "without a saved mover point"
    T.test("player A3: a fresh store records every customized fade row for Porcelain, " .. with, function()
        local DUI, ns = load({ on = false, bare = true })
        customFade(DUI, "player")
        DUI:Set("UnitFrames", "player.showName", false)
        DUI:Set("UnitFrames", "player.nameLimitLen", 0)
        if point then DUI.DB.Positions()["unitframes.player"] = { 3, 4 } end
        local daylight = snapshot(DUI:GetModule("UnitFrames").db)
        local positions = snapshot(DUI.DB.Positions())

        -- The default body is V2, which takes none of them: they go to Porcelain's record.
        local st = ns.Player.Production.Store()
        adopted(st.adopted.fade, "frame")
        T.eq(st.fade.mode, "never", "V2's own fade")
        T.eq(st.adopted.showName, false, "a switch off is adopted as off")
        T.isnil(rawget(st, "showName"), "and not into the store")
        T.isnil(rawget(st.adopted, "nameLimitLen"), "no limit in Daylight UI adopts no limit")
        if point then
            T.truthy(st.home.x == 3 and st.home.y == 4, "the saved point")
        else
            T.eq(st.home.x, -200, "Daylight UI's default spot")
        end

        T.deq(snapshot(DUI:GetModule("UnitFrames").db), daylight, "Daylight UI's settings are not written")
        T.deq(snapshot(DUI.DB.Positions()), positions, "nor its saved positions")

        -- A second read, and a change in Daylight UI after it, change nothing on either side.
        local first = snapshot(st)
        DUI:Set("UnitFrames", "player.fade.alpha", 0.9)
        daylight = snapshot(DUI:GetModule("UnitFrames").db)
        local again = ns.Player.Production.Store()
        T.deq(snapshot(again), first, "a second read changes nothing")
        T.deq(snapshot(DUI:GetModule("UnitFrames").db), daylight, "and writes nothing")
    end)
end

T.test("player A3: the first spot is computed without filling the store", function()
    local DUI, ns = load({ on = false })
    local s = {}
    ns.Player.Inherit(s)
    T.eq(s.home.x, -200)
    for k in pairs(s) do
        T.truthy(k == "home" or k == "inherited" or k == "sizeRule", "only the spot and the marks are stored, not " .. tostring(k))
    end
end)

T.test("player A3: a fade field the player already holds is kept, and its siblings are still adopted", function()
    local DUI, ns = load({ on = false, bare = true })
    customFade(DUI, "player")
    local s = { fade = { mode = "combat" } }
    ns.Player.AdoptLook(s)
    T.eq(s.fade.mode, "combat", "the player's own value")
    T.eq(s.fade.alpha, 0.25, "a field the store did not hold is adopted")
    T.eq(s.fade.mouseover, false)
    T.eq(s.fade.delay, 2)
end)

T.test("player A3: detached power records its own fade rows, false and zero included", function()
    local DUI, ns = load({ on = false, bare = true })
    DUI:Set("UnitFrames", "player.powerFade.mode", "always")
    DUI:Set("UnitFrames", "player.powerFade.alpha", 0.25)
    DUI:Set("UnitFrames", "player.powerFade.opacity", 0)
    DUI:Set("UnitFrames", "player.powerFade.mouseover", false)
    DUI:Set("UnitFrames", "player.powerFade.delay", 0)
    T.truthy(ns.Player.DEFAULTS.powerFade.opacity ~= 0 and ns.Player.DEFAULTS.powerFade.delay ~= 0,
        "the zeros below are not PenUltimate UI's defaults")
    local daylight = snapshot(DUI:GetModule("UnitFrames").db)
    local st = ns.Player.Production.Store()
    local rec = st.adopted.powerFade
    T.eq(rec.mode, "always")
    T.eq(rec.alpha, 0.25)
    T.eq(rec.mouseover, false)
    T.eq(rec.opacity, 0, "a customized zero is adopted as zero")
    T.eq(rec.delay, 0, "and so is a zero delay")
    T.eq(st.powerFade.mode, "never", "V2's own")
    T.deq(snapshot(DUI:GetModule("UnitFrames").db), daylight, "Daylight UI's settings are not written")
end)

T.test("player: first adoption takes customized width, health and power height once, and the spot", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "player.width", 250)
    DUI:Set("UnitFrames", "player.powerHeight", 9)
    DUI:Set("UnitFrames", "player.height", 60)
    DUI.DB.Positions()["unitframes.player"] = { -300, -200 }
    local s = { architecture = "porcelain" }
    ns.Player.Inherit(s)
    T.eq(s.w, 250)
    T.eq(s.powerHeight, 9)
    T.near(s.h, ns.Player.DaylightHealth(), 1e-9)
    T.truthy(s.h < 60 and s.h > 30, "its height less the shell and the inside power")
    T.truthy(s.home.x == -300 and s.home.y == -200, "where Daylight UI's frame stood")
    T.eq(setting(DUI, "player.width"), 250, "Daylight UI's value untouched")
end)

T.test("player: a default Daylight UI height is not adopted and the spot is Daylight UI's default", function()
    local DUI, ns = load({ on = false })
    local s = { architecture = "porcelain" }
    ns.Player.Inherit(s)
    T.isnil(rawget(s, "w"))
    T.isnil(rawget(s, "h"))
    T.isnil(rawget(s, "powerHeight"))
    T.eq(s.home.x, -200)
    local tall = (40 + 2 + 14) / 1.2
    T.near(s.home.y, -UIParent:GetHeight() / 2 + 240 + tall / 2, 1e-6)
    T.eq(setting(DUI, "player.enabled"), true)
end)

-- == Health (P2) ==

T.test("player: the body at 0.64 is 348 x 40, power 14 two px below, and the signature 139 x 2 and 2 x 13", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local g = f.px
    T.eq(g.W, 348)
    T.eq(g.H, 40)
    T.eq(g.y2, 42)
    T.eq(g.P, 14)
    local by = {}
    for _, it in ipairs(f.list) do by[it.key] = it end
    local run, leg = by["player:signature1"], by["player:signature2"]
    T.truthy(run.x == 0 and run.y == 0 and run.w == 139 and run.h == 2, "run (0, 0, 139, 2)")
    T.truthy(leg.x == 0 and leg.y == 2 and leg.w == 2 and leg.h == 11, "the leg below the shared square, 13 in all")
    T.eq(run.alpha, 0.96)
    T.truthy(by["player:borderTop"] and by["player:borderRight"].x == 347, "1 px border on the outer rows")
    T.eq(by["player:borderTop"].alpha, 0.55)
    T.truthy(by["player:powerTop"] and by["player:powerTop"].y == 42, "power border on a 14 px bar")
end)

T.test("player: the body at 0.5333 is 290 x 33 with an 11 px leg", function()
    local _, ns = load()
    stub.SetScreen(5120, 1440, 0.5333)
    ns.Player.Layout()
    local g = ns.Player.Frame().px
    T.eq(g.W, 290)
    T.eq(g.H, 33)
    local leg
    for _, it in ipairs(ns.Player.Frame().list) do
        if it.key == "player:signature2" then leg = it end
    end
    T.eq(leg.y + leg.h, 11)
end)

T.test("player: the health bar takes the game's values through setters, and the text the amount and percent", function()
    local _, ns = load({ unit = { health = 620, maxHealth = 1000, pct = 62 } })
    local f = ns.Player.Frame()
    local lo, hi = f.health:GetMinMaxValues()
    T.eq(lo, 0)
    T.eq(hi, 1000)
    T.eq(stub.Plain(f.health:GetValue()), 620)
    T.eq(stub.Text(f.text.amount), "620")
    T.eq(stub.Text(f.text.percent), "62%")
    T.eq(f.text.name:GetText(), "Pinno")
    T.truthy(f.health:GetStatusBarTexture():IsShown(), "the fill shows")
end)

T.test("player: secret health, power and percent reach only setters", function()
    local S = stub.Secret
    local _, ns = load({ unit = { health = S(400), maxHealth = S(1000), pct = S(40), mana = S(200), maxMana = S(500) } })
    local f = ns.Player.Frame()
    T.truthy(issecretvalue(f.health:GetValue()), "the secret went to SetValue")
    T.truthy(issecretvalue(f.power:GetValue()))
    T.truthy(f.text.percent:IsShown(), "the percent through SetFormattedText")
    stub.FireEvent("UNIT_HEALTH", "player")
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
end)

T.test("player: dead and ghost show no fill and the state word; alive again restores it", function()
    local _, ns = load({ unit = { dead = true, health = 0 } })
    local f = ns.Player.Frame()
    local fill = f.health:GetStatusBarTexture()
    T.falsy(fill:IsShown(), "no fill at f = 0")
    T.falsy(f.health.onFill.under:IsShown(), "no base")
    T.eq(f.text.amount:GetText(), ns.Daylight.Text("DEAD"))
    T.falsy(f.text.percent:IsShown())
    stub.units.player.dead, stub.units.player.ghost, stub.units.player.health = false, true, 1
    stub.FireEvent("PLAYER_DEAD")
    T.eq(stub.Plain(f.health:GetValue()), 0, "a ghost's health reads empty")
    T.eq(f.text.amount:GetText(), ns.Daylight.Text("GHOST"))
    stub.units.player.ghost, stub.units.player.health = false, 500
    stub.FireEvent("PLAYER_UNGHOST")
    T.truthy(fill:IsShown() and f.health.onFill.under:IsShown(), "the fill is back")
    T.eq(stub.Plain(f.health:GetValue()), 500)
end)

T.test("player: feigning death is alive", function()
    local _, ns = load({ unit = { dead = true, feign = true } })
    local state, lifeless = ns.Player.State()
    T.isnil(state)
    T.eq(lifeless, false)
end)

T.test("player: Dark draws no tint; Quiet Class tints the fill in the class color at 14%", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    T.falsy(f.health.onFill.over:IsShown(), "Dark: no tint")
    T.isnil(f.colors.tint)
    T.truthy(ns.Player.Set("preset", "quiet"))
    T.truthy(f.health.onFill.over:IsShown(), "Quiet Class: the tint")
    T.eq(f.colors.tintAlpha, 0.14)
    local mage = ns.Style.ClassColor("MAGE")
    T.eq(f.colors.tint[1], mage[1])
end)

T.test("player: the field is the Porcelain fill at 22 of 255 and depth 35 over #161616", function()
    local _, ns = load()
    local c = ns.Player.Frame().colors
    T.near(c.field[1] * 255, 22, 1e-9)
    T.eq(c.fieldAlpha, 0.35)
    T.eq(ns.Style.ToHex(c.base), "#161616")
    T.eq(ns.Style.ToHex(c.missing), "#050607")
    T.eq(c.missingAlpha, 0.80)
end)

T.test("player: a long name stays whole until a Name length cuts it", function()
    local _, ns = load({ unit = { name = "Abcdefghijklmnopqrstuvwxyz" } })
    T.eq(ns.Player.Frame().text.name:GetText(), "Abcdefghijklmnopqrstuvwxyz")
    ns.Player.Set("nameLimitLen", 23)
    T.eq(ns.Player.Frame().text.name:GetText(), "Abcdefghijklmnopqrstuvw")
    T.eq(ns.Player.Cut("Ääbc", 2), "Ää", "UTF-8 characters count once")
end)

-- == Power (P3) ==

T.test("player: without Daylight UI's power color the bar falls back to the game's", function()
    local DUI, ns = load()
    local keep = DUI.Style.PowerColor
    DUI.Style.PowerColor = nil
    local ok, err = pcall(function()
        local S, found = ns.Player.ResourceBytes("MANA", 0)
        T.eq(found, true)
        T.eq(table.concat(S, ","), "0,0,255", "the game's PowerBarColor")
    end)
    DUI.Style.PowerColor = keep
    if not ok then error(err, 0) end
end)

T.test("player: power takes formula C from Daylight UI's resource color, and the stops follow the fill", function()
    local DUI, ns = load()
    local f = ns.Player.Frame()
    T.eq(f.resource.found, true, "Daylight UI had MANA")
    local S = ns.Style.FloatBytes({ DUI.Style.PowerColor("MANA") })
    T.eq(table.concat(f.resource.bytes, ","), table.concat(S, ","), "Daylight UI's softened mana, as its own bar draws it")
    T.truthy(table.concat(S, ",") ~= "0,0,255", "not the game's pure blue")
    local want = ns.Style.PorcelainStops(S, "C", "dark")
    for i = 1, 3 do
        T.near(f.powerColors.stops[i][1] * 255, want[i][1], 1e-9)
    end
    local p = f.power.onFill
    T.truthy(p.stopsTop:IsShown() and p.stopsLow:IsShown(), "two pieces over the fill")
    T.eq(f.powerColors.fillAlpha, 0.90)
end)

T.test("player: a change of power type recolors the bar", function()
    local DUI, ns = load()
    local f = ns.Player.Frame()
    stub.units.player.powerType, stub.units.player.powerToken = 1, "RAGE"
    stub.units.player.power, stub.units.player.maxPower = 30, 100
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    T.eq(table.concat(f.resource.bytes, ","), table.concat(ns.Style.FloatBytes({ DUI.Style.PowerColor("RAGE") }), ","),
        "Daylight UI's rage")
    T.eq(stub.Plain(f.power:GetValue()), 30)
end)

T.test("player: the power value is off by default and shows end-anchored when turned on", function()
    local _, ns = load()
    local t = ns.Player.Frame().text.power
    T.falsy(t:IsShown(), "curated default off")
    T.truthy(ns.Player.Set("showPowerText", true))
    T.truthy(t:IsShown())
    T.eq(stub.Text(t), "300")
    local size = select(2, t:GetFont())
    T.truthy(ns.Player.Set("powerHeight", 4 / 1.2))
    T.truthy(t:IsShown(), "a 4 px strip still shows it (D14 U3)")
    T.eq(select(2, t:GetFont()), size, "at its set size, past the strip")
end)

-- == Settings and resets ==

T.test("player: size, appearance and component resets put PenUltimate UI's keys back and touch no Daylight UI value", function()
    local DUI, ns = load()
    T.truthy(ns.Player.Set("w", 200))
    T.truthy(ns.Player.Set("preset", "quiet"))
    T.truthy(ns.Player.ResetPart("size"))
    local s = ns.Layout.Peek("player")
    T.isnil(rawget(s, "w"))
    T.eq(rawget(s, "preset"), "quiet", "size leaves appearance")
    T.truthy(ns.Player.Set("border.alpha", 0.3))
    T.truthy(ns.Player.ResetPart("appearance"))
    T.isnil(rawget(s, "border.alpha"), "Reset to Preset puts the look back")
    T.eq(rawget(s, "preset"), "quiet", "and keeps the preset choice (ledger 1.9bj)")
    T.truthy(ns.Player.Set("h", 20))
    ns.Player.ResetPart("component")
    T.isnil(rawget(s, "h"))
    T.isnil(rawget(s, "preset"), "the component reset clears the preset too (product.md 7.4)")
    T.eq(setting(DUI, "player.width"), 187, "Daylight UI's width untouched")
end)

T.test("player: a refused value stores nothing", function()
    local _, ns = load()
    T.falsy(ns.Player.Set("preset", "loud"))
    T.falsy(ns.Player.Set("nope", 1))
    T.eq(ns.Player.Set("w", 99999), true)
    T.eq(ns.Player.Settings().w, ns.Player.SETTINGS.w.hi, "clamped to the engineering bound")
end)

-- == S1: health predictions and ghosts (ledger 1.9av, 1.9aw, 1.9az item 3) ==

local function predict(ns) return ns.Player.Frame().predict end

T.test("player S1: heals and absorbs chain off the fill's edge at the body's width, values through setters", function()
    local _, ns = load({ before = function() stub.HealCalc() end })
    stub.units.player.incoming, stub.units.player.absorbs = 100, 50
    stub.FireEvent("UNIT_HEAL_PREDICTION", "player")
    local f, p = ns.Player.Frame(), predict(ns)
    local _, hi = p.heals:GetMinMaxValues()
    T.eq(hi, 1000)
    T.eq(stub.Plain(p.heals:GetValue()), 100)
    T.eq(stub.Plain(p.absorbs:GetValue()), 50)
    local point, rel, relPoint = p.heals:GetPoint(1)
    T.eq(point, "TOPLEFT")
    T.eq(rel, f.health:GetStatusBarTexture(), "off the fill's edge")
    T.eq(relPoint, "TOPRIGHT")
    local _, rel2 = p.absorbs:GetPoint(1)
    T.eq(rel2, p.heals:GetStatusBarTexture(), "the shield after the heals")
    T.near(p.heals:GetWidth(), ns.Geometry.Px(f.frame, 348), 1e-6, "the body's own width")
    T.truthy(p.heals:IsShown() and p.absorbs:IsShown(), "both on by default")
    local c = ns.Style.PREDICTION
    local r, g, b, a = p.heals:GetStatusBarColor()
    T.truthy(r == c.heals[1] and g == c.heals[2] and b == c.heals[3] and a == c.healsAlpha, "Daylight UI's heal color")
end)

T.test("player S1: an overshield shows over the fill from the frame's end only when the shield overflows", function()
    local _, ns = load({ before = function() stub.HealCalc() end, unit = { health = 950 } })
    stub.units.player.absorbs = 200
    stub.FireEvent("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    local p = predict(ns)
    T.eq(stub.Plain(p.absorbs:GetValue()), 50, "what fits in the missing health")
    T.eq(stub.Plain(p.over:GetValue()), 200, "the whole shield")
    T.eq(p.over:GetAlpha(), 1, "shown: it overflows")
    T.truthy(p.over:GetReverseFill(), "from the frame's end back over the health")
    stub.units.player.absorbs = 20
    stub.FireEvent("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    T.eq(p.over:GetAlpha(), 0, "fits: no overshield")
end)

T.test("player S1: secret heal and absorb amounts reach only the segments' setters", function()
    local S = stub.Secret
    local _, ns = load({ unit = { health = S(400), maxHealth = S(1000) } })
    stub.units.player.incoming, stub.units.player.absorbs = S(80), S(30)
    stub.FireEvent("UNIT_HEAL_PREDICTION", "player")
    local p = predict(ns)
    T.truthy(issecretvalue(p.heals:GetValue()), "the secret went to SetValue")
    T.truthy(issecretvalue(p.absorbs:GetValue()))
    T.eq(p.over:GetAlpha(), 0, "no calculator: no overshield")
end)

T.test("player S1: heal absorbs follow colors.healAbsorbs, back over the fill in Daylight UI's stripes", function()
    local DUI, ns = load({ before = function() stub.HealCalc() end })
    local p = predict(ns)
    T.falsy(p.healAbsorbs:IsShown(), "off by default, as Daylight UI's")
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    T.truthy(p.healAbsorbs:IsShown())
    T.truthy(p.healAbsorbs:GetReverseFill())
    local _, rel, relPoint = p.healAbsorbs:GetPoint(1)
    T.eq(rel, ns.Player.Frame().health:GetStatusBarTexture())
    T.eq(relPoint, "TOPRIGHT", "from the fill's edge")
    T.eq(p.healAbsorbs:GetStatusBarTexture():GetTexture(), DUI.API.Media("exec-stripes.png"), "through public API.Media")
    stub.units.player.healAbsorbs = 70
    stub.FireEvent("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "player")
    T.eq(stub.Plain(p.healAbsorbs:GetValue()), 70)
end)

T.test("player S1: Daylight UI's colors.* rows color the segments, its pinned values otherwise", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "colors.healColor", { 0.1, 0.2, 0.3 })
    local r, g, b = predict(ns).heals:GetStatusBarColor()
    T.truthy(r == 0.1 and g == 0.2 and b == 0.3, "the player's heal color")
    T.truthy(ns.Player.Set("predictHeals", false))
    T.falsy(predict(ns).heals:IsShown(), "PenUltimate UI's switch hides the heals")
end)

T.test("player S1: the health ghost holds the lost part until its wait ends, then drains; nothing waits at rest", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "colors.ghost", "health")
    local f = ns.Player.Frame()
    ns.Player.Refresh()
    local g = f.health.ghost
    T.truthy(g and g.on, "built when the setting is on")
    stub.units.player.health = 400
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(stub.Plain(g.helper:GetValue()), 620, "the helper keeps the value from before the hit")
    T.truthy(g.tex:IsShown())
    T.truthy(ns.Player.GhostBusy(), "a wait runs")
    stub.RunTimers()
    T.eq(stub.Plain(g.helper:GetValue()), 400, "drained to the bar's value")
    T.falsy(ns.Player.GhostBusy(), "nothing waits at rest")
    T.falsy(f.power.ghost, "no power ghost on \"health\"")
end)

T.test("player S1: the power ghost follows colors.ghost \"power\" on power hits", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "colors.ghost", "power")
    local f = ns.Player.Frame()
    ns.Player.Refresh()
    stub.units.player.mana = 100
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    local g = f.power.ghost
    T.eq(stub.Plain(g.helper:GetValue()), 300, "the lost mana shows")
    stub.RunTimers()
    T.eq(stub.Plain(g.helper:GetValue()), 100)
    T.falsy(f.health.ghost and f.health.ghost.on, "no health ghost on \"power\"")
end)

-- == S2: status groups, combat and the PvP countdown (unit contract 4.8; ledger 1.9ax, 1.9ay) ==

T.test("player S2: crown over moon in the portrait lane, skull over sword 2 px right, all 28 px at 0.64", function()
    local _, ns = load({ unit = { leader = true, pvp = true }, before = function() stub.resting = true end })
    stub.EnterCombat()
    local f = ns.Player.Frame()
    local s = f.status
    for _, key in ipairs({ "leader", "rest", "pvp", "combat" }) do T.truthy(s.icons[key]:IsShown(), key .. " shows") end
    -- Physical px from the frame's top left, read from the two points Geometry.At set.
    local px = ns.Geometry.Px(f.frame, 1)
    local function box(t)
        local _, _, _, x1, y1 = t:GetPoint(1)
        local _, _, _, x2, y2 = t:GetPoint(2)
        return x1 / px, -y1 / px, (x2 - x1) / px, (y1 - y2) / px
    end
    local cl, ct, cw = box(s.icons.leader)
    local ml, mt = box(s.icons.rest)
    T.near(cw, 28, 1e-6, "28 px")
    T.near(cl + cw, -2, 1e-6, "2 px left of the frame")
    T.truthy(ct < mt, "the crown on top")
    T.near(ml, cl, 1e-6)
    local pl, pt = box(s.icons.pvp)
    local sl, sT = box(s.icons.combat)
    T.near(pl, 348 + 2, 1e-6, "2 px right of the frame")
    T.near(pt, 0, 1e-6, "the skull at the top")
    T.truthy(sT > pt and sl == pl, "the sword under the skull")
    T.falsy(f.text.layer:IsMouseEnabled(), "the icons take no mouse input")
    stub.LeaveCombat()
    T.falsy(s.icons.combat:IsShown(), "combat ends with the fight")
end)

T.test("player S2: the COMBAT text takes the sword's slot when picked", function()
    local _, ns = load()
    T.truthy(ns.Player.Set("combatStyle", "text"))
    stub.EnterCombat()
    local s = ns.Player.Frame().status
    T.falsy(s.icons.combat:IsShown())
    T.truthy(s.combatText:IsShown() and s.combatBar:IsShown())
    T.eq(s.combatText:GetText(), "COMBAT")
    stub.LeaveCombat()
    T.falsy(s.combatText:IsShown())
end)

T.test("player S2: the PvP countdown reads mm:ss, ticks only while it counts, and skips a secret timer", function()
    local _, ns = load({ unit = { pvp = true } })
    stub.pvpTimer = 137000
    stub.FireEvent("PVP_TIMER_UPDATE")
    local s = ns.Player.Frame().status
    T.eq(s.countdown:GetText(), "02:17")
    T.truthy(ns.Player.PvPTicking(), "a ticker while it counts")
    stub.Advance(140)
    stub.RunTickers()
    T.falsy(ns.Player.PvPTicking(), "stopped when it ran out")
    T.falsy(s.countdown:IsShown())
    stub.pvpTimer = stub.Secret(90000)
    stub.FireEvent("PVP_TIMER_UPDATE")
    T.falsy(ns.Player.PvPTicking(), "a secret timer is skipped")
    stub.pvpTimer = nil
end)

-- == S3: nested druid mana, cost preview, regeneration (ledger 1.9ax item 6, 1.9ay, 1.9az) ==

T.test("player S3: the nested split is 10/1/3 at 14 and 8/1/3 at 12", function()
    local _, ns = load()
    local a, b, c = ns.Player.Nested(14)
    T.truthy(a == 10 and b == 1 and c == 3)
    a, b, c = ns.Player.Nested(12)
    T.truthy(a == 8 and b == 1 and c == 3)
end)

T.test("player S3: a druid's form shift in a fight redraws the nested mana without the layout", function()
    local _, ns = load({ unit = { class = "DRUID" } })
    local f = ns.Player.Frame()
    T.falsy(f.mana:IsShown(), "caster form: mana is the bar")
    stub.secure = true
    stub.EnterCombat()
    stub.units.player.powerType, stub.units.player.powerToken = 3, "ENERGY"
    stub.units.player.power, stub.units.player.maxPower = 60, 100
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    T.truthy(f.mana:IsShown(), "cat form: the nested mana")
    local _, layout = ns.Player.Pending()
    T.falsy(layout, "no layout waits")
    local px = ns.Geometry.Px(f.frame, 1)
    local function span(t)
        local _, _, _, _, y1 = t:GetPoint(1)
        local _, _, _, _, y2 = t:GetPoint(2)
        return -y1 / px, -y2 / px
    end
    local pt, pb = span(f.power)
    local mt, mb = span(f.mana)
    T.near(pb - pt, 10, 1e-6, "primary 10 of 14")
    T.near(mt - pb, 1, 1e-6, "the 1 px separator")
    T.near(mb - mt, 3, 1e-6, "mana 3")
    T.eq(stub.Plain(f.mana:GetValue()), 300)
    stub.LeaveCombat()
    stub.secure = false
end)

T.test("player S3: a cast's cost shows over the fill's end and only its own end clears it", function()
    local _, ns = load()
    stub.spellCosts = stub.spellCosts or {}
    stub.spellCosts[133] = { { type = 0, cost = 40 } }
    local c = ns.Player.Frame().cost
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "guid-1", 133)
    T.truthy(c.bar:IsShown())
    T.eq(stub.Plain(c.bar:GetValue()), 40)
    T.truthy(c.bar:GetReverseFill(), "back over the fill from its end")
    stub.FireEvent("UNIT_SPELLCAST_FAILED", "player", "guid-2", 999)
    T.truthy(c.bar:IsShown(), "another cast's end keeps it")
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "guid-1", 133)
    T.falsy(c.bar:IsShown())
    stub.spellCosts[133] = { { type = 0, cost = stub.Secret(40) } }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "guid-3", 133)
    T.truthy(issecretvalue(c.bar:GetValue()), "a secret cost only reaches the setter")
end)

T.test("player S3: a queued next-swing attack's cost shows and clears with the queue", function()
    local _, ns = load({ unit = { class = "WARRIOR", powerType = 1, powerToken = "RAGE", power = 50, maxPower = 100 } })
    stub.spellCosts = stub.spellCosts or {}
    stub.spellCosts[78] = { { type = 1, cost = 15 } }
    local c = ns.Player.Frame().cost
    stub.swing.current["Heroic Strike"] = true
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
    T.truthy(c.bar:IsShown())
    T.eq(stub.Plain(c.bar:GetValue()), 15)
    stub.swing.current["Heroic Strike"] = nil
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
    T.falsy(c.bar:IsShown())
end)

T.test("player S3: regeneration starts on a mana-costing cast and on measured ticks only, and stops at rest", function()
    local _, ns = load()
    T.truthy(ns.Player.Set("regenSweep", "on"))
    stub.spellCosts = stub.spellCosts or {}
    stub.spellCosts[133], stub.spellCosts[7] = { { type = 0, cost = 40 } }, { { type = 0, cost = 0 } }
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 7)
    T.falsy(ns.Player.RegenBusy(), "a free spell starts nothing")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 133)
    T.truthy(ns.Player.RegenBusy(), "the five seconds run")
    local r = ns.Player.Frame().regen
    T.truthy(r.timer.__timer, "the client animates the mark")
    stub.RunTimers()
    T.falsy(ns.Player.RegenBusy(), "over, and nothing at rest")

    T.truthy(ns.Player.Set("regenTicks", true))
    stub.units.player.mana = 310
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    T.falsy(ns.Player.RegenBusy(), "one gain measures nothing")
    stub.Advance(2)
    stub.units.player.mana = 320
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    T.truthy(ns.Player.RegenBusy(), "a 2 s gap is a tick")
    stub.units.player.mana = 500
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    T.falsy(ns.Player.RegenBusy(), "full mana stops it")
end)

T.test("player S3: a class without mana gets no regeneration", function()
    local _, ns = load({ unit = { class = "ROGUE", powerType = 3, powerToken = "ENERGY", power = 50, maxPower = 100 } })
    T.truthy(ns.Player.Set("regenSweep", "on"))
    stub.spellCosts = stub.spellCosts or {}
    stub.spellCosts[1] = { { type = 0, cost = 10 } }
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1)
    T.falsy(ns.Player.RegenBusy())
end)

-- == S2: the player's aura rows (ledger 1.9bc, 1.9bk; PlayerAuras.lua) ==

local function auras(ns) return ns.PlayerAuras.Set() end

T.test("player auras: both rows on, debuffs one group of at most 8, buffs 5, each in one line", function()
    local _, ns = load()
    local set = auras(ns)
    local d, b = set.debuff, set.buff
    T.truthy(d and b, "two of the game's containers")
    T.eq(d:GetUnit(), "player")
    T.eq(d.__groups.all.filter, "HARMFUL")
    T.eq(d.__groups.all.max, 8, "a true total of 8")
    T.isnil(d.__groups.dispel, "one group")
    T.near(d.__lineSize, 290, 0.02, "as long as the frame, and the hair that keeps its last icon in the line")
    T.eq(b.__groups.all.filter, "HELPFUL")
    T.eq(b.__groups.all.max, 5)
    local btn = d.__groups.all.button
    T.near(btn:GetWidth(), 30, 1e-9, "logical units as Daylight UI stores them")
    T.near(btn:GetHeight(), math.floor(30 * 0.88 + 0.5), 1e-9)
    T.truthy(btn.__dispel, "the debuff edge is the client's to tint")
    T.truthy(ns.Player.Set("auras.maxDebuffs", 20))
    T.eq(d.__groups.all.max, 16, "two rows of eight cap it")
end)

local function overlap(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end

T.test("player auras: stacked at the defaults, paired on one line growing toward each other, never overlapping", function()
    local _, ns = load()
    T.falsy(auras(ns).plan.paired, "one over the other")
    ns.Player.Set("auras.debuffSize", 24)
    ns.Player.Set("auras.debuffPerRow", 4)
    ns.Player.Set("auras.debuffGrow", "left")
    local plan = auras(ns).plan
    T.truthy(plan.paired, "both lines and two gaps fit the frame")
    local boxes = ns.PlayerAuras.Boxes(plan)
    T.falsy(overlap(boxes.buff, boxes.debuff))
    T.truthy(ns.Player.Set("auras.buffPerRow", 12))
    plan = auras(ns).plan
    T.falsy(plan.paired, "too wide: stacked")
    boxes = ns.PlayerAuras.Boxes(plan)
    T.falsy(overlap(boxes.buff, boxes.debuff))
    T.truthy(boxes.buff.y + boxes.buff.h <= boxes.debuff.y, "debuffs nearest the frame")
end)

T.test("player auras: a size change waits for restrictions to lift, then reaches built buttons", function()
    local _, ns = load()
    local d = auras(ns).debuff
    local btn = d.__groups.all.button
    stub.EnterCombat()
    T.truthy(ns.Player.Set("auras.debuffSize", 40))
    T.near(btn:GetWidth(), 30, 1e-9, "locked in the fight")
    stub.LeaveCombat()
    T.near(btn:GetWidth(), 40, 1e-9, "applied when it ends")
    T.eq(d.__groups.all.layout.elementWidth, 40)
end)

T.test("player auras: an aura list edit in Daylight UI reaches the groups' filters", function()
    local DUI, ns = load()
    local b = auras(ns).buff
    DUI:Set("UnitFrames", "auraLists.hidden.spells", "1229451 12345")
    local cand = b.__groups.all.opts.candidateFilters
    T.truthy(cand and cand.excludeSpellIDs and cand.excludeSpellIDs[12345], "the hide list's new spell")
end)

T.test("player: no reverse-filled bar on the player frame wears a field texture", function()
    local _, ns = load({ before = function() stub.HealCalc() end, unit = { health = 950 } })
    local f = ns.Player.Frame()
    stub.units.player.absorbs = 200
    stub.FireEvent("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    local fields = {}
    for _, key in ipairs(ns.Media.MATERIALS) do
        local file = ns.Media.BarFile(key)
        if file ~= ns.Media.WHITE then fields[file] = key end
    end
    local seen, reversed = {}, 0
    local function walk(frame)
        if seen[frame] then return end
        seen[frame] = true
        if frame.GetReverseFill and frame:GetReverseFill() then
            reversed = reversed + 1
            local file = frame:GetStatusBarTexture():GetTexture()
            T.falsy(fields[file], "a reverse-filled bar wears the " .. tostring(fields[file]) .. " field")
        end
        for _, child in ipairs({ frame:GetChildren() }) do walk(child) end
    end
    walk(f.frame)
    T.truthy(reversed >= 2, "the overshield and heal absorb are reverse-filled and were checked")
    T.falsy(f.health:GetReverseFill(), "the Porcelain health bar keeps Standard fill")
end)

T.test("player auras: the time text takes Daylight UI's public VALUE ink, the Style value without it", function()
    local DUI, ns = load()
    DUI.API.Colors = function() return { VALUE = { 0.9, 0.8, 0.1 } } end
    local parts = ns.Render.AuraParts(CreateFrame("Button", nil, UIParent), { w = 24, h = 21, timeSize = 10, countSize = 9 })
    local r, g, b = parts.time:GetTextColor()
    T.truthy(math.abs(r - 0.9) < 1e-6 and math.abs(g - 0.8) < 1e-6 and math.abs(b - 0.1) < 1e-6, "public VALUE")
    DUI.API.Colors = function() return {} end
    parts = ns.Render.AuraParts(CreateFrame("Button", nil, UIParent), { w = 24, h = 21, timeSize = 10, countSize = 9 })
    r, g, b = parts.time:GetTextColor()
    local t = ns.Style.AURA.time
    T.truthy(r == t[1] and g == t[2] and b == t[3], "Style.AURA.time fallback")
end)
