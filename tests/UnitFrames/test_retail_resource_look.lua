local stub = require("stub")
local RW = require("retailworld")

-- PenUltimate UI's line on retail's class resources, and the fade a row on the frame has of its own (UnitFrames Resources.lua).

local function load(class)
    local DUI, ns = stub.LoadPlugin({ module = true, game = "retail", before = function()
        RW.Player({ class = class })
        rawset(_G, "GetRuneCooldown", rawget(_G, "GetRuneCooldown") or function() return 0, 10, true end)
        stub.SetScreen(2560, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Resources.Apply()
    stub.RunTimers()
    local mod = DUI:GetModule("UnitFrames")
    return DUI, ns, mod.ns.Resources, mod.db.resources
end

local function settle(DUI)
    for _ = 1, 3 do
        stub.Advance(2)
        DUI.Fade.Step()
        for _ = 1, 120 do stub.RunOnUpdate(DUI.Fade.driver, 1 / 60) end
    end
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- The frame PenUltimate UI draws a pip's line on, and the one it draws its light on.
local function front(pip)
    local line, light
    for _, c in ipairs({ pip:GetChildren() }) do if c:GetFrameLevel() == pip.bar:GetFrameLevel() + 4 then line = c end end
    for _, c in ipairs({ pip.bar:GetChildren() }) do if c:GetFrameLevel() == pip.bar:GetFrameLevel() + 3 then light = c end end
    return line, light
end

local function drawn(f)
    local n = 0
    for _, r in ipairs({ f:GetRegions() }) do if r:IsShown() and r:GetObjectType() == "Texture" then n = n + 1 end end
    return n
end

for _, where in ipairs({ "beside", "power", "frame", "above" }) do
    T.test("retail: every point wears PenUltimate UI's line and light in place of Daylight UI's shell, place " .. where, function()
        local DUI, ns, Res = load("PALADIN")
        ns.Player.Set("res.holyPower.place", where)
        stub.RunTimers()
        local row = Res.rows.holyPower
        for i, pip in ipairs(row.pips) do
            local f, lit = front(pip)
            T.truthy(f and f:IsShown() and lit and lit:IsShown(), "point " .. i)
            T.eq(drawn(f), 4, "four sides")
            T.eq(drawn(lit), 1, "the light, on the bar so it dims with it")
            T.eq(DUI.Style.GetShell(pip):GetAlpha(), 0, "no shell")
        end
        T.truthy(row.cut > 0, "its ends lean")
        noErrors()
    end)
end

T.test("retail: the line goes with its switch, a border of the row's own, and the row", function()
    local DUI, ns, Res, db = load("PALADIN")
    local row = Res.rows.holyPower
    local pip = row.pips[1]
    local f, lit = front(pip)
    local shell = DUI.Style.GetShell(pip)
    ns.Player.Set("res.look", false)
    stub.RunTimers()
    T.falsy(f:IsShown(), "off")
    T.eq(shell:GetAlpha(), 1)
    ns.Player.Set("res.look", true)
    stub.RunTimers()
    T.truthy(f:IsShown())
    db.holyPower.shell.own = true
    Res.Layout()
    T.eq(shell:GetAlpha(), 1, "the player's own border shows")
    T.eq(drawn(f), 0, "in place of the line")
    T.eq(drawn(lit), 1, "and the light stays")
    db.holyPower.anchor = "free"
    Res.Layout()
    T.falsy(f:IsShown(), "a row on its own is Daylight UI's")
    noErrors()
end)

T.test("retail: a row on the frame with its own fade fades by it, and stays while the frame fades", function()
    local DUI, ns, Res, db = load("PALADIN")
    local row, frame = Res.rows.holyPower, ns.Player.Frame().frame
    T.eq(row:GetParent(), frame, "with the frame by default")
    local x, y = select(4, row:GetPoint(1))
    db.holyPower.ownFade = true
    db.holyPower.fade.mode, db.holyPower.fade.alpha, db.holyPower.fade.delay = "always", 0.2, 0
    Res.Layout()
    local h = row:GetParent()
    T.truthy(h ~= frame and h:GetParent() ~= frame, "off the frame's opacity")
    T.eq(h:GetEffectiveScale(), frame:GetEffectiveScale())
    local x2, y2 = select(4, row:GetPoint(1))
    T.eq(x2, x)
    T.eq(y2, y, "in the same place")
    settle(DUI)
    T.near(h:GetAlpha(), 0.2, 0.01, "faded")
    T.eq(row:GetAlpha(), 1, "by its holder")
    frame:Hide()
    T.falsy(h:IsShown(), "gone with the frame")
    frame:Show()
    T.truthy(h:IsShown())
    db.holyPower.ownFade = false
    Res.Layout()
    T.eq(row:GetParent(), frame, "back on the frame")
    noErrors()
end)

T.test("retail: a row on the frame fades when full and comes back when some is spent", function()
    local was, had = UnitPower, 1
    rawset(_G, "UnitPower", function(u, p, ...) if p == 9 then return had end return was(u, p, ...) end)
    local DUI, ns, Res, db = load("PALADIN")
    local row = Res.rows.holyPower
    T.eq(row.kind.power, 9)
    db.holyPower.ownFade = true
    db.holyPower.fade.full, db.holyPower.fade.alpha, db.holyPower.fade.delay = true, 0.1, 0
    Res.Layout()
    settle(DUI)
    T.near(row:GetParent():GetAlpha(), 0.1, 0.01, "full")
    had = 0
    settle(DUI)
    T.near(row:GetParent():GetAlpha(), 1, 0.01, "some spent")
    rawset(_G, "UnitPower", was)
    noErrors()
end)
