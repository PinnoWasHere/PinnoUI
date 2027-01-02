local W = require("profiles_world")
local R = require("renamed_world")

-- Renamed.lua: what a player saved while the addon was called PinlineUI or PinnoUI is theirs under its new name.

local PLAYER, old, played, errors, each = R.PLAYER, R.old, R.played, R.errors, R.each

each("renamed: settings, places, sizes, profiles and the way back are as they were", function()
    local want, saved, list = played()
    local DUI, ns = W.load(old(saved))
    T.eq(table.concat(W.changes(want, W.state(DUI, ns)), "\n"), "")
    T.eq(W.text(ns.mod.db.profiles), list)
    T.eq((ns.Daylight.Mover.Saved(PLAYER)), 40)
    T.eq(ns.Profiles.HasBack(), true)
    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    T.near((ns.Daylight.Mover.Saved(PLAYER)), -100, 0.5, "the way back holds the places too")
    errors()
end)

each("renamed: every Daylight UI profile comes along, and the old name's settings stay as they were", function()
    local _, saved = played()
    local file = old(saved)
    local name = next(file.profileData)
    file.profileData.Other = W.deep(file.profileData[name])
    file.profileData.Other.modules[R.OLD].minimap.textSize = 17
    local was = W.deep(file.profileData.Other)
    local DUI = W.load(file)
    local p = DUI.DB.Root().profileData.Other
    T.eq(p.modules.PenUltimateUI.minimap.textSize, 17)
    T.eq(p.positions[PLAYER][1], 40)
    p.modules[R.OLD].movedTo = nil
    T.eq(W.text(p.modules[R.OLD]), W.text(was.modules[R.OLD]))
    T.eq(W.text(p.positions["plugin." .. R.OLD .. ".player"]), W.text(was.positions["plugin." .. R.OLD .. ".player"]))
    errors()
end)

each("renamed: it wins over an earlier addon's settings of the new name, and those are kept", function()
    local _, saved = played()
    local file = old(saved)
    for _, p in pairs(file.profileData) do
        p.modules.PenUltimateUI = { minimap = { textSize = 5 } }
        p.positions[PLAYER] = { 1, 2 }
    end
    local DUI, ns = W.load(file)
    T.eq(ns.Get("minimap.textSize"), 11)
    T.eq((ns.Daylight.Mover.Saved(PLAYER)), 40)
    T.eq(DUI.DB.Active().modules.PinnoUI.replaced.minimap.textSize, 5)
    errors()
end)
