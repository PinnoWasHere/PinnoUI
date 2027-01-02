local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, fix pass 1 (docs/tasks/p2-plates.yaml "Fix pass 1 design"; Codex round 1
-- findings B1 to B7, C1, A2; A1 is test_plates_budget): positive eligibility, re-checks, secret tapped faces,
-- refusal-safe cleanup, the rail's fit and fallback, coexistence with other painters and held
-- alphas.

local function skin(ns, p) return ns.Plates.States()[p] end
local function on(ns, p) local s = skin(ns, p); return s ~= nil and s.on == true end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-4), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- A Daylight UI plate exactly as with the plates off: its snapshot now, then switched off.
local function nativeNow(ns, p, what)
    local now = W.snapshot(ns, p)
    W.switch(ns, false)
    T.eq(now, W.snapshot(ns, p), what)
    W.switch(ns, true)
end

-- Overrides a game function for one unit while fn runs.
local function answering(name, unit, value, fn)
    local was = _G[name]
    _G[name] = function(a, b, ...)
        if a == unit or b == unit then return value end
        return was(a, b, ...)
    end
    local ok, err = pcall(fn)
    _G[name] = was
    if not ok then error(err, 0) end
end

-- == B1: eligibility is positive ==

local function faceLo(ns, p) return ns.Plates.States()[p].tex.face.__gradient[2].r end

T.test("fix1 B1: an attackable neutral unit takes the enemy look in the neutral pair (owner, 2026-12-16)", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.neutral())
    T.truthy(on(ns, p), "a neutral boar is skinned")
    T.eq(p.name:GetAlpha(), 0)
    T.eq(p.body.holder:GetAlpha(), 0)
    local N = ns.Style.M028.reactions.NEUTRAL
    T.truthy(math.abs(faceLo(ns, p) - N[1][1]) < 1e-4, "the neutral pair's light end")
    noErrors()
end)

T.test("fix1 B1: an attackable friendly-reaction NPC stays native", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Watchman", { reaction = 5 }))
    T.falsy(on(ns, p), "reaction 5 is not skinned")
    nativeNow(ns, p, "as Daylight UI draws it")
    noErrors()
end)

T.test("fix1 B1: neutral to hostile and neutral to friendly on one plate", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.neutral("Greater Duskbat"))
    T.truthy(on(ns, p), "neutral: skinned")
    local s = ns.Plates.States()[p]
    stub.units.nameplate1.reaction = 2
    stub.FireEvent("UNIT_FACTION", "nameplate1")
    stub.RunTimers()
    T.truthy(on(ns, p), "hostile: still skinned")
    T.truthy(math.abs(faceLo(ns, p) - ns.Style.M028.reactions.HOSTILE[1][1]) < 1e-4, "now the hostile pair")
    stub.units.nameplate1.reaction = 4
    stub.FireEvent("UNIT_FACTION", "nameplate1")
    stub.RunTimers()
    T.truthy(on(ns, p), "neutral again")
    stub.units.nameplate1.reaction = 5
    stub.units.nameplate1.hostile = false
    stub.FireEvent("UNIT_FACTION", "nameplate1")
    stub.RunTimers()
    T.falsy(on(ns, p), "friendly: released")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's name back")
    T.eq(p.body.holder:GetAlpha(), 1, "Daylight UI's border back")
    T.falsy(s.tex.face:IsShown(), "no face")
    noErrors()
end)

T.test("fix1 B1: an enemy minion stays native in every Daylight UI minion mode", function()
    for _, mode in ipairs({ "badge", "bar", "off" }) do
        local DUI, ns = W.load()
        if mode == "bar" then DUI:Set("Nameplates", "minionStyle", "bar") end
        if mode == "off" then DUI:Set("Nameplates", "minions", false) end
        stub.RunTimers()
        local p = W.show("nameplate1", W.minion())
        T.falsy(on(ns, p), mode .. ": the minion is not skinned")
        nativeNow(ns, p, mode .. ": as Daylight UI draws it")
        noErrors()
    end
end)

T.test("fix1 B1: a secret reaction or a secret minion answer fails closed", function()
    local _, ns = W.load()
    local u = W.mob("Veiled")
    u.reaction = stub.Secret(2)
    T.falsy(on(ns, W.show("nameplate1", u)), "secret reaction")
    answering("UnitIsMinion", "nameplate2", stub.Secret(false), function()
        T.falsy(on(ns, W.show("nameplate2", W.mob("Maybe Pet"))), "secret minion answer")
    end)
    noErrors()
end)

