local stub = require("stub")
local W = require("plates_world")

-- The cast bar under an enemy's nameplate in PenUltimate UI's look (PenUltimateUI/Nameplates/PlateCast.lua), on Daylight UI's real Nameplates module.

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function start(p, o)
    local u = stub.units[p.unit]
    u.cast, u.channel = nil, nil
    o = o or {}
    u[o.channel and "channel" or "cast"] = { name = "Shadow Bolt", texture = 1, notInterruptible = o.locked,
        duration = stub.Duration(3) }
    stub.FireEvent(o.channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", p.unit)
    stub.RunTimers()
end

local function load(o)
    local DUI, ns = W.load(o)
    local p = W.show("nameplate1", W.mob())
    return DUI, ns, p, ns.Plates.States()[p]
end

local function rgb(c) return ("%.3f %.3f %.3f"):format(c[1], c[2], c[3]) end

T.test("plate cast: a slanted bar on the cast's own clock, with Daylight UI's strip out of sight and its texts over it", function()
    local _, ns, p, s = load()
    T.falsy(s.cast, "nothing made before a cast")
    start(p)
    local r, c = s.cast, p.cast
    T.truthy(r.on and r.bar:IsVisible())
    T.eq(c.bar:GetAlpha(), 0, "the strip")
    T.eq(c.body.holder:GetAlpha(), 0, "its border")
    T.eq(r.bar.__timer and r.bar.__timer.duration or r.bar.__duration, c.bar.__timer and c.bar.__timer.duration or c.bar.__duration, "one clock")
    local v = r.m.last
    T.truthy(v.cut > 0 and v.tail.cut == v.cut, "both ends lean")
    T.eq(("%.4f"):format(v.cut / v.h), ("%.4f"):format(s.bodySpec.cut / s.bodySpec.h), "as steep as the health bar")
    T.eq(r.w, (ns.Daylight.Plates.BarBox(p)), "as wide")
    T.eq(rgb(v.stops[1]), rgb(ns.Style.CAST.states.normal[1]))
    T.truthy(r.m.print.burst:IsShown(), "the burst")

    -- The client moves a frame's children with it, and the stub leaves them where they were made: the strip stands one over its frame.

    local over = c:GetFrameLevel() + 1 + c.over:GetFrameLevel() - c.bar:GetFrameLevel()
    T.truthy(over > r.m.print.burst:GetFrameLevel(), "the texts stand over it")
    T.eq(c.kickMark.clip:GetParent(), c, "the interrupt's mark is not hidden with the strip")
    noErrors()
end)

T.test("plate cast: a channel, an interrupt and an interrupt on cooldown have their colors", function()
    local DUI, ns, p, s = load()
    local C = ns.Style.CAST.states
    start(p, { channel = true })
    T.eq(rgb(s.cast.m.last.stops[1]), rgb(C.channel[1]))
    start(p)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", p.unit)
    T.eq(rgb(s.cast.m.last.stops[1]), rgb(C.interrupted[1]))
    T.falsy(s.cast.m.last.comic.burst, "nothing travels any more")
    T.eq(s.cast.bar:GetValue(), 1, "a full bar")
    stub.RunTimers()
    DUI:Set("Nameplates", "castKickColor", true)
    local ready = DUI.Interrupt.Ready
    DUI.Interrupt.Ready = function() return true end
    start(p)
    T.eq(rgb(s.cast.m.last.stops[1]), rgb(C.normal[1]))
    DUI.Interrupt.Ready = function() return false end
    DUI.Fire("InterruptChanged")
    T.eq(rgb(s.cast.m.last.stops[1]), rgb({ DUI.Gradients.Mid("CAST_WAIT") }), "in the middle of the cast")
    DUI.Interrupt.Ready = ready
    noErrors()
end)

T.test("plate cast: whether a cast can be interrupted stays the client's to read", function()
    local DUI, ns, p, s = load()
    DUI:Set("Nameplates", "castKickColor", true)
    start(p, { locked = stub.Secret(true) })
    local flagged = s.cast.m.flagged
    if ns.Daylight.Retail() then
        T.truthy(flagged and flagged.on)
        start(p, { locked = true })
        T.eq(rgb(s.cast.m.last.stops[1]), rgb(ns.Style.CAST.states.protected[1]))
    else
        T.falsy(flagged and flagged.on, "Forever's answer is wrong for many casts")
    end
    noErrors()
end)

T.test("plate cast: Daylight UI's own look comes back with the setting, the plates' switch and another painter", function()
    local _, ns, p, s = load()
    local c = p.cast
    local function theirs(why)
        T.eq(c.bar:GetAlpha(), 1, why)
        T.eq(c.body.holder:GetAlpha(), 1, why)
        T.falsy(ns.Passage.Shown(s.cast.bar), why)
        T.eq(c.kickMark.clip:GetParent(), c.bar, why)
    end
    start(p)
    ns.mod.db.plates.castLook = "daylight"
    ns.Plates.Repaint()
    theirs("the setting")
    ns.mod.db.plates.castLook = "comic"
    ns.Plates.Repaint()
    T.eq(c.bar:GetAlpha(), 0)
    T.truthy(s.cast.bar:IsShown())
    W.switch(ns, false)
    theirs("the switch")
    W.switch(ns, true)
    T.eq(c.bar:GetAlpha(), 0)
    DaylightUI.API.For("Claimant").Paint("platecast", function() end, { owns = { "fill" } })
    ns.Plates.Repaint()
    theirs("another painter")
    noErrors()
end)

T.test("plate cast: a color picked for every cast bar reaches the plate", function()
    local _, ns, p, s = load()
    start(p)
    ns.Links.SetGlobal("cast.fillStart", { 0.1, 0.2, 0.3 })
    ns.Links.Changed("cast.fillStart")
    stub.RunTimers()
    T.eq(rgb(s.cast.m.last.stops[1]), "0.100 0.200 0.300")
    noErrors()
end)
