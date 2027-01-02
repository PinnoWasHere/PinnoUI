local stub = require("stub")

-- PenUltimate UI loads on top of Daylight UI (stub.LoadPlugin), registers as a
-- plugin and raises no error. The last test checks the Daylight UI checkout is the
-- pinned release.

local ADDON = "PenUltimateUI"
-- Every Daylight UI module on.
local ALL = {}
for _, m in ipairs({ "module", "actionbars", "buffs", "skins", "bags", "nameplates", "tooltip", "qol",
                     "auctionhouse", "chat", "infopanel", "quests" }) do
    ALL[m] = true
end

-- Is an error raised in one of the plugin's files? Lua cuts a long chunk name to
-- "...<its end>", so the place matches when it ends one of their paths.
local function inPlugin(e)
    local where = e:match("^(.-):%d+:")
    if not where then return true end
    local cut = where:find("^%.%.%.")
    where = where:gsub("^%.%.%.", "")
    local dir = stub.PLUGIN_DIR
    local _, files = stub.ReadToc(stub.PLUGIN_TOC)
    for _, f in ipairs(files) do
        local path = dir .. f
        if path == where or (cut and path:sub(-#where) == where) then return true end
    end
    return false
end

-- Errors that reached the error handler. With every module on, the bare fake
-- game (no bags, no XP) trips a few of Daylight UI's own files; those are its
-- tests' business, so allowDui keeps only errors raised in the plugin's files, or
-- with no place at all.
local function errors(allowDui)
    local out = {}
    for _, e in ipairs(stub.errors) do
        if not allowDui or inPlugin(e) then out[#out + 1] = e end
    end
    return table.concat(out, "\n")
end

local function registered(DUI, allowDui)
    local p = DUI.Plugins.list[ADDON]
    T.truthy(p, "PenUltimate UI registered with DaylightUI:RegisterPlugin")
    T.falsy(p.off, "Daylight UI's API fits what PenUltimate UI needs: " .. tostring(p.why))
    T.eq(p.addon, ADDON)
    T.eq(p.title, "PenUltimate UI", "the title from the .toc, the plugin tag taken off")
    T.falsy(p.untagged, "the .toc title carries (DaylightUI Plugin)")
    T.eq(p.version, stub.ReadToc(stub.PLUGIN_TOC).Version, "the version from the .toc")
    T.eq(errors(allowDui), "", "no error reached the error handler")
end

T.test("load: PenUltimate UI loads on Daylight UI's core and registers as a plugin", function()
    local DUI, ns = stub.LoadPlugin()
    T.truthy(DUI.Plugins, "Daylight UI's core loaded from " .. stub.DUI_ROOT)
    T.eq(type(ns), "table", "PenUltimate UI got its namespace")
    T.truthy(stub.loadedAddOns[ADDON], "PenUltimate UI counts as loaded")
    registered(DUI)
end)

T.test("load: PenUltimate UI loads with every Daylight UI module on", function()
    local DUI = stub.LoadPlugin(ALL)
    T.truthy(stub.actionbars, "the action bars module (the Cooldown Manager) loaded")
    registered(DUI, true)
end)

T.test("load: PenUltimate UI loads on the action bars with the game's own Cooldown Manager", function()
    local CW = require("cdmworld")
    local SHOUT, REND = 6673, 772
    local DUI, ns = stub.LoadPlugin({ actionbars = true, before = function()
        stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
        CW.Install({ with = SHOUT, known = { SHOUT, REND }, showAll = true })
    end })
    stub.RunTimers()
    T.eq(type(ns), "table", "PenUltimate UI got its namespace")
    T.truthy(_G.EssentialCooldownViewer, "the game's viewers are built")
    T.truthy(CW.Item(CW.ID(REND, 0)), "the game made Rend's cooldown icon")
    T.truthy(stub.actionbars.CdmData, "Daylight UI's Cooldown Manager loaded")
    registered(DUI)
end)

T.test("load: PenUltimate UI needs Daylight UI's API 1.32 and stays off below it", function()
    local DUI, ns = stub.LoadPlugin({ module = true, after = function(DUI) DUI.API.minor = 31 end })
    local p = DUI.Plugins.list[ADDON]
    T.truthy(p and p.off, "Daylight UI keeps PenUltimate UI off")
    T.falsy(ns.ready, "nothing of PenUltimate UI's runs")
    T.isnil(DUI:GetModule("PenUltimateUI"), "no module, so nothing is stood in")
end)

T.test("load: a Daylight UI older than the newest at PenUltimate UI's release keeps it off and tells the player to update", function()
    for _, case in ipairs({ { "3.0.5", true }, { "2.9", true }, { "3.1", true }, { "3.3", true }, { "3.4", false }, { "3.4.2", false }, { "4.0", false } }) do
        local DUI, ns = stub.LoadPlugin({ module = true, before = function() stub.addonMeta.DaylightUI = { Version = case[1] } end })
        local p = DUI.Plugins.list[ADDON]
        T.eq(p and p.off and true or false, case[2], case[1])
        T.eq(ns.ready == true, not case[2], case[1] .. ": PenUltimate UI runs")
        local told = false
        for _, m in ipairs(stub.chat) do told = told or tostring(m):find("needs a newer DaylightUI", 1, true) ~= nil end
        T.eq(told, case[2], case[1] .. ": told in chat")
    end
end)

T.test("load: the error filter keeps the plugin's errors and drops Daylight UI's", function()
    local dir = stub.PLUGIN_DIR
    local mine = dir .. "PenUltimateUI.lua"
    T.truthy(inPlugin(mine .. ":3: boom"), "an error in PenUltimateUI.lua")
    T.truthy(inPlugin("..." .. mine:sub(-20) .. ":3: boom"), "the same with its name cut short")
    T.truthy(inPlugin("boom"), "an error with no place")
    T.falsy(inPlugin(stub.DUI_ROOT .. "DaylightUI_Bags/Window.lua:1490: boom"), "an error in Daylight UI")
    T.falsy(inPlugin("...UI/DaylightUI_Bags/Window.lua:1490: boom"), "the same with its name cut short")
end)

T.test("load: PenUltimate UI's files load after Daylight UI's and before login", function()
    local order = {}
    local realFire = stub.FireEvent
    stub.FireEvent = function(event, ...)
        if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then order[#order + 1] = event .. " " .. tostring((...)) end
        return realFire(event, ...)
    end
    local ok, err = pcall(stub.LoadPlugin)
    stub.FireEvent = realFire
    assert(ok, err)
    T.eq(table.concat(order, ", "), "ADDON_LOADED DaylightUI, ADDON_LOADED PenUltimateUI, PLAYER_LOGIN nil")
end)

-- The harness loads Daylight UI's own fake game from the checkout, so its file lists
-- always match that checkout. What can drift is the checkout itself.
T.test("load: the Daylight UI checkout is the pinned release (tests/pin.lua)", function()
    local H = require("pu_harness")
    local meta = stub.ReadToc(stub.DUI_ROOT .. "DaylightUI.toc")
    T.eq(meta.Version, H.PIN.version, "DaylightUI.toc's version at " .. stub.DUI_ROOT
        .. " (check out " .. H.PIN.tag .. ", or move the pin and re-fit)")
end)
