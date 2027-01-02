local stub = require("stub")
local W = require("profiles_world")

-- What the minimap, the tooltips and the windows had saved before Global appearance reached them
-- (docs/tasks/global-links-panels.yaml; plan 3.6): Daylight UI then kept their linked settings' defaults, so it
-- dropped a value equal to its default, and the channels of a color equal to its default's, at each logout. A
-- copy made between two logouts, as PenUltimate UI's profiles are, holds every default. No value of the player's that still
-- has a control changes or goes, through a load, a logout, a profile switch, a look, a way back and an import. The windows' and the
-- tooltips' own colors and borders have none (D42): they follow Global appearance.

local IDS = { "minimap", "tooltips", "windows" }
local text = W.text

local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- A default of that build.
local function shipped(ns, id, k)
    local was = ns.Former.MODULE[id][k]
    if was == nil then was = ns.DEFAULTS[id][k] end
    return W.deep(was)
end

-- Whether key k of module id has no control of its own now.
local function gone(id, k) return id == "tooltips" or id == "windows" and k ~= "bodyAlpha" end

local APART = { textColor = "buttonColor", shadowColor = "stripShadowColor", shadowAlpha = "stripShadowAlpha", shadowSize = "stripShadowSize" }

-- As that build's logout left them, what each setting of them reads as now, and as a copy of that build held them:
-- every default filled in.
local function stripped(ns)
    local d = ns.DEFAULTS
    local saved = {
        minimap = { enabled = true, mapBorderSize = 3, stripBorderAlpha = 0, shadowAlpha = 0.25, wellColor = { [2] = 0.5 } },
        tooltips = { enabled = true, schema = 1, borderSource = "custom", borderColor = { 0.9 } },
        windows = { enabled = true, schema = 5, bodyAlpha = 0.6, borderColor = { 1, 0, 0 }, dropColor = { [3] = 0.4 } },
    }
    local want, held = {}, {}
    for _, id in ipairs(IDS) do
        want[id], held[id] = W.deep(d[id]), {}
        for k in pairs(d[id]) do held[id][k] = shipped(ns, id, k) end
        for k, v in pairs(saved[id]) do
            if type(v) == "table" then

                -- The channels left out were that build's defaults (Former.lua).

                want[id][k] = shipped(ns, id, k)
                for i, c in pairs(v) do want[id][k][i] = c end
            elseif k ~= "schema" then want[id][k] = v end
            held[id][k] = W.deep(want[id][k])
        end
    end

    -- That build drew the strip's shadow as the map's, and the map's buttons in the strip's text color.

    for from, to in pairs(APART) do want.minimap[to], held.minimap[to] = W.deep(want.minimap[from]), nil end

    for _, id in ipairs({ "tooltips", "windows" }) do
        for k in pairs(ns.Links.MAP[id]) do if gone(id, k) then want[id][k] = W.deep(d[id][k]) end end
    end
    return saved, want, held
end

-- The keys of saved that are linked: what the player had set, and the screen showed.
local function mine(ns, saved)
    local out = {}
    for _, id in ipairs(IDS) do for k in pairs(saved[id]) do if ns.Links.Of(id, k) and not gone(id, k) then out[id .. "." .. k] = true end end end
    for from, to in pairs(APART) do if saved.minimap[from] ~= nil then out["minimap." .. to] = true end end
    return out
end

local function reads(ns, want, what)
    for _, id in ipairs(IDS) do
        for k, v in pairs(want[id]) do T.eq(text(ns.Get(id .. "." .. k)), text(ns.Palette.Read(v, ns.DEFAULTS[id][k])), what .. ": " .. id .. "." .. k) end
    end
end

-- Exactly the linked settings in set are the player's own.
local function owned(ns, set, what)
    for _, id in ipairs(IDS) do
        for k in pairs(ns.Links.MAP[id]) do
            T.eq(rawget(ns.mod.db[id], k) ~= nil, set[id .. "." .. k] == true, what .. ": " .. id .. "." .. k)
        end
    end
end

