local stub = require("stub")
local W = require("target_world")

-- /dui test's samples of PenUltimate UI's Target, Focus, Pet, Target of target and Focus target (UnitSamples.lua, docs/tasks/test-samples.yaml).

local KEYS = { "target", "focus", "pet", "targettarget", "focustarget" }
local INST = { target = "Target", focus = "Focus", pet = "Pet", targettarget = "TargetTarget", focustarget = "FocusTarget" }

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function settle()
    stub.RunTickers()
    for _ = 1, 3 do stub.RunTimers() end
end

-- PenUltimate UI with the frames of on (all of them when nil), and no unit but the player. o: target_world's.
local function load(on, o)
    o = o or {}
    o.on = false
    local DUI, ns = W.load(o)
    for _, key in ipairs(on or KEYS) do ns.Daylight.SetOwn(key .. ".enabled", true) end
    settle()
    stub.UnitWatch()
    return DUI, ns
end

local function live(ns, key) return ns.Player[INST[key]].Frame().frame end
local function sample(ns, key) return ns.UnitSamples.Sample(key) end
local function visible(ns, key)
    local s = sample(ns, key)
    return s ~= nil and s.Frame().frame:IsVisible()
end

-- The sample stands on the live frame: hung from its corner, at its scale and size.
local function onLive(ns, key)
    local f, own = sample(ns, key).Frame().frame, live(ns, key)
    local host = f:GetParent()
    local p, rel, rp, x, y = host:GetPoint(1)
    T.eq(("%s %s %g %g"):format(p, rp, x, y), "TOPLEFT TOPLEFT 0 0")
    T.eq(rel, own, key .. ": hangs from the unit button")
    p, rel, rp, x, y = f:GetPoint(1)
    T.eq(("%s %s %g %g"):format(p, rp, x, y), "TOPLEFT TOPLEFT 0 0")
    T.eq(rel, host)
    T.near(ns.Layout.Scale(f), ns.Layout.Scale(own), 1e-6, key .. ": scale")
    T.near(f:GetWidth(), own:GetWidth(), 1e-6, key .. ": width")
    T.near(f:GetHeight(), own:GetHeight(), 1e-6, key .. ": height")
end

local function unit(name, player)
    return { name = name, class = "PRIEST", isPlayer = player, health = 500, maxHealth = 1000, pct = 50, mana = 300, maxMana = 500,
        powerType = 0, powerToken = "MANA", level = 60, reaction = 2, guid = "Creature-0-1-1-1-1-" .. name }
end

T.test("unit samples: /dui test shows each frame's preview unit exactly on the live frame, and none after it", function()
    local DUI, ns = load()
    for _, key in ipairs(KEYS) do
        T.falsy(live(ns, key):IsShown(), key .. ": no unit")
        T.isnil(sample(ns, key), key .. ": nothing before the test")
    end
    DUI.SetTestMode(true)
    local names = { target = "Dark Iron Sapper", focus = "Frostweaver Hale", pet = "Duskfang", targettarget = "Pinno Ashford",
        focustarget = "Shallan Davar" }
    if DUI.IS_RETAIL then names.focus, names.targettarget, names.focustarget = "Frostweaver", "Pinno", "Shallan" end    -- no last names there
    for _, key in ipairs(KEYS) do
        T.truthy(visible(ns, key), key .. " shows")
        local s = sample(ns, key)
        local f = s.Frame()
        onLive(ns, key)
        T.falsy(live(ns, key):IsShown(), key .. ": the unit button stays hidden")
        T.falsy(f.frame:IsProtected(), key .. ": a plain frame")
        T.falsy(f.events:IsEventRegistered("UNIT_HEALTH"), key .. ": hears no unit")
        local name = f.rail and f.rail.name:IsVisible() and f.rail.name or f.text.name
        T.eq(stub.Text(name), names[key])
    end
    local frames = {}
    for _, key in ipairs(KEYS) do frames[key] = sample(ns, key).Frame().frame end
    DUI.SetTestMode(false)
    settle()
    for _, key in ipairs(KEYS) do
        T.isnil(sample(ns, key))
        T.falsy(frames[key]:IsVisible(), key .. " is gone")
        T.falsy(live(ns, key):IsShown())
        T.truthy(ns.Player[INST[key]].StoodIn(), key .. " still stands in")
    end
    noErrors()
end)

