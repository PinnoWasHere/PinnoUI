local stub = require("stub")
local W = require("plates_world")

-- The white line round the targeted plate stands behind the name rail (owner report, 2026-12-28; Study 068: a name tag
-- lies over the bar's white line and meets its black edge), and comes and goes with a fade.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function setIn(ns, key, v)
    local db = ns.mod.db.plates
    db.target = db.target or {}
    db.target[key] = v
    ns.Plates.Repaint()
end

local function shown(s)
    local n = 0
    for _, t in ipairs(s.housing.ink.keyline.quads) do if t:IsVisible() then n = n + 1 end end
    return n
end

T.test("line: under the rail and the level box, the body's black edge over both, at every size", function()
    local _, ns = W.load()
    W.show("nameplate1", W.mob("A Name Long Enough To Be Cut Off At The End"))
    W.target("nameplate1")
    stub.RunTimers()
    local s = skin(ns, stub.nameplates.Manager.byUnit.nameplate1)
    for _, size in ipairs({ 0.25, 1.25, 3, 6 }) do
        setIn(ns, "keylineSize", size)
        T.truthy(shown(s) > 0, size .. " px: drawn")
        for _, t in ipairs(s.housing.ink.keyline.quads) do T.eq(t:GetParent(), s.line, "on its own frame") end
        local line = s.line:GetFrameLevel()
        for what, h in pairs({ rail = s.railHousing, level = s.levelHousing }) do
            T.truthy(h.host:IsShown() and line < h.host:GetFrameLevel(), size .. " px: under the " .. what)
            T.truthy(h.view.layer:GetFrameLevel() < s.housing.view.layer:GetFrameLevel(), "the body's black edge over the " .. what .. "'s foot")
        end
    end
    noErrors()
end)

T.test("line: it fades in on the new target and out on the old, keeping its look until it is gone", function()
    stub.timeAnimations = true
    local DUI, ns = W.load()
    local a, b = W.show("nameplate1", W.mob("First")), W.show("nameplate2", W.mob("Second"))
    DUI:Set("general", "motion", true)
    W.target("nameplate1")
    stub.Advance(1)
    stub.RunTimers()
    local one, two = skin(ns, a), skin(ns, b)
    T.truthy(ns.Passage.Moves(), "motion is on")
    T.truthy(ns.Passage.Shown(one.line), "on the target")
    T.falsy(two.line:IsShown(), "on no other plate")
    stub.units.target = stub.units.nameplate2
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.truthy(one.line:IsShown() and not ns.Passage.Shown(one.line), "on its way out, still drawn")
    T.truthy(shown(one) > 0 and one.bodySpec.comic.keyline.alpha > 0, "its look kept meanwhile")
    T.truthy(two.line:IsShown() and stub.AnimatedAlpha(two.line) < 0.1, "coming in on the new target, not at once")
    stub.Advance(1)
    stub.RunTimers()
    T.falsy(one.line:IsShown(), "gone")
    T.eq(stub.AnimatedAlpha(two.line), 1, "whole")
    stub.timeAnimations = nil
    noErrors()
end)

T.test("line: a plate given to another unit starts without the last one's", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("First"))
    W.target("nameplate1")
    stub.RunTimers()
    local s = skin(ns, p)
    T.truthy(s.line:IsShown())
    s.arrives = true
    s.p.isTarget = false
    W.target(nil)
    ns.Plates.Repaint()
    stub.RunTimers()
    T.falsy(s.line:IsShown(), "no line")
    noErrors()
end)