T.test("fix1 B1: hostile to minion to friendly NPC and back on one reused plate", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("First"))
    T.truthy(on(ns, p))
    W.hide("nameplate1")
    stub.units.nameplate1 = nil
    local q = W.show("nameplate2", W.minion())
    T.eq(q, p, "Daylight UI reused the plate")
    T.falsy(on(ns, q), "released for the minion")
    nativeNow(ns, q, "the minion as Daylight UI draws it")
    W.hide("nameplate2")
    stub.units.nameplate2 = nil
    local r = W.show("nameplate3", W.mob("Watchman", { reaction = 5 }))
    T.eq(r, p)
    T.falsy(on(ns, r))
    nativeNow(ns, r, "the friendly-reaction unit as Daylight UI draws it")
    W.hide("nameplate3")
    stub.units.nameplate3 = nil
    local h = W.show("nameplate4", W.mob("Back Again"))
    T.eq(h, p)
    T.truthy(on(ns, h), "a hostile unit on the reused plate is skinned again")
    noErrors()
end)

-- == B2: one eligibility decision on every route ==

T.test("fix1 B2: plain to secret to plain attackability, with no recolor from Daylight UI", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.hostilePlayer("Quickblade", "ROGUE"))
    local s = skin(ns, p)
    T.truthy(s.on)
    answering("UnitCanAttack", "nameplate1", stub.Secret(true), function()
        stub.FireEvent("UNIT_TARGETABLE_CHANGED", "nameplate1")
        T.falsy(s.on, "released when the answer turns secret")
        T.eq(p.name:GetAlpha(), 1, "Daylight UI's name back")
        W.target("nameplate1")
        T.falsy(s.on, "a target change does not draw it")
        ns.Plates.Repaint()
        T.falsy(s.on, "a settings repaint does not draw it")
        T.falsy(s.rail:IsVisible())
    end)
    W.target(nil)
    stub.FireEvent("UNIT_TARGETABLE_CHANGED", "nameplate1")
    T.truthy(s.on, "drawn again when the answer turns plain")
    T.eq(p.name:GetAlpha(), 0, "the rail holds the name again")
    noErrors()
end)

T.test("fix1 B2: a plate first seen with a secret answer is drawn once it turns plain", function()
    local _, ns = W.load()
    local p
    answering("UnitCanAttack", "nameplate1", stub.Secret(true), function()
        p = W.show("nameplate1", W.mob("Late"))
        T.falsy(on(ns, p))
    end)
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    T.truthy(on(ns, p), "recovered on UNIT_FLAGS")
    noErrors()
end)

T.test("fix1 B2: the PlaceSpots hook and the text hooks do not draw an ineligible plate", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Spotty"))
    local s = skin(ns, p)
    answering("UnitCanAttack", "nameplate1", stub.Secret(true), function()
        stub.FireEvent("UNIT_TARGETABLE_CHANGED", "nameplate1")
        T.falsy(s.on)
        stub.nameplates.Plate.PlaceSpots(p)
        p.name:SetText("Renamed")
        T.falsy(s.rail:IsVisible(), "no rail after PlaceSpots or a name write")
        T.eq(p.name:GetAlpha(), 1)
    end)
    noErrors()
end)

-- == B3: a secret tapped answer ==

T.test("fix1 B3: a secret tapped answer keeps the threat distinction in both outcomes", function()
    local DUI, ns = W.load()
    ns.mod.db.plates.threatLook = "all"
    DUI:Set("Nameplates", "threatBorder", true)
    local p = W.show("nameplate1", W.mob("Contested"))
    local s = skin(ns, p)
    local red = { 0.92, 0.2, 0.18 }
    for _, tapped in ipairs({ false, true }) do
        answering("UnitIsTapDenied", "nameplate1", stub.Secret(tapped), function()
            p.threatNow, p.threatState = nil, nil
            ns.Plates.Repaint()
            local face, tap = s.tex.face, s.tex.tap
            T.truthy(tap, "a tapped face")
            T.truthy(face.__alphaFromBoolean and tap.__alphaFromBoolean, "both alphas come from the secret flag")
            T.eq(stub.Plain(face:GetAlpha()), tapped and 0 or 1,
                tostring(tapped) .. ": the client shows the right face")
            local calm = { face.__gradient[2].r, tap.__gradient[2].r }
            p.threatNow, p.threatState = red, "aggro"
            ns.Plates.Repaint()
            near(face.__gradient[2].r, red[1], tostring(tapped) .. ": threat on the ordinary face")
            near(tap.__gradient[2].r, red[1], tostring(tapped) .. ": threat on the tapped face")
            T.truthy(calm[1] ~= red[1] and calm[2] ~= red[1], tostring(tapped) .. ": no threat, no threat color")
            p.threatNow, p.threatState = nil, nil
            ns.Plates.Repaint()
            near(face.__gradient[2].r, calm[1], tostring(tapped) .. ": threat leaving")
        end)
    end
    ns.Plates.Repaint()
    T.falsy(s.tex.tap:IsShown(), "a plain answer hides the tapped face")
    T.eq(s.tex.face:GetAlpha(), 1)
    noErrors()
end)

