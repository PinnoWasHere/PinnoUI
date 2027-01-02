local stub = require("stub")

-- Healer Mana (PenUltimateUI/UnitFrames/HealerMana.lua): PenUltimate UI's own rows standing in for Daylight
-- UI's healer mana list while its switch is on (owner approval 2026-12-29). These
-- tests flip ns.mod.db.healerMana.enabled and call Apply() directly, as target_world's
-- own load() does for the target.

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- A curve answers from its points by plain linear interpolation: HealerMana.lua's own
-- scale-to-100 and low-mana-alpha curves, never Daylight UI's.
local function curve()
    local c = { points = {}, SetType = function() end }
    function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
    function c:At(x)
        local p = self.points
        if x <= p[1][1] then return p[1][2] end
        for i = 2, #p do
            if x <= p[i][1] then return p[i - 1][2] + (p[i][2] - p[i - 1][2]) * (x - p[i - 1][1]) / (p[i][1] - p[i - 1][1]) end
        end
        return p[#p][2]
    end
    return c
end

-- UnitPowerPercent and C_CurveUtil are the two calls the pinned stub does not model. Mana is
-- secret in a fight, as the client's own answer would be. The stub's Enum has no PowerType at
-- all: giving C_CurveUtil a real CreateCurve wakes Combat Text's own low-mana warning (Feed.lua),
-- which reads Enum.PowerType.Mana unguarded, so a minimal PowerType goes in beside it.
local function world()
    local was = { C_CurveUtil = _G.C_CurveUtil, UnitPowerPercent = _G.UnitPowerPercent, PowerType = _G.Enum and _G.Enum.PowerType }
    _G.C_CurveUtil = { CreateCurve = function() return curve() end }
    _G.Enum = _G.Enum or {}
    _G.Enum.PowerType = _G.Enum.PowerType or { Mana = 0 }
    local function hide(v) if InCombatLockdown() then return stub.Secret(v) end return v end
    _G.UnitPowerPercent = function(u, _, _, c)
        local x = stub.units[u]
        local v = (x and x.maxMana and x.maxMana > 0) and (x.mana / x.maxMana) or 0
        if type(c) ~= "table" then return hide(v) end
        return hide(c:At(v))
    end
    stub.onReset = stub.onReset or {}
    stub.onReset[#stub.onReset + 1] = function()
        _G.C_CurveUtil, _G.UnitPowerPercent = was.C_CurveUtil, was.UnitPowerPercent
        if _G.Enum then _G.Enum.PowerType = was.PowerType end
    end
end

local function member(name, class, role, manaPct)
    return { name = name, class = class, role = role, mana = manaPct * 1000, maxMana = 1000,
        powerType = 0, powerToken = "MANA", health = 10, maxHealth = 10, isPlayer = true, reaction = 5 }
end

-- PenUltimate UI logged in with a healer mana switch on and a 3-healer, 1-tank party (a 40-slot raid
-- when raid is true): Kaladin tanks, Lift, Rock and Peet heal at 82%, 41% and 12% mana.
local function load(raid)
    local DUI, ns = stub.LoadPlugin({ module = true, game = "retail", before = function()
        stub.SetScreen(5120, 1440, 0.64)
        stub.SetUnits({ player = member("Pinno", "MAGE", "DAMAGER", 0.5) })
        world()
        local pre = raid and "raid" or "party"
        stub.units[pre .. 1] = member("Kaladin", "WARRIOR", "TANK", 0)
        stub.units[pre .. 2] = member("Lift", "PRIEST", "HEALER", 0.82)
        stub.units[pre .. 3] = member("Rock", "DRUID", "HEALER", 0.41)
        stub.units[pre .. 4] = member("Peet", "SHAMAN", "HEALER", 0.12)
        stub.SetGroup(true, raid == true, raid and 40 or 5)
    end })
    ns.mod.db.healerMana.enabled = true
    ns.HealerMana.Apply()
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    return DUI, ns
end

local function names(ns)
    local out = {}
    for _, r in ipairs(ns.HealerMana.Rows()) do
        if r.bar:IsShown() then out[#out + 1] = stub.Text(r.name) end
    end
    return table.concat(out, " ")
end
local function alpha(o) return stub.Plain(o:GetAlpha()) end

local function near3(a, b)
    for i = 1, 3 do if math.abs(stub.Plain(a[i]) - b[i]) > 1e-6 then return false end end
    return true
end
local function ink(fs) return { fs:GetTextColor() } end

-- Both texts' own color (over the fill) and every split copy (past the fill, on the dark
-- track) read in Style.Letters' ink: black or white, whichever the ground under them needs.
local function legible(ns, fs, fillColor)
    local Style, Render = ns.Style, ns.Render
    T.truthy(near3(ink(fs), Style.Letters(fillColor)), "over the fill")
    local copies = Render.TextSplitState(fs).copies or {}
    local any = false
    for _, c in pairs(copies) do
        any = true
        T.truthy(near3(ink(c), Style.Letters(Style.PANEL.track)), "past the fill, on the track")
        T.eq(stub.Text(c), stub.Text(fs), "the copy past the fill has the words")
        T.eq(c:GetFontObject(), fs:GetFontObject(), "and the font")
    end
    T.truthy(any, "the text actually splits")
end

T.test("healer mana: on for a new player on retail, off gives Daylight UI's list back", function()
    local _, ns = stub.LoadPlugin({ module = true, game = "retail" })
    stub.RunTimers()
    T.truthy(ns.IsOn("healerMana.enabled"))
    T.truthy(ns.HealerMana.StoodIn())
    ns.mod.db.healerMana.enabled = false
    ns.HealerMana.Apply()
    T.falsy(ns.HealerMana.StoodIn())
    noErrors()
end)

T.test("healer mana: off on Forever, where Daylight UI has its list off", function()
    local _, ns = stub.LoadPlugin({ module = true, game = "forever" })
    T.falsy(ns.IsOn("healerMana.enabled"))
    T.isnil(_G.PenUltimateUIHealerMana, "nothing is made while off")
end)

T.test("healer mana: a profile from before gets it with its group frames, once", function()
    local _, ns = stub.LoadPlugin({ module = true, game = "retail" })
    local function brought(s)
        ns.Former.Keep(s)
        ns.Former.Bring(s)
        return s.healerMana and s.healerMana.enabled
    end
    T.isnil(brought({ party = { enabled = true } }), "party on: the default, on")
    T.isnil(brought({ raid = { enabled = true } }), "raid on: the same")
    T.eq(brought({ player = { enabled = true } }), false, "neither on: off")
    T.eq(brought({ start = 0, party = { enabled = false }, raid = { enabled = false } }), false, "one marked before")
    T.isnil(brought({ start = 1 }), "a new player's")
    local later = { start = 1 }
    brought(later)
    later.party, later.raid = { enabled = false }, { enabled = false }
    T.isnil(brought(later), "group frames turned off after it: the list stays")
end)

T.test("healer mana: one row per healer, in the group's order, never sorted by mana", function()
    local _, ns = load()
    T.eq(names(ns), "Lift Rock Peet")
    local r = ns.HealerMana.Rows()
    T.eq(stub.Text(r[1].value), "82%")
    T.eq(alpha(r[1].low), 0)
    T.truthy(alpha(r[3].low) > 0, "Peet's 12% is under the low mark")
    T.eq(alpha(r[1].bar.leanEnd.clip), 1, "Lift's end is the class color's")
    T.eq(alpha(r[3].bar.leanEnd.clip), 0, "Peet's class color end is away, so its dots do not mix with the red ones")
    noErrors()
end)

T.test("healer mana: secret mana in a fight still moves the bar, the percent and the overlay", function()
    local _, ns = load()
    stub.EnterCombat()
    stub.units.party2.mana = 200
    stub.FireEvent("UNIT_POWER_UPDATE", "party2", "MANA")
    local r = ns.HealerMana.Rows()[1]
    T.eq(stub.Text(r.value), "20%")
    T.eq(stub.Plain(r.bar:GetValue()), 200)
    T.truthy(alpha(r.low) > 0, "20% dropped under the low mark")
    T.eq(alpha(r.bar.leanEnd.clip), 0, "and the class color's end left")
    noErrors()
end)

T.test("healer mana: a healer who drops role, dies or goes offline leaves the list, and comes back", function()
    local _, ns = load()
    local r = ns.HealerMana.Rows()[1]
    stub.units.party2.dead = true
    stub.FireEvent("UNIT_FLAGS", "party2")
    T.eq(stub.Text(r.value), DEAD or "Dead")
    stub.units.party2.dead = nil
    stub.FireEvent("UNIT_FLAGS", "party2")
    T.eq(stub.Text(r.value), "82%")
    stub.units.party2.role = "DAMAGER"
    stub.FireEvent("PLAYER_ROLES_ASSIGNED")
    stub.RunTimers()
    T.eq(names(ns), "Rock Peet")
    noErrors()
end)

T.test("healer mana: a role the client keeps secret counts nobody a healer", function()
    local _, ns = load()
    local was = UnitGroupRolesAssigned
    _G.UnitGroupRolesAssigned = function(u) return stub.Secret(was(u)) end
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    _G.UnitGroupRolesAssigned = was
    T.eq(names(ns), "")
    noErrors()
end)

T.test("healer mana: a raid past 4 healers stops at HM.MAX, still in the group's order", function()
    local _, ns = load(true)
    for i = 5, 40 do stub.units["raid" .. i] = member("Bridge" .. i, "PALADIN", i % 5 == 0 and "HEALER" or "DAMAGER", 0.5) end
    stub.SetGroup(true, true, 40)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    T.eq(#ns.HealerMana.Healers({ showIn = "both", onlyCombat = false }), ns.HealerMana.MAX)
    noErrors()
end)

T.test("healer mana: the name and percent read on both the class-color fill and the dark track", function()
    local _, ns = load()
    local Style = ns.Style
    for i, class in ipairs({ "PRIEST", "DRUID", "SHAMAN" }) do
        local r = ns.HealerMana.Rows()[i]
        local fill = Style.ClassColor(class)
        legible(ns, r.name, fill)
        legible(ns, r.value, fill)
    end
    noErrors()
end)

T.test("healer mana: the samples read legibly too, at the class colors Daylight UI's own three use", function()
    local DUI, ns = load()
    stub.units.party1, stub.units.party2, stub.units.party3, stub.units.party4 = nil, nil, nil, nil
    stub.SetGroup(false, false, 0)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    DUI.SetTestMode(true)
    stub.RunTimers()
    local Style = ns.Style
    for i, s in ipairs(ns.HealerMana.SAMPLES) do
        -- Peet's 12% sample is under the low mark: its ground is the red overlay, not its own
        -- class color, and the next test checks that one on its own.
        if s.mana > 0.3 then
            local r = ns.HealerMana.Rows()[i]
            local fill = Style.ClassColor(s.class)
            legible(ns, r.name, fill)
            legible(ns, r.value, fill)
        end
    end
    DUI.SetTestMode(false)
    noErrors()
end)

T.test("healer mana: a sample under the low mark reads black on the red overlay, not Style.Letters' own pick", function()
    local DUI, ns = load()
    stub.units.party1, stub.units.party2, stub.units.party3, stub.units.party4 = nil, nil, nil, nil
    stub.SetGroup(false, false, 0)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    DUI.SetTestMode(true)
    stub.RunTimers()
    local Style = ns.Style
    -- Peet's 12% sample sits under the default low mark (30%): its name and percent sit on the
    -- red low-mana overlay, which this rule forces black regardless of what Style.Letters would
    -- otherwise pick for the shaman class color underneath.
    local r = ns.HealerMana.Rows()[3]
    T.truthy(near3(ink(r.name), Style.COMIC.ink), "forced black over the low overlay")
    T.truthy(near3(ink(r.value), Style.COMIC.ink), "forced black over the low overlay")
    DUI.SetTestMode(false)
    noErrors()
end)

T.test("healer mana: /dui test shows its three sample rows until a real one comes", function()
    local DUI, ns = load()
    local Daylight = ns.Daylight
    stub.units.party1, stub.units.party2, stub.units.party3, stub.units.party4 = nil, nil, nil, nil
    stub.SetGroup(false, false, 0)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    T.eq(names(ns), "", "nobody heals now")
    DUI.SetTestMode(true)
    stub.RunTimers()
    T.truthy(Daylight.Previewing("healermana"))
    T.eq(stub.Text(ns.HealerMana.Rows()[1].name), "Lift")
    T.eq(stub.Text(ns.HealerMana.Rows()[3].value), "12%")
    DUI.SetTestMode(false)
    stub.RunTimers()
    T.eq(names(ns), "", "the samples leave with the test box")
    noErrors()
end)

T.test("healer mana: each fill ends in the leaning end, hung on the fill and off with Slanted bar ends", function()
    local _, ns = load()
    local Style = ns.Style
    for i, r in ipairs(ns.HealerMana.Rows()) do
        for _, bar in ipairs({ r.bar, r.low }) do
            local e = bar.leanEnd
            T.truthy(e and e.clip:IsShown() and e.wedge:IsShown(), "row " .. i .. " leans")
            local _, at, corner = e.box:GetPoint(1)
            T.eq(at, bar:GetStatusBarTexture(), "it moves with the fill")
            T.eq(corner, "TOPRIGHT")
        end
        T.truthy(near3({ r.bar.leanEnd.wedge:GetVertexColor() }, Style.ClassColor(({ "PRIEST", "DRUID", "SHAMAN" })[i])))
    end
    ns.Links.SetGlobal("panel.barEnd", false)
    ns.HealerMana.Update()
    for _, r in ipairs(ns.HealerMana.Rows()) do T.falsy(r.bar.leanEnd.clip:IsShown()) end
    noErrors()
end)
