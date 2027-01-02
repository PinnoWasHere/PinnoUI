local stub = require("stub")
local W = require("target_world")
require("former_look").Use()

-- Combo points (PenUltimateUI/UnitFrames/Combo.lua, Study 042-B C; docs/tasks/p2-combo.yaml) on Daylight UI's
-- real unit frames: the row Daylight UI builds for a rogue, laid out on PenUltimate UI's Target while
-- it stands in, dressed in the C look, and given back whole.

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Stabby", class = o.class or "ROGUE", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, power = 60, maxPower = 100, powerType = 3, powerToken = o.token or "ENERGY",
            level = 60, guid = "Player-1-0000TEST" }, target = W.mob() })
        stub.SetScreen(o.w or 2560, 1440, o.scale or 0.64)
    end })
    ns.mod.db.combo.enabled = o.combo == true
    if o.target ~= false then
        ns.mod.db.target.enabled = true
        ns.Player.Target.Apply()
    end
    stub.RunTimers()
    return DUI, ns
end

local function uf(DUI) return DUI:GetModule("UnitFrames").ns end

local function on(ns, v)
    ns.mod.db.combo.enabled = v ~= false
    ns.Combo.Apply()
    stub.RunTimers()
end

local function host(ns) return ns.Player.Target.Frame().frame end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- Daylight UI's own layout of a pip's bar: inset by the border on every side.
local function nativeBar(pip, border)
    local pts = {}
    for i = 1, pip.bar:GetNumPoints() do
        local p, rel, rp, x, y = pip.bar:GetPoint(i)
        pts[p] = { rel == pip, rp, x, y }
    end
    return pts
end

T.test("combo: ships on, and Daylight UI's row is on PenUltimate UI's Target with nothing else switched (D28)", function()
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Stabby", class = "ROGUE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, power = 60,
            maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 60, guid = "Player-1-0000TEST" }, target = W.mob() })
        stub.SetScreen(2560, 1440, 0.64)
    end })
    stub.RunTimers()
    T.eq(ns.Get("combo.enabled"), true)
    T.eq(ns.Combo.State(), "off", "not without PenUltimate UI's Target")
    T.eq(uf(DUI).combo:GetParent(), uf(DUI).frames.target)
    ns.Daylight.SetOwn("target.enabled", true)
    stub.RunTimers()
    T.eq(ns.Combo.State(), "on")
    T.eq(uf(DUI).combo:GetParent(), host(ns))
    T.truthy(next(ns.Combo.Pieces()), "dressed")
    T.falsy(ns.Get("combo.plate"), "the nameplate's points keep their own switch")
    noErrors()
end)

T.test("combo: an off saved before stays off, and a profile that holds nothing for it has them on", function()
    for _, saved in ipairs({ { enabled = false }, {}, false }) do
        local DUI, ns = stub.LoadPlugin({ module = true, before = function()
            stub.SetUnits({ player = { name = "Stabby", class = "ROGUE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, power = 60,
                maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 60, guid = "Player-1-0000TEST" }, target = W.mob() })
            stub.SetScreen(2560, 1440, 0.64)
            _G.DaylightUIDB = { profileData = { Default = { modules = { PenUltimateUI = { target = { enabled = true }, combo = saved or nil } } } } }
        end })
        stub.RunTimers()
        T.truthy(ns.Player.Target.StoodIn(), "fixture: the saved profile is in use")
        T.eq(ns.Combo.State(), saved and saved.enabled == false and "off" or "on")
        noErrors()
    end
end)

T.test("combo: on by default draws and runs nothing for a class without points", function()
    local _, ns = load({ class = "MAGE", token = "MANA", combo = true })
    ns.Combo.Apply()
    stub.RunTimers()
    T.eq(ns.Combo.State(), "off")
    T.isnil(ns.Daylight.Combo.Row())
    T.isnil(next(ns.Combo.Pieces()))
    noErrors()
end)

T.test("combo: off leaves the row on Daylight UI's hidden target frame", function()
    local DUI, ns = load()
    T.truthy(ns.Player.Target.StoodIn(), "fixture: the Target stands in")
    local row = uf(DUI).combo
    T.truthy(row, "fixture: a rogue has a row")
    ns.Combo.Apply()
    stub.RunTimers()
    T.eq(ns.Combo.State(), "off")
    T.eq(row:GetParent(), uf(DUI).frames.target)
    T.falsy(uf(DUI).frames.target:IsShown(), "Daylight UI's target frame is hidden under the stand-in")
    T.eq(next(ns.Combo.Pieces()), nil, "nothing made")
    noErrors()
end)

T.test("combo: on lays Daylight UI's row on PenUltimate UI's Target with Daylight UI's own layout", function()
    local DUI, ns = load()
    on(ns)
    T.eq(ns.Combo.State(), "on")
    local row, f = uf(DUI).combo, host(ns)
    T.eq(row:GetParent(), f)
    local p, rel, rp = row:GetPoint(1)
    T.eq(p, "TOPLEFT"); T.eq(rel, f); T.eq(rp, "BOTTOMLEFT")
    T.eq(row.target, uf(DUI).frames.target, "the row's own target is Daylight UI's again after the layout")
    T.eq(row.at, "target")
    noErrors()
end)

