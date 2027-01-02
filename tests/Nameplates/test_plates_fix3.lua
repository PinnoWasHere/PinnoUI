local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, the redesign fix pass (docs/tasks/p2-plates.yaml "Redesign fix pass"; Codex
-- round 3, temp/reviews/p2-plates-round3.md): a refusal stops drawing but never cleanup, no
-- refused region is called, a held alpha survives a failed write, Daylight UI's hurt-bar
-- writes to the outline are kept, one draw per layout, quiet hooks while off.

local TEX = { "well", "face", "tap", "veil", "hatch" }

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors(what) T.eq(table.concat(stub.errors, "\n"), "", what) end

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-4), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- Nothing of skin s shows on Daylight UI plate p and every piece it held is back.
local function clean(ns, p, what)
    local s = skin(ns, p)
    T.falsy(s.on, what .. ": not drawn")
    T.falsy(s.root:IsShown(), what .. ": the root hidden")
    T.falsy(s.rail:IsVisible() or s.body:IsVisible() or s.nameText:IsVisible(), what .. ": no rail, body or name")
    for _, key in ipairs(TEX) do T.falsy(s.tex[key]:IsShown(), what .. ": the " .. key .. " hidden") end
    T.eq(p.body.holder:GetAlpha(), 1, what .. ": Daylight UI's border")
    T.eq(p.name:GetAlpha(), 1, what .. ": Daylight UI's name")
    T.eq(p.level:GetAlpha(), 1, what .. ": Daylight UI's level")
end

-- A unit turns friendly: Daylight UI's own events.
local function befriend(unit)
    local u = stub.units[unit]
    u.hostile, u.friend, u.reaction = false, true, 5
    stub.FireEvent("UNIT_FACTION", unit)
    stub.RunTimers()
end

local function provoke(unit)
    local u = stub.units[unit]
    u.hostile, u.friend, u.reaction = true, false, 2
    stub.FireEvent("UNIT_FACTION", unit)
    stub.RunTimers()
end

-- UnitIsTapDenied answers secret true for unit while fn runs.
local function tapSecret(unit, fn)
    local was = rawget(_G, "UnitIsTapDenied")
    _G.UnitIsTapDenied = function(u, ...)
        if u == unit then return stub.Secret(true) end
        if was then return was(u, ...) end
        return false
    end
    local ok, err = pcall(fn)
    _G.UnitIsTapDenied = was
    if not ok then error(err, 0) end
end

-- == B1: cleanup outlives a refusal ==

T.test("fix3 B1: access back before a same-frame faction flip; the friendly plate is clean", function()
    local _, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.hostilePlayer("Quickblade", "ROGUE"))
    local s = skin(ns, p)
    T.truthy(s.on)
    local refused = { p, p.body.holder, s.tex.well }
    W.forbid(unpack(refused))
    ns.Plates.Repaint()
    W.allow(unpack(refused))
    befriend("nameplate1")
    T.truthy(p.friendly, "Daylight UI sees a friend")
    T.eq(stub.nameplates.Manager.byUnit.nameplate1, p, "no removal: the same frame")
    clean(ns, p, "after the flip")
    T.eq(p.outline:GetAlpha(), 1, "after the flip: the outline")
    W.switch(ns, false)
    clean(ns, p, "after disable")
    p.name:SetAlpha(0.8)
    near(p.name:GetAlpha(), 0.8, "a later native alpha stands")
    noErrors()
end)

T.test("fix3 B1: a refused skin is undone once usable even while still hostile, and stays native", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Holdout"))
    local s = skin(ns, p)
    W.forbid(p)
    ns.Plates.Repaint()
    T.truthy(s.refused, "refused")
    W.allow(p)
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    clean(ns, p, "at the next recheck")
    ns.Plates.Repaint()
    T.falsy(s.on, "the lifecycle stays native")
    W.hide("nameplate1")
    local q = W.show("nameplate1", W.mob("Next"))
    T.eq(q, p)
    T.truthy(s.on, "the next lifecycle draws")
    noErrors()
end)

