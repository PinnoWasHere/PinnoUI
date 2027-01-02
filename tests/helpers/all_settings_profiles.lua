local stub = require("stub")
local W = require("import_world")
local HOME = require("all_settings").HOME

-- What a player already has in Daylight UI, on the pages PenUltimate UI shows its settings on (WorkspaceTheirs.lua): each row shows
-- the saved value, and opening the pages saves nothing. For a player's own profile and for the ready-made one (Preset.lua).

-- The game's own settings, which no profile holds, by their English label.
local GAMES = { ["Rotate as you turn"] = true, ["Track new quests automatically"] = true }

local function each(DUI, visit)
    local O = DUI.Options
    for id in pairs(HOME) do
        local page = O.GetPage(id)
        for g, group in ipairs(page.groups) do
            for i, item in ipairs(group.items) do
                if O.VALUE[item.type] and not GAMES[item.label] and type(item.key) == "string" then
                    visit(page, item, ("%s %d.%d %s"):format(id, g, i, tostring(item.label)))
                end
            end
        end
    end
end

local function words(v)
    if type(v) == "number" then return ("%.4f"):format(v) end
    if type(v) ~= "table" then return tostring(v) end
    local out = {}
    for k, x in pairs(v) do out[#out + 1] = tostring(k) .. "=" .. words(x) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

-- Every row's value with PenUltimate UI not installed, and the file as it is saved then.
local function without(file)
    local values, own = {}, 0
    local saved = W.without(function(DUI)
        each(DUI, function(page, item, name)
            values[name] = words(DUI.Options.Get(page, item))
            if not DUI.Options.IsDefault(page, item) then own = own + 1 end
        end)
    end, file)
    return values, own, saved
end

-- What each profile holds of Daylight UI's own settings, a line each.
local function theirs(file)
    local out = {}
    local function add(at, v)
        if type(v) ~= "table" then out[at] = tostring(v) return end
        for k, x in pairs(v) do add(at .. "." .. tostring(k), x) end
    end
    for name, p in pairs(file.profileData) do
        add(name .. " general", p.general or {})
        for module, t in pairs(p.modules) do if module ~= "PenUltimateUI" then add(name .. " " .. module, t) end end
    end
    return out
end

-- Logs in with PenUltimate UI on file, opens every page and logs out. least: how many rows hold a value of the player's own.
local function holds(file, least)
    local want, own, saved = without(file)
    T.truthy(own >= least, "fixture: rows with a value of the player's own: " .. own)
    local DUI, ns = W.load(file)
    local R, wrong, seen = ns.Daylight.Rows, {}, 0
    for id, at in pairs(HOME) do
        ns.Workspace.Open(at)
        for i in ipairs(ns.Workspace.TabLabels(at)) do ns.Workspace.SelectTab(i) end
        T.truthy(R.Cards(id), id)
    end
    each(DUI, function(page, item, name)
        local info = R.Read({ page = page, item = item })
        if not info.hidden then
            seen = seen + 1
            if words(info.value) ~= want[name] then wrong[#wrong + 1] = name .. ": " .. words(info.value) .. ", saved " .. tostring(want[name]) end
        end
    end)
    ns.Workspace.Close()
    table.sort(wrong)
    T.eq(table.concat(wrong, "\n"), "", "the rows show what is saved")
    T.truthy(seen > 100, "rows: " .. seen)

    local after, before, moved = theirs(W.logout()), theirs(saved), {}
    for k, v in pairs(before) do if after[k] ~= v then moved[#moved + 1] = k .. " = " .. tostring(after[k]) .. ", was " .. v end end
    for k, v in pairs(after) do if before[k] == nil then moved[#moved + 1] = k .. " = " .. v .. ", new" end end
    table.sort(moved)
    T.eq(table.concat(moved, "\n"), "", "opening the pages saves nothing")
end

local function world(run)
    W.more = { tooltip = true, qol = true, skins = true, quests = true, procs = true, bags = true, auctionhouse = true }
    local ok, err = pcall(run)
    W.more, W.asShipped = nil, nil
    if not ok then error(err, 0) end
end

-- Another value for a row, as it is saved, or nil for a row with no choice left.
local function other(O, item, v)
    if item.type == "toggle" then return v ~= true end
    if item.type == "color" then return { 0.25, 0.5, 0.75 } end
    if item.type == "slider" then return v == item.min and item.max or item.min end
    local values = item.values or item.choices and (item.choices())
    for k in pairs(values or {}) do if k ~= v then return k end end
end

-- which: "own" or "readymade", a file each.
return function(which)
    if which == "own" then
        T.test("a player's own Daylight UI settings are on PenUltimate UI's pages as saved, and stay so", function()
            world(function()
                local file = W.without(function(DUI)
                    local O = DUI.Options
                    each(DUI, function(page, item)

                        -- The switches stay on: a part that is off rests its page's rows.

                        if item.type ~= "toggle" and not O.IsHidden(page, item) and not O.IsDisabled(page, item) then
                            local v = other(O, item, O.Get(page, item))
                            if v ~= nil then O.Set(page, item, v) end
                        end
                    end)
                end)
                holds(file, 80)
            end)
        end)
        return
    end

    T.test("the ready-made profile's Daylight UI settings are on PenUltimate UI's pages as it sets them, and stay so", function()
        world(function()
            W.asShipped = true
            local DUI = W.load()
            stub.FireEvent("EDIT_MODE_LAYOUTS_UPDATED")
            W.settle()
            local I = DUI.Installer
            I.pages.welcome.go:GetScript("OnClick")(I.pages.welcome.go, "LeftButton")
            for _ = 1, 20 do
                if I.flow.page == "finish" then break end
                I.Next()
            end
            local file = W.logout()
            T.truthy(file.profileData.PenUltimateUI, "fixture: the ready-made profile is saved")
            holds(file, 10)
        end)
    end)
end
