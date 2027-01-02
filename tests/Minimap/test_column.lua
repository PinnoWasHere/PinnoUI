local stub = require("stub")

-- The joined window's sizes (Column.lua, Column.Plan) and what it holds. How it lies on the screen is a simulator check
-- (.claude/skills/verify/journeys/joined-column.lua): the fake game lays nothing out.

local function plan(ns, over)
    local q = { total = 900, top = 300, joint = 6, place = "anchor", meter = 200, logMin = 90, meterMin = 120 }
    for k, v in pairs(over or {}) do q[k] = v end
    return ns.Column.Plan(q), q
end

T.test("column: the parts fill the window, and what one takes the other gives", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local a, q = plan(ns)
    T.eq(a.meter, 200)
    T.eq(q.top + a.log + q.joint + a.meter, q.total, "no px left over")
    T.eq(a.meterTop, q.top + a.log + q.joint, "the meter right under the log")

    local b = plan(ns, { meter = 260 })
    T.eq(b.log, a.log - 60, "a higher meter: a lower log")
    local c = plan(ns, { top = 340 })
    T.eq(c.log, a.log - 40, "a larger map: a lower log")
    T.eq(c.meter, a.meter, "the meter as it was")
    local d = plan(ns, { total = 1000 })
    T.eq(d.log, a.log + 100, "a higher window: a higher log")
end)

T.test("column: no part goes under its least, however low the window", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local a = plan(ns, { meter = 5000 })
    T.eq(a.log, 90, "a meter asked too high stops at the log's least")
    T.eq(a.meter, 900 - 300 - 6 - 90)
    local b = plan(ns, { total = 320 })
    T.eq(b.log, 90)
    T.eq(b.meter, 120)
    T.eq(plan(ns, { meter = 10 }).meter, 120)
end)

T.test("column: with no meter under it, the log has all the room", function()
    local _, ns = stub.LoadPlugin({ module = true })
    for _, place in ipairs({ "own" }) do
        local a = plan(ns, { place = place })
        T.eq(a.log, 600, place)
        T.isnil(a.meterTop, place)
    end
end)

T.test("column: it ships off, with the meter at the bottom", function()
    local _, ns = stub.LoadPlugin({ module = true })
    T.eq(ns.Get("minimap.joined"), false)
    T.eq(ns.Column.Place(), "anchor")
    T.eq(ns.Column.Joined(), false)
end)

T.test("column: an open drawer gets its room from the log, and only what the screen lacks", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local drawer = { place = "drawer", tab = 20, screen = 1000 }
    local function at(over)
        for k, v in pairs(drawer) do if over[k] == nil then over[k] = v end end
        return plan(ns, over)
    end
    T.eq(at({}).log, 600, "closed: the window's room")
    T.eq(at({ open = true }).log, 1000 - 300 - 20 - 6 - 200, "open: what the screen leaves")
    T.eq(at({ open = true, screen = 2000 }).log, 600, "open with room under it: as closed")
    T.eq(at({ total = 5000 }).log, 1000 - 300 - 20, "closed: the tab stays on the screen")
    local low = at({ open = true, meter = 5000 })
    T.eq(low.log, 90, "a meter asked too high stops at the log's least")
    T.eq(300 + low.log + 6 + low.meter + 20, 1000)
end)

T.test("column: a line between the parts lights under the pointer, with title tags and without", function()
    local DUI, ns = stub.LoadPlugin({ module = true })
    _G.GameTooltip = _G.GameTooltip or CreateFrame("GameTooltip", "GameTooltip", UIParent)
    local holder = CreateFrame("Frame", nil, UIParent)
    ns.Daylight.Minimap.Quests = function() return { holder = holder, view = CreateFrame("Frame", nil, holder), pad = 6, rows = 100, folded = false } end
    ns.Minimap.Styling, ns.Minimap.Joined = function() return true end, function() return true end
    for _, tags in ipairs({ true, false }) do
        DUI:Set("PenUltimateUI", "panel.tag", tags)
        ns.Column.Apply()
        local lit = 0
        for _, f in ipairs(stub.frames) do
            if type(rawget(f, "spec")) == "table" and f.spec.range and f.spec.sign then
                f:GetScript("OnEnter")(f)
                f:GetScript("OnLeave")(f)
                lit = lit + 1
            end
        end
        T.eq(lit, 4)
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("column: the outer line runs on from each part to the one under it", function()
    local clip = require("chat_clip")
    local _, ns = stub.LoadPlugin({ module = true })
    local px = ns.Geometry.Px(UIParent, 1)
    local W, H = 300, 80
    local function box(top, open, size)
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(W * px, H * px)
        f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100 * px, -top * px)
        local h, r = ns.Render.Housing(f), ns.Minimap.JoinedLook(open)
        T.eq(r.border.size, size)
        r.w, r.h, r.cut = W, H, 0
        ns.Render.HousingPaint(h, r)
        return h.print.line
    end
    for _, size in ipairs({ 1, 3, 4, 7 }) do
        ns.mod.db.minimap.mapBorderSize = size
        local over, under = box(100, nil, size), box(100 + H + ns.Minimap.Joint(), "top", size)
        local foot = select(4, clip.Screen(over.bottom))
        T.falsy(under.top:IsShown(), size .. ": one line between them")
        for _, side in ipairs({ "left", "right" }) do
            T.truthy(under[side]:IsShown(), size .. ", " .. side)
            T.near(select(3, clip.Screen(under[side])), foot, 0.1 * px * UIParent:GetEffectiveScale(), size .. ", " .. side .. ": from the line over it")
        end
    end
end)
