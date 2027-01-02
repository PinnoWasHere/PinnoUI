local stub = require("stub")

-- The player frame's page in PenUltimate UI Settings (PenUltimateUI/Settings/WorkspacePlayer.lua) on the real pinned
-- Daylight UI unit frames: listed whether the module is on or off, its tabs and sections, every
-- control writing its own key through Player.Set and resetting it, a store round trip, combat
-- (a size waits for the fight's end, a color applies at once), and the Settings Preview, an
-- instance of its own on fixture values with no secure button and no unit events.

local TABS = { "General", "Layout", "Content", "Appearance", "Visibility", "Cast bar", "Swing timer" }
if os.getenv("PENULTIMATEUI_GAME") == "retail" then TABS[#TABS] = "Class resources" end

local function unit()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- These tests hold the Porcelain body as built before V2 became the default (owner,
-- 2026-12-12), so each selects architecture = "porcelain" (o.bare: none).
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = unit() })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
        if o.before then o.before() end
    end })
    if not o.bare then ns.Player.Set("architecture", "porcelain") end
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function openTab(ns, tab)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    return ns.Workspace.Window()
end

local function find(ns, tab, label)
    local win = openTab(ns, tab)
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

local function every(ns)
    local out = {}
    for tab = 1, #TABS do
        local win = openTab(ns, tab)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" then out[#out + 1] = { c = c, tab = tab, label = labelOf(c) } end
            end
        end
    end
    return out
end

-- Runs visit on every control of every tab while that tab is open: the kit reuses a page's
-- controls when another tab opens, so a control is used only on its own page.
local function eachControl(ns, visit)
    for tab = 1, #TABS do
        local list = {}
        local win = openTab(ns, tab)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" then list[#list + 1] = { c = c, tab = tab, label = labelOf(c) } end
            end
        end
        for _, e in ipairs(list) do visit(e) end
    end
end

local function store(ns) return ns.Layout.Peek("player") end

T.test("player page: listed while the module is off (D15 Q4), and once it is on", function()
    local _, ns = load({ on = false })
    local off = false
    for _, id in ipairs(ns.Workspace.Listed()) do if id == "player" then off = true end end
    T.truthy(off, "listed with the module off")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local listed = false
    for _, id in ipairs(ns.Workspace.Listed()) do if id == "player" then listed = true end end
    T.truthy(listed, "listed with the module on")
    ns.Workspace.Open("player")
    T.eq(ns.Workspace.Window().title:GetText(), "Player frame")
    ns.Workspace.Close()
end)

