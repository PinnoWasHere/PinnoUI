local stub = require("stub")
local S = require("settings_off")

-- Scale and place of the unit frames set on their pages while the frame is off (docs/tasks/test-samples.yaml): each is saved
-- for the frame, which has it once on.

local INST = { player = "Production", target = "Target", focus = "Focus", focustarget = "FocusTarget", pet = "Pet", targettarget = "TargetTarget" }
local TAB = { player = "Layout", target = "Layout" }

local function settle() for _ = 1, 4 do stub.RunTimers() end end
local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function rows(ns, id)
    local out = {}
    S.each(ns, id, function(name, c) out[name] = c end)
    return out
end

local function turnOn(ns, id)
    ns.Workspace.Close()
    ns.Daylight.SetOwn(id .. ".enabled", true)
    settle()
    local I = ns.Player[INST[id]]
    T.truthy(I.StoodIn() and I.Running(), "fixture: " .. id .. " is on")
    return I.Frame().frame
end

for id, inst in pairs(INST) do
    T.test("settings while off: " .. id .. "'s Scale % is the frame's once on", function()
        local ns, DUI = S.world(id .. ".enabled", false)
        T.isnil(ns.Player[inst].Frame(), "fixture: no frame")
        local key = ns.Layout.MoverKey(ns.Player[inst].key)
        T.isnil(DUI.Movers.Get(key), "fixture: no mover")
        ns.Controls.Set(rows(ns, id)[(TAB[id] or "General") .. " / Scale %"], 140)
        T.near(ns.Daylight.Mover.PieceScale(key), 1.4, 1e-9)
        T.isnil(ns.Player[inst].Frame(), "still off")
        T.near(turnOn(ns, id):GetScale(), 1.4 * ns.Daylight.Mover.Scale(nil), 1e-6)
        noErrors()
    end)

    T.test("settings while off: " .. id .. "'s Reset position forgets the saved spot", function()
        local ns, DUI = S.world(id .. ".enabled", false)
        local I = ns.Player[inst]
        local key = ns.Layout.MoverKey(I.key)
        local parts = { key, ns.Layout.MoverKey(I.description.powerMover) }
        if id == "player" then parts[3] = ns.Layout.MoverKey(ns.PlayerTiming.MOVER) end
        if id == "target" then parts[3], parts[4] = ns.Layout.MoverKey("target.cast"), ns.Layout.MoverKey(ns.TargetSignals.MOVER) end
        for _, k in ipairs(parts) do DUI.DB.Positions()[k] = { 321, 123 } end
        local c = rows(ns, id)[(TAB[id] or "General") .. " / Reset position"]
        T.falsy(S.Rests(c), "it takes a click")
        c.o.run()
        for _, k in ipairs(parts) do T.isnil(ns.Daylight.Mover.Saved(k), k) end
        T.isnil(ns.Layout.Peek(I.key), "and makes no settings")
        turnOn(ns, id)
        T.isnil(ns.Daylight.Mover.Saved(key))
        noErrors()
    end)
end

T.test("settings while off: a scale picked before first use wins over Daylight UI's frame's, 100% too", function()
    for _, pick in ipairs({ 100, 150, false }) do
        local ns, DUI = S.world("target.enabled", false)
        DUI.DB.General().frameScales = { ["unitframes.target"] = 1.2 }
        local c = rows(ns, "target")["Layout / Scale %"]
        if pick == 100 then
            ns.Controls.Set(c, 120)
            c.o.reset.run()
        elseif pick then
            ns.Controls.Set(c, pick)
        end
        T.near(turnOn(ns, "target"):GetScale(), (pick and pick / 100 or 1.2) * ns.Daylight.Mover.Scale(nil), 1e-6, tostring(pick))
        noErrors()
    end
end)

T.test("settings while off: a scale drag that is canceled leaves nothing", function()
    local ns, DUI = S.world("focus.enabled", false)
    local c = rows(ns, "focus")["General / Scale %"]
    local saved = S.text(DUI.DB.Active())
    local keep = c.o.keep()
    c.o.set(130)
    T.truthy(keep.undo())
    T.isnil(ns.Daylight.Mover.SavedScale(ns.Layout.MoverKey("focus")))
    T.eq((S.text(DUI.DB.Active()):gsub("frameScales={}", "")), (saved:gsub("frameScales={}", "")))
    noErrors()
end)

T.test("settings while off: target of target's X and Y are its place once on", function()
    local ns = S.world("targettarget.enabled", false)
    local all = rows(ns, "targettarget")
    local x, y = all["General / X from target (px)"], all["General / Y below target's top (px)"]
    T.near(x.o.get(), ns.TargetTarget.At().x, 1, "starts at its dock")
    T.near(y.o.get(), ns.TargetTarget.At().y, 1)
    x.o.set(250)
    y.o.set(-60)
    T.near(x.o.get(), 250, 1)
    T.near(y.o.get(), -60, 1)
    turnOn(ns, "targettarget")
    local ox, oy = ns.TargetTarget.Offset()
    T.near(ox, 250, 2)
    T.near(oy, -60, 2)
    noErrors()
end)

T.test("settings while off: a locked mover and a fight still hold the place", function()
    local ns, DUI = S.world("pet.enabled", false)
    local key = ns.Layout.MoverKey("pet")
    local c = rows(ns, "pet")["General / Reset position"]
    T.falsy(S.Rests(c))
    DUI.DB.General().frameLocks = { [key] = true }
    T.truthy(S.Rests(c), "locked")
    DUI.DB.General().frameLocks = nil
    stub.EnterCombat()
    T.truthy(S.Rests(c), "in a fight")
    stub.LeaveCombat()
    T.falsy(S.Rests(c))
end)

T.test("settings while off: Raid's Reset position resets the size on the page and leaves the others", function()
    local ns, DUI = S.world("raid.enabled", false)
    local Key, P = ns.Layout.MoverKey, DUI.DB.Positions()
    T.isnil(ns.Raid.Spot(20), "fixture: never built")
    P[Key("raid")] = { 50, 60 }
    rows(ns, "raid")["General / Reset position"].o.run()
    T.isnil(ns.Daylight.Mover.Saved(Key("raid20")))
    T.isnil(ns.Daylight.Mover.Saved(Key("raid")))
    for _, k in ipairs({ "raid10", "raid40" }) do T.eq(ns.Daylight.Mover.Saved(Key(k)), 50, k .. " keeps the spot they shared") end
    noErrors()
end)
