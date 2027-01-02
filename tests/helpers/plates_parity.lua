local stub = require("stub")
local W = require("plates_world")
local S = require("surface_parity")

-- The Enemy nameplates page's preview against live plates of the same mobs (D17). The mobs come from
-- the preview's own table (WorkspacePlatePreview.MOBS): each is a game unit with a nameplate, and the
-- live plate Daylight UI and PenUltimate UI draw for it is compared with the sample.

local L = S.class()
S.Plates = L

-- == What the preview cannot draw ==

L.KNOWN = {
    { name = "the ghost's motion", said = "a still ghost",
        why = "its wait, drain and fade are motion; both sides are compared while it holds" },
    { name = "a cast, auras, a raid mark or whom the mob is after", said = "no cast, auras or marks",
        why = "Daylight UI draws them; PenUltimate UI changes none, and the fixture mobs have none" },
    { name = "the other plates with nothing targeted", said = "others as beside a target",
        why = "Daylight UI's settings for the others apply only then; the live ones are compared while a fourth mob is the target" },
}
-- A class without points has no live row; there the tab is held to a rogue's (test_parity_plates.lua).

L.POINTS = { { name = "the points", said = "always show here", why = "they are styled there on any class" } }

-- The player's target while the other plates are looked at: a mob of its own, on no preview.

local ELSEWHERE = "nameplate4"

-- The server's answer and the level of the live mob for each difficulty of the preview.

L.HARD = { trivial = { 0, 58 }, easy = { 1, 58 }, fair = { 2, 58 }, difficult = { 3, 58 }, impossible = { 4, 58 }, skull = { 4, -1 } }
local UNITS = { elite = "nameplate1", threat = "nameplate2", quest = "nameplate3" }

-- o.class: the player's class. o.points: PenUltimate UI's look on the plate's combo points. o.module: Daylight
-- UI's unit frames too, which own the points' colors.
function L.load(o)
    o = o or {}
    local DUI, ns = W.load({ module = o.module, class = o.class or "MAGE", before = function()
        S.before()

        -- The client reads a health share off a curve, and tells of a mob's power.

        require("aura_client").Curves()
        table.insert(stub.onReset, function() _G.C_CurveUtil = nil end)

        _G.UnitHealthPercent = function(u, _, curve)
            local x = stub.units[u]
            local share = x and x.health / x.maxHealth or 0
            if type(curve) == "table" and curve.Evaluate then return curve:Evaluate(share) end
            return share * 100
        end
        _G.UnitPower = function(u, kind)
            if u == "player" and kind ~= nil and kind > 3 then return stub.comboPoints or 0 end   -- retail's points
            return stub.units[u] and stub.units[u].power or 0
        end
        _G.UnitPowerMax = function(u) return stub.units[u] and stub.units[u].maxPower or 0 end
        _G.UnitPowerType = function(u)
            if stub.units[u] and stub.units[u].powerToken == "MANA" then return 0, "MANA" end
            return 1, "RAGE"
        end
        _G.UnitPowerPercent = function(u) return _G.UnitPowerMax(u) > 0 and _G.UnitPower(u) / _G.UnitPowerMax(u) * 100 or 0 end
    end })
    local w = S.new(L, { DUI = DUI, ns = ns, plates = {}, mobs = {} })
    local PP = ns.WorkspacePlatePreview

    -- The live mobs are the test's own copy, taken before the page opens.

    for key, m in pairs(PP.MOBS) do
        w.mobs[key] = {}
        for k, v in pairs(m) do w.mobs[key][k] = v end
    end
    stub.comboPoints = PP.POINTS

    -- The client's words of a tooltip's level line, which Daylight UI knows it by.

    _G.TOOLTIP_UNIT_LEVEL = "Level %s"
    _G.C_TooltipInfo = { GetUnit = function(unit)
        for key, u in pairs(UNITS) do
            local m, E = w.mobs[key], Enum.TooltipDataLineType
            if u == unit then
                local lines = { { leftText = m.called or m.name }, { leftText = (m.title or m.job) or "Level " .. m.level } }
                if m.quest then
                    lines[3] = { type = E.QuestTitle, leftText = "Freedom" }
                    lines[4] = { type = E.QuestObjective, leftText = (m.called or m.name) .. ": " .. m.quest }
                end
                return { lines = lines }
            end
        end
    end }
    stub.inGroup = true
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    for key, unit in pairs(UNITS) do
        local m = w.mobs[key]
        w.plates[key] = W.show(unit, W.mob(m.called or m.name, { level = m.level, classification = m.classification, title = m.title or m.job,
            health = m.healthValue, maxHealth = m.most, pct = m.health, power = m.powerValue, maxPower = m.power and m.powerValue / m.power * 100,
            powerToken = m.powerToken,

            -- How hard a mob is to the player is the server's answer, which only a real unit has.

            difficulty = m.hard,
            threatList = m.threat and { player = { status = 3, scaled = 100, raw = 0, value = 0 } } or nil }))
        stub.FireEvent("UNIT_THREAT_LIST_UPDATE", unit)
        local np = C_NamePlate.GetNamePlateForUnit(unit)
        np:SetSize(110, 45)
        np:SetPoint("CENTER", UIParent, "CENTER")
    end
    W.show(ELSEWHERE, W.mob("Scarlet Scout", { level = 58, health = 100, maxHealth = 100, pct = 100 }))
    w:tick(4)
    return w
