local stub = require("stub")
require("former_look").Quiet()
local L = require("live_aura_world")
local answering, settle, num, general = L.answering, L.settle, L.num, L.general
local rowsOf, snapshot, world = L.rowsOf, L.snapshot, L.world

-- A change of Daylight UI's General style reaches the live aura icons that exist (docs/tasks/live-aura-style.yaml): each
-- is drawn as one made after a reload would be.

for _, kind in ipairs({ "party", "player", "target" }) do
    for _, quiet in ipairs({ true, false }) do L.styles(kind, quiet, quiet and "the Quiet look on" or "the Quiet look off") end
end

T.test("live aura style: a change in a restriction waits for its end, and an unchanged style draws nothing", function()
    local DUI, ns = world("party", false, {})
    local box = rowsOf(ns, "party").buff.container
    local q = ns.GroupHeader.AuraIcons.Made(box)[box.__groups.buffs.button]
    local size = function() return (select(2, q.parts.duration:GetFont())) end
    local GA, was, n = ns.Daylight.GroupAuras, size(), 0
    local border = GA.Reborder
    GA.Reborder = function(...) n = n + 1 return border(...) end
    stub.SetRestriction("PvPMatch", true)
    general(DUI, { fontScale = 1.5, borderPx = 3 })
    T.eq(size(), was, "locked icons wait")
    T.eq(stub.lockErrors, 0)
    stub.SetRestriction("PvPMatch", false)
    settle()
    T.near(size(), was * 1.5, 0.3, "and take it as it lifts")
    local rows = n
    T.truthy(rows > 0, "fixture: borders drawn")
    n = 0
    general(DUI, { fontScale = 1.2, borderPx = 2, accent = "custom" })
    T.eq(n, rows, "several settings at once draw each row once")
    n = 0
    ns.Party.Set("auraEdge.alpha", 0.5)
    for _ = 1, 5 do stub.RunTimers() end
    T.eq(n, 0, "nothing draws the borders again without a change")
    GA.Reborder = border
end)

T.test("live aura style: a fight holds it back, and the player's own icons take it after", function()
    local DUI, ns = world("player", false, {})
    local c = ns.PlayerAuras.Set().buff
    local p = c.buttons[c.__groups.all.button]
    local function edge() return num((p.outline[1]:GetVertexColor())) end
    local was = edge()
    stub.EnterCombat()
    rawset(_G, "CUSTOM_CLASS_COLORS", { [select(2, UnitClass("player"))] = { r = 0.1, g = 0.9, b = 0.2 } })
    general(DUI, { accentSoftness = 0.5 })
    T.eq(edge(), was)
    T.eq(stub.lockErrors, 0)
    stub.LeaveCombat()
    settle()
    rawset(_G, "CUSTOM_CLASS_COLORS", nil)
    T.truthy(edge() ~= was, "the accent border follows")
end)

T.test("live aura style: a dispel color reaches the Player's and Target's icons and their previews at once", function()
    local w = require("unit_parity").load()
    for i, id in ipairs({ "player", "target" }) do
        w:open(id, "Auras")
        local c = rowsOf(w.ns, id).debuff
        w.DUI:Set("UnitFrames", "colors.dispelMagic", { 0.9, 0.1 * i, 0.6 })
        settle()
        T.near(c.look.colors.Magic[2], w.ns.PlayerAuras.DispelColors().Magic[2], 1e-6, id)
        T.eq(#w:diff(id), 0, id .. ": as its preview")
    end
end)

T.test("live aura style: a row size used before comes back in the style of now", function()
    local DUI, ns = world("party", false, {})
    local P = ns.Party
    local first, box = P.Settings()["buff.size"], rowsOf(ns, "party").buff.container
    local fs = ns.GroupHeader.AuraIcons.Made(box)[box.__groups.buffs.button].parts.duration
    local _, was = fs:GetFont()
    P.Set("buff.size", first + 4)
    T.truthy(rowsOf(ns, "party").buff.container ~= box, "fixture: another row")
    general(DUI, { fontScale = 1.5 })
    P.Set("buff.size", first)
    settle()
    T.eq(rowsOf(ns, "party").buff.container, box, "fixture: the first row again")
    T.near((select(2, fs:GetFont())), was * 1.5, 0.3)
end)
