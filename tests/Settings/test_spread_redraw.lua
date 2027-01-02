local F = require("first_login")
local H = require("pu_harness")
local stub = require("stub")
local Stand = require("stand_world")

-- The redraw for a color, border, gradient or texture is spread over frames (Daylight.lua, "A redraw over several frames").

local function settle() for _ = 1, 4 do stub.RunTimers() end end

-- Runs one frame of the redraw's own driver. False once it rests.
local function frame()
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.ours and d.src:find("Daylight.lua", 1, true) then
            stub.RunOnUpdate(d.frame, 0.02)
            return true
        end
    end
    return false
end

-- order lists who heard of a redraw. Each call takes the whole slice, so one runs a frame after Daylight UI's own painting.
local function world(on)
    local DUI, ns = F.login()
    ns.mod.db.enabled = on ~= false
    settle()
    local order, now = {}, 0
    local function hears(name) return function() order[#order + 1] = name end end
    DUI.On("RepaintCore", hears("core"))
    for _, name in ipairs({ "Alpha", "Beta" }) do
        local m = DUI:RegisterModule(name, { OnStyleChanged = hears(name) })
        m.enabled = true
    end
    DUI.On("StyleChanged", hears("listener"))
    local clock = debugprofilestop
    _G.debugprofilestop = function() now = now + 100 return now end
    ns.Daylight.REDRAW_SLICE, ns.Daylight.HIDDEN_SLICE, ns.Daylight.FIRST_SLICE = 8, 8, 0
    local function set(path, value)
        for i = #order, 1, -1 do order[i] = nil end
        DUI:Set("general", path, value)
        settle()
    end
    return DUI, ns, set, order, function() _G.debugprofilestop = clock end
end

local function words(order) return table.concat(order, " ") end

local function with(on, body)
    local DUI, ns, set, order, back = world(on)
    local ok, err = pcall(body, DUI, ns, set, order)
    back()
    if not ok then error(err, 0) end
end

local function finish() for _ = 1, 5000 do if not frame() then return end end error("the redraw never ends") end

T.test("a border color paints Daylight UI's own part at once, then the rest a frame at a time in Daylight UI's order, then rests", function()
    with(true, function(_, ns, set, order)
        set("borderCustom", { 0.1, 0.2, 0.3 })
        T.eq(words(order), "core")
        T.eq(ns.Daylight.RedrawLeft(), true)
        T.truthy(frame())
        T.truthy(#order <= 2, "one call a frame")
        finish()
        T.eq(words(order), "core Alpha Beta listener")
        T.eq(ns.Daylight.RedrawLeft(), false)
        T.falsy(frame(), "nothing runs at rest")
    end)
end)

T.test("a second change starts the redraw over, and each is told once in the end", function()
    with(true, function(_, _, set, order)
        set("shadowAlpha", 0.5)
        set("shadowAlpha", 0.6)
        finish()
        T.eq(words(order), "core Alpha Beta listener")
    end)
end)

T.test("a redraw no setting asked for, or one beside a setting, paints everything at once", function()
    with(true, function(DUI, _, set, order)
        DUI:Set("general", "borderAlpha", 0.5)
        DUI.NotifyStyleChanged()
        set("borderAlpha", 0.6)
        T.eq(words(order), "core Alpha Beta listener")
        T.falsy(frame())
    end)
end)

T.test("a font and the scales spread their redraw, and the UI scale is on the screen at once", function()
    with(true, function(DUI, _, set, order)
        for path, value in pairs({ fontScale = 1.1, scale = 1.1 }) do
            set(path, value)
            T.eq(words(order), "core", path)
            finish()
            T.eq(words(order), "core Alpha Beta listener", path)
        end
        for i = #order, 1, -1 do order[i] = nil end
        DUI.Pixel.SetUIScale(0.77)
        T.near(UIParent:GetScale(), 0.77, 0.001)
        settle()
        T.eq(words(order), "core", "UI scale")
        finish()
        T.eq(words(order), "core Alpha Beta listener", "UI scale")
    end)
end)

T.test("borders over the first frame's time come after the modules, but for those a module laid out itself", function()
    with(true, function(DUI, ns, set)
        local S, laid, heard = DUI.Style, {}, nil
        local one, two = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
        for _, f in ipairs({ one, two }) do
            f:SetSize(50, 50)
            S.Shell(f, {})
            laid[S.GetShell(f)] = 0
        end
        hooksecurefunc(S, "LayoutShell", function(shell) if laid[shell] then laid[shell] = laid[shell] + 1 end end)
        local m = DUI:RegisterModule("Gamma", { OnStyleChanged = function()
            heard = laid[S.GetShell(two)]
            S.LayoutShell(S.GetShell(one))
        end })
        m.enabled = true
        set("borderPx", 4)
        T.eq(laid[S.GetShell(two)], 0, "no time for it in the first frame")
        finish()
        T.eq(heard, 0, "after the modules")
        T.eq(laid[S.GetShell(one)], 1, "the module's own is not laid out again")
        T.eq(laid[S.GetShell(two)], 1)
        ns.Daylight.FIRST_SLICE = math.huge
        set("borderPx", 5)
        T.eq(laid[S.GetShell(two)], 2, "at once with time for it")
        finish()
        T.eq(laid[S.GetShell(two)], 2, "once")
    end)
end)

T.test("the chat is laid out before the hidden parts, which come before the listeners", function()
    with(true, function(DUI, ns, set, order)
        local Chat = {}
        local get = DUI.GetModule
        DUI.GetModule = function(self, name)
            if name == "Chat" then return { enabled = true, ns = { Chat = Chat } } end
            return get(self, name)
        end
        Chat.Layout = function() order[#order + 1] = "chat" end
        set("borderPx", 4)
        ns.Daylight.Late(function() order[#order + 1] = "hidden" end)
        finish()
        DUI.GetModule = get
        T.eq(words(order), "core Alpha Beta chat hidden listener")
    end)
end)

T.test("a slider let go spreads its redraw", function()
    with(true, function(DUI, _, set, order)
        DUI.Options.sliderHeld = true
        set("windowAlpha", 0.5)
        set("windowAlpha", 0.6)
        T.eq(words(order), "", "held")
        DUI.Options.sliderHeld = false
        DUI.FlushHeldStyle()
        settle()
        T.eq(words(order), "core")
        finish()
        T.eq(words(order), "core Alpha Beta listener")
    end)
end)

T.test("a fight that starts halfway stops it, and it goes on after the fight", function()
    with(true, function(_, ns, set, order)
        set("borderAlpha", 0.5)
        stub.EnterCombat()
        frame()
        T.eq(words(order), "core")
        T.falsy(frame(), "nothing runs in the fight")
        stub.LeaveCombat()
        T.eq(ns.Daylight.RedrawLeft(), true)
        finish()
        T.eq(words(order), "core Alpha Beta listener")
    end)
end)

T.test("an error in one part is reported as ever and the others still run", function()
    with(true, function(DUI, _, set, order)
        local before = #stub.errors
        DUI:GetModule("Alpha").OnStyleChanged = function() error("broken") end
        set("borderAlpha", 0.5)
        finish()
        T.eq(words(order), "core Beta listener")
        T.eq(#stub.errors - before, 1)
        for i = #stub.errors, before + 1, -1 do stub.errors[i] = nil end
    end)
end)

-- Each unit frame layout from here on, in order.
local function layouts(DUI)
    local UF, seen = DUI:GetModule("UnitFrames").ns.UF, {}
    hooksecurefunc(UF, "Layout", function(f, cfg) seen[#seen + 1] = { f = f, shown = f:IsVisible() and true or false, cfg = cfg } end)
    return seen
end

T.test("the unit frames are laid out over several frames, each once, those on screen before hidden ones", function()
    with(true, function(DUI, _, set)
        local m, seen = DUI:GetModule("UnitFrames").ns, layouts(DUI)
        DUI.NotifyStyleChanged()
        settle()
        local times = {}
        for _, e in ipairs(seen) do times[e.f] = (times[e.f] or 0) + 1 end
        for i = #seen, 1, -1 do seen[i] = nil end
        set("borderAlpha", 0.5)
        local own, frames, last, hiddenOne = {}, 0, 0, false
        while frame() do
            if #seen > last then frames, last = frames + 1, #seen end
        end
        for _, f in pairs(m.frames) do own[f] = true end
        T.truthy(frames >= 3, "several frames")
        for _, e in ipairs(seen) do
            times[e.f] = (times[e.f] or 0) - 1
            if own[e.f] then
                T.falsy(hiddenOne and e.shown, "a frame on screen after a hidden one")
                hiddenOne = hiddenOne or not e.shown
            end
        end
        for _, n in pairs(times) do T.eq(n, 0, "as often as in Daylight UI's own redraw") end
        T.truthy(hiddenOne, "the test has a hidden frame")
    end)
end)

T.test("the action bars' key texts are written after every button is dressed", function()
    with(true, function(DUI, _, set)
        local m, seen = DUI:GetModule("ActionBars").ns, {}
        hooksecurefunc(m.Skin, "Apply", function() seen[#seen + 1] = "skin" end)
        hooksecurefunc(m.Keys, "UpdateText", function() seen[#seen + 1] = "keys" end)
        set("borderAlpha", 0.5)
        finish()
        T.truthy(#seen > 12)
        T.eq(seen[#seen], "keys")
    end)
end)

T.test("a unit frame setting changed halfway wins over the parts still to come", function()
    with(true, function(DUI, ns, set)
        local m, seen = DUI:GetModule("UnitFrames").ns, layouts(DUI)
        set("borderAlpha", 0.5)
        repeat frame() until #seen > 0 or not ns.Daylight.RedrawLeft()
        T.eq(ns.Daylight.RedrawLeft(), true)
        DUI:Set("UnitFrames", "player.width", 333)
        settle()
        finish()
        local cfg
        for _, e in ipairs(seen) do if e.f == m.frames.player then cfg = e.cfg end end
        T.eq(cfg.width, 333)
    end)
end)

T.test("what is off the screen waits for the end of a redraw, is kept by the next one, and waits out a fight", function()
    with(true, function(_, ns, set, order)
        local n = 0
        local function late() n = n + 1 end
        ns.Daylight.Late(late)
        T.eq(n, 1, "at once without a redraw")
        set("borderAlpha", 0.5)
        ns.Daylight.Late(late)
        T.eq(n, 1, "it waits")
        set("borderAlpha", 0.6)
        T.eq(n, 1, "a redraw that starts over keeps it")
        stub.EnterCombat()
        ns.DUI.RepaintStyle()
        frame()
        T.eq(n, 1, "in a fight")
        stub.LeaveCombat()
        settle()
        finish()
        T.eq(n, 2)
        T.eq(order[#order], "listener")
    end)
end)

T.test("a unit frame on the screen is laid out for a new scale before the modules, one off it after them", function()
    Stand.Run(function(_, sized)
        local at = Stand.World("target", false)
        local DUI, ns = at.DUI, at.ns
        at.layout()
        local heard
        local m = DUI:RegisterModule("Alpha", { OnStyleChanged = function() heard = Stand.Laid(at, sized) end })
        m.enabled = true
        local listened
        DUI.On("StyleChanged", function() listened = Stand.Laid(at, sized) end)
        local clock, now = debugprofilestop, 0
        _G.debugprofilestop = function() now = now + 100 return now end
        ns.Daylight.REDRAW_SLICE, ns.Daylight.HIDDEN_SLICE, ns.Daylight.FIRST_SLICE = 8, 8, 0
        local ok, err = pcall(function()
            local f = ns.Player.Target.Frame().frame
            for i, shown in ipairs({ true, false }) do
                f:SetShown(shown)
                T.eq(f:IsVisible(), shown, "fixture")
                local before = Stand.Laid(at, sized)
                DUI:Set("general", "scale", 1 + i / 5)
                settle()
                finish()
                T.eq(heard > before, shown, "laid out before the modules, shown " .. tostring(shown))
                T.truthy(listened > before, "laid out before the listeners")
            end

            DUI:Set("general", "borderAlpha", 0.5)
            settle()
            local before = Stand.Laid(at, sized)
            ns.Player.Target.Placed()
            T.eq(Stand.Laid(at, sized), before, "a hidden one whose spot may have changed waits")
            finish()
            T.truthy(Stand.Laid(at, sized) > before, "and is laid out in the end")
        end)
        _G.debugprofilestop = clock
        if not ok then error(err, 0) end
    end)
end)

T.test("bars get their textures again only for another file", function()
    with(true, function(DUI, _, set)
        local bar = DUI.Style.Bar(UIParent)
        set("barTexture", "daylight")
        finish()
        local n = 0
        hooksecurefunc(bar:GetStatusBarTexture(), "SetTexture", function() n = n + 1 end)
        set("borderAlpha", 0.5)
        finish()
        T.eq(n, 0, "a border")
        local lsm = DUI.Media.Lib()
        if lsm then
            lsm:Register("statusbar", "Test Bar", "Interface\\Test\\Bar")
            set("barTexture", "lsm:Test Bar")
            finish()
            T.truthy(n > 0, "another texture")
        end
        n = 0
        DUI.NotifyStyleChanged()
        settle()
        T.truthy(n > 0, "a redraw nobody explains")
    end)
end)

T.test("with PenUltimate UI off Daylight UI paints everything at once", function()
    with(false, function(_, _, set, order)
        set("borderAlpha", 0.5)
        T.eq(words(order), "core Alpha Beta listener")
    end)
end)
