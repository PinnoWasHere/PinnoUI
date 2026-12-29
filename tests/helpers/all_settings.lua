local stub = require("stub")

-- What the tests of Daylight UI's settings on PinnoUI's pages share (test_all_settings.lua, test_all_settings_save_*.lua).

-- Daylight UI's pages that live in PinnoUI whole, and the settings page each is on.
local HOME = { ["Chat.chat"] = "chat", ["InfoPanel.map"] = "minimap", ["InfoPanel.data"] = "datatexts", ["InfoPanel.panel"] = "datatexts",
    ["InfoPanel.xp"] = "xp", ["InfoPanel.meter"] = "meters", ["Tooltip.tooltip"] = "tooltips", ["QoL.zone"] = "banners",
    ["QoL.loot"] = "loot", ["Skins.rolls"] = "loot", ["QoL.flight"] = "flight" }

-- Rows PinnoUI's page has a control of its own for.
local OWN = { ["InfoPanel.meter"] = { ["Settings for"] = "a list of the windows Daylight UI draws",
    ["Your windows"] = "their name, order and removal", ["New window"] = "a button for each kind PinnoUI does not draw" } }

-- Rows PinnoUI's page keeps out of sight with every PinnoUI part on.
local HIDES = { ["InfoPanel.xp"] = { ["Settings for"] = "PinnoUI draws the experience bar, so only the reputation bar's animation is left" } }

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true, tooltip = true, qol = true, skins = true, quests = true })
    return ns, DUI
end

-- Builds every section of settings page id. Gives how often each of Daylight UI's rows was made a control there, and the
-- last of them, by its item. of: count the rows of that page of Daylight UI alone; two of its pages can share an item.
local function built(ns, id, of)
    local times, controls = {}, {}
    local K = ns.WorkspaceTheirs.KINDS
    for kind, make in pairs(K) do
        K[kind] = function(row, card)
            local maker = make(row, card)
            return function(parent)
                local c = maker(parent)
                if row.page.id == of then times[row.item], controls[row.item] = (times[row.item] or 0) + 1, c end
                return c
            end
        end
    end
    ns.Workspace.Open(id)
    for i in ipairs(ns.Workspace.TabLabels(id)) do ns.Workspace.SelectTab(i) end
    return times, controls
end

local function section(ns, id, tab)
    ns.Workspace.Open(id)
    for _, m in ipairs(ns.Workspace.Window().search.o.modules()) do
        for i, t in ipairs(m.id == id and m.tabs or {}) do
            if t.id == tab then ns.Workspace.SelectTab(i) end
        end
    end
    local by = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and type(c.o.label) == "string" then by[c.o.label] = c end
        end
    end
    return by
end

return { HOME = HOME, OWN = OWN, HIDES = HIDES, load = load, built = built, section = section }
