local stub = require("stub")
require("former_look").Sizes()
local W = require("threat_world")

-- The dock's review findings (temp/reviews/p1-threat-window-round1.md), each reproduced on
-- Daylight UI's real info panel and held by the one placement rule (Construct.DockPlace), the out
-- state (Threat.OutState) and the appliers that read them.

local real, fight, step, settle = W.real, W.fight, W.step, W.settle

-- Puts frame f at l, r, t, b screen px (the stub places nothing); the returned function takes
-- it back.
local function at(f, l, r, t, b)
    local u = stub.plugin.DUI.Pixel.Unit(f)
    l, r, t, b = l * u, r * u, t * u, b * u
    f.GetLeft, f.GetRight = function() return l end, function() return r end
    f.GetTop, f.GetBottom = function() return t end, function() return b end
    return function() f.GetLeft, f.GetRight, f.GetTop, f.GetBottom = nil, nil, nil, nil end
end

local function placed(DUI, ns, id)
    DUI.Fire("MoverApplied", ns.Layout.MoverKey("meter." .. (id or "main")))
    stub.RunTimers()
end

local function side(ns)
    local d = ns.Threat.Dock()
    return d and d.side or "free"
end

T.test("threat fix: a window that would leave the screen's bottom stands free (review 1)", function()
    local DUI, ns, inst = real()
    local mf = ns.Meter.Panel("main").frame
    local h = ns.Threat.SizesFor(inst.store, 1).h
    T.truthy(h > 100, "the window is taller than the room: " .. h)
    at(UIParent, 0, 2000, 1000, 0)
    at(mf, 600, 900, 100, 0)
    placed(DUI, ns)
    T.eq(side(ns), "free", "100 px above the bottom: free, never 54 px off")
    at(mf, 600, 900, h, 0)
    placed(DUI, ns)
    T.eq(side(ns), "left", "room for its height: docked")
end)

T.test("threat fix: exactly the window's width of room leaves the tab off the screen: the other side or free (review 1)", function()
    local DUI, ns = real()
    local mf = ns.Meter.Panel("main").frame
    at(UIParent, 0, 700, 1000, 0)
    at(mf, 200, 500, 900, 500)
    placed(DUI, ns)
    T.eq(side(ns), "free", "200 px each side: free")
    at(UIParent, 0, 710, 1000, 0)
    ns.Threat.Update()
    T.eq(side(ns), "right", "210 px on the right: the right, with no event but an update")
end)

T.test("threat fix: a second meter immediately left of the main one: never docked over it (review 1)", function()
    local DUI, ns = real()
    local id = ns.Daylight.Meter.AddWindow(ns.Daylight.Meter.Presets()[1][1])
    ns.Meter.Apply()
    stub.RunTimers()
    local mf, of = ns.Meter.Panel("main").frame, ns.Meter.Panel(id).frame
    T.truthy(of:IsShown(), "the second window shows")
    at(UIParent, 0, 2000, 1000, 0)
    at(mf, 600, 900, 900, 500)
    local undo = at(of, 300, 600, 900, 500)
    placed(DUI, ns, id)
    T.eq(side(ns), "right", "the other side")
    undo()
    at(of, 1400, 1700, 900, 500)
    placed(DUI, ns, id)
    T.eq(side(ns), "left", "the second window moved away: the chosen side again")
end)

