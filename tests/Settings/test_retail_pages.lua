-- The settings pages show only what the game has (Daylight UI hides the same pages on retail).
local U = require("unit_parity")
local RETAIL = os.getenv("PINNOUI_GAME") == "retail"

local function labels(ns, id)
    local out = {}
    for _, label in ipairs(ns.Workspace.TabLabels(id)) do out[label] = true end
    return out
end

T.test("settings pages: what only Forever has is offered on Forever alone", function()
    local w = U.load()
    local listed = {}
    for _, id in ipairs(w.ns.Workspace.Listed()) do listed[id] = true end
    T.eq(labels(w.ns, "player")["Swing timer"] == true, not RETAIL, "Player / Swing timer")
    T.eq(labels(w.ns, "target")["Combo points"] == true, not RETAIL, "Target / Combo points")
    T.eq(listed.druidbars == true, not RETAIL, "Druid bars")
    T.eq(listed.flight == true, not RETAIL, "Flight timer")
end)

T.test("settings previews: a character has a last name on Forever alone", function()
    local w = U.load()
    T.eq(w.ns.Daylight.StyleName("Dawnguard", "Hale", "party"), RETAIL and "Dawnguard" or "Dawnguard Hale")
end)
