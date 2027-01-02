-- The raid's places (docs/tasks/raid-movers.yaml): a handle, a place and a scale for each raid size, on
-- Daylight UI's real movers.
local stub = require("stub")
local W = require("raid_world")
local M = require("raid_movers_world")

local OLD, KEYS, DAYLIGHT, roster, edges, center, groups, near, on, held, shown, done, WAYS, grow =
    M.OLD, M.KEYS, M.DAYLIGHT, M.roster, M.edges, M.center, M.groups, M.near, M.on, M.held, M.shown, M.done,
    M.WAYS, M.grow

T.test("raid movers: unlock mode shows one handle a size, and Daylight UI's own come back when the raid is off", function()
    local DUI, ns = W.Load({ raid = 10 })
    local db = DUI:GetModule("UnitFrames").db
    db.raid20.ownSpot, db.raid40.ownSpot = true, true
    SlashCmdList.PENULTIMATEUI("unlock")
    for n, key in pairs(KEYS) do T.truthy(shown(DUI, key), "raid " .. n .. " has a handle") end
    T.falsy(shown(DUI, OLD), "the shared handle is gone")
    for _, key in ipairs(DAYLIGHT) do T.falsy(shown(DUI, key), key .. " is put away") end
    local rows = {}
    for n, key in pairs(KEYS) do
        for _, r in ipairs({ DUI.Movers.Handle(key):GetRegions() }) do
            if r.GetText and r:GetText() == "Raid " .. n then rows[select(5, r:GetPoint(1))] = true end
        end
    end
    T.eq(T.count(rows), 3, "three names on three lines where the handles share a place")

    ns.Daylight.SetOwn("raid.enabled", false)
    stub.RunTimers()
    for n, key in pairs(KEYS) do T.falsy(shown(DUI, key), "raid " .. n .. "'s handle goes") end
    SlashCmdList.DAYLIGHTUI("unlock")
    for _, key in ipairs(DAYLIGHT) do T.truthy(shown(DUI, key), key .. " is back") end
    db.raid40.ownSpot = false
    DUI.Movers.Recheck("unitframes.raid40")
    T.falsy(shown(DUI, "unitframes.raid40"), "Daylight UI's own check still answers")
    ns.Daylight.SetOwn("raid.enabled", true)
    stub.RunTimers()
    T.falsy(shown(DUI, "unitframes.raid"), "and away again")
    done(DUI)
end)

T.test("raid movers: a place saved before the update holds for every size until one moves", function()
    local DUI, ns = W.Load({ raid = 10, on = false })
    local R, M, pos, gen = ns.Raid, DUI.Movers, DUI.DB.Positions(), DUI.DB.General()
    pos[OLD] = { -300, 120 }
    gen.frameScales = gen.frameScales or {}
    gen.frameScales[OLD] = 0.8
    gen.frameLocks = { [OLD] = true }
    ns.Daylight.SetOwn("raid.enabled", true)
    stub.RunTimers()
    for _, n in ipairs({ 8, 15, 30 }) do
        roster(n)
        held(R, -300, 120, "raid of " .. n)
        T.near(R.Holder():GetScale(), M.Scale(KEYS[10]), 1e-6, "scale")
    end
    for n, key in pairs(KEYS) do
        T.near(M.PieceScale(key), 0.8, 1e-6, "scale of raid " .. n)
        T.truthy(M.Locked(key), "raid " .. n .. " stays locked")
        M.SetLocked(key, false)
    end
    T.isnil(pos[OLD], "handed on once")

    M.MoveTo(KEYS[20], 250, -60)
    held(R, -300, 120, "Raid 40 stays")
    roster(15)
    on(R, 20, "Raid 20's own place", 250, -60)
    roster(8)
    held(R, -300, 120, "Raid 10 stays")

    -- A reset goes to the first spot, never back to the place handed on.
    T.truthy(R.ResetPosition(20))
    R.Mover(20)
    T.isnil(pos[KEYS[20]])
    done(DUI)
end)

T.test("raid movers: a pinned corner stays where it was, and a size's own place is never written over", function()
    local DUI, ns = W.Load({ raid = 10, on = false })
    local R, pos, gen = ns.Raid, DUI.DB.Positions(), DUI.DB.General()
    pos[OLD] = { -300, 120, at = "TOPLEFT", ax = -500, ay = 200 }
    gen.frameAnchors = { [OLD] = "TOPLEFT" }
    pos[KEYS[40]] = { 10, 20 }
    ns.Daylight.SetOwn("raid.enabled", true)
    stub.RunTimers()
    roster(8)
    local left, top = groups(R)
    near("the pinned corner", left, top, -500, 200)
    T.eq(gen.frameAnchors[KEYS[10]], "TOPLEFT")
    T.isnil(gen.frameAnchors[KEYS[40]], "no corner for a place it does not pin")
    roster(30)
    on(R, 40, "Raid 40's own", 10, 20)
    done(DUI)
end)

T.test("raid movers: a size change in a fight waits for its end to move", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    DUI.Movers.MoveTo(KEYS[10], -200, 100)
    DUI.Movers.MoveTo(KEYS[20], 200, -100)
    roster(8)
    on(R, 10, "Raid 10", -200, 100)
    stub.EnterCombat()
    roster(15)
    on(R, 10, "in the fight", -200, 100)
    T.falsy(R.ResetPosition(10), "no reset in a fight")
    stub.LeaveCombat()
    on(R, 20, "after it", 200, -100)
    T.eq(stub.lockErrors, 0)
    done(DUI)
end)