T.test("combo: stretch fits the pips to PenUltimate UI's Target, side above, align, offsets", function()
    local DUI, ns = load()
    on(ns)
    local row, f = uf(DUI).combo, host(ns)
    DUI:Set("UnitFrames", "combo.stretch", true)
    stub.RunTimers()
    local cfg = DUI:GetModule("UnitFrames").db.combo
    local gap = cfg.gap
    local w = row.pips[1]:GetWidth()
    local span = f:GetWidth() - 16
    T.truthy(math.abs(w - math.floor((span - 4 * gap) / 5)) <= 1, "pip width " .. w .. " from the Target's width " .. f:GetWidth())
    DUI:Set("UnitFrames", "combo.stretch", false)
    DUI:Set("UnitFrames", "combo.side", "above")
    DUI:Set("UnitFrames", "combo.align", "center")
    DUI:Set("UnitFrames", "combo.x", 7)
    stub.RunTimers()
    local p, rel, rp, x = row:GetPoint(1)
    T.eq(p, "BOTTOM"); T.eq(rel, f); T.eq(rp, "TOP"); T.eq(x, 7)
    noErrors()
end)

T.test("combo: each pip wears the C look; Daylight UI's shell and empty part are hidden", function()
    local DUI, ns = load()
    on(ns)
    local row = uf(DUI).combo
    local S = DaylightUI.Style
    for i, pip in ipairs(row.pips) do
        local t = ns.Combo.Pieces()[pip]
        T.truthy(t, "pieces on pip " .. i)
        T.eq(S.GetShell(pip):GetAlpha(), 0)
        T.falsy(S.BarBack(pip.bar):IsShown())
        T.truthy(t.skin:IsShown())
        T.truthy(t.housing:IsShown())
        T.truthy(t.lit.__clips, "the lit frame clips to the fill")
        local _, rel = t.lit:GetPoint(1)
        T.eq(rel, pip.bar:GetStatusBarTexture(), "lit follows the fill texture")
        T.eq(t.hatch:GetParent(), t.lit, "the hatch shows on the lit fill alone")
        -- The track: the bar along the bottom, lower than the pip.
        T.truthy(pip.bar:GetHeight() < pip:GetHeight())
        T.eq(S.GetSlant(pip).side, nil, "square ends")
    end
    noErrors()
end)

T.test("combo: the count stays Daylight UI's; a secret count reaches the bars with nothing read", function()
    local DUI, ns = load()
    on(ns)
    local row = uf(DUI).combo
    local s = stub.Secret(3)
    stub.comboPoints = s
    uf(DUI).Combo.Update(row)
    T.eq(row.pips[1].bar.__value, s)
    ns.Combo.Repaint()
    stub.comboPoints = 2
    uf(DUI).Combo.Update(row)
    T.eq(row.pips[5].bar.__value, 2)
    stub.comboPoints = nil
    noErrors()
end)

T.test("combo: look settings repaint the pips", function()
    local DUI, ns = load()
    on(ns)
    local pip = uf(DUI).combo.pips[2]
    local t = ns.Combo.Pieces()[pip]
    ns.mod.db.combo.housingColor = { 0.5, 0.25, 0 }
    ns.Combo.Repaint()
    local r, g, b = t.housing:GetVertexColor()
    T.eq(r, 0.5); T.eq(g, 0.25); T.eq(b, 0)
    noErrors()
end)

T.test("combo: off gives the row back to Daylight UI's frame in its own look", function()
    local DUI, ns = load()
    local row = uf(DUI).combo
    local before = {}
    for i, pip in ipairs(row.pips) do before[i] = nativeBar(pip) end
    on(ns)
    on(ns, false)
    T.eq(ns.Combo.State(), "off")
    T.eq(row:GetParent(), uf(DUI).frames.target)
    local S = DaylightUI.Style
    for i, pip in ipairs(row.pips) do
        local t = ns.Combo.Pieces()[pip]
        T.falsy(t.skin:IsShown()); T.falsy(t.lit:IsShown())
        T.eq(S.GetShell(pip):GetAlpha(), 1)
        T.truthy(S.BarBack(pip.bar):IsShown())
        T.deq(nativeBar(pip), before[i], "pip " .. i .. " bar back in Daylight UI's place")
        T.eq(S.GetSlant(pip).side, "left", "Daylight UI's inner end again")
    end
    noErrors()
end)

T.test("combo: the Target given back takes the look off too", function()
    local DUI, ns = load()
    on(ns)
    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    ns.Combo.Apply()
    stub.RunTimers()
    T.eq(ns.Combo.State(), "off")
    T.eq(uf(DUI).combo:GetParent(), uf(DUI).frames.target)
    T.truthy(uf(DUI).frames.target:IsShown(), "Daylight UI's target frame is back")
    noErrors()
end)

T.test("combo: waits for the end of a fight", function()
    local DUI, ns = load()
    stub.EnterCombat()
    on(ns)
    T.eq(uf(DUI).combo:GetParent(), uf(DUI).frames.target, "nothing moves in a fight")
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(uf(DUI).combo:GetParent(), host(ns))
    noErrors()
end)

