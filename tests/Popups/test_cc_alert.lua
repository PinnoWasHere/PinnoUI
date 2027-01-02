local stub = require("stub")
local Trap = require("secret_trap")
require("former_look").Use()

-- The crowd control alert on PenUltimate UI's card (Banners.lua, "cc"; docs/tasks/text-banners.yaml), on Daylight UI's real alert.

local function load(o)
    o = o or {}
    local LW, game = require("locworld"), nil
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, before = function()
        stub.SetUnits({ player = { name = "Me", class = "ROGUE", friend = true } })
        game = LW.Install()
        if o.before then o.before() end
    end })
    stub.RunTimers()
    stub.RunDrivers()
    game.GetRect = function() return 800, 500, 256, 58 end
    return DUI, ns, stub.skins.CcAlert, game, LW
end

local function partOf(ns, f)
    for _, p in ipairs(ns.Banners.Parts("cc") or {}) do if p.frame == f then return p end end
end

local function rgb(t) return { t:GetVertexColor() } end

local function same(got, want, what) for i = 1, 3 do T.near(got[i], want[i], 1e-3, what .. ": color " .. i) end end

-- That alert f is on PenUltimate UI's card, with nothing of Daylight UI's own left on it. Its part.
local function ours(DUI, ns, f, what)
    local p = partOf(ns, f)
    T.truthy(p and p.on, what .. ": dressed")
    T.truthy(p.shapes.Card.frame:IsShown(), what .. ": the card")
    T.eq(f.bar:GetAlpha(), 0, what .. ": Daylight UI's bar")
    T.falsy(DUI.Style.GetShell(f.art):IsShown(), what .. ": Daylight UI's border")
    T.truthy(p.alert.ring.ink.on and p.alert.ring.white.on, what .. ": the icon's lines")
    return p
end

