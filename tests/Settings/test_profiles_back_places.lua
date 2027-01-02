local stub = require("stub")
local W = require("profiles_world")

-- The way back from the last switch (PenUltimateUI/Settings/Profiles.lua GoBack): the settings and places of just before it, never in
-- the place of a profile whose places alone were changed since. More in test_profiles_back.lua.

local PRE = "plugin.PenUltimateUI."
local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

T.test("profiles: Go back never takes the place of a full setup whose places alone were changed since", function()
    local DUI, ns = W.fresh()
    ns.Profiles.SetKind(W.id(ns, "Default"), "full")
    ns.Daylight.Mover.SetSpot(PRE .. "player", 40, 50)
    ns.Profiles.Copy(W.id(ns, "Default"), "Raid")
    DUI, ns = W.reload(DUI)

    -- Its look used once first, so every setting is written down and only the places differ later.
    for _, how in ipairs({ "look", "full" }) do
        DUI, ns = W.use(DUI, ns, "Raid")
        DUI, ns = W.use(DUI, ns, "Default", how)
    end
    DUI, ns = W.use(DUI, ns, "Raid")
    local mine = W.deep(W.mine(DUI).pinlineProfile)

    -- Another character moves a frame in Default, then uses and leaves its look over the places of before.
    DUI, ns = W.use(DUI, ns, "Default")
    ns.Daylight.Mover.SetSpot(PRE .. "player", 200, 210)
    DUI, ns = W.use(DUI, ns, "Raid")
    ns.Daylight.Mover.SetSpot(PRE .. "player", 40, 50)
    DUI, ns = W.use(DUI, ns, "Default", "look")
    DUI, ns = W.use(DUI, ns, "Raid")
    W.mine(DUI).pinlineProfile = mine
    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Default (2)")
    DUI, ns = W.use(DUI, ns, "Default")
    T.near((ns.Daylight.Mover.Saved(PRE .. "player")), 200, 0.5, "the newer place is there")
    errors()
end)
