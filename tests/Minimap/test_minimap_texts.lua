local stub = require("stub")
local L = require("minimap_parity")
require("former_look").Use()

-- The texts on the map, set on the Minimap page, and on its strip, set on the Data texts page (docs/tasks/lane-map-texts.yaml): Daylight UI's own
-- settings and picks, changed in place, and a preview that draws them as the map does.

local PANEL = "PenUltimateUI:minimap"

local function row(w, label)
    for _, e in ipairs(w:controls()) do if e.label == label then return e.c end end
    error("no row " .. label)
end

local function saved(w, i)
    local p = w.DUI:GetModule("InfoPanel").db.data.panels
    return p and p[PANEL] and p[PANEL]["slot" .. i]
end

local function page(label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("minimap", "General", label, v) end }
end

T.test("map texts: the page sets Daylight UI's own settings, and the live texts take them", function()
    local w = L.load()
    w:open("minimap", "General")
    local M = stub.infopanel.Minimap
    for label, at in pairs({ ["Zone name size"] = "location", ["Coordinates size"] = "coords", ["Clock size"] = "clock" }) do
        w:put("minimap", "General", label, 20)
        T.eq(w.DUI:Get("InfoPanel", "map." .. at .. ".textSize"), 20, label)
        T.eq(select(2, M[at].text:GetFont()), 20, label .. ", on the map")
    end
    w:put("minimap", "General", "Coordinates color", { 0.1, 0.2, 0.3 })
    T.near(select(3, M.coords.text:GetTextColor()), 0.3, 1e-6, "the coordinates' color")
    w:put("minimap", "General", "Show framerate", true)
    T.truthy(M.fps:IsShown(), "the framerate shows")
    row(w, "Clock size").o.reset.run()
    T.eq(w.DUI:Get("InfoPanel", "map.clock.textSize"), 11, "reset to Daylight UI's own")
    T.truthy(row(w, "Zone name custom color").o.disabled(), "it rests while the zone picks the color")
    w:put("minimap", "General", "Zone name color", "custom")
    T.falsy(row(w, "Zone name custom color").o.disabled())
end)

T.test("parity: minimap, the clock and the framerate alone and side by side, at the least and the most size", function()
    local w = L.load()
    w:open("minimap", "General")
    w:pairsOf("bottom", { page("Show framerate", true), page("Show clock", false), page("Show framerate", false), page("Show clock", true) }, {
        { "sizes 20 and 8", function(o)
            o.DUI:Set("InfoPanel", "map.clock.textSize", 20)
            o.DUI:Set("InfoPanel", "map.fps.textSize", 8)
        end },
        { "seconds", function(o) o.DUI:Set("InfoPanel", "map.clock.seconds", true) end },
        { "12 hours", function(o) o.DUI:Set("InfoPanel", "map.clock.twentyFour", false) end },
        { "no seconds", function(o) o.DUI:Set("InfoPanel", "map.clock.seconds", false) end },
    })
    w:clean("bottom")
end)

T.test("parity: minimap, the zone name in the color of each kind of zone, and alone or gone over the coordinates", function()
    local w = L.load()
    w:open("minimap", "General")
    local had = _G.C_PvP
    for _, kind in ipairs({ "sanctuary", "friendly", "hostile", "contested" }) do
        _G.C_PvP = setmetatable({ GetZonePVPInfo = function() return kind end }, { __index = had })
        stub.FireEvent("ZONE_CHANGED")
        w:tick(3)
        w:check(kind)
    end
    _G.C_PvP = had
    w:pairsOf("top", { page("Show zone name", false), page("Show zone name", true) },
        { page("Coordinates size", 20), page("Show coordinates", false), page("Show coordinates", true) })
    w:clean("top")
end)

T.test("strip texts: a pick on the page is the pick of the strip's own menu, both ways", function()
    local w = L.load()
    w:open("datatexts", "Texts")
    local MM = w.ns.Minimap
    T.eq(row(w, "Data text 2").o.get(), MM.SPEC.slots[2])
    T.truthy(row(w, "Data text 2").o.reset.isDefault())

    w:put("datatexts", "Texts", "Data text 2", "durability")
    T.eq(saved(w, 2), "durability", "saved where the menu saves it")
    T.eq(rawget(MM.Slots()[2], "key"), "durability", "the live strip shows it at once")
    w:check("picked on the page")

    w:pick(2, "bags")
    stub.RunTimers()
    T.eq(row(w, "Data text 2").value:GetText(), stub.infopanel.DataTexts.NAMES.bags, "the open page shows the menu's pick")
    w:check("picked in the menu")

    row(w, "Data text 2").o.reset.run()
    stub.RunTimers()
    T.eq(saved(w, 2), nil, "nothing of the player's is left")
    T.eq(rawget(MM.Slots()[2], "key"), MM.SPEC.slots[2])
    w:check("reset")
    w:clean("picks")
end)