T.test("combo: a row on its own shows and hides with PenUltimate UI's Target", function()
    local DUI, ns = load()
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    local row = uf(DUI).combo
    T.eq(row:GetParent(), row.holder)
    T.truthy(row.holder:IsShown(), "shown with the Target")
    host(ns):Hide()
    T.falsy(row.holder:IsShown())
    host(ns):Show()
    T.truthy(row.holder:IsShown())
    noErrors()
end)

T.test("combo: a class with no combo points says so and draws nothing", function()
    local _, ns = load({ class = "MAGE", token = "MANA" })
    on(ns)
    T.eq(ns.Combo.State(), "off")
    local ok, why = ns.Daylight.Combo.Available()
    T.falsy(ok)
    T.eq(why, "Only rogues and druids have combo points.")
    noErrors()
end)

T.test("combo: the personal display's row is never touched", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "personal.enabled", true)
    stub.RunTimers()
    on(ns)
    local P = uf(DUI).Personal
    local h = P and P.frame
    local prow = h and h.combo
    T.truthy(prow, "fixture: the personal display has its own row")
    for _, pip in ipairs(prow.pips) do T.isnil(ns.Combo.Pieces()[pip]) end
    T.eq(prow.target, h)
    T.eq(prow:GetParent(), h)
    noErrors()
end)

T.test("combo: Attach to Player lays the row on PenUltimate UI's player frame while it stands in", function()
    local DUI, ns = load()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    stub.RunTimers()
    T.truthy(ns.Player.StoodIn(), "fixture: the player frame stands in")
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "player")
    stub.RunTimers()
    local row, pf = uf(DUI).combo, ns.Player.Frame().frame
    T.eq(row:GetParent(), host(ns), "parented as Daylight UI parents it: the target's frame")
    local _, rel = row:GetPoint(1)
    T.eq(rel, pf, "placed on PenUltimate UI's player frame")
    T.truthy(uf(DUI).frames.player ~= pf, "Daylight UI's player frame is its own again")
    noErrors()
end)

-- == Fix pass 1 (temp/reviews/p2-combo-round1.md) ==

local function withPlayer(ns)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    stub.RunTimers()
end

-- The row's anchor offset from its host: y of its first point.
local function rowY(row) return select(5, row:GetPoint(1)) end

T.test("combo fix1 B1: a layout error gives both frames back before it is reported, a raising handler too", function()
    local DUI, ns = load()
    withPlayer(ns)
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "player")
    stub.RunTimers()
    local u = uf(DUI)
    local row = u.combo
    local own, ownPlayer = u.frames.target, u.frames.player
    local size = row.SetSize
    row.SetSize = function() row.SetSize = size; error("combo fix1 B1 injected") end
    local was = _G.geterrorhandler
    local sawTarget, sawPlayer
    _G.geterrorhandler = function()
        return function()
            _G.geterrorhandler = was
            sawTarget, sawPlayer = row.target, u.frames.player
            error("combo fix1 B1 handler raised")
        end
    end
    pcall(ns.Daylight.Combo.Relayout)
    _G.geterrorhandler = was
    T.eq(sawTarget, own, "the handler sees Daylight UI's target frame on the row")
    T.eq(sawPlayer, ownPlayer, "and Daylight UI's player frame")
    T.eq(row.target, own)
    T.eq(u.frames.player, ownPlayer)
    on(ns, false)
    T.eq(row:GetParent(), own, "switching off gives the row back")
    stub.errors = {}
end)

T.test("combo fix1 B1: a failed layout reports false; a whole one true", function()
    local DUI, ns = load()
    on(ns)
    local row = uf(DUI).combo
    local size = row.SetSize
    row.SetSize = function() row.SetSize = size; error("combo fix1 B1 relayout") end
    T.eq(ns.Daylight.Combo.Relayout(), false)
    T.eq(ns.Daylight.Combo.Relayout(), true)
    stub.errors = {}
end)

T.test("combo fix1 B2: switched off inside a hosted layout, the give-back waits for it to unwind", function()
    local DUI, ns = load()
    on(ns)
    local u = uf(DUI)
    local row = u.combo
    local M = DaylightUI.Movers
    local suspend = M.Suspend
    local nested = false
    M.Suspend = function(key, ...)
        if key == uf(DUI).Combo.KEY and row.target == host(ns) then
            M.Suspend = suspend
            nested = true
            ns.mod.db.combo.enabled = false
            ns.Combo.Apply()
        end
        return suspend(key, ...)
    end
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    M.Suspend = suspend
    T.truthy(nested, "fixture: switched off inside the hosted layout")
    T.eq(ns.Combo.State(), "off")
    T.eq(row.target, u.frames.target)
    T.eq(row:GetParent(), row.holder)
    T.falsy(row.holder:IsShown(), "Daylight UI's target frame is hidden, so its holder is too")
    noErrors()
end)

T.test("combo fix1 B3: the free row follows PenUltimate UI's Target alone, not the player frame", function()
    local DUI, ns = load()
    withPlayer(ns)
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    local row = uf(DUI).combo
    host(ns):Hide()
    T.falsy(row.holder:IsShown())
    local pf = ns.Player.Frame().frame
    pf:Hide()
    pf:Show()
    T.falsy(row.holder:IsShown(), "no target, no row")
    host(ns):Show()
    T.truthy(row.holder:IsShown())
    noErrors()
end)

