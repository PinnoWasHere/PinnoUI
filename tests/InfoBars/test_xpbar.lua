local stub = require("stub")

-- PenUltimate UI's experience bar (PenUltimateUI/InfoBars/XPBar.lua) on the real pinned Daylight UI info panel:
-- the stand-in taken as PenUltimate UI's module comes up, giving Daylight UI's bar back, leaving it to
-- the player when they had it off or take it back; the approved construction (xp contract) drawn
-- from the game's XP in Daylight UI's colors and text size; the reputation at the cap.

-- The game's quest log as the bar reads it, from entries { id, header, complete, ready, failed,
-- xp, collapsed }. Entries under a collapsed header count only in GetNumQuestLogEntries' second
-- return. calls counts GetInfo calls. nil takes the quest log away.
local function questLog(entries, calls)
    if not entries then
        _G.C_QuestLog, _G.GetQuestLogRewardXP = nil, nil
        return
    end
    local byId = {}
    for _, e in ipairs(entries) do if e.id then byId[e.id] = e end end
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function()
            local shown, quests = 0, 0
            for _, e in ipairs(entries) do
                if not e.collapsed then shown = shown + 1 end
                if not e.header then quests = quests + 1 end
            end
            return shown, quests
        end,
        GetInfo = function(i)
            if calls then calls.n = calls.n + 1 end
            local e = entries[i]
            return e and { questID = e.id, isHeader = e.header == true, title = e.title or "Quest" } or nil
        end,
        IsComplete = function(id) return byId[id] and byId[id].complete == true end,
        ReadyForTurnIn = function(id) return byId[id] and byId[id].ready == true end,
        IsFailed = function(id) return byId[id] and byId[id].failed == true end,
    }
    _G.GetQuestLogRewardXP = function(id) return byId[id] and byId[id].xp end
end

-- The game's XP and level as the bar reads them.
local function game(o)
    _G.UnitXP = function() return o.xp or 600 end
    _G.UnitXPMax = function() return o.max or 1000 end
    _G.GetXPExhaustion = function() return o.rested end
    _G.UnitLevel = function() return o.level or 52 end
    _G.GetMaxPlayerLevel = function() return o.cap or 60 end
    questLog(o.quests)
end

-- PenUltimate UI on Daylight UI's info panel, after login. o.classic puts the bar on the Material C
-- look (look "classic"), the construction the xp contract's sections 4.1 to 4.5 describe.
-- o.class gives the player that class token.
local function load(o)
    o = o or {}
    game(o)
    local before = o.class and function() stub.SetUnits({ player = { class = o.class, isPlayer = true } }) end
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = before })
    ns.XPBar.DEFAULTS.look = "current"
    ns.XPBar.Layout()
    if o.classic then ns.XPBar.Set("look", "classic") end
    return DUI, ns
end

local function setting(DUI, path) return DUI.API.GetSetting("InfoPanel", path) end

-- Daylight UI's stand-in answered for the cases its real one does not give in this world: no
-- handle, and a handle that leaves the bar's switch on.
local function standIn(ns, answer) ns.me.StandIn = answer end

-- == Frames: the fake client's clock and the bar's driver ==

local H = require("pu_harness")

local function driving(b) return b.frame:GetScript("OnUpdate") ~= nil end

-- One client frame of dt seconds: the clock moves, then every OnUpdate the client would run
-- now runs (H.OnUpdateFrames: shown frames only).
local function frame(dt)
    dt = dt or 1 / 60
    stub.Advance(dt)
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.frame.__scripts.OnUpdate == d.fn then d.fn(d.frame, dt) end
    end
end

-- Frames until the bar's driver stops (at most 10 s of them).
local function settle(b)
    for _ = 1, 600 do
        if not driving(b) then return end
        frame()
    end
end

T.test("xp bar: the stand-in is taken as PenUltimate UI's module comes up, and Daylight UI's bar turns off", function()
    local DUI, ns = load()
    T.truthy(ns.XPBar.StoodIn(), "held")
    T.truthy(DUI.APIReport.StoodIn("xpbar"), "Daylight UI records PenUltimate UI standing in")
    T.eq(setting(DUI, "xp.enabled"), false, "Daylight UI's bar is off")
    T.truthy(ns.XPBar.Bar() and ns.XPBar.Bar().frame:IsShown(), "PenUltimate UI's bar shows")
end)

T.test("xp bar: a bar the player had off in Daylight UI stays off and nothing is held", function()
    local DUI, ns = load()

    -- The info panel takes writes only once it is up, at login: the bar is given back, the
    -- player switches Daylight UI's bar off through its own setter, and PenUltimate UI's comes on.

    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    DUI:Set("InfoPanel", "xp.enabled", false)
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("xpbar"), "no stand-in taken")
    T.falsy(ns.XPBar.Bar() and ns.XPBar.Bar().frame:IsShown(), "no PenUltimate UI bar")
    T.eq(setting(DUI, "xp.enabled"), false, "Daylight UI's switch as the player left it")
end)

T.test("xp bar: a stand-in that does not switch Daylight UI's bar off shows no bar and is given back", function()
    local DUI, ns = load()
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    standIn(ns, function() return {} end)
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("xpbar"), "given back")
    T.falsy(ns.XPBar.Bar().frame:IsShown(), "no duplicate bar")
    T.eq(setting(DUI, "xp.enabled"), true)
end)

T.test("xp bar: no stand-in from Daylight UI shows no bar", function()
    local DUI, ns = load()
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    standIn(ns, function() return nil end)
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn())
    T.falsy(ns.XPBar.Bar().frame:IsShown())
    T.eq(setting(DUI, "xp.enabled"), true, "Daylight UI's bar stays the player's")
end)

T.test("xp bar: PenUltimate UI's Enabled off gives Daylight UI's bar back at once", function()
    local DUI, ns = load()
    ns.mod.db.enabled = false
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn())
    T.falsy(DUI.APIReport.StoodIn("xpbar"))
    T.eq(setting(DUI, "xp.enabled"), true, "the player's value back")
    T.falsy(ns.XPBar.Bar().frame:IsShown())
end)

T.test("xp bar: its mover handle is out of unlock mode while the bar is not PenUltimate UI's", function()
    local DUI, ns = load()
    local key = ns.Layout.MoverKey(ns.XPBar.KEY)
    T.truthy(DUI.Movers.InUse(key), "held: the handle shows in unlock mode")
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    T.falsy(DUI.Movers.InUse(key), "off: no handle")
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.truthy(DUI.Movers.InUse(key), "on again: the handle is back")
end)

T.test("xp bar: off gives Daylight UI's bar back at once", function()
    local DUI, ns = load()
    ns.XPBar.Apply()
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn())
    T.falsy(ns.XPBar.Bar().frame:IsShown())
    T.falsy(DUI.APIReport.StoodIn("xpbar"), "Daylight UI's bar is its own again")
    T.eq(setting(DUI, "xp.enabled"), true)
end)

T.test("xp bar: first use takes Daylight UI's bar's size and spot", function()
    local DUI, ns = load()
    DUI.DB.Positions()["infopanel.xp"] = { 0, -380 }
    DUI:Set("InfoPanel", "xp.width", 300)
    DUI:Set("InfoPanel", "xp.height", 10)
    local st = {}
    ns.XPBar.Inherit(st)
    local k = ns.Layout.PxPerUnit()
    T.eq(st.w, math.floor(300 * k + 0.5), "Daylight UI's width, in px")
    T.eq(st.h, math.floor(10 * k + 0.5))
    T.truthy(st.home and st.home.x == 0 and st.home.y == -380, "where Daylight UI's bar stood")
    T.eq(st.inherited, true, "a plain record that size adoption ran")
    -- Never moved: Daylight UI's default, the bottom center 6 units up.
    DUI.DB.Positions()["infopanel.xp"] = nil
    st = {}
    ns.XPBar.Inherit(st)
    T.eq(st.home.y, math.floor(-UIParent:GetHeight() / 2 + 10 / 2 + 6 + 0.5))
end)

T.test("xp bar: off stays off through XP events; on again takes the stand-in live", function()
    local DUI, ns = load()
    ns.XPBar.Apply()
    local b = ns.XPBar.Bar()
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    stub.FireEvent("PLAYER_XP_UPDATE")
    ns.XPBar.Draw()
    T.falsy(b.frame:IsShown(), "an XP gain doesn't bring it back")
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.truthy(ns.XPBar.StoodIn() and DUI.APIReport.StoodIn("xpbar"), "taken again without a reload")
    T.truthy(b.frame:IsShown())
end)

-- == The construction (xp contract 4.1, 4.2, 4.4, 4.5, 6) ==

local TRACK = "090A0B"

-- The bar's draw list by key, and a texture's color as "#RRGGBB".
local function drawn(b)
    local by = {}
    for _, it in ipairs(b.list or {}) do by[it.key] = it end
    return by
end

-- A texture Render.Execute once drew as a gradient keeps drawing a flat color as a gradient
-- with equal ends (a look switched on a live bar): that color, else the vertex color.
local function vertexHex(ns, t)
    local g = rawget(t, "__gradient")
    if g and g[2].r == g[3].r and g[2].g == g[3].g and g[2].b == g[3].b then
        return ns.Style.ToHex({ g[2].r, g[2].g, g[2].b })
    end
    local r, g1, b = t:GetVertexColor()
    return ns.Style.ToHex({ r, g1, b })
end

-- The top stop and the bottom piece's lower color the earned fill draws, from __gradient, the
-- fake game's record of the last SetGradient.
local function fillHex(ns, b)
    local top = rawget(b.view.jk["xp:earnedTop"], "__gradient")
    local bottom = rawget(b.view.jk["xp:earnedBottom"], "__gradient")
    local function hex(c) return ns.Style.ToHex({ c.r, c.g, c.b }) end
    return hex(top[3]), hex(bottom[2])
end

-- The colors Material C makes from earned, rested and banked bytes.
local function material(ns, earned, rested, banked)
    local c = ns.Style.XPColors(earned, rested, banked)
    return ns.Style.BytesHex(c.stops[1]), ns.Style.BytesHex(c.stops[3]), ns.Style.BytesHex(c.rested)
end

local function accentBytes(ns) return ns.Style.FloatBytes({ ns.Style.Color("accent") }) end

