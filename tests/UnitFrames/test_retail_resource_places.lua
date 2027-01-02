local stub = require("stub")
local RW = require("retailworld")

-- Where retail's class resources stand on PenUltimate UI's Player under the health (UnitFrames Resources.lua).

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

-- Row r's box in px from the frame's top left: left, top, right, bottom.
local function box(ns, r)
    local u = ns.Geometry.Px(ns.Player.Frame().frame, 1)
    local point, _, at, x, y = r:GetPoint(1)
    T.eq(point .. " " .. at, "TOPLEFT TOPLEFT", r.id .. " is placed by PenUltimate UI")
    return x / u, -y / u, (x + r:GetWidth()) / u, (r:GetHeight() - y) / u
end

T.test("retail: a row starts beside the power bar, as tall as it, and leaves the body, cast bar and swing where they were", function()
    local DUI, ns = load("PALADIN")
    stand(ns, true)
    local u, g = frames(DUI), ns.Player.Frame().px
    local row = u.Resources.rows.holyPower
    local bare = ns.Player.Geometry(ns.Player.Settings(), g.k)
    local l, t, r, b = box(ns, row)
    T.near(t, g.y2, 0.01, "level with the power bar")
    T.near(b - t, g.P, 0.01, "and as tall")
    T.truthy(l < 0 and r > g.x2 / 2 and r < g.x2 + g.P, "in the space left of it: " .. l .. " to " .. r .. ", the bar at " .. g.x2)
    for _, part in ipairs({ "cast", "swing" }) do T.eq(g[part].y, bare[part].y, part) end
    T.eq(ns.Daylight.Resources.up, 0, "nothing is above the frame")
    noErrors()
end)

T.test("retail: a row under the power bar has its width or the frame's, and moves the swing timer down", function()
    local DUI, ns = load("PALADIN")
    stand(ns, true)
    local row = frames(DUI).Resources.rows.holyPower
    local function at(where)
        ns.Player.Set("res.holyPower.place", where)
        stub.RunTimers()
        local g = ns.Player.Frame().px
        local l, t, r, b = box(ns, row)
        T.truthy(t > g.y2 + g.P, where .. " is under the bar")
        T.truthy(g.swing.y >= b - 0.01, where .. ": the swing is under the row")
        T.truthy(g.cast.y >= b, where .. ": the cast is under the row")
        T.eq(g.frameH, ns.Player.Geometry(ns.Player.Settings(), g.k).frameH, where .. ": the frame keeps its height")
        return l, r, g
    end
    local l, r, g = at("power")
    T.near(r - l, g.PW, #row.pips, "as wide as the power bar")
    l, r, g = at("frame")
    T.truthy(l < 0 and r - l > g.W * 0.9, "as wide as the frame")
    noErrors()
end)

T.test("retail: a row under the health takes the player's own size and offsets, and one on its own is left alone", function()
    local DUI, ns = load("PALADIN")
    stand(ns, true)
    local u = frames(DUI)
    local row, cfg = u.Resources.rows.holyPower, DUI:GetModule("UnitFrames").db.resources.holyPower
    local l, t = box(ns, row)
    cfg.x, cfg.y = 10, -20
    u.Resources.Layout()
    local px = ns.Geometry.Px(ns.Player.Frame().frame, 1)
    local l2, t2 = box(ns, row)
    T.near(l2 - l, 10 / px, 0.01, "right")
    T.near(t2 - t, 20 / px, 0.01, "down")
    ns.Player.Set("res.holyPower.match", false)
    cfg.stretch, cfg.width, cfg.height = false, 90, 21
    u.Resources.Layout()
    T.near(row:GetHeight(), 21, px)
    T.near(row:GetWidth(), 90, px * (#row.pips + 1))
    T.eq(row.cfg, cfg, "the row keeps Daylight UI's settings")
    cfg.anchor = "free"
    u.Resources.Layout()
    T.eq(row:GetParent(), row.holder)
    T.eq(ns.Daylight.Resources.down, 0, "and takes no room there")
    noErrors()
end)

T.test("retail: a druid's points have their place before a cat form shows them", function()
    local was = UnitPowerType
    rawset(_G, "UnitPowerType", function() return 0, "MANA" end)
    local DUI, ns = load("DRUID")
    stand(ns, true)
    local Res = frames(DUI).Resources
    T.falsy(Res.rows.comboPoints.shown, "none out of form")
    rawset(_G, "UnitPowerType", function() return 3, "ENERGY" end)
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    T.truthy(Res.rows.comboPoints.shown, "a cat has them")
    T.near(select(2, box(ns, Res.rows.comboPoints)), ns.Player.Frame().px.y2, 0.01, "beside the power bar")
    rawset(_G, "UnitPowerType", was)
    noErrors()
end)

T.test("retail: a spec's row takes no room from another's", function()
    local DUI, ns = load("MONK", { spec = 1 })
    stand(ns, true)
    local rows = frames(DUI).Resources.rows
    T.falsy(rows.chi.shown)
    T.near(select(2, box(ns, rows.stagger)), ns.Player.Frame().px.y2, 0.01, "stagger is beside the power bar")
    noErrors()
end)

T.test("retail: with no free space beside the power bar the row goes under it", function()
    local DUI, ns = load("PALADIN")
    stand(ns, true)
    local row = frames(DUI).Resources.rows.holyPower
    for _, how in ipairs({ { "arrangement", "stack" }, { "arrangement", "row" }, { "powerWidth", ns.Player.Settings().w } }) do
        ns.Player.Reset("arrangement")
        ns.Player.Set(how[1], how[2])
        stub.RunTimers()
        local g = ns.Player.Frame().px
        local _, t = box(ns, row)
        T.truthy(t >= g.y2 + g.P, how[1] .. " " .. tostring(how[2]) .. ": " .. t .. " under " .. g.y2 + g.P)
    end
    noErrors()
end)