T.test("unit samples: the target shows its icon, auras, cast, threat and damage over time; the focus its icons, cast and threat", function()
    local DUI, ns = load()
    DUI.SetTestMode(true)
    local t, f = sample(ns, "target"), sample(ns, "focus")
    T.truthy(t.icons.Shows("marker"))
    T.truthy(f.icons.Shows("marker") and f.icons.Shows("leader") and f.icons.Shows("pvp"))
    for name, s in pairs({ target = t, focus = f }) do
        T.truthy(s.cast.holder:IsVisible(), name .. ": the cast")
        T.truthy(s.Frame().aggro.layer:IsVisible(), name .. ": the threat outline")
    end
    T.eq(stub.Text(t.signals.Tag().text), "100%")
    T.truthy(t.signals.Veil():IsVisible())
    local skull = t.signals.Skull()
    T.truthy(skull:IsVisible())
    local _, most = skull.bar:GetMinMaxValues()
    T.eq(stub.Plain(skull.bar:GetValue()), stub.Plain(most), "the skull is lit")
    for _, kind in ipairs({ "buff", "debuff" }) do
        local row = t.AuraSet()[kind]
        T.truthy(row:IsVisible() and row.placed[1]:IsVisible(), kind .. "s")
        T.truthy(row:GetAlpha() > 0)
    end
    noErrors()
end)

T.test("unit samples: a frame that is off has none, and one switched on or off in the test follows", function()
    local DUI, ns = load({ "pet" })
    DUI.SetTestMode(true)
    T.truthy(visible(ns, "pet"))
    T.isnil(sample(ns, "target"))
    ns.Daylight.SetOwn("target.enabled", true)
    stub.UnitWatch()
    settle()
    T.truthy(visible(ns, "target"), "switched on")
    ns.Daylight.SetOwn("pet.enabled", false)
    settle()
    T.isnil(sample(ns, "pet"), "switched off")
    noErrors()
end)

T.test("unit samples: a real unit takes its frame at once, and the sample is back when it goes", function()
    local DUI, ns = load()
    DUI.SetTestMode(true)
    W.retarget(W.mob())
    T.isnil(sample(ns, "target"))
    T.truthy(live(ns, "target"):IsShown())
    T.truthy(visible(ns, "focus"), "the others stay")
    W.retarget(nil)
    T.falsy(live(ns, "target"):IsShown())
    T.truthy(visible(ns, "target"), "back")
    noErrors()
end)

T.test("unit samples: a test begun with a real target leaves its frame alone", function()
    local DUI, ns = load(nil, { target = W.mob() })
    T.truthy(live(ns, "target"):IsShown(), "fixture")
    DUI.SetTestMode(true)
    T.isnil(sample(ns, "target"))
    T.truthy(visible(ns, "pet"))
    noErrors()
end)

T.test("unit samples: they leave as a fight starts, and a unit that comes in it is the button's", function()
    local DUI, ns = load()
    DUI.SetTestMode(true)
    stub.EnterCombat()
    for _, key in ipairs(KEYS) do T.isnil(sample(ns, key), key) end
    W.retarget(W.mob())
    settle()
    T.isnil(sample(ns, "target"))
    W.retarget(nil)
    settle()
    T.isnil(sample(ns, "target"), "none in the fight")
    stub.LeaveCombat()
    settle()
    T.isnil(sample(ns, "target"), "the fight ended the test")
    noErrors()
end)

T.test("unit samples: a setting, a move and a scale reach them", function()
    local DUI, ns = load()
    DUI.SetTestMode(true)
    local T_, s = ns.Player.Target, sample(ns, "target")
    local before = s.Frame().px.W
    T_.Set("w", T_.Settings().w + 40)
    settle()
    T.truthy(s.Frame().px.W > before, "wider")
    onLive(ns, "target")
    local key = ns.Layout.MoverKey("target")
    T.truthy(ns.Daylight.Mover.SetSpot(key, 111, -77))
    settle()
    onLive(ns, "target")
    ns.Daylight.Mover.SetPieceScale(key, 1.5)
    settle()
    T.near(ns.Layout.Scale(live(ns, "target")), 1.5 * ns.Daylight.Mover.Scale(nil), 1e-6, "fixture: scaled")
    onLive(ns, "target")
    DUI:Set("UnitFrames", "target.showMarker", false)
    settle()
    T.falsy(s.icons.Shows("marker"), "Daylight UI's own setting")
    noErrors()
end)

