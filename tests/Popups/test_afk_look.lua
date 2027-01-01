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
    T.truthy(form.root:IsVisible())
    T.truthy(form.art.figure.file:find("PALADIN"))
    for _, k in ipairs(THEIRS) do T.falsy(screen()[k]:IsVisible(), k) end
    T.eq(form.texts.name:GetText(), "Pinno")
    T.truthy(form.texts.tag:GetText():find("0:00", 1, true))
    noErrors()
end)

T.test("afk page: the clock is in gold comic letters on a white cloud with the class's dots, holds still, and keeps to its room", function()
    local w, L = load()
    away(w, true)
    local view = L.Live()
    local clock, cloud = view.form.bursts.Clock, w.ns.Media.COMIC.pow.cloud
    T.eq(clock.fs:GetText(), view.said.clock)
    T.rgb({ clock.fs:GetTextColor() }, w.ns.Style.Hex("ffc21f"))
    T.eq(clock.art[2]:GetTexture(), cloud.file)
    T.rgb({ clock.art[2]:GetVertexColor() }, w.ns.Style.COMIC.white)
    T.eq(next(clock.moves), nil, "no movement of its own")

    -- The stub's own measure is the same at any size.

    stub.measure = function(fs) return 0.5 * #fs:GetText() * select(2, fs:GetFont()) end
    table.insert(stub.onReset, function() stub.measure = nil end)
    local size = select(2, clock.fs:GetFont())
    view.said.clock = "12:59:59 PM and more"
    view:Say(view.said)
    T.eq(clock.fs:GetText(), "12:59:59 PM and more")
    T.truthy(select(2, clock.fs:GetFont()) < size, "a long one is smaller")
    noErrors()
end)

T.test("afk page: the class word reads on its strip in every class color", function()
    local hidden = require("hidden_world")
    local w, L = load()
    hidden.Colors()
    away(w, true)
    local S, view = w.ns.Style, L.Live()
    local strip = view:color("Level")
    for token in pairs(hidden.COLORS) do
        view.said.sub = "Level 30 " .. S.TextCode(S.ClassColor(token), token)
        view:Draw(view.said, token, view.w, view.h, 0, 0)
        local words = view.form.texts.sub:GetText()
        local code, name = words:match("|cff(%x%x%x%x%x%x)(.-)|r")
        T.eq(name, token)
        T.truthy(S.Contrast(S.Hex(code), strip) >= S.TEXT_READS, token .. " " .. code)
    end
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

T.test("afk page: its switch is its one setting, and values from before are left out", function()
    local w, L = load()
    T.eq(next(w.ns.DEFAULTS.afk), "enabled")
    T.eq(next(w.ns.DEFAULTS.afk, "enabled"), nil)
    w.ns.Daylight.SetOwn("afk.form", "strip")
    w.ns.Daylight.SetOwn("afk.PanelColor", { 0, 1, 0 })
    away(w, true)
    T.truthy(L.Live().form.art.figure:IsVisible(), "the splash page's figure")
    local color = L.Live():color("Panel")
    T.falsy(color[1] == 0 and color[2] == 1 and color[3] == 0, "the class's color")
    noErrors()
end)

local COIN = "|TInterface\\AddOns\\DaylightUI\\Media\\coin-%s.png:0:0:0:0:64:64:-4:60:0:64|t"

T.test("afk page: a fact's number goes on the burst, and a number it begins with leaves the tag", function()
    local _, L = load()
    local gold, silver = COIN:format("gold"), COIN:format("silver")
    local money = "You carry 1,234" .. gold .. " 5" .. silver .. "."
    local earned = "+12" .. silver .. " since you logged in. Nice."
    for _, c in ipairs({
        { "412 quests done. That's a lot of boar livers.", "412", "quests done. That's a lot of boar livers." },
        { "2d 20h played. That's 2 whole days in Azeroth.", "2d 20h", "played. That's 2 whole days in Azeroth." },
        { "3h 5min gespielt. Gerade erst angefangen.", "3h 5min", "gespielt. Gerade erst angefangen." },
        { "12,345 XP to level 24. You've got this.", "12,345", "XP to level 24. You've got this." },
        { "4\194\160123 missions.", "4 123", "missions." },
        { "Level 60. Now it's all about the gear.", "60" },
        { "Mining 150 / 300. 150 more to go.", "150" },
        { "Epic mount fund: 45%. Keep saving!", "45%" },
        { "It's 02:13. Just one more quest?", "02:13" },
        { money, "1,234" .. (GOLD_AMOUNT_SYMBOL or "") },
        { earned, "+12" .. (SILVER_AMOUNT_SYMBOL or "") },
        { "Fully rested. Go spend it!", nil },
        { "\229\183\178\230\184\184\230\136\1432\229\164\16920\229\176\143\230\151\182\227\128\130", nil },
    }) do
        local number, rest = L.Number(c[1])
        T.eq(number, c[2], c[1])
        T.eq(rest, c[3] or c[1])
    end
    noErrors()
end)

T.test("afk page: the fact's burst shows with a number only, and the tag and its words fade with it", function()
    local w, L = load()
    away(w, true)
    local view = L.Live()
    local said, form = view.said, view.form
    said.head, said.number, said.fact, said.shown = "Quests", "412", "quests done.", 0.5
    view:Say(said)
    local burst = form.bursts.Fact
    T.truthy(burst.art[2]:IsVisible())
    T.eq(burst.fs:GetText(), "412")
    T.eq(form.texts.fact:GetText(), "quests done.")
    T.eq(form.words:GetAlpha(), 0.5)
    T.eq(burst.front:GetParent(), form.words)
    T.eq(form.cards.Fact.host, form.words)
    local left = select(4, form.cards.Fact.box:GetPoint(1))
    said.number, said.fact = nil, "Fully rested."
    view:Say(said)
    T.falsy(burst.art[2]:IsVisible())
    T.eq(burst.fs:GetText() or "", "")
    T.truthy(select(4, form.cards.Fact.box:GetPoint(1)) < left, "the tag has the burst's room")
    noErrors()
end)