T.test("combo fix1 B4: the free row fades with PenUltimate UI's Target and is given back to Daylight UI's fade", function()
    local DUI, ns = load()
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    local row = uf(DUI).combo
    local f = host(ns)
    ns.Player.Target.FadePaint(f, 0.22)
    T.eq(f:GetAlpha(), 0.22)
    T.eq(row.holder:GetAlpha(), 0.22, "the holder fades with the Target")
    DUI:Set("UnitFrames", "combo.anchor", "target")
    stub.RunTimers()
    T.eq(row.holder:GetAlpha(), 1, "attached, the holder is Daylight UI's again")
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    T.eq(row.holder:GetAlpha(), 0.22, "painted again on its own")
    on(ns, false)
    T.eq(row.holder:GetAlpha(), 1, "off: Daylight UI's fade owns it")
    ns.Player.Target.FadePaint(f, 0.5)
    T.eq(row.holder:GetAlpha(), 1, "and PenUltimate UI's fade no longer reaches it")
    noErrors()
end)

T.test("combo fix1 B5: the row clears the name rail above and the cast bar's texts below; offsets kept", function()
    local DUI, ns = load({ w = 5120 })
    on(ns)
    local row = uf(DUI).combo
    local head, foot = ns.Player.Target.Room()
    T.truthy(head > 0 and foot > 0, "fixture: a rail above and a cast bar below (" .. head .. ", " .. foot .. ")")
    T.truthy(math.abs(rowY(row) - (-4 - foot)) < 0.01, "below: under the cast bar, y " .. rowY(row))
    DUI:Set("UnitFrames", "combo.stretch", true)
    stub.RunTimers()
    T.truthy(math.abs(rowY(row) - (-4 - foot)) < 0.01, "stretched too")
    DUI:Set("UnitFrames", "combo.stretch", false)
    DUI:Set("UnitFrames", "combo.side", "above")
    stub.RunTimers()
    T.truthy(math.abs(rowY(row) - (4 + head)) < 0.01, "above: over the rail, y " .. rowY(row))
    DUI:Set("UnitFrames", "combo.y", 3)
    stub.RunTimers()
    T.truthy(math.abs(rowY(row) - (7 + head)) < 0.01, "the player's offset adds")
    noErrors()
end)

T.test("combo fix1 B5: the Target's aura rows clear the row", function()
    local DUI, ns = load()
    local S = ns.PlayerAuras.For("target").Set()
    local head, foot = ns.Player.Target.Room()
    T.truthy(math.abs((S.below or 0) - foot) < 0.01, "fixture: rows below clear the cast bar")
    on(ns)
    local cfg = DUI:GetModule("UnitFrames").db.combo
    local pipH = uf(DUI).Combo.Height(cfg)
    T.truthy(math.abs(S.below - (foot + pipH + 4)) < 0.01, "below: the rows start under the pips, " .. S.below)
    DUI:Set("UnitFrames", "combo.side", "above")
    stub.RunTimers()
    T.truthy(math.abs(S.below - foot) < 0.01)
    T.truthy(math.abs(S.head - (head + uf(DUI).Combo.Lift(cfg))) < 0.01, "above: the rows start over the pips, " .. S.head)
    on(ns, false)
    T.truthy(math.abs(S.head - head) < 0.01, "off: the rows come back")
    noErrors()
end)

T.test("combo fix1 B6: the smallest pips at the largest edge keep a track and a lit frame", function()
    local DUI, ns = load({ scale = 0.5333 })
    on(ns)
    DUI:Set("UnitFrames", "combo.size", 8)
    DUI:Set("UnitFrames", "combo.height", 12)
    ns.mod.db.combo.edgeSize = 4
    ns.mod.db.combo.glowSize = 4
    stub.RunTimers()
    ns.Combo.Repaint()
    for _, dims in ipairs({ { 8, 12 }, { 14, 8 } }) do
        DUI:Set("UnitFrames", "combo.size", dims[1])
        DUI:Set("UnitFrames", "combo.height", dims[2])
        stub.RunTimers()
        for _, pip in ipairs(uf(DUI).combo.pips) do
            local t = ns.Combo.Pieces()[pip]
            local px = ns.Geometry.Px(pip, 1)
            local _, _, _, x0, y0 = pip.bar:GetPoint(1)
            local _, _, _, x1, y1 = pip.bar:GetPoint(2)
            local across = pip:GetWidth() - x0 + x1
            T.truthy(across >= px - 1e-6, dims[1] .. "x" .. dims[2] .. ": the track is " .. across .. " across")
            T.truthy(y1 - y0 >= px - 1e-6, "and " .. (y1 - y0) .. " down")
            T.truthy(t.d.reach + (y1 - y0) >= px - 1e-6, "the lit frame keeps a height")
        end
    end
    noErrors()
end)

T.test("combo fix1 B7: a give-back that fails stays owed and the next Apply finishes it", function()
    local DUI, ns = load()
    on(ns)
    local u = uf(DUI)
    local row = u.combo
    local setParent = row.SetParent
    row.SetParent = function() row.SetParent = setParent; error("combo fix1 B7 parent") end
    on(ns, false)
    T.eq(row:GetParent(), host(ns), "fixture: the failed layout left the row hosted")
    ns.Combo.Apply()
    stub.RunTimers()
    T.eq(row:GetParent(), u.frames.target, "the retry gives it back")
    stub.errors = {}
end)

