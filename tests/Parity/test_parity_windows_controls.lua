local stub = require("stub")
local R = require("reach")
local W = require("window_parity")

-- The sample window's slider, number, switches, dropdown, open list and its rows against Daylight UI's own in PinnoUI's art (window_parity.lua), at
-- every value of every option of theirs.

W.test("parity windows: the sample's slider, number, switches, dropdown and list rows are the live ones", function()
    local make = _G.CreateFrame
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        _G.CreateFrame = function(kind, ...)
            local f = make(kind, ...)
            if kind == "Slider" then
                local t = f:CreateTexture()
                t:SetPoint("CENTER", f, "CENTER", 0, 0)
                f.GetThumbTexture = function() return t end
            end
            return f
        end
    end })
    stub.RunTimers()
    local w = DUI.Widgets
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(600, 400)
    host:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local function put(f, width, height)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", host, "TOPLEFT", 40, -40)
        if width then f:SetSize(width, height) end
        return f
    end
    local s = w.Slider(host, { min = 0, max = 100, get = function() return 50 end, set = function() end })
    put(s.slider, 120, 22)
    put(s.box, 60, 22)
    local on, off = put(w.Switch(host)), put(w.Switch(host))
    on.SetOn(true)
    off.SetOn(false)
    local line = put(CreateFrame("Button", nil, host), 200, 22)
    local lit = put(w.Switch(line))
    lit:EnableMouse(false)
    lit.SetOn(false)
    local row = CreateFrame("Frame", nil, host)
    w.dropdown(row, {}, { values = { a = "Alpha", b = "Beta", c = "Gamma" }, order = { "a", "b", "c" }, get = function() return "a" end })
    put(row.control, 150, 26)
    w.OpenMenu(row.control, { "a", "b", "c" }, { a = "Alpha", b = "Beta", c = "Gamma" }, "a", function() end)
    local native = W.native(host)
    for r in pairs(W.native(ns.Daylight.Controls.List())) do native[r] = true end
    R.set(ns, "enabled", true)
    stub.RunTimers()
    local rows = { w.MenuRow(1), w.MenuRow(2), w.MenuRow(3) }
    for _, r in ipairs(rows) do put(r, 150, 26) end
    rows[2]:GetScript("OnEnter")(rows[2])
    line:GetScript("OnEnter")(line)
    local _, shell = ns.Daylight.Controls.List()
    ns.WindowControls.Apply()
    stub.RunTimers()

    local function case(name, frame, part, state)
        state.scale = ns.ControlArt.Scale(frame) * ns.ControlArt.PX
        return { name = name, frame = frame, part = part, state = state }
    end
    local layers = { unpack(ns.Style.WINDOW.layers) }
    for _, l in ipairs(ns.Style.WINDOW.opacities) do layers[#layers + 1] = l end
    W.check(ns, native, {
        case("slider", s.slider, "slider", { share = 0.5 }),
        case("number", s.box, "entry", { word = "50" }),
        case("switch on", on, "switch", { on = true, align = "LEFT" }),
        case("switch off", off, "switch", { align = "LEFT" }),
        case("switch under the pointer", lit, "switch", { over = true, align = "LEFT" }),
        case("open list", shell, "list", {}),
        case("dropdown", row.control, "dropdown", { open = true }),
        case("picked row", rows[1], "listRow", { picked = true, word = "Alpha" }),
        case("row under the pointer", rows[2], "listRow", { over = true, word = "Beta" }),
        case("row", rows[3], "listRow", { word = "Gamma" }),
    }, layers)
    _G.CreateFrame = make
end)