T.test("threat fix: below, the meter gives up rows for the window and keeps one; else free (review 5)", function()
    local _, ns, inst = real()
    local m = ns.Meter.Instance("main")
    local h0 = rawget(m.store, "h")
    ns.Threat.Set("dock", "below")
    T.eq(side(ns), "below")
    fight(true)
    settle(inst)
    T.truthy(m.reserve > 0 and m.reserve == inst.p.h + ns.Layout.Px(ns.Threat.DOCK.gap, 1), "the room reserved: " .. m.reserve)
    T.truthy(ns.Panel.RowsThatFit(m.p) >= 1, "the meter keeps a row")
    T.eq(rawget(m.store, "h"), h0, "its stored size untouched")
    local keep = ns.Meter.Keep("main")
    ns.Meter.Set("main", "h", math.floor((keep + inst.fullH) / ns.Layout.Scale(m.p.frame)) - 2)
    stub.RunTimers()
    T.eq(side(ns), "free", "a meter too short to keep its row: free")
    T.eq(m.reserve, 0, "and its rows given back")
    T.truthy(inst.p.frame:IsShown(), "shown free in the grouped fight")
    ns.Meter.Set("main", "h", h0)
    stub.RunTimers()
    T.eq(side(ns), "below", "tall again: below")
    T.eq(inst.slide.p, 1, "out at once on the new placement")
    fight(false)
    settle(inst)
end)

T.test("threat fix: watched from the start: a meter shown later, or moved into room, docks it (review 4)", function()
    local DUI, ns, inst = real({ before = function(_, ns0) ns0.mod.db.instances = ns0.mod.db.instances or {} end })
    ns.Meter.SetShown("main", false)
    stub.RunTimers()
    T.eq(side(ns), "free", "no meter shown: free")
    ns.Threat.Off()
    ns.Threat.Apply()
    stub.RunTimers()
    T.eq(side(ns), "free", "started with the meter hidden")
    ns.Meter.SetShown("main", true)
    stub.RunTimers()
    T.eq(side(ns), "left", "the meter shown: docked, with no other update")

    -- Started with no room, then moved into room.
    local mf = ns.Meter.Panel("main").frame
    at(UIParent, 0, 2000, 1000, 0)
    at(mf, 2, 1998, 900, 500)
    placed(DUI, ns)
    T.eq(side(ns), "free", "no room")
    at(mf, 600, 900, 900, 500)
    placed(DUI, ns)
    T.eq(side(ns), "left", "moved into room: docked")
    at(mf, 2, 1998, 900, 500)
    ns.Threat.Update()
    T.eq(side(ns), "free")
    at(mf, 600, 900, 900, 500)
    ns.Threat.Update()
    T.eq(side(ns), "left", "an update alone docks it")
    T.truthy(inst.clip.__clips)
end)

T.test("threat fix: a meter closed and reopened keeps the tab's choice until the fight ends (review 2)", function()
    local _, ns, inst = real()
    fight(true)
    settle(inst)
    T.eq(inst.slide.p, 1, "out in the grouped fight")
    inst.tab:GetScript("OnClick")(inst.tab)
    settle(inst)
    T.eq(inst.manual, false)
    T.eq(inst.slide.p, 0, "in by hand")
    ns.Meter.SetShown("main", false)
    stub.RunTimers()
    T.eq(side(ns), "free")
    ns.Meter.SetShown("main", true)
    stub.RunTimers()
    settle(inst)
    T.eq(side(ns), "left")
    T.eq(inst.manual, false, "the choice survives the meter's closing")
    T.eq(inst.slide.p, 0, "still in")
    ns.Threat.Set("dockW", 260)
    ns.Threat.ResetPart("size")
    stub.RunTimers()
    settle(inst)
    T.eq(inst.manual, false, "a setting, a size reset and a layout keep it too")
    T.eq(inst.slide.p, 0)
    fight(false)
    T.isnil(inst.manual, "the fight's end clears it")
end)