T.test("player page: eight tabs grouped by intent, with Appearance's sections", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    T.eq(#T.sections(win), #TABS)
    for i, name in ipairs(TABS) do T.eq(T.sections(win)[i].text:GetText(), name) end
    win = openTab(ns, 4)
    local titles = {}
    for _, row in ipairs(win.page.rows) do if row.section then titles[#titles + 1] = row.section.heading:GetText() end end
    T.eq(table.concat(titles, ", "), "Health body, V2 angle, V2 fill, V2 background, V2 ghost, V2 vibrancy, V2 bloom, "
        .. "V2 shadow, V2 texture, V2 identity stroke, V2 printed dots, V2 shine, V2 end line, V2 outer line, V2 border, Identity rail, Rail level, Rail name, Power strip, Power angle, Power fill, Power background, "
        .. "Power ghost, Power vibrancy, Power bloom, Power shadow, Power texture, "
        .. "Power printed dots, Power shine, Power end line, Power outer line, Power offset print, Power border, Power bridge, Power inset, "
        .. "V2 predictions, Comic art, Eye panel, Combat edge, Resting, Fonts, Colors, Textures, "
        .. "Accents, Aura borders")
    ns.Workspace.Close()
end)

T.test("player page: opening every tab writes nothing; no illumination control", function()
    local _, ns = load()
    local before = {}
    for k, v in pairs(store(ns)) do before[k] = v end
    local seen = 0
    for _, e in ipairs(every(ns)) do
        seen = seen + 1
        T.falsy((e.label or ""):lower():find("illumination"), tostring(e.label))
    end
    for k, v in pairs(store(ns)) do T.eq(v, before[k], "unchanged " .. k) end
    for k in pairs(before) do T.truthy(rawget(store(ns), k) ~= nil, "kept " .. k) end
    T.truthy(seen > 100, "walked " .. seen .. " controls")
    ns.Workspace.Close()
end)

-- A value the control can take that differs from its current one.
local function another(c)
    local o = c.o
    local v = o.get and o.get()
    if o.choices then
        for _, ch in ipairs(o.choices()) do if ch[1] ~= v then return ch[1] end end
        return nil
    end
    if type(v) == "boolean" then return not v end
    if type(v) == "table" then return { 0.25, 0.5, 0.75 } end
    if type(v) == "number" and o.min and o.max then return v == o.max and o.min or o.max end
    return nil
end

T.test("player page: every bound control writes its key, survives a store round trip and resets", function()
    local _, ns = load()
    local writes = {}
    local set = ns.Player.Set
    ns.Player.Set = function(k, v) writes[#writes + 1] = k return set(k, v) end
    local tried = 0

    -- The fades write their own tables (Player.SetFade), Daylight UI's rows its own settings: the next
    -- test and the sheet's reuse checks try those.

    eachControl(ns, function(e)
        local c = e.c
        local o = c.o
        local mover = e.label == "Scale %"
        if o and o.reset and o.set and o.get and not (o.disabled and o.disabled()) and e.tab ~= 5 and not mover
            and not o.fade and not o.daylight and TABS[e.tab] ~= "Class resources" then

            -- From the default: first adoption may have set a value another() would pick back.

            o.reset.run()
            local v = another(c)
            if v ~= nil then
                local n = #writes
                ns.Controls.Set(c, v)
                T.truthy(#writes > n, e.label .. " wrote through Player.Set")
                local key = writes[#writes]
                local saved = rawget(store(ns), key)
                T.truthy(saved ~= nil, e.label .. " stored " .. tostring(key))
                T.falsy(o.reset.isDefault(), e.label .. " shows its reset")
                o.reset.run()
                T.truthy(o.reset.isDefault(), e.label .. " reset")
                tried = tried + 1
            end
        end
    end)
    ns.Player.Set = set
    T.truthy(tried > 80, "controls tried: " .. tried)

    -- A store round trip: a copy of the saved table draws the same values.

    T.truthy(ns.Player.Set("border.alpha", 0.3))
    T.truthy(ns.Player.Set("health.custom", { 0.1, 0.2, 0.3 }))
    local copy = {}
    for k, v in pairs(store(ns)) do copy[k] = type(v) == "table" and { unpack(v) } or v end
    local again = ns.Player.New({ key = "player.copy", store = function() return copy end })
    local s = again.Settings()
    T.eq(s["border.alpha"], 0.3)
    T.eq(s["health.custom"][3], 0.3)
    ns.Workspace.Close()
end)

T.test("player page: Reset to Preset keeps the preset; the preset dropdown switches recipes", function()
    local _, ns = load()
    ns.Controls.Set(find(ns, 1, "Preset"), "quiet")
    T.eq(rawget(store(ns), "preset"), "quiet")
    ns.Controls.Set(find(ns, 4, "Border opacity"), 30)
    T.eq(rawget(store(ns), "border.alpha"), 0.3)
    local reset = find(ns, 1, "Reset to Preset")
    reset.o.run()
    T.isnil(rawget(store(ns), "border.alpha"))
    T.eq(rawget(store(ns), "preset"), "quiet")
    ns.Workspace.Close()
end)

T.test("player page: in a fight a size change waits for its end and a color applies at once", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    stub.secure = true
    stub.EnterCombat()
    local w = f.px.W
    ns.Controls.Set(find(ns, 2, "Width"), 250)
    T.eq(f.px.W, w, "the protected size waits")
    T.truthy(select(2, ns.Player.Pending()), "pending")
    ns.Controls.Set(find(ns, 4, "Border opacity"), 20)
    local seen
    for _, it in ipairs(f.list) do if it.key == "player:borderTop" then seen = it.alpha end end
    T.eq(seen, 0.2, "the color applies in the fight")
    stub.LeaveCombat()
    T.truthy(f.px.W ~= w, "laid out when the fight ends")
    stub.secure = false
    ns.Workspace.Close()
end)

T.test("player page: the Settings Preview is its own instance on the fixture, no secure button and no events", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local p = ns.WorkspacePlayer.Preview()
    T.truthy(p, "an instance")
    local f = p.Frame()
    T.falsy(f.frame:IsProtected(), "no secure button")
    T.falsy(f.events:IsEventRegistered("UNIT_HEALTH"), "no unit events")
    T.eq(stub.Text(f.text.amount), "7.4K", "the fixture's health at Combat (059-J 74%), shortened as the game does")
    T.eq(stub.Text(f.text.percent), "74%")
    T.truthy(f.status.icons.rest:IsShown() and f.status.icons.leader:IsShown(), "the signals")
    ns.Player.Set("border.alpha", 0.4)
    ns.Workspace.Refresh()
    local seen
    for _, it in ipairs(f.list) do if it.key == "player:borderTop" then seen = it.alpha end end
    T.eq(seen, 0.4, "it draws the frame's settings")
    ns.Workspace.Close()
end)

T.test("player page: the page lays out without overlap at 0.64 and 0.5333", function()
    for _, scale in ipairs({ 0.64, 0.5333 }) do
        local _, ns = load({ scale = scale })
        for tab = 1, #TABS do
            local win = openTab(ns, tab)
            local boxes = {}
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if type(c) == "table" and c.frame then
                        local l, b, w, h = c.frame:GetRect()
                        if l then boxes[#boxes + 1] = { l = l, b = b, r = l + w, t = b + h, label = labelOf(c) } end
                    end
                end
            end
            for i = 1, #boxes do
                for j = i + 1, #boxes do
                    local a, b = boxes[i], boxes[j]
                    local hit = a.l < b.r - 0.01 and b.l < a.r - 0.01 and a.b < b.t - 0.01 and b.b < a.t - 0.01
                    T.falsy(hit, scale .. " tab " .. tab .. ": " .. tostring(a.label) .. " over " .. tostring(b.label))
                end
            end
        end
        ns.Workspace.Close()
    end
end)
