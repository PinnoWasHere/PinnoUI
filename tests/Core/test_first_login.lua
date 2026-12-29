local stub = require("stub")
local W = require("import_world")

-- A player's first login with PinnoUI (Preset.lua, Daylight.OfferProfile, LeadGuide and OfferPage; Former.Keep): the setup
-- guide opens on PinnoUI's card, its button brings the whole look, and a profile the player has is never touched.

local NAME = "PinnoUI"
local SCREENS = { ["16:9"] = { 1920, 1080, 0.71 }, ["21:9"] = { 3440, 1440, 0.64 }, ["32:9"] = { 5120, 1440, 0.64 } }

local function press(b) b:GetScript("OnClick")(b, "LeftButton") end

local function login(file)
    W.asShipped = true
    local DUI, ns = W.load(file)
    W.asShipped = nil
    stub.FireEvent("EDIT_MODE_LAYOUTS_UPDATED")
    W.settle()
    return DUI, ns
end

-- Presses the guide's button and goes on until it has saved. The file after the reload's logout.
local function playNow(DUI)
    local I = DUI.Installer
    press(I.pages.welcome.go)
    for _ = 1, 20 do
        if I.flow.page == "finish" then break end
        I.Next()
    end
    T.eq(I.flow.page, "finish")
    return W.logout()
end

-- Where every piece with a size is: { key, shown, l, r, b, t } from the middle of the screen.
local function pieces(DUI)
    local M, out = DUI.Movers, {}
    for _, key in ipairs(M.Keys()) do
        local e, at = M.Get(key), DUI.DB.Positions()[key]
        local w, h = M.SizeOf(key)
        if not e.suspended and w > 1 and h > 1 then
            local x, y = at and at[1], at and at[2]
            local point, ax, ay = at and at.at, at and at.ax, at and at.ay
            if not at then point, ax, ay = M.DefaultSpot(key) end
            local sign = M.ANCHOR_SIGN[point]
            if sign then x, y = ax - sign[1] * w / 2, ay - sign[2] * h / 2 end
            if x then
                out[#out + 1] = { key = key, shown = e.frame:IsVisible(), l = x - w / 2, r = x + w / 2, b = y - h / 2, t = y + h / 2 }
            end
        end
    end
    return out
end

-- Pieces that never show together: Daylight UI's own group frames PinnoUI's stand in for, the party and a raid, and one
-- raid size at a time (Daylight UI's spots stay as its fit leaves them). The reminders are off, and the welcome line and the notes come and go over the empty middle.
local GROUPS = { "^unitframes%.arena$", "^unitframes%.party$", "^unitframes%.raid", "^plugin%.PinnoUI%.party$", "^plugin%.PinnoUI%.raid" }
local PASSING = { ["buffs.reminders"] = true, welcome = true, ["combattext.notes"] = true }
local function group(key)
    for _, p in ipairs(GROUPS) do if key:find(p) then return true end end
    return false
end

local function apart(a, b)
    if a.key:find("^unitframes%.") and group(a.key) or b.key:find("^unitframes%.") and group(b.key) then return true end
    if group(a.key) and (group(b.key) or b.key == "plugin.PinnoUI.arena") or group(b.key) and a.key == "plugin.PinnoUI.arena" then return true end
    if PASSING[a.key] and PASSING[b.key] then return true end
    return a.l >= b.r - 1 or b.l >= a.r - 1 or a.b >= b.t - 1 or b.b >= a.t - 1
end

for shape, screen in pairs(SCREENS) do
    T.test("first login at " .. shape .. ": one button brings the PinnoUI look, all of it on the screen", function()
        W.screen = screen
        local DUI = login()
        local page = DUI.Installer.pages.welcome
        T.eq(page.picked, "pack:" .. NAME, "PinnoUI's card is picked")
        T.truthy(page.go:IsShown(), "with its button")
        local file = playNow(DUI)
        local ns
        DUI, ns = login(file)
        T.eq(DUI.DB.ActiveName(), NAME)
        T.falsy(DUI.InstallerUI.IsShown(), "nothing is asked again")
        for _, k in ipairs({ "player", "target", "party", "raid", "plates", "actionbars", "minimap", "buffs", "windows" }) do
            T.truthy(ns.IsOn(k .. ".enabled"), k .. " is on")
        end
        local player = ns.mod.db.instances.player
        T.eq(ns.Player.Settings()["auras.maxBuffs"], 5, "five buffs over the player frame")
        T.eq(ns.Player.Settings()["auras.buffTimed"], true, "each with a timer, so no mount")
        T.eq(player.inherited, true, "the rest of the frame is set up as ever")
        local w, h = UIParent:GetWidth() / 2 + 1, UIParent:GetHeight() / 2 + 1
        local all = pieces(DUI)
        T.truthy(#all > 30, "the pieces are measured")
        for i, a in ipairs(all) do
            T.truthy(a.l > -w and a.r < w and a.b > -h and a.t < h,
                ("%s is on the screen: %.0f to %.0f, %.0f to %.0f"):format(a.key, a.l, a.r, a.b, a.t))
            for j = i + 1, #all do
                local b = all[j]
                T.truthy(not (a.shown and b.shown) or apart(a, b), a.key .. " is clear of " .. b.key)
            end
        end
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
        W.screen = nil
    end)
end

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
