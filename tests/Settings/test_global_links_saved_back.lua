local stub = require("stub")
local W = require("profiles_world")

-- What an earlier build saved, beside this one (docs/tasks/global-links-panels.yaml, the review's fixes): Go back
-- knows a profile as it was left, a color read back whole, and a value a linked setting cannot have.

local IDS = { "minimap", "tooltips", "windows" }
local BLUE = { 0.1, 0.2, 0.9 }
local text = W.text

local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end
local function own(ns, path, v) T.truthy(ns.Daylight.SetOwn(path, v), path) end

-- v as the game writes it to disk and reads it back: a number with 16 digits.
local function written(v)
    if type(v) == "number" then return tonumber(("%.16g"):format(v)) end
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = written(x) end
    return t
end

-- Settings s as the build before the panels' links kept them in a copy: every default, and its marks.
local function asBefore(ns, s)
    for _, id in ipairs(IDS) do
        for k in pairs(ns.Links.MAP[id]) do
            local was = ns.Former.MODULE[id][k]
            if was == nil then was = ns.DEFAULTS[id][k] end
            if s[id][k] == nil then s[id][k] = W.deep(was) end
        end
    end
    s.comic = nil
    s.windows.schema, s.tooltips.schema, s.minimap.schema = 5, 1, nil
end

-- A session after the update. Before it, the full setup Blue was used for its look alone and then left.
-- edit(entry) is what that build saved in Blue since.
local function updated(edit)
    local DUI, ns = W.fresh()
    own(ns, "windows.shadowColor", BLUE)
    own(ns, "tooltips.borderSource", "custom")
    own(ns, "minimap.stripBorderSize", 2)
    ns.Profiles.Copy(W.id(ns, "Default"), "Blue")
    ns.Profiles.SetKind(W.id(ns, "Blue"), "full")
    DUI, ns = W.use(DUI, ns, "Blue", "look")
    T.eq(ns.Profiles.Use(W.id(ns, "Default")), true)
    local db = W.logout(DUI)
    local mine = select(2, next(db.profileData)).modules.PinnoUI
    for _, e in pairs(mine.profiles.saved) do
        if e.settings then asBefore(ns, e.settings) end
        if e.name == "Blue" and edit then edit(e) end
    end
    asBefore(ns, mine)
    local back
    for _, c in pairs(db.characters) do back = c.pinlineProfile and c.pinlineProfile.back or back end
    asBefore(ns, back.settings)
    asBefore(ns, back.entry.settings)
    DUI, ns = W.load(written(db))
    clean()
    return DUI, ns
end

T.test("saved panels: Go back after the update is to the profile that was left, not to a copy of it", function()
    local DUI, ns = updated()
    T.eq(ns.Profiles.BackSays():find("was changed since", 1, true), nil, ns.Profiles.BackSays())
    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Blue")
    T.eq(#ns.Profiles.List(), 2, "no copy")
    T.eq(text(ns.Get("windows.shadowColor")), text(BLUE))
    own(ns, "windows.shadowColor", { 0.8, 0.1, 0.1 })
    DUI, ns = W.reload(DUI)
    T.eq(ns.Profiles.Active(), "Blue", "a later edit is Blue's")
    T.eq(text(ns.Get("windows.shadowColor")), text({ 0.8, 0.1, 0.1 }))
    clean()
end)

T.test("saved panels: what the player changed in it on the build before is kept", function()
    for _, id in ipairs(IDS) do
        local key = id == "windows" and "bodyAlpha" or id == "tooltips" and "borderAlpha" or "wellAlpha"
        local DUI, ns = updated(function(e) e.settings[id][key] = 0.35 end)
        T.truthy(ns.Profiles.BackSays():find("Blue was changed since", 1, true), id)
        T.eq(ns.Profiles.GoBack(), true)
        DUI, ns = W.reload(DUI)
        T.eq(ns.Profiles.Active(), "Blue (2)", id)
        T.near(select(2, W.id(ns, "Blue")).settings[id][key], 0.35, 1e-9, id)
        clean()
    end
end)

T.test("saved panels: another character on the profile that was left does not count as an edit of it", function()
    local DUI, ns = W.fresh()
    ns.Profiles.SetKind(W.id(ns, "Default"), "full")
    ns.Profiles.Copy(W.id(ns, "Default"), "Red")
    DUI, ns = W.use(DUI, ns, "Red")
    local mine = W.mine(DUI).pinlineProfile
    asBefore(ns, mine.back.settings)
    DUI, ns = W.use(DUI, ns, "Default")
    W.mine(DUI).pinlineProfile = mine
    DUI, ns = W.load(written(W.logout(DUI)))
    T.isnil(ns.Profiles.BackSays():find("was changed since", 1, true), ns.Profiles.BackSays())
    own(ns, "windows.bodyAlpha", ns.DEFAULTS.windows.bodyAlpha)
    T.truthy(ns.Profiles.BackSays():find("Default was changed since", 1, true), "one set to the default is an edit")
    clean()
end)

-- The settings and marks of this build after a session of the build before, which left out a color's channels
-- equal to the default's.
local CHECKED = { before = function() stub.addonMeta.DaylightUI = { Version = "3.4" } end }
local function through(settings)
    local DUI = W.fresh()
    local db = W.logout(DUI)
    local mine = select(2, next(db.profileData)).modules.PinnoUI
    for id, t in pairs(settings) do for k, v in pairs(t) do mine[id][k] = v end end
    mine.comic = nil    -- that build had no comic look (Former.lua)
    return W.load(db, CHECKED)
end

T.test("saved panels: a color the build before left channels out of reads whole, marked or not", function()
    for _, marked in ipairs({ true, false }) do
        local DUI, ns = through({ windows = { schema = marked and 6 or 5, bodyColor = { [3] = 0.4 } },
            tooltips = { schema = marked and 2 or 1, borderSource = "custom", borderColor = { 0.9 } },
            minimap = { schema = marked and 1 or nil, wellColor = { [2] = 0.5 } } })

        -- The channels left out were that build's defaults (Former.lua).

        local was = ns.Former.MODULE
        local body, border, well = was.windows.bodyColor, was.tooltips.borderColor, was.minimap.wellColor
        for _ = 1, 2 do
            T.eq(text(ns.Get("windows.bodyColor")), text({ body[1], body[2], 0.4 }))
            T.eq(text(ns.Windows.Values().body.color), text({ body[1], body[2], 0.4 }), "as drawn")
            T.eq(text(ns.Get("tooltips.borderColor")), text({ 0.9, border[2], border[3] }))
            T.eq(text(ns.Get("minimap.wellColor")), text({ well[1], 0.5, well[3] }))
            T.eq(text(rawget(ns.mod.db.windows, "bodyColor")), text({ body[1], body[2], 0.4 }), "and is saved whole")
            clean()
            DUI, ns = W.reload(DUI, CHECKED)
        end

        -- A read alone completes it too, and leaves the table.

        local t, now = ns.Links.Module("windows"), ns.DEFAULTS.windows.bodyColor
        local part = { [3] = 0.4 }
        rawset(t, "bodyColor", part)
        T.eq(text(ns.Get("windows.bodyColor")), text({ now[1], now[2], 0.4 }))
        T.eq(text(part), text({ [3] = 0.4 }))
    end
end)

T.test("saved panels: a value a linked setting cannot have reads as not set, and stays in the player's table", function()
    local bad = { alpha = { "invalid", { 1 }, true, 0 / 0, -1, 7 }, size = { "3", {}, -2, math.huge },
        source = { 5, "purple", {} }, color = { "red", 4, {}, { "x", 0, 0 }, { 0, 2, 0 } } }
    local _, ns = W.fresh()
    for g, v in pairs({ ["panel.borderOpacity"] = 0.4, ["panel.borderSize"] = 3, ["panel.borderSource"] = "custom", ["panel.borderColor"] = BLUE }) do
        T.truthy(ns.Links.SetGlobal(g, v), g)
        ns.Links.Changed(g)
    end
    for _, id in ipairs(IDS) do
        local t = ns.Links.Module(id)
        for k in pairs(ns.Links.MAP[id]) do
            local d = ns.DEFAULTS[id][k]
            local kind = type(d) == "table" and "color" or type(d) == "string" and "source" or k:find("Alpha$") and "alpha" or "size"
            rawset(t, k, nil)
            local unset = text(ns.Get(id .. "." .. k))
            for i, v in ipairs(bad[kind]) do
                local what = id .. "." .. k .. " " .. i
                rawset(t, k, v)
                T.eq(text(ns.Get(id .. "." .. k)), unset, what)
                T.eq(ns.Links.Source(id, t, k), ns.Links.Calibrated(id, t, k) and "local" or "global", what)
                T.eq(rawequal(rawget(t, k), v) or v ~= v, true, what .. " stays")
            end
            rawset(t, k, nil)
        end
    end
    clean()
end)

T.test("saved panels: a Daylight UI profile with a wrong value imports, and the pages open on it", function()
    local DUI, ns = W.fresh()
    W.codec()
    local shared = DUI.Profiles.Snapshot()
    local mine = shared.modules.PinnoUI
    mine.minimap = { enabled = true, mapBorderAlpha = "invalid", wellColor = "red" }
    mine.windows = { enabled = true, borderSize = "wide", bodyColor = { "x" } }
    mine.tooltips = { enabled = true, borderAlpha = {}, borderSource = 5 }
    T.eq(DUI.Profiles.Create("Theirs", DUI.Profiles.Decode(DUI.Profiles.Encode(shared))), "Theirs")
    DUI.Profiles.Assign("character", "Theirs")
    stub.RunTimers()
    DUI, ns = W.reload(DUI)
    local d = ns.DEFAULTS
    T.eq(ns.Get("minimap.mapBorderAlpha"), d.minimap.mapBorderAlpha)
    T.eq(text(ns.Get("minimap.wellColor")), text(ns.Palette.Of(d.minimap.wellColor)))
    T.eq(ns.Get("windows.borderSize"), d.windows.borderSize)
    T.eq(ns.Get("tooltips.borderSource"), d.tooltips.borderSource)
    ns.Workspace.Open("minimap")
    for _, m in ipairs(ns.Workspace.Window().search.o.modules()) do
        if m.id == "minimap" or m.id == "windows" or m.id == "tooltips" then
            for _, tab in ipairs(m.tabs) do
                for _, row in ipairs(ns.Controls.Describe(function() end, tab.rows, {})) do
                    for _, c in ipairs(row.controls or {}) do
                        if c and c.o and c.o.get then c.o.get() end
                        if c and c.o and c.o.reset then c.o.reset.isDefault() end
                    end
                end
            end
        end
    end
    clean()
end)

T.test("saved panels: only a value equal to the default as the game writes it goes at the update", function()
    local DUI, ns = through({ tooltips = { schema = 1, borderAlpha = 0.9999999995, borderColor = written({ 52 / 255, 62 / 255, 64 / 255 }) } })
    T.eq(rawget(ns.mod.db.tooltips, "borderAlpha"), 0.9999999995, "a precise one is the player's")
    T.isnil(rawget(ns.mod.db.tooltips, "borderColor"), "64/255 is saved with 16 digits")
    T.truthy(ns.Links.SetGlobal("panel.borderOpacity", 0.25))
    T.eq(ns.Get("tooltips.borderAlpha"), 0.9999999995)
    clean()
end)

T.test("saved panels: a color of an older look replaces a default the game wrote", function()
    local _, ns = W.fresh()
    local d = ns.DEFAULTS.windows.borderColor
    T.truthy(written(d[1]) ~= d[1] or written(d[2]) ~= d[2] or written(d[3]) ~= d[3], "fixture: it reads back a little off")
    local w = { schema = 4, enabled = true, kitBorderColor = BLUE, borderColor = written(d) }
    ns.Windows.Upgrade({ modules = { PinnoUI = { windows = w } } })
    T.eq(text(w.borderColor), text(BLUE))
end)
