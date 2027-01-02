local stub = require("stub")
local W = require("import_world")
local F = require("first_login")
local NAME, login, playNow, daylightOnly = F.NAME, F.login, F.playNow, F.daylightOnly

-- A player's first login with PenUltimate UI (Preset.lua, Daylight.OfferProfile and LeadGuide; Setup/; Former.Keep): the setup guide's
-- button brings the whole look (test_first_login_shapes.lua) and goes on into PenUltimate UI's own setup, and a profile the player has is
-- never touched.

T.test("first login: the ready-made profile shows class and spec icons over friendly names and on the meter", function()
    local DUI, ns = login(playNow((login())))
    T.eq(DUI.DB.ActiveName(), NAME)
    T.truthy(ns.Daylight.ClassIconsHeld(), "PenUltimate UI's icons")
    T.eq(DUI:GetModule("Nameplates").db.friendly.classIcon, "above")
    local badge = ns.Meter.Panel("main").o.badge
    T.truthy(badge and badge.size >= 16 and badge.alpha == 1, "a meter row has room for one")
    local px = 18 * ns.Layout.PxPerUnit()
    T.eq(table.concat({ DUI.Style.ClassIcon("MAGE", 64) }, " "), table.concat({ ns.Media.ClassSymbol("MAGE", px, 64) }, " "), "the guild's list")
end)

T.test("PenUltimate UI on a character already set up: its setup opens by itself, and closing it changes nothing and ends the asking", function()
    local DUI, ns = login(daylightOnly())
    T.falsy(DUI.InstallerUI.IsShown(), "Daylight UI's own guide stays closed")
    T.truthy(ns.Setup.IsOpen())
    T.eq(ns.Setup.Window().page, "cover")
    ns.Setup.Close()
    local after = W.logout()
    T.eq(after.profileData["DPS/Tank"].modules.ActionBars.look.border, 4, "the player's own profile is as it was")
    DUI, ns = login(after)
    T.eq(DUI.DB.ActiveName(), "DPS/Tank")
    T.falsy(ns.IsOn("enabled"), "PenUltimate UI draws nothing")
    T.falsy(ns.Setup.IsOpen())
    SlashCmdList.PENULTIMATEUI("setup")
    T.truthy(ns.Setup.IsOpen(), "/puui setup brings it back")
end)

T.test("after the guide's one button PenUltimate UI's setup goes on at its first question, once", function()
    local DUI, ns = login(playNow((login())))
    T.eq(DUI.DB.ActiveName(), NAME)
    T.truthy(ns.IsOn("enabled"), "it is on already")
    T.truthy(ns.Setup.IsOpen())
    T.eq(ns.Setup.Window().page, "colors")
    T.eq(#ns.Setup.Window().steps, 3, "its places are PenUltimate UI's already")
    ns.Setup.Close()
    DUI, ns = login(W.logout())
    T.truthy(ns.IsOn("enabled"))
    T.falsy(ns.Setup.IsOpen())
end)

-- The switches of the windows that are off, by id.
local function dark(ns)
    local out = {}
    for _, w in ipairs(ns.Style.WINDOW.switches) do
        if not ns.IsOn("windows." .. w[1] .. "On") then out[#out + 1] = w[1] end
    end
    return table.concat(out, " ")
end

T.test("every window is dressed for a Daylight UI player new to PenUltimate UI and with the one-button setup, and after a reload", function()
    for who, file in pairs({ ["his own profile"] = daylightOnly(), ["the one button"] = playNow((login())) }) do
        for _, when in ipairs({ "the first login", "the next" }) do
            local DUI, ns = login(file)
            T.eq(DUI.DB.ActiveName() == NAME, who == "the one button", "fixture: " .. who)
            T.eq(dark(ns), "", who .. ", " .. when)
            file = W.logout()
        end
    end
end)

T.test("a tester whose windows a test version turned off gets them back once; any other choice stays", function()
    local SAVED = "npc craft bags bank viewer book guild social journal tracker details card map"
    local ALL = "bags book craft guild map tracker"
    local clean = login(daylightOnly()) and W.logout()
    local function tested(start, change)
        local file = W.copy(clean)
        local mod = file.profileData["DPS/Tank"].modules.PenUltimateUI
        mod.start, mod.windows = start, { schema = 7 }
        for id in SAVED:gmatch("%a+") do mod.windows[id .. "On"] = false end
        if change then change(mod.windows) end
        return file
    end

    local DUI, ns = login(tested(1))
    T.eq(dark(ns), "", "all on again")
    for id in ALL:gmatch("%a+") do DUI:Set("PenUltimateUI", "windows." .. id .. "On", false) end
    DUI, ns = login(W.logout())
    T.eq(dark(ns), ALL, "turned off after it: they stay off")

    DUI, ns = login(tested(1, function(w) w.bagsOn = nil end))
    T.eq(dark(ns), (ALL:gsub("bags ", "")), "one was turned back on: the rest stay as they are")
    DUI, ns = login(tested(1, function(w) w.otherOn = false end))
    T.eq(dark(ns), "other " .. ALL, "one more was turned off: all stay as they are")
    DUI, ns = login(tested(0))
    T.eq(dark(ns), ALL, "a player from before the new defaults")
end)

T.test("a player from before the new defaults keeps every part as it was, and is asked nothing", function()
    local file = daylightOnly()
    file.profileData["DPS/Tank"].modules.PenUltimateUI = { player = { enabled = true }, comic = 1 }
    local DUI, ns = login(file)
    T.falsy(DUI.InstallerUI.IsShown())
    T.falsy(ns.Setup.IsOpen())
    T.truthy(ns.IsOn("player.enabled"))
    for _, k in ipairs({ "target", "party", "raid", "plates", "actionbars", "minimap", "buffs", "windows", "tooltips" }) do
        T.falsy(ns.IsOn(k .. ".enabled"), k .. " stays off")
    end
    T.eq(DUI:Get("PenUltimateUI", "minimap.size"), 250)
end)