T.test("combo fix1 B7: one pip that fails to undress leaves the others done, and the retry finishes it", function()
    local DUI, ns = load()
    on(ns)
    local pips = uf(DUI).combo.pips
    local t1 = ns.Combo.Pieces()[pips[1]]
    local hide = t1.lit.Hide
    t1.lit.Hide = function() t1.lit.Hide = hide; error("combo fix1 B7 lit") end
    on(ns, false)
    local S = DaylightUI.Style
    for i = 2, #pips do
        T.eq(S.GetShell(pips[i]):GetAlpha(), 1, "pip " .. i .. " back")
        T.falsy(ns.Combo.Pieces()[pips[i]].lit:IsShown())
    end
    ns.Combo.Apply()
    stub.RunTimers()
    T.falsy(t1.lit:IsShown(), "the retry hides pip 1's pieces")
    T.eq(S.GetShell(pips[1]):GetAlpha(), 1)
    stub.errors = {}
end)

-- Whether pip's fill wears PenUltimate UI's cut under the full row.
local function cutBy(pip, t)
    local fill = pip.bar:GetStatusBarTexture()
    for i = 1, fill:GetNumMaskTextures() do
        if fill:GetMaskTexture(i) == t.under then return true end
    end
    return false
end

T.test("combo fix1 C1 C2: with the full row the stroke turns the full color and each part draws once", function()
    local DUI, ns = load()
    on(ns)
    DUI:Set("UnitFrames", "combo.fullRed", true)
    DUI:Set("UnitFrames", "combo.fullAll", true)
    stub.RunTimers()
    for _, pip in ipairs(uf(DUI).combo.pips) do
        local t = ns.Combo.Pieces()[pip]
        T.truthy(pip.full:IsShown(), "fixture: Daylight UI shows the full-row bar")
        local ffill = pip.full:GetStatusBarTexture()
        T.truthy(t.fullLit:IsShown())
        local _, rel = t.fullLit:GetPoint(1)
        T.eq(rel, ffill, "the full stroke follows the full-row fill")
        local r, g, b = t.fullGlow.top:GetVertexColor()
        local fr, fg, fb = pip.full:GetStatusBarColor()
        T.eq(r, fr); T.eq(g, fg); T.eq(b, fb)
        local _, krel, kp = t.keep:GetPoint(1)
        T.eq(krel, ffill); T.eq(kp, "TOPRIGHT", "the pip's own stroke stops where the full row starts")
        T.truthy(cutBy(pip, t), "the bar's fill is cut under the full row, so the track's opacity applies once")
        local _, urel, up = t.under:GetPoint(1)
        T.eq(urel, ffill); T.eq(up, "TOPRIGHT")
    end
    DUI:Set("UnitFrames", "combo.fullAll", false)
    stub.RunTimers()
    for _, pip in ipairs(uf(DUI).combo.pips) do
        local t = ns.Combo.Pieces()[pip]
        T.falsy(t.fullLit:IsShown())
        T.truthy(cutBy(pip, t), "the fill keeps to the track")
        local _, urel = t.under:GetPoint(1)
        T.eq(urel, t.track, "the whole track without the full row")
    end
    on(ns, false)
    noErrors()
end)

T.test("combo: up / down stops where the row meets the frame, so each step of the slider moves the row", function()
    local DUI, ns = load()
    on(ns, true)
    local function slider()
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.label and T.label(c) == "Combo points up / down (Daylight UI)" then return c end
            end
        end
    end
    local function saved() return DUI:Get("UnitFrames", "combo.y") end
    local function top() return select(5, uf(DUI).combo:GetPoint(1)) end
    for side, onto in pairs({ below = 1, above = -1 }) do
        DUI:Set("UnitFrames", "combo.side", side)
        DUI:Set("UnitFrames", "combo.y", 16 * onto)
        stub.RunTimers()
        ns.Workspace.Open("target")
        ns.Workspace.SelectTab(7)
        local c = slider()
        T.truthy(c, side .. ": fixture: the slider")
        T.eq(c.o.min, onto > 0 and -50 or 0, side .. ": its least")
        T.eq(c.o.max, onto > 0 and 0 or 50, side .. ": its most")
        T.eq(c.o.get(), 0, side .. ": a value saved toward the frame shows at the end")
        T.eq(saved(), 16 * onto, side .. ": and opening the page writes nothing")
        T.truthy(c.o.reset.isDefault(), side .. ": where it stands is the default, so no reset mark")
        local at = top()
        for step = 1, 3 do
            ns.Controls.Set(c, -step * onto)
            stub.RunTimers()
            T.near(top(), at - step * onto, 1e-6, side .. ": step " .. step .. " moves the row")
        end
        T.eq(saved(), -3 * onto)

        -- The side changed on Daylight UI's page while this one is open.

        DUI:Set("UnitFrames", "combo.side", side == "below" and "above" or "below")
        stub.RunTimers()
        T.eq(slider().o.min, onto > 0 and 0 or -50, side .. ": the range follows the side")
        ns.Workspace.Close()
    end
    on(ns, false)
    noErrors()
end)