-- Each bar texture refused through the next unit's install, then answering again.
for _, key in ipairs(TEX) do
    for _, token in ipairs({ "nameplate2", "nameplate1" }) do
        T.test("fix3 B1: a refused " .. key .. " through friendly install onto " .. token .. " is hidden once it answers", function()
            local DUI, ns = W.load({ friendly = true })
            -- The veil stands in for a fill that is not held: shown with the face off.
            if key == "veil" then ns.mod.db.plates.faceAlpha = 0 end
            if key == "hatch" then T.truthy(ns.Plates.Opt("hatch") ~= false, "the hatch is on") end
            local p
            tapSecret("nameplate1", function()
                p = W.show("nameplate1", W.mob("Tapped Mob"))
            end)
            local s = skin(ns, p)
            local t = s.tex[key]
            T.truthy(t:IsShown(), key .. " shows on the enemy")
            W.forbid(t)
            W.hide("nameplate1")
            W.switch(ns, false)
            stub.units.nameplate1 = nil
            local q = W.show(token, W.friendPlayer("Navani"))
            T.eq(q, p, "Daylight UI reused the frame")
            noErrors("no call on the refused " .. key)
            W.allow(t)
            stub.FireEvent("UNIT_TARGETABLE_CHANGED", token)
            stub.RunTimers()
            T.falsy(t:IsShown(), key .. ": hidden at the recheck")
            T.falsy(s.dirty, key .. ": nothing owed")
            clean(ns, q, key .. " friendly")
            DUI:Set("Nameplates", "width", 180)
            stub.RunTimers()
            W.switch(ns, true)
            W.switch(ns, false)
            T.falsy(t:IsShown(), key .. ": still hidden after a layout and a switch cycle")
            noErrors()
        end)
    end
end

T.test("fix3 B1: a refused texture is hidden by Daylight UI's layout with the plates off", function()
    local DUI, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.mob("Laid"))
    local s = skin(ns, p)
    W.forbid(s.tex.face)
    W.hide("nameplate1")
    W.switch(ns, false)
    stub.units.nameplate1 = nil
    W.show("nameplate2", W.friendPlayer("Navani"))
    W.allow(s.tex.face)
    DUI:Set("Nameplates", "width", 180)
    stub.RunTimers()
    T.falsy(s.tex.face:IsShown(), "hidden at the layout")
    noErrors()
end)

-- == B2: no refused region is called ==

for _, key in ipairs({ "rail", "nameText", "levelText", "crest" }) do
    T.test("fix3 B2: a refused " .. key .. " under the root is never called", function()
        local _, ns = W.load({ friendly = true })
        local p = W.show("nameplate1", W.mob("Ranked", { classification = "elite" }))
        local s = skin(ns, p)
        T.truthy(s[key]:IsShown(), key .. " drawn")
        W.forbid(s[key])
        W.hide("nameplate1")
        noErrors("removal")
        T.falsy(s.root:IsShown(), "the root hidden")
        T.falsy(s[key]:IsVisible(), key .. " not visible")
        T.eq(p.name:GetAlpha(), 1)
        stub.units.nameplate1 = nil
        local q = W.show("nameplate2", W.friendPlayer("Navani"))
        T.eq(q, p)
        clean(ns, q, "friendly reuse")
        W.hide("nameplate2")
        stub.units.nameplate2 = nil
        local r = W.show("nameplate3", W.mob("Another", { classification = "elite" }))
        T.eq(r, p)
        noErrors("hostile reuse with " .. key .. " still refused")
        T.falsy(s.on, "not drawn over a refused " .. key)
        T.eq(r.name:GetAlpha(), 1)
        W.allow(s[key])
        W.hide("nameplate3")
        local again = W.show("nameplate3", W.mob("Another", { classification = "elite" }))
        T.truthy(skin(ns, again).on, "drawn once it answers, in a new lifecycle")
        noErrors()
    end)
end