local function setGlobal(ns, g, v)
    T.truthy(ns.Links.SetGlobal(g, v), g)
    ns.Links.Changed(g)
end

local function settings(db) return select(2, next(db.profileData)).modules.PenUltimateUI end

-- A session on what that build left at its logout.
local function old()
    local DUI, ns = W.fresh()
    local saved, want, held = stripped(ns)
    local db = W.logout(DUI)
    for _, id in ipairs(IDS) do settings(db)[id] = saved[id] end
    settings(db).comic = nil    -- that build had no comic look (Former.lua)
    DUI, ns = W.load(db)
    return DUI, ns, want, mine(ns, saved), held
end

T.test("saved panels: what the last build saved reads as it did, and stays what the player set over two reloads", function()
    local DUI, ns, want, set = old()
    for _, what in ipairs({ "loaded", "again", "and again" }) do
        reads(ns, want, what)
        owned(ns, set, what)
        clean()
        DUI, ns = W.reload(DUI)
    end
    setGlobal(ns, "panel.borderSize", 2)
    T.eq(ns.Get("minimap.mapBorderSize"), 3, "the player's own")
    T.eq(ns.Get("minimap.stripBorderAlpha"), 0)
    T.eq(ns.Get("minimap.stripBorderSize"), 2, "one never set follows")
    T.eq(ns.Get("windows.borderSize"), 2)
end)

T.test("saved panels: the windows and the tooltips follow Global appearance whatever that build had saved, but for the windows' opacity", function()
    local _, ns = old()
    setGlobal(ns, "panel.borderColor", { 0.1, 0.2, 0.9 })
    setGlobal(ns, "panel.shadowColor", { 0.1, 0.8, 0.3 })
    T.near(ns.Windows.Values().border.color[3], 0.9, 1e-6)
    T.near(ns.Windows.Values().drop.color[2], 0.8, 1e-6)
    T.near(ns.Get("tooltips.borderColor")[3], 0.9, 1e-6)
    T.near(ns.Windows.Values().body.alpha, 0.6, 1e-9)
end)

T.test("saved panels: a value set to the default is the player's, through a logout and a load", function()
    local DUI, ns = W.fresh()
    local d = ns.DEFAULTS
    for _, id in ipairs(IDS) do
        for k in pairs(ns.Links.MAP[id]) do T.truthy(ns.Daylight.SetOwn(id .. "." .. k, W.deep(d[id][k])), id .. " " .. k) end
    end
    DUI, ns = W.reload(DUI)
    for _, id in ipairs(IDS) do
        for k in pairs(ns.Links.MAP[id]) do
            T.eq(text(rawget(ns.mod.db[id], k)), text(d[id][k]), id .. " " .. k)
            T.eq(ns.Links.Source(id, ns.Links.Module(id), k), "local", id .. " " .. k)
        end
    end
    clean()
end)

T.test("saved panels: Use global on a calibrated setting is saved", function()
    local DUI, ns = W.fresh()
    T.truthy(ns.Links.UseGlobal("windows", ns.Links.Module("windows"), "bodyAlpha", function(k) return ns.Daylight.SetOwn("windows." .. k, nil) end))
    T.near(ns.Get("windows.bodyAlpha"), ns.Links.Default("panel.groundOpacity"), 1e-9)
    DUI, ns = W.reload(DUI)
    T.near(ns.Get("windows.bodyAlpha"), ns.Links.Default("panel.groundOpacity"), 1e-9)
    clean()
end)

-- PenUltimate UI's profile "Old", saved by that build: its copy holds every default and has that build's marks.
local function withProfile(kind)
    local DUI, ns, want, set, held = old()
    ns.Profiles.Copy(W.id(ns, "Default"), "Old")
    ns.Profiles.SetKind(W.id(ns, "Old"), kind)
    local e = select(2, W.id(ns, "Old"))
    for _, id in ipairs(IDS) do e.settings[id] = W.deep(held[id]) end
    e.settings.comic = nil
    e.settings.windows.schema, e.settings.tooltips.schema = 5, 1

    -- The profile in use has nothing of its own.

    for _, id in ipairs(IDS) do
        for k in pairs(ns.Links.MAP[id]) do ns.Daylight.SetOwn(id .. "." .. k, nil) end
    end
    setGlobal(ns, "panel.borderOpacity", 0.4)
    DUI, ns = W.reload(DUI)
    return DUI, ns, want, set
