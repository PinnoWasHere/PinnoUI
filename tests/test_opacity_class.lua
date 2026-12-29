local stub = require("stub")
local O = require("opacity_audit")
local U = require("unit_parity")
local S = require("surface_parity")

-- The opacities of what only one class or the action bars have (opacity_audit.lua).

T.test("opacity: druid bars: 100% is full and 0% is none", function()
    local w = O.whole(U.load({ class = "DRUID", form = "cat" }))
    stub.knownSpells[5487], stub.knownSpells[768] = true, true
    w.DUI:Set("UnitFrames", "druid.enabled", true)
    w.DUI:Set("UnitFrames", "druid.layout", "over")
    w.ns.Daylight.SetOwn("druidBars.enabled", true)
    w.ns.Druid.Apply()
    stub.RunTimers()
    O.check(O.page(w, "druidbars", { tabs = { "Look" }, only = function(e)
        return not e.label:find("faint part")       -- Daylight UI's own, 10 to 60%
    end }))
end)

T.test("opacity: totems: 100% is full and 0% is none", function()
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, before = function()
        S.before()
        require("abworld").world()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN" } })
    end })
    stub.RunTimers()
    ns.Daylight.SetOwn("totems.enabled", true)
    ns.Totems.Apply()
    stub.RunTimers()
    O.check(O.page(O.world(DUI, ns), "totems", { tabs = { "Look" } }))
end)

T.test("opacity: action bar panels: 100% is full and 0% is none", function()
    local w = O.whole(require("bars_parity").load())
    w.DUI:Set("ActionBars", "look.back", true)
    O.check(O.page(w, "actionbars", { tabs = { "Look" }, setup = O.lit() }), {
        { "Ready flash opacity", "a light that comes and goes: test_cooldown_keys.lua measures it" } })
end)