T.test("fix3 B2: a refused face is not drawn on UNIT_FLAGS; the skin is undone and finished later", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Flagged"))
    local s = skin(ns, p)
    W.forbid(s.tex.face)
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    noErrors("no call on the face")
    T.truthy(s.refused, "refused")
    T.falsy(s.on, "undone")
    T.truthy(s.dirty, "the face is owed")
    T.eq(p.name:GetAlpha(), 1)
    T.eq(p.body.holder:GetAlpha(), 1)
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    noErrors("still no call")
    W.allow(s.tex.face)
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    T.falsy(s.tex.face:IsShown(), "the face hidden once it answers")
    T.falsy(s.dirty)
    T.falsy(s.on, "the lifecycle stays native")
    noErrors()
end)

T.test("fix3 B2: a refused outline keeps its saved alpha through the outline switch", function()
    local _, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.mob("Ringed"))
    local s = skin(ns, p)
    T.eq(s.held[p.outline], 1, "the outline's alpha is saved")
    T.eq(p.outline:GetAlpha(), 0, "held at 0")
    W.forbid(p.outline)
    ns.mod.db.plates.targetOutline = true
    ns.Plates.Repaint()
    noErrors("no call on the outline")
    T.falsy(s.writing, "the write guard is reset")
    T.eq(s.held[p.outline], 1, "the saved alpha is kept")
    W.allow(p.outline)
    W.switch(ns, false)
    W.target("nameplate1")
    T.eq(p.outline:GetAlpha(), 1, "after disable: the outline's alpha back")
    T.truthy(p.outline:IsShown(), "after disable: the outline shown")
    W.target(nil)
    W.hide("nameplate1")
    stub.units.nameplate1 = nil
    local q = W.show("nameplate2", W.friendPlayer("Navani"))
    T.eq(q, p)
    W.target("nameplate2")
    T.eq(q.outline:GetAlpha(), 1, "the friendly target's outline")
    noErrors()
end)

T.test("fix3 B2: a failed alpha write keeps its record and resets the guard", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Slippery"))
    local s = skin(ns, p)
    local set = p.body.holder.SetAlpha
    p.body.holder.SetAlpha = function() error("refused write") end
    W.switch(ns, false)
    T.falsy(s.writing, "the write guard is reset")
    T.eq(s.held[p.body.holder], 1, "the record is kept")
    T.truthy(s.dirty, "owed")
    p.body.holder.SetAlpha = set
    stub.errors = {}
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    T.eq(p.body.holder:GetAlpha(), 1, "written back at the next recheck")
    T.falsy(s.dirty)
    noErrors()
end)

-- == B3: Daylight UI's hurt bar writes the outline ==

-- Daylight UI's friendly hurt bar with the client's curves (the stub has none): the outline's
-- alpha is UnitHealthPercent's answer through the full-health curve, the unit's pct here.
local function curves()
    _G.C_CurveUtil = { CreateCurve = function()
        return { SetType = function() end, AddPoint = function() end }
    end }
end

local function hurtWorld(pct, plain)
    stub.plainSecrets = plain or nil
    local DUI, ns = W.load({ friendly = true, before = curves })
    DUI:Set("Nameplates", "friendly.barWhen", "hurt")
    DUI:Set("Nameplates", "targetStyle", "outline")
    stub.RunTimers()
    local u = W.friendPlayer("Turncoat", "ROGUE")
    u.pct = pct
    local p = W.show("nameplate1", u)
    W.target("nameplate1")
    return DUI, ns, p
end