T.test("combo fix1 C3: every drawn layer has its color, opacity and size on the tab", function()
    local _, ns = load()
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(7)
    win = ns.Workspace.Window()
    local labels = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
            if l then labels[l] = c end
        end
    end
    for _, l in ipairs({ "Pip width (Daylight UI)", "Pip height (Daylight UI)", "Combo point colors (Daylight UI)",
        "Combo point color (Daylight UI)", "Hatch spacing (px)" }) do
        T.truthy(labels[l], "the tab has " .. l)
    end
    ns.Controls.Set(labels["Hatch spacing (px)"], 9)
    T.eq(ns.mod.db.combo.hatchPitch, 9)
    ns.Workspace.Close()
    noErrors()
end)

-- == Fix pass 2 (temp/reviews/p2-combo-round2.md) ==

-- Daylight UI's fade engine run for real: sec seconds on, one step, then two seconds of frames.
local function settle(DUI, sec)
    stub.Advance(sec or 1)
    DUI.Fade.Step()
    for _ = 1, 120 do stub.RunOnUpdate(DUI.Fade.driver, 1 / 60) end
end

local FADE = { mode = "ooc", alpha = 0, delay = 0, mouseover = true, target = false, targetEnemy = false }

local function puuiFade(ns, t)
    for k, v in pairs(t) do T.truthy(ns.Player.Target.SetFade("fade", k, v), "fixture: fade " .. k) end
end

local function daylightFade(DUI, t)
    for k, v in pairs(t) do DUI:Set("UnitFrames", "target.fade." .. k, v) end
end

local function count(list, v)
    local n = 0
    for _, x in ipairs(list) do if x == v then n = n + 1 end end
    return n
end

T.test("combo fix2 B4: the free holder fades, rests and wakes with PenUltimate UI's Target alone", function()
    local DUI, ns = load()
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    local row, f = uf(DUI).combo, host(ns)
    local h = row.holder
    T.eq(count(uf(DUI).frames.target.pieces, h), 0, "out of Daylight UI's target pieces while hosted")
    puuiFade(ns, FADE)
    daylightFade(DUI, FADE)
    stub.RunTimers()
    settle(DUI, 3)
    T.eq(stub.Plain(f:GetAlpha()), 0, "fixture: the Target rests faded")
    T.eq(stub.Plain(h:GetAlpha()), 0, "the holder rests with it")
    stub.MouseEnter(h)
    settle(DUI)
    T.eq(stub.Plain(f:GetAlpha()), 1, "the mouse on the holder wakes the Target")
    T.eq(stub.Plain(h:GetAlpha()), 1, "and the holder")
    stub.MouseLeave(h)
    settle(DUI)
    T.eq(stub.Plain(h:GetAlpha()), 0)
    stub.MouseEnter(f)
    settle(DUI)
    T.eq(stub.Plain(f:GetAlpha()), 1)
    T.eq(stub.Plain(h:GetAlpha()), 1, "the mouse on the Target wakes the holder")
    stub.MouseLeave(f)
    for _ = 1, 4 do settle(DUI, DUI.Fade.REPAINT + 1) end
    T.eq(stub.Plain(f:GetAlpha()), 0)
    T.eq(stub.Plain(h:GetAlpha()), 0, "resting repaints keep the pair together")
    noErrors()
end)

T.test("combo fix2 B4: Daylight UI's resting fade no longer reaches the hosted holder; release gives it back", function()
    local DUI, ns = load()
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    local row, f = uf(DUI).combo, host(ns)
    local h = row.holder
    local pieces = uf(DUI).frames.target.pieces
    puuiFade(ns, { mode = "never" })
    daylightFade(DUI, FADE)
    stub.RunTimers()
    for _ = 1, 4 do settle(DUI, DUI.Fade.REPAINT + 1) end
    T.eq(stub.Plain(f:GetAlpha()), 1, "fixture: PenUltimate UI's Target never fades")
    T.eq(stub.Plain(h:GetAlpha()), 1, "the holder stays with it through Daylight UI's resting repaints")
    DUI:Set("UnitFrames", "combo.anchor", "target")
    stub.RunTimers()
    T.eq(count(pieces, h), 1, "attached: back among Daylight UI's target pieces")
    DUI:Set("UnitFrames", "combo.anchor", "free")
    stub.RunTimers()
    T.eq(count(pieces, h), 0, "on its own again: out")
    on(ns, false)
    T.eq(count(pieces, h), 1, "off: back once")
    for _ = 1, 4 do settle(DUI, DUI.Fade.REPAINT + 1) end
    T.eq(stub.Plain(h:GetAlpha()), 0, "Daylight UI's target fade owns it again")
    noErrors()
end)

-- The player's frame scale through its mover.
local function playerScale(ns, s)
    ns.Daylight.Mover.SetPieceScale(ns.Layout.MoverKey(ns.Player.KEY), s)
    stub.RunTimers()
end

