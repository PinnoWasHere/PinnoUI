local stub = require("stub")
local W = require("import_world")
local F = require("first_login")
local NAME, login, playNow = F.NAME, F.login, F.playNow

-- A player's first login with PinnoUI (Preset.lua, Daylight.OfferProfile, LeadGuide and OfferPage; Former.Keep): the setup
-- guide's button brings the whole look (test_first_login_shapes.lua), and a profile the player has is never touched.

T.test("first login: the ready-made profile shows class and spec icons over friendly names and on the meter", function()
    local DUI, ns = login(playNow((login())))
    T.eq(DUI.DB.ActiveName(), NAME)
    T.truthy(ns.Daylight.ClassIconsHeld(), "PinnoUI's icons")
    T.eq(DUI:GetModule("Nameplates").db.friendly.classIcon, "above")
    local badge = ns.Meter.Panel("main").o.badge
    T.truthy(badge and badge.size >= 16 and badge.alpha == 1, "a meter row has room for one")
    local px = 18 * ns.Layout.PxPerUnit()
    T.eq(table.concat({ DUI.Style.ClassIcon("MAGE", 64) }, " "), table.concat({ ns.Media.ClassSymbol("MAGE", px, 64) }, " "), "the guild's list")
end)

-- A profile the player set up in Daylight UI before PinnoUI came.
local function daylightOnly()
    return W.without(function(D)
        D.Installer.Install("DPS/Tank")
        D:Set("ActionBars", "look.border", 4)
        D.Installer.MarkSeen()
    end, {})
end

T.test("PinnoUI on a character already set up: one page offers the look, as a new profile, once", function()
    local file = daylightOnly()
    local DUI, ns = login(file)
    T.truthy(DUI.InstallerPlugins.Running(), "the page shows")
    ns.me.UsePack(NAME)
    T.eq(DUI.Profiles.Chosen("character"), NAME)
    T.eq(DUI.DB.ActiveName(), "DPS/Tank", "nothing changes before the reload")
    DUI.InstallerUI.QuietHide()
    DUI.InstallerPlugins.OnClosed()
    local after = W.logout()
    T.eq(after.profileData["DPS/Tank"].modules.ActionBars.look.border, 4, "the player's own profile is as it was")
    DUI = login(after)
    T.eq(DUI.DB.ActiveName(), NAME)
    T.falsy(DUI.InstallerUI.IsShown(), "and it is not offered again")
end)

-- The switches of the windows that are off, by id.
local function dark(ns)
    local out = {}
    for _, w in ipairs(ns.Style.WINDOW.windows) do
        if not ns.IsOn("windows." .. ns.Style.WindowSwitch(w[1])) then out[#out + 1] = w[1] end
    end
    return table.concat(out, " ")
end

T.test("every window is dressed for a Daylight UI player new to PinnoUI and with the one-button setup, and after a reload", function()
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
    local ALL = "npc craft bags bank viewer book guild social journal tracker details card map"
    local clean = login(daylightOnly()) and W.logout()
    local function tested(start, change)
        local file = W.copy(clean)
        local mod = file.profileData["DPS/Tank"].modules.PinnoUI
        mod.start, mod.windows = start, { schema = 7 }
        for id in ALL:gmatch("%a+") do mod.windows[id .. "On"] = false end
        if change then change(mod.windows) end
        return file
    end

    local DUI, ns = login(tested(1))
    T.eq(dark(ns), "", "all on again")
    for id in ALL:gmatch("%a+") do DUI:Set("PinnoUI", "windows." .. id .. "On", false) end
    DUI, ns = login(W.logout())
    T.eq(dark(ns), ALL, "turned off after it: they stay off")

    DUI, ns = login(tested(1, function(w) w.bagsOn = nil end))
    T.eq(dark(ns), (ALL:gsub("bags ", "")), "one was turned back on: the rest stay as they are")
    DUI, ns = login(tested(1, function(w) w.otherOn = false end))
    T.eq(dark(ns), ALL .. " other", "one more was turned off: all stay as they are")
    DUI, ns = login(tested(0))
    T.eq(dark(ns), ALL, "a player from before the new defaults")
end)

T.test("a player from before the new defaults keeps every part as it was, and is offered nothing", function()
    local file = daylightOnly()
    file.profileData["DPS/Tank"].modules.PinnoUI = { player = { enabled = true }, comic = 1 }
    local DUI, ns = login(file)
    T.falsy(DUI.InstallerUI.IsShown())
    T.truthy(ns.IsOn("player.enabled"))
    for _, k in ipairs({ "target", "party", "raid", "plates", "actionbars", "minimap", "buffs", "windows", "tooltips" }) do
        T.falsy(ns.IsOn(k .. ".enabled"), k .. " stays off")
    end
    T.eq(DUI:Get("PinnoUI", "minimap.size"), 250)
end)