end

T.test("saved panels: a full setup of the last build comes back as it was, and its defaults are not the player's", function()
    local DUI, ns, want, set = withProfile("full")
    local before = W.state(DUI, ns)
    DUI, ns = W.use(DUI, ns, "Old")
    reads(ns, want, "switched")
    owned(ns, set, "switched")
    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    T.eq(table.concat(W.changes(before, W.state(DUI, ns)), "\n"), "", "Go back is exact")
    T.near(ns.Get("windows.borderAlpha"), 0.4, 1e-9, "and follows the global opacity still")
    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    reads(ns, want, "there again")
    owned(ns, set, "there again")
    clean()
end)

T.test("saved panels: the look alone of the last build brings its colors; what stays keeps reading as it did", function()
    local DUI, ns, want = withProfile("look")
    DUI, ns = W.use(DUI, ns, "Old")
    T.eq(text(ns.Get("minimap.wellColor")), text(want.minimap.wellColor))
    for _, path in ipairs({ "tooltips.borderColor", "windows.dropColor" }) do
        T.isnil(rawget(ns.Links.Module(path:match("^%a+")), path:match("%a+$")), path .. " has no control, so it does not come")
    end
    T.near(ns.Get("windows.borderAlpha"), 0.4, 1e-9, "the player's global opacity stays")
    T.near(ns.Get("windows.bodyAlpha"), ns.DEFAULTS.windows.bodyAlpha, 1e-9, "an opacity does not come")
    T.eq(ns.Get("minimap.mapBorderSize"), ns.DEFAULTS.minimap.mapBorderSize, "nor a size")
    T.isnil(rawget(ns.mod.db.windows, "bodyColor"), "a default is no color of the profile's")
    T.isnil(rawget(ns.mod.db.minimap, "stripBorderCustom"), "on the minimap too")
    T.isnil(rawget(ns.mod.db.tooltips, "borderAlpha"))
    clean()
end)

T.test("saved panels: a Daylight UI profile the last build shared imports as it was, into the one in use and as a new one", function()
    for _, new in ipairs({ false, true }) do
        local DUI, ns, want, set = old()
        W.codec()
        local shared = DUI.Profiles.Snapshot()
        local saved = stripped(ns)
        for _, id in ipairs(IDS) do shared.modules.PenUltimateUI[id] = saved[id] end
        shared.modules.PenUltimateUI.comic = nil
        for _, id in ipairs(IDS) do for k in pairs(ns.Links.MAP[id]) do ns.Daylight.SetOwn(id .. "." .. k, nil) end end
        shared = DUI.Profiles.Decode(DUI.Profiles.Encode(shared))
        local take = {}
        for _, part in ipairs(DUI.Profiles.Parts(shared)) do take[part.key] = true end
        if new then
            local name = DUI.Profiles.Create("Theirs", shared)
            T.eq(name, "Theirs")
            DUI.Profiles.Assign("character", "Theirs")
        else
            T.truthy(DUI.Profiles.ImportInto(shared, take))
        end
        stub.RunTimers()
        DUI, ns = W.reload(DUI)
        local what = new and "new" or "into"
        reads(ns, want, what)
        owned(ns, set, what)
        clean()
    end
end)

T.test("saved panels: a secret in a saved color goes unread with the setting, and one in the windows' opacity stays", function()
    local _, ns = W.fresh()
    local t = { schema = 5, bodyColor = { stub.Secret(0.5), 0.1, 0.1 }, shadowAlpha = stub.Secret(0.3), bodyAlpha = stub.Secret(0.3) }
    ns.Windows.Upgrade({ modules = { PenUltimateUI = { windows = t } } })
    T.isnil(t.bodyColor)
    T.eq(rawequal(t.shadowAlpha, nil), true)
    T.eq(issecretvalue(t.bodyAlpha), true)
end)
