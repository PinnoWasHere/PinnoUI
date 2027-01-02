-- The raid movers: places saved on another screen, by an import and by an older version, and what else moves them.

local stub = require("stub")
local W = require("raid_world")
local M = require("raid_movers_world")

local PRE, OLD, KEYS, roster, edges, groups, near, on, held, reload, enable, shown, done =
    M.PRE, M.OLD, M.KEYS, M.roster, M.edges, M.groups, M.near, M.on, M.held, M.reload, M.enable, M.shown, M.done

T.test("raid movers: an import of positions from another screen starts sizes never placed on one spot", function()
    local DUI = W.Load({ raid = 10 })
    local P = DUI.Profiles
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    P.ImportInto(P.Check({ v = P.VERSION, general = {}, modules = {}, positions = { ["unitframes.player"] = { -200, -200 } },
        screen = { w / 0.8, h / 0.8 } }), { [P.POSITIONS] = true })
    local ns
    DUI, ns = reload()
    local R = ns.Raid
    T.isnil(DUI.DB.Positions()[KEYS[10]], "no place is made up for it")
    roster(8)
    local x, y = groups(R)
    for _, n in ipairs({ 15, 30 }) do
        roster(n)
        local gx, gy = groups(R)
        near("raid of " .. n, gx, gy, x, y)
    end
    done(DUI)
end)

T.test("raid movers: a profile from another screen keeps the one place it saved", function()
    local DUI = W.Load({ raid = 10 })
    local P = DUI.Profiles
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local shared = P.Check({ v = P.VERSION, general = { frameScales = { [OLD] = 0.8 }, frameAnchors = { [OLD] = "TOPLEFT" } },
        modules = {}, positions = { [OLD] = { -200, 100 } }, screen = { w * 1.25, h * 1.25 } })
    P.ImportInto(shared, { [P.POSITIONS] = true, [P.GENERAL] = true })
    local ns
    DUI, ns = reload()
    local R = ns.Raid
    for _, n in ipairs({ 8, 15, 30 }) do
        roster(n)
        held(R, -160, 80, "raid of " .. n)
        T.eq(DUI.DB.General().frameAnchors[KEYS[R.LiveSize()]], "TOPLEFT")
    end
    T.isnil(DUI.DB.Positions()[OLD])
    done(DUI)
end)

T.test("raid movers: a raid or party switched on in unlock mode has its handles at once", function()
    local DUI, ns = W.Load({ raid = 10, on = false })
    SlashCmdList.PENULTIMATEUI("unlock")
    enable(ns)
    for n, key in pairs(KEYS) do T.truthy(shown(DUI, key), "raid " .. n) end
    T.falsy(shown(DUI, OLD), "the shared one")
    SlashCmdList.DAYLIGHTUI("unlock")
    T.truthy(shown(DUI, "unitframes.party"), "Daylight UI's party handle")
    ns.Daylight.SetOwn("party.enabled", true)
    stub.RunTimers()
    T.falsy(shown(DUI, "unitframes.party"), "Daylight UI's is put away")
    SlashCmdList.PENULTIMATEUI("unlock")
    T.truthy(shown(DUI, PRE .. "party"), "PenUltimate UI's party")
    ns.Daylight.SetOwn("party.enabled", false)
    stub.RunTimers()
    T.falsy(shown(DUI, PRE .. "party"))
    SlashCmdList.DAYLIGHTUI("unlock")
    T.truthy(shown(DUI, "unitframes.party"), "and back")
    done(DUI)
end)

T.test("raid movers: /dui test keeps clicks off the live raid through a size change", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    roster(8)
    DUI.Movers.MoveTo(KEYS[10], -200, 100)
    DUI.Movers.MoveTo(KEYS[20], 200, -100)
    R.SetEditing(10)
    DUI.SetTestMode(true)
    stub.RunTimers()
    stub.RunTickers()
    roster(15)
    local cover = R.Cover()
    T.truthy(cover:IsVisible() and cover:IsMouseEnabled(), "covered")
    local l, r, t, b = edges(cover)
    local hl, hr, ht, hb = edges(R.Holder())
    near("the cover's top left", l, t, hl, ht)
    near("its bottom right", r, b, hr, hb)
    on(R, 20, "the live raid", 200, -100)
    W.LeaveRaid()
    T.falsy(cover:IsVisible(), "no live raid, nothing to cover")
    W.Raid(10)
    T.truthy(cover:IsVisible(), "a raid that forms is covered")
    DUI.SetTestMode(false)
    T.falsy(cover:IsVisible())
    done(DUI)
end)

T.test("raid movers: the Settings preview reads the old scale and hands nothing on", function()
    local DUI, ns = W.Load({ raid = 10, on = false })
    local pos, gen = DUI.DB.Positions(), DUI.DB.General()
    pos[OLD], gen.frameScales = { -300, 120 }, { [OLD] = 0.8 }
    ns.Workspace.Open("raid")
    T.near(ns.Layout.MoverScale(ns.Raid.Mover(20)), DUI.Movers.Scale(OLD), 1e-6, "the preview's scale")
    ns.Workspace.Close()
    T.truthy(pos[OLD])
    T.eq(gen.frameScales[OLD], 0.8)
    for _, key in pairs(KEYS) do T.isnil(pos[key]) end
    enable(ns)
    T.near(ns.Layout.MoverScale(ns.Raid.Mover(20)), DUI.Movers.Scale(KEYS[20]), 1e-6)
    T.near(DUI.Movers.PieceScale(KEYS[20]), 0.8, 1e-6)
    done(DUI)
end)

T.test("raid movers: a hand-on cut short is finished by the next, corners included", function()
    for _, broken in ipairs({ "anchors", "positions" }) do
        local DUI, ns = W.Load({ raid = 10, on = false })
        local pos, gen = DUI.DB.Positions(), DUI.DB.General()
        pos[OLD] = { -300, 120, at = "TOPLEFT", ax = -500, ay = 200 }
        gen.frameAnchors = { [OLD] = "TOPLEFT" }
        local fails = true
        setmetatable(broken == "anchors" and gen.frameAnchors or pos, { __newindex = function(t, k, v)
            if fails and k == KEYS[20] then error("cut short") end
            rawset(t, k, v)
        end })
        enable(ns)
        T.truthy(pos[OLD], "the saved place is still there")
        fails = false
        stub.errors = {}
        ns.Raid.Apply()
        for n, key in pairs(KEYS) do
            T.eq(gen.frameAnchors[key], "TOPLEFT", broken .. ": corner of raid " .. n)
            roster(n)
            local x, y = groups(ns.Raid)
            near(broken .. ": raid " .. n, x, y, -500, 200)
        end
        T.isnil(pos[OLD])
        done(DUI)
    end
end)

T.test("raid movers: a login in a fight carries the place over after it", function()
    local DUI, ns = W.Load({ raid = 10, on = false })
    local R, pos = ns.Raid, DUI.DB.Positions()
    pos[OLD] = { -300, 120 }
    stub.EnterCombat()
    enable(ns)
    T.truthy(pos[OLD])
    stub.LeaveCombat()
    roster(8)
    held(R, -300, 120, "after the fight")
    T.eq(stub.lockErrors, 0)
    done(DUI)
end)