T.test("strip texts: the page's choices are the menu's, in its order", function()
    local w = L.load()
    w:open("datatexts", "Texts")
    local W, open, keys, names = w.DUI.Widgets, w.DUI.Widgets.OpenMenu, nil, nil
    W.OpenMenu = function(_, k, n) keys, names = k, n end
    local s = w.ns.Minimap.Slots()[1]
    s.pick(s)
    W.OpenMenu = open
    local ours = row(w, "Data text 1").o.choices()
    T.eq(#ours, #keys)
    for i, k in ipairs(keys) do
        T.eq(ours[i][1], k)
        T.eq(ours[i][2], names[k])
    end
end)

T.test("strip texts: with PenUltimate UI's minimap off the page has Daylight UI's rows, and with it on PenUltimate UI's", function()
    local w = L.load({ on = false })
    local function shown(label)
        for _, e in ipairs(w:controls()) do
            if e.label == label then return not (e.c.o.hidden and e.c.o.hidden()) end
        end
        return false
    end
    w:open("datatexts", "Texts")
    T.truthy(shown("Data text size"), "Daylight UI's")
    T.falsy(shown("Text size (px)"))
    w.ns.Daylight.SetOwn("minimap.enabled", true)
    w.ns.Minimap.Apply()
    stub.RunTimers()
    T.falsy(shown("Data text size"))
    T.truthy(shown("Text size (px)"))
end)

-- == The texts and the map apart ==

-- What each draws now: the map's border, shadow, envelope and buttons, or the strip's box and texts.
-- (The fake game has no font families, so the font asked for is noted: fonts, by text.)
local function looks(w, fonts)
    local MM, paint, seen = w.ns.Minimap, w.ns.Render.HousingPaint, {}
    w.ns.Render.HousingPaint = function(h, v) seen[h] = v; return paint(h, v) end
    MM.Apply()
    w.ns.Render.HousingPaint = paint
    local f, text = MM.Frames(), rawget(MM.Slots()[1], "text")
    local function flat(v)
        if type(v) ~= "table" then return tostring(v) end
        local keys, out = {}, {}
        for k in pairs(v) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. flat(v[tonumber(k) or k]) end
        return "{" .. table.concat(out, " ") .. "}"
    end
    local db = w.ns.Get
    return { map = flat({ seen[f.ring.housing], seen[f.shade.housing], { f.mail.shade:GetVertexColor() }, db("minimap.buttonColor") }),
        strip = flat({ seen[f.strip.housing], { text:GetFont() }, fonts[text], { text:GetTextColor() }, f.strip:GetHeight() }) }
end

T.test("data texts: each of their settings changes them at once and nothing of the map, and the map's change nothing of theirs", function()
    local w = L.load()
    local fonts, font = {}, w.ns.Render.Font
    w.ns.Render.Font = function(fs, key, ...)
        fonts[fs] = key
        return font(fs, key, ...)
    end
    local function each(page, tab, mine, other, list)
        w:open(page, tab)
        for _, e in ipairs(list) do
            local before = looks(w, fonts)
            w:put(page, tab, e[1], e[2])
            local after = looks(w, fonts)
            T.truthy(after[mine] ~= before[mine], e[1] .. " shows")
            T.eq(after[other], before[other], e[1] .. " leaves the other alone")
        end
    end
    each("datatexts", "Texts", "strip", "map", { { "Text size (px)", 22 }, { "Text font", "Bangers400" }, { "Text color", { 0.2, 0.9, 0.4 } },
        { "Text opacity (%)", 60 }, { "Background color", { 0.5, 0.1, 0.1 } }, { "Background opacity (%)", 40 }, { "Border color", "custom" },
        { "Border custom color", { 0.9, 0.8, 0.1 } }, { "Border color", "class" }, { "Border opacity (%)", 70 }, { "Border thickness (px)", 7 },
        { "Shadow color", { 0.3, 0, 0.3 } }, { "Shadow opacity (%)", 25 }, { "Shadow softness (px)", 6 }, { "Height (px)", 36 } })
    each("minimap", "General", "map", "strip", { { "Map border color", "custom" }, { "Map border thickness (px)", 8 }, { "Map border opacity (%)", 50 },
        { "Shadow color", { 0, 0.4, 0 } }, { "Shadow opacity (%)", 80 }, { "Shadow softness (px)", 7 }, { "Button icon color", { 0.1, 0.9, 0.9 } } })
end)

T.test("data texts: Reset section on either page leaves the other's settings", function()
    local w = L.load()
    local set, get = w.ns.Daylight.SetOwn, w.ns.Get
    local function press()
        local b = w.ns.Workspace.Window().actions.reset
        b.hit:GetScript("OnClick")(b.hit)
    end
    set("minimap.shadowSize", 5)
    set("minimap.stripShadowSize", 9)
    w:open("minimap", "General")
    press()
    T.eq(get("minimap.shadowSize"), w.ns.DEFAULTS.minimap.shadowSize)
    T.eq(get("minimap.stripShadowSize"), 9)
    set("minimap.shadowSize", 5)
    w:open("datatexts", "Texts")
    press()
    T.eq(get("minimap.shadowSize"), 5)
    T.eq(get("minimap.stripShadowSize"), w.ns.DEFAULTS.minimap.stripShadowSize)
end)

T.test("data texts: settings saved before the two were apart look the same", function()
    local w = L.load()
    local t = { schema = 2, textColor = { 0.1, 0.5, 0.9 }, shadowColor = { 0.4, 0, 0 }, shadowAlpha = 0.2, shadowSize = 4, stripShadowSize = 0 }
    w.ns.Minimap.Migrate(t)
    T.deq(t.buttonColor, { 0.1, 0.5, 0.9 })
    T.deq(t.stripShadowColor, { 0.4, 0, 0 })
    T.eq(t.stripShadowAlpha, 0.2)
    T.eq(t.stripShadowSize, 4)
    t.shadowSize = 8
    w.ns.Minimap.Migrate(t)
    T.eq(t.stripShadowSize, 4, "once")
end)

T.test("map texts: a click on each in the preview opens its rows", function()
    local w = L.load()
    w:open("minimap", "General")
    w:put("minimap", "General", "Show framerate", true)
    local _, _, _, texts = w.ns.WorkspaceMinimapPreview.Set()
    local opens = {}
    for _, part in ipairs(w.ns.WorkspaceMinimapPreview.PARTS) do
        part.at(function(f)
            for key, t in pairs(texts) do if t == f then opens[key] = part.to.row end end
        end)
    end
    for _, key in ipairs(L.TEXTS) do T.truthy(opens[key] and row(w, opens[key]), key) end
end)