end

-- Edits set ("target" or "other") on the open tab.
function L:edit(set)
    for _, e in ipairs(self:controls()) do
        if e.label == "Settings for" then e.c.o.set(set) end
    end
    stub.RunTimers()
    assert(self.ns.Plates.Editing() == set, "parity: the set edited")
end

-- The player's role in his group, told as the game does.
function L:role(role)
    self:answer("UnitGroupRolesAssigned", function() return role end)
    stub.FireEvent("PLAYER_ROLES_ASSIGNED")
    self:tick(1)
end

-- The plates as the game gives them anew behind a loading screen.
function L:renew()
    stub.nameplates.Manager.Refresh()
    self:tick(2)
end

-- Every difference of the open tab's plates.
function L:diff()
    local ns, out = self.ns, {}
    local PP = ns.WorkspacePlatePreview
    local id = ns.Workspace.Window().pageTab.id
    local tab, view = PP.TABS[id], PP.View(id)
    local target = tab.target or ns.Plates.Editing() == "target"

    -- What a change set going has come to rest, on both sides.

    self:tick(2)
    for i, key in ipairs(tab) do
        local unit, m = UNITS[key], self.mobs[key]

        local p = self.plates[key]
        local to = target and unit or ELSEWHERE
        if self.aimed ~= to then
            W.target(to)
            self.aimed = to
            self:tick(1)
        end
        local u = stub.units[unit]

        -- The difficulty the Rail tab's preview shows, told as the game tells of a level.

        local hard = key == "elite" and L.HARD[PP.Hard()] or { m.hard, m.level }
        if u.difficulty ~= hard[1] or u.level ~= hard[2] then
            u.difficulty, u.level = hard[1], hard[2]
            stub.FireEvent("UNIT_LEVEL", unit)
            self:tick(1)
        end

        -- The last hit, the ghost holding.

        if m.was then
            u.health = m.was
            stub.FireEvent("UNIT_HEALTH", unit)
            stub.RunTimers()
            u.health = m.healthValue
            stub.FireEvent("UNIT_HEALTH", unit)
        end
        local d = view.plates[i]

        -- The mob carries no aura, so the client shows none of its aura buttons.

        for _, row in pairs(p.auras) do
            for _, b in ipairs(type(row) == "table" and row.buttons or {}) do b:Hide() end
        end
        local live = { frames = { p }, names = { plate = p, skin = ns.Plates.States()[p] } }
        local held = stub.nameplates.Combo.row
        if held and held.plate == p then live.names["plate.comboRow"] = held end
        local sample = { frames = { d.p }, names = { plate = d.p, skin = d.skin } }

        -- The outline's light goes round and round: both are put at one moment of its lap.

        for _, q in ipairs({ p, d.p }) do
            local r = q.outline
            if r.glowDriver and r.glowDriver:IsShown() then
                r.glowAt, r.glowAge = 0.3, 1
                r.glowDriver:GetScript("OnUpdate")(r.glowDriver, 0)
            end
        end

        local function lit(q)
            local g = q.outline.glowDriver
            return g ~= nil and g:IsShown() and q.outline.glowStyle or "none"
        end
        if lit(p) ~= lit(d.p) then
            out[#out + 1] = { name = key .. " outline light", what = "style", live = lit(p), preview = lit(d.p) }
        end

        -- The Combo points tab shows its row always. With Daylight UI's own switched off the live plate has none,
        -- and nothing to be held to.

        if tab.points then
            local row, on = d.p.comboRow, 0
            for _, pip in ipairs(row and row:IsShown() and row.pips or {}) do
                if pip:IsShown() then on = on + 1 end
            end
            if on < 5 then out[#out + 1] = { name = "the points", what = "missing", live = "always here", preview = on .. " pips" } end
        end
        local row = stub.nameplates.Combo.row
        if not tab.points or row and row.plate == p and row:IsShown() then
        for _, x in ipairs(self:compare(live, sample, tab.points and L.POINTS or L.KNOWN, key .. " ")) do out[#out + 1] = x end
        end
        stub.RunTimers()
    end
    return out
end

return L
