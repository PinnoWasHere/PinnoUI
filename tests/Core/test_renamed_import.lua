local stub = require("stub")
local W = require("profiles_world")
local R = require("renamed_world")

-- Renamed.lua: a profile shared under an old name, and an addon of an old name that is still on.

local PLAYER, old, played, errors, each = R.PLAYER, R.old, R.played, R.errors, R.each

local function all(shared, DUI, without)
    local take = {}
    for _, p in ipairs(DUI.Profiles.Parts(shared)) do take[p.key] = p.key ~= without end
    return take
end

each("renamed: a profile shared under the old name imports whole", function()
    local want, _, _, shared = played()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("minimap.textSize", 9)
    T.truthy(DUI.Profiles.Check(shared))
    DUI.Profiles.ImportInto(shared, all(shared, DUI))
    DUI, ns = W.reload(DUI)
    T.eq(table.concat(W.changes(want, W.state(DUI, ns)), "\n"), "")
    errors()
end)

each("renamed: an old import without its places leaves the player's own, not the ones from before the new name", function()
    local _, saved, _, shared = played()
    local DUI, ns = W.load(old(saved))
    ns.Daylight.Mover.SetSpot(PLAYER, 77, 7)
    T.truthy(DUI.Profiles.Check(shared))
    DUI.Profiles.ImportInto(shared, all(shared, DUI, DUI.Profiles.POSITIONS))
    DUI, ns = W.reload(DUI)
    T.near((ns.Daylight.Mover.Saved(PLAYER)), 77, 0.5)
    errors()
end)

T.test("renamed: a font picked by its old menu name keeps its file", function()
    local _, ns = W.fresh()
    T.eq(ns.Media.Listed("lsm:Pinline 450"), "Pinline450")
    T.eq(ns.Media.Listed("lsm:Pinno 450"), "Pinline450")
    T.eq(ns.Media.Listed("lsm:Comic Page"), "Pinline450")
    T.eq(ns.Media.Listed("lsm:PinnoUI 500"), "AsapCondensed500")
end)

-- == An addon of an old name still on ==

-- The addon loaded beside an old one: on or off for this character.
local function beside(name, on, saved)
    local DUI, ns = W.load(saved, { before = function()
        stub.installedAddOns[name] = true
        C_AddOns[on and "EnableAddOn" or "DisableAddOn"](name, UnitGUID("player"))
    end })
    return DUI, ns
end

each("renamed: it stays off beside the old addon, touches nothing and asks; yes turns the old one off", function()
    local _, saved = played()
    local DUI, ns = beside(R.OLD, true, old(saved))
    T.eq(ns.ready, nil)
    T.eq(next(DUI.DB.Root().profileData) and DUI.DB.Active().modules.PenUltimateUI, nil)
    local ask = DUI.Widgets.Asking()
    T.truthy(ask and ask.text:find(R.OLD .. " is called PenUltimate UI now", 1, true))
    ask.onYes()
    T.eq(C_AddOns.GetAddOnEnableState(R.OLD, UnitGUID("player")), 0)
    errors()
end)

each("renamed: an old addon that is installed but off changes nothing", function()
    local _, saved = played()
    local DUI, ns = beside(R.OLD, false, old(saved))
    T.eq(ns.Get("minimap.textSize"), 11)
    T.eq(DUI.Widgets.Asking(), nil)
    errors()
end)
