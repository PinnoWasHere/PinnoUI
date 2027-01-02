local stub = require("stub")
local W = require("target_world")
local mob, load, setting, retarget = W.mob, W.load, W.setting, W.retarget

-- The production Target (docs/tasks/p1-target.yaml): Player.New on unit "target", shipped off,
-- standing in for Daylight UI's target frame and its attached cast bar through the public
-- me.StandIn only while target.enabled is on; a secure unit button shown by the game's unit
-- watch; off gives Daylight UI's frames back as they were.

T.test("target: ships off; nothing is taken and Daylight UI's target frame stays the player's", function()
    local DUI, ns = load({ on = false, target = mob() })
    T.eq(ns.mod.db.target.enabled, false, "the module's default")
    T.falsy(ns.Player.Target.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("target"))
    T.falsy(DUI.APIReport.StoodIn("targetCastbar"))
    T.eq(setting(DUI, "target.enabled"), true)
    T.isnil(ns.Player.Target.Frame(), "no frame built")
    T.eq(ns.Player.Target.Why(), "the target frame is off")
    ns.Player.Target.Apply()
    T.isnil(ns.Player.Target.Frame(), "an Apply with the switch off builds nothing")
    T.eq(setting(DUI, "target.enabled"), true)
end)

T.test("target: the factory's instance on unit target by its description, no copy", function()
    local _, ns = load({ target = mob() })
    local T_ = ns.Player.Target
    T.eq(T_.unit, "target")
    T.eq(T_.description, ns.Player.UNITS.target)
    T.eq(T_.key, "target")
    T.truthy(ns.Player.Target ~= ns.Player.Production)
    T.eq(ns.Player.Production.unit, "player", "the player's instance is its own")
end)

T.test("target: the switch takes the target frame and its cast bar; the button targets, opens the menu, pings", function()
    local DUI, ns = load({ target = mob() })
    local T_ = ns.Player.Target
    T.truthy(T_.StoodIn(), "held")
    T.truthy(DUI.APIReport.StoodIn("target"))
    T.eq(setting(DUI, "target.enabled"), false, "Daylight UI's target frame is off")
    T.truthy(DUI.APIReport.StoodIn("targetCastbar"), "the attached cast bar is held with it")
    T.falsy(DUI.APIReport.StoodIn("player"), "the player's frame is not touched")
    T.eq(setting(DUI, "player.enabled"), true)
    local f = T_.Frame()
    local b = f.frame
    T.truthy(b:IsProtected())
    T.eq(b:GetAttribute("unit"), "target")
    T.eq(b:GetAttribute("*type1"), "target")
    T.eq(b:GetAttribute("*type2"), "togglemenu")
    T.eq(b:GetAttribute("ping-receiver"), true)
    T.truthy(f.clickCast, "click-casting through me.ClickCast")
    T.truthy(b:IsShown(), "shown with a target")
    T.isnil(T_.Why())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target: no target hides the whole instance by the unit watch; a new one shows it", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    T.truthy(f.unitWatch, "the game's unit watch holds the button")
    retarget(nil)
    T.falsy(f.frame:IsShown(), "hidden with no target")
    local Ca = ns.Player.Target.cast
    T.falsy(Ca.holder:IsShown(), "the cast bar's holder hides")
    retarget(mob({ name = "Kobold" }))
    T.truthy(f.frame:IsShown(), "back with a target")
end)