T.test("threat fix: motion turned off mid-slide ends it at its goal and stops the driver (review 3)", function()
    local _, ns, inst = real()
    ns.Threat.Set("slideTime", 1)
    fight(true)
    step(inst, 0.1)
    T.truthy(inst.slide.p > 0 and inst.slide.p < 1 and inst.driver:IsShown(), "sliding")
    local motion = ns.Daylight.MotionOn
    ns.Daylight.MotionOn = function() return false end
    ns.Threat.Update()
    T.eq(inst.slide.p, 1, "an update with motion off: at the goal")
    T.falsy(inst.driver:IsShown(), "the driver stops")
    ns.Daylight.MotionOn = motion
    fight(false)
    step(inst, 0.1)
    T.truthy(inst.driver:IsShown(), "sliding in")
    ns.Daylight.MotionOn = function() return false end
    step(inst, 1 / 60)
    T.eq(inst.slide.p, 0, "the driver's own next frame: at the goal")
    T.falsy(inst.driver:IsShown())
    ns.Daylight.MotionOn = motion
end)

T.test("threat fix: a size reset in a fight that moves the dock leaves the wanted window out (review 3)", function()
    local _, ns, inst = real()
    local m = ns.Meter.Instance("main")
    ns.Threat.Set("dock", "below")
    local five = ns.Threat.SizesFor(inst.store, 1).h
    local keep = ns.Meter.Keep("main")
    ns.Meter.Set("main", "h", keep + five + ns.Threat.DOCK.gap + 4)
    ns.Threat.Set("rows", 10)
    T.eq(side(ns), "free", "ten rows do not fit below")
    fight(true)
    settle(inst)
    T.truthy(inst.p.frame:IsShown(), "free and shown")
    ns.Threat.ResetPart("size")
    T.eq(side(ns), "below", "five rows fit below")
    T.eq(inst.slide.p, 1, "out at once, never resting in")
    T.truthy(inst.clip:IsShown() and inst.p.frame:IsShown(), "clip and window shown")
    T.truthy(ns.Threat.Ticking(), "reading")
    T.truthy(m.reserve > 0, "the meter's room reserved")
    fight(false)
    settle(inst)
end)

T.test("threat fix: the tab takes the mouse only where it shows; a switched-off window takes no choice (review 7)", function()
    local _, ns, inst = real()
    local tab, P = inst.tab, W.pointer(ns, inst)
    T.truthy(tab:IsShown(), "docked: the tab")
    T.eq(tab:GetAlpha(), 0, "the tab drawn invisible until the pointer is near")
    T.falsy(tab:IsMouseEnabled(), "and invisible it takes no click")
    P.move(P.tab())
    T.truthy(tab:IsMouseEnabled(), "the pointer near: the tab drawn and clickable")
    P.move(nil)
    T.falsy(tab:IsMouseEnabled(), "the pointer gone: no click")
    ns.Threat.Set("overall", 0)
    T.falsy(tab:IsShown() or tab:IsMouseEnabled(), "Overall 0: no tab, no mouse")
    ns.Threat.Set("overall", nil)
    ns.Threat.Set("tab.alpha", 0)
    T.falsy(tab:IsShown() or tab:IsMouseEnabled(), "Tab opacity 0: none either")
    ns.Threat.Set("tab.alpha", nil)
    ns.Threat.SetShown(false)
    T.falsy(tab:IsShown() or tab:IsMouseEnabled(), "Window shown off: none")
    ns.Threat.Toggle()
    T.isnil(inst.manual, "a click stores nothing for a switched-off window")
    ns.Threat.SetShown(true)
    settle(inst)
    T.eq(inst.slide.p, 0, "switched on out of combat: the rule keeps it in")
    T.truthy(tab:IsShown())
    T.falsy(tab:IsMouseEnabled(), "back invisible, so no click")
end)

T.test("threat fix: the out state is one pure function of the rule, the hand, unlock and the switch", function()
    local Out = select(2, stub.LoadPlugin({ module = true })).Threat.OutState
    local NONE, hands = {}, {}
    for _, wanted in ipairs({ true, false }) do
        for _, manual in ipairs({ true, false, NONE }) do
            for _, unlocked in ipairs({ true, false }) do
                for _, shown in ipairs({ true, false }) do
                    local m
                    if manual ~= NONE then m = manual end
                    hands[tostring(m)] = (hands[tostring(m)] or 0) + 1
                    local want = shown and (unlocked or (m == nil and wanted) or m == true)
                    T.eq(Out(wanted, m, unlocked, shown), want == true,
                        ("rule %s, hand %s, unlock %s, shown %s"):format(tostring(wanted), tostring(m),
                            tostring(unlocked), tostring(shown)))
                end
            end
        end
    end
    T.eq(hands["true"] .. "/" .. hands["false"] .. "/" .. hands["nil"], "8/8/8", "in, out and no choice each run")
end)