T.test("unit samples: a cast bar and power bar on their own stand at their movers", function()
    local DUI, ns = load({ "target" })
    local I = ns.Player.Target
    I.Set("cast.at", "free")
    I.Set("powerAt", "free")
    local Mover, Key = ns.Daylight.Mover, ns.Layout.MoverKey
    DUI.DB.Positions()[Key("target.cast")] = { 200, -150 }
    DUI.DB.Positions()[Key("target.power")] = { -300, 90 }
    Mover.SetPieceScale(Key("target.power"), 1.25)
    DUI.SetTestMode(true)
    local s = sample(ns, "target")
    local function center(frame)
        T.eq(frame:GetNumPoints(), 1)
        local p, rel, rp, x, y = frame:GetPoint(1)
        T.eq(p .. " " .. rp, "CENTER CENTER")
        T.eq(rel, UIParent)
        local k = ns.Layout.Scale(frame)
        return x * k, y * k
    end
    local x, y = center(s.cast.holder)
    T.near(x, 200, 1e-6)
    T.near(y, -150, 1e-6)
    x, y = center(s.Frame().powerHolder)
    T.near(x, -300, 1e-6)
    T.near(y, 90, 1e-6)
    T.near(ns.Layout.Scale(s.Frame().powerHolder), ns.Layout.MoverScale("target.power"), 1e-6)
    noErrors()
end)

T.test("unit samples: the test box's own checkboxes hold", function()
    local DUI, ns = load()
    DUI.SetTestMode(true)
    local hidden = DUI.DB.Root().testHidden
    local s = sample(ns, "target")
    hidden["plugin.PenUltimateUI.target.cast"], hidden.auras = true, true
    settle()
    T.falsy(s.cast.holder:IsShown(), "cast bar")
    T.eq(s.AuraSet().buff:GetAlpha(), 0, "auras")
    hidden["plugin.PenUltimateUI.target.cast"], hidden.auras = nil, nil
    settle()
    T.truthy(s.cast.holder:IsVisible())
    T.truthy(s.AuraSet().buff:GetAlpha() > 0)
    hidden["plugin.PenUltimateUI.pet"] = true
    settle()
    T.isnil(sample(ns, "pet"))
    T.truthy(visible(ns, "target"))
    noErrors()
end)

T.test("unit samples: what the Settings preview shows is its own", function()
    local DUI, ns = load()
    ns.Workspace.Open("target")
    local WPv = ns.WorkspacePreview
    WPv.SetType("player")
    WPv.SetHealth("low")
    DUI.SetTestMode(true)
    local f = sample(ns, "target").Frame()
    T.eq(stub.Text(f.rail.name), "Dark Iron Sapper")
    T.eq(stub.Text(f.text.percent), "74%")
    T.eq(stub.Text(ns.WorkspacePlayer.Target.Preview().Frame().text.percent), "25%")
    ns.Workspace.Close()
    noErrors()
end)

T.test("unit samples: a test saves nothing", function()
    local S = require("settings_off")
    local DUI, ns = load()
    local saved = S.text(DUI.DB.Active())
    DUI.SetTestMode(true)
    settle()
    DUI.SetTestMode(false)
    settle()
    T.eq(S.text(DUI.DB.Active()), saved)
    noErrors()
end)

T.test("unit samples: a new focus in the test shows its own frame", function()
    local DUI, ns = load()
    DUI.SetTestMode(true)
    stub.units.focus = unit("Someone", true)
    stub.FireEvent("PLAYER_FOCUS_CHANGED")
    stub.UnitWatch()
    T.isnil(sample(ns, "focus"))
    T.eq(stub.Text(ns.Player.Focus.Frame().rail.name), "Someone")
    noErrors()
end)

-- == With combo points (on by default) ==

local function rogue(ns_o)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Stabby", class = ns_o or "ROGUE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
            power = 60, maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 60, guid = "Player-1-0000TEST" } })
        stub.SetScreen(2560, 1440, 0.64)
    end })
    ns.Daylight.SetOwn("target.enabled", true)
    settle()
    stub.UnitWatch()
    return DUI, ns
end

T.test("unit samples: a rogue's target shows three sample points in the look, and its own row stays put", function()
    local DUI, ns = rogue()
    DUI.SetTestMode(true)
    local s = sample(ns, "target")
    local row = s.points.row
    T.truthy(row and row:IsVisible(), "points")
    DUI.DB.Root().testHidden.combo = true
    settle()
    T.falsy(row:IsShown(), "unticked")
    DUI.SetTestMode(false)
    settle()
    T.falsy(row:IsVisible())
    noErrors()
end)

T.test("unit samples: points on their own show with the sample and leave with it", function()
    local DUI, ns = rogue()
    DUI:Set("UnitFrames", "combo.anchor", "free")
    settle()
    local holder = DUI:GetModule("UnitFrames").ns.combo.holder
    T.falsy(holder:IsShown(), "no target")
    DUI.SetTestMode(true)
    T.truthy(holder:IsShown(), "in the test")
    DUI.SetTestMode(false)
    settle()
    T.falsy(holder:IsShown(), "after it")
    noErrors()
end)

T.test("unit samples: a mage has no points", function()
    local DUI, ns = load({ "target" })
    DUI.SetTestMode(true)
    T.isnil(sample(ns, "target").points.row)
    noErrors()
end)
