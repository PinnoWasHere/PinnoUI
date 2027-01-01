local stub = require("stub")
local W = require("profiles_world")

-- The panels follow Global appearance > Panels (docs/tasks/global-links-panels.yaml; D13, D26): every link of
-- the chat, the meters, the threat window, the experience bar, the minimap, the tooltips and the windows against
-- the defaults and a stored global value; what each draws; the pages and the tab.
-- test_global_links_saved.lua holds what is saved,
-- test_global_links_panel_pairs.lua a border's color with its source.

local text = W.text
local STORES = { "chat", "meter", "threat", "xp" }
local MODULES = { "minimap", "tooltips", "windows" }
local IDS = { "chat", "meter", "threat", "xp", "minimap", "tooltips", "windows" }

-- The settings store id is drawn from, and one setting of it changed as its page does (nil: the reset).
local function read(ns, id)
    if id == "chat" then return ns.ChatPanel.Instance().store end
    if id == "meter" then return ns.Meter.Instance("main").store end
    if id == "threat" then return ns.Threat.Instance().store end
    if id == "xp" then return (ns.XPBar.Settings()) end
    return ns.Links.Module(id)
end

local function put(ns, id, k, v)
    if id == "chat" then return ns.ChatPanel.Set(k, v) end
    if id == "meter" then return ns.Meter.Set("main", k, v) end
    if id == "threat" then return ns.Threat.Set(k, v) end
    if id == "xp" then return ns.XPBar.Set(k, v) end
    return ns.Daylight.SetOwn(id .. "." .. k, v)
end

local function default(ns, id, k)
    local module = ({ chat = ns.ChatPanel, meter = ns.Meter, threat = ns.Threat, xp = ns.XPBar })[id]
    return (module and module.DEFAULTS or ns.DEFAULTS[id])[k]
end

local function setGlobal(ns, g, v)
    T.truthy(ns.Links.SetGlobal(g, v), g)
    ns.Links.Changed(g)
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

local GLOBALS = { "panel.ground", "panel.groundOpacity", "panel.borderSource", "panel.borderColor", "panel.borderOpacity",
    "panel.borderSize", "panel.shadowColor", "panel.shadowOpacity" }

-- The tab's other globals: a line, tags, buttons and bar ends that no panel but the windows' outer line has a setting of its own for.
local SHARED = { "panel.keylineColor", "panel.keylineOpacity", "panel.keylineSize", "panel.tag", "panel.tagColor", "panel.tagOpacity",
    "panel.tagText", "panel.slant", "panel.buttonMotion", "panel.barEnd", "panel.barDots" }
local BLUE, GREEN = { 0.1, 0.2, 0.9 }, { 0.1, 0.8, 0.3 }

local function setAll(ns)
    for g, v in pairs({ ["panel.ground"] = GREEN, ["panel.groundOpacity"] = 0.33, ["panel.borderSource"] = "custom", ["panel.borderColor"] = BLUE,
        ["panel.borderOpacity"] = 0.44, ["panel.borderSize"] = 3, ["panel.shadowColor"] = GREEN, ["panel.shadowOpacity"] = 0.55 }) do
        setGlobal(ns, g, v)
    end
end