-- A session that loads a saved threat store: PenUltimate UI with Daylight UI's info panel and its main
-- meter, the threat window applied only once the store (saved) and the mover's saved spot (pos)
-- are in place, as a login reads them.
local function session(saved, pos)
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, login = false })
    local apply = ns.Threat.Apply
    ns.Threat.Apply = function() end
    stub.FireEvent("PLAYER_LOGIN")
    DUI:Set("InfoPanel", "meter.enabled", true)
    stub.RunTimers()
    T.isnil(ns.Threat.Instance(), "nothing read before the store is in place")
    ns.mod.db.instances.threat = saved
    DUI.DB.Positions()["plugin.PenUltimateUI.threat"] = pos
    ns.Threat.Apply = apply
    ns.Meter.Apply()
    ns.Threat.Apply()
    stub.RunTimers()
    return DUI, ns, ns.Threat.Instance()
end

T.test("threat fix: an old profile placed or sized by the player stays free; a fresh one docks (D4)", function()
    local key = "plugin.PenUltimateUI.threat"
    local DUI, ns, inst = session({ schema = 10, sizeRule = 1, w = 212, rows = 4 }, { 123, -45 })
    T.eq(side(ns), "free", "a saved spot and size: free")
    T.eq(rawget(inst.store, "dock"), "free", "stored as the player's")
    local _, _, _, x, y = inst.host:GetPoint(1)
    T.near(x, 123, 0.1, "on its saved spot")
    T.near(y, -45, 0.3)
    T.eq(inst.p.w, ns.Layout.Px(212, ns.Layout.Scale(inst.p.frame)), "at its own width")
    T.truthy(DUI.Movers.InUse(key))

    _, ns = session({ schema = 10, sizeRule = 1, w = 240, rows = 5 }, { 10, 10 })
    T.eq(side(ns), "free", "a saved spot alone: free")
    _, ns = session({ schema = 10, sizeRule = 1, w = 240, rows = 7 }, nil)
    T.eq(side(ns), "free", "a row count alone: free")
    _, ns, inst = session({ schema = 10, sizeRule = 1, w = 240, rows = 5 }, nil)
    T.eq(side(ns), "left", "filled but never placed or sized: the curated dock")
    T.isnil(rawget(inst.store, "dock"))
    _, ns = session({}, nil)
    T.eq(side(ns), "left", "a new store: the curated dock")
    _, ns, inst = session({ schema = 10, sizeRule = 1, w = 212, dock = "right" }, { 123, -45 })
    T.eq(side(ns), "right", "an explicit stored dock wins")

    -- The rule runs once: the player docking it afterwards holds.
    ns.Threat.Set("dock", nil)
    ns.Threat.Off()
    ns.Threat.Apply()
    stub.RunTimers()
    T.eq(side(ns), "left", "reset to the curated dock, and it holds")
    T.eq(rawget(inst.store, "dockRule"), ns.Threat.DOCK_RULE)
end)

-- The design review's points (temp/reviews/p1-threat-window-round2.md).