-- The plain case turns the client's secret returns off (stub.plainSecrets), since
-- UnitHealthPercent answers secret on every call otherwise; each case checks the outline's
-- first alpha is plain or secret as named.
for _, case in ipairs({ { "plain 0", 0 }, { "secret 0", "secret" } }) do
    T.test("fix3 B3: a friendly hurt-bar target turning hostile keeps the outline hidden (" .. case[1] .. ")", function()
        local plain = case[2] ~= "secret"
        local pct = plain and case[2] or stub.Secret(0)
        local _, ns, p = hurtWorld(pct, plain)
        T.truthy(p.hurtHeld, "Daylight UI's hurt bar holds the outline")
        T.eq(issecretvalue(p.outline:GetAlpha()), not plain, "the outline's first alpha is " .. case[1])
        T.isnil(skin(ns, p) and skin(ns, p).on or nil, "a friend is not skinned")
        provoke("nameplate1")
        local s = skin(ns, p)
        T.truthy(s and s.on, "skinned once hostile")
        T.falsy(p.hurtHeld, "Daylight UI let its hold go")
        T.eq(stub.Plain(p.outline:GetAlpha()), 0, "the outline hidden")
        W.target(nil)
        W.target("nameplate1")
        T.eq(stub.Plain(p.outline:GetAlpha()), 0, "hidden after retargeting")
        ns.Plates.Repaint()
        T.eq(stub.Plain(p.outline:GetAlpha()), 0, "hidden after a repaint")
        W.switch(ns, false)
        T.eq(stub.Plain(p.outline:GetAlpha()), 1, "Daylight UI's own value back on disable")
        W.switch(ns, true)
        T.eq(stub.Plain(p.outline:GetAlpha()), 0, "hidden again")
        W.hide("nameplate1")
        stub.units.nameplate1 = nil
        local u = W.friendPlayer("Navani")
        u.pct = pct
        local q = W.show("nameplate2", u)
        T.eq(q, p)
        W.target("nameplate2")
        T.eq(stub.Plain(q.outline:GetAlpha()), 0, "the friendly reuse: Daylight UI's hurt-bar alpha")
        T.truthy(q.hurtHeld)
        _G.C_CurveUtil = nil
        stub.plainSecrets = nil
        noErrors()
    end)
end

T.test("fix3 B3: turning friendly again gives the hurt bar its own (secret) alpha", function()
    local _, ns, p = hurtWorld(stub.Secret(0))
    provoke("nameplate1")
    T.truthy(skin(ns, p).on)
    befriend("nameplate1")
    T.falsy(skin(ns, p).on, "released")
    local a = p.outline:GetAlpha()
    T.truthy(issecretvalue(a), "the outline keeps Daylight UI's secret curve answer")
    T.eq(stub.Plain(a), 0)
    _G.C_CurveUtil = nil
    noErrors()
end)

T.test("fix3 B3: a held secret alpha is given back as it was", function()
    local _, ns = W.load({ on = false })
    local p = W.show("nameplate1", W.mob("Veiled"))
    p.body.holder:SetAlpha(stub.Secret(0.4))
    W.switch(ns, true)
    local s = skin(ns, p)
    T.truthy(s.on)
    T.eq(stub.Plain(p.body.holder:GetAlpha()), 0, "held at 0")
    W.switch(ns, false)
    local a = p.body.holder:GetAlpha()
    T.truthy(issecretvalue(a), "the secret given back")
    T.eq(stub.Plain(a), 0.4)
    T.isnil(s.held[p.body.holder])
    noErrors()
end)

-- == A1: one draw per layout ==

T.test("fix3 A1: with other-plate sizing a target change draws each plate once", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "others.width", 0.5)
    DUI:Set("Nameplates", "others.height", 0.5)
    DUI:Set("Nameplates", "others.scale", 0.8)
    stub.RunTimers()
    for i = 1, 24 do W.show("nameplate" .. i, W.mob("Mob " .. i)) end
    local paintNow, drawn, total = ns.Render.PlatePaint, {}, 0
    ns.Render.PlatePaint = function(t, o)
        drawn[t] = (drawn[t] or 0) + 1
        total = total + 1
        return paintNow(t, o)
    end
    local function count()
        local n, most = 0, 0
        for _, c in pairs(drawn) do
            n = n + 1
            most = math.max(most, c)
        end
        return n, most
    end
    W.target("nameplate1")
    local n, most = count()
    print(string.format("    others 50%%: acquire %d plates, %d draws, most %d", n, total, most))
    T.eq(n, 24, "every plate resized and drawn")
    T.truthy(total <= 24 + 4, "about one draw per plate: " .. total)
    for t in pairs(drawn) do drawn[t] = nil end
    total = 0
    W.target(nil)
    n = count()
    print(string.format("    others 50%%: clear %d plates, %d draws", n, total))
    T.truthy(total <= 24 + 4, "about one draw per plate on clear: " .. total)
    ns.Render.PlatePaint = paintNow
    for i = 1, 24 do
        local s = skin(ns, stub.nameplates.Manager.byUnit["nameplate" .. i])
        local _, hpx = ns.Geometry.SizePx(s.pieces.hp)
        near(s.k, hpx / 16, "plate " .. i .. " drawn at its size")
    end
    noErrors()