-- What each panel's own drawing code makes of its settings: { ground, border, shadow }, each { color, alpha, size }.
local function drawn(ns)
    local out = {}
    local function rail(id, v)
        out[id] = { ground = v.body, border = v.border, shadow = { color = v.shadow.color, alpha = v.shadow.alpha } }
    end
    rail("chat", ns.ChatPanel.RailValues(read(ns, "chat"), "MAGE"))
    rail("meter", ns.Style.WindowRailValues(read(ns, "meter"), "MAGE"))
    rail("threat", ns.Style.WindowRailValues(read(ns, "threat"), "MAGE"))
    local xp, c = read(ns, "xp"), ns.XPBar.Colors(nil, read(ns, "xp"))
    local function floats(b) return { b[1] / 255, b[2] / 255, b[3] / 255 } end
    out.xp = { ground = { color = xp.trackColor, alpha = xp.trackAlpha }, border = { color = floats(c.border), alpha = xp.borderAlpha,
        size = xp.borderSize }, shadow = { color = floats(c.shadow), alpha = xp.shadowAlpha } }
    local f = ns.Minimap.NewSample(UIParent)
    local paint, seen = ns.Render.HousingPaint, {}
    ns.Render.HousingPaint = function(h, v) seen[h] = v end
    local mm = CreateFrame("Frame", nil, UIParent)
    ns.Minimap.PaintSample(f, mm, mm, "MAGE")
    ns.Render.HousingPaint = paint
    local map, strip = seen[f.ring.housing], seen[f.strip.housing]
    out.map = { border = map.border, shadow = { color = seen[f.shade.housing].shadow.color, alpha = seen[f.shade.housing].shadow.alpha } }
    out.strip = { ground = strip.well, border = strip.border, shadow = { color = strip.shadow.color, alpha = strip.shadow.alpha } }
    local tip = ns.Style.WindowLayerValue(function(k) return ns.Get("tooltips." .. k) end, "MAGE", "border")
    out.tooltips = { border = tip }
    local w = ns.Style.WindowValues(function(k) return ns.Get("windows." .. k) end, "MAGE")
    out.windows = { ground = w.body, border = w.border, shadow = { color = w.drop.color, alpha = w.drop.alpha } }
    return out
end

local function near(a, b, what)
    for i = 1, 3 do T.near(a[i], b[i], 0.003, what) end
end

-- == The table ==

T.test("panel links: every panel links each setting it has of the tab's, and the tab has one row for each", function()
    local _, ns = W.fresh()
    local shown = {}
    for _, sec in ipairs(ns.Links.GLOBAL_TABS.panels) do for _, g in ipairs(sec.keys) do shown[g] = (shown[g] or 0) + 1 end end
    for _, id in ipairs(IDS) do
        local has = {}
        for k in pairs(ns.Links.MAP[id]) do
            has[ns.Links.Of(id, k)] = true
            T.truthy(default(ns, id, k) ~= nil, id .. " has a setting " .. k)
        end
        for _, g in ipairs(GLOBALS) do
            T.eq(has[g] == true, id ~= "tooltips" or g:find("border") ~= nil, id .. " " .. g)
            T.eq(shown[g], 1, g .. " has one row")
        end
    end
    for _, g in ipairs(SHARED) do T.eq(shown[g], 1, g .. " has one row") end
end)

T.test("panel links: with no global stored every panel resolves every setting as its own default, in both experience bar looks", function()
    local _, ns = W.fresh()
    local n = 0
    for _, look in ipairs({ "current", "classic" }) do
        put(ns, "xp", "look", look)
        for _, id in ipairs(IDS) do
            for k in pairs(ns.Links.MAP[id]) do
                local want = id == "xp" and look == "classic" and ns.XPBar.CLASSIC[k]
                if want == nil or want == false then want = ns.Palette.Of(default(ns, id, k)) end
                if k == "readoutLabel.color" then want = ns.Style.AccentWords() end    -- the class color as it reads (Meter.FOLLOW.computed)
                T.eq(text(read(ns, id)[k]), text(want), look .. " " .. id .. " " .. k)
                if not ns.Layout.Follows(read(ns, id), k) then error(id .. " " .. k .. " is filled") end
                n = n + 1
            end
        end
        for _, id in ipairs(MODULES) do
            for k in pairs(ns.Links.MAP[id]) do T.eq(text(ns.Get(id .. "." .. k)), text(ns.Palette.Of(ns.DEFAULTS[id][k])), id .. " " .. k) end
        end
    end
    T.eq(n, 2 * 93, "every link looked at")
end)

