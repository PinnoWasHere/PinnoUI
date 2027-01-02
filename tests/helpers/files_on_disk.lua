local stub = require("stub")
local RW = require("retailworld")
local exists = require("pu_harness").exists

-- Every texture and font PenUltimate UI asks for is on disk, on both games. A path put together at run time counts too: the game
-- draws nothing for a missing file and reports nothing. The release runs test_files_on_disk_* on the unpacked zip (PENULTIMATEUI_TOC).

local OURS = "^interface[\\/]addons[\\/]penultimateui[\\/](.+%.%w+)$"
local ALL = { module = true, chat = true, infopanel = true, tooltip = true, qol = true, skins = true, quests = true,
    actionbars = true, nameplates = true, buffs = true, procs = true, bags = true, auctionhouse = true }

-- asked: each file named so far. note takes any value and keeps the paths.
local function recorder()
    local asked = {}
    return asked, function(path)
        if type(path) ~= "string" then return end
        if path:lower():find(OURS) then asked[path:sub(#"Interface/AddOns/PenUltimateUI/" + 1):gsub("\\", "/")] = true end
    end
end

-- Notes every path the addon gives a region until the fake game resets.
local function watch(note)
    for _, name in ipairs({ "SetTexture", "SetFont", "SetStatusBarTexture" }) do
        local set = stub.Widget[name]
        stub.Widget[name] = function(self, path, ...)
            note(path)
            return set(self, path, ...)
        end
        stub.onReset = stub.onReset or {}
        table.insert(stub.onReset, function() stub.Widget[name] = set end)
    end
end

local function noteAll(note, ...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "table" then for _, path in pairs(v) do note(path) end else note(v) end
    end
end

local function walk(t, note, seen)
    if seen[t] then return end
    seen[t] = true
    for _, v in pairs(t) do
        if type(v) == "table" then walk(v, note, seen) else note(v) end
    end
end

-- Everything Media can name for any class, icon and size, whether or not a surface shows it now.
local function catalogue(ns, note)
    local M, St = ns.Media, ns.Style
    walk(M, note, {})
    for key in pairs(M.ICONS) do
        for size in pairs(M.ICON_SIZES) do
            noteAll(note, M.Icon(key, size))
            noteAll(note, M.Icon(key, size, true))
        end
    end
    for n = M.MAIL.min, M.MAIL.max, M.MAIL.step do noteAll(note, M.MailIcon(n)) end
    for _, collection in ipairs(M.PORTRAIT_COLLECTIONS) do
        for token in pairs(M.PORTRAITS[collection]) do
            for _, n in ipairs(M.PORTRAIT_ICONS) do note(M.PortraitIcon(collection, token, n)) end
            for _, n in ipairs(M.ROUND_ICONS) do note(M.RoundIcon(collection, token, n)) end
        end
    end
    for token in pairs(M.SPECS) do
        for _, n in ipairs(M.SYMBOL_SIZES) do note((M.ClassSymbol(token, n))) end
    end
    for key in pairs(St.EYES.art) do note(M.EyeFile(key)) end
    for token in pairs(St.M028.classes) do note(M.FIGURES .. token .. ".tga") end
end

local function openEveryPage(W)
    W.Toggle()
    for _, page in ipairs(W.Window().search.o.modules()) do
        W.Open(page.id)
        for i in ipairs(W.TabLabels(page.id) or {}) do W.SelectTab(i) end
    end
    stub.RunTimers()
end

-- Loads PenUltimate UI as game and class have it, and with pages opens every settings page too.
local function check(game, class, pages)
    local asked, note = recorder()
    local opts = { asShipped = true, game = game, before = function()
        if game == "retail" then RW.Player({ class = class }) end
        watch(note)
    end }
    for k, v in pairs(ALL) do opts[k] = v end
    local _, ns = stub.LoadPlugin(opts)
    stub.RunTimers()
    catalogue(ns, note)
    if pages then openEveryPage(ns.Workspace) end
    local missing, count = {}, 0
    for file in pairs(asked) do
        count = count + 1
        if not exists(stub.PLUGIN_DIR .. file) then missing[#missing + 1] = file end
    end
    table.sort(missing)
    T.eq(table.concat(missing, "\n"), "", "files PenUltimate UI asks for that are not there")
    T.truthy(count > 1000, "the check saw the art: " .. count .. " files")
end

return check
