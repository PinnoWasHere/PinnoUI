local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, fix pass 4 (docs/tasks/p2-plates.yaml items 10 to 13; Codex round 4,
-- temp/reviews/p2-plates-round4.md): containment keeps an old enemy's art off a recycled
-- friendly plate, owed skins are found apart from painting, and no refused region is called.

local TEX = { "well", "face", "tap", "veil", "hatch" }

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors(what) T.eq(table.concat(stub.errors, "\n"), "", what) end

-- Runs fn and says how many calls on a forbidden region it made.
local function lockCalls(fn)
    local before = stub.lockErrors
    fn()
    return stub.lockErrors - before
end

-- Every piece of PenUltimate UI's art on skin s that would draw now.
local function shownArt(s)
    local out = {}
    for _, key in ipairs({ "body", "levelBox", "rail", "nameText", "levelText", "crest" }) do
        if s[key]:IsVisible() then out[#out + 1] = key end
    end
    for _, h in ipairs({ s.housing, s.levelHousing, s.railHousing }) do
        if h.view.layer:IsVisible() then
            for _, t in pairs(h.view.jk) do
                if t:IsVisible() then out[#out + 1] = "stroke" break end
            end
        end
        if h.under and h.under:IsVisible() then out[#out + 1] = "under" end
    end
    return table.concat(out, ",")
end

-- The replacement name a player would read on the plate, or nil.
local function readName(s)
    if not s.nameText:IsVisible() then return nil end
    return s.nameText:GetText()
end

-- An elite enemy named Rank shown on nameplate1, its skin drawn with its rail.
local function rankPlate(o)
    local DUI, ns = W.load({ friendly = true, on = o and o.on })
    local p = W.show("nameplate1", W.mob("Rank", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.on, "Rank is skinned")
    T.eq(readName(s), "Rank", "Rank's replacement name shows")
    return DUI, ns, p, s
end

-- Rank leaves with forbidden still refused, the plates are switched off (unless keepOn), and the
-- same frame is reused for the friendly player Navani.
local function recycle(ns, forbidden, keepOn)
    W.hide("nameplate1")
    if not keepOn then W.switch(ns, false) end
    stub.units.nameplate1 = nil
    return W.show("nameplate2", W.friendPlayer("Navani"))
end

-- == B1: containment ==

T.test("fix4 B1: Navani never shows Rank, with only the root refused, before any recheck", function()
    local DUI, ns, p, s = rankPlate()
    local calls = lockCalls(function()
        W.forbid(s.root)
        local q = recycle(ns, s.root)
        T.eq(q, p, "Daylight UI reused the frame")
        T.truthy(q.friendly, "Daylight UI sees a friend")
        T.isnil(readName(s), "while the root refuses: no replacement name")
        T.eq(shownArt(s), "", "while the root refuses: no PenUltimate UI art")
    end)
    T.eq(calls, 0, "nothing refused was called")
    W.allow(s.root)
    T.isnil(readName(s), "access back: no replacement name")
    T.eq(shownArt(s), "", "access back: no PenUltimate UI art")
    T.eq(p.name:GetAlpha(), 1, "Navani's own name shows")
    for _ = 1, 10 do stub.FireEvent("UNIT_HEALTH", "nameplate2") end
    stub.RunTimers()
    T.isnil(readName(s), "after health updates and timers")
    T.eq(shownArt(s), "", "after health updates and timers: no art")
    DUI:Set("PenUltimateUI", "plates.body", "C")
    stub.RunTimers()
    T.falsy(s.dirty, "the settings repaint finished the cleanup with the plates off")
    T.falsy(s.root:IsShown(), "the root hidden")
    noErrors()
end)

T.test("fix4 B1: an empty-claim painter's registration finishes an owed cleanup with the plates off", function()
    local _, ns, _, s = rankPlate()
    W.forbid(s.root)
    recycle(ns, s.root)
    W.allow(s.root)
    T.truthy(s.dirty, "the root is still owed")
    W.otherPainter({})
    stub.RunTimers()
    T.falsy(s.dirty, "PluginsChanged undid it")
    T.falsy(s.root:IsShown())
    noErrors()
end)

T.test("fix4 B1: PluginsChanged with unchanged claims finishes an owed cleanup while the plates run", function()
    local _, ns, p, s = rankPlate()
    W.forbid(s.tex.face)
    local q = recycle(ns, s.tex.face, true)
    T.eq(q, p)
    T.truthy(s.dirty, "the face is owed")
    W.allow(s.tex.face)
    W.otherPainter({})
    stub.RunTimers()
    T.falsy(s.tex.face:IsShown(), "the face hidden")
    T.falsy(s.dirty)
    T.falsy(s.on, "the friend is not skinned")
    noErrors()
end)

for _, key in ipairs(TEX) do
    T.test("fix4 B1: a refused " .. key .. " is hidden by the settings repaint with the plates off", function()
        local DUI, ns = W.load({ friendly = true })
        -- The veil stands in for a fill that is not held: shown with the face off.
        if key == "veil" then ns.mod.db.plates.faceAlpha = 0 end
        local was = rawget(_G, "UnitIsTapDenied")
        _G.UnitIsTapDenied = function(u, ...)
            if u == "nameplate1" then return stub.Secret(true) end
            if was then return was(u, ...) end
            return false
        end
        local p = W.show("nameplate1", W.mob("Tapped Mob"))
        _G.UnitIsTapDenied = was
        local s = skin(ns, p)
        local t = s.tex[key]
        T.truthy(t:IsShown(), key .. " shows on the enemy")
        W.forbid(t)
        recycle(ns, t)
        W.allow(t)
        DUI:Set("PenUltimateUI", "plates.hatchAlpha", 0.5)
        stub.RunTimers()
        T.falsy(t:IsShown(), key .. ": hidden by the repaint")
        T.falsy(s.dirty)
        noErrors()
    end)
end

T.test("fix4 B1: the root and the text frame refused; the name, level and crest are hidden one by one", function()
    local _, ns, _, s = rankPlate()
    W.forbid(s.root, s.words)
    local calls = lockCalls(function() recycle(ns) end)
    T.eq(calls, 0)
    T.falsy(s.nameText:IsShown(), "the name hidden")
    T.falsy(s.crest:IsShown(), "the crest hidden")
    W.allow(s.root, s.words)
    T.isnil(readName(s))
    T.eq(shownArt(s), "")
    noErrors()
end)

T.test("fix4 B1: a skin drawn again after containment shows its text frame and strokes", function()
    local _, ns, p, s = rankPlate()
    W.forbid(s.root)
    recycle(ns)
    W.allow(s.root)
    W.switch(ns, true)
    W.hide("nameplate2")
    stub.units.nameplate2 = nil
    local q = W.show("nameplate3", W.mob("Return", { classification = "elite" }))
    T.eq(q, p)
    T.truthy(s.on, "drawn in the next lifecycle")
    T.eq(readName(s), "Return", "the new name shows")
    T.truthy(s.housing.view.layer:IsVisible(), "the body's strokes show")
    T.truthy(s.rail:IsVisible(), "the rail shows")
    noErrors()
end)

-- == B2: no refused region is called ==

T.test("fix4 B2: a refused guild line is never called; the skin is refused", function()
    local _, ns = W.load()
    local u = W.hostilePlayer("Guilded", "WARRIOR")
    u.guild = "Night Watch"
    local p = W.show("nameplate1", u)
    local s = skin(ns, p)
    T.truthy(p.sub:IsShown(), "Daylight UI shows the guild line")
    T.truthy(s.on)
    W.forbid(p.sub)
    local calls = lockCalls(function() ns.Plates.Repaint() end)
    T.eq(calls, 0, "no call on the guild line")
    T.truthy(s.refused)
    T.falsy(s.on)
    W.allow(p.sub)
    noErrors()
end)

for _, case in ipairs({
    { "the body's view layer", function(s) return s.housing.view.layer end },
    { "the body's under frame", function(s) return s.housing.under end },
    { "a body stroke", function(s) return s.housing.ink.border.quads[1] end },
    { "the rail's well", function(s) return s.railHousing.well end },
}) do
    T.test("fix4 B2: " .. case[1] .. " refused is never called on repaint", function()
        local _, ns = W.load()
        local p = W.show("nameplate1", W.mob("Housed", { classification = "elite" }))
        local s = skin(ns, p)
        local r = case[2](s)
        T.truthy(r, case[1] .. " exists")
        W.forbid(r)
        local calls = lockCalls(function() ns.Plates.Repaint() end)
        T.eq(calls, 0, "no call on " .. case[1])
        T.truthy(s.refused)
        T.falsy(s.on)
        T.falsy(s.root:IsShown(), "undone by the root")
        W.allow(r)
        noErrors()
    end)
end

T.test("fix4 B2: the rail's well refused is never called when the rail is turned off", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Railed", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown())
    W.forbid(s.railHousing.well)
    ns.mod.db.plates.rail = false
    local calls = lockCalls(function() ns.Plates.Repaint() end)
    T.eq(calls, 0, "no call on the well")
    T.falsy(s.on)
    W.allow(s.railHousing.well)
    noErrors()
end)

T.test("fix4 B2: a refused health bar is never called on the first eligible draw, nor tried again", function()
    local _, ns = W.load()
    local u = W.mob("Turning Watchman", { reaction = 5 })
    local p = W.show("nameplate1", u)
    T.isnil(skin(ns, p), "no skin on a friendly-reaction unit")
    u.reaction = 2
    W.forbid(p.health)
    local calls = lockCalls(function()
        ns.Plates.Repaint()
        ns.Plates.Repaint()
    end)
    T.eq(calls, 0, "no call on the health bar in two repaints")
    T.falsy(skin(ns, p) and skin(ns, p).on, "not drawn")
    W.allow(p.health)
    ns.Plates.Repaint()
    T.falsy(skin(ns, p) and skin(ns, p).on, "the refused lifecycle stays native")
    W.hide("nameplate1")
    local q = W.show("nameplate1", W.mob("Fresh Boar"))
    T.eq(q, p)
    T.truthy(skin(ns, q) and skin(ns, q).on, "the next lifecycle draws")
    noErrors()
end)

-- == C1: a failed release on the rail-off path ==

T.test("fix4 C1: a failed level release with the rail turned off raises nothing of PenUltimate UI's own", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Ranked", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown() and s.held[p.level] ~= nil, "the level is held")
    local set = p.level.SetAlpha
    p.level.SetAlpha = function() error("refused write") end
    ns.mod.db.plates.rail = false
    ns.Plates.Repaint()
    for _, e in ipairs(stub.errors) do
        T.falsy(e:find("global 'undo'", 1, true), "no call of a global undo: " .. e)
    end
    T.truthy(s.dirty, "the level is owed")
    p.level.SetAlpha = set
    stub.errors = {}
    stub.FireEvent("UNIT_FLAGS", "nameplate1")
    stub.RunTimers()
    T.eq(p.level:GetAlpha(), 1, "the level's alpha back")
    T.falsy(s.dirty)
    noErrors()
end)