T.test("fix1 B3: the renderer's plate paint is in the secret scans", function()
    local scan = require("secret_scan")
    local found = false
    for _, e in ipairs(scan.SCANS) do
        if e[1] == "plates" and e[2] == "Look/Render.lua" and e[3]:find("Render.PlatePaint", 1, true) then found = true end
    end
    T.truthy(found, "Render.PlatePaint scanned")
    T.eq(table.concat(scan.run("plates"), "\n"), "")
end)

-- == B4: a forbidden plate ==

T.test("fix1 B4: one forbidden plate never stops the others' cleanup or the switch", function()
    local _, ns = W.load()
    local ps = {}
    for i = 1, 3 do ps[i] = W.show("nameplate" .. i, W.mob("Mob " .. i)) end
    for i = 1, 3 do T.truthy(on(ns, ps[i])) end
    local bad = ps[2]
    local refused = { bad, bad.body.holder, skin(ns, bad).tex.well }
    W.target("nameplate1")  -- the first target starts the hooks on retail, and Daylight UI then walks its bars, the stub's kept plate too
    W.forbid(unpack(refused))
    ns.Plates.Repaint()
    W.target("nameplate3")
    T.truthy(on(ns, ps[1]) and on(ns, ps[3]), "the usable plates stay drawn")
    W.hide("nameplate2")
    T.truthy(skin(ns, bad).refused, "the refused plate is left alone for its lifecycle")

    -- Off with no timers run: Daylight UI's own walk of its bars (BarFx) would trip on the
    -- forbidden plate the stub keeps, which the client's Manager drops instead.

    ns.mod.db.plates.enabled = false
    ns.Plates.Apply()
    T.falsy(ns.Plates.Painting(), "the paint ended")
    for _, i in ipairs({ 1, 3 }) do
        T.falsy(on(ns, ps[i]), i .. " released")
        T.eq(ps[i].name:GetAlpha(), 1, i .. ": Daylight UI's name back")
        T.eq(ps[i].body.holder:GetAlpha(), 1, i .. ": its border back")
    end
    T.eq(table.concat(stub.errors, "\n"), "", "no refused call")
    W.allow(unpack(refused))
    local q = W.show("nameplate4", W.mob("After"))
    T.isnil(skin(ns, q), "nothing draws after the switch is off")
    noErrors()
end)

T.test("fix1 B4: switching off with a forbidden skinned plate ends the paint", function()
    local _, ns = W.load()
    local a = W.show("nameplate1", W.mob("A"))
    local b = W.show("nameplate2", W.mob("B"))
    local refused = { a, a.body.holder, skin(ns, a).tex.well }
    W.forbid(unpack(refused))
    ns.mod.db.plates.enabled = false
    ns.Plates.Apply()
    T.falsy(ns.Plates.Painting())
    T.falsy(on(ns, b))
    T.eq(b.name:GetAlpha(), 1)
    T.eq(b.body.holder:GetAlpha(), 1)
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.falsy(on(ns, b), "an event after the switch draws nothing")
    T.eq(table.concat(stub.errors, "\n"), "")
    W.allow(unpack(refused))
    stub.RunTimers()
    noErrors()
end)

-- == B5: the combo row above the bar ==

local function comboWorld(position)
    local DUI, ns = W.load({ class = "ROGUE" })
    DUI:Set("Nameplates", "comboPosition", position)
    stub.RunTimers()
    return DUI, ns
end

