local stub = require("stub")
local RW = require("retailworld")

-- Retail's class resources have their settings on PenUltimate UI's Player frame page (WorkspacePlayer.lua).

local function load(class, game)
    game = game or "retail"
    local DUI, ns = stub.LoadPlugin({ module = true, game = game, before = function()
        if game == "retail" then RW.Player({ class = class }) end
        rawset(_G, "GetRuneCooldown", rawget(_G, "GetRuneCooldown") or function() return 0, 10, true end)
    end })
    return ns, DUI
end

-- The section's place among the page's, or nil.
local function sectionAt(ns)
    ns.Workspace.Open("player")
    for i, label in ipairs(ns.Workspace.TabLabels("player")) do
        if label == "Class resources" then return i end
    end
end

-- The names of the controls on the open section, by control.
local function names(ns)
    local out = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local name = type(c) == "table" and c.o and c.o.label
            if type(name) == "string" and name ~= "" then out[name] = c end
        end
    end
    return out
end

local HAS = { PALADIN = "Holy Power", DEATHKNIGHT = "Runes", SHAMAN = "Extra Mana Bar", PRIEST = "Extra Mana Bar", MONK = "Chi", WARRIOR = "Skyriding Charges" }
for class, name in pairs(HAS) do
    T.test("retail: a " .. class .. " sets " .. name .. " on the Player frame page", function()
        local ns = load(class)
        local at = sectionAt(ns)
        T.truthy(at, "the section is there")
        ns.Workspace.SelectTab(at)
        local c = names(ns)
        for _, what in ipairs({ "position", "side", "width", "height", "left / right", "up / down", "color", "background color" }) do
            T.truthy(c[name .. " " .. what], name .. " " .. what)
        end
    end)
end

T.test("retail: PenUltimate UI's place and height stand in for Daylight UI's side and height", function()
    local ns, DUI = load("PALADIN")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Resources.Apply()
    stub.RunTimers()
    ns.Workspace.SelectTab(sectionAt(ns))
    local c = names(ns)
    local function seen(what) return not (c["Holy Power " .. what].o.hidden and c["Holy Power " .. what].o.hidden()) end
    T.falsy(seen("side"))
    T.falsy(seen("height"), "the power bar gives it")
    c["Holy Power as tall as the power bar"].o.set(false)
    T.truthy(seen("height"))
    c["Holy Power place"].o.set("frame")
    T.eq(ns.Player.Settings()["res.holyPower.place"], "frame")
    c["Holy Power place"].o.set("above")
    stub.RunTimers()
    T.eq((DUI:GetModule("UnitFrames").ns.Resources.rows.holyPower:GetPoint(1)), "BOTTOM", "it stands on the frame")
end)

T.test("Forever has no section for class resources", function()
    T.isnil(sectionAt((load(nil, "forever"))))
end)

T.test("retail: a change on the page is Daylight UI's own setting, and moves the row", function()
    local ns, DUI = load("PALADIN")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Resources.Apply()
    stub.RunTimers()
    ns.Workspace.SelectTab(sectionAt(ns))
    local row = DUI:GetModule("UnitFrames").ns.Resources.rows.holyPower
    local before = select(4, row:GetPoint(1))
    names(ns)["Holy Power left / right"].o.set(12)
    stub.RunTimers()
    T.eq(DUI:Get("UnitFrames", "resources.holyPower.x"), 12)
    T.near(select(4, row:GetPoint(1)) - before, 12, 0.01)
end)

T.test("retail: a row on the frame has its fade on the page, and every row PenUltimate UI's line", function()
    local ns, DUI = load("PALADIN")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Resources.Apply()
    stub.RunTimers()
    ns.Workspace.SelectTab(sectionAt(ns))
    local own, mode
    for _, card in ipairs(ns.Daylight.Rows.Cards("UnitFrames.player")) do
        for _, row in ipairs(card.rows) do
            if row.item.key == "resources.holyPower.ownFade" then own = row.item.label end
            if row.item.key == "resources.holyPower.fade.mode" then mode = "Holy Power visible" end
        end
    end
    local c = names(ns)
    T.truthy(own and c[own], "its switch")
    T.falsy(c[own].o.hidden and c[own].o.hidden(), "shows on the frame")
    c[own].o.set(true)
    T.eq(DUI:Get("UnitFrames", "resources.holyPower.ownFade"), true)
    stub.RunTimers()
    T.falsy(c[mode].o.hidden and c[mode].o.hidden(), "when it is seen")
    T.falsy(c[mode].o.disabled and c[mode].o.disabled())
    c["Class resource line size"].o.set(3)
    T.eq(ns.Player.Settings()["res.lineSize"], 3)
    T.truthy(c["Class resource line color"] and c["Class resource light opacity"] and c["Class resource light height"])
end)
