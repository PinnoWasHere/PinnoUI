local stub = require("stub")
local W = require("profiles_world")
local R = require("renamed_world")

-- Renamed.lua after the first load, and what else follows the name (the rest: test_renamed.lua).

local PLAYER, old, played, errors, each = R.PLAYER, R.old, R.played, R.errors, R.each

each("renamed: it comes along once, so a later change and a reset place hold", function()
    local _, saved = played()
    local DUI, ns = W.load(old(saved))
    ns.Daylight.SetOwn("minimap.textSize", 23)
    DUI.DB.Positions()[PLAYER] = nil
    DUI, ns = W.reload(DUI)
    T.eq(ns.Get("minimap.textSize"), 23)
    T.eq(DUI.DB.Positions()[PLAYER], nil)
    errors()
end)

each("renamed: a pick of ours in Daylight UI's settings follows, and so does the damage font", function()
    local _, saved = played()
    local file = old(saved)
    for _, p in pairs(file.profileData) do
        p.modules.UnitFrames = { party = { style = R.OLD .. ":party", sizes = { [R.OLD .. ":party"] = { 120, 40 } } } }
    end
    local font = "Interface\\AddOns\\" .. R.OLD .. "\\Media\\Fonts\\AsapCondensed-600.ttf"
    local ns = { }
    file.damageFont = font
    local was = _G.DAMAGE_TEXT_FONT
    _G.DaylightUIDB, _G.DAMAGE_TEXT_FONT = file, font
    assert(loadfile(stub.PLUGIN_DIR .. "Renamed.lua"))("PenUltimateUI", ns)
    local party = select(2, next(file.profileData)).modules.UnitFrames.party
    local now = _G.DAMAGE_TEXT_FONT
    _G.DAMAGE_TEXT_FONT = was
    T.eq(party.style, "PenUltimateUI:party")
    T.eq(party.sizes["PenUltimateUI:party"][1], 120)
    T.eq(file.damageFont, "Interface\\AddOns\\PenUltimateUI\\Media\\Fonts\\AsapCondensed-600.ttf")
    T.eq(now, file.damageFont)
end)

T.test("renamed: PinlineUI's settings already brought to PinnoUI come along as they are in PinnoUI", function()
    R.OLD = "PinnoUI"
    local _, saved = played()
    local file = old(saved)
    for _, p in pairs(file.profileData) do
        p.modules.PinlineUI = { movedTo = "PinnoUI", minimap = { textSize = 5 } }
        p.positions["plugin.PinlineUI.player"] = { 1, 2 }
    end
    local _, ns = W.load(file)
    T.eq(ns.Get("minimap.textSize"), 11)
    T.eq((ns.Daylight.Mover.Saved(PLAYER)), 40)
    errors()
end)