T.test("fix1 B5: the rail stands on Daylight UI's combo row above the bar, also on a target swap", function()
    local _, ns = comboWorld("above")
    local p = W.show("nameplate1", W.mob("Dark Iron Sapper"))
    local q = W.show("nameplate2", W.mob("Other Sapper"))
    local s = skin(ns, p)
    T.eq(s.railBase, 0, "no row before targeting")
    W.target("nameplate1")
    local lift = stub.nameplates.Combo.Lift(p)
    T.truthy(lift > 0, "the row lifts the name")
    local _, _, T0 = ns.Plates.BarBox(s)
    T.truthy(s.rail:IsShown(), "the rail shows (" .. tostring(s.railWhy) .. ")")
    T.truthy(s.railBase >= T0 + lift - 1e-6, "the rail stands on the row: " .. s.railBase .. " vs " .. (T0 + lift))
    near((s.railTop - s.railBase) / s.u, math.floor(ns.Plates.Opt("railHeight", s.set) * s.k + 1e-6),
        "at its set height (D14)", 1e-6)
    W.target("nameplate2")
    T.eq(s.railBase, 0, "the old target's rail back on the bar")
    local t = skin(ns, q)
    T.truthy(not t.rail:IsShown() or t.railBase >= lift - 1e-6, "the new target's rail clear of the row")
    noErrors()
end)

T.test("fix1 B5: below the bar, the row leaves the rail on the bar", function()
    local _, ns = comboWorld("below")
    local p = W.show("nameplate1", W.mob("Sapper"))
    W.target("nameplate1")
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown())
    T.eq(s.railBase, 0)
    noErrors()
end)

T.test("fix1 B5: a secret name over the combo row keeps clear of it", function()
    local _, ns = comboWorld("above")
    local u = W.mob("Secret")
    u.name = stub.Secret("Secret")
    local p = W.show("nameplate1", u)
    W.target("nameplate1")
    local s = skin(ns, p)
    local lift = stub.nameplates.Combo.Lift(p)
    T.truthy(lift > 0)
    T.truthy(not s.rail:IsShown() or s.railBase >= lift - 1e-6, "clear of the row")
    T.truthy(s.rail:IsShown() or p.name:GetAlpha() == 1, "the name is shown either way")
    noErrors()
end)

T.test("fix1 B5: a combo lift that cannot be read keeps Daylight UI's name and level", function()
    local _, ns = comboWorld("above")
    local DP = ns.Daylight.Plates
    local Combo = stub.nameplates.Combo
    local lift = Combo.Lift
    Combo.Lift = nil
    T.isnil(DP.ComboLift({}), "the adapter cannot read it")
    Combo.Lift = lift
    local read = DP.ComboLift
    DP.ComboLift = function() return nil end
    local p = W.show("nameplate1", W.mob("Crowded"))
    W.target("nameplate1")
    local s = skin(ns, p)
    T.truthy(s.on, "the body still draws")
    T.falsy(s.rail:IsShown(), "no rail")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's name")
    T.eq(p.level:GetAlpha(), 1, "Daylight UI's level")
    DP.ComboLift = read
    noErrors()
end)

T.test("fix1 B5: a guild line above the bar: the rail stands on the bar, the line held unless shown", function()
    local _, ns = W.load()
    local u = W.hostilePlayer("Guilded", "WARRIOR")
    u.guild = "Night Watch"
    local p = W.show("nameplate1", u)
    local s = skin(ns, p)
    T.truthy(p.sub:IsShown(), "Daylight UI shows the guild line")
    T.truthy(s.rail:IsShown(), "the rail stands")
    T.eq(s.railBase, 0, "the rail stands on the bar (owner, 2026-12-17)")
    T.eq(p.sub:GetAlpha(), 0, "the guild line held by default (guild C)")
    ns.mod.db.plates.showGuild = true
    ns.Plates.Repaint()
    T.truthy(s.rail:IsShown(), "the rail stands with the guild line shown")
    local _, gs = p.sub:GetFont()
    T.truthy(s.railTop + 1 + gs <= s.nameTop + 1e-6, "the rail and the guild line under the aura rows")
    T.eq(p.sub:GetAlpha(), 1, "the guild line shown")
    noErrors()
end)

-- == B6: the name is always readable ==

-- The name the player sees: PenUltimate UI's in the rail at its set size, cut off where it is longer
-- than its room (owner, 2026-12-17), or Daylight UI's.
local function readable(s, p)
    if s.rail:IsShown() and s.nameText:IsShown() then
        return s.nameText:GetWidth() > 0 and p.name:GetAlpha() == 0
    end
    return p.name:GetAlpha() == 1 and p.name:IsShown()
end

