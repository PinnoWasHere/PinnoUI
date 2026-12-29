local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
local W = require("window_parity")

-- The sample window's field, chips, tab line and tabs with an icon against the ones PinnoUI draws outside the 14 windows
-- (WindowControls.lua), at every value of every option of the windows' own and the controls' own sections.

W.test("parity windows: the sample's field, chips, tab line and icon tabs are the live ones of every other window", function()
    local DUI, ns, Kit = C.load(false)
    local w, at = DUI.Widgets, C.room(ns)
    local function put(f, width, height)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", at, "TOPLEFT", 40, -40)
        f:SetSize(width, height)
        return f
    end
    local search, number = put(w.Input(at, { search = true }), 180, 24), put(w.Input(at, { justify = "CENTER", numeric = true }), 60, 24)
    local picked, plain = put(w.Chip(at, "Browse"), 70, 24), put(w.Chip(at, "Recent"), 70, 24)
    picked.SetOn(true)
    C.frames(10)
    local tab = put(w.Tab(at, "Buy"), 60, 24)
    tab.Pick(true)
    local function side(on)
        local b = put(CreateFrame("Button", nil, at), 32, 32)
        b.Icon = b:CreateTexture()
        Kit.SideTab(b, function() return on end, nil, true)
        return b
    end
    local one, hot, rest = side(true), side(false), side(false)
    local native = W.native(at)
    R.set(ns, "enabled", true)
    stub.RunTimers()
    hot:GetScript("OnEnter")(hot)
    local function case(name, frame, part, state)
        state.scale = ns.ControlArt.Scale(frame) * ns.ControlArt.PX
        return { name = name, frame = frame, icon = state.icon and frame.icon, part = part, state = state }
    end
    local layers = {}
    for _, l in ipairs(ns.Style.WINDOW.layers) do
        if l.group == "controls" or l[1] == "tab" or l[1] == "lit" then layers[#layers + 1] = l end
    end
    W.check(ns, native, {
        case("search", search, "search", { icon = true }), case("number", number, "search", {}),
        case("picked chip", picked, "chip", { picked = true, word = "Browse" }), case("chip", plain, "chip", { word = "Recent" }),
        { name = "tab", frame = tab, box = tab.lineRest, takes = { tab.line }, only = W.just(tab.line), flat = true, part = "bottom", state = { key = "tab" } },
        case("picked icon tab", one, "iconTab", { picked = true }), case("icon tab under the pointer", hot, "iconTab", { over = true }),
        case("icon tab", rest, "iconTab", {}),
    }, layers)
end)
