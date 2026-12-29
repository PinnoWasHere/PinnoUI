-- The raid movers: drags, scales, test mode and saved places (test_raid_movers.lua has the rest).

local stub = require("stub")
local W = require("raid_world")
local clip = require("chat_clip")
local M = require("raid_movers_world")

local PRE, OLD, KEYS, roster, edges, groups, near, on, held, reload, enable, shown, done, WAYS, grow =
    M.PRE, M.OLD, M.KEYS, M.roster, M.edges, M.groups, M.near, M.on, M.held, M.reload, M.enable, M.shown, M.done,
    M.WAYS, M.grow

T.test("raid movers: a drag saves the center of every group shown, and the groups follow it", function()
    local DUI, ns = W.Load({ raid = 10, on = false })
    local R, M, pos = ns.Raid, DUI.Movers, DUI.DB.Positions()
    pos[OLD] = { -300, 120 }
    DUI.DB.General().magnet, DUI.DB.General().gridSnap = false, false
    enable(ns)
    roster(8)
    SlashCmdList.PINNOUI("unlock")
    local h, spot = M.Handle(KEYS[10]), R.Spot(10)
    -- The fake game solves no centers. This one gives a frame its place in its own units.
    local function measured(f)
        f.GetCenter = function(self)
            local l, r, t, b = clip.Screen(self)
            local es = self:GetEffectiveScale()
            return (l + r) / 2 / es, (t + b) / 2 / es
        end
    end
    measured(h)
    measured(spot)
    local x, y = groups(R)
    h:GetScript("OnMouseDown")(h, "LeftButton")
    h:GetScript("OnDragStart")(h, "LeftButton")
    h:GetScript("OnUpdate")(h, 0)
    local x1, y1 = groups(R)
    near("picked up", x1, y1, x, y)
    local cx, cy = h:GetCenter()
    h:ClearAllPoints()
    h:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx + 40, cy - 30)
    h:GetScript("OnDragStop")(h, "LeftButton")
    T.near(pos[KEYS[10]][1], -260, 1)
    T.near(pos[KEYS[10]][2], 90, 1)
    local x2, y2 = groups(R)
    T.near(x2 - x, 40, 1, "across")
    T.near(y2 - y, -30, 1, "down")
    done(DUI)
end)

T.test("raid movers: a handle keeps its groups' share when the screen's and the raid's scales trade places", function()
    local DUI, ns = W.Load({ raid = 10 })
    local M, gen, ui = DUI.Movers, DUI.DB.General(), UIParent:GetScale()
    roster(15)
    ns.Daylight.SetOwn("raid.enabled", false)
    stub.RunTimers()
    UIParent:SetScale(ui * 2)
    gen.scale = 0.5
    enable(ns)
    SlashCmdList.PINNOUI("unlock")
    for n, key in pairs(KEYS) do
        local h, spot = M.Handle(key), ns.Raid.Spot(n)
        T.near(spot:GetScale(), 0.5, 1e-6, "raid " .. n .. " scale")
        local grid = ns.Raid.Shape(ns.Raid.Settings(n), ns.Raid.Look(ns.Raid.Settings(n), n), spot)
        local used = n / 5 * grid.w + (n / 5 - 1) * grid.across
        T.near(h.__hitRect[2], (spot:GetWidth() - used) * 0.5, 0.01, "raid " .. n .. " leaves out its unused groups")
    end
    UIParent:SetScale(ui)
    done(DUI)
end)

T.test("raid movers: /dui test takes clicks over the picked size's groups only", function()
    for _, way in ipairs(WAYS) do
        local DUI, ns = W.Load({ raid = 10 })
        local R = ns.Raid
        grow(R, way, "columns")
        R.SetEditing(10)
        DUI.SetTestMode(true)
        stub.RunTimers()
        stub.RunTickers()
        local host = R.Sample(1).Frame().frame:GetParent()
        T.truthy(host:IsMouseEnabled())
        local l, r, t, b = edges(host)
        local first, last = { edges(R.Sample(1).Frame().frame) }, { edges(R.Sample(10).Frame().frame) }
        near(way[3] .. " top left", l, t, math.min(first[1], last[1]), math.max(first[3], last[3]))
        near(way[3] .. " bottom right", r, b, math.max(first[2], last[2]), math.min(first[4], last[4]))
        DUI.SetTestMode(false)
        done(DUI)
    end
end)

T.test("raid movers: the frames under a handle, and its editor, go by the part that is drawn", function()
    local DUI, ns = W.Load({ raid = 10 })
    local M = DUI.Movers
    SlashCmdList.PINNOUI("unlock")
    for _, key in pairs(KEYS) do
        local h = M.Handle(key)
        local art = select(2, DUI.Style.GetShell(h):GetPoint(1))
        clip.Measure(art)
        T.eq(h:GetRight(), art:GetRight())
        M.OpenEditor(key)
        T.eq(select(2, M.Editor():GetPoint(1)), art, "the editor hangs under it")
    end
    T.truthy(M.Handle(KEYS[10]):GetRight() < M.Handle(KEYS[20]):GetRight())
    M.MoveTo(KEYS[10], -300, 100)
    M.MoveTo(KEYS[40], -300 + ns.Raid.Spot(10):GetWidth() * 0.6, 100)
    local under = {}
    for _, key in ipairs(M.Overlapping(KEYS[10])) do under[key] = true end
    T.falsy(under[KEYS[40]], "Raid 40 lies under the part of Raid 10 that is not drawn")
    done(DUI)
end)

T.test("raid movers: the update leaves the saved place as it is and the groups where they were, through later scales", function()
    for _, way in ipairs(WAYS) do
        for _, direction in ipairs({ "columns", "rows" }) do
            for _, at in ipairs({ { -100.5, 60 }, { 500, 20 }, { 2000, 2000 }, false }) do
                local DUI, ns = W.Load({ raid = 10, on = false })
                local R, pos, gen = ns.Raid, DUI.DB.Positions(), DUI.DB.General()
                gen.scale, gen.frameScales = 1.15, { [OLD] = 0.8 }
                if at then pos[OLD] = { at[1], at[2] } end
                grow(R, way, direction)
                enable(ns)
                for _, scale in ipairs({ 1.15, 2, 0.8, 1 }) do
                    gen.scale = scale
                    DUI.Movers.ApplyAll()
                    for _, n in ipairs({ 8, 15, 30 }) do
                        roster(n)
                        held(R, at and at[1], at and at[2], way[3] .. " " .. direction .. " of " .. n .. " at " .. scale)
                        T.eq(R.Header(1):GetPoint(1), way[3])
                        local saved = pos[KEYS[R.LiveSize()]]
                        T.eq(saved and saved[1], at and at[1] or nil)
                        T.eq(saved and saved[2], at and at[2] or nil)
                    end
                end
                done(DUI)
            end
        end
    end
end)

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
    SlashCmdList.PINNOUI("unlock")
    enable(ns)
    for n, key in pairs(KEYS) do T.truthy(shown(DUI, key), "raid " .. n) end
    T.falsy(shown(DUI, OLD), "the shared one")
    SlashCmdList.DAYLIGHTUI("unlock")
    T.truthy(shown(DUI, "unitframes.party"), "Daylight UI's party handle")
    ns.Daylight.SetOwn("party.enabled", true)
    stub.RunTimers()
    T.falsy(shown(DUI, "unitframes.party"), "Daylight UI's is put away")
    SlashCmdList.PINNOUI("unlock")
    T.truthy(shown(DUI, PRE .. "party"), "PinnoUI's party")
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
