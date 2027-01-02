local W = require("import_world")
local F = require("first_login")
local login, daylightOnly = F.login, F.daylightOnly

-- Healer Mana on the first login of a player from before it (Former.lua).

T.test("retail's healer mana list goes with the group frames of a player from before it", function()
    for _, was in ipairs({ { party = false, on = false }, { party = true, on = true } }) do
        local file = daylightOnly()
        file.profileData["DPS/Tank"].modules.PenUltimateUI = { party = { enabled = was.party }, comic = 1 }
        local _, ns = login(file)
        T.eq(ns.IsOn("healerMana.enabled"), was.on and ns.Daylight.Retail(), "party " .. tostring(was.party))
        ns.mod.db.party.enabled = false
        _, ns = login(W.logout())
        T.eq(ns.IsOn("healerMana.enabled"), was.on and ns.Daylight.Retail(), "looked at once")
    end
end)
