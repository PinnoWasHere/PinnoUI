local stub = require("stub")
local L = require("druid_parity")
local P = require("parity")

-- A detached stack of druid bars while PenUltimate UI's Player stands in (Druid.lua, docs/tasks/druid-detached.yaml): as wide as the
-- Player while Daylight UI's width is automatic, first standing where the attached bars stood, and staying there. A width or a place
-- the player set wins, and with the Player off both are Daylight UI's own.

local KEY = "unitframes.druidBars"

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function shown(w)
    local out = {}
    for _, r in ipairs(w.bars.Rows()) do if r.on then out[#out + 1] = r end end
    return out
end

local function frameOf(w) return w.ns.Player.Frame().frame end

-- Gives a frame the place its anchors come to, which the fake game does not work out.
local function placed(f)
    function f:GetCenter()
        local b, s = P.Solver()(self), self:GetEffectiveScale()
        if b then return (b[1] + b[2]) / 2 / s, (b[3] + b[4]) / 2 / s end
    end
end

local function load(o)
    local w = L.load(o)
    placed(w.bars.Holder())
    if w.ns.Player.Frame() then placed(frameOf(w)) end
    return w
end

local function theirs(w, key, v)
    w.DUI:Set("UnitFrames", "druid." .. key, v)
    w:tick(2)
end

local function mine(w, key, v)
    T.truthy(w.ns.Player.Set(key, v), "the write of " .. key)
    w:tick(2)
end

local function player(w, on)
    w.ns.Daylight.SetOwn("player.enabled", on)
    w:tick(3)
end

-- The box round the shown rows on the screen: left, right, top, bottom.
local function box(w)
    local at, out = P.Solver(), nil
    for _, r in ipairs(shown(w)) do
        local b = at(r)
        out = out and { math.min(out[1], b[1]), math.max(out[2], b[2]), math.max(out[3], b[3]), math.min(out[4], b[4]) } or { b[1], b[2], b[3], b[4] }
    end
    return out
end

local function same(a, b, what, tol)
    for i, side in ipairs({ "left", "right", "top", "bottom" }) do T.near(a[i], b[i], tol or 1, what .. ": " .. side) end
end

local function wide(w, want, what)
    for _, r in ipairs(shown(w)) do T.near(r:GetWidth(), want, 1, what .. ", " .. r.power.key) end
    T.near(w.bars.Holder():GetWidth(), want, 1, what .. ", the holder")
end

for _, dress in ipairs({ true, false }) do
    local how = dress and "dressed" or "in Daylight UI's look"
    T.test("druid detached: " .. how .. ", the bars stay where the attached ones stood, as wide as the Player, and follow its width alone", function()
        local w = load({ dress = dress })
        mine(w, "w", 340)
        local was = box(w)
        theirs(w, "attach", false)
        T.eq(#shown(w), 2, "fixture: a caster's rage and energy")
        same(box(w), was, "as detached")
        wide(w, frameOf(w):GetWidth(), "as wide as the Player")

        w.ns.Daylight.Mover.SetExact(w.ns.Layout.MoverKey("player"), 300, 200)
        w:tick(2)
        same(box(w), was, "the Player moved")
        mine(w, "cast.height", 40)
        same(box(w), was, "a taller cast bar")

        mine(w, "w", 420)
        T.truthy(frameOf(w):GetWidth() > 400, "fixture")
        wide(w, frameOf(w):GetWidth(), "a wider Player")
        local now = box(w)
        T.near(now[3], was[3], 1, "at the same height")
        T.near((now[1] + now[2]) / 2, (was[1] + was[2]) / 2, 1, "about the same middle")

        w:shift("bear")
        wide(w, frameOf(w):GetWidth(), "another form")
        T.near(box(w)[3], was[3], 1, "from the same top")
        clean()
    end)

    T.test("druid detached: " .. how .. ", grown upward and filled from the right, at the Player's width", function()
        local w = load({ dress = dress })
        theirs(w, "attach", false)
        for _, up in ipairs({ true, false }) do
            for _, back in ipairs({ true, false }) do
                theirs(w, "growUp", up)
                theirs(w, "reverseFill", back)
                wide(w, frameOf(w):GetWidth(), "the width")
                for _, r in ipairs(shown(w)) do T.eq(r.bar:GetReverseFill() == true, back, "the fill's side") end
                local at = P.Solver()
                T.eq(at(shown(w)[1])[3] < at(shown(w)[2])[3], up, "the first row's place")
            end
        end
        clean()
    end)
end

T.test("druid detached: over the frame and as form icons, the bars stay where the attached ones stood", function()
    for _, layout in ipairs({ "over", "pills" }) do
        local w = load({ over = { layout = layout } })
        local was = box(w)
        theirs(w, "attach", false)
        same(box(w), was, layout)
        clean()
    end
end)

T.test("druid detached: a width and a place the player set win; the automatic width comes back with 0", function()
    local w = load()
    theirs(w, "width", 130)
    theirs(w, "attach", false)
    wide(w, 130, "a width of its own")
    mine(w, "w", 420)
    wide(w, 130, "kept as the Player widens")
    T.truthy(w.ns.Daylight.Mover.SetExact(KEY, 100, -50))
    theirs(w, "width", 0)
    wide(w, frameOf(w):GetWidth(), "automatic again")
    local x, y = w.DUI.Movers.Position(KEY)
    T.near(x, 100, 1)
    T.near(y, -50, 1)
    theirs(w, "attach", true)
    theirs(w, "attach", false)
    x, y = w.DUI.Movers.Position(KEY)
    T.near(x, 100, 1, "and detached again")
    T.near(y, -50, 1)
    clean()
end)

T.test("druid detached: Reset position puts the bars back on their first place, wherever the Player is by then", function()
    local w = load()
    local first = box(w)
    theirs(w, "attach", false)
    T.truthy(w.ns.Daylight.Mover.SetExact(KEY, 100, -50))
    w.ns.Daylight.Mover.SetExact(w.ns.Layout.MoverKey("player"), 300, 200)
    w:tick(2)
    T.truthy(math.abs(box(w)[3] - first[3]) > 20, "fixture: moved")
    T.truthy(w.ns.Daylight.Mover.Reset(KEY))
    w:tick(2)
    same(box(w), first, "back")
    clean()
end)

T.test("druid detached: attached and detached again, the first place is the new one", function()
    local w = load()
    theirs(w, "attach", false)
    local first = box(w)
    theirs(w, "attach", true)
    w.ns.Daylight.Mover.SetExact(w.ns.Layout.MoverKey("player"), 300, 200)
    w:tick(2)
    local was = box(w)
    T.truthy(math.abs(was[1] - first[1]) > 20, "fixture: elsewhere")
    theirs(w, "attach", false)
    same(box(w), was, "there")
    clean()
end)

T.test("druid detached: detached while the bars are off, the first place is the one they come up on", function()
    local w = load()
    theirs(w, "enabled", false)
    theirs(w, "attach", false)
    w.ns.Daylight.Mover.SetExact(w.ns.Layout.MoverKey("player"), 300, 200)
    w:tick(2)
    theirs(w, "enabled", true)
    local first = box(w)
    local f = P.Solver()(frameOf(w))
    T.near((first[1] + first[2]) / 2, (f[1] + f[2]) / 2, 1, "under the Player")
    T.truthy(first[3] < f[4], "below it")
    w.ns.Daylight.Mover.SetExact(w.ns.Layout.MoverKey("player"), 0, 0)
    w:tick(2)
    same(box(w), first, "and stays")
    clean()
end)

T.test("druid detached: the scale is the stack's own mover's", function()
    local w = load()
    w.DUI.Movers.SetPieceScale(w.ns.Layout.MoverKey("player"), 1.5)
    w:tick(2)
    local was = box(w)
    theirs(w, "attach", false)
    local master = w.DUI.Movers.Scale()
    T.near(w.bars.Holder():GetScale(), master, 1e-6)
    wide(w, frameOf(w):GetWidth(), "the Player's own width")
    T.near(box(w)[3], was[3], 1, "from the same top")
    w.DUI.Movers.SetPieceScale(KEY, 1.25)
    w:tick(2)
    T.near(w.bars.Holder():GetScale(), 1.25 * master, 1e-6)
    wide(w, frameOf(w):GetWidth(), "scaled")
    T.near(box(w)[3], was[3], 1, "still from it")
    clean()
end)

T.test("druid detached: the Player off gives Daylight UI's own width and place; on again, the first place holds", function()
    local w = load({ player = false, over = { attach = false } })
    local own = w.UF.frames.player
    local function daylight(what)
        local _, rel, _, x, y = w.bars.Holder():GetPoint(1)
        T.eq(rel == "DaylightUIFrame_player" and own or rel, own, what .. ": by Daylight UI's frame")
        T.eq(y * w.bars.Holder():GetScale(), -60, what)
        T.eq(x, 0, what)
        wide(w, own:GetWidth(), what)
    end
    daylight("before")
    player(w, true)
    mine(w, "w", 420)
    wide(w, frameOf(w):GetWidth(), "on")
    T.truthy(math.abs(own:GetWidth() - frameOf(w):GetWidth()) > 20, "fixture: two widths")
    local first = box(w)
    player(w, false)
    daylight("off")
    w.ns.Daylight.Mover.SetExact(w.ns.Layout.MoverKey("player"), 300, 200)
    player(w, true)
    same(box(w), first, "on again")
    clean()
end)

T.test("druid detached: the first place is saved with the settings in use; one that is no place is taken anew", function()
    local w = load()
    theirs(w, "attach", false)
    local first = box(w)
    local settings = w.ns.mod.db.druidBars
    local saved = settings.first
    T.eq(type(saved), "table", "saved")
    local function with(v)
        settings.first = v
        w.ns.Daylight.DruidBars.Relay()
        w:tick(2)
        return box(w)
    end
    local other = with({ saved[1], saved[2] + 200, saved[3] + 100 })
    T.truthy(other[1] > first[1] + 50 and other[3] > first[3] + 50, "another profile's place")
    same(with(saved), first, "the first profile's again")
    for _, bad in ipairs({ { "NOWHERE", 1, 2 }, { "TOP", "a", 2 }, { "TOP", 0 / 0, 2 }, 7 }) do same(with(bad), first, "not a place") end
    clean()
end)

T.test("druid detached: a shift in a fight keeps the width and the place, and moves nothing protected", function()
    local w = load()
    theirs(w, "attach", false)
    local was = box(w)
    stub.EnterCombat()
    for _, form in ipairs({ "cat", "bear", "caster" }) do
        w:shift(form)
        wide(w, frameOf(w):GetWidth(), form)
        T.near(box(w)[3], was[3], 1, form .. ": from the same top")
    end
    stub.LeaveCombat()
    w:tick(1)
    same(box(w), was, "after it")
    clean()
end)

T.test("druid detached: unlock mode's handle covers the bars, and what it drags is kept", function()
    local w = load()
    theirs(w, "attach", false)
    local M = w.DUI.Movers
    SlashCmdList.PENULTIMATEUI("unlock")
    w:tick(2)
    local h = M.Handle(KEY)
    T.truthy(h and h:IsShown(), "the handle")
    placed(h)
    local at = P.Solver()
    same(at(h), box(w), "its box", 2)
    M.Nudge(KEY, 40, 0)
    M.Lock()
    w:tick(2)
    local moved = box(w)
    mine(w, "w", 300)
    at = P.Solver()
    T.near(at(h)[2] - at(h)[1], frameOf(w):GetWidth() * w.bars.Holder():GetEffectiveScale(), 1, "the handle is as wide as the Player")
    T.near((box(w)[1] + box(w)[2]) / 2, (moved[1] + moved[2]) / 2, 1, "the Player's width moves it no more")
    clean()
end)

T.test("druid detached: the preview has the live width, automatic and picked, as the Player's changes", function()
    local w = load({ over = { attach = false } })
    w:open("druidbars", "Look")
    w:check("detached")
    mine(w, "w", 420)
    local v = w.ns.WorkspaceDruidPreview.Views().caster
    T.near(v.d.holder:GetWidth(), frameOf(w):GetWidth(), 1, "the sample's width")
    w:check("a wider Player")
    theirs(w, "width", 130)
    w:check("a width of its own")
    w:clean("detached")
end)
