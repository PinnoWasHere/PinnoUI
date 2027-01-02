local stub = require("stub")

-- The experience bar's fit and safety (docs/tasks/p1-xp-material.yaml, corrections): full-height
-- segments tile the bar exactly, the classic border keeps one physical pixel at every scale, a
-- secret class token or faction color is never compared or indexed with, an older profile's raw
-- values survive a look switch, and the bloom and shadow reuse their pooled pieces.

local function game(o)
    _G.UnitXP = function() return o.xp or 600 end
    _G.UnitXPMax = function() return o.max or 1000 end
    _G.GetXPExhaustion = function() return o.rested end
    _G.UnitLevel = function() return o.level or 52 end
    _G.GetMaxPlayerLevel = function() return o.cap or 60 end
    _G.C_QuestLog, _G.GetQuestLogRewardXP = nil, nil
end

-- PenUltimate UI on Daylight UI's info panel. o.unit is the player's unit table; o.classic puts the
-- bar on the classic look.
local function load(o)
    o = o or {}
    game(o)
    local before = o.unit and function() stub.SetUnits({ player = o.unit }) end
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = before })
    ns.XPBar.DEFAULTS.look = "current"
    ns.XPBar.Layout()
    if o.classic then ns.XPBar.Set("look", "classic") end
    return DUI, ns
end

local function drawn(list)
    local by = {}
    for _, it in ipairs(list or {}) do by[it.key] = it end
    return by
end

-- == Point 1: full-height segments tile the bar ==

local function geometry(ns, W, e, q, r, max, lanes)
    return ns.Construct.XPGeometry(W, 20, { e = e, q = q, r = r, max = max, known = true }, lanes)
end