T.test("fix1 B6: narrow, tall, large-font and target-sized plates never lose the name", function()
    local cases = {
        { width = 80, height = 32 }, { width = 60, height = 4 }, { width = 60, height = 36 },
        { width = 300, height = 36 }, { width = 80, height = 32, nameSize = 30, levelSize = 30 },
    }
    for _, c in ipairs(cases) do
        local DUI, ns = W.load()
        DUI:Set("Nameplates", "width", c.width)
        DUI:Set("Nameplates", "height", c.height)
        stub.RunTimers()
        if c.nameSize then ns.mod.db.plates.nameSize = c.nameSize end
        if c.levelSize then ns.mod.db.plates.levelSize = c.levelSize end
        local what = c.width .. "x" .. c.height .. (c.nameSize and " big fonts" or "")
        local units = {
            W.mob("Torol Sadeas", { classification = "elite" }),
            W.mob("Kel'Thuzad's Exceedingly Long-Winded Lieutenant Commander", { classification = "rareelite" }),
            W.mob("The Black Anvil", { level = -1 }),
        }
        for i, u in ipairs(units) do
            local p = W.show("nameplate" .. i, u)
            local s = skin(ns, p)
            T.truthy(s and readable(s, p), what .. " #" .. i .. ": the name is readable")
            if s and s.levelText:IsShown() then
                local _, size = s.levelText:GetFont()
                near(size / s.u, ns.Plates.Opt("levelSize", s.set) * s.k, what .. " #" .. i .. ": the level at its set size", 1e-3)
            elseif s and s.skull:IsShown() then
                T.eq(u.level, -1, what .. " #" .. i .. ": the skull, for a hidden level alone")
            elseif s then
                T.truthy(not p.level:IsShown() or p.level:GetAlpha() == 1, what .. " #" .. i .. ": Daylight UI's level")
            end
        end
        W.target("nameplate1")
        local p = stub.nameplates.Manager.byUnit.nameplate1
        T.truthy(readable(skin(ns, p), p), what .. ": the target's name is readable")
        noErrors()
    end
end)

-- == B7: other painters ==

local function claimant(level)
    return function(_, parts)
        if parts.level then parts.level:SetAlpha(level) end
    end
end

T.test("fix1 B7: a painter registered after PenUltimate UI claiming the level keeps native identity", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Shared", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown())
    local h = W.otherPainter({ "level" }, claimant(0.7))
    stub.RunTimers()
    T.truthy(s.on, "the body stays")
    T.falsy(s.rail:IsShown(), "no rail")
    T.falsy(s.levelText:IsShown(), "no second level")
    near(p.level:GetAlpha(), 0.7, "the other painter's level alpha")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's name")
    T.eq(p.dragon:GetAlpha(), 1, "Daylight UI's dragon")
    W.target("nameplate1")
    near(p.level:GetAlpha(), 0.7, "a target change leaves it")
    ns.Plates.Repaint()
    near(p.level:GetAlpha(), 0.7, "a repaint leaves it")
    rawget(_G, "DaylightUI").API.Off(h)
    stub.RunTimers()
    T.truthy(s.rail:IsShown(), "the claimant gone: the rail is back")
    T.eq(p.level:GetAlpha(), 0)
    W.switch(ns, false)
    near(p.level:GetAlpha(), 0.7, "disable puts back the alpha it had before PenUltimate UI held it")
    noErrors()
end)

T.test("fix1 B7: a painter registered before PenUltimate UI claiming the name", function()
    local _, ns = W.load({ on = false })
    local h = W.otherPainter({ "name" }, function(_, parts) if parts.name then parts.name:SetAlpha(0.5) end end)
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("First Come"))
    W.switch(ns, true)
    local s = skin(ns, p)
    T.truthy(s.on)
    T.falsy(s.rail:IsShown())
    near(p.name:GetAlpha(), 0.5, "the other painter's name alpha")
    T.eq(p.level:GetAlpha(), 1)
    W.switch(ns, false)
    near(p.name:GetAlpha(), 0.5, "PenUltimate UI off writes nothing over it")
    rawget(_G, "DaylightUI").API.Off(h)
    noErrors()
end)

T.test("fix1 B7: no owner list to read keeps the identity native", function()
    local DUI, ns = W.load()
    local DP = ns.Daylight.Plates
    local R = DUI.APIReport
    local owned = R.Owned
    R.Owned = nil
    T.isnil(DP.Claimed(), "the adapter cannot tell")
    R.Owned = owned
    local claimed = DP.Claimed
    DP.Claimed = function() return nil end
    local p = W.show("nameplate1", W.mob("Blind"))
    local s = skin(ns, p)
    T.truthy(s.on)
    T.falsy(s.rail:IsShown())
    T.eq(p.name:GetAlpha(), 1)
    DP.Claimed = claimed
    noErrors()
end)

