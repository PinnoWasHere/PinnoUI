local stub = require("stub")
local H = require("pu_harness")
local L = require("totems_parity")

-- The totem timers under Paper tags (PenUltimateUI/Buffs/Totems.lua, Study 082 A), on Daylight UI's real action bars module. That the
-- preview draws the same is test_parity_totems.lua's.

local function px(ns, f, n) return n / ns.Geometry.Px(f, 1) end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function set(w, key, v)
    w.ns.mod.db.totems[key] = v
    w.ns.Totems.Apply()
    stub.RunTimers()
end

local function near(t, want, what)
    local c = { t:GetVertexColor() }
    for i = 1, 3 do T.near(c[i], want[i], 1e-3, what) end
end

T.test("totems paper: it is the default, and each timer's tag and rim take its element's color", function()
    local w = L.load()
    local ns = w.ns
    T.eq(ns.DEFAULTS.totems.look, "paper")
    for _, b in ipairs(w.live) do
        local h, e = ns.Totems.Houses()[b], ns.Style.TOTEMS.elements[b.slot]
        T.truthy(h.host:IsVisible() and h.paper.tag:IsShown(), e.key .. " has a tag")
        near(h.paper.fill, e.lo, e.key .. " tag")
        near(h.paper.rim, e.lo, e.key .. " rim")
        T.eq(w.dressed[b].top:GetAlpha(), 0, "Daylight UI's own time is clear under it")
        T.falsy(h.host:IsMouseEnabled(), "clicks pass to the game's timer")
    end
    noErrors()
end)

T.test("totems paper: the art keeps its size, the frame grows round it and no two timers touch", function()
    local w = L.load()
    for _, size in ipairs({ 55, 100, 200 }) do
        for _, gap in ipairs({ 0, 2, 20 }) do
            w.DUI:Set("ActionBars", "totemTimersSize", size)
            w.DUI:Set("ActionBars", "totemTimersGap", gap)
            stub.RunTimers()
            for _, b in ipairs(w.live) do
                local h = w.ns.Totems.Houses()[b]
                local W, edge, out = w.ns.AuraPaper.Around(w.ns.PlayerAuras.PaperLook(function(key, d) return d end, { edge = { 1, 1, 1 } }),
                    math.floor(px(w.ns, b, 22) + 0.5))
                T.near(px(w.ns, b, h.host:GetWidth()), W, 1e-4, "frame at " .. size)
                T.near(W - 2 * edge, px(w.ns, b, 22), 0.51, "the art's own size at " .. size)
                local pitch = px(w.ns, b, b:GetWidth() + _G.TotemFrame.spacing)
                T.truthy(pitch >= W + 2 * out - 1, ("%d%% and gap %d: %.1f px apart, %d wide"):format(size, gap, pitch, W + 2 * out))
            end
        end
    end
    noErrors()
end)

T.test("totems paper: the graphite look and the switch give Daylight UI's texts, edge and spacing back", function()
    for _, back in ipairs({ { "look", "graphite" }, { "enabled", false } }) do
        local off = L.load({ on = false })
        local plain = off.live[1]:GetWidth()
        local w = L.load()
        local b = w.live[1]
        T.truthy(b:GetWidth() > plain, "wider under Paper tags")
        set(w, back[1], back[2])
        T.eq(b:GetWidth(), plain, back[1] .. ": the width")
        T.eq(w.dressed[b].top:GetAlpha(), 1, back[1] .. ": the time")
        T.eq(w.dressed[b].ring:GetAlpha(), 1, back[1] .. ": the edge")
        T.falsy(w.ns.Totems.Houses()[b].host:IsShown(), back[1] .. ": no tag")
        noErrors()
    end
end)

T.test("totems paper: a time the game keeps secret is passed on whole, and the ink still runs", function()
    local w = L.load()
    local b = w.live[1]
    local h = w.ns.Totems.Houses()[b]
    T.eq(h.time:GetText(), "2m", "a plain time in Daylight UI's words")
    local info, said = _G.GetTotemInfo, stub.Secret("95 s")
    _G.GetTotemInfo = function(slot)
        local have, name, start, dur, icon = info(slot)
        return stub.Secret(have), stub.Secret(name), stub.Secret(start), stub.Secret(dur), icon
    end
    b.Duration.GetText = function() return said end
    local got
    h.time.SetText = function(_, t) got = t end
    h.host:GetScript("OnUpdate")(h.host, 1)
    T.truthy(rawequal(got, said), "the game's own text")
    T.truthy(h.host.bar:IsShown() and h.host.bar.__timer, "the bar runs on the client's duration")
    noErrors()
end)

T.test("totems paper: with no time shown there is no tag, and with no sweep no ink", function()
    local w = L.load()
    local h = w.ns.Totems.Houses()[w.live[1]]
    w.DUI:Set("ActionBars", "totemTimersShowTime", false)
    stub.RunTimers()
    T.falsy(h.paper.tag:IsShown())
    w.DUI:Set("ActionBars", "totemTimersSwipe", false)
    stub.RunTimers()
    T.falsy(h.paper.drain:IsShown())
    noErrors()
end)

T.test("totems: only a totem put down since the last update drops in, icon and all, in both looks", function()
    for _, look in ipairs({ "paper", "graphite" }) do
        stub.timeAnimations = true
        local w = L.load()
        w.DUI:Set("general", "motion", true)
        set(w, "look", look)
        local function update()
            local tf = _G.TotemFrame
            tf:GetScript("OnEvent")(tf, "PLAYER_TOTEM_UPDATE")
        end
        local function pass(s)      -- the world's clock is stub.now
            stub.now = (stub.now or 0) + s
            stub.RunTimers()
            H.StepFile("Totems%.lua$", s)
        end
        local function dropping()
            local slots = {}
            for _, b in ipairs(w.live) do
                if b:IsShown() and b:GetAlpha() < 1 then slots[#slots + 1] = b.slot end
            end
            return table.concat(slots, " ")
        end
        update()
        T.eq(dropping(), "", look .. ": none of those already down")
        local b = w.live[2]
        b:Hide()
        update()
        pass(1)
        b:Show()
        update()
        T.eq(dropping(), tostring(b.slot), look .. ": the new one")
        pass(0.05)
        local mid = b:GetAlpha()
        T.truthy(mid > 0, look .. ": on its way")
        update()
        T.truthy(b:GetAlpha() > 0.1 and b:GetAlpha() < 1, look .. ": another update carries on from there")
        pass(1)
        T.eq(dropping(), "", look .. ": whole")
        for _, d in ipairs(H.OnUpdateFrames()) do
            T.falsy(d.src:find("Totems%.lua$") and d.ours and not d.frame:GetParent(), look .. ": nothing runs at rest")
        end
        b:Hide()
        update()
        pass(1)
        set(w, "paperEase", 0)
        b:Show()
        update()
        T.eq(dropping(), "", look .. ": 0 ms is at once")
        stub.timeAnimations, stub.now = nil, nil
        noErrors()
    end
end)
