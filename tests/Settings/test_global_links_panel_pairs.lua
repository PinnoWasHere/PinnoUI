local stub = require("stub")
local W = require("profiles_world")

-- A panel's border color and its source stay together under Global appearance > Panels
-- (docs/tasks/global-links-panels.yaml): a color the player picks shows for good, and one he left behind never
-- comes back by a global edit.

local BLUE, RED = { 0.1, 0.2, 0.9 }, { 0.9, 0.1, 0.2 }

-- Each border: its settings id, source key, color key, and its color row on page, tab, where it has one (D42).
local BORDERS = {
    { "chat", "window.border.source", "window.border.color", "chat", "appearance", "Custom border color" },
    { "meter", "border.source", "border.color", "meters", "appearance", "Custom border color" },
    { "threat", "border.source", "border.color", "threat", "appearance", "Custom border color" },
    { "xp", "borderColor", "borderCustom", "xp", "appearance", "Custom border color" },
    { "minimap", "mapBorderColor", "mapBorderCustom", "minimap", "general", "Map border custom color" },
    { "minimap", "stripBorderColor", "stripBorderCustom", "minimap", "general", "Strip border custom color" },
    { "tooltips", "borderSource", "borderColor" },
    { "windows", "borderSource", "borderColor" },
}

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

-- The custom color border b draws, or its source while that is another.
local function drawn(ns, b)
    local t = read(ns, b[1])
    if t[b[2]] ~= "custom" then return t[b[2]] end
    return W.text({ t[b[3]][1], t[b[3]][2], t[b[3]][3] })
end

local function setGlobal(ns, source, color)
    for g, v in pairs({ ["panel.borderSource"] = source or false, ["panel.borderColor"] = color or false }) do
        T.truthy(ns.Links.SetGlobal(g, v or nil), g)
        ns.Links.Changed(g)
    end
end

-- The color control of border b on its page: { set, keep }.
local function control(ns, b)
    ns.Workspace.Open(b[4])
    local win = ns.Workspace.Window()
    for i = 1, #T.sections(win) do
        ns.Workspace.SelectTab(i)
        if win.pageTab.id == b[5] then break end
    end
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.o and c.o.label == b[6] then return c.o.tint or c.o end
        end
    end
    error("no row " .. b[6])
end

T.test("panel pairs: a color picked while the source follows the global stays on the screen when the global is reset", function()
    local _, ns = W.fresh()
    for _, b in ipairs(BORDERS) do
        local what = b[1] .. " " .. b[3]
        setGlobal(ns, "custom", RED)
        T.eq(drawn(ns, b), W.text(RED), what .. " follows")
        if b[4] then
            local c = control(ns, b)
            local kept = c.keep()
            c.set(BLUE)
            T.eq(drawn(ns, b), W.text(BLUE), what .. " shows the pick")
            setGlobal(ns)
            T.eq(drawn(ns, b), W.text(BLUE), what .. " after the global is reset")
            T.eq(kept.undo(), true, what)
            T.isnil(rawget(read(ns, b[1]), b[2]), what .. ": Cancel clears the source")
            T.isnil(rawget(read(ns, b[1]), b[3]), what .. ": and the color")
            ns.Workspace.Close()
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "", "no Lua error")
end)

-- Every panel border ships as Custom color, so a color stored beside a reset source is the one it shows.
T.test("panel pairs: a color kept when its source was reset stays under a global color, and Use global clears it", function()
    local _, ns = W.fresh()
    for _, b in ipairs(BORDERS) do
        local id, what = b[1], b[1] .. " " .. b[3]
        put(ns, id, b[3], BLUE)
        put(ns, id, b[2], nil)
        T.eq(drawn(ns, b), W.text(BLUE), what .. " shows it")
        setGlobal(ns, "custom", RED)
        T.eq(drawn(ns, b), W.text(BLUE), what .. " under a global color too")
        T.eq(ns.Links.Source(id, read(ns, id), b[2]) == "global", drawn(ns, b) == W.text(RED), what .. ": the tag says what is drawn")
        T.truthy(ns.Links.UseGlobal(id, read(ns, id), b[2], function(k) return put(ns, id, k, nil) end), what)
        T.isnil(rawget(read(ns, id), b[3]), what .. ": Use global clears both")
        T.eq(drawn(ns, b), W.text(RED), what .. " follows")
        setGlobal(ns)
    end
    T.eq(table.concat(stub.errors, "\n"), "", "no Lua error")
end)

T.test("panel pairs: a border on its own Custom color source is drawn again when the global source goes to or from Graphite", function()
    local _, ns = W.fresh()
    for _, b in ipairs(BORDERS) do
        if ns.Links.MAP[b[1]][b[3]].with then
            put(ns, b[1], b[2], "custom")
            setGlobal(ns, "graphite", RED)
            local real, told = ns.Links.Tell, {}
            ns.Links.Tell = function(id, k)
                told[id .. "." .. k] = true
                return real(id, k)
            end
            T.truthy(ns.Links.SetGlobal("panel.borderSource", "custom"))
            ns.Links.Changed("panel.borderSource")
            ns.Links.Tell = real
            local page = false
            for path in pairs(told) do page = page or path:find("^" .. b[1] .. "%.") ~= nil end
            T.truthy(page, b[1] .. " " .. b[3] .. " is told")
            T.eq(drawn(ns, b), W.text(RED), b[1] .. " " .. b[3])
            put(ns, b[1], b[2], nil)
            setGlobal(ns)
        end
    end
end)