-- On screen, how far the row's bottom stands over a line head units over frame's top. The row
-- hangs from frame's top by its anchor's y, in the row's units.
local function screenGap(row, frame, head)
    local p, rel, rp, _, y = row:GetPoint(1)
    T.truthy(p:find("^BOTTOM") and rel == frame and rp:find("^TOP"), "fixture: the row stands on the frame's top")
    return y * row:GetEffectiveScale() - head * frame:GetEffectiveScale()
end

T.test("combo fix2 B5: attached to Player, the player's aura rows clear the row and come back after", function()
    local DUI, ns = load({ w = 5120 })
    withPlayer(ns)
    local P = ns.Player.Production
    local S = ns.PlayerAuras.For(ns.Player.KEY).Set()
    local head0 = S.head
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "player")
    DUI:Set("UnitFrames", "combo.side", "above")
    DUI:Set("UnitFrames", "combo.align", "inner")
    stub.RunTimers()
    local cfg = DUI:GetModule("UnitFrames").db.combo
    local head = math.max(P.Room(), P.RailTop())
    T.truthy(math.abs(S.head - (head + uf(DUI).Combo.Lift(cfg))) < 0.01, "the player's rows start over the pips: " .. S.head)
    local TS = ns.PlayerAuras.For("target").Set()
    local thead = ns.Player.Target.Room()
    T.truthy(math.abs(TS.head - thead) < 0.01, "the Target's rows keep no room for a row on the player")
    DUI:Set("UnitFrames", "combo.anchor", "target")
    stub.RunTimers()
    T.truthy(math.abs(S.head - head0) < 0.01, "moved to the Target: the player's rows come back, " .. S.head)
    DUI:Set("UnitFrames", "combo.anchor", "player")
    stub.RunTimers()
    on(ns, false)
    T.truthy(math.abs(S.head - head0) < 0.01, "off: the player's rows come back")
    noErrors()
end)

T.test("combo fix2 B5: at Player scale 150% and 200% the row clears the player's rail", function()
    local DUI, ns = load({ w = 5120 })
    withPlayer(ns)
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "player")
    DUI:Set("UnitFrames", "combo.side", "above")
    DUI:Set("UnitFrames", "combo.align", "inner")
    stub.RunTimers()
    local row, pf = uf(DUI).combo, ns.Player.Frame().frame
    local P = ns.Player.Production
    for _, s in ipairs({ 1, 1.5, 2 }) do
        playerScale(ns, s)
        T.truthy(math.abs(pf:GetEffectiveScale() / row:GetEffectiveScale() - s) < 1e-6, "fixture: scale " .. s)
        local head = math.max(P.Room(), P.RailTop())
        T.truthy(head > 0, "fixture: a rail above")
        local gap = screenGap(row, pf, head)
        T.truthy(gap >= 4 * row:GetEffectiveScale() - 0.01, s .. ": the row sits over the rail on screen, gap " .. gap)
    end
    noErrors()
end)

T.test("combo fix2 C4: a clearance that raises changes neither frame and fails the layout", function()
    local DUI, ns = load()
    withPlayer(ns)
    on(ns)
    DUI:Set("UnitFrames", "combo.anchor", "player")
    stub.RunTimers()
    local f = host(ns)
    local P = ns.Player.Production
    local room = P.Room
    P.Room = function() P.Room = room; error("combo fix2 C4 room") end
    T.eq(ns.Daylight.Combo.Relayout(), false, "the failure is reported")
    T.isnil(f.tab, "no tab left on PenUltimate UI's Target")
    T.isnil(f.foot, "no foot either")
    T.eq(ns.Daylight.Combo.Relayout(), true, "the retry lays it out")
    T.isnil(f.tab); T.isnil(f.foot)
    stub.errors = {}
end)

T.test("combo readable: no number is drawn on any pip, whatever a saved number setting says", function()
    for _, scale in ipairs({ 0.5333, 0.64 }) do
        local DUI, ns = load({ scale = scale })
        local c = ns.mod.db.combo
        c.label, c.labelColor, c.labelAlpha, c.labelSize, c.track = true, { 1, 0, 0 }, 1, 12, 0.3
        c.plateLabel, c.plateLabelSize = true, 12
        on(ns)
        DUI:Set("UnitFrames", "combo.height", 20)
        stub.RunTimers()
        ns.Combo.Repaint()
        for _, pip in ipairs(uf(DUI).combo.pips) do
            local t = ns.Combo.Pieces()[pip]
            T.isnil(t.label, scale .. ": no number layer")
            T.isnil(t.ink, scale .. ": no number frame")
            for _, r in ipairs({ pip:GetRegions() }) do
                T.truthy(r:GetObjectType() ~= "FontString", scale .. ": no text on the pip")
            end
        end
        noErrors()
    end
end)