-- Problems with full-height segments g on a W px bar: a gap or overlap between them, a
-- negative width, or (filled) not reaching W.
local function tiling(g, W, filled)
    local out = {}
    if g.earned.w ~= g.x then out[#out + 1] = "earned ends at x" end
    if g.banked.x ~= g.x then out[#out + 1] = "banked starts at the earned end" end
    if g.rested.x ~= g.banked.x + g.banked.w then out[#out + 1] = "rested starts at banked's end" end
    if g.banked.w < 0 or g.rested.w < 0 then out[#out + 1] = "a negative width" end
    local stop = g.rested.x + g.rested.w
    if stop > W then out[#out + 1] = "past W" end
    if filled and stop ~= W then out[#out + 1] = ("ends at %d of %d"):format(stop, W) end
    return table.concat(out, "; ")
end

T.test("xp fit: full-height segments at the max reach the last pixel (W 440, 101 + 160 + 739 of 1000)", function()
    local _, ns = load()
    local g = geometry(ns, 440, 101, 160, 739, 1000, "full")
    T.eq(g.earned.w + g.banked.w + g.rested.w, 440, "the three widths fill the bar")
    T.eq(tiling(g, 440, true), "", "the segments tile")

    -- The same values on the draw list, border and ticks off: the last pixel is covered.

    local list = ns.XPBar.DrawList(440, 20, { e = 101, q = 160, r = 739, max = 1000, known = true, level = 1 },
        ns.XPBar.Palette(ns.XPBar.Colors(nil, ns.XPBar.Settings()), ns.XPBar.Settings()),
        { look = "current", lanes = "full", border = false, ticks = false, edge = false }, 1)
    local by, right = drawn(list), 0
    for _, key in ipairs({ "xp:earned", "xp:banked", "xp:rested" }) do
        local it = by[key]
        right = math.max(right, it.x + it.w)
    end
    T.eq(right, 440, "the rested gradient reaches x 440")
end)

T.test("xp fit: full-height segments tile at the max and past it, for fractional pixel boundaries", function()
    local _, ns = load()
    local bad = {}
    for _, W in ipairs({ 337, 440, 441, 523, 1000 }) do
        for e = 0, 1000, 37 do
            for _, q in ipairs({ 0, 1, 5, 123, 160, 333, 500 }) do
                local room = 1000 - e
                local qq = math.min(q, room)
                local exact = room - qq

                -- At the max: e + q + r = max. Past it: rested runs over by 250.

                for _, case in ipairs({ { exact, true }, { exact + 250, true }, { math.floor(exact / 2), false } }) do
                    local g = geometry(ns, W, e, qq, case[1], 1000, "full")
                    local why = tiling(g, W, case[2])
                    if why ~= "" then bad[#bad + 1] = ("W %d e %d q %d r %d: %s"):format(W, e, qq, case[1], why) end
                end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "", "every case tiles")
end)

T.test("xp fit: overlap and split lanes reach the last pixel at the max, and rested keeps its own rounding", function()
    local _, ns = load()
    local bad = {}
    for _, lanes in ipairs({ "overlap", "split" }) do
        for _, W in ipairs({ 337, 440, 441, 523 }) do
            for e = 0, 1000, 37 do
                local g = geometry(ns, W, e, 1000 - e, 1000 - e, 1000, lanes)
                local tail = W - g.x
                if g.rested.x + g.rested.w ~= W then bad[#bad + 1] = ("%s W %d e %d: rested ends at %d"):format(lanes, W, e,
                    g.rested.x + g.rested.w) end
                if g.banked.x + g.banked.w ~= W then bad[#bad + 1] = ("%s W %d e %d: banked ends at %d"):format(lanes, W, e,
                    g.banked.x + g.banked.w) end
                if g.rested.w ~= math.min(tail, math.floor(W * (1000 - e) / 1000 + 0.5)) then
                    bad[#bad + 1] = ("%s W %d e %d: rested is not min(W - x, round(W r / M))"):format(lanes, W, e)
                end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "", "every case reaches W")
end)

-- == Point 2: the classic border is one physical pixel at every scale ==

local function ringArea(list)
    local px, alphas = 0, {}
    for _, it in ipairs(list) do
        if it.key:find("^xp:border:") then
            px = px + it.w * it.h * it.alpha
            alphas[#alphas + 1] = it.alpha
        end
    end
    return px, alphas
end

T.test("xp fit: the classic look's untouched border is 1 physical px at mover scale 1.5", function()
    local _, ns = load({ classic = true })
    local key = ns.Layout.MoverKey(ns.XPBar.KEY)
    local before = ns.XPBar.Bar().scale
    ns.Daylight.Mover.SetPieceScale(key, 1.5)
    ns.XPBar.Layout()
    local b = ns.XPBar.Bar()
    T.near(b.scale, before * 1.5, 1e-6, "the bar draws at 1.5 times its scale")
    local W, H = b.w, b.h
    local px, alphas = ringArea(b.list)
    T.near(px, (2 * W + 2 * (H - 2)) * ns.Style.XP.borderAlpha, 1e-6, "a 1 px ring")
    for _, a in ipairs(alphas) do T.near(a, ns.Style.XP.borderAlpha, 1e-9, "every run whole, at the border's alpha") end

    -- A border size the player set scales with the bar, on either look.

    ns.XPBar.Set("borderSize", 2)
    local s = 2 * b.scale
    px = ringArea(b.list)
    T.near(px, (W * H - (W - 2 * s) * (H - 2 * s)) * ns.Style.XP.borderAlpha, 1e-6, "a set size scales")
    ns.XPBar.Reset("borderSize")
    ns.XPBar.Set("look", "current")
    s = ns.Style.XP_B.border.size * b.scale
    px = ringArea(b.list)
    T.near(px, W * H - (W - 2 * s) * (H - 2 * s), 1e-6, "the curated look's border scales")
end)

T.test("xp fit: the classic look's untouched border is 1 physical px in the Settings Preview at scale 1.5", function()
    local _, ns = load({ classic = true })
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(900, 120)
    host:Show()
    ns.WorkspaceXP.DrawSpecimen(host, 900, 120, 1.5)
    local p = ns.WorkspaceXP.Specimen()
    local px, alphas = ringArea(p.list)
    T.truthy(#alphas > 0, "the preview draws a border")
    T.near(px, (2 * p.w + 2 * (p.h - 2)) * ns.Style.XP.borderAlpha, 1e-6, "a 1 px ring")
    ns.XPBar.Set("borderSize", 2)
    ns.WorkspaceXP.DrawSpecimen(host, 900, 120, 1.5)
    px = ringArea(p.list)
    local s = 3
    T.near(px, (p.w * p.h - (p.w - 2 * s) * (p.h - 2 * s)) * ns.Style.XP.borderAlpha, 1e-6, "a set size scales")
end)

-- == Point 3: a secret class token or faction color is never touched ==

T.test("xp fit: a secret class token reaches no class lookup and the bar draws the accent", function()
    local _, ns = load({ unit = { class = "MAGE", classHidden = true, isPlayer = true } })
    local _, token = UnitClass("player")
    T.truthy(issecretvalue(token), "the fake game hides the class")
    local seen = {}
    local function spy(t, name)
        local f = t[name]
        t[name] = function(v, ...)
            if issecretvalue(v) then seen[#seen + 1] = name end
            return f(v, ...)
        end
        return function() t[name] = f end
    end
    local undo1, undo2 = spy(ns.Style, "R1Class"), spy(ns.API, "ClassColor")
    local ok, problem = pcall(function()
        ns.XPBar.Set("borderColor", "class")
        ns.XPBar.Set("color", "class")
        ns.XPBar.Set("look", "classic")
        ns.XPBar.Set("look", "current")
    end)
    undo1()
    undo2()
    T.truthy(ok, tostring(problem))
    T.eq(table.concat(seen, ", "), "", "no lookup took the secret token")
    local c = ns.XPBar.Colors(nil, ns.XPBar.Settings())
    local accent = ns.Style.FloatBytes({ ns.Style.Color("accent") })
    T.eq(ns.Style.BytesHex(c.earned), ns.Style.BytesHex(accent), "the earned color falls back to the accent")
    T.eq(ns.Style.BytesHex(c.border), ns.Style.BytesHex(accent), "the border falls back to the accent")
    local r, g, b = ns.Style.Color("class")
    T.eq(table.concat({ r, g, b }, ","), table.concat({ ns.Style.Color("accent") }, ","),
        "Style.Color takes a secret token as none")
end)

T.test("xp fit: at the cap a secret reaction or color channel draws no faction color and raises nothing", function()
    local _, ns = load({ level = 60, cap = 60 })
    local function watch(reaction, color)
        _G.C_Reputation = { GetWatchedFactionData = function()
            return { name = "Argent Dawn", reaction = reaction, currentReactionThreshold = 0, nextReactionThreshold = 1000,
                     currentStanding = 620 }
        end }
        _G.FACTION_BAR_COLORS = { [6] = color }
    end
    local plain = { r = 73 / 255, g = 184 / 255, b = 133 / 255 }
    watch(6, plain)
    T.truthy(ns.XPBar.Read().color, "a plain color reads")
    for _, case in ipairs({
        { "a secret reaction", stub.Secret(6), plain },
        { "a secret red", 6, { r = stub.Secret(0.3), g = 0.7, b = 0.5 } },
        { "a secret blue", 6, { r = 0.3, g = 0.7, b = stub.Secret(0.5) } },
        { "a secret entry", 6, stub.Secret(plain) },
    }) do
        watch(case[2], case[3])
        local ok, d = pcall(ns.XPBar.Read)
        T.truthy(ok, case[1] .. ": " .. tostring(d))
        T.isnil(d.color, case[1] .. ": no faction color")
        ok = pcall(ns.XPBar.Draw)
        T.truthy(ok, case[1] .. ": the bar draws")
        T.truthy(ns.XPBar.Bar().frame:IsShown(), case[1] .. ": and shows")
    end
    _G.C_Reputation, _G.FACTION_BAR_COLORS = nil, nil
end)

-- == An older profile's raw values survive a look switch ==

T.test("xp fit: a pre-change profile keeps its explicit old defaults, false, zero, colors and size through look switches", function()
    local _, ns = load()
    local XC = ns.Style.XP_COLORS
    local saved = { schema = ns.Layout.SCHEMA, inherited = 1, adopted = true, home = { x = 5, y = -200 }, w = 300, h = 12,
        lanes = "overlap", edge = true, color = "accent", restedColor = { XC.rested[1], XC.rested[2], XC.rested[3] },
        bankedColor = { XC.banked[1], XC.banked[2], XC.banked[3] }, trackColor = { 0.25, 0.5, 0.75 }, trackAlpha = 0,
        labels = false, glide = 0, intensity = 20, customColor = { 1, 0, 0.5 }, banked = false, tagRight = "none",
        borderSize = 0, tickSize = 0, bloom = false }
    local raw = {}
    for k, v in pairs(saved) do
        raw[k] = type(v) == "table" and table.concat({ v[1] or v.x, v[2] or v.y, v[3] or "" }, ",") or tostring(v)
    end
    ns.mod.db.instances[ns.XPBar.KEY] = saved
    ns.XPBar.Layout()
    local function check(when)
        local st = ns.mod.db.instances[ns.XPBar.KEY]
        T.truthy(st == saved, when .. ": the same store")
        for k, want in pairs(raw) do
            local v = rawget(st, k)
            local got = type(v) == "table" and table.concat({ v[1] or v.x, v[2] or v.y, v[3] or "" }, ",") or tostring(v)
            T.eq(got, want, when .. ": " .. k .. " kept")
        end
        local b = ns.XPBar.Bar()
        T.eq(b.w .. "x" .. b.h, ns.Layout.Px(300, b.scale) .. "x" .. ns.Layout.Px(12, b.scale), when .. ": the stored size")
        local by = drawn(b.list)
        T.isnil(by["xp:tick:1:1"], when .. ": tick size 0 draws no ticks")
        T.eq(by["xp:track"].alpha, 0, when .. ": background opacity 0")
        T.falsy(b.left:IsShown(), when .. ": labels off")
        T.isnil(by["xp:border:1"], when .. ": border size 0 draws none")
        T.eq(b.soft.bloom.used, 0, when .. ": bloom off")
        T.truthy(by["xp:trace"] and by["xp:head"], when .. ": the edge on")
        T.isnil(by["xp:banked"], when .. ": finished quests off")
    end
    check("on the curated look")
    ns.XPBar.Set("look", "classic")
    check("on the classic look")
    T.truthy(drawn(ns.XPBar.Bar().list)["xp:earnedTop"], "the classic pieces draw")
    ns.XPBar.Set("look", "current")
    check("back on the curated look")
    ns.XPBar.Reset("look")
    check("with the look reset")
end)

-- == The bloom and shadow reuse their pooled pieces ==

T.test("xp fit: the bloom and shadow keep their pooled textures through hide, resize, disable and reuse", function()
    local _, ns = load()
    local b = ns.XPBar.Bar()
    ns.XPBar.Set("bloom", true)
    local soft = b.soft
    local made = 0
    local create = soft.under.CreateTexture
    soft.under.CreateTexture = function(...)
        made = made + 1
        return create(...)
    end
    local function pool(layer)
        local out = {}
        for i, t in ipairs(layer.pool) do out[i] = t end
        return out
    end
    local function same(a, layer, what)
        for i, t in ipairs(a) do T.truthy(layer.pool[i] == t, what .. ": piece " .. i .. " is the same texture") end
    end
    local function shownCount(layer)
        local n = 0
        for _, t in ipairs(layer.pool) do if t:IsShown() then n = n + 1 end end
        return n
    end
    local bloom, shadow = pool(soft.bloom), pool(soft.shadow)
    T.truthy(#bloom > 0 and #shadow > 0, "both layers drawn")
    T.eq(shownCount(soft.bloom), soft.bloom.used, "every placed bloom piece shows")

    local peak = 0
    for round = 1, 3 do
        local what = "round " .. round

        -- Hidden: the module off puts the pieces away, maskless and hidden.

        ns.mod.db.xp.enabled = false
        ns.XPBar.Apply()
        T.falsy(b.frame:IsShown(), what .. ": the bar hides")
        T.eq(shownCount(soft.bloom) + shownCount(soft.shadow), 0, what .. ": no piece shows")
        for _, t in ipairs(soft.bloom.pool) do T.falsy(t.masked, what .. ": a waiting piece wears no mask") end
        T.falsy(soft.under:IsShown(), what .. ": the under frame hides")
        ns.mod.db.xp.enabled = true
        ns.XPBar.Apply()
        T.truthy(soft.under:IsShown(), what .. ": back")
        T.eq(shownCount(soft.bloom), soft.bloom.used, what .. ": the bloom shows again")

        -- Resized, disabled, enabled.

        ns.XPBar.Set("w", round % 2 == 1 and 300 or 600)
        T.eq(shownCount(soft.bloom), soft.bloom.used, what .. ": resized, the placed pieces show")
        ns.XPBar.Set("bloom", false)
        T.eq(shownCount(soft.bloom), 0, what .. ": bloom off hides every piece")
        T.truthy(soft.shadow.used > 0, what .. ": the shadow stays")
        ns.XPBar.Set("bloom", true)
        T.eq(shownCount(soft.bloom), soft.bloom.used, what .. ": bloom on shows the pieces again")
        same(bloom, soft.bloom, what .. " bloom")
        same(shadow, soft.shadow, what .. " shadow")
        if round == 1 then peak = made else T.eq(made, peak, what .. ": no new texture after the first round") end
    end
    T.eq(#soft.bloom.pool + #soft.shadow.pool, #bloom + #shadow + peak, "the pools hold every texture made")
    soft.under.CreateTexture = create
end)