T.test("cc alert: the alert, its fading copy and its test sample are on the card", function()
    local DUI, ns, Alert, game, LW = load()
    LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
    local p = ours(DUI, ns, Alert.frame, "the alert")
    T.eq(Alert.frame.name:GetText(), "Stunned")
    T.truthy(p.alert.fill:IsShown())
    T.eq(p.alert.fill.__timer[1][1], "d", "the client's own duration runs it")
    T.eq(p.alert.fill.__timer[3], Enum.StatusBarTimerDirection.RemainingTime)
    DUI.SetTestMode(true)
    ours(DUI, ns, Alert.sample, "the sample")
    T.near(partOf(ns, Alert.sample).alert.fill:GetValue(), Alert.SAMPLE_FILL, 1e-6)
    DUI.SetTestMode(false)
    stub.RunOnUpdate(Alert.frame, 0.016)
    game:Hide()
    T.truthy(Alert.ghost and Alert.ghost:IsShown())
    local g = ours(DUI, ns, Alert.ghost, "the copy")
    T.eq(g.alert.fill.__timer[1][1], "d", "it goes on from where the alert was")
    T.eq(Alert.ghost.time:GetText(), "4.2")
    T.truthy(Alert.ghost.time:IsShown())
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("cc alert: an effect with no end fills the card, and the next one runs again", function()
    local _, ns, Alert, game, LW = load()
    LW.Land(game, "Interrupted", 135860, nil, 1)
    local p = partOf(ns, Alert.frame)
    T.falsy(p.alert.fill:IsShown())
    same(rgb(p.shapes.Card.card.fill), p.v.Bar.color, "the card")
    game:Hide()
    LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
    T.truthy(p.alert.fill:IsShown())
    same(rgb(p.shapes.Card.card.fill), p.v.Card.color, "the card under the bar")
end)

T.test("cc alert: what stops only casting has its own color", function()
    local _, ns, Alert, game, LW = load()
    local kind = "STUN"
    local ask = _G.C_LossOfControl.GetActiveLossOfControlData
    _G.C_LossOfControl.GetActiveLossOfControlData = function(i)
        local d = ask(i)
        if d then d.locType = kind end
        return d
    end
    local p = partOf(ns, Alert.frame)
    for _, k in ipairs({ { "STUN", "Bar" }, { "SILENCE", "Quiet" }, { "SCHOOL_INTERRUPT", "Quiet" }, { "ROOT", "Bar" } }) do
        kind = k[1]
        LW.Land(game, k[1], 135860, "4.2", 2, { "d" })
        same({ p.alert.fill:GetStatusBarColor() }, p.v[k[2]].color, k[1])
        game:Hide()
    end
end)

-- The group on f whose animation of kind plays now.
local function playing(f, kind)
    for _, g in ipairs({ f:GetAnimationGroups() }) do
        for _, a in ipairs(g:IsPlaying() and g.__anims or {}) do if a:GetObjectType() == kind then return g end end
    end
end

T.test("cc alert: it slams in, and a new effect over it does not start it again", function()
    stub.timeAnimations = true
    local _, ns, Alert, game, LW = load()
    LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
    T.eq(stub.AnimatedAlpha(Alert.frame), 0, "from nothing")
    local g = playing(Alert.frame, "Scale")
    T.eq((g.grow:GetScaleFrom()), ns.Style.MOVES.alert.from, "larger than it is")
    g:Stop()
    stub.FireEvent("LOSS_OF_CONTROL_ADDED", "player", 1)
    T.falsy(playing(Alert.frame, "Scale"), "still whole")
    game:Hide()
    LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
    T.truthy(playing(Alert.frame, "Scale"), "the next one slams in again")
    stub.timeAnimations = nil
    T.truthy(partOf(ns, Alert.frame).on)
end)

T.test("cc alert: only one that is known to be broken early is cut in two", function()
    stub.timeAnimations = true
    local clock, now = GetTime, 100
    for _, c in ipairs({ { left = 4.2, wait = 1, cut = true }, { left = 4.2, wait = 4.2 }, { left = 4.2, wait = 4.1 }, { wait = 1 }, { left = 4.2, wait = 1, dead = true } }) do
        local dead = false
        local _, ns, Alert, game, LW = load({ before = function() UnitIsDeadOrGhost = function() return dead end end })
        local ask = C_LossOfControl.GetActiveLossOfControlData
        C_LossOfControl.GetActiveLossOfControlData = function(i)
            local d = ask(i)
            if d then d.timeRemaining = c.left end
            return d
        end
        local what = tostring(c.left) .. " s left, gone after " .. c.wait .. (c.dead and ", dead" or "")
        GetTime = function() return now end
        LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
        now = now + c.wait
        dead = c.dead or false
        game:Hide()
        T.eq(ns.AlertMoves.Broken(), c.cut or false, what)
        T.eq(Alert.ghost:IsShown(), not c.cut, what .. ": the copy that goes flat")
        if not c.cut then T.truthy(playing(Alert.ghost, "Scale"), what .. ": goes flat") end
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
        GetTime = clock
    end
    stub.timeAnimations = nil
end)

T.test("cc alert: off gives Daylight UI's alert back, the banner's own switch, the page's and PenUltimate UI's", function()
    for _, key in ipairs({ "banners.ccOn", "banners.enabled", "enabled" }) do
        local DUI, ns, Alert, game, LW = load()
        LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
        ns.Daylight.SetOwn(key, false)
        local f, S = Alert.frame, DUI.Style
        T.falsy(partOf(ns, f).shapes.Card.frame:IsShown(), key)
        T.falsy(partOf(ns, f).alert.ring.ink.on, key)
        T.eq(f.bar:GetAlpha(), 1, key)
        T.eq(f:GetAlpha(), 1, key)
        T.truthy(S.GetShell(f.art):IsShown(), key)
        T.near(f.art:GetWidth(), DUI.Pixel.Snap(f, Alert.ICON), 1e-6, key)
        T.near((f.icon:GetTexCoord()), S.ICON_CROP[1], 1e-6, key)
        T.eq(select(2, f.name:GetPoint(1)), f.art, key .. ": the name by the icon")
        T.eq(f.name:GetNumPoints(), 1, key)
        ns.Daylight.SetOwn(key, true)
        ours(DUI, ns, f, key .. ", on again")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end
end)

T.test("cc alert: Daylight UI laying it out again leaves it on the card", function()
    local DUI, ns, Alert = load()
    DUI:Set("general", "borderPx", 6)
    stub.RunTimers()
    ours(DUI, ns, Alert.frame, "after it")
end)

T.test("cc alert: the windows' look leaves its icon alone", function()
    local DUI, ns, Alert = load()
    ns.Daylight.SetOwn("windows.enabled", true)
    local s = DUI.Style.GetShell(Alert.frame.art)
    T.eq(ns.Shells.Why(s).id, "ccalert")
    T.falsy(ns.Shells.On(s))
end)

T.test("cc alert: the page's sizes, opacities and colors are on the alert and its preview alike", function()
    local _, ns, Alert, game, LW = load()
    LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
    for key, v in pairs({ ccIconSize = 40, ccBarHeight = 26, ccBarWidth = 240, ccNameSize = 30, ccTimeSize = 18, ccBarColor = { 0.1, 0.6, 0.9 }, ccCardAlpha = 0.5, ccBarAlpha = 0.7, ccTimeColor = { 1, 0, 0 } }) do
        T.truthy(ns.Daylight.SetOwn("banners." .. key, v), key)
    end
    local live = partOf(ns, Alert.frame)
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(1, 1)
    host:SetPoint("CENTER")
    local sample = ns.Daylight.Banners.Sample("cc", host)[1]
    ns.Banners.PaintSample(sample)
    for name, p in pairs({ live = live, sample = sample }) do
        same({ p.alert.fill:GetStatusBarColor() }, { 0.1, 0.6, 0.9 }, name)
        T.near(select(4, p.alert.fill:GetStatusBarColor()), 0.7, 1e-6, name)
        T.near(select(4, p.shapes.Card.card.fill:GetVertexColor()), 0.5, 1e-6, name)
        same({ p.texts.Time:GetTextColor() }, { 1, 0, 0 }, name)
        T.near(select(2, p.texts.Name:GetFont()), 30, 0.3, name)
        T.near(select(2, p.texts.Time:GetFont()), 18, 0.3, name)
    end
    T.eq(sample.shapes.Card.W, live.shapes.Card.W)
    T.eq(sample.shapes.Card.H, live.shapes.Card.H)
    T.near(sample.alert.art:GetWidth(), live.alert.art:GetWidth(), 1e-6)
end)

T.test("cc alert: the icon, the bar's height and its width each change alone, and the text sizes change only the texts", function()
    local _, ns, Alert, game, LW = load()
    LW.Land(game, "Stunned", 135860, "4.2", 2, { "d" })
    local p, u = partOf(ns, Alert.frame), ns.Geometry.Px(Alert.frame, 1)
    local function sizes()
        local c = p.shapes.Card
        return { ccIconSize = p.alert.art:GetWidth(), ccBarHeight = c.frame:GetHeight(), ccBarWidth = c.frame:GetWidth(),
            ccNameSize = select(2, p.texts.Name:GetFont()), ccTimeSize = select(2, p.texts.Time:GetFont()) }
    end
    local rest = sizes()
    for key, v in pairs({ ccIconSize = 60, ccBarHeight = 40, ccBarWidth = 320, ccNameSize = 30, ccTimeSize = 26 }) do
        T.near(rest[key], ns.DEFAULTS.banners[key], 2 * u, key .. " as shipped")
        ns.Daylight.SetOwn("banners." .. key, v)
        for k, now in pairs(sizes()) do T.near(now, k == key and v or rest[k], k == key and u or 1e-6, key .. " set: " .. k) end
        ns.Daylight.SetOwn("banners." .. key, ns.DEFAULTS.banners[key])
    end
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("cc alert: a secret name, icon and time are never read", function()
    Trap.with({ "Daylight.lua", "Popups/Banners.lua", "Windows/Shells.lua" }, function()
        local DUI, ns, Alert, game, LW = load()
        local S = stub.Secret
        LW.Land(game, S("Stunned"), S(135860), S("4.2"), 2, { "d" })
        stub.RunOnUpdate(Alert.frame, 0.016)
        same({ partOf(ns, Alert.frame).alert.fill:GetStatusBarColor() }, partOf(ns, Alert.frame).v.Bar.color, "an unknown kind")
        ns.Daylight.SetOwn("banners.ccNameSize", 26)
        game:Hide()
        ours(DUI, ns, Alert.ghost, "the copy")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
        T.eq(stub.secretArgErrors or 0, 0)
    end)
    T.eq(table.concat(Trap.raised, "\n"), "", "secret reads")
end)