-- The border's items (Construct.XPDrawList's ring), by key.
local function borderItems(b)
    local out = {}
    for key, it in pairs(drawn(b)) do if key:find("^xp:border:") then out[#out + 1] = it end end
    return out
end

T.test("xp bar: the classic look draws Material C from the game's XP, with no status bar", function()
    local DUI, ns = load({ xp = 600, max = 1000, rested = 200, level = 52, classic = true })
    local b = ns.XPBar.Bar()
    T.truthy(b.frame:IsShown())
    T.isnil(b.fill, "no StatusBar")
    T.isnil(b.text, "no text above the bar")
    local W, H = b.w, b.h
    local by = drawn(b)
    local x = math.floor(W * 0.6 + 0.5)
    for _, key in ipairs({ "xp:track", "xp:rested", "xp:earnedTop", "xp:earnedBottom", "xp:trace", "xp:head" }) do
        T.truthy(by[key], key .. " in the draw list")
        T.truthy(b.view.jk[key] and b.view.jk[key]:IsShown(), key .. " drawn")
    end
    T.eq(by["xp:earnedTop"].w, x, "earned to round(W x 0.6)")
    T.eq(by["xp:rested"].x .. " " .. by["xp:rested"].w, x .. " " .. math.floor(W * 0.2 + 0.5), "rested from the earned end")
    T.eq(by["xp:head"].x, x - 1, "head at x - 1")
    T.eq(by["xp:trace"].y, H - 1, "trace on the bottom row")
    T.isnil(by["xp:banked"], "no banked lane without a quest log")
    T.eq(vertexHex(ns, b.view.jk["xp:track"]), "#" .. ns.Style.XP.track, "track")

    -- Material C's 1 px ring: the inside border at size 1 is the four sides, whole pixels.

    local ring, px = borderItems(b), 0
    for _, it in ipairs(ring) do
        T.eq(vertexHex(ns, b.view.jk[it.key]), "#" .. ns.Style.XP.border, it.key .. ": border color")
        T.eq(b.view.jk[it.key]:GetAlpha(), ns.Style.XP.borderAlpha, it.key .. ": at Style.XP.borderAlpha")
        px = px + it.w * it.h
    end
    T.eq(px, 2 * W + 2 * (H - 2), "a 1 px ring")
    T.isnil(by["xp:tick:1:1"], "no ticks")
    T.falsy(b.soft.under:IsShown(), "no bloom or shadow")
    local rested = ns.Style.FloatBytes(ns.Style.XP_COLORS.rested)
    local banked = ns.Style.FloatBytes(ns.Style.XP_COLORS.banked)
    local top, bottom, restedHex = material(ns, accentBytes(ns), rested, banked)
    T.eq(table.concat({ fillHex(ns, b) }, " "), top .. " " .. bottom, "Material C from the accent")
    T.eq(vertexHex(ns, b.view.jk["xp:rested"]), restedHex, "rested from Material C's rested color")
end)

-- Study 036 B (D10; docs/tasks/p1-xp-material.yaml).

local function gradHex(ns, t)
    local g = rawget(t, "__gradient")
    local function hex(c) return ns.Style.ToHex({ c.r, c.g, c.b }) end
    return g and (g[1] .. " " .. hex(g[2]) .. " " .. hex(g[3])) or nil
end

-- The player's Study 028 class pair as "#RRGGBB" strings.
local function classPair(ns)
    local _, token = UnitClass("player")
    local p = ns.Style.R1Class(token)
    return ns.Style.ToHex(p[1]), ns.Style.ToHex(p[2])
end

T.test("xp bar B: the curated look draws Chromatic Current: full-height segments in order, the well, the ink border, and ticks once on", function()
    local _, ns = load({ xp = 460, max = 1000, rested = 210, level = 42, quests = { { id = 1, complete = true, xp = 180 } },
        class = "MAGE" })
    local b = ns.XPBar.Bar()
    local st = ns.mod.db.instances[ns.XPBar.KEY]
    T.isnil(rawget(st, "look"), "nothing stored")
    T.eq(st.look .. " " .. st.lanes .. " " .. st.color, "current full blue", "Chromatic Current, full height, Blue")
    local W, H, by = b.w, b.h, drawn(b)
    -- Each segment runs between rounded cumulative ends, so the three tile with no gap, inside the rows the border touches.

    local e = ns.Style.XP_B.border.size

    local x, qx, rx = math.floor(W * 0.46 + 0.5), math.floor(W * 0.64 + 0.5), math.floor(W * 0.85 + 0.5)
    T.eq(table.concat({ by["xp:earned"].x, by["xp:earned"].y, by["xp:earned"].w, by["xp:earned"].h }, ","),
        table.concat({ e, e, x - e, H - 2 * e }, ","), "earned full height")
    T.eq(table.concat({ by["xp:banked"].x, by["xp:banked"].y, by["xp:banked"].w, by["xp:banked"].h }, ","),
        table.concat({ x, e, qx - x, H - 2 * e }, ","), "banked full height from the earned end")
    T.eq(table.concat({ by["xp:rested"].x, by["xp:rested"].y, by["xp:rested"].w, by["xp:rested"].h }, ","),
        table.concat({ qx, e, rx - qx, H - 2 * e }, ","), "rested from banked's end")
    T.isnil(by["xp:earnedTop"], "no Material C pieces")
    T.isnil(by["xp:trace"] or by["xp:head"], "the trace and head are off by default")
    T.eq(gradHex(ns, b.view.jk["xp:earned"]), "HORIZONTAL #0284C7 #38BDF8", "earned #0284c7 to #38bdf8")
    T.eq(gradHex(ns, b.view.jk["xp:banked"]), "HORIZONTAL " .. ns.Style.BytesHex(ns.Style.XPShade({ 73, 184, 133 }, 0.65))
        .. " #49B885", "banked ends #49b885, its start a .65 shade")
    T.eq(gradHex(ns, b.view.jk["xp:rested"]), "HORIZONTAL " .. ns.Style.BytesHex(ns.Style.XPShade({ 167, 139, 250 }, 0.63))
        .. " #A78BFA", "rested ends #a78bfa, its start a .63 shade")
    T.eq(vertexHex(ns, b.view.jk["xp:track"]), ns.Style.ToHex(ns.Style.XP_B.well), "the well")

    -- Nine ticks, #0b0d0f at .22, 1 px: each line fills one column.

    for key in pairs(by) do T.falsy(key:find("^xp:tick:"), "no ticks until they are on") end
    ns.XPBar.Set("ticks", true)
    by = drawn(b)
    local ticks = {}
    for key, it in pairs(by) do
        local i = key:match("^xp:tick:(%d+):")
        if i then
            i = tonumber(i)
            ticks[i] = (ticks[i] or 0) + 1
            T.eq(it.w .. " " .. it.alpha, "1 0.22", key .. " one column, whole")
            T.eq(vertexHex(ns, b.view.jk[key]), ns.Style.ToHex(ns.Palette.Of(ns.Style.Hex("0b0d0f"))), key .. " color")
            T.eq(it.y .. " " .. it.h, e .. " " .. H - 2 * e, key .. " full height")
        end
    end
    T.eq(#ticks, 9, "nine tick lines")
    for i = 1, 9 do T.eq(ticks[i], 1, "tick " .. i .. " is one line") end

    -- The border, inside the bar in ink, each pixel its share.

    local ink = ns.Style.ToHex(ns.Style.XP_B.ink)
    local px = 0
    for _, it in ipairs(borderItems(b)) do
        T.eq(vertexHex(ns, b.view.jk[it.key]), ink, it.key .. ": ink")
        px = px + it.w * it.h * it.alpha
    end
    T.near(px, W * H - (W - 2 * e) * (H - 2 * e), 1e-6, "its size inside the bar")
end)

T.test("xp bar B: nothing but the background lies under or over the border, at any size of it and any amount", function()
    local _, ns = load({ xp = 460, max = 1000 })
    local C, W, H = ns.Construct, 200, 21
    for _, size in ipairs({ 0.5, 1, 1.75, 2, 3.25 }) do
        local rim = math.ceil(size)
        for _, s in ipairs({ { e = 0, r = 400, q = 300 }, { e = 5, r = 0, q = 0 }, { e = 530, r = 200, q = 80 }, { e = 1000, r = 0, q = 0 } }) do
            s.max, s.known = 1000, true
            local seen = 0
            for _, it in ipairs(C.XPDrawList(W, H, s, {}, { look = "current", lanes = "full", border = { size = size, alpha = 1 },
                ticks = { count = 9, size = 1, alpha = 0.22 } })) do
                if it.key ~= "xp:track" and not it.key:find("^xp:border") then
                    seen = seen + 1
                    T.truthy(it.x >= rim and it.y >= rim and it.x + it.w <= W - rim and it.y + it.h <= H - rim,
                        ("%s at border %s, earned %d"):format(it.key, size, s.e))
                end
            end
            T.truthy(seen >= 9, "fixture: drawn")
        end
    end
    local by = {}
    for _, it in ipairs(C.XPDrawList(W, H, { e = 530, r = 0, q = 0, max = 1000 }, {}, { look = "current", border = { size = 1.75, alpha = 1 } })) do by[it.key] = it end
    T.eq(by["xp:trace"].y, H - 3, "the line under the earned part stands on the border")
end)

T.test("xp bar B: the bloom follows the earned end and the shadow sits under it, both from Construct.SoftOutline", function()
    local _, ns = load({ xp = 460, max = 1000 })
    local b = ns.XPBar.Bar()
    local k = b.scale
    local soft = b.soft
    T.truthy(soft.under:IsShown(), "the soft outlines show")
    T.eq(soft.bloom.used, 0, "no bloom until it is on")
    ns.XPBar.Set("bloom", true)
    local C = ns.Construct
    T.eq(soft.bloom.used, #C.SoftOutline(b.w, b.h, 0, C.BlurSigma(2) * k, 0, 0, 1 * k), "bloom: sigma 2, grown 1")
    T.eq(soft.shadow.used, #C.SoftOutline(b.w, b.h, 0, C.BlurSigma(2) * k, 0, 2 * k, 0), "shadow: sigma 2, 2 px down")
    local r, g, bb, a = soft.bloom.pool[1]:GetVertexColor()
    T.eq(ns.Style.ToHex({ r, g, bb }), "#38BDF8", "the bloom in the earned end color")
    T.near(a, 0.24, 1e-9, "at 24%")
    r, g, bb, a = soft.shadow.pool[1]:GetVertexColor()
    T.eq(ns.Style.ToHex({ r, g, bb }) .. " " .. a, "#000000 0.65", "the shadow black at .65")
    T.truthy(soft.under:GetFrameLevel() < b.view.layer:GetFrameLevel(), "under the bar's own textures")
    T.truthy(soft.under:GetParent() == b.frame, "inside the bar's frame, so it takes the bar's fade")

    -- Off and opacity 0 draw nothing, each layer on its own.

    ns.XPBar.Set("bloom", false)
    T.eq(soft.bloom.used, 0, "bloom off: none")
    T.truthy(soft.shadow.used > 0 and soft.under:IsShown(), "the shadow stays")
    ns.XPBar.Set("shadowAlpha", 0)
    T.eq(soft.shadow.used, 0, "shadow opacity 0: none")
    T.falsy(soft.under:IsShown(), "nothing under the bar")
    ns.XPBar.Set("bloom", true)
    ns.XPBar.Set("bloomColor", "custom")
    ns.XPBar.Set("bloomCustom", { 1, 0, 0 })
    r, g, bb = soft.bloom.pool[1]:GetVertexColor()
    T.eq(ns.Style.ToHex({ r, g, bb }), "#FF0000", "a bloom color of its own")
end)

T.test("xp bar B: each new layer's switch, color, opacity and size reach the draw list; off and opacity 0 draw nothing", function()
    local _, ns = load({ xp = 460, max = 1000, class = "MAGE" })
    local b = ns.XPBar.Bar()
    local function count(prefix)
        local n = 0
        for key in pairs(drawn(b)) do if key:find(prefix, 1, true) == 1 then n = n + 1 end end
        return n
    end
    T.truthy(count("xp:border:") > 0, "the border drawn by default")
    T.eq(count("xp:tick:"), 0, "no ticks until they are on")
    ns.XPBar.Set("ticks", true)
    T.truthy(count("xp:tick:") > 0, "ticks on")
    ns.XPBar.Set("ticks", false)
    T.eq(count("xp:tick:"), 0, "ticks off")
    ns.XPBar.Set("ticks", true)
    ns.XPBar.Set("tickAlpha", 0)
    T.eq(count("xp:tick:"), 0, "tick opacity 0")
    ns.XPBar.Reset("tickAlpha")
    ns.XPBar.Set("tickColor", { 1, 1, 1 })
    T.eq(vertexHex(ns, b.view.jk["xp:tick:1:1"]), "#FFFFFF", "tick color")
    ns.XPBar.Set("tickSize", 2)
    local w = 0
    for key, it in pairs(drawn(b)) do if key:find("^xp:tick:1:") then w = w + it.w * it.alpha / 0.22 end end
    T.near(w, 2 * b.scale, 1e-9, "tick size")
    ns.XPBar.Set("border", false)
    T.eq(count("xp:border:"), 0, "border off")
    ns.XPBar.Reset("border")
    ns.XPBar.Set("borderAlpha", 0)
    T.eq(count("xp:border:"), 0, "border opacity 0")
    ns.XPBar.Reset("borderAlpha")
    ns.XPBar.Set("borderSize", 0)
    T.eq(count("xp:border:"), 0, "border size 0")
    ns.XPBar.Set("borderSize", 2)
    local px = 0
    for _, it in ipairs(borderItems(b)) do px = px + it.w * it.h * it.alpha end
    local s = 2 * b.scale
    T.near(px, b.w * b.h - (b.w - 2 * s) * (b.h - 2 * s), 1e-6, "border size")
    ns.XPBar.Set("borderColor", "graphite")
    T.eq(vertexHex(ns, b.view.jk[borderItems(b)[1].key]), "#343E40", "Graphite")
    ns.XPBar.Set("borderColor", "class")
    T.eq(vertexHex(ns, b.view.jk[borderItems(b)[1].key]), (classPair(ns)), "the class start pigment")
    ns.XPBar.Set("borderColor", "custom")
    ns.XPBar.Set("borderCustom", { 0, 1, 0 })
    T.eq(vertexHex(ns, b.view.jk[borderItems(b)[1].key]), "#00FF00", "a border color of its own")
    ns.XPBar.Set("borderAlpha", 0.5)
    local it = borderItems(b)[1]
    T.near(b.view.jk[it.key]:GetAlpha(), it.alpha, 1e-9, "drawn at its alpha")
    T.truthy(it.alpha <= 0.5 + 1e-9, "border opacity")

    -- The curated reset: each key back to Study 036 B's value, the store emptied of it.

    local st = ns.mod.db.instances[ns.XPBar.KEY]
    for _, key in ipairs(ns.XPBar.LAYER_KEYS) do ns.XPBar.Reset(key) end
    for _, key in ipairs(ns.XPBar.LAYER_KEYS) do T.isnil(rawget(st, key), key .. " follows its default again") end
    T.eq(table.concat({ st.borderSize, st.borderAlpha, st.bloomAlpha, st.bloomBlur, st.bloomSpread, st.shadowAlpha,
        st.shadowBlur, st.shadowY, st.tickAlpha, st.tickSize }, " "),
        ns.Style.XP_B.border.size .. " 1 0.24 2 1 0.65 2 2 0.22 1", "the look's border and Study 036 B's values, its .75 px ticks at 30% as whole pixels at 22%")
end)

T.test("xp bar B: at the level cap the watched faction draws on the same material in a pair from its standing color", function()
    local _, ns = load({ level = 60, cap = 60, class = "MAGE" })
    _G.C_Reputation = { GetWatchedFactionData = function()
        return { name = "Argent Dawn", reaction = 6, currentReactionThreshold = 0, nextReactionThreshold = 1000,
                 currentStanding = 620 }
    end }
    _G.FACTION_BAR_COLORS = { [6] = { r = 73 / 255, g = 184 / 255, b = 133 / 255 } }
    ns.XPBar.Set("bloom", true)
    ns.XPBar.Set("ticks", true)
    ns.XPBar.Draw()
    local b = ns.XPBar.Bar()
    local by = drawn(b)
    T.eq(by["xp:earned"].x + by["xp:earned"].w, math.floor(b.w * 0.62 + 0.5), "the standing's share")
    T.eq(gradHex(ns, b.view.jk["xp:earned"]), "HORIZONTAL " .. ns.Style.BytesHex(ns.Style.XPShade({ 73, 184, 133 }, 0.66))
        .. " #49B885", "start a .66 shade of the standing's color")
    local r, g, bb = b.soft.bloom.pool[1]:GetVertexColor()
    T.eq(ns.Style.ToHex({ r, g, bb }), "#49B885", "the bloom in the standing's color")
    T.eq(vertexHex(ns, b.view.jk[borderItems(b)[1].key]), ns.Style.ToHex(ns.Style.XP_B.ink), "the ink border stays")
    T.truthy(by["xp:tick:1:1"] and by["xp:track"], "ticks and well as on XP")
    T.isnil(by["xp:rested"] or by["xp:banked"], "no rested or banked")
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

T.test("xp bar B: a first store takes the curated size unless the player changed Daylight UI's size", function()
    local DUI, ns = load()
    local st = {}
    ns.XPBar.Inherit(st)
    T.eq(st.w .. "x" .. st.h, ns.Geometry.ScreenPx(471) .. "x20", "Daylight UI's size at its default: the curated size")
    DUI:Set("InfoPanel", "xp.width", 300)
    st = {}
    ns.XPBar.Inherit(st)
    T.eq(st.w, math.floor(300 * ns.Layout.PxPerUnit() + 0.5), "a changed width is the player's choice")
end)

T.test("xp bar: the tags sit inside the bar, Level left and percent centered, and hide on a thin bar", function()
    local _, ns = load({ xp = 600, max = 1000, level = 52 })
    local b = ns.XPBar.Bar()
    T.eq(stub.Text(b.left), "Level 52")
    T.eq(stub.Text(b.center), "60%")
    T.truthy(b.left:IsShown() and b.center:IsShown(), "shown on a 14 px bar")
    local s = ns.Layout.Scale(b.frame)
    local p, rel, relP, x, y = b.left:GetPoint(1)
    T.eq(p .. " " .. relP, "LEFT LEFT", "start-anchored on the midline")
    T.truthy(rel == b.frame, "inside the bar")
    T.near(x, ns.Geometry.Px(b.frame, ns.Layout.Px(ns.Style.XP.tagInset, s)), 1e-9, "Style.XP.tagInset in")
    T.eq(y, 0)
    p, rel, relP, x, y = b.center:GetPoint(1)
    T.eq(p .. " " .. relP, "CENTER LEFT")
    T.near(x, ns.Geometry.Px(b.frame, math.floor(b.w / 2 + 0.5)), 1e-9, "centered at round(W / 2)")
    T.eq(y, 0)
    local st = ns.mod.db.instances[ns.XPBar.KEY]
    st.h = 8
    ns.XPBar.Layout()
    T.falsy(b.left:IsShown() or b.center:IsShown(), "under 9 px the tags hide")
    st.h = 9
    ns.XPBar.Layout()
    T.truthy(b.left:IsShown() and b.center:IsShown(), "at 9 px they show")
end)

T.test("xp bar: at the level cap the classic look draws the watched reputation in the faction color", function()
    local _, ns = load({ level = 60, cap = 60, classic = true })
    _G.C_Reputation = { GetWatchedFactionData = function()
        return { name = "Timbermaw Hold", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000,
                 currentStanding = 6000 }
    end }
    _G.FACTION_BAR_COLORS = { [5] = { r = 0, g = 0.6, b = 0.1 } }
    ns.XPBar.Draw()
    local b = ns.XPBar.Bar()
    T.truthy(b.frame:IsShown())
    local by = drawn(b)
    T.eq(by["xp:earnedTop"].w, math.floor(b.w * 0.5 + 0.5), "half the standing")
    T.isnil(by["xp:rested"], "no rested lane")
    T.eq(stub.Text(b.left), "Timbermaw Hold", "the faction name (U-X5)")
    T.eq(stub.Text(b.center), "50%")
    local top = material(ns, { 0, 153, 26 }, { 0, 0, 0 }, { 0, 0, 0 })
    T.eq((fillHex(ns, b)), top, "the faction color through Material C")
    _G.C_Reputation.GetWatchedFactionData = function() return nil end
    ns.XPBar.Draw()
    T.falsy(b.frame:IsShown(), "no watched faction at the cap: nothing to show")
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

T.test("xp bar: schema step 10 drops the stored text size and keeps size, font and spot", function()
    local _, ns = load()
    ns.mod.db.instances[ns.XPBar.KEY] = { schema = 9, textSize = 11, w = 300, h = 12, font = "Pinline450",
        home = { x = 5, y = -200 }, inherited = 2 }
    ns.XPBar.Layout()
    local st = ns.mod.db.instances[ns.XPBar.KEY]
    T.isnil(rawget(st, "textSize"), "the text size no control ever wrote is gone")
    T.eq(table.concat({ st.w, st.h, rawget(st, "font"), st.home.x, st.home.y }, ","), "300,12,Pinline450,5,-200",
        "size, font and spot kept")
    T.eq(st.schema, ns.Layout.SCHEMA)
    T.eq(ns.Layout.SCHEMA, 13)
end)

-- == Font follow (xp contract font row; ledger 1.9ah item 1; review finding L1) ==

-- The face the bar's tags were last drawn in, as a font file: the key Render.Font was given,
-- resolved as Render.Font resolves it (the stub's font families do not report a file).
local function face(ns)
    local text, seen = ns.XPBar.Bar().left, nil
    local font = ns.Render.Font
    ns.Render.Font = function(fs, key, ...) if fs == text then seen = key end return font(fs, key, ...) end
    ns.XPBar.Layout()
    ns.Render.Font = font
    return seen and ns.Media.FontFile(seen)
end

T.test("xp bar font: untouched, it draws in PenUltimate UI's General numbers font and follows a General change", function()
    local _, ns = load()
    ns.XPBar.Layout()
    local st = ns.mod.db.instances[ns.XPBar.KEY]
    T.isnil(rawget(st, "font"), "nothing stored")
    T.eq(ns.Layout.Fill(st, ns.XPBar.DEFAULTS, ns.XPBar.FOLLOW).font, ns.Media.GENERAL_NUMBERS)
    T.eq(face(ns), ns.Media.FontFile(ns.Media.GENERAL_NUMBERS), "General numbers")
    T.eq(face(ns), ns.Media.Fonts.AsapCondensed500, "Asap Condensed 500 while General numbers is untouched")
    ns.mod.db.instances[ns.Media.GENERAL_KEY] = { numberFont = "Pinline450" }
    ns.XPBar.Layout()
    T.eq(face(ns), ns.Media.Fonts.Pinline450, "a General numbers pick reaches the bar")
end)

T.test("xp bar font: step 8 drops the filled Comic Page Num; a 'general' or other pick survives", function()
    local _, ns = load()
    local function stored(font)
        ns.mod.db.instances[ns.XPBar.KEY] = { schema = 7, font = font, inherited = 2, w = 480, h = 14 }
        ns.XPBar.Layout()
        return ns.mod.db.instances[ns.XPBar.KEY]
    end
    local st = stored(ns.Style.FILLED_FONTS.numbers)
    T.eq(ns.Style.FILLED_FONTS.numbers, "Pinline450Tabular")
    T.isnil(rawget(st, "font"), "the filled font is dropped")
    T.eq(st.schema, ns.Layout.SCHEMA)
    T.eq(face(ns), ns.Media.FontFile(ns.Media.GENERAL_NUMBERS), "and the bar follows General numbers")
    st = stored("general")
    T.eq(rawget(st, "font"), "general", "Daylight UI's General pick survives")
    T.eq(face(ns), ns.Media.FontFile("general"))
    st = stored("Pinline450")
    T.eq(rawget(st, "font"), "Pinline450", "another pick survives")
    T.eq(face(ns), ns.Media.Fonts.Pinline450)
    -- A store already past step 8 keeps even the filled face: it is the player's pick by then.
    ns.mod.db.instances[ns.XPBar.KEY] = { schema = ns.Layout.SCHEMA, font = "Pinline450Tabular",
        inherited = 2, w = 480, h = 14 }
    ns.XPBar.Layout()
    T.eq(rawget(ns.mod.db.instances[ns.XPBar.KEY], "font"), "Pinline450Tabular", "a later pick of the same face stays")
end)

-- == Banked quest XP and the right tag (xp contract 4.2, 4.3, 4.4, 5) ==

-- A header, two ready quests (one complete, one ready for turn-in), a quest in progress whose
-- reward is secret, a failed quest, and a complete quest under a collapsed header, last in the
-- log: banked is 100 + 50 + 30.
local function readyLog(stub_)
    return {
        { header = true },
        { id = 1, complete = true, xp = 100 },
        { id = 2, xp = stub_ and stub_.Secret(500) or 500 },
        { id = 3, ready = true, xp = 50 },
        { id = 4, complete = true, failed = true, xp = 999 },
        { header = true, collapsed = false },
        { id = 5, complete = true, xp = 30, collapsed = true },
    }
end

local function drawnBanked(b) return drawn(b)["xp:banked"] end

T.test("xp bar banked: the read sums the ready quests, collapsed ones too; headers and quests in progress keep it known", function()
    local _, ns = load({ xp = 600, max = 1000, quests = readyLog(stub), classic = true })
    local d = ns.XPBar.Read()
    T.eq(d.known, true, "known")
    T.eq(d.banked, 180, "100 + 50 + 30; the failed and in-progress quests do not count")
    local b = ns.XPBar.Bar()
    local it = drawnBanked(b)
    T.truthy(it, "the banked lane is drawn")
    if not it then return end
    T.eq(it.x .. " " .. it.w, math.floor(b.w * 0.6 + 0.5) .. " " .. math.floor(b.w * 0.18 + 0.5), "from the earned end")
    T.eq(it.y .. " " .. it.h, math.floor(b.h * 0.56 + 0.5) .. " " .. b.h - math.floor(b.h * 0.56 + 0.5), "the quest lane")
    T.truthy(b.view.jk["xp:banked"]:IsShown(), "on screen")
end)

T.test("xp bar banked: the classic look draws the lane in the banked material from the bar's finished-quest color", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 100, quests = readyLog(), classic = true })
    local b = ns.XPBar.Bar()
    local rested = ns.Style.FloatBytes(ns.Style.XP_COLORS.rested)
    local banked = ns.Style.FloatBytes(ns.Style.XP_COLORS.banked)
    local c = ns.Style.XPColors(accentBytes(ns), rested, banked)
    T.truthy(b.view.jk["xp:banked"], "drawn")
    if not b.view.jk["xp:banked"] then return end
    T.eq(vertexHex(ns, b.view.jk["xp:banked"]), ns.Style.BytesHex(c.banked), "mix(rested material, banked, 0.75)")
end)

T.test("xp bar banked: a secret or non-number reward of a ready quest makes banked unknown and draws nothing banked", function()
    for _, reward in ipairs({ stub.Secret(100), "100", false }) do
        local _, ns = load({ quests = { { id = 1, complete = true, xp = reward }, { id = 2, complete = true, xp = 40 } } })
        local d = ns.XPBar.Read()
        T.eq(d.known, false, tostring(reward) .. ": unknown")
        T.eq(d.banked, 0, "no partial sum")
        local b = ns.XPBar.Bar()
        T.isnil(drawnBanked(b), "no lane")
        T.falsy(b.right and b.right:IsShown(), "no right tag")
    end
end)

T.test("xp bar banked: a missing source call or a count that is not a plain number makes banked unknown", function()
    local _, ns = load({ quests = { { id = 1, complete = true, xp = 100 } } })
    T.eq(ns.XPBar.Read().known, true, "known with every call there")
    _G.GetQuestLogRewardXP = nil
    T.eq(ns.XPBar.Read().known, false, "GetQuestLogRewardXP missing")
    for _, name in ipairs({ "GetNumQuestLogEntries", "GetInfo", "IsComplete", "ReadyForTurnIn", "IsFailed" }) do
        questLog({ { id = 1, complete = true, xp = 100 } })
        _G.C_QuestLog[name] = nil
        T.eq(ns.XPBar.Read().known, false, name .. " missing")
    end
    questLog({ { id = 1, complete = true, xp = 100 } })
    _G.C_QuestLog.GetNumQuestLogEntries = function() return stub.Secret(1), 1 end
    T.eq(ns.XPBar.Read().known, false, "a secret entry count")
    _G.C_QuestLog = nil
    local d = ns.XPBar.Read()
    T.eq(tostring(d.known) .. " " .. d.banked, "false 0", "no quest log")
end)

-- Each quest-log call, made to raise, reads as banked unknown: no lane, no tag, and the bar
-- draws again on the next XP event once the call works.
T.test("xp bar banked: a quest-log call that raises makes banked unknown and the bar still redraws", function()
    local names = { "GetNumQuestLogEntries", "GetInfo", "IsFailed", "IsComplete", "ReadyForTurnIn" }
    for _, name in ipairs(names) do
        local _, ns = load({ xp = 600, max = 1000, quests = { { id = 1, ready = true, xp = 100 }, { id = 2, xp = 40 } } })
        local b = ns.XPBar.Bar()
        T.truthy(drawnBanked(b), name .. ": drawn before")
        local good = _G.C_QuestLog[name]
        _G.C_QuestLog[name] = function() error("quest log " .. name) end
        local d
        local ok = pcall(function() d = ns.XPBar.Read() end)
        T.truthy(ok, name .. ": the read does not raise")
        T.eq(d and d.known, false, name .. ": unknown")
        T.eq(d and d.banked, 0, name .. ": no partial sum")
        local drew = pcall(ns.XPBar.Draw)
        T.truthy(drew, name .. ": the draw does not raise")
        T.isnil(drawnBanked(b), name .. ": no lane")
        T.falsy(b.right and b.right:IsShown(), name .. ": no right tag")
        _G.C_QuestLog[name] = good
        stub.FireEvent("PLAYER_XP_UPDATE")
        settle(b)
        T.truthy(drawnBanked(b), name .. ": drawn again after the next XP event")
    end
    local _, ns = load({ quests = { { id = 1, complete = true, xp = 100 } } })
    _G.GetQuestLogRewardXP = function() error("reward") end
    local d = ns.XPBar.Read()
    T.eq(tostring(d.known) .. " " .. d.banked, "false 0", "GetQuestLogRewardXP raising")
end)

T.test("xp bar banked: a secret quest state does not raise and the entry is not counted", function()
    local cases = { "isHeader", "IsFailed", "IsComplete", "ReadyForTurnIn" }
    for _, name in ipairs(cases) do
        local _, ns = load({ quests = { { id = 1, complete = true, xp = 100 }, { id = 2, complete = true, xp = 40 } } })
        local ql = _G.C_QuestLog
        if name == "isHeader" then
            local info = ql.GetInfo
            ql.GetInfo = function(i)
                local t = info(i)
                if t and t.questID == 1 then t.isHeader = stub.Secret(false) end
                return t
            end
        else
            local good = ql[name]
            ql[name] = function(id) if id == 1 then return stub.Secret(name ~= "IsFailed") end return good(id) end
            if name == "ReadyForTurnIn" then
                local complete = ql.IsComplete
                ql.IsComplete = function(id) if id == 1 then return false end return complete(id) end
            end
        end
        local d
        local ok = pcall(function() d = ns.XPBar.Read() end)
        T.truthy(ok, name .. ": no raise")
        T.eq(d and d.banked, 40, name .. ": the secret entry is not counted")
        T.eq(d and d.known, true, name .. ": the rest stays known")
    end
end)

T.test("xp bar banked: a known zero draws no lane and hides the right tag", function()
    local _, ns = load({ quests = { { header = true }, { id = 1, xp = 300 }, { id = 2, complete = true, xp = 0 } } })
    local d = ns.XPBar.Read()
    T.eq(d.known, true, "known")
    T.eq(d.banked, 0, "zero")
    local b = ns.XPBar.Bar()
    T.isnil(drawnBanked(b), "no lane")
    T.truthy(b.right, "the right tag exists")
    T.falsy(b.right and b.right:IsShown(), "hidden at zero")
end)

T.test("xp bar banked: banked never reads as earned; the fill and the percent stay", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    local w, pct = drawn(b)["xp:earned"].w, stub.Text(b.center)
    questLog(readyLog())
    ns.XPBar.Draw()
    T.eq(drawn(b)["xp:earned"].w, w, "the earned fill keeps its width as banked grows")
    settle(b)
    T.truthy(drawnBanked(b), "banked shows")
    T.eq(drawn(b)["xp:earned"].w, w, "the earned fill keeps its width")
    T.eq(stub.Text(b.center), pct, "the center percent stays " .. pct)
end)

T.test("xp bar banked: the right tag reads +N% XP, end-anchored 6 px in from the right, and hides on a thin bar", function()
    local _, ns = load({ xp = 600, max = 1000, quests = readyLog() })
    local b = ns.XPBar.Bar()
    T.truthy(b.right, "a right tag")
    if not b.right then return end
    T.eq(stub.Text(b.right), "+18% XP", "round(100 x 180 / 1000)")
    T.truthy(b.right:IsShown(), "shown")
    local s = ns.Layout.Scale(b.frame)
    local p, rel, relP, x, y = b.right:GetPoint(1)
    T.eq(p .. " " .. relP, "RIGHT LEFT", "end-anchored on the midline")
    T.truthy(rel == b.frame, "inside the bar")
    T.near(x, ns.Geometry.Px(b.frame, b.w - ns.Layout.Px(ns.Style.XP.tagInset, s)), 1e-9, "x = W - tagInset")
    T.eq(y, 0)
    local st = ns.mod.db.instances[ns.XPBar.KEY]
    st.h = 8
    ns.XPBar.Layout()
    T.falsy(b.right:IsShown(), "under 9 px it hides")
    st.h = 14
    ns.XPBar.Layout()
    T.truthy(b.right:IsShown(), "back on a 14 px bar")
    questLog({ { id = 1, complete = true, xp = stub.Secret(1) } })
    ns.XPBar.Draw()
    T.falsy(b.right:IsShown(), "hidden at once when banked becomes unknown")
end)

T.test("xp bar banked: the bar's banked off hides the lane and the tag at once, and on brings them back", function()
    local DUI, ns = load({ quests = readyLog() })
    local b = ns.XPBar.Bar()
    T.eq(ns.XPBar.Settings().banked, true, "on by default")
    T.truthy(drawnBanked(b), "drawn while on")
    T.truthy(ns.XPBar.Set("banked", false), "stored")
    T.isnil(drawnBanked(b), "no lane while off")
    T.falsy(b.right and b.right:IsShown(), "no right tag while off")
    T.eq(ns.XPBar.Read().known, false, "off reads as unknown")
    DUI:Set("InfoPanel", "xp.banked", true)
    T.isnil(drawnBanked(b), "Daylight UI's own switch does not reach the bar")
    ns.XPBar.Set("banked", true)
    T.truthy(b.right and b.right:IsShown(), "the right tag at once")
    settle(b)
    T.truthy(drawnBanked(b), "back on: the lane grows from 0 (xp.md 4.3)")
end)

T.test("xp bar banked: at the level cap the quest log is not read and nothing banked draws", function()
    local calls = { n = 0 }
    local _, ns = load({ level = 60, cap = 60 })
    questLog(readyLog(), calls)
    _G.C_Reputation = { GetWatchedFactionData = function()
        return { name = "Timbermaw Hold", reaction = 5, currentReactionThreshold = 0, nextReactionThreshold = 1000,
                 currentStanding = 400 }
    end }
    ns.XPBar.Draw()
    stub.FireEvent("QUEST_LOG_UPDATE")
    local b = ns.XPBar.Bar()
    T.truthy(b.frame:IsShown(), "the reputation shows")
    T.isnil(drawnBanked(b), "no banked lane")
    T.falsy(b.right and b.right:IsShown(), "no right tag")
    T.eq(calls.n, 0, "the quest log is not read")
    _G.C_Reputation = nil
end)

T.test("xp bar banked: a quest event redraws only when the banked value or known flag changed", function()
    local entries = readyLog()
    local _, ns = load({ quests = entries })
    local b = ns.XPBar.Bar()
    settle(b)
    local draws = 0
    local execute = ns.Render.Execute
    ns.Render.Execute = function(view, ...) if view == b.view then draws = draws + 1 end return execute(view, ...) end
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do
        stub.FireEvent(e)
    end
    settle(b)
    T.eq(draws, 0, "an unchanged sum does not repaint")
    entries[3].complete = true
    stub.FireEvent("QUEST_LOG_UPDATE")
    frame()
    T.truthy(draws > 0, "a quest completed: redrawn on the next frame")
    T.eq(stub.Text(b.right), "+68% XP", "680 of 1000, the actual value at once")
    settle(b)
    table.remove(entries, 2)
    stub.FireEvent("QUEST_REMOVED")
    frame()
    T.eq(stub.Text(b.right), "+58% XP", "a quest removed")
    settle(b)
    entries[3].xp = stub.Secret(50)
    stub.FireEvent("QUEST_TURNED_IN")
    frame()
    T.isnil(drawnBanked(b), "known turning false hides the lane at once")
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    draws = 0
    entries[3].xp = 50
    stub.FireEvent("QUEST_LOG_UPDATE")
    frame()
    T.eq(draws, 0, "off: the quest events are let go")
    T.falsy(driving(b))
    ns.Render.Execute = execute
end)

-- == Motion (xp contract 4.6): one snapshot per burst, glides, rollover, no work at rest ==

local GLIDE = 1500

-- The game's XP alone, leaving the quest log as it is.
local function xp(v, max, level)
    _G.UnitXP = function() return v end
    _G.UnitXPMax = function() return max or 1000 end
    _G.UnitLevel = function() return level or 52 end
end

local function now() return GetTime() * 1000 end
local function eased(from, to, ms) local p = math.min(1, ms / GLIDE) return from + (to - from) * (1 - (1 - p) ^ 3) end
-- Where the earned fill ends on the bar.
local function width(b) local it = drawn(b)["xp:earned"] or drawn(b)["xp:earnedTop"] return it and it.x + it.w or 0 end
local function widthOf(b, e, max) return math.floor(b.w * (e / (max or 1000)) + 0.5) end

-- Frames until ms have passed since t0.
local function until_(t0, ms) while now() - t0 < ms do frame() end end

T.test("xp bar motion: a burst of events reads one snapshot, on the frame after the last event", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    local reads, read = 0, ns.XPBar.Read
    ns.XPBar.Read = function(...) reads = reads + 1 return read(...) end
    xp(700)
    for _, e in ipairs({ "QUEST_TURNED_IN", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "QUEST_LOG_UPDATE" }) do
        stub.FireEvent(e)
    end
    T.eq(reads, 0, "no read inside the burst")
    T.eq(width(b), widthOf(b, 600), "nothing drawn yet")
    T.truthy(driving(b), "the driver waits for the next frame")
    frame()
    T.eq(reads, 1, "one read on the next frame")
    for _ = 1, 10 do frame() end
    T.eq(reads, 1, "the glide reads nothing more")
    settle(b)
    T.eq(reads, 1)
    _G.GetXPExhaustion = function() return 150 end
    stub.FireEvent("PLAYER_UPDATE_RESTING")
    frame()
    T.eq(reads, 2, "PLAYER_UPDATE_RESTING is heard")
    ns.XPBar.Read = read
end)

T.test("xp bar motion: an XP gain glides the fill and the percent and lands on the target; at rest no OnUpdate", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    T.falsy(driving(b), "at rest: no OnUpdate")
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    local t0 = now()
    T.eq(width(b), widthOf(b, 600), "the glide starts from the displayed width")
    until_(t0, 500)
    local e = eased(600, 800, now() - t0)
    T.near(b.motion.shown.e, e, 1e-6, "ease-out cubic over 1500 ms")
    T.eq(width(b), widthOf(b, e), "the fill draws the displayed value")
    T.eq(stub.Text(b.center), math.floor(100 * e / 1000 + 0.5) .. "%", "the percent follows the displayed value")
    T.truthy(width(b) > widthOf(b, 600) and width(b) < widthOf(b, 800), "between start and target")
    until_(t0, GLIDE)
    T.eq(width(b), widthOf(b, 800), "lands exactly on the target")
    T.eq(stub.Text(b.center), "80%")
    T.falsy(driving(b), "the driver clears itself at rest")
    local ours = 0
    for _, d in ipairs(H.OnUpdateFrames()) do if d.frame == b.frame then ours = ours + 1 end end
    T.eq(ours, 0, "no OnUpdate on the bar at rest")
end)

T.test("xp bar motion: a second gain mid-glide retargets from the displayed width", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    local t0 = now()
    until_(t0, 600)
    xp(900)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    local shown = eased(600, 800, now() - t0)
    local t = b.motion.tracks.e
    T.near(t.from, shown, 1e-6, "from the displayed value")
    T.truthy(t.from > 600 and t.from < 800, "not the start, not the old target")
    T.eq(t.to, 900)
    T.eq(width(b), widthOf(b, shown), "no jump on the retarget")
    local t1 = now()
    until_(t1, 400)
    T.near(b.motion.shown.e, eased(t.from, 900, now() - t1), 1e-6, "a fresh glide from there")
    settle(b)
    T.eq(width(b), widthOf(b, 900))
end)

T.test("xp bar motion: a level up fills the old level, then wraps and fills the new one; the tag switches at the wrap", function()
    local _, ns = load({ xp = 900, max = 1000, level = 52 })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(100, 1200, 53)
    stub.FireEvent("PLAYER_LEVEL_UP")
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    local t0 = now()
    T.eq(stub.Text(b.left), "Level 52", "phase 1 keeps the old level")
    until_(t0, 300)
    T.eq(stub.Text(b.left), "Level 52")
    T.truthy(width(b) > widthOf(b, 900) and width(b) <= b.w, "the old level fills toward its end")
    T.eq(b.motion.shown.max, 1000, "the old requirement")
    until_(t0, 0.35 * GLIDE)
    T.eq(stub.Text(b.left), "Level 53", "the new level at the wrap")
    T.eq(b.motion.shown.max, 1200, "the real new requirement")
    T.truthy(b.motion.shown.e < 100, "the new level starts from zero")
    settle(b)
    T.eq(width(b), widthOf(b, 100, 1200), "lands on the new level's value")
    T.eq(stub.Text(b.center), "8%")
    T.falsy(driving(b))
end)

T.test("xp bar motion: banked turning unknown hides the lane and the tag at once while the earned glide runs on", function()
    local entries = readyLog()
    local _, ns = load({ xp = 600, max = 1000, quests = entries })
    local b = ns.XPBar.Bar()
    settle(b)
    T.truthy(drawnBanked(b) and b.right:IsShown(), "banked shows at rest")
    xp(700)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    local start = b.motion.tracks.e.start
    until_(start / 1000, 1)
    for _ = 1, 20 do frame() end
    entries[2].xp = stub.Secret(100)
    stub.FireEvent("QUEST_LOG_UPDATE")
    frame()
    T.isnil(drawnBanked(b), "the lane hides at once")
    T.falsy(b.right:IsShown(), "the right tag hides at once")
    T.truthy(b.motion.tracks.e and b.motion.tracks.e.start == start, "the earned glide keeps its clock")
    settle(b)
    T.eq(width(b), widthOf(b, 700))
end)

T.test("xp bar motion: a quest turn-in grows the fill once; earned plus banked never counts the reward twice", function()
    local entries = { { id = 1, complete = true, xp = 200 } }
    local _, ns = load({ xp = 600, max = 1000, quests = entries })
    local b = ns.XPBar.Bar()
    settle(b)
    stub.FireEvent("QUEST_TURNED_IN")
    frame()
    T.falsy(driving(b), "the game has not moved yet: nothing to do")
    xp(800)
    table.remove(entries, 1)
    stub.FireEvent("PLAYER_XP_UPDATE")
    stub.FireEvent("QUEST_LOG_UPDATE")
    frame()
    for _ = 1, 40 do
        frame()
        local s = b.motion.shown
        T.near(s.e + s.q, 800, 1e-6, "one clock: the reward counted once")
    end
    settle(b)
    T.eq(width(b), widthOf(b, 800))
end)

T.test("xp bar motion: Daylight UI's motion off sets values at once, and stops a running glide where it ends", function()
    local DUI, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    for _ = 1, 10 do frame() end
    T.truthy(driving(b), "gliding")
    DUI:Set("general", "motion", false)
    T.falsy(ns.Daylight.MotionOn(), "Daylight UI's switch reads off")
    T.eq(width(b), widthOf(b, 800), "lands on the target in that call")
    T.eq(stub.Text(b.center), "80%")
    T.falsy(driving(b), "the driver is cleared")
    xp(900)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    T.eq(width(b), widthOf(b, 900), "the next change at once")
    T.falsy(driving(b), "no OnUpdate after it")
    DUI:Set("general", "motion", true)
end)

-- A watched faction at the cap.
local function faction(name, reaction, standing)
    _G.C_Reputation = { GetWatchedFactionData = function()
        return { name = name, reaction = reaction, currentReactionThreshold = 0, nextReactionThreshold = 1000,
                 currentStanding = standing or 400 }
    end }
    _G.FACTION_BAR_COLORS = { [4] = { r = 0.8, g = 0.8, b = 0 }, [5] = { r = 0, g = 0.6, b = 0.1 } }
end

T.test("xp bar motion: a bar hidden at the cap comes back when a faction is watched and the event fires", function()
    local _, ns = load({ level = 60, cap = 60 })
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
    local b = ns.XPBar.Bar()
    ns.XPBar.Draw()
    T.falsy(b.frame:IsShown(), "no watched faction: hidden")
    frame()
    faction("Timbermaw Hold", 5)
    stub.FireEvent("UPDATE_FACTION")
    frame()
    T.truthy(b.frame:IsShown(), "shown again")
    T.eq(stub.Text(b.left), "Timbermaw Hold")
    T.eq(width(b), widthOf(b, 400), "drawn at once, no glide")
    T.falsy(driving(b))
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

T.test("xp bar motion: a watched-faction switch with equal numbers redraws the name and color", function()
    local _, ns = load({ level = 60, cap = 60, classic = true })
    faction("Timbermaw Hold", 5)
    ns.XPBar.Draw()
    local b = ns.XPBar.Bar()
    settle(b)
    local before = fillHex(ns, b)
    faction("Cenarion Circle", 4)
    stub.FireEvent("UPDATE_FACTION")
    frame()
    T.eq(stub.Text(b.left), "Cenarion Circle", "the new name")
    T.eq((fillHex(ns, b)), (material(ns, { 204, 204, 0 }, { 0, 0, 0 }, { 0, 0, 0 })), "the new faction color")
    T.truthy(fillHex(ns, b) ~= before)
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

T.test("xp bar motion: reaching the cap switches to the reputation at once", function()
    local _, ns = load({ xp = 900, max = 1000, level = 59, cap = 60 })
    local b = ns.XPBar.Bar()
    settle(b)
    faction("Timbermaw Hold", 5, 250)
    xp(0, 1000, 60)
    stub.FireEvent("PLAYER_LEVEL_UP")
    frame()
    T.eq(stub.Text(b.left), "Timbermaw Hold", "the reputation")
    T.eq(width(b), widthOf(b, 250), "its standing at once")
    T.falsy(driving(b), "no glide")
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

T.test("xp bar motion: a setting change mid-glide redraws without restarting the glide", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 100, classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    for _ = 1, 20 do frame() end
    local track, w = b.motion.tracks.e, width(b)
    ns.XPBar.Set("restedColor", { 1, 0, 0 })
    T.eq(vertexHex(ns, b.view.jk["xp:rested"]), "#580707", "the new color at once")
    T.truthy(b.motion.tracks.e == track, "the same glide")
    T.eq(width(b), w, "the displayed width, not the target")
    settle(b)
    T.eq(width(b), widthOf(b, 800))
end)

T.test("xp bar motion: turning the bar off mid-glide clears the driver", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    frame()
    T.truthy(driving(b), "gliding")
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    T.falsy(driving(b), "no OnUpdate")
    T.isnil(b.motion, "the motion is let go")
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.eq(width(b), widthOf(b, 800), "on again: drawn at once from the game")
    T.falsy(driving(b))
end)

-- == PenUltimate UI's own settings (xp contract 4.1, 4.2, 4.4, 4.5, 4.6, 7; increment X4a) ==

local SIX = { "lanes", "tagRight", "labels", "glide", "edge", "intensity" }

local function xpStore(ns) return ns.mod.db.instances[ns.XPBar.KEY] end

-- The earned fill's three stops as drawn: top, middle (32%) and bottom.
local function stopsHex(ns, b)
    local top = rawget(b.view.jk["xp:earnedTop"], "__gradient")
    local bottom = rawget(b.view.jk["xp:earnedBottom"], "__gradient")
    local function hex(c) return ns.Style.ToHex({ c.r, c.g, c.b }) end
    return hex(top[3]) .. " " .. hex(top[2]) .. " " .. hex(bottom[2])
end

-- Material C from the classic look's curated colors at intensity and lanes.
local function materialAt(_, ns, intensity, lanes)
    local rested = ns.Style.FloatBytes(ns.Style.XP_COLORS.rested)
    local banked = ns.Style.FloatBytes(ns.Style.XP_COLORS.banked)
    return ns.Style.XPColors(accentBytes(ns), rested, banked, intensity, lanes)
end

T.test("xp bar settings: a fresh store saves none of the six after the bar is built and drawn", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    ns.XPBar.Layout()
    local st = xpStore(ns)
    for _, k in ipairs(SIX) do
        T.isnil(rawget(st, k), k .. " is not saved")
        T.truthy(ns.Layout.Follows(st, k), k .. " follows its default")
    end
    T.eq(table.concat({ st.lanes, st.tagRight, tostring(st.labels), st.glide, tostring(st.edge), st.intensity }, " "),
        "full banked true 1500 false 100", "the curated defaults: xp.md 7 with Study 036 B's full height and no edge (D10)")
end)

T.test("xp bar settings: split lanes draw rested round(0.53 H) high and banked in the split material", function()
    local DUI, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog(), classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    T.eq(drawn(b)["xp:rested"].h, b.h, "overlap: rested full height")
    T.truthy(ns.XPBar.Set("lanes", "split"), "stored")
    T.eq(drawn(b)["xp:rested"].h, math.floor(0.53 * b.h + 0.5), "rested round(0.53 H)")
    local split, overlap = materialAt(DUI, ns, 100, "split"), materialAt(DUI, ns, 100)
    T.truthy(ns.Style.BytesHex(split.banked) ~= ns.Style.BytesHex(overlap.banked), "the two materials differ")
    T.eq(vertexHex(ns, b.view.jk["xp:banked"]), ns.Style.BytesHex(split.banked), "mix(track, banked, 0.75)")
    T.eq(rawget(xpStore(ns), "lanes"), "split")
end)

T.test("xp bar settings: edge off draws no trace and no head", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    T.isnil(drawn(b)["xp:trace"] or drawn(b)["xp:head"], "off by default (Study 036 B)")
    ns.XPBar.Set("edge", true)
    T.truthy(drawn(b)["xp:trace"] and drawn(b)["xp:head"], "on: the trace and head")
    ns.XPBar.Set("edge", false)
    T.isnil(drawn(b)["xp:trace"], "no trace")
    T.isnil(drawn(b)["xp:head"], "no head")
    T.falsy(b.view.jk["xp:trace"] and b.view.jk["xp:trace"]:IsShown(), "the trace texture is not shown")
    ns.XPBar.Set("edge", true)
    T.truthy(drawn(b)["xp:trace"] and drawn(b)["xp:head"], "on again")
end)

T.test("xp bar settings: intensity 50 draws the three stops at half strength", function()
    local DUI, ns = load({ xp = 600, max = 1000, classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    local function want(c)
        return table.concat({ ns.Style.BytesHex(c.stops[1]), ns.Style.BytesHex(c.stops[2]), ns.Style.BytesHex(c.stops[3]) }, " ")
    end
    T.eq(stopsHex(ns, b), want(materialAt(DUI, ns, 100)), "full strength by default")
    ns.XPBar.Set("intensity", 50)
    T.eq(stopsHex(ns, b), want(materialAt(DUI, ns, 50)), "mix(track, earned, f x 0.5)")
    T.truthy(stopsHex(ns, b) ~= want(materialAt(DUI, ns, 100)), "not the full-strength stops")
end)

T.test("xp bar settings: labels off hides all three tags", function()
    local _, ns = load({ xp = 600, max = 1000, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    T.truthy(b.left:IsShown() and b.center:IsShown() and b.right:IsShown(), "shown by default")
    ns.XPBar.Set("labels", false)
    T.falsy(b.left:IsShown() or b.center:IsShown() or b.right:IsShown(), "no tag shown")
    xp(700)
    stub.FireEvent("PLAYER_XP_UPDATE")
    settle(b)
    T.falsy(b.left:IsShown() or b.center:IsShown() or b.right:IsShown(), "still hidden after a glide")
    ns.XPBar.Set("labels", true)
    T.truthy(b.left:IsShown() and b.center:IsShown() and b.right:IsShown(), "back")
end)

T.test("xp bar settings: the right tag shows rested as +R% Rested, or nothing", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    T.eq(stub.Text(b.right), "+18% XP", "banked by default")
    ns.XPBar.Set("tagRight", "rested")
    T.eq(stub.Text(b.right), "+20% Rested", "round(100 x 200 / 1000), the actual rested value")
    T.truthy(b.right:IsShown(), "shown while r > 0")
    _G.GetXPExhaustion = function() return 1500 end
    ns.XPBar.Draw()
    T.eq(stub.Text(b.right), "+150% Rested", "R is not clamped at 100")
    _G.GetXPExhaustion = function() return nil end
    ns.XPBar.Draw()
    T.falsy(b.right:IsShown(), "no rested: hidden")
    ns.XPBar.Set("tagRight", "none")
    _G.GetXPExhaustion = function() return 200 end
    ns.XPBar.Draw()
    settle(b)
    T.falsy(b.right:IsShown(), "None hides the right tag")
    T.truthy(b.left:IsShown() and b.center:IsShown(), "the other tags stay")
end)

T.test("xp bar settings: the rested tag never shows at the level cap", function()
    local _, ns = load({ level = 60, cap = 60, rested = 300 })
    faction("Timbermaw Hold", 5)
    ns.XPBar.Set("tagRight", "rested")
    ns.XPBar.Draw()
    local b = ns.XPBar.Bar()
    T.truthy(b.frame:IsShown(), "the reputation shows")
    T.falsy(b.right:IsShown(), "no rested tag at the cap")
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

T.test("xp bar settings: a set key is stored and survives a rebuild; a reset removes it", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    ns.XPBar.Set("lanes", "split")
    ns.XPBar.Set("edge", false)
    T.eq(rawget(xpStore(ns), "lanes"), "split")
    T.eq(rawget(xpStore(ns), "edge"), false, "false is stored")

    -- A reload: the saved table comes back as plain keys, with no metatable.

    local saved = {}
    for k, v in pairs(xpStore(ns)) do saved[k] = v end
    ns.mod.db.instances[ns.XPBar.KEY] = saved
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.eq(drawn(b)["xp:rested"].h, math.floor(0.53 * b.h + 0.5), "split after the rebuild")
    T.isnil(drawn(b)["xp:trace"], "edge off after the rebuild")
    T.isnil(rawget(xpStore(ns), "intensity"), "an unset key is still not saved")
    ns.XPBar.Reset("lanes")
    T.isnil(rawget(xpStore(ns), "lanes"), "the reset removes the stored value")
    T.eq(xpStore(ns).lanes, "overlap", "and the key follows its default")
    T.eq(drawn(b)["xp:rested"].h, b.h, "drawn in overlap at once")
    ns.XPBar.Reset("edge")
    T.truthy(drawn(b)["xp:trace"], "the edge back")
end)

T.test("xp bar settings: a reset of glide brings back 1500 ms for the next glide", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    ns.XPBar.Set("glide", 500)
    xp(700)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    T.eq(b.motion.tracks.e.ms, 500, "the stored glide")
    settle(b)
    ns.XPBar.Reset("glide")
    T.isnil(rawget(xpStore(ns), "glide"))
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    T.eq(b.motion.tracks.e.ms, 1500, "the default glide again")
    settle(b)

    -- A motion rebuilt after a failed read takes the glide in force.

    ns.XPBar.Set("glide", 800)
    _G.UnitXP = function() return "x" end
    ns.XPBar.Draw()
    T.isnil(b.motion, "a failed read lets the motion go")
    xp(800)
    ns.XPBar.Draw()
    T.eq(b.motion.glide, 800, "the new motion takes the stored glide")
end)

T.test("xp bar settings: a set while the bar is off or hidden is stored and raises nothing", function()
    local _, ns = load({ xp = 600, max = 1000, classic = true })
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    local ok, stored = pcall(ns.XPBar.Set, "intensity", 60)
    T.truthy(ok, "off: no raise")
    T.truthy(stored, "off: stored")
    T.eq(rawget(xpStore(ns), "intensity"), 60)
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    local b = ns.XPBar.Bar()
    T.eq(b.palette and ns.Style.BytesHex(b.palette.stops[1]), ns.Style.BytesHex(ns.Style.XPColors(b.colors.earned,
        b.colors.rested, b.colors.banked, 60).stops[1]), "on again: drawn at the stored intensity")

    -- Hidden at the cap with no watched faction.

    _G.UnitLevel = function() return 60 end
    _G.C_Reputation = nil
    ns.XPBar.Draw()
    T.falsy(b.frame:IsShown(), "hidden")
    ok, stored = pcall(ns.XPBar.Set, "labels", false)
    T.truthy(ok and stored, "hidden: stored without a raise")
    T.eq(rawget(xpStore(ns), "labels"), false)
end)

T.test("xp bar settings: before PenUltimate UI's settings exist the defaults are never written", function()
    local _, ns = load()
    local mod = ns.mod
    ns.mod = {}
    local ok, stored = pcall(ns.XPBar.Set, "lanes", "split")
    ns.mod = mod
    T.truthy(ok, "no raise")
    T.falsy(stored, "nothing stored")
    T.eq(ns.XPBar.DEFAULTS.lanes, "full", "the code's default is unchanged")
end)

T.test("xp bar settings: glide 0 lands a running glide at once and keeps the next change immediate", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    for _ = 1, 10 do frame() end
    T.truthy(driving(b), "gliding")
    ns.XPBar.Set("glide", 0)
    T.eq(width(b), widthOf(b, 800), "landed in that call")
    T.falsy(driving(b), "the driver is cleared")
    xp(900)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    T.eq(width(b), widthOf(b, 900), "the next change at once")
    T.falsy(driving(b), "no OnUpdate after it")
end)

T.test("xp bar settings: a glide change mid-glide does not restart the earned track", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    xp(800)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    for _ = 1, 20 do frame() end
    local track, w = b.motion.tracks.e, width(b)
    T.truthy(w > widthOf(b, 600), "under way")
    ns.XPBar.Set("glide", 2000)
    T.truthy(b.motion.tracks.e == track, "the same track")
    T.eq(width(b), w, "no jump back to the start")
    T.eq(b.motion.glide, 2000, "the motion holds the new glide")
    T.truthy(driving(b), "still gliding")
    settle(b)
    T.eq(width(b), widthOf(b, 800))
    xp(900)
    stub.FireEvent("PLAYER_XP_UPDATE")
    frame()
    T.eq(b.motion.tracks.e.ms, 2000, "the next glide takes the new value")
end)

T.test("xp bar settings: an out-of-range value is clamped and an unknown key or value is refused", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local st = xpStore(ns)
    ns.XPBar.Set("glide", 5000)
    T.eq(rawget(st, "glide"), 2500, "glide to 2500")
    ns.XPBar.Set("glide", -10)
    T.eq(rawget(st, "glide"), 0, "glide to 0")
    ns.XPBar.Set("intensity", 5)
    T.eq(rawget(st, "intensity"), 20, "intensity to 20")
    ns.XPBar.Set("intensity", 150)
    T.eq(rawget(st, "intensity"), 150, "150 is taken (ledger 1.9aq item 2)")
    ns.XPBar.Set("intensity", 999)
    T.eq(rawget(st, "intensity"), 300, "intensity to 300")
    T.falsy(ns.XPBar.Set("lanes", "diagonal"), "a value outside the choices is refused")
    T.isnil(rawget(st, "lanes"), "and not stored")
    T.falsy(ns.XPBar.Set("edge", "yes"), "a switch takes true or false")
    T.isnil(rawget(st, "edge"))
    T.falsy(ns.XPBar.Set("intensity", 0 / 0), "not a number")
    T.eq(rawget(st, "intensity"), 300)
    -- Since X4b-1 the setter takes w, h and font too: font takes only a string.

    for _, k in ipairs({ "font", "textSize", "ticks", "bogus" }) do
        local before = rawget(st, k)
        T.falsy(ns.XPBar.Set(k, 1), k .. " is refused")
        T.eq(rawget(st, k), before, k .. " unchanged")
    end
    T.falsy(ns.XPBar.Reset("textSize"), "a reset of another key is refused")
    T.falsy(ns.XPBar.Reset("bogus"))
    st.w = 300
    ns.XPBar.ResetPart("size")
    local resetW = rawget(st, "w")
    st.w = 300
    T.truthy(ns.XPBar.Reset("w"), "a reset of the width is taken")
    T.eq(rawget(st, "w"), resetW, "the reset width, as Reset size gives it")
end)

-- == The engine for the XP Settings page (increment X4b-1) ==

-- Counts every game call the bar reads XP, the level and the quest log through.
local function countReads()
    local n = { calls = 0 }
    for _, name in ipairs({ "UnitXP", "UnitXPMax", "GetXPExhaustion", "UnitLevel", "GetMaxPlayerLevel", "GetQuestLogRewardXP" }) do
        local f = rawget(_G, name)
        if f then _G[name] = function(...) n.calls = n.calls + 1 return f(...) end end
    end
    local QL = rawget(_G, "C_QuestLog")
    for name, f in pairs(QL or {}) do QL[name] = function(...) n.calls = n.calls + 1 return f(...) end end
    return n
end

T.test("xp bar setter: w, h and font are stored and lay the bar out with no game read", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    local seen
    local font = ns.Render.Font
    ns.Render.Font = function(fs, key, ...) if fs == b.left then seen = key end return font(fs, key, ...) end
    local reads = countReads()
    local s = ns.Layout.Scale(b.frame)
    T.truthy(ns.XPBar.Set("w", 600), "w stored")
    T.eq(rawget(xpStore(ns), "w"), 600)
    T.eq(b.w, ns.Layout.Px(600, s), "laid out at the new width")
    T.near(b.frame:GetWidth(), ns.Geometry.Px(b.frame, ns.Layout.Px(600, s)), 1e-9, "the frame sized")
    T.eq(drawn(b)["xp:earned"].x + drawn(b)["xp:earned"].w, math.floor(b.w * 0.6 + 0.5), "repainted at the new width")
    local _, _, _, x = b.right:GetPoint(1)
    T.near(x, ns.Geometry.Px(b.frame, b.w - ns.Layout.Px(ns.Style.XP.tagInset, s)), 1e-9, "the right tag re-anchored")
    _, _, _, x = b.center:GetPoint(1)
    T.near(x, ns.Geometry.Px(b.frame, math.floor(b.w / 2 + 0.5)), 1e-9, "the percent re-centered")
    T.truthy(ns.XPBar.Set("h", 20), "h stored")
    T.eq(rawget(xpStore(ns), "h"), 20)
    T.eq(b.h, math.max(1, ns.Layout.Px(20, s)), "laid out at the new height")
    T.eq(drawn(b)["xp:earned"].h, b.h - 2 * ns.Style.XP_B.border.size, "the fill at the new height, inside the border")
    T.truthy(ns.XPBar.Set("h", 5), "a thin bar")
    T.falsy(b.left:IsShown() or b.center:IsShown() or b.right:IsShown(), "the tags hide under 9 px")
    ns.XPBar.Set("h", 14)
    T.truthy(b.left:IsShown() and b.center:IsShown(), "and show again")
    T.truthy(ns.XPBar.Set("font", "Pinline450"), "font stored")
    T.eq(rawget(xpStore(ns), "font"), "Pinline450")
    T.eq(seen, "Pinline450", "the tags take the new font")
    ns.Render.Font = font
    T.eq(reads.calls, 0, "no game read during the sets")
    T.falsy(driving(b), "no driver started")
end)

T.test("xp bar setter: w and h clamp to the limits; an empty or non-string font is refused", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local st = xpStore(ns)
    ns.XPBar.Set("w", 1)
    T.eq(rawget(st, "w"), ns.XPBar.MIN_W, "w to the minimum")
    ns.XPBar.Set("w", 99999)
    T.eq(rawget(st, "w"), ns.XPBar.MAX_W, "w to the maximum")
    ns.XPBar.Set("h", 0)
    T.eq(rawget(st, "h"), ns.XPBar.MIN_H, "h to the minimum")
    ns.XPBar.Set("h", 999)
    T.eq(rawget(st, "h"), ns.XPBar.MAX_H, "h to the maximum")
    ns.XPBar.Set("w", 333.5)
    T.eq(rawget(st, "w"), 333.5, "stored as given inside the limits")
    T.falsy(ns.XPBar.Set("w", "wide"), "a width that is not a number")
    T.falsy(ns.XPBar.Set("h", 0 / 0), "a height that is not a number")
    T.eq(rawget(st, "w"), 333.5)
    T.falsy(ns.XPBar.Set("font", ""), "an empty font")
    T.falsy(ns.XPBar.Set("font", true), "a font that is not a string")
    T.isnil(rawget(st, "font"), "no font stored")
end)

T.test("xp bar setter: Set(key, nil) and Reset(key) put a key back; an unknown key is refused", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local b = ns.XPBar.Bar()
    settle(b)
    local st = xpStore(ns)
    local values = { lanes = "split", tagRight = "none", labels = false, glide = 400, edge = false, intensity = 60,
        font = "Pinline450" }
    for k, v in pairs(values) do
        T.truthy(ns.XPBar.Set(k, v), k .. " stored")
        T.truthy(ns.XPBar.Set(k, nil), k .. ": Set(key, nil) is taken")
        T.isnil(rawget(st, k), k .. ": Set(key, nil) removes it")
        T.truthy(ns.Layout.Follows(st, k), k .. " follows its default again")
        ns.XPBar.Set(k, v)
        T.truthy(ns.XPBar.Reset(k), k .. ": Reset is taken")
        T.isnil(rawget(st, k), k .. ": Reset removes it")
    end
    st.w, st.h = 300, 12
    ns.XPBar.ResetPart("size")
    local w0, h0 = rawget(st, "w"), rawget(st, "h")
    for _, k in ipairs({ "w", "h" }) do
        ns.XPBar.Set("w", 700)
        ns.XPBar.Set("h", 30)
        T.truthy(ns.XPBar.Set(k, nil), k .. ": Set(key, nil) is taken")
        T.eq(rawget(st, k), k == "w" and w0 or h0, k .. " back to the reset size")
        T.eq(rawget(st, k == "w" and "h" or "w"), k == "w" and 30 or 700, "the other dimension stays")
    end
    T.eq(b.w, ns.Layout.Px(700, ns.Layout.Scale(b.frame)), "laid out after the reset")
    T.falsy(ns.XPBar.Set("bogus", nil), "an unknown key is refused")
    T.falsy(ns.XPBar.Set("textSize", nil))
end)

-- A world with no info panel: the stand-in is never taken, so the bar is never built.
local function unbuilt()
    game({ xp = 600, max = 1000 })
    local _, ns = stub.LoadPlugin({ module = true })
    return ns
end

T.test("xp bar settings read: with no saved store it reads the defaults, creates nothing and copies nothing", function()
    local ns = unbuilt()
    T.isnil(ns.XPBar.Bar(), "the bar was never built")
    T.isnil(ns.mod.db.instances and ns.mod.db.instances[ns.XPBar.KEY], "no store yet")
    local inherits, inherit = 0, ns.XPBar.Inherit
    ns.XPBar.Inherit = function(...) inherits = inherits + 1 return inherit(...) end
    local t, live = ns.XPBar.Settings()
    ns.XPBar.Inherit = inherit
    T.falsy(live, "not the live store")
    T.isnil(ns.mod.db.instances and ns.mod.db.instances[ns.XPBar.KEY], "no store created")
    T.eq(inherits, 0, "no first size adoption")
    T.truthy(t ~= ns.XPBar.DEFAULTS, "a separate table")
    local D = ns.XPBar.DEFAULTS
    local width = D.w
    for _, k in ipairs({ "w", "h", "font", "lanes", "tagRight", "labels", "glide", "edge", "intensity" }) do
        T.eq(t[k], D[k], k .. " reads its default")
    end
    T.eq(t.home.x .. "," .. t.home.y, D.home.x .. "," .. D.home.y)
    rawset(t, "w", 999)
    rawset(t, "lanes", "split")
    t.home.x = 77
    T.eq(D.w, width, "the code's width is unchanged")
    T.eq(D.lanes, "full", "the code's lanes are unchanged")
    T.eq(D.home.x, 0, "the code's spot is unchanged")
    T.isnil(rawget(ns.XPBar.Settings(), "lanes"), "the next read starts clean")
end)

T.test("xp bar settings read: a saved store is returned with its values and the followed defaults, the bar never built", function()
    local ns = unbuilt()
    ns.mod.db.instances = ns.mod.db.instances or {}
    local saved = { schema = ns.Layout.SCHEMA, w = 300, h = 12, home = { x = 5, y = -200 }, inherited = 1, lanes = "split" }
    ns.mod.db.instances[ns.XPBar.KEY] = saved
    local inherits, inherit = 0, ns.XPBar.Inherit
    ns.XPBar.Inherit = function(...) inherits = inherits + 1 return inherit(...) end
    local t, live = ns.XPBar.Settings()
    ns.XPBar.Inherit = inherit
    T.isnil(ns.XPBar.Bar(), "the bar was never built")
    T.truthy(live, "the live store")
    T.truthy(t == saved, "the saved table itself")
    T.eq(inherits, 0, "no copy runs, though the store's copy is an older one")
    T.eq(table.concat({ t.inherited, t.w, t.h, t.home.x, t.home.y }, ","), "1,300,12,5,-200",
        "inherited, size and spot unchanged")
    T.eq(t.lanes, "split", "a stored value")
    T.eq(t.glide, ns.XPBar.DEFAULTS.glide, "a followed key reads its default")
    T.eq(t.font, ns.XPBar.DEFAULTS.font)
    T.isnil(rawget(t, "glide"), "and is not written")
end)

T.test("xp bar scale reset: puts a changed piece scale back, before the bar is made too", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local key = ns.Layout.MoverKey(ns.XPBar.KEY)
    local M = ns.Daylight.Mover
    M.SetPieceScale(key, 1.5)
    T.truthy(math.abs(M.PieceScale(key) - 1.5) < 1e-6, "changed")
    T.truthy(ns.XPBar.ResetPart("scale"), "reset")
    T.truthy(math.abs(M.PieceScale(key) - 1) < 1e-6, "back to 1")
    local none = unbuilt()
    none.Daylight.Mover.SetPieceScale(key, 1.5)
    T.truthy(math.abs(none.Daylight.Mover.PieceScale(key) - 1.5) < 1e-6, "saved with no bar")
    T.truthy(none.XPBar.ResetPart("scale"), "reset")
    T.truthy(math.abs(none.Daylight.Mover.PieceScale(key) - 1) < 1e-6, "back to 1")
    T.isnil(none.mod.db.instances and none.mod.db.instances[none.XPBar.KEY], "and no store made")
end)

-- The helpers on fixture values: shown values s, the read d, the bar's options.
local function fixture(o)
    o = o or {}
    local s = { e = 600, r = 200, q = 180, max = 1000, level = 52, known = o.known ~= false, rep = o.rep == true }
    local d = { value = 600, max = 1000, rested = o.rested or 200, banked = 180, known = o.known ~= false, level = 52,
        label = "Level 52", rep = o.rep }
    if o.rep then
        s.r, s.q, d.rested, d.banked, d.label = 0, 0, 0, 0, "Timbermaw Hold"
    end
    return s, d
end

local function opts(o)
    local t = { lanes = "overlap", edge = true, labels = true, tagRight = "banked", borderSize = 1, borderAlpha = 1 }
    for k, v in pairs(o or {}) do t[k] = v end
    return t
end

T.test("xp bar helpers: the draw list from fixture values, with no bar and no game", function()
    local ns = unbuilt()
    for _, name in ipairs({ "UnitXP", "UnitXPMax", "GetXPExhaustion", "UnitLevel", "GetMaxPlayerLevel" }) do
        _G[name] = function() error("the game was read") end
    end
    local palette = ns.Style.XPColors({ 120, 90, 200 }, { 40, 60, 80 }, { 200, 150, 60 })
    local W, H = 400, 14
    local function by(list)
        local t = {}
        for _, it in ipairs(list) do if it.key then t[it.key] = it end end
        return t
    end
    local s = fixture()
    local list = by(ns.XPBar.DrawList(W, H, s, palette, opts()))
    T.eq(list["xp:earnedTop"].w, 240, "earned to round(W x 0.6)")
    T.eq(list["xp:rested"].x .. " " .. list["xp:rested"].w .. " " .. list["xp:rested"].h, "240 80 14", "rested after it")
    T.eq(list["xp:banked"].x .. " " .. list["xp:banked"].w, "240 72", "banked after it")
    T.truthy(list["xp:trace"] and list["xp:head"], "the edge")
    list = by(ns.XPBar.DrawList(W, H, fixture({ known = false }), palette, opts()))
    T.isnil(list["xp:banked"], "banked unknown: no lane")
    list = by(ns.XPBar.DrawList(W, H, s, palette, opts({ lanes = "split", edge = false })))
    T.eq(list["xp:rested"].h, math.floor(0.53 * H + 0.5), "split lanes")
    T.isnil(list["xp:trace"], "edge off: no trace")
    T.isnil(list["xp:head"], "edge off: no head")
    local same = ns.Construct.XPDrawList(W, H, s, ns.Style.XPContext(palette), { host = "xp", lanes = "overlap", edge = true,
        border = { size = 1, alpha = 1 }, ticks = { count = 9, size = 0 } })
    local mine = ns.XPBar.DrawList(W, H, s, palette, opts())
    T.eq(#mine, #same, "the construction's own list")
    for i, it in ipairs(same) do
        T.eq(table.concat({ mine[i].key, mine[i].x, mine[i].y, mine[i].w, mine[i].h }, " "),
            table.concat({ it.key, it.x, it.y, it.w, it.h }, " "), it.key)
    end
end)

T.test("xp bar helpers: the tags from fixture values, with no bar and no game", function()
    local ns = unbuilt()
    for _, name in ipairs({ "UnitXP", "UnitXPMax", "GetXPExhaustion", "UnitLevel", "GetMaxPlayerLevel" }) do
        _G[name] = function() error("the game was read") end
    end
    local function tags(o, fx, thin)
        local s, d = fixture(fx)
        local t = ns.XPBar.Tags(s, d, opts(o), thin == true)
        local out = {}
        for _, k in ipairs({ "left", "center", "right" }) do
            local shown = t[k .. "Shown"]
            out[#out + 1] = shown and t[k] or "-"
        end
        return table.concat(out, "|")
    end
    T.eq(tags(), "Level 52|60%|+18% XP", "partial XP with rested and banked")
    T.eq(tags(nil, { known = false }), "Level 52|60%|-", "banked unknown: no right tag")
    T.eq(tags({ labels = false }), "-|-|-", "labels off")
    T.eq(tags({ tagRight = "rested" }), "Level 52|60%|+20% Rested", "the rested tag")
    T.eq(tags({ tagRight = "rested" }, { rested = 0 }), "Level 52|60%|-", "no rested: no tag")
    T.eq(tags({ tagRight = "none" }), "Level 52|60%|-", "none")
    T.eq(tags(nil, nil, true), "-|-|-", "the thin bar")
    T.eq(tags({ tagRight = "rested" }, { rep = true }), "Timbermaw Hold|60%|-", "reputation at the cap")
end)

-- == PenUltimate UI's replacements (ledger 1.9ap, 1.9aq; xp contract 7; increment X7) ==

-- Daylight UI's XP rows away from their defaults, set through its own setter as a player who
-- changed them in Daylight UI's options has them. Its public setter refuses them while PenUltimate UI
-- stands in.
local THEIRS = { ["xp.textSize"] = 20, ["xp.color"] = "class", ["xp.restedColor"] = { 1, 0, 0 },
    ["xp.bankedColor"] = { 0, 0, 1 }, ["xp.banked"] = false, ["xp.ownFade"] = true, ["xp.fade.mode"] = "ooc",
    ["xp.fade.alpha"] = 0.3 }

local function theirs(DUI, list)
    for path, v in pairs(list or THEIRS) do DUI:Set("InfoPanel", path, v) end
end

-- The replacement keys stored only once set, and a value of each off its default.
local REPLACED = { "tagSize", "color", "customColor", "restedColor", "bankedColor", "banked", "trackColor", "trackAlpha" }
local VALUES = { tagSize = 20, color = "class", customColor = { 1, 1, 1 }, restedColor = { 1, 0, 0 },
    bankedColor = { 0, 0, 1 }, banked = false, trackColor = { 0.2, 0.3, 0.4 }, trackAlpha = 0.5, intensity = 250 }
local FADE_FIELDS = { "mode", "opacity", "alpha", "mouseover", "target", "targetEnemy", "delay" }

local function show(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- Every value Daylight UI's info panel saves, as text.
local function daylightValues(DUI) return show(DUI:GetModule("InfoPanel").db) end

-- The px the tags draw at for a text size in Daylight UI's units.
local function tagPx(ns, b, units)
    return math.max(4, ns.Layout.Px(math.floor(units * ns.Layout.PxPerUnit() + 0.5), ns.Layout.Scale(b.frame)))
end

-- The size the left tag is drawn at after a layout.
local function tagSize(ns, b)
    local seen
    local font = ns.Render.Font
    ns.Render.Font = function(fs, key, px, ...) if fs == b.left then seen = px end return font(fs, key, px, ...) end
    ns.XPBar.Layout()
    ns.Render.Font = font
    return seen
end

local function bytesHex(ns, c) return ns.Style.BytesHex(ns.Style.FloatBytes(c)) end

local function stopsOf(ns, c)
    return table.concat({ ns.Style.BytesHex(c.stops[1]), ns.Style.BytesHex(c.stops[2]), ns.Style.BytesHex(c.stops[3]) }, " ")
end

-- Material C as the bar's settings draw it on the classic look.
local function curated(ns, earned, intensity, lanes, track)
    local X = ns.Style.XP_COLORS
    return ns.Style.XPColors(earned or accentBytes(ns), ns.Style.FloatBytes(X.rested),
        ns.Style.FloatBytes(X.banked), intensity, lanes, track)
end

T.test("xp bar replacements: an untouched store draws the curated defaults whatever Daylight UI holds", function()
    local DUI, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    T.eq(rawget(xpStore(ns), "adopted"), true, "adopted at login, Daylight UI's defaults copying nothing")
    theirs(DUI)
    T.eq(tagSize(ns, b), tagPx(ns, b, 9), "9 units, not Daylight UI's 20")
    ns.XPBar.Draw()
    settle(b)
    T.eq(ns.Style.BytesHex(b.colors.earned), "#38BDF8", "Blue, not Daylight UI's class color")
    T.eq(gradHex(ns, b.view.jk["xp:earned"]), "HORIZONTAL #0284C7 #38BDF8", "the Blue pair")
    T.eq(gradHex(ns, b.view.jk["xp:rested"]):sub(-7), "#A78BFA", "the curated rested color")
    T.truthy(drawnBanked(b), "banked shows: Daylight UI's switch off does not reach the bar")
    T.eq(gradHex(ns, b.view.jk["xp:banked"]):sub(-7), "#49B885", "the curated finished-quest color")
    T.eq(vertexHex(ns, b.view.jk["xp:track"]), ns.Style.ToHex(ns.Style.XP_B.well), "the curated well")
    T.eq(b.view.jk["xp:track"]:GetAlpha(), 1, "opaque")
    T.eq(xpStore(ns).fade.mode, "never", "the curated fade")
    for _, k in ipairs(REPLACED) do T.isnil(rawget(xpStore(ns), k), k .. " is not stored") end
end)

T.test("xp bar replacements: a set key draws its value", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog(), classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    T.truthy(ns.XPBar.Set("tagSize", 20), "tagSize stored")
    T.eq(tagSize(ns, b), tagPx(ns, b, 20), "the tags at 20 units")
    T.truthy(ns.XPBar.Set("color", "class"), "color stored")
    T.eq(ns.Style.BytesHex(b.colors.earned), bytesHex(ns, { ns.Style.Color("class") }), "Class color")
    T.eq(stopsHex(ns, b), stopsOf(ns, curated(ns, ns.Style.FloatBytes({ ns.Style.Color("class") }))), "Material C from it")
    ns.XPBar.Set("color", "custom")
    T.eq(ns.Style.BytesHex(b.colors.earned), ns.Style.BytesHex(accentBytes(ns)), "One color starts where the bar is")
    T.truthy(ns.XPBar.Set("customColor", { 1, 1, 1 }), "customColor stored")
    T.eq(ns.Style.BytesHex(b.colors.earned), "#FFFFFF", "One color")
    T.truthy(ns.XPBar.Set("restedColor", { 1, 0, 0 }), "restedColor stored")
    T.eq(vertexHex(ns, b.view.jk["xp:rested"]), "#580707", "mix(track, #FF0000, 0.32)")
    T.truthy(ns.XPBar.Set("bankedColor", { 0, 0, 1 }), "bankedColor stored")
    T.eq(vertexHex(ns, b.view.jk["xp:banked"]), ns.Style.BytesHex(ns.Style.Blend(ns.Style.Bytes("580707"), { 0, 0, 255 }, 0.75)),
        "mix(rested material, #0000FF, 0.75)")
    T.truthy(ns.XPBar.Set("banked", false), "banked stored")
    T.isnil(drawnBanked(b), "no lane")
    T.falsy(b.right:IsShown(), "no right tag")
    T.falsy(ns.XPBar.Set("color", "gradient"), "a gradient mode is no choice")
    T.falsy(ns.XPBar.Set("restedColor", "red"), "a color is a table")
    T.falsy(ns.XPBar.Set("tagSize", "big"), "a size is a number")
    ns.XPBar.Set("tagSize", 99)
    T.eq(rawget(xpStore(ns), "tagSize"), 40, "clamped to Daylight UI's 7..40")
end)

T.test("xp bar replacements: Set then Reset gives each key its curated default and leaves the others", function()
    local DUI, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog(), classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    theirs(DUI)
    local st = xpStore(ns)
    for k, v in pairs(VALUES) do T.truthy(ns.XPBar.Set(k, v), k .. " stored") end
    for k in pairs(VALUES) do
        local others = {}
        for o in pairs(VALUES) do if o ~= k then others[o] = show(rawget(st, o)) end end
        T.truthy(ns.XPBar.Reset(k), k .. " reset")
        T.isnil(rawget(st, k), k .. ": nothing stored")
        T.eq(show(st[k]), show(ns.Layout.Default(st, ns.XPBar.DEFAULTS, k)), k .. ": its curated default")
        for o, was in pairs(others) do T.eq(show(rawget(st, o)), was, k .. "'s reset leaves " .. o) end
        ns.XPBar.Set(k, VALUES[k])
    end
    for _, k in ipairs(REPLACED) do ns.XPBar.Reset(k) end
    ns.XPBar.Reset("intensity")
    T.eq(st.tagSize, 9, "9 units, not Daylight UI's 20")
    T.eq(st.color, "accent", "Accent color, not Daylight UI's class")
    T.eq(show(st.customColor), show({ ns.Style.Color("accent") }), "One color's default is the accent now")
    T.eq(bytesHex(ns, st.restedColor), bytesHex(ns, ns.Style.XP_COLORS.rested), "the classic look's rested color")
    T.eq(bytesHex(ns, st.bankedColor), bytesHex(ns, ns.Style.XP_COLORS.banked), "the classic look's finished-quest color")
    T.eq(st.banked, true, "on, not Daylight UI's off")
    T.eq(bytesHex(ns, st.trackColor), "#" .. TRACK, "the curated track")
    T.eq(st.trackAlpha, 1)
    settle(b)
    T.eq(stopsHex(ns, b), stopsOf(ns, curated(ns)), "the bar draws the curated look again")
end)

T.test("xp bar replacements: Fill strength 300 draws the stops at 90, 69 and 36 percent", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    local hundred = stopsHex(ns, b)
    T.eq(hundred, stopsOf(ns, curated(ns)), "100 draws as before")
    T.truthy(ns.XPBar.Set("intensity", 300), "300 is taken")
    local c = curated(ns, nil, 300)
    T.eq(stopsHex(ns, b), stopsOf(ns, c), "drawn at 300")
    local track, earned = ns.Style.Bytes(TRACK), accentBytes(ns)
    for i, f in ipairs(ns.Style.XP.stops) do
        T.eq(ns.Style.BytesHex(c.stops[i]), ns.Style.BytesHex(ns.Style.Blend(track, earned, f * 3)), "stop " .. i .. " is f x 3")
    end
    T.truthy(stopsHex(ns, b) ~= hundred, "brighter than the curated look")
end)

T.test("xp bar replacements: the background color tints the track and moves the blend base; the default draws as before", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog(), classic = true })
    local b = ns.XPBar.Bar()
    settle(b)
    local plain = ns.Style.XPColors(accentBytes(ns), ns.Style.FloatBytes(ns.Style.XP_COLORS.rested),
        ns.Style.FloatBytes(ns.Style.XP_COLORS.banked))
    T.eq(stopsHex(ns, b), stopsOf(ns, plain), "the default draws today's stops")
    T.eq(vertexHex(ns, b.view.jk["xp:rested"]), ns.Style.BytesHex(plain.rested), "and today's rested")
    T.eq(vertexHex(ns, b.view.jk["xp:track"]), "#" .. TRACK, "and today's track")
    T.truthy(ns.XPBar.Set("trackColor", { 0.2, 0.3, 0.4 }), "stored")
    local base = ns.Style.FloatBytes({ 0.2, 0.3, 0.4 })
    T.eq(vertexHex(ns, b.view.jk["xp:track"]), ns.Style.BytesHex(base), "the track in the chosen color")
    local c = curated(ns, nil, nil, nil, base)
    T.eq(stopsHex(ns, b), stopsOf(ns, c), "the stops blend over it")
    T.eq(vertexHex(ns, b.view.jk["xp:rested"]), ns.Style.BytesHex(c.rested), "rested over it")
    T.eq(vertexHex(ns, b.view.jk["xp:banked"]), ns.Style.BytesHex(c.banked), "banked over it")
end)

T.test("xp bar replacements: background opacity 0 changes only the track's alpha", function()
    local _, ns = load({ xp = 600, max = 1000, rested = 200, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    local function look()
        local out = {}
        for key, t in pairs(b.view.jk) do
            if key ~= "xp:track" and t:IsShown() then out[#out + 1] = key .. " " .. vertexHex(ns, t) .. " " .. t:GetAlpha() end
        end
        table.sort(out)
        return table.concat(out, "; ")
    end
    local before = look()
    local tags = { b.left:GetAlpha(), b.center:GetAlpha(), b.right:GetAlpha() }
    T.truthy(ns.XPBar.Set("trackAlpha", 0), "stored")
    T.falsy(b.view.jk["xp:track"]:IsShown(), "the track is clear")
    T.eq(vertexHex(ns, b.view.jk["xp:track"]), ns.Style.ToHex(ns.Style.XP_B.well), "in its own color, the well")
    T.eq(look(), before, "the fill, lanes, border, trace and head keep their colors and alphas")
    T.eq(table.concat({ b.left:GetAlpha(), b.center:GetAlpha(), b.right:GetAlpha() }, ","), table.concat(tags, ","), "the tags too")
    T.eq(b.frame:GetAlpha(), 1, "the bar's frame is not faded")
end)

-- == First adoption (ledger 1.9aq clarification (a); product.md 7.2) ==

-- A store saved before X5-7: no adoption mark, an older size mark.
local function older(ns) return { schema = ns.Layout.SCHEMA, w = 300, h = 12, home = { x = 5, y = -200 }, inherited = 2 } end

T.test("xp bar adoption: an existing store without the mark takes the player's non-default values once", function()
    local DUI, ns = load({ xp = 600, max = 1000, quests = readyLog() })
    theirs(DUI, { ["xp.textSize"] = 14, ["xp.restedColor"] = { 1, 0, 0 }, ["xp.banked"] = false, ["xp.color"] = "class",
        ["xp.ownFade"] = true, ["xp.fade.mode"] = "ooc", ["xp.fade.alpha"] = 0.3 })
    local before = daylightValues(DUI)
    ns.mod.db.instances[ns.XPBar.KEY] = older(ns)
    local inherits, inherit = 0, ns.XPBar.Inherit
    ns.XPBar.Inherit = function(...) inherits = inherits + 1 return inherit(...) end
    ns.XPBar.Layout()
    ns.XPBar.Inherit = inherit
    local st = xpStore(ns)
    T.eq(inherits, 0, "no size copy for an existing store")
    T.eq(rawget(st, "tagSize"), 14, "the text size")
    T.eq(bytesHex(ns, rawget(st, "restedColor")), "#FF0000", "the rested color")
    T.isnil(rawget(st, "bankedColor"), "Daylight UI's default finished-quest color is not copied")
    T.eq(rawget(st, "banked"), false, "the finished-quest switch")
    T.eq(rawget(st, "color"), "class", "Class color")
    T.eq(st.fade.mode, "ooc", "the fade's Visible")
    T.eq(st.fade.alpha, 0.3, "the faded opacity")
    for _, f in ipairs(FADE_FIELDS) do
        T.truthy(rawget(st.fade, f) ~= nil, "fade." .. f .. " is in the table")
        if f ~= "mode" and f ~= "alpha" then T.eq(st.fade[f], ns.XPBar.DEFAULTS.fade[f], "fade." .. f .. " keeps its curated value") end
    end
    for _, k in ipairs({ "customColor", "trackColor", "trackAlpha", "intensity" }) do T.isnil(rawget(st, k), k .. " not stored") end
    T.eq(rawget(st, "adopted"), true, "the mark")
    T.eq(table.concat({ st.w, st.h, st.home.x, st.home.y }, ","), "300,12,5,-200", "size and spot kept")
    T.eq(daylightValues(DUI), before, "Daylight UI's values untouched")
    local b = ns.XPBar.Bar()
    T.eq(tagSize(ns, b), tagPx(ns, b, 14), "drawn at the adopted size")
    local _, token = UnitClass("player")
    local pair = ns.Style.R1Class(token)
    T.eq(ns.Style.BytesHex(b.colors.earned), bytesHex(ns, pair and pair[2] or { ns.Style.Color("class") }), "in the class color")

    -- The next login: the saved table comes back plain; Daylight UI's values have moved on.

    theirs(DUI, { ["xp.textSize"] = 30, ["xp.restedColor"] = { 0, 1, 0 } })
    local saved = {}
    for k, v in pairs(st) do saved[k] = v end
    ns.mod.db.instances[ns.XPBar.KEY] = saved
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.eq(rawget(xpStore(ns), "tagSize"), 14, "not adopted again")
    T.eq(bytesHex(ns, rawget(xpStore(ns), "restedColor")), "#FF0000", "the copy stands")
end)

T.test("xp bar adoption: Blue, Custom gradient and the old blue switch store nothing and draw the curated Blue", function()
    local DUI, ns = load({ xp = 600, max = 1000 })
    local cases = { { color = "blue" }, { color = "custom" }, { color = "class", classColor = false },
        { color = "accent", classColor = false } }
    for _, case in ipairs(cases) do
        DUI:Set("InfoPanel", "xp.color", case.color)
        DUI:Set("InfoPanel", "xp.classColor", case.classColor)
        ns.mod.db.instances[ns.XPBar.KEY] = older(ns)
        ns.XPBar.Draw()
        local name = case.color .. (case.classColor == false and " with xp.classColor off" or "")
        T.isnil(rawget(xpStore(ns), "color"), name .. ": nothing stored")
        T.eq(rawget(xpStore(ns), "adopted"), true, name .. ": adopted")
        T.eq(ns.Style.BytesHex(ns.XPBar.Bar().colors.earned), "#38BDF8", name .. ": the curated Blue")
    end
end)

T.test("xp bar adoption: with no Daylight UI row to read it stores nothing and leaves the mark unset", function()
    local ns = unbuilt()
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances[ns.XPBar.KEY] = older(ns)
    T.isnil(ns.Daylight.IsDefault("InfoPanel", "xp.textSize"), "no info panel: no answer")
    local t = ns.XPBar.Settings()
    T.isnil(rawget(t, "adopted"), "no mark: it runs at the next read")
    for _, k in ipairs(REPLACED) do T.isnil(rawget(t, k), k .. " not stored") end
end)

T.test("xp bar adoption: a page read of a store without the mark adopts before any write", function()
    local DUI, ns = load({ xp = 600, max = 1000 })
    theirs(DUI, { ["xp.textSize"] = 16 })
    ns.mod.db.instances[ns.XPBar.KEY] = older(ns)
    local t, live = ns.XPBar.Settings()
    T.truthy(live, "the live store")
    T.eq(rawget(t, "tagSize"), 16, "adopted at the read")
    T.eq(rawget(t, "adopted"), true, "the mark")
end)

T.test("xp bar adoption: a new store adopts once inside Inherit and ends with a whole fade table", function()
    local DUI, ns = load({ xp = 600, max = 1000 })
    theirs(DUI, { ["xp.ownFade"] = true, ["xp.fade.alpha"] = 0.3, ["xp.textSize"] = 12 })
    local before = daylightValues(DUI)
    local inherits, inherit = 0, ns.XPBar.Inherit
    ns.XPBar.Inherit = function(...) inherits = inherits + 1 return inherit(...) end
    ns.mod.db.instances[ns.XPBar.KEY] = nil
    ns.XPBar.Layout()
    ns.XPBar.Layout()
    ns.XPBar.Set("lanes", "split")
    ns.XPBar.Inherit = inherit
    T.eq(inherits, 1, "adopted once")
    local st = xpStore(ns)
    T.eq(st.inherited, true, "size adoption recorded")
    T.eq(rawget(st, "adopted"), true, "preference adoption recorded")
    T.eq(rawget(st, "tagSize"), 12, "the text size")
    local fade = rawget(st, "fade")
    T.truthy(type(fade) == "table", "a fade table")
    for _, f in ipairs(FADE_FIELDS) do
        T.truthy(rawget(fade, f) ~= nil, "fade." .. f .. " is there")
        if f ~= "alpha" then T.eq(fade[f], ns.XPBar.DEFAULTS.fade[f], "fade." .. f .. " curated") end
    end
    T.eq(fade.alpha, 0.3, "the faded opacity adopted")
    T.eq(daylightValues(DUI), before, "Daylight UI's values untouched")
end)

T.test("xp bar adoption: Daylight UI's values stand through adoption and a full set and reset with the bar on", function()
    local DUI, ns = load({ xp = 600, max = 1000, quests = readyLog() })
    theirs(DUI)
    local before = daylightValues(DUI)
    ns.mod.db.instances[ns.XPBar.KEY] = older(ns)
    ns.XPBar.Layout()
    for k, v in pairs(VALUES) do
        ns.XPBar.Set(k, v)
        ns.XPBar.Reset(k)
    end
    for _, part in ipairs({ "size", "position", "scale" }) do ns.XPBar.ResetPart(part) end
    T.truthy(ns.XPBar.StoodIn(), "standing in")
    T.eq(daylightValues(DUI), before, "Daylight UI's values untouched")
end)

T.test("xp bar: Set('banked', true) after false reads the game again and banked is known", function()
    local _, ns = load({ xp = 600, max = 1000, quests = readyLog() })
    local b = ns.XPBar.Bar()
    settle(b)
    ns.XPBar.Set("banked", false)
    T.eq(ns.XPBar.Read().known, false, "off reads as unknown")
    T.isnil(drawnBanked(b), "no lane")
    local reads = countReads()
    ns.XPBar.Set("banked", true)
    T.truthy(reads.calls > 0, "the game is read again")
    T.truthy(b.right:IsShown(), "known again: the right tag at once")
    settle(b)
    T.truthy(drawnBanked(b), "the lane grows back")
    ns.XPBar.Set("banked", false)
    ns.XPBar.Reset("banked")
    T.truthy(b.right:IsShown(), "a reset reads the game too")
    reads = countReads()
    ns.XPBar.Set("lanes", "split")
    T.eq(reads.calls, 0, "another key repaints from the last read")
end)

-- == Fade (ledger 1.9aq item 1; the public fade engine, me.RegisterFade) ==

T.test("xp bar fade: the bar's fade table registers with Daylight UI's fade engine at the store's table, with its frame", function()
    game({ xp = 600, max = 1000 })
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, login = false })
    local fades, reg = {}, ns.me.RegisterFade
    ns.me.RegisterFade = function(def) fades[def.key] = def return reg(def) end
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    ns.me.RegisterFade = reg
    local def = fades[ns.XPBar.KEY]
    T.truthy(def, "registered")
    T.eq(def.scope .. " " .. def.path, "PenUltimateUI instances.xp.fade", "at the XP store's fade table")
    local b = ns.XPBar.Bar()
    local list = def.frames()
    T.truthy(#list == 1 and list[1] == b.frame, "the bar's frame")
    T.truthy(DUI.API.GetSetting("PenUltimateUI", "instances.xp.fade") == xpStore(ns).fade, "the engine reads the store's table")

    -- Each mode's fading is checked with the engine driven, in the X8 case below.

    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    T.eq(#def.frames(), 0, "off: no frame")
end)

-- == Size and spot adopted once (X5; product.md 7.2; ledger 1.9r) ==

T.test("xp bar X5: a store saved before login with an older mark keeps its size and saved spot", function()

    -- A profile saved by an earlier build, then a /reload that stops before PLAYER_LOGIN.

    local first, before = load({ xp = 600, max = 1000 })
    before.mod.db.instances[before.XPBar.KEY] = { schema = before.Layout.SCHEMA, w = 300, h = 12, home = { x = 5, y = -200 },
        inherited = 1 }
    local key = before.Layout.MoverKey(before.XPBar.KEY)
    first.DB.Positions()[key] = { 40, -250 }
    local sv = DaylightUIDB
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, login = false, before = function() DaylightUIDB = sv end })
    T.truthy(DaylightUIDB == sv, "the saved profile is loaded")
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    T.truthy(ns.XPBar.Bar(), "built")
    local st = xpStore(ns)
    T.eq(table.concat({ st.w, st.h, st.home.x, st.home.y }, ","), "300,12,5,-200", "size and home kept, not 207 x 11")
    local pos = DUI.DB.Positions()[key]
    T.eq(pos and (pos[1] .. "," .. pos[2]), "40,-250", "the saved spot kept")
    T.eq(st.inherited, 1, "the old mark stays as it was")
end)

T.test("xp bar X5: an older mark survives Set, Reset and ResetPart('size') gives the default size", function()
    local _, ns = load({ xp = 600, max = 1000 })
    local saved = older(ns)
    saved.inherited = 1
    ns.mod.db.instances[ns.XPBar.KEY] = saved
    ns.XPBar.Set("lanes", "split")
    T.eq(rawget(saved, "w") .. "x" .. rawget(saved, "h"), "300x12", "Set leaves the size")
    ns.XPBar.Reset("lanes")
    T.eq(rawget(saved, "w") .. "x" .. rawget(saved, "h"), "300x12", "Reset leaves the size")
    ns.XPBar.ResetPart("size")
    T.eq(rawget(saved, "w") .. "x" .. rawget(saved, "h"), ns.XPBar.DEFAULTS.w .. "x20", "Reset size")
end)

-- == Whole physical pixels and the float-all switch (X8) ==

-- frame's rect as the game reports it with its top left at l, t physical px (t up from the
-- bottom), w by h px.
local function placeAt(DUI, frame, l, t, w, h)
    local u = DUI.Pixel.Unit(frame)
    frame.GetLeft = function() return l * u end
    frame.GetRight = function() return (l + w) * u end
    frame.GetTop = function() return t * u end
    frame.GetBottom = function() return (t - h) * u end
end

-- An item's top left on screen in physical px, from its texture's anchor on frame at l, t.
local function itemAt(DUI, view, key, l, t)
    local tex = view.jk[key]
    local _, _, _, x, y = tex:GetPoint(1)
    local u = DUI.Pixel.Unit(view.layer)
    return l + x / u, t + y / u
end

local function whole(v) return math.abs(v - math.floor(v + 0.5)) < 1e-6 end

T.test("xp bar X8: a frame off the pixel grid draws the trace, head and border on whole pixels", function()
    local DUI, ns = load({ xp = 600, max = 1000, classic = true })
    local b = ns.XPBar.Bar()
    placeAt(DUI, b.frame, 2200.5, 1393.5, b.w, b.h)
    ns.XPBar.Layout()
    local keys = { "xp:trace", "xp:head", "xp:track" }
    for _, it in ipairs(borderItems(b)) do keys[#keys + 1] = it.key end
    T.eq(#keys, 7, "the four border pieces")
    for _, key in ipairs(keys) do
        local x, y = itemAt(DUI, b.view, key, 2200.5, 1393.5)
        T.truthy(whole(x) and whole(y), key .. " at " .. x .. ", " .. y)
    end
end)

T.test("xp bar X8: a frame on the pixel grid draws exactly as before", function()
    local DUI, ns = load({ xp = 600, max = 1000, classic = true })
    local b = ns.XPBar.Bar()
    placeAt(DUI, b.frame, 2200, 1394, b.w, b.h)
    ns.XPBar.Layout()
    local _, _, _, x, y = b.view.jk["xp:trace"]:GetPoint(1)
    T.eq(x, 0)
    T.eq(y, -ns.DUI.Pixel.Px(b.view.layer, b.h - 1))
    T.eq(ns.XPBar.GridOrigin(b.frame).x, 0)
end)

T.test("xp bar X8: Daylight UI's float-all switch leaves the bar's fade, and its four modes still fade it", function()
    game({ xp = 600, max = 1000 })
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, login = false })
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    local area
    for _, a in ipairs(DUI.API.FadeAreas()) do
        if a.scope == "PenUltimateUI" and a.path == "instances.xp.fade" then area = a end
    end
    T.truthy(area, "the bar's fade area is listed")
    T.eq(area.float, false, "registered as not floating")

    -- The engine driven as Daylight UI's own fade tests drive it: the login fade-in settles,
    -- then one check and two seconds of frames per mode, out of combat.

    local F, b, fade = DUI.Fade, ns.XPBar.Bar(), xpStore(ns).fade
    F.StartIntro()
    for _ = 1, 600 do stub.RunOnUpdate(F.settler, 1 / 60) end
    local function settle()
        stub.Advance(2)
        F.Step()
        for _ = 1, 120 do stub.RunOnUpdate(F.driver, 1 / 60) end
        return b.frame:GetAlpha()
    end
    T.eq(settle(), 1, "shown at the curated Always")
    fade.alpha, fade.delay, fade.mouseover, fade.target = 0.25, 0, false, false
    local want = { never = 1, ooc = 0.25, combat = 1, always = 0.25 }
    for _, mode in ipairs({ "ooc", "never", "always", "combat" }) do
        fade.mode = mode
        T.eq(settle(), want[mode], mode .. " out of combat")
    end
    T.eq(#ns.XPBar.FADE.mode, 4, "the four modes Visible offers")

    -- The float-all switch passes the bar by, and the bar keeps fading as set.

    fade.mode = "ooc"
    F.SetAllFloat(true)
    T.eq(xpStore(ns).fade.mode, "ooc", "the float-all switch leaves the bar's mode")
    T.eq(settle(), 0.25, "still fades out of combat")
    F.SetAllFloat(false)
    T.eq(xpStore(ns).fade.mode, "ooc")
end)

-- Another plugin's one-shot SettingChanged callback switches Daylight UI's piece back on while
-- PenUltimate UI's stand-in is being taken (its first take yields).
local function backOnDuringTake(DUI, ns, scope, path)
    local other = ns.API.For("OtherPlugin")
    local h
    h = other.On("SettingChanged", function(s, p, v)
        if s == scope and p == path and v == false and h then
            ns.API.Off(h)
            h = nil
            DUI:Set(scope, path, true)
        end
    end)
end

T.test("xpbar: a yield during the first take is ended by turning the bar off and on", function()
    local DUI, ns = load()
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    DUI:Set("InfoPanel", "xp.enabled", true)
    backOnDuringTake(DUI, ns, "InfoPanel", "xp.enabled")
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn(), "the first take yielded")
    T.eq(setting(DUI, "xp.enabled"), true)
    ns.XPBar.Apply()
    T.falsy(ns.XPBar.StoodIn(), "the yield holds while the bar stays on")
    ns.mod.db.xp.enabled = false
    ns.XPBar.Apply()
    ns.mod.db.xp.enabled = true
    ns.XPBar.Apply()
    T.truthy(ns.XPBar.StoodIn(), "taken again after off and on")
    T.eq(setting(DUI, "xp.enabled"), false)
end)
