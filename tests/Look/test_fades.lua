local stub = require("stub")
local PW = require("player_world")
local GW = require("party_world")
local RW = require("raid_world")

-- PenUltimate UI's frames leave the screen and come back with Daylight UI's (docs/tasks/lane-final-fades.yaml): the real fishing,
-- crafting, campfire and death scenes, the flight, the info panel's fade, the warnings on the data strip and the bars that
-- follow the personal display.

local FISHING, WELCOMING = 7620, 1229739

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

-- Daylight UI's fade engine past its login fade-in. The function returned runs it, and the campfire, for seconds.
local function engine(DUI)
    local F = DUI.Fade
    F.StartIntro()
    for _ = 1, 600 do stub.RunOnUpdate(F.settler, 1 / 60) end
    return function(seconds)
        for _ = 1, math.floor((seconds or 5) * 10) do
            stub.Advance(0.1)
            stub.RunTickers()
            F.Step()
            stub.RunOnUpdate(F.driver, 0.1)
        end
    end
end

local function alpha(frame) return math.floor(stub.Plain(frame:GetAlpha()) * 100 + 0.5) / 100 end

local function withTaxi(DUI, f)
    local taxi = rawget(_G, "UnitOnTaxi")
    local flying = true
    rawset(_G, "UnitOnTaxi", function(u) return flying and u == "player" end)
    DUI.DB.General().fadeOnFlight = true
    DUI.Fade.CheckFlight()
    local ok, err = pcall(f, function()
        flying = false
        DUI.Fade.CheckFlight()
    end)
    rawset(_G, "UnitOnTaxi", taxi)
    if not ok then error(err, 0) end
end

-- == Scenes ==

local function scenes(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, qol = true, infopanel = o.infopanel, before = function()
        if o.infopanel then require("panelworld").world() end
        stub.SetUnits({ player = PW.player(), target = { name = "Boar", hostile = true, health = 40, maxHealth = 40, pct = 100, level = 9 } })
        stub.SetAuras("player", "HELPFUL", {})
        stub.SetScreen(5120, 1440, 0.64)
    end })
    stub.RunTimers()
    ns.Daylight.SetOwn("player.enabled", true)
    ns.Daylight.SetOwn("target.enabled", true)
    ns.Player.Apply()
    ns.Player.Target.Apply()
    stub.RunTimers()
    return DUI, ns, engine(DUI)
end

local function castHolder(ns) return ns.Player.Production.cast.holder end

local function fish(DUI)
    local real = _G.UnitChannelInfo
    stub.units.player.channel = { name = "Fishing", texture = 1, duration = stub.Duration(30), spellID = FISHING }
    DUI:GetModule("QoL").ns.Fishing.Spell = function() return FISHING end
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-1", FISHING)
    return function()
        stub.units.player.channel = nil
        _G.UnitChannelInfo = real
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-1", FISHING)
    end
end

T.test("fades: fishing shows no second cast bar, and PenUltimate UI's frames leave and come back", function()
    local DUI, ns, run = scenes()
    local I = ns.Player.Production
    local reel = fish(DUI)
    T.truthy(DUI.Fade.Hushed(), "fixture: the scene is on")
    T.falsy(I.cast.state.active, "the water shows the cast")
    run(4)
    T.eq(alpha(I.Frame().frame), 0, "the player")
    T.eq(alpha(ns.Player.Target.Frame().frame), 0, "the target")
    reel()
    DUI:GetModule("QoL").ns.Fishing.Scene.Wake()
    run(3)
    T.eq(alpha(I.Frame().frame), 1, "the player is back")
    T.eq(alpha(ns.Player.Target.Frame().frame), 1, "the target is back")
    stub.units.player.cast = { name = "Frostbolt", texture = 1, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-2", 116)
    T.truthy(I.cast.state.active, "the next cast is on the bar")
    clean()
end)

T.test("fades: a craft that succeeds in its scene lights no cast bar", function()
    local DUI, ns = scenes()
    local I = ns.Player.Production
    stub.units.player.cast = { name = "Copper Bar", texture = 1, duration = stub.Duration(3), spellID = 2657, craft = true }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 2657)
    DUI:GetModule("QoL").ns.Fishing.Scene.Craft("forge", 2657, 0, 3000)
    T.falsy(I.cast.state.active, "the forge shows the craft")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2657)
    T.falsy(I.cast.state.active, "and its end")
    clean()