T.test("panel links: a link is calibrated exactly while the panel draws something else than the global default", function()
    local _, ns = W.fresh()
    local L = ns.Links
    for _, look in ipairs({ "current", "classic" }) do
        put(ns, "xp", "look", look)
        for _, id in ipairs(IDS) do
            for k in pairs(L.MAP[id]) do
                local g, _, to = L.Of(id, k)
                local want = L.Default(g)
                if to then want = to(want) end

                -- A color and its source are calibrated together, for what they draw.

                local differs = text(read(ns, id)[k]) ~= text(want)
                if id == "xp" and look == "classic" and k:find("^border[CA]") then differs = true end
                T.eq(L.Calibrated(id, read(ns, id), k), differs, look .. " " .. id .. " " .. k)
            end
        end
    end
end)

T.test("panel links: a thickness every panel follows is one its own row can hold", function()
    local _, ns = W.fresh()
    local top = ns.Links.GLOBAL["panel.borderSize"].spec.hi
    T.truthy(ns.XPBar.SETTINGS.borderSize.hi >= top)
    T.truthy(ns.Style.WindowLayer("border")[5] >= top)
end)

-- == A stored global value ==

T.test("panel links: a global value reaches what every panel draws; a calibrated one waits for Use global", function()
    local _, ns = W.fresh()
    local was = drawn(ns)
    setAll(ns)
    local now = drawn(ns)
    for _, id in ipairs({ "chat", "meter", "threat" }) do
        near(now[id].ground.color, GREEN, id)
        T.near(now[id].ground.alpha, 0.33, 1e-9, id)
    end
    for id, p in pairs(now) do
        near(p.border.color, BLUE, id .. "'s border")
        T.near(p.border.alpha, 0.44, 1e-9, id)
        if id ~= "xp" then T.near(p.border.size, 3, 1e-9, id) end
    end
    T.near(now.xp.border.size, was.xp.border.size, 1e-9, "the bar keeps its thicker border")
    T.near(now.windows.ground.alpha, ns.DEFAULTS.windows.bodyAlpha, 1e-9, "the windows keep their background")
    near(now.windows.ground.color, GREEN, "in the shared color")
    T.near(now.map.shadow.alpha, 0.55, 1e-9, "the map's shadow")
    T.near(now.xp.shadow.alpha, was.xp.shadow.alpha, 1e-9, "the bar keeps its shadow")

    for _, id in ipairs(IDS) do
        for _, section in ipairs({ "ground", "border", "shadow", "stripGround", "stripBorder", "stripShadow" }) do
            if ns.Links.SECTIONS[id] and ns.Links.SECTIONS[id][section] then
                local _, ok = ns.Links.FollowSection(id, read(ns, id), section, function(k) return put(ns, id, k, nil) end)
                T.truthy(ok, id .. " " .. section)
            end
        end
    end
    for id, p in pairs(drawn(ns)) do
        for part, v in pairs(p) do
            near(v.color, part == "border" and BLUE or GREEN, id .. " " .. part)
            T.near(v.alpha, part == "border" and 0.44 or part == "ground" and 0.33 or 0.55, 1e-9, id .. " " .. part)
        end
        T.near(p.border.size, 3, 1e-9, id)
    end
    clean()
end)

T.test("panel links: Graphite is Graphite on every panel, and class the class color", function()
    local _, ns = W.fresh()
    setGlobal(ns, "panel.borderColor", BLUE)
    setGlobal(ns, "panel.borderSource", "class")
    local class = drawn(ns)
    setGlobal(ns, "panel.borderSource", "graphite")
    for id, p in pairs(drawn(ns)) do near(p.border.color, ns.Style.GRAPHITE, id) end
    setGlobal(ns, "panel.borderSource", "class")
    for id, p in pairs(drawn(ns)) do
        near(p.border.color, class[id].border.color, id)
        T.truthy(math.abs(p.border.color[3] - BLUE[3]) > 0.01, id .. " never took the custom color")
    end
end)

-- == The live panels ==