T.test("threat fix: below follows the meter's width, scale and height changes; the placement carries them (round 2)", function()
    local _, ns, inst = real()
    local id = ns.Daylight.Meter.AddWindow(ns.Daylight.Meter.Presets()[1][1])
    ns.Meter.Apply()
    stub.RunTimers()
    T.truthy(ns.Meter.Panel(id).frame:IsShown(), "a second meter beside the main one")
    ns.Threat.Set("dock", "below")
    local mp, mf = ns.Meter.Panel("main"), ns.Meter.Panel("main").frame
    ns.Meter.Set("main", "w", 303)
    stub.RunTimers()
    T.eq(side(ns), "below")
    T.eq(inst.p.w, mp.w, "303: at the meter's width")
    ns.Meter.Set("main", "w", 243)
    stub.RunTimers()
    T.eq(side(ns), "below")
    T.eq(mp.w, ns.Geometry.Even(243 * ns.Layout.Scale(mf)), "the meter narrowed")
    T.eq(inst.p.w, mp.w, "the window narrows with it")
    T.eq(inst.place.w, 243, "the placement carries the width")
    fight(true)
    settle(inst)
    T.eq(W.pxW(ns, inst.clip), mp.w, "the clip ends at the meter's edge")

    -- The meter's scale and height come through the placement too.

    local key = ns.Layout.MoverKey("meter.main")
    ns.Daylight.Mover.SetPieceScale(key, 1.25)
    stub.RunTimers()
    T.eq(inst.place.s, ns.Layout.Scale(mf), "the placement carries the meter's scale")
    T.eq(inst.p.w, mp.w, "the window at the meter's drawn width")
    T.eq(inst.p.w, ns.Geometry.Even(243 * inst.place.s))
    ns.Daylight.Mover.SetPieceScale(key, 1)
    stub.RunTimers()
    ns.Threat.Set("rows", 3)
    stub.RunTimers()
    T.eq(inst.place.h, ns.Threat.SizesFor(inst.store, inst.place.s).h, "the placement carries the full height")
    T.eq(inst.fullH, inst.place.h, "laid out at it")
    fight(false)
    settle(inst)
end)

T.test("threat fix: beside, the docked width and the docked-to meter come through the placement (round 2)", function()
    local _, ns, inst = real()
    T.eq(inst.place.w, 200, "the docked width")
    T.eq(inst.p.w, ns.Layout.Px(200, inst.place.s))
    local id = ns.Daylight.Meter.AddWindow(ns.Daylight.Meter.Presets()[1][1])
    ns.Meter.Apply()
    stub.RunTimers()
    inst.store.dockTo = id
    ns.Threat.Update()
    T.truthy(inst.place.frame == ns.Meter.Panel(id).frame, "an update alone moves it to the other meter")
    T.truthy(ns.Threat.Dock().frame == ns.Meter.Panel(id).frame)
    inst.store.dockW = 260
    ns.Threat.Update()
    T.eq(inst.place.w, 260)
    T.eq(inst.p.w, ns.Layout.Px(260, inst.place.s), "an update alone draws the new width")
end)

T.test("threat fix: a fight while the module is off still clears the tab's choice (round 2)", function()
    local _, ns, inst = real()
    inst.tab:GetScript("OnClick")(inst.tab)
    settle(inst)
    T.eq(inst.manual, true, "out by hand out of combat")
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    T.falsy(inst.p.frame:IsShown(), "the module off")
    fight(true)
    fight(false)
    T.isnil(inst.manual, "the fight cleared the choice while the module was off")
    ns.mod.db.threat.enabled = true
    ns.Threat.Apply()
    stub.RunTimers()
    settle(inst)
    T.falsy(ns.Threat.Wanted(), "the rule wants it in")
    T.eq(inst.slide.p, 0, "so it is in")
    T.falsy(inst.p.frame:IsShown())

    -- With no fight in between, the choice holds across the module's off and on.

    inst.tab:GetScript("OnClick")(inst.tab)
    settle(inst)
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    ns.mod.db.threat.enabled = true
    ns.Threat.Apply()
    stub.RunTimers()
    settle(inst)
    T.eq(inst.manual, true, "held until the next fight")
    T.eq(inst.slide.p, 1)
    fight(true)
    T.isnil(inst.manual)
    fight(false)
    settle(inst)
end)
