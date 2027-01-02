local stub = require("stub")
local W = require("profiles_world")

-- Every switch turns PenUltimate UI off until the reload, and Daylight UI lays its buff bars out again on the next frame.
T.test("profiles: Daylight UI's buff bars lay out in its own rows after every switch, and with the tags' room after the reload", function()
    local DUI, ns = W.fresh()
    local function rows(what, tagged)
        for _ = 1, 3 do stub.RunTimers() end
        T.eq(#stub.errors, 0, what .. ": " .. tostring(stub.errors[1]))
        local BL, laid = stub.buffs, 0
        for _, bar in ipairs({ BL.Bar, BL.DebuffBar }) do
            local gap, own = bar:GroupLayout(1).lineSpacing, bar:Setting("spacing")
            local room = ns.AuraPaper.Drop(ns.PlayerAuras.PaperLook(function(_, d) return d end, { tagged = true, buff = true }), (bar:Size()))
            T.eq(math.abs(gap - own - room) < 1e-6, tagged, what .. ": the tags' room")
            T.falsy(bar.scheduled, what .. ": its layout ran")
            laid = laid + (bar.frame and 1 or 0)
        end
        T.eq(laid, 2, what)
    end
    rows("before", true)
    ns.Profiles.Copy(W.id(ns, "Default"), "Raid")
    ns.Profiles.Create("New")
    for _, step in ipairs({ { "to a copy", "Raid" }, { "back", "Default" }, { "to a new one", "New" }, { "back from it" } }) do
        local ok, why
        if step[2] then ok, why = ns.Profiles.Use(W.id(ns, step[2])) else ok, why = ns.Profiles.GoBack() end
        T.eq(ok, true, step[1] .. ": " .. tostring(why))
        rows(step[1], false)
        DUI, ns = W.reload(DUI)
        rows(step[1] .. ", reloaded", true)
    end
end)