T.test("panel links: a global edit repaints every live panel at once, and the minimap, tooltips and windows after a fight", function()
    local _, ns = W.fresh({ tooltip = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        require("panelworld").world()
    end })
    for name, v in pairs({ UnitXP = 600, UnitXPMax = 1000, UnitLevel = 52, GetMaxPlayerLevel = 60 }) do _G[name] = function() return v end end
    ns.XPBar.Draw()
    T.truthy(ns.Links.UseGlobal("xp", ns.XPBar.Settings(), "borderSize", ns.XPBar.Reset))
    local paint, painted = ns.Render.HousingPaint, {}
    ns.Render.HousingPaint = function(h, v)
        if v.border then painted[h] = v.border.size end
        return paint(h, v)
    end
    local placard = ns.Render.PlacardPaint
    ns.Render.PlacardPaint = function(card, w, h, a, b, fill, lines)
        painted[card] = lines.ink
        return placard(card, w, h, a, b, fill, lines)
    end
    ns.XPBar.Draw()
    local function sizes()
        local xp = painted[ns.XPBar.Bar().comic.card]
        return { chat = painted[ns.ChatPanel.Panel().rail.bodyHousing], meter = painted[ns.Meter.Panel("main").body.housing],
            threat = painted[ns.Threat.Panel().body.housing], map = painted[ns.Minimap.Frames().ring.housing],
            windows = ns.Windows.Values().border.size, tooltips = ns.Tooltips.Border().size, xp = xp }
    end
    T.eq(ns.Windows.State() .. ns.Tooltips.State() .. ns.Minimap.State(), "ononon")
    setGlobal(ns, "panel.borderSize", 2)
    for id, size in pairs(sizes()) do T.eq(size, 2, id) end
    stub.EnterCombat()
    setGlobal(ns, "panel.borderSize", 3)
    for _, id in ipairs({ "windows", "tooltips", "map" }) do T.eq(sizes()[id], 2, id .. " wait") end
    T.eq(sizes().meter, 3, "a meter does not")
    T.eq(sizes().xp, 3)
    stub.LeaveCombat()
    for id, size in pairs(sizes()) do T.eq(size, 3, id .. " after it") end
    ns.Render.HousingPaint, ns.Render.PlacardPaint = paint, placard
    clean()
end)

T.test("panel links: a global edit reaches a module once, however many of its settings follow", function()
    local _, ns = W.fresh()
    local map, windows = 0, 0
    local mapApply, winApply = ns.Minimap.Apply, ns.Windows.Apply
    ns.Minimap.Apply = function() map = map + 1 end
    ns.Windows.Apply = function(path) windows = windows + 1 return winApply(path) end
    setGlobal(ns, "panel.borderOpacity", 0.5)
    ns.Minimap.Apply, ns.Windows.Apply = mapApply, winApply
    T.eq(map, 1)
    T.eq(windows, 1)
end)

T.test("panel links: Material C's own 1 px border stays 1 px until it follows, then scales as a set one", function()
    local _, ns = W.fresh()
    local X = ns.XPBar
    X.Set("look", "classic")
    local function border(k)
        local st = X.Settings()
        for _, it in ipairs(X.DrawList(100, 20, { e = 1, r = 0, q = 0, max = 2 }, X.Palette(X.Colors(nil, st), st), st, k)) do
            if it.key:find("border") or it.key:find("edge") then return math.min(it.w, it.h) end
        end
    end
    setGlobal(ns, "panel.borderSize", 3)
    T.eq(border(2), 1)
    T.truthy(ns.Links.UseGlobal("xp", X.Settings(), "borderSize", X.Reset))
    T.eq(border(2), 6)
end)

-- == The pages ==