T.test("target: in a fight, target changes, a detached bar, auras, range and casts change nothing protected", function()
    local DUI, ns = load({ target = mob() })
    local inst = ns.Player.Target
    inst.Set("powerAt", "free")
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    local f = inst.Frame()

    -- The client's protected-call rules on: a protected frame refuses any change in a fight
    -- that secure code does not make.

    stub.secure = true
    stub.EnterCombat()
    local steps = {
        function() retarget(nil) end,
        function() retarget(mob({ name = "Kobold", spellRange = false })) end,
        function() inst.Range() end,
        function()
            stub.units.target.cast = { name = "Shadow Bolt", spellID = 686, duration = stub.Duration(3) }
            stub.FireEvent("UNIT_SPELLCAST_START", "target", "Cast-1", 686)
        end,
        function()
            stub.units.target.cast = nil
            stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-1", 686)
        end,
        function() retarget(W.ally()) end,
        function() inst.Set("auras.maxOtherDebuffs", 2) end,
        function() inst.Set("rank.elite.ink", { 0.2, 0.3, 0.4 }) end,
    }
    for i, step in ipairs(steps) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end
    T.truthy(f.frame:IsShown(), "shown by the watch")
    T.truthy(f.powerHolder:IsShown(), "the detached bar came back with the frame")
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target: off gives Daylight UI's target frame and cast bar back as they were", function()
    local DUI, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    T.eq(setting(DUI, "target.enabled"), true, "Daylight UI's target frame back")
    T.falsy(DUI.APIReport.StoodIn("target"))
    T.falsy(DUI.APIReport.StoodIn("targetCastbar"))
    T.falsy(f.frame:IsShown())
    T.isnil(f.clickCast, "bindings released")
    T.falsy(f.unitWatch, "the watch let go")
    T.eq(ns.Player.Target.Why(), "the target frame is off")
end)

T.test("target: switched on in a fight, it waits; nothing is taken until the fight ends", function()
    local DUI, ns = load({ on = false, target = mob() })
    stub.combat = true
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    T.eq(setting(DUI, "target.enabled"), true, "nothing taken in a fight")
    T.isnil(ns.Player.Target.Frame())
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(setting(DUI, "target.enabled"), false, "taken at the fight's end")
    T.truthy(ns.Player.Target.Frame().frame:IsShown())
end)

T.test("target: refused click-casting gives Daylight UI's target frame back", function()
    local DUI, ns = load({ on = false, target = mob() })
    local real = ns.me.ClickCast
    ns.me.ClickCast = function() return false end
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    T.eq(setting(DUI, "target.enabled"), true, "given back")
    T.falsy(ns.Player.Target.StoodIn())
    T.eq(ns.Player.Target.Why(), "click casting could not be registered with Daylight UI")
    ns.me.ClickCast = real
end)

T.test("target: the player's frame and the target's run side by side, each on its own switch", function()
    local DUI, ns = load({ target = mob() })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn())
    T.truthy(ns.Player.Target.StoodIn())
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.eq(setting(DUI, "player.enabled"), true)
    T.truthy(ns.Player.Target.StoodIn(), "the target stays")
    T.truthy(ns.Player.Target.Frame().frame:IsShown())
end)

for _, point in ipairs({ false, true }) do
    T.test("target: first use takes Daylight UI's target frame's spot" .. (point and " (saved)" or " (default)"), function()
        local DUI, ns = load({ on = false, target = mob() })
        if point then DUI.DB.Positions()["unitframes.target"] = { 300, -250 } end
        local daylight = DUI.DB.Positions()["unitframes.target"]
        ns.mod.db.target.enabled = true
        ns.Player.Target.Apply()
        local st = ns.Layout.Peek("target")
        T.truthy(st, "the store is made")
        if point then
            T.truthy(st.home.x == 300 and st.home.y == -250, "the saved point")
        else
            T.eq(st.home.x, 207.78, "Movers.DEFAULTS outranks the module's registered default")
            T.eq(st.home.y, -303.89)
        end
        T.eq(DUI.DB.Positions()["unitframes.target"], daylight, "Daylight UI's saved spot untouched")
        T.truthy(st.inherited)
    end)
end

T.test("target: with no entry in Movers.DEFAULTS, first use takes the module's registered default", function()
    local DUI, ns = load({ on = false, target = mob() })
    local was = DUI.Movers.DEFAULTS["unitframes.target"]
    DUI.Movers.DEFAULTS["unitframes.target"] = nil
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    DUI.Movers.DEFAULTS["unitframes.target"] = was
    T.eq(ns.Layout.Peek("target").home.x, 200, "UnitFrames' registered default, right of the middle")
end)

T.test("target: first use takes Daylight UI's target piece scale onto PenUltimate UI's mover; Daylight UI's stays", function()
    local DUI, ns = load({ on = false, target = mob() })
    local scales = DUI.DB.General().frameScales or {}
    DUI.DB.General().frameScales = scales
    scales["unitframes.target"] = 1.2
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    local function near(a, b) return math.abs(a - b) < 1e-6 end
    T.truthy(near(DUI.Movers.PieceScale("plugin.PenUltimateUI.target"), 1.2), "the stand-in's mover at Daylight UI's scale")
    T.truthy(near(DUI.Movers.PieceScale("unitframes.target"), 1.2), "Daylight UI's own untouched")
    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    scales["plugin.PenUltimateUI.target"] = 1
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    T.eq(DUI.Movers.PieceScale("plugin.PenUltimateUI.target"), 1, "only at first use")
end)