end)

-- == A2: quiet while off ==

T.test("fix3 A2: with the plates off a clean skin costs no usability check", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Quiet"))
    W.switch(ns, false)
    local DP = ns.Daylight.Plates
    local usable, calls = DP.Usable, 0
    DP.Usable = function(...)
        calls = calls + 1
        return usable(...)
    end
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    stub.nameplates.Plate.Layout(p)
    DP.Usable = usable
    T.eq(calls, 0, "no usability check")
    T.falsy(skin(ns, p).on)
    noErrors()
end)

-- == Owner ruling: another painter's health fill or background, PenUltimate UI steps back ==

-- Every Daylight UI piece PenUltimate UI would hold, at the alpha it has now.
local function alphas(p)
    return table.concat({ p.body.holder:GetAlpha(), p.outline:GetAlpha(), p.name:GetAlpha(),
        p.level:GetAlpha(), p.dragon:GetAlpha() }, ",")
end

-- A painter claiming part, tinting the fill as its own look.
local function healthPainter(part)
    return W.otherPainter({ part }, function(_, parts)
        if parts.healthFill then parts.healthFill:SetVertexColor(0.1, 0.8, 0.2) end
    end)
end

for _, part in ipairs({ "healthFill", "healthBack" }) do
    T.test("health claim: a " .. part .. " painter registered after PenUltimate UI; PenUltimate UI steps back, then returns", function()
        local _, ns = W.load()
        local p = W.show("nameplate1", W.mob("Shared", { classification = "elite" }))
        local s = skin(ns, p)
        T.truthy(s.on and s.rail:IsShown())
        local h = healthPainter(part)
        stub.RunTimers()
        clean(ns, p, part .. " claimed")
        T.eq(p.dragon:GetAlpha(), 1)
        T.eq(p.outline:GetAlpha(), 1)
        p.body.holder:SetAlpha(0.6)
        W.target("nameplate1")
        ns.Plates.Repaint()
        stub.FireEvent("UNIT_FLAGS", "nameplate1")
        stub.RunTimers()
        T.falsy(s.on, "a target change, a repaint and a recheck draw nothing")
        near(p.body.holder:GetAlpha(), 0.6, "no alpha written over the claimant's plate")
        W.target(nil)
        local q = W.show("nameplate2", W.mob("Newcomer"))
        T.falsy(skin(ns, q) and skin(ns, q).on, "a new plate is not drawn either")
        rawget(_G, "DaylightUI").API.Off(h)
        stub.RunTimers()
        T.truthy(s.on, "the claimant gone: the skin is back")
        T.truthy(s.rail:IsShown())
        noErrors()
    end)

    T.test("health claim: a " .. part .. " painter registered before PenUltimate UI; nothing is drawn or written", function()
        local _, ns = W.load({ on = false })
        local h = healthPainter(part)
        stub.RunTimers()
        local p = W.show("nameplate1", W.mob("First Come"))
        p.body.holder:SetAlpha(0.6)
        local before = alphas(p)
        W.switch(ns, true)
        local s = skin(ns, p)
        T.falsy(s and s.on, "not drawn")
        T.eq(alphas(p), before, "no Daylight UI alpha touched")
        W.target("nameplate1")
        W.target(nil)
        W.switch(ns, false)
        T.eq(alphas(p), before, "nothing written on disable")
        W.switch(ns, true)
        rawget(_G, "DaylightUI").API.Off(h)
        stub.RunTimers()
        T.truthy(skin(ns, p).on, "drawn once the claimant is gone")
        noErrors()
    end)
end

T.test("health claim: an unreadable owner list draws nothing", function()
    local _, ns = W.load()
    local DP = ns.Daylight.Plates
    local was = DP.HealthClaimed
    DP.HealthClaimed = function() return nil end
    local p = W.show("nameplate1", W.mob("Blind"))
    T.falsy(skin(ns, p) and skin(ns, p).on, "fail closed")
    T.eq(p.body.holder:GetAlpha(), 1)
    DP.HealthClaimed = was
    noErrors()
end)
