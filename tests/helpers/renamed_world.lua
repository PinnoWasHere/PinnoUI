local stub = require("stub")
local W = require("profiles_world")

-- A player's saved settings under the addon's earlier names, for the tests of Renamed.lua.

local R = { PLAYER = "plugin.PenUltimateUI.player", NAMES = { "PinlineUI", "PinnoUI" } }

-- The old name of the test that runs.
R.OLD = "PinnoUI"

function R.errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- v as the addon saved it under its old name.
function R.old(v)
    if type(v) == "string" then return (v:gsub("PenUltimateUI", R.OLD)) end
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[R.old(k)] = R.old(x) end
    return t
end

-- A session with settings, places, a scaled frame and a second profile of its own: what it shows, what it saves,
-- its list of profiles and what Daylight UI shares of it.
function R.played()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("minimap.textSize", 11)
    ns.Daylight.Mover.SetSpot(R.PLAYER, 40, 50)
    ns.Daylight.Mover.SetPieceScale(R.PLAYER, 1.5)
    ns.Profiles.Copy(W.id(ns, "Default"), "Raid")
    ns.Profiles.SetKind(W.id(ns, "Raid"), "full")
    ns.Daylight.SetOwn("minimap.textSize", 30)
    ns.Daylight.Mover.SetSpot(R.PLAYER, -100, -20)
    DUI, ns = W.use(DUI, ns, "Raid")
    local want, list, shared = W.state(DUI, ns), W.text(ns.mod.db.profiles), W.deep(DUI.Profiles.Snapshot())
    return want, W.logout(DUI), list, R.old(shared)
end

-- A test for each old name.
function R.each(name, fn)
    for _, was in ipairs(R.NAMES) do T.test(name .. ", from " .. was, function() R.OLD = was fn() end) end
end

return R
