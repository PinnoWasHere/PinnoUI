local stub = require("stub")
local RW = require("retailworld")
require("former_look").Use()

-- PenUltimate UI on Daylight UI's fake retail game: what differs from Forever for every class.

local function load(class, opts)
    opts = opts or {}
    return stub.LoadPlugin({ module = true, game = opts.game or "retail", before = function()
        if (opts.game or "retail") == "retail" then RW.Player({ class = class, spec = opts.spec }) end
        rawset(_G, "GetRuneCooldown", rawget(_G, "GetRuneCooldown") or function() return 0, 10, true end)
        stub.SetScreen(2560, 1440, 0.64)
    end })
end

local function stand(ns, on)
    ns.mod.db.player.enabled = on
    ns.Player.Apply()
    ns.Resources.Apply()
    stub.RunTimers()
end

local function frames(DUI) return DUI:GetModule("UnitFrames").ns end
local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- Puts every class resource above the frame.
local function above(ns)
    for _, kind in ipairs(ns.Daylight.Resources.Kinds()) do ns.Player.Set("res." .. kind.id .. ".place", "above") end
    stub.RunTimers()
end

-- Where row r stands on its frame: its own edge, the frame's, and the units between them.
local function place(r)
    local edge, _, at, _, y = r:GetPoint(1)
    return edge, at, y
end

for class in pairs(RW.CLASSES) do
    T.test("retail: a " .. class .. "'s resources show on PenUltimate UI's Player, clear of its body, and go back", function()
        local DUI, ns = load(class)
        stand(ns, true)
        above(ns)
        local u, mine = frames(DUI), ns.Player.Frame().frame
        for _, r in ipairs(u.Resources.order) do
            if r.at == "player" then
                T.eq(r:GetParent(), mine, r.id .. " hangs on PenUltimate UI's frame")
                T.eq(r:IsVisible(), r.shown, r.id .. " is seen when Daylight UI shows it")
                local edge, at, y = place(r)
                T.eq(edge .. " " .. at, "BOTTOM TOP", r.id .. " stands on the frame's top")
                T.truthy(y > (ns.Player.Production.Room()), r.id .. " is over the texts")
                T.eq(r.player, u.frames.player, r.id .. " keeps Daylight UI's own frame")
            end
        end
        T.isnil(mine.tab, "nothing of the layout is left on the frame")
        stand(ns, false)
        for _, r in ipairs(u.Resources.order) do
            if r.at == "player" then
                T.eq(r:GetParent(), u.frames.player, r.id .. " is back on Daylight UI's frame")
                T.eq(r:IsVisible(), r.shown, r.id .. " is seen there")
            end
        end
        noErrors()
    end)
end

T.test("retail: a row over the frame rides on the eye art, and the buffs on the row", function()
    local DUI, ns = load("PALADIN")
    stand(ns, true)
    above(ns)
    local row, I = frames(DUI).Resources.rows.holyPower, ns.Player.Production
    I.Lift(0)
    local _, _, low = place(row)
    I.Lift(200)
    local _, _, high = place(row)
    local art = ns.Geometry.Px(ns.Player.Frame().frame, 200)
    T.truthy(high >= art, "the row is over the art: " .. high .. " over " .. art)
    T.truthy(I.AuraSet().lift >= high + row:GetHeight(), "the buffs are over the row")
    I.Lift(0)
    T.eq(select(3, place(row)), low, "and it comes down with it")
    noErrors()
end)

