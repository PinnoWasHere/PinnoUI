local stub = require("stub")
local W = require("profiles_world")

-- The way back from the last switch (PenUltimateUI/Settings/Profiles.lua GoBack): the settings and places of just before it, never in
-- the place of a profile that was changed since.

local PRE = "plugin.PenUltimateUI."
local function same(want, got, what) T.eq(table.concat(W.changes(want, got), "\n"), "", what) end
local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- A bad profile in use, from a session with Default as want.
local function bad()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("minimap.textSize", 30)
    ns.Daylight.Mover.SetSpot(PRE .. "player", 40, 50)
    ns.Profiles.SetKind(W.id(ns, "Default"), "full")
    ns.Profiles.Copy(W.id(ns, "Default"), "Bad")
    local e = select(2, W.id(ns, "Bad"))
    e.settings.instances.meter_main.background, e.settings.minimap.textSize = "bad", 5
    DUI, ns = W.reload(DUI)
    local want = W.state(DUI, ns)
    DUI, ns = W.use(DUI, ns, "Bad")
    T.truthy(#stub.errors > 0, "fixture: it raises")
    T.eq(ns.Profiles.Active(), "Bad", "and it is kept until the player goes back")
    stub.errors = {}
    return DUI, ns, want
end

T.test("profiles: /puui back puts back the settings and places from before the switch, and again undoes that", function()
    local DUI, ns, want = bad()
    ns.Daylight.SetOwn("minimap.textSize", 6)
    local left = W.state(DUI, ns)
    T.truthy(ns.Profiles.BackSays():find("when you used Default. Bad keeps what you changed in it.", 1, true), ns.Profiles.BackSays())
    SlashCmdList.PENULTIMATEUI(" Back ")
    T.eq(W.db(ns).minimap.textSize, 30, "at once")
    T.eq(ns.IsOn("enabled"), false, "PenUltimate UI is down")
    stub.errors = {}
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Default")
    same(want, W.state(DUI, ns), "as it was")
    errors()
    T.eq(#ns.Profiles.List(), 2)

    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Bad")
    same(left, W.state(DUI, ns), "and the edits made there")
    stub.errors = {}
end)

T.test("profiles: /puui back with no switch to go back from saves nothing", function()
    local DUI, ns = W.fresh()
    SlashCmdList.PENULTIMATEUI("back")
    for _ = 1, 3 do stub.RunTimers() end
    T.isnil(W.mine(DUI).pinlineProfile)
    T.isnil(W.db(ns).profiles)
    T.eq(ns.IsOn("enabled"), true)
    errors()
end)

T.test("profiles: Go back works when every module of PenUltimate UI raises", function()
    local DUI, ns, want = bad()
    for _, m in ipairs({ "Player", "Meter", "Threat", "XPBar", "Party", "Raid", "Media", "Windows", "Portrait" }) do
        for k, f in pairs(ns[m]) do if type(f) == "function" and k:find("^Apply") then ns[m][k] = function() error("broken") end end end
    end
    ns.ChatPanel.Settle = function() error("broken") end
    ns.Workspace.Close, ns.Workspace.Open = function() error("broken") end, nil
    SlashCmdList.PENULTIMATEUI("back")
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Default")
    same(want, W.state(DUI, ns))
end)

T.test("profiles: going back keeps a profile that was changed since, and says so first", function()
    local DUI, ns = W.fresh()
    ns.Profiles.SetKind(W.id(ns, "Default"), "full")
    ns.Daylight.SetOwn("minimap.textSize", 30)
    ns.Profiles.Create("Raid", "full")
    DUI, ns = W.reload(DUI)
    local want = W.state(DUI, ns)
    T.eq(ns.Profiles.HasBack(), false)
    DUI, ns = W.use(DUI, ns, "Raid")

    -- Another character's switches and edits, on the same Daylight UI profile.
    local mine = W.mine(DUI).pinlineProfile
    W.mine(DUI).pinlineProfile = nil
    DUI, ns = W.use(DUI, ns, "Default")
    ns.Daylight.SetOwn("minimap.textSize", 44)
    for _, back in ipairs({ false, true }) do
        -- Default as it was left, then in use.
        if not back then DUI, ns = W.use(DUI, ns, "Raid") end
        W.mine(DUI).pinlineProfile = W.deep(mine)
        T.truthy(ns.Profiles.BackSays():find("Default was changed since. It stays as it is now, and what comes back is saved as Default (2).", 1, true),
            ns.Profiles.BackSays())
        T.eq(ns.Profiles.GoBack(), true)
        DUI, ns = W.reload(DUI)
        T.eq(ns.Profiles.Active(), "Default (2)")
        same(want, W.state(DUI, ns))
        DUI, ns = W.use(DUI, ns, "Default")
        T.eq(ns.mod.db.minimap.textSize, 44, "the newer edits are there")
        T.eq(ns.Profiles.Delete(W.id(ns, "Default (2)")), true)
    end

    -- Deleted since: it is made again.
    DUI, ns = W.use(DUI, ns, "Raid")
    T.eq(ns.Profiles.Delete(W.id(ns, "Default")), true)
    T.truthy(ns.Profiles.BackSays():find("made again as Default.", 1, true), ns.Profiles.BackSays())
    ns.Profiles.GoBack()
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Default")
    T.eq(ns.mod.db.minimap.textSize, 44)
    errors()
end)
