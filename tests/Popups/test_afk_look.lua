local stub = require("stub")
local W = require("banner_world")

-- Daylight UI's AFK screen as a comic page (AfkLook.lua), on Daylight UI's real screen.

local function load(o)
    local w = W.load(o)
    stub.secure = true
    return w, w.ns.AfkLook
end

local function away(w, on, settle)
    stub.units.player.afk = on
    stub.FireEvent("PLAYER_FLAGS_CHANGED", "player")
    if settle ~= false then w:settle() end
end

local function screen() return _G.DaylightUIAfkScreen end
local function step(L, dt) stub.RunOnUpdate(L.Live().host, dt) end
local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end
local THEIRS = { "dim", "model", "panel", "hint" }

T.test("afk page: going away shows the splash page, and none of Daylight UI's pieces", function()
    local w, L = load()
    T.falsy(L.Live(), "nothing is made before it shows")
    away(w, true)
    local form = L.Live().form
    T.eq(L.Live().id, "splash")
    T.eq(L.Live().forms.strip, nil, "the other form's art is not loaded")
    T.truthy(form.root:IsVisible())
    T.truthy(form.art.figure.file:find("PALADIN"))
    for _, k in ipairs(THEIRS) do T.falsy(screen()[k]:IsVisible(), k) end
    T.eq(form.texts.name:GetText(), "Pinno")
    T.truthy(form.texts.tag:GetText():find("0:00", 1, true))
    noErrors()
end)

T.test("afk page: each piece slides in after the one before, none in one step", function()
    local w, L = load()
    away(w, true, false)
    local F = L.Live().form.frames
    for k, f in pairs(F) do if k ~= "Dim" then T.eq(f:GetAlpha(), 0, k .. " starts out of sight") end end
    T.eq(L.Live().host:GetAlpha(), 0)
    w:settle()
    local first, last = nil, 0
    local was = {}
    for i = 1, 80 do
        step(L, 1 / 60)
        for k, f in pairs(F) do
            local a = f:GetAlpha()
            if k ~= "Dim" then T.truthy(a - (was[k] or 0) < 0.25, k .. " jumps") end
            if a > 0 and k ~= "Dim" and not first then first = k end
            if a == 1 then last = i end
            was[k] = a
        end
    end
    T.eq(first, "Panel")
    for k, f in pairs(F) do T.eq(f:GetAlpha(), 1, k) end
    noErrors()
end)

T.test("afk page: it leaves with Daylight UI's screen, as one picture", function()
    local w, L = load()
    away(w, true)
    for _ = 1, 120 do step(L, 1 / 60) end
    away(w, false, false)
    local d = w.DUI.Motion.Driver()
    stub.RunOnUpdate(d, 0.1)
    step(L, 0.1)
    local a = L.Live().host:GetAlpha()
    T.truthy(a > 0 and a < 1, "the whole page fades: " .. a)
    T.eq(L.Live().form.frames.Name:GetAlpha(), 1, "its pieces do not")
    w:settle()
    T.falsy(screen():IsShown())
    T.eq(UIParent.__alpha, 1)
    noErrors()
end)

T.test("afk page: called back while it leaves, it goes on from there", function()
    local w, L = load()
    away(w, true)
    for _ = 1, 120 do step(L, 1 / 60) end
    away(w, false, false)
    stub.RunOnUpdate(w.DUI.Motion.Driver(), 0.05)
    away(w, true, false)
    T.eq(L.Live().form.frames.Name:GetAlpha(), 1)
    w:settle()
    noErrors()
end)

T.test("afk page: a fight ends it at once", function()
    local w, L = load()
    away(w, true)
    stub.EnterCombat()
    T.falsy(L.Live().host:IsVisible())
    T.eq(UIParent.__alpha, 1)
    noErrors()
end)

T.test("afk page: the times count on", function()
    local w, L = load()
    away(w, true)
    stub.Advance(65)
    stub.RunOnUpdate(screen(), 1)
    T.truthy(L.Live().form.texts.tag:GetText():find("1:05", 1, true))
    noErrors()
end)

T.test("afk page: the strip is the player's choice, live too", function()
    local w, L = load({ class = "ROGUE" })
    w.ns.Daylight.SetOwn("afk.form", "strip")
    away(w, true)
    local v = L.Live()
    T.eq(v.id, "strip")
    T.eq(v.forms.splash, nil)
    T.truthy(v.form.art.eyes.file:find("ROGUE"))
    w.ns.Daylight.SetOwn("afk.form", "splash")
    T.eq(v.id, "splash")
    T.falsy(v.forms.strip.root:IsShown())
    noErrors()
end)

T.test("afk page: off gives Daylight UI's screen back as it was", function()
    local w, L = load()
    w.ns.Daylight.SetOwn("afk.enabled", false)
    away(w, true)
    T.falsy(L.Live())
    local s = screen()
    local levels = { s.model:GetFrameLevel(), s.panel:GetFrameLevel() }
    for _, key in ipairs({ "afk.enabled", "enabled" }) do
        w.ns.Daylight.SetOwn("afk.enabled", true)
        T.falsy(s.panel:IsVisible())
        w.ns.Daylight.SetOwn(key, false)
        w:settle()
        for _, k in ipairs(THEIRS) do
            T.eq(s[k]:GetParent(), s, k)
            T.truthy(s[k]:IsVisible(), k)
        end
        T.eq(s.model:GetFrameLevel(), levels[1])
        T.eq(s.panel:GetFrameLevel(), levels[2])
        T.falsy(L.Live().host:IsShown())
        w.ns.Daylight.SetOwn("enabled", true)
    end
    noErrors()
end)

T.test("afk page: with motion off it is all there at once", function()
    local w, L = load()
    w.DUI:Set("general", "motion", false)
    away(w, true)
    for k, f in pairs(L.Live().form.frames) do T.eq(f:GetAlpha(), 1, k) end
    noErrors()
end)

T.test("afk page: moved in unlock mode, its words follow", function()
    local w, L = load()
    away(w, true)
    local x = L.Live().x
    away(w, false)
    local stage = _G.DaylightUIAfkStage
    local left = stage:GetLeft()
    if left then
        function stage:GetLeft() return left + 100 end
        away(w, true)
        T.truthy(L.Live().x > x)
    end
    noErrors()
end)

T.test("afk page: the strip's picture has a leaning line at each end that is not the screen's side", function()
    local w, L = load({ class = "ROGUE" })
    w.ns.Daylight.SetOwn("afk.form", "strip")
    local v = L.New(CreateFrame("Frame", nil, UIParent))
    local said = { name = "Pinno", sub = "", rows = {}, hint = "", away = "0:00", clock = "1:00", shown = 1 }
    for _, c in ipairs({ { 2560, false }, { 5120, true }, { 3440, false }, { 5120, true } }) do
        v:Draw(said, "ROGUE", c[1], 1440, 0, 0)
        local art = v.form.art
        T.truthy(art.bar:IsShown() and art.barEdge:IsShown())
        for _, key in ipairs({ "start", "startEdge" }) do
            T.eq(art[key] ~= nil and art[key]:IsShown(), c[2], key .. " at " .. c[1])
        end
    end
    noErrors()
end)
