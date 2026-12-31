local F = require("first_login")
local H = require("pu_harness")
local stub = require("stub")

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
    ns.Daylight.REDRAW_SLICE = 8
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

local function finish() for _ = 1, 500 do if not frame() then return end end error("the redraw never ends") end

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

T.test("a font, a module's own redraw, or one of them beside a color paints everything at once", function()
    with(true, function(DUI, _, set, order)
        set("fontScale", 1.1)
        T.eq(words(order), "core Alpha Beta listener")
        DUI:Set("general", "borderAlpha", 0.5)
        DUI.NotifyStyleChanged()
        set("borderAlpha", 0.6)
        T.eq(words(order), "core Alpha Beta listener")
        T.falsy(frame())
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

T.test("with PinnoUI off Daylight UI paints everything at once", function()
    with(false, function(_, _, set, order)
        set("borderAlpha", 0.5)
        T.eq(words(order), "core Alpha Beta listener")
    end)
end)
