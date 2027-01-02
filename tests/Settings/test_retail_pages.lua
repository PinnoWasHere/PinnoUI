-- The settings pages show only what the game has (Daylight UI hides the same pages on retail).
local U = require("unit_parity")
local RETAIL = os.getenv("PENULTIMATEUI_GAME") == "retail"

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
    T.eq(listed.arena == true, not RETAIL, "PvP frames")
    T.eq(listed.flight == true, not RETAIL, "Flight timer")
end)

T.test("settings pages: the nameplates' points tab has the class's own name on retail", function()
    for class, name in pairs({ PALADIN = "Holy Power", WARLOCK = "Soul Shards", ROGUE = "Combo points", WARRIOR = "Class points" }) do
        local w = U.load({ class = class })
        name = RETAIL and name or "Combo points"
        T.truthy(labels(w.ns, "plates")[name], class)
        T.eq(w.ns.Daylight.Plates.PointsRow(class), "Show " .. (name:find(" points$") and name:lower() or name))
    end
end)

T.test("settings previews: a character has a last name on Forever alone", function()
    local w = U.load()
    T.eq(w.ns.Daylight.StyleName("Dawnguard", "Hale", "party"), RETAIL and "Dawnguard" or "Dawnguard Hale")
end)