end)

T.test("fades: a fight in a scene brings PenUltimate UI's frames back", function()
    local DUI, ns, run = scenes()
    DUI.Fade.Hush("lastlight", DUI:GetModule("QoL").ns.LastLight.HUSH)
    run(4)
    local frame = ns.Player.Production.Frame().frame
    T.eq(alpha(frame), 0, "gone on the death screen")
    stub.secure = true
    stub.EnterCombat()
    run(3)
    T.eq(alpha(frame), 1)
    stub.LeaveCombat()
    stub.secure = false
    clean()
end)

T.test("fades: the campfire takes the frames, and still shows a cast", function()
    local DUI, ns, run = scenes()
    stub.SetAuras("player", "HELPFUL", { { spellId = WELCOMING, name = "Welcoming Campfire", expirationTime = GetTime() + 60, duration = 60 } })
    stub.FireEvent("UNIT_AURA", "player")
    T.eq(DUI:GetModule("QoL").ns.Campfire.state, "sitting", "fixture")
    stub.units.player.cast = { name = "Frostbolt", texture = 1, duration = stub.Duration(9), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    run(4)
    T.eq(alpha(ns.Player.Production.Frame().frame), 0)
    T.truthy(ns.Player.Production.cast.state.active)
    T.eq(alpha(castHolder(ns)), 1, "Daylight UI keeps its cast bar out of the campfire")
    clean()
end)

T.test("fades: in float a health change wakes no frame in a scene", function()
    local DUI, ns, run = scenes()
    local I = ns.Player.Production
    I.SetFade("fade", "mode", "float")
    DUI.Fade.Hush("work", { "UnitFrames." })
    run(4)
    stub.units.player.health = 100
    stub.FireEvent("UNIT_HEALTH", "player")
    run(0.5)
    T.eq(alpha(I.Frame().frame), 0)
    clean()
end)

T.test("fades: every area of PenUltimate UI's goes with the campfire but the player's cast bar", function()
    local DUI, _, run = scenes({ infopanel = true })
    DUI.Fade.Hush("campfire", DUI:GetModule("QoL").ns.Campfire.HUSH_ALL)
    run(4)
    local seen = {}
    for _, a in ipairs(DUI.API.FadeAreas()) do
        local mine = a.key:match("^plugin%.PenUltimateUI%.(.+)$")
        if mine then
            seen[mine] = true
            T.eq(DUI.Fade.State(a.key), mine == "cast.player" and 1 or 0, mine)
        end
    end
    for _, key in ipairs({ "player", "player.power", "player.swing", "cast.player", "target", "cast.target", "xp" }) do T.truthy(seen[key], key) end
    clean()
end)

-- == Party and Raid ==

local function flightTakes(DUI, tiles)
    local run = engine(DUI)
    withTaxi(DUI, function(land)
        run(4)
        for i, f in ipairs(tiles) do T.eq(alpha(f), 0, "member " .. i .. " leaves") end
        tiles[1].__over = true
        run(1)
        for i, f in ipairs(tiles) do T.eq(alpha(f), 1, "the mouse on one brings member " .. i .. " back") end
        tiles[1].__over = nil
        run(4)
        T.eq(alpha(tiles[1]), 0)
        stub.EnterCombat()
        run(2)
        for i, f in ipairs(tiles) do T.eq(alpha(f), 1, "a fight brings member " .. i .. " back") end
        stub.LeaveCombat()
        run(4)
        T.eq(alpha(tiles[1]), 0)
        land()
        run(2)
        for i, f in ipairs(tiles) do T.eq(alpha(f), 1, "member " .. i .. " after landing") end
    end)
    clean()
end

local function visible(group)
    stub.RunDrivers()
    local out = {}
    for _, tile in ipairs(group) do
        local f = tile.unit and tile.Frame()
        if f and f.frame:IsVisible() then out[#out + 1] = f.frame end
    end
    return out
end

T.test("fades: a flight takes the party, one member under the mouse brings all back, and so does a fight", function()
    local DUI, ns = GW.Load()
    local tiles = {}
    for i = 1, 5 do tiles[i] = ns.Party.Tile(i) end
    tiles = visible(tiles)
    T.eq(#tiles, 2, "fixture")
    flightTakes(DUI, tiles)
end)

T.test("fades: a flight takes the raid", function()
    local DUI, ns = RW.Load({ raid = 7 })
    local tiles = {}
    for i = 1, 40 do tiles[#tiles + 1] = ns.Raid.Tile(i) end
    tiles = visible(tiles)
    T.eq(#tiles, 7, "fixture")
    flightTakes(DUI, tiles)
end)

T.test("fades: a member who joins in a scene is as hidden as the rest", function()
    local DUI, ns = GW.Load()
    local run = engine(DUI)
    DUI.Fade.Hush("work", { "UnitFrames." })
    run(4)
    stub.units.party3 = GW.Member("Ironfell", "WARRIOR", 40)
    stub.partyOrder = { "party1", "party2", "party3" }
    GW.Assign(ns.Party.Header():GetAttribute("child3"), "party3")
    run(0.3)
    local seen = 0
    for i = 1, 5 do
        local f = ns.Party.Tile(i).Frame()
        if ns.Party.Tile(i).unit == "party3" then
            seen = seen + 1
            T.eq(alpha(f.frame), 0)
        end
    end
    T.eq(seen, 1, "fixture")
    clean()
end)

-- == The minimap ==

local function minimap(saved)
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        require("panelworld").world()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
        if saved then saved() end
    end })
    stub.SetScreen(5120, 1440, 0.64)
    stub.RunTimers()
    ns.mod.db.minimap.enabled = true
    ns.Minimap.Apply()
    stub.RunTimers()
    return DUI, ns, engine(DUI), ns.Minimap.Frames()
end

T.test("fades: the minimap's border and strip leave with the panel, and the mouse on the strip brings all back", function()
    local DUI, _, run, f = minimap()
    local holder = DUI:GetModule("InfoPanel").ns.Panel.holder
    withTaxi(DUI, function(land)
        run(4)
        T.eq(alpha(holder), 0, "fixture: the panel is gone")
        for _, key in ipairs({ "ring", "shade", "strip" }) do T.eq(alpha(f[key]), 0, key) end
        f.strip.__over = true
        f.strip:GetScript("OnEnter")(f.strip)
        run(1)
        T.eq(alpha(holder), 1, "the panel under the mouse")
        for _, key in ipairs({ "ring", "shade", "strip" }) do T.eq(alpha(f[key]), 1, key .. " under the mouse") end
        f.strip.__over = nil
        run(8)
        T.eq(alpha(f.strip), 0, "the mouse gone")
        land()
        run(2)
        for _, key in ipairs({ "ring", "shade", "strip" }) do T.eq(alpha(f[key]), 1, key .. " after landing") end
    end)
    clean()
end)

T.test("fades: the panel's own fade and opacity reach the strip, and the preview shows the opacity", function()
    local DUI, ns, run, f = minimap()
    DUI:Set("InfoPanel", "fade.opacity", 0.8)
    run(2)
    T.eq(alpha(f.strip), 0.8, "the strip as the panel")
    T.eq(alpha(f.ring), alpha(Minimap), "the border as the map")
    local sample = ns.Minimap.NewSample(UIParent)
    ns.Minimap.PaintSample(sample, Minimap, Minimap, "SHAMAN")
    T.eq(alpha(sample.strip), 0.8, "the preview")
    DUI:Set("InfoPanel", "fade.mode", "ooc")
    DUI:Set("InfoPanel", "fade.mouseover", false)
    run(8)
    T.eq(alpha(f.strip), 0)
    T.eq(alpha(f.ring), 0)
    f.strip.__over = true
    f.strip:GetScript("OnEnter")(f.strip)
    run(1)
    T.eq(alpha(f.strip), 0, "no mouseover when the player turned it off")
    clean()
end)

T.test("fades: low gear and full bags keep their warning color on the strip, and nothing else keeps one", function()
    local DUI, ns = minimap()
    local DT = DUI:GetModule("InfoPanel").ns.DataTexts
    local function code(c) return ("|cff%02x%02x%02x"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end
    local text = ns.Minimap.Slots()[2].text
    for _, c in ipairs({ DT.WARN, DT.BAD }) do
        text:SetText("|cffaabbccGear|r " .. code(c) .. "18%|r")
        T.eq(text:GetText(), "Gear " .. code(c) .. "18%|r")
    end
    text:SetText("|cffaabbccGear|r |cff11223380%|r")
    T.eq(text:GetText(), "Gear 80%")
    local sample = ns.Minimap.NewSample(UIParent)
    sample.strip:SetSize(300, 20)
    ns.Minimap.DressSample(sample, { { "|cffaabbccBags|r " .. code(DT.WARN) .. "3|r", "3" } }, 8, 300, 20)
    T.eq(sample.slots[1].text:GetText(), "Bags " .. code(DT.WARN) .. "3|r", "the preview")
    clean()
end)

-- == The personal display ==

local function personal(o)
    local DUI, ns = PW.load()
    stub.cameraZoom = 15
    DUI:Set("UnitFrames", "personal.enabled", true)
    ns.Player.Production.Set("cast.at", "free")
    ns.Player.Production.Set("swing.attach", false)
    for _, kind in ipairs(o) do DUI:Set("UnitFrames", "personal." .. kind, true) end
    stub.RunTimers()
    local PR = DUI:GetModule("UnitFrames").ns.Personal
    local function camera(zoom)
        stub.cameraZoom = zoom
        PR.Wake()
        for _ = 1, 400 do if PR.follow:IsShown() then stub.RunOnUpdate(PR.follow, 1 / 60) end end
    end
    camera(15)
    return DUI, ns, PR, camera
end

local function spot(f)
    local _, _, _, x, y = f:GetPoint(1)
    return x, y
end

T.test("fades: the cast bar and swing timer follow the personal display, and stand still while unlocked", function()
    local DUI, ns, PR, camera = personal({ "castbar", "swing" })
    local I = ns.Player.Production
    for name, f in pairs({ cast = I.cast.holder, swing = I.swing.holder }) do
        camera(15)
        local x, y, px, py = select(1, spot(f)), select(2, spot(f)), PR.x, PR.y
        camera(6)
        T.truthy(math.abs(PR.y - py) > 5, "fixture: the display moved")
        local r = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local x2, y2 = spot(f)
        T.near(x2 - x, (PR.x - px) / r, 0.01, name)
        T.near(y2 - y, (PR.y - py) / r, 0.01, name)
        DUI.Movers.Unlock()
        stub.RunTimers()
        T.near(select(2, spot(f)), y, 0.01, name .. " on its own spot while unlocked")
        DUI.Movers.Lock()
        stub.RunTimers()
    end
    clean()
end)

T.test("fades: only a bar that stands on its own follows the display, and only when asked", function()
    local _, ns, PR, camera = personal({ "castbar" })
    local I = ns.Player.Production
    local y, sy = select(2, spot(I.cast.holder)), select(2, spot(I.swing.holder))
    camera(6)
    T.falsy(math.abs(select(2, spot(I.cast.holder)) - y) < 1, "the cast bar follows")
    T.near(select(2, spot(I.swing.holder)), sy, 0.01, "the swing timer was not asked to")
    local row
    for _, g in ipairs(DaylightUI.Options.GetPage("UnitFrames.personal").groups) do
        for _, it in ipairs(g.items or {}) do if it.key == "personal.castbar" then row = it end end
    end
    local function get(k) return DaylightUI:Get("UnitFrames", k) end
    T.falsy(row.disabled(get), "the switch works while PenUltimate UI's bar is on its own")
    I.Set("cast.at", "below")
    stub.RunTimers()
    T.falsy(PR.Follows("castbar"), "a bar under the frame stays with it")
    T.truthy(row.disabled(get), "and its switch says so")
    clean()
end)