T.test("raid movers: each size's scale is its own", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R, M = ns.Raid, DUI.Movers
    roster(8)
    local before = R.Holder():GetScale()
    M.SetPieceScale(KEYS[20], 1.5)
    T.near(R.Holder():GetScale(), before, 1e-6, "Raid 10 keeps its scale")
    roster(15)
    T.near(R.Holder():GetScale(), M.Scale(KEYS[20]), 1e-6, "Raid 20's")
    M.ApplyAll()
    T.near(R.Holder():GetScale(), M.Scale(KEYS[20]), 1e-6, "after every mover is placed again")
    done(DUI)
end)

T.test("raid movers: /dui test shows the picked size at its place, and the live raid stays", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    roster(8)
    DUI.Movers.MoveTo(KEYS[10], -200, 100)
    DUI.Movers.MoveTo(KEYS[40], 150, -50)
    R.SetEditing(40)
    DUI.SetTestMode(true)
    stub.RunTimers()
    stub.RunTickers()
    local _, rel = R.Sample(1).Frame().frame:GetPoint(1)
    local x, y = center(rel)
    T.near(x, 150, 1, "samples x")
    T.near(y, -50, 1, "samples y")
    on(R, 10, "the live raid", -200, 100)
    DUI.SetTestMode(false)
    done(DUI)
end)

T.test("raid movers: the page's Reset position puts back the picked size alone", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R, pos = ns.Raid, DUI.DB.Positions()
    for _, key in pairs(KEYS) do DUI.Movers.MoveTo(key, 100, 50) end
    R.SetEditing(40)
    ns.Workspace.Open("raid")
    local reset
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.text and c.text:GetText() == "Reset position" then reset = c end
        end
    end
    T.truthy(reset, "the button")
    reset.hit:GetScript("OnClick")(reset.hit)
    T.isnil(pos[KEYS[40]])
    T.truthy(pos[KEYS[10]])
    T.truthy(pos[KEYS[20]])
    DUI.Movers.SetLocked(KEYS[40], true)
    T.falsy(R.CanPlace(40), "a locked handle keeps its place")
    ns.Workspace.Close()
    done(DUI)
end)

T.test("raid movers: sizes that share a place part after a fight they crossed in", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    roster(8)
    stub.EnterCombat()
    roster(15)
    T.falsy(R.Pending(), "sizes that look the same hold nothing else up")
    stub.LeaveCombat()
    local x, y = groups(R)
    DUI.Movers.MoveTo(KEYS[10], 300, -200)
    local x2, y2 = groups(R)
    near("Raid 10's handle leaves the live Raid 20 alone", x2, y2, x, y)
    on(R, 20, "Raid 20")
    T.eq(stub.lockErrors, 0)
    done(DUI)
end)

T.test("raid movers: a handle is drawn over the groups its size can have, from the corner they grow from", function()
    for _, direction in ipairs({ "columns", "rows" }) do
        for _, way in ipairs(WAYS) do
            local DUI, ns = W.Load({ raid = 10 })
            local R, M = ns.Raid, DUI.Movers
            grow(R, way, direction)
            R.Set("groups", 7, 40)
            R.Set("groups", 1, 10)
            M.SetPieceScale(KEYS[20], 0.8)
            SlashCmdList.PENULTIMATEUI("unlock")
            local function covers(n, used)
                local what = direction .. " " .. way[3] .. " raid " .. n
                local h, spot = M.Handle(KEYS[n]), R.Spot(n)
                local art = select(2, DUI.Style.GetShell(h):GetPoint(1))
                local grid, k = R.Shape(R.Settings(n), R.Look(R.Settings(n), n), spot), ns.Layout.Scale(spot)
                local long = (5 * (direction == "rows" and grid.w or grid.h) + 4 * grid.gap) * k
                local wide = (used * (direction == "rows" and grid.h or grid.w) + (used - 1) * grid.across) * k
                local w, high = direction == "rows" and long or wide, direction == "rows" and wide or long
                local l, r, t, b = edges(spot)
                if way[2] == "right" then r = l + w else l = r - w end
                if way[1] == "down" then b = t - high else t = b + high end
                local al, ar, at, ab = edges(art)
                near(what .. " top left", al, at, l, t)
                near(what .. " bottom right", ar, ab, r, b)

                -- The mouse finds the same box, and the handle itself keeps the frame's.

                local hl, hr, ht, hb = edges(h)
                local fl, fr, ft, fb = edges(spot)
                near(what .. " whole", hl, ht, fl, ft)
                near(what .. " whole", hr, hb, fr, fb)
                local hit = h.__hitRect
                near(what .. " mouse", hl + hit[1], ht - hit[3], l, t)
                near(what .. " mouse", hr - hit[2], hb + hit[4], r, b)
            end
            covers(10, 1)
            covers(20, 4)
            covers(40, 7)
            R.Set("groups", 3, 20)
            M.SetPieceScale(KEYS[20], 1.3)
            covers(20, 3)
            done(DUI)
        end
    end
end)
