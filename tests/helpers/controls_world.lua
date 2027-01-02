-- Daylight UI's real builders in a fake game with PenUltimate UI on: what the tests of its controls in PenUltimate UI's art share.
local stub = require("stub")
local R = require("reach")

local C = {}

-- The fake game's sliders have no knob of the client's. This one takes its size and color as the client's does.
local function knobs()
    local make = _G.CreateFrame
    stub.onReset = stub.onReset or {}
    stub.onReset[#stub.onReset + 1] = function() _G.CreateFrame = make end
    _G.CreateFrame = function(kind, ...)
        local f = make(kind, ...)
        if kind == "Slider" then
            local t = f:CreateTexture()
            t:SetPoint("CENTER", f, "CENTER", 0, 0)
            f.GetThumbTexture = function() return t end
        end
        return f
    end
end

-- The methods the client gives an EditBox and neither a Button nor a Frame, from its own documentation. The fake game answers any method some
-- widget has on every widget.
local function typingOnly()
    local Blizz, seen = require("blizzard"), {}
    for _, doc in ipairs({ "SimpleEditBoxAPI", "SimpleButtonAPI", "SimpleFrameAPI" }) do
        local docs = {}
        function docs:AddDocumentationTable(t)
            for _, f in ipairs(t.Functions) do seen[f.Name] = doc == "SimpleEditBoxAPI" or nil end
        end
        setfenv(assert(loadfile(Blizz.DIR .. doc .. "Documentation.lua")),
            setmetatable({ APIDocumentation = docs }, { __index = function() return Blizz.INERT end }))()
    end
    return seen
end

-- A Button or a Frame made from now on answers no method of an EditBox.
local function typed()
    local make, lacks = _G.CreateFrame, typingOnly()
    T.truthy(lacks.GetJustifyH and lacks.IsNumeric and lacks.HasFocus and not lacks.GetText, "fixture: what only an EditBox has")
    stub.onReset = stub.onReset or {}
    stub.onReset[#stub.onReset + 1] = function() _G.CreateFrame = make end
    _G.CreateFrame = function(kind, ...)
        local f = make(kind, ...)
        if kind == "Button" or kind == "Frame" then for name in pairs(lacks) do rawset(f, name, false) end end
        return f
    end
end

-- after(DUI): Daylight UI is loaded and PenUltimate UI is not. infopanel: its info panel, with the meter, is loaded too.
function C.load(on, before, after, infopanel)
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, infopanel = infopanel, after = after, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        knobs()
        typed()
        if before then before() end
    end })
    stub.RunTimers()
    if on ~= false then R.set(ns, "enabled", true) end
    stub.RunTimers()
    return DUI, ns, DUI.Skins.Kit()
end

-- A frame at the scale where a unit is 1.2 px, so 059-J's px on it are /puui's.
function C.room(ns, name)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetScale(ns.ControlArt.PX * ns.Geometry.Px(UIParent, 1))
    f:SetSize(400, 300)
    T.near(ns.ControlArt.Scale(f), 1, 1e-6, "the scale of the art")
    return f
end

function C.slider(DUI, parent)
    local v = 40
    local f = DUI.Widgets.Slider(parent, { min = 0, max = 100, step = 1, get = function() return v end, set = function(n) v = n end })
    f:SetPoint("CENTER", parent, "CENTER", 0, 0)
    f.slider:SetSize(80, 18)
    f.slider:GetScript("OnSizeChanged")(f.slider)
    f.Refresh()
    return f, function() return v end
end

function C.switch(DUI, parent)
    local b = DUI.Widgets.Switch(parent)
    b:SetPoint("CENTER", parent, "CENTER", 0, 0)
    b.SetOn(false)
    return b
end

-- n frames of 50 ms for every shown frame that hangs from none: Daylight UI's motion and PenUltimate UI's glides.
function C.frames(n, driver)
    for _ = 1, n do
        if driver then stub.RunOnUpdate(driver, 0.05) end
        local f = EnumerateFrames()
        while f do
            if f:GetParent() == nil and f:IsShown() then stub.RunOnUpdate(f, 0.05) end
            f = EnumerateFrames(f)
        end
    end
end

function C.piece(v, key) return v.jk[key] end

-- Piece key as drawn: width and height in px, color and opacity.
function C.drawn(v, key)
    local t, L = C.piece(v, key), nil
    if not (t and t:IsShown()) then return nil end
    L = v.last[t]
    local c = { t:GetVertexColor() }
    return { L.w, L.h, c[1], c[2], c[3], L.alpha }
end

function C.owned(DUI, parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(200, 30)
    row:SetPoint("CENTER", parent, "CENTER", 0, 0)
    local item = { values = { a = "Alpha", b = "Beta", c = "Gamma" }, order = { "a", "b", "c" }, get = function() return "b" end,
        set = function() end, type = "dropdown", label = "Pick" }
    DUI.Widgets.dropdown(row, {}, item)
    row.control:SetPoint("CENTER", row, "CENTER", 0, 0)
    return row.control
end

-- Whether a piece is lit over what the control has at rest.
function C.lit(v, key)
    local t = v.jk[key or "hot"]
    return t ~= nil and t:GetDrawLayer() == "OVERLAY"
end

return C