T.test("retail: the extra mana bar is seen only while mana is not full", function()
    local DUI, ns = load("SHAMAN")
    local percent = 1
    local hidden = false
    local was = { UnitPowerPercent = rawget(_G, "UnitPowerPercent"), C_CurveUtil = rawget(_G, "C_CurveUtil"),
        UnitPowerType = UnitPowerType, curves = Enum.LuaCurveType }
    Enum.LuaCurveType = { Linear = 0 }
    rawset(_G, "UnitPowerType", function() return 11, "MAELSTROM" end)
    rawset(_G, "C_CurveUtil", { CreateCurve = function()
        local c = {}
        function c:SetType() end
        function c:AddPoint(x, y) self[#self + 1] = { x, y } end
        return c
    end })
    rawset(_G, "UnitPowerPercent", function(_, _, _, curve)
        local a
        for i = 2, #curve do
            local p, q = curve[i - 1], curve[i]
            if percent >= p[1] and percent <= q[1] then a = p[2] + (q[2] - p[2]) * (percent - p[1]) / (q[1] - p[1]) end
        end
        return hidden and stub.Secret(a) or a
    end)
    stand(ns, true)
    above(ns)
    local Res = frames(DUI).Resources
    local row = Res.rows.mana
    local function now(p, secret)
        percent, hidden = p, secret
        Res.Update(row)
        stub.RunTimers()
        stub.Advance(1)
        return row:GetAlpha()
    end
    T.truthy(row.shown, "an Elemental shaman has it")
    T.eq(now(1), 0, "full")
    T.eq(now(0.9), 1, "used")
    now(1)
    local I, up = ns.Player.Production, ns.Daylight.Resources.up
    I.Lift(200)
    stub.Advance(1)
    local low = I.AuraSet().lift
    now(0.9)
    T.near(I.AuraSet().lift, low + up, 0.01, "the buffs make room for the bar")
    now(1)
    T.near(I.AuraSet().lift, low, 0.01, "and come down when it goes")
    I.Brace(200)
    T.near(I.AuraSet().braced, low + up, 0.01, "a fight takes the room")
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(now(1), 0, "full again")
    T.near(I.AuraSet().lift, low, 0.01, "and gives it back after")
    now(0.9)
    local frame, laid, layout = ns.Player.Frame().frame, 0, Res.Layout
    Res.Layout = function(...) laid = laid + 1 return layout(...) end
    frame:GetScript("OnSizeChanged")(frame)
    T.eq(laid, 0, "a frame that keeps its size lays nothing out again")
    Res.Layout = layout
    now(1)
    local cfg = DUI:GetModule("UnitFrames").db.resources.mana
    cfg.anchor = "free"
    Res.Layout()
    I.Lift(200)
    T.near(I.AuraSet().lift, low, 0.01, "a bar on its own takes no room")
    cfg.anchor = "player"
    Res.Layout()
    T.eq(now(0.5, true).__value, 1, "a hidden amount goes to the client")
    T.eq(now(1, true).__value, 0, "and so does a hidden full one")
    ns.Player.Set("res.mana.full", true)
    T.eq(now(1), 1, "set to stay, it is seen at full mana")
    ns.Player.Set("res.mana.full", false)
    stand(ns, false)
    T.eq(now(1), 1, "Daylight UI's own frame keeps its bar")
    Enum.LuaCurveType = was.curves
    for _, name in ipairs({ "UnitPowerPercent", "C_CurveUtil", "UnitPowerType" }) do rawset(_G, name, was[name]) end
    noErrors()
end)

T.test("retail: the arena frames stay Daylight UI's", function()
    local DUI, ns = load("PALADIN")
    ns.mod.db.arena.enabled = true
    ns.Player.Arena.Apply()
    stub.RunTimers()
    T.falsy(ns.Player.Arena.StoodIn())
    T.eq(DUI:Get("UnitFrames", "arena.enabled"), true, "Daylight UI's are on")
    T.truthy(ns.Player.Arena.Why():find("retail"), "the reason says so")
    noErrors()
end)

T.test("Forever: nothing here runs", function()
    local _, ns = load(nil, { game = "forever" })
    stand(ns, true)
    T.falsy(ns.Daylight.Retail())
    T.falsy(ns.Daylight.Resources.Available())
    T.isnil(ns.Carriers.STAYS)
    noErrors()
end)
