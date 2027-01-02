local stub = require("stub")
local S = require("surface_parity")

-- The Druid bars page's preview against Daylight UI's live druid bars as PenUltimate UI dresses them (D17), in caster, cat and bear
-- form, the live druid given the sample's values. The stack hangs on PenUltimate UI's Player, or on Daylight UI's (o.player false).

local L = S.class()

local POWER = { caster = { 0, "MANA" }, cat = { 3, "ENERGY" }, bear = { 1, "RAGE" } }

local function furor(rank)
    _G.C_ClassTalents = { GetActiveConfigID = function() return 7 end }
    _G.C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 1 } } end,
        GetTreeNodes = function() return { 101 } end,
        GetNodeInfo = function(_, id) return { entryIDs = { id }, activeRank = rank } end,
        GetEntryInfo = function(_, id) return { definitionID = id } end,
        GetDefinitionInfo = function() return { spellID = 17056 } end,
    }
end

-- The game's power calls on stub.units, whatever another world made of them, until the next one loads.
local function powers()
    local function of(u) return stub.units[u] or {} end
    local own = {
        CurveConstants = _G.CurveConstants or { ScaleTo100 = {} },
        UnitPowerType = function(u) return of(u).powerType or 0, of(u).powerToken or "MANA" end,
        UnitPower = function(u, id) return id == 0 and of(u).mana or of(u).power or 0 end,
        UnitPowerMax = function(u, id) return id == 0 and of(u).maxMana or of(u).maxPower or 0 end,
        UnitPowerPercent = function(u, id) return UnitPower(u, id) / UnitPowerMax(u, id) * 100 end,
    }
    local was = {}
    for k, v in pairs(own) do was[k], _G[k] = rawget(_G, k) or false, v end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function() for k, v in pairs(was) do _G[k] = v or nil end end)
end

-- o: player (PenUltimate UI's Player, on unless false), class, furor (2), over (Daylight UI's druid settings).
function L.load(o)
    o = o or {}
    local DUI, ns, UF = stub.LoadPlugin({ module = true, before = function()
        S.before()
        stub.SetScreen(2560, 1440, 0.64)
        stub.SetUnits({ player = { name = "Leafy", isPlayer = true, class = o.class or "DRUID", friend = true, health = 620, maxHealth = 1000, pct = 62,
            level = 60, powerType = 0, powerToken = "MANA", mana = 1240, maxMana = 2000, power = 0, maxPower = 100, guid = "Player-1-0000TEST" } })
        stub.knownSpells[5487], stub.knownSpells[768] = true, true
        furor(o.furor or 2)
        _G.C_Spell = _G.C_Spell or {}
        _G.C_Spell.GetSpellTexture = function(id) return "spell " .. id end
        powers()
    end })
    stub.RunTimers()

    -- The client sizes a row hung by both its top corners by them, which the fake game does not.

    for _, r in ipairs(UF.DruidBars.Rows()) do
        local own = r.GetWidth
        function r:GetWidth()
            if self:GetNumPoints() ~= 2 then return own(self) end
            local _, on = self:GetPoint(1)
            return on:GetWidth() * on:GetEffectiveScale() / self:GetEffectiveScale()
        end
    end
    DUI:Set("general", "motion", false)
    if o.bars ~= false then DUI:Set("UnitFrames", "druid.enabled", true) end
    for k, v in pairs(o.over or {}) do DUI:Set("UnitFrames", "druid." .. k, v) end
    if o.player ~= false then ns.Daylight.SetOwn("player.enabled", true) end
    ns.Daylight.SetOwn("druidBars.enabled", o.dress ~= false)
    for _ = 1, 3 do stub.RunTimers() end
    local w = S.new(L, { DUI = DUI, ns = ns, UF = UF, bars = UF.DruidBars, form = "caster" })
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    return w
end

-- The live druid in form, with the sample's values.
function L:shift(form)
    local P, u = self.ns.WorkspaceDruidPreview.SAMPLE, stub.units.player
    self.form = form
    u.powerType, u.powerToken = POWER[form][1], POWER[form][2]
    u.mana, u.maxMana = P.power.mana[1], P.power.mana[2]
    local own = form == "bear" and P.power.rage or P.power.energy
    u.power, u.maxPower = form ~= "caster" and own[1] or 0, own[2]
    stub.FireEvent("UPDATE_SHAPESHIFT_FORM")
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    local e = self.bars.state.energy
    e.base, e.accrued, e.since = P.energy, P.seconds, nil
    self.bars.Update(true)
    self:tick(1)                                    -- a row fades in
end

-- A stack's shown rows, as a side for the comparer.
local function side(rows, cells)
    local s = { frames = {}, names = {} }
    for _, r in ipairs(rows) do
        if r.on then
            s.frames[#s.frames + 1] = r
            s.names[r.power.key] = r
            s.names[r.power.key .. " art"] = cells[r]
        end
    end
    return s
end

function L:diff()
    local out, D = {}, self.ns.Druid
    self:tick(1)
    for _, f in ipairs(self.ns.WorkspaceDruidPreview.FORMS) do
        self:shift(f[1])
        local v = self.ns.WorkspaceDruidPreview.Views()[f[1]]
        local a, b = side(self.bars.Rows(), D.Cells()), side(v and v.frame:IsShown() and v.d.rows or {}, D.Samples())
        if #a.frames == 0 or #b.frames == 0 then
            if #a.frames ~= #b.frames then out[#out + 1] = { name = f[1], what = "rows", live = tostring(#a.frames), preview = tostring(#b.frames) } end
        else
            for _, d in ipairs(self:compare(a, b, {}, f[1] .. " ")) do out[#out + 1] = d end
        end
    end
    return out
end

return L