T.test("target: another profile's saved store is read whole; nothing is adopted over it", function()
    local DUI, ns = load({ on = false, target = mob() })
    DUI.DB.Positions()["unitframes.target"] = { 300, -250 }
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.target = { w = 320, home = { x = -40, y = 60 }, inherited = true, ["rank.elite.ink"] = { 0.1, 0.2, 0.3 } }
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    local st = ns.Player.Target.Store()
    T.eq(st.w, 320, "the profile's width")
    T.eq(st.home.x, -40, "the profile's spot, not Daylight UI's")
    T.eq(st["rank.elite.ink"][3], 0.3)
    local f = ns.Player.Target.Frame()
    T.eq(f.px.W, math.floor(320 * f.px.k + 0.5), "drawn at the profile's width")

    -- A second profile with no Target store: first use runs for it.

    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    ns.mod.db.instances.target = nil
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    T.eq(ns.Layout.Peek("target").home.x, 300, "Daylight UI's saved spot for the new profile")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The Developer Studio's switch ==

-- Studio runs that write settings run only on the dev profile (PenUltimateUI_Dev/Profile.lua). The
-- world stands where the dev profile's reload leaves it: on a copy of the active profile.
local function onDevProfile()
    local D = rawget(_G, "DaylightUI")
    if not (type(D) == "table" and D.Profiles and D.DB) or D.DB.ActiveName() == "PenUltimate UI Dev" then return end
    D.Profiles.Create("PenUltimate UI Dev")
    D.DB.activeName = "PenUltimate UI Dev"
    D.DB.Repoint()
end

local function loadDev()
    _G.PenUltimateUIDev, _G.PenUltimateUIDevDB, _G.PenUltimateUIDevPanel = nil, nil, nil
    _G.SlashCmdList = _G.SlashCmdList or {}
    local _, files = stub.ReadToc("PenUltimateUI_Dev/PenUltimateUI_Dev.toc")
    stub.installedAddOns.PenUltimateUI_Dev, stub.loadedAddOns.PenUltimateUI_Dev = true, true
    stub.LoadFiles("PenUltimateUI_Dev/", files, "PenUltimateUI_Dev", {})
    stub.FireEvent("ADDON_LOADED", "PenUltimateUI_Dev")
    onDevProfile()
    return _G.PenUltimateUIDev
end

-- The Studio is in the private project only.
if require("pu_harness").exists("PenUltimateUI_Dev/PenUltimateUI_Dev.toc") then
    T.test("target: the Studio's target switch sits beside the player's, asks first and turns the frame on and off", function()
        local DUI, ns = load({ on = false, target = mob() })
        stub.loadedAddOns.DaylightUI, stub.loadedAddOns.PenUltimateUI = true, true
        local Dev = loadDev()
        local ids = {}
        for _, p in ipairs(Dev.probes) do ids[#ids + 1] = p.id end
        local list = "," .. table.concat(ids, ",") .. ","
        T.truthy(list:find(",player-frame-switch,target-frame-switch,", 1, true), "beside the player's switch")
        T.truthy(type(Dev.Get("target-frame-switch").confirm) == "function", "asks first")
        T.eq(Dev.GetInputs("target-frame-switch").action, "off", "does not default to on")
        local r = Dev.Run("target-frame-switch", { action = "on" }, true)
        T.eq(r.status, "ok", tostring(r.error or r.reason))
        T.eq(ns.mod.db.target.enabled, true)
        T.truthy(ns.Player.Target.StoodIn())
        T.eq(setting(DUI, "target.enabled"), false)
        T.eq(ns.mod.db.player.enabled, false, "the player's switch is not touched")
        r = Dev.Run("target-frame-switch", { action = "off" }, true)
        T.eq(r.status, "ok")
        T.eq(setting(DUI, "target.enabled"), true, "Daylight UI's target frame back")
        T.falsy(ns.Player.Target.StoodIn())
    end)
end