T.test("combo fix2 C6: a rail moved up moves the row and the Target's aura rows with it", function()
    local DUI, ns = load({ w = 5120 })
    on(ns)
    DUI:Set("UnitFrames", "combo.side", "above")
    DUI:Set("UnitFrames", "combo.align", "inner")
    stub.RunTimers()
    local row, f = uf(DUI).combo, host(ns)
    local T0 = ns.Player.Target
    local S = ns.PlayerAuras.For("target").Set()
    local cfg = DUI:GetModule("UnitFrames").db.combo
    for _, dy in ipairs({ 10, 20 }) do
        T.truthy(T0.Set("rail.y", dy), "fixture: rail y " .. dy)
        stub.RunTimers()
        local top = T0.RailTop()
        T.truthy(top > T0.Room(), "fixture: the rail stands over the texts at " .. dy)
        T.truthy(math.abs(rowY(row) - (4 + top)) < 0.01, dy .. ": the row over the moved rail, y " .. rowY(row))
        T.truthy(math.abs(S.head - (top + uf(DUI).Combo.Lift(cfg))) < 0.01, dy .. ": the rows over the row, " .. S.head)
    end
    T.eq(select(4, row:GetPoint(1)), (f.cut or 0) + 8, "the player's x offset stays Daylight UI's")
    noErrors()
end)

T.test("combo fix2 C7: the shared size and color rows are marked Daylight UI's and say what else they change", function()
    local _, ns = load()
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(7)
    win = ns.Workspace.Window()
    local labels = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
            if l then labels[l] = c end
        end
    end
    for _, l in ipairs({ "Pip width", "Pip height", "Combo point colors", "Combo point color" }) do
        local c = labels[l .. " (Daylight UI)"]
        T.truthy(c, "marked: " .. l)
        T.truthy(c and type(c.o.desc) == "string" and c.o.desc:find("Daylight UI's setting", 1, true), l .. " says so")
    end
    T.truthy(labels["Combo point color (Daylight UI)"].o.desc:find("nameplate", 1, true), "the color names the nameplate")
    T.truthy(labels["Combo point color (Daylight UI)"].o.desc:find("personal display", 1, true))
    ns.Workspace.Close()
    noErrors()
end)

-- == Readable (owner, 2026-12-18: "the target frame ones are hard to read too"; brief
-- temp/briefs/p2-plate-combo-readable.md) ==

local function luminance(r, g, b)
    local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end

T.test("combo readable: a lit Target pip is mostly pigment and an unlit one stays dark, at 0.64 and 0.5333", function()
    for _, scale in ipairs({ 0.64, 0.5333 }) do
        local DUI, ns = load({ scale = scale })
        on(ns)
        local row = uf(DUI).combo
        stub.comboPoints = 2
        uf(DUI).Combo.Update(row)
        for i, pip in ipairs(row.pips) do
            local t = ns.Combo.Pieces()[pip]
            local px = ns.Geometry.Px(pip, 1)
            local H = pip:GetHeight() / px
            local _, _, _, _, y0 = pip.bar:GetPoint(1)
            local _, _, _, _, y1 = pip.bar:GetPoint(2)
            local track = (y1 - y0) / px
            local what = scale .. " pip " .. i .. ": "
            T.truthy(track >= 3 - 1e-6, what .. "the fill is " .. track .. " px tall")
            T.truthy(track / H >= 0.5, what .. "the fill takes " .. track / H .. " of the pip's height")
            local lo = pip.bar:GetMinMaxValues()
            if i <= 2 then
                T.truthy(pip.bar.__value >= i, what .. "fixture: lit")
            else
                T.truthy(pip.bar.__value <= lo, what .. "unlit: Daylight UI's fill is empty")
            end
            local hr, hg, hb = t.housing:GetVertexColor()
            local c = pip.color
            local la, lb = luminance(hr, hg, hb), luminance(c[1], c[2], c[3])
            local ratio = (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
            T.truthy(ratio >= 3, what .. "pigment against the housing " .. ratio .. ":1 (WCAG non-text)")
        end
        stub.comboPoints = nil
        noErrors()
    end
end)

T.test("combo readable: each row's tab section runs width, height, spacing, X, Y, then the fill and the housing", function()
    local _, ns = load()
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(7)
    win = ns.Workspace.Window()
    local order = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
            if l then order[#order + 1] = l end
        end
    end
    local function runs(list, what, from)
        local at = {}
        for i = from, #order do at[order[i]] = at[order[i]] or i end
        local last = 0
        for _, l in ipairs(list) do
            T.truthy(at[l], what .. " has " .. l .. " in " .. table.concat(order, " | "))
            if at[l] then
                T.truthy(at[l] > last, what .. ": " .. l .. " comes after the one before")
                last = at[l]
            end
        end
    end
    local plate
    for i, l in ipairs(order) do if l == "Show combo points" then plate = i end end
    T.truthy(plate, "fixture: the nameplate section")
    runs({ "Pip width (Daylight UI)", "Pip height (Daylight UI)", "Combo point spacing (Daylight UI)",
        "Combo points left / right (Daylight UI)", "Combo points up / down (Daylight UI)",
        "Combo point color (Daylight UI)", "Fill height (% of the pip)", "Fill opacity (%)",
        "Housing color", "Edge color", "Shadow color" }, "the Target", 1)
    runs({ "Row width (%)", "Height", "Spacing", "Plate X (px)", "Plate Y (px)", "Color",
        "Plate fill height (% of the pip)", "Plate fill opacity (%)", "Plate housing color", "Plate edge color",
        "Plate shadow color" }, "the nameplate", plate)
    for _, l in ipairs(order) do T.falsy(l:find("Number", 1, true), "no number control: " .. l) end
    ns.Workspace.Close()
    noErrors()
end)
