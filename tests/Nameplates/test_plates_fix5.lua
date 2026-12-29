local stub = require("stub")
local W = require("plates_world")

-- Enemy nameplates, fix pass 5 (docs/tasks/p2-plates.yaml; Codex round 5,
-- temp/reviews/p2-plates-round5.md): the border's corner caps are never held on their own, and a
-- refused skin still drawn is finished by PluginsChanged while the plates run.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors(what) T.eq(table.concat(stub.errors, "\n"), "", what) end

local function lockCalls(fn)
    local before = stub.lockErrors
    fn()
    return stub.lockErrors - before
end

-- == B1: the corner caps ==

-- Rank shown, its corner-cap frame refused, Rank leaves, the plates switched off (unless
-- keepOn), and the same frame reused for Navani; the caps answer again. Returns the plate and
-- what a player sees of the caps.
local function capsCase(o)
    local DUI, ns = W.load({ friendly = true, on = o.on })
    local p = W.show("nameplate1", W.mob("Rank", { classification = "elite" }))
    local s = skin(ns, p)
    if o.on ~= false then T.truthy(s and s.on, "Rank is skinned") end
    local over = p.body.over
    local calls = lockCalls(function()
        W.forbid(over)
        W.hide("nameplate1")
        if o.on ~= false and not o.keepOn then W.switch(ns, false) end
        stub.units.nameplate1 = nil
        local q = W.show("nameplate2", W.friendPlayer("Navani"))
        T.eq(q, p, "Daylight UI reused the frame")
        T.truthy(q.friendly, "Daylight UI sees a friend")
    end)
    T.eq(calls, 0, "nothing refused was called")
    W.allow(over)
    return DUI, ns, p, s
end

T.test("fix5 B1: a skinned plate hides the corner caps through the border holder, never on their own", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Rank", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.on)
    T.eq(p.body.over:GetParent(), p.body.holder, "the caps hang under the border holder")
    T.eq(p.body.holder:GetAlpha(), 0, "the holder is held at 0, so the caps draw at 0")
    T.eq(p.body.over:GetAlpha(), 1, "the caps' own alpha is never written")
    T.isnil(s.held[p.body.over], "no hold on the caps")
    noErrors()
end)

for _, case in ipairs({ { "plates off", {} }, { "plates still on", { keepOn = true } } }) do
    T.test("fix5 B1: Navani's corner caps match Daylight UI alone before any recovery route, " .. case[1], function()
        local _, _, base = capsCase({ on = false })
        local want = base.body.over:GetAlpha()
        T.eq(want, 1, "Daylight UI alone: the caps at 1")
        local _, _, p = capsCase(case[2])
        T.eq(p.body.over:GetAlpha(), want, "access back: the caps as Daylight UI alone has them")
        T.eq(p.body.holder:GetAlpha(), base.body.holder:GetAlpha(), "the holder too")
        for _ = 1, 10 do stub.FireEvent("UNIT_HEALTH", "nameplate2") end
        stub.RunTimers()
        T.eq(p.body.over:GetAlpha(), want, "after ten health updates and timers")
        noErrors()
    end)
end

-- == B2: a refused skin still drawn while the plates run ==

T.test("fix5 B2: an unchanged-claim registration undoes a refused skin left drawn on a plate turned friendly", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Turncoat", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.on and s.nameText:IsVisible(), "the enemy's identity shows")
    local calls = lockCalls(function()
        W.forbid(p.cast)
        stub.units.nameplate1.reaction = 5
        stub.FireEvent("UNIT_FACTION", "nameplate1")
        stub.RunTimers()
    end)
    T.eq(calls, 0, "nothing refused was called")
    W.allow(p.cast)
    T.truthy(stub.nameplates.Manager.Usable(p), "the plate is usable again")
    T.truthy(s.refused, "the skin was refused while the cast bar refused")
    W.otherPainter({})
    stub.RunTimers()
    T.falsy(s.on, "the skin is undone")
    T.falsy(s.nameText:IsVisible(), "no replacement name")
    T.falsy(s.tex.face:IsShown(), "no enemy face")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's own name shows")
    noErrors()
end)

T.test("fix5 B2: a clean skin with the plates on costs PluginsChanged no usability test", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Steady"))
    T.truthy(skin(ns, p).on)
    local M = stub.nameplates.Manager
    local was, n = M.Usable, 0
    M.Usable = function(...) n = n + 1 return was(...) end
    W.otherPainter({})
    stub.RunTimers()
    M.Usable = was
    T.eq(n, 0, "no usability test for a drawn, unrefused skin")
    T.truthy(skin(ns, p).on, "still drawn")
    noErrors()
end)