-- == C1: class copies and the guild line ==

local function hiddenRogue(guild)
    local u = W.hostilePlayer("Shade", "ROGUE")
    u.classHidden, u.guild = true, guild
    return u
end

T.test("fix1 C1: class-gradient copies: name and guild copies held, the guild line at Daylight UI's 0", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "nameColor", "classGradient")
    stub.RunTimers()
    local p = W.show("nameplate1", hiddenRogue("Night Watch"))
    local s = skin(ns, p)
    local ct = p.classText
    T.truthy(ct, "Daylight UI made the copies")
    T.truthy(s.rail:IsShown())
    for token, fs in pairs(ct.name) do T.eq(fs:GetAlpha(), 0, token .. " name copy held") end
    for token, win in pairs(ct.wins) do T.eq(win:GetAlpha(), 1, token .. " window untouched") end
    for token, fs in pairs(ct.sub) do T.eq(fs:GetAlpha(), 0, token .. " guild copy held (guild C)") end
    T.eq(p.sub:GetAlpha(), 0, "Daylight UI's own guild line, as it set it")
    ns.mod.db.plates.rail = false
    ns.Plates.Repaint()
    for token, fs in pairs(ct.name) do T.eq(fs:GetAlpha(), 1, token .. " name copy back") end
    for token, fs in pairs(ct.sub) do T.eq(fs:GetAlpha(), 1, token .. " guild copy back") end
    T.eq(p.name:GetAlpha(), 0, "the name keeps the alpha Daylight UI gave it (0 under the copies)")
    noErrors()
end)

T.test("fix1 C1: enabling over a plate whose class copies already show, then dropping the rail", function()
    local DUI, ns = W.load({ on = false })
    DUI:Set("Nameplates", "nameColor", "classGradient")
    stub.RunTimers()
    local p = W.show("nameplate1", hiddenRogue(nil))
    T.eq(p.name:GetAlpha(), 0, "Daylight UI hides the name under its copies")
    local before = W.snapshot(ns, p)
    W.switch(ns, true)
    T.truthy(skin(ns, p).rail:IsShown())
    ns.mod.db.plates.rail = false
    ns.Plates.Repaint()
    T.eq(p.name:GetAlpha(), 0, "the name's own alpha back, not 1")
    ns.mod.db.plates.rail = true
    ns.Plates.Repaint()
    W.switch(ns, false)
    T.eq(W.snapshot(ns, p), before, "exactly as before")
    noErrors()
end)

T.test("fix1 C1: copies made while the rail is up are held too", function()
    local DUI, ns = W.load()
    local p = W.show("nameplate1", W.hostilePlayer("Plain", "MAGE"))
    T.truthy(skin(ns, p).rail:IsShown())
    T.isnil(p.classText, "no copies yet")
    DUI:Set("Nameplates", "nameColor", "classGradient")
    stub.units.nameplate1.classHidden = true
    stub.FireEvent("UNIT_NAME_UPDATE", "nameplate1")
    stub.RunTimers()
    local ct = p.classText
    T.truthy(ct, "copies made now")
    for token, fs in pairs(ct.name) do T.eq(fs:GetAlpha(), 0, token .. " held") end
    noErrors()
end)

-- == A2: required internals fail closed ==

T.test("fix1 A2: a missing PlaceSpots hook or name hook keeps the identity native", function()
    local _, ns = W.load()
    local DP = ns.Daylight.Plates
    local hook = DP.HookText
    DP.HookText = function() return false end
    local p = W.show("nameplate1", W.mob("Unhooked"))
    local s = skin(ns, p)
    T.truthy(s and s.on, "the body draws")
    T.falsy(s.rail:IsShown(), "no rail without the text hooks")
    T.eq(p.name:GetAlpha(), 1)
    DP.HookText = hook
    noErrors()
end)

T.test("fix1 A2: a plate missing its bar holder stays native", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Odd"))
    local parts = rawget(_G, "DaylightUI").API.Parts(p)
    local odd = { unit = "nameplate1", body = p.body, health = p.health }
    ns.Plates.Paint(odd, parts, "nameplate1")
    T.isnil(skin(ns, odd), "no skin without the holder")
    noErrors()
end)