local function controls(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do if type(c) == "table" and c.o then out[#out + 1] = c end end
    end
    return out
end

local function tab(ns, module, id)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    for i = 1, #T.sections(win) do
        ns.Workspace.SelectTab(i)
        if win.pageTab.id == id then return win end
    end
    error("no tab " .. id .. " on " .. module)
end

local function row(win, label)
    for _, c in ipairs(controls(win)) do if c.o.label == label then return c end end
    error("no row " .. label)
end

local PAGES = { chat = { "chat", "appearance", 11 }, meter = { "meters", "appearance", 22 }, threat = { "threat", "appearance", 12 },
    xp = { "xp", "appearance", 15 }, minimap = { "minimap", "general", 7, "map" }, strip = { "datatexts", "texts", 10, "strip" },

    -- The windows have their opacity alone, and the tooltips none (D42).

    windows = { "windows", "general", 1 } }

T.test("panel links: each page tags every linked setting, and its Follow global and Reset section work", function()
    local _, ns = W.fresh()
    setAll(ns)
    for name, page in pairs(PAGES) do
        local win, n = tab(ns, page[1], page[2]), 0

        -- The minimap's settings are on two pages, each with its sections (MM.SECTIONS).

        local id, mine = page[4] and "minimap" or name, {}
        for k in pairs(ns.Links.MAP[id]) do mine[k] = not page[4] or nil end
        for _, sec in ipairs(page[4] and ns.Links.Sections(id, ns.Minimap.SECTIONS[page[4]]) or {}) do
            for _, k in ipairs(sec.keys) do mine[k] = ns.Links.MAP[id][k] ~= nil or nil end
        end
        for _, c in ipairs(controls(win)) do
            if c.o.source then
                n = n + 1
                T.truthy(c.o.source.state() == "global" or c.o.source.state() == "local", id .. " " .. c.o.label)
            end
        end
        T.eq(n, page[3], name .. ": a tag for each link")
        local function press(b) b.hit:GetScript("OnClick")(b.hit) end
        press(win.actions.follow)
        for k in pairs(mine) do T.eq(ns.Links.Source(id, read(ns, id), k), "global", id .. " " .. k) end
        press(win.actions.reset)
        T.isnil((rawget(read(ns, id), "globalFollow") or {})[page[4] == "strip" and "wellAlpha" or next(mine)], id)
        for k in pairs(mine) do T.isnil(rawget(read(ns, id), k), id .. " " .. k) end
        ns.Workspace.Close()
    end
    clean()
end)

T.test("panel links: Reset section gives a module's other settings of the section their defaults back", function()
    local _, ns = W.fresh()
    put(ns, "minimap", "shadowSize", 9)
    local win = tab(ns, "minimap", "general")
    win.actions.reset.hit:GetScript("OnClick")(win.actions.reset.hit)
    T.eq(ns.Get("minimap.shadowSize"), ns.DEFAULTS.minimap.shadowSize)
    ns.Workspace.Close()
end)

T.test("panel links: a color picked on a page that follows a global color shows, and Cancel puts all of it back", function()
    local _, ns = W.fresh()
    setAll(ns)
    local rows = { { "chat", "Custom border color", "window.border.color", "chat" },
        { "meter", "Custom border color", "border.color", "meter" },
        { "threat", "Custom border color", "border.color", "threat" },
        { "xp", "Custom border color", "borderCustom", "xp" },
        { "minimap", "Map border custom color", "mapBorderCustom", "map" } }
    for _, r in ipairs(rows) do
        local id = r[1]
        local c = row(tab(ns, PAGES[id][1], PAGES[id][2]), r[2])
        local kept = c.o.keep()
        c.o.set({ 0.9, 0.5, 0.1 })
        near(drawn(ns)[r[4]].border.color, { 0.9, 0.5, 0.1 }, id .. " shows it")
        T.eq(kept.undo(), true, id)
        T.isnil(rawget(read(ns, id), r[3]), id .. " its color follows again")
        near(drawn(ns)[r[4]].border.color, BLUE, id)
        ns.Workspace.Close()
    end
    local c = row(tab(ns, "windows", "general"), "Window opacity (%)")
    c.o.set(20)
    T.eq(c.o.source.state(), "local")
    T.near(drawn(ns).windows.ground.alpha, 0.2, 1e-9)
    c.o.source.use()
    T.eq(c.o.source.state(), "global")
    T.near(drawn(ns).windows.ground.alpha, 0.33, 1e-9)
    ns.Workspace.Close()
    clean()
end)

T.test("panel links: a reset mark on a module's page shows on a stored default too, and clears it", function()
    local _, ns = W.fresh()
    local win = tab(ns, "minimap", "general")
    local c = row(win, "Map border opacity (%)")
    T.eq(c.o.reset.isDefault(), true)
    c.o.set(100)
    T.eq(rawget(ns.mod.db.minimap, "mapBorderAlpha"), 1)
    T.eq(c.o.reset.isDefault(), false)
    setGlobal(ns, "panel.borderOpacity", 0.4)
    T.eq(ns.Get("minimap.mapBorderAlpha"), 1, "the player's 100% stays")
    c.o.reset.run()
    T.isnil(rawget(ns.mod.db.minimap, "mapBorderAlpha"))
    T.near(ns.Get("minimap.mapBorderAlpha"), 0.4, 1e-9)
    ns.Workspace.Close()
end)

-- == The Panels tab ==

T.test("panel links: the Panels tab stores, resets, previews and is found by the search; opening it stores nothing", function()
    local _, ns = W.load()
    local win = tab(ns, "general", "panels")
    T.isnil((ns.mod.db.instances or {}).general, "nothing stored")
    T.eq(#controls(win), #GLOBALS + #SHARED, "a row for each global")
    local color = row(win, "Panel custom border color")
    ns.Controls.Set(row(win, "Panel border color"), "class")
    T.eq(color.o.disabled(), true, "while the class color is used")
    ns.Controls.Set(row(win, "Panel border color"), "custom")
    T.eq(color.o.disabled(), false)
    color.o.set(BLUE)
    ns.Controls.Set(row(win, "Panel background opacity"), 40)
    local PP = ns.WorkspacePanelPreview
    near(PP.Meter().body.housing.last and PP.Meter().body.housing.last.border.color or BLUE, BLUE)
    T.eq(rawget(ns.mod.db.instances.general, "panel.groundOpacity"), 0.4)
    ns.Links.SetGlobal("unit.bloom", 0.3)
    local reset = win.actions.reset
    T.truthy(reset.frame:IsShown() and not win.actions.follow.frame:IsShown())
    reset.hit:GetScript("OnClick")(reset.hit)
    for _, g in ipairs(GLOBALS) do T.isnil(rawget(ns.mod.db.instances.general, g), g) end
    T.eq(rawget(ns.mod.db.instances.general, "unit.bloom"), 0.3, "the Unit frames tab's stays")
    ns.Workspace.Close()
    clean()
end)

-- == Profiles ==

T.test("panel links: a profile's look brings the panels' colors, and keeps the opacities and sizes", function()
    local DUI, ns = W.fresh()
    local was = drawn(ns)
    ns.Profiles.Copy(W.id(ns, "Default"), "Look")
    local settings = select(2, W.id(ns, "Look")).settings
    settings.instances.general = settings.instances.general or {}
    for g, v in pairs({ ["panel.borderSource"] = "custom", ["panel.borderColor"] = BLUE, ["panel.ground"] = GREEN,
        ["panel.borderSize"] = 3, ["panel.groundOpacity"] = 0.1 }) do settings.instances.general[g] = v end
    settings.windows.globalFollow = { bodyColor = true, bodyAlpha = true }
    DUI, ns = W.use(DUI, ns, "Look")
    local now = drawn(ns)
    for id, p in pairs(now) do
        near(p.border.color, BLUE, id)
        T.near(p.border.size, was[id].border.size, 1e-9, id)
    end
    near(now.windows.ground.color, GREEN, "the windows' follow mark came")
    T.near(now.windows.ground.alpha, was.windows.ground.alpha, 1e-9, "an opacity's did not")
    T.near(now.meter.ground.alpha, was.meter.ground.alpha, 1e-9)
    clean()
end)
