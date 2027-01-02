local stub = require("stub")

-- The player frame's first use under each body (owner, 2026-12-12): V2 takes nothing from
-- Daylight UI's player frame, cast bar or swing timer but their positions; what first use reads
-- is recorded for Porcelain alone (adopted); a profile from before the rule takes the curated
-- values once; a store that chose Porcelain keeps its values.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440 and UI scale 0.64, the player module off.
local function load()
    return stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
end

local function apply(ns)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
end

local function snapshot(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = snapshot(x) end
    return t
end

-- Daylight UI's player frame, cast bar and swing timer customized in every area first use reads.
local function customize(DUI)
    local function set(path, v) DUI:Set("UnitFrames", path, v) end
    set("player.width", 250)
    set("player.height", 60)
    set("player.powerHeight", 9)
    set("player.showName", false)
    set("player.showPercent", false)
    set("player.nameLimitLen", 10)
    set("player.colorHealth", "custom")
    set("player.colorHealthCustom", { 1, 0, 0 })
    set("player.backHealth", "custom")
    set("player.backHealthColor", { 0.2, 0.3, 0.4 })
    set("player.texts.t1.show", true)
    set("player.fade.mode", "always")
    set("player.fade.alpha", 0.25)
    set("player.powerAt", "free")
    set("player.powerWidth", 150)
    set("player.powerOwnFade", true)
    set("player.powerFade.mode", "always")
    set("player.predictHeals", false)
    set("player.showPvP", false)
    set("playerCastbar.width", 200)
    set("playerCastbar.height", 30)
    set("playerCastbar.at", "free")
    set("playerCastbar.fade.mode", "always")
    set("swing.width", 150)
    set("swing.fade.mode", "always")
    local P = DUI.DB.Positions()
    P["unitframes.player"] = { 3, 4 }
    P["unitframes.playerCastbar"] = { 5, 6 }
    P["unitframes.swing"] = { 7, 8 }
    DUI.DB.General().frameScales = { ["unitframes.player"] = 1.5 }
end

local FADES = { "fade", "powerFade", "castFade", "swingFade" }

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Every PenUltimate UI key of the live store resolves to what a fresh store gives under V2, and none
-- but the chosen architecture is stored.
local function curated(ns, raw, what)
    local P = ns.Player
    local fresh = ns.Layout.Fill({}, P.DEFAULTS, P.FOLLOW)
    local st = P.Settings()
    local stored, off = {}, {}
    for k in pairs(P.SETTINGS) do
        if k ~= "architecture" and rawget(raw, k) ~= nil then stored[#stored + 1] = k end
        if not same(st[k], fresh[k]) then off[#off + 1] = k end
    end
    table.sort(stored)
    table.sort(off)
    T.eq(table.concat(stored, " "), "", what .. ": no key stored")
    T.eq(table.concat(off, " "), "", what .. ": every key at its curated default")
    for _, area in ipairs(FADES) do T.deq(raw[area], P.DEFAULTS[area], what .. ": " .. area .. " at its default") end
end

T.test("first use v2: a customized Daylight UI frame gives V2 nothing but the positions", function()
    local DUI, ns = load()
    customize(DUI)
    local daylight, positions = snapshot(DUI:GetModule("UnitFrames").db), snapshot(DUI.DB.Positions())
    T.truthy(ns.Daylight.Mover.PieceScale("unitframes.player") > 1.4, "Daylight UI's frame is scaled")
    ns.Player.Production.Store()
    T.deq(snapshot(DUI:GetModule("UnitFrames").db), daylight, "first use writes none of Daylight UI's settings")
    T.deq(snapshot(DUI.DB.Positions()), positions, "nor its saved positions")
    apply(ns)
    local P, raw = ns.Player, ns.Layout.Peek("player")
    curated(ns, raw, "after first use")
    T.eq(P.Frame().px.W .. "x" .. P.Frame().px.H, ns.Style.COMIC.width .. "x" .. ns.Style.COMIC.height, "the curated size")
    T.eq(raw.home.x .. "," .. raw.home.y, "3,4", "the frame's spot is Daylight UI's")
    T.eq(raw.castHome.x .. "," .. raw.castHome.y, "5,6", "the cast bar's spot")
    T.eq(raw.swingHome.x .. "," .. raw.swingHome.y, "7,8", "the swing timer's spot")
    T.eq(ns.Daylight.Mover.PieceScale(ns.Layout.MoverKey(P.KEY)), 1, "the piece scale is size: 100")
end)

T.test("first use v2: Porcelain draws what first use recorded; V2 again the curated values", function()
    local DUI, ns = load()
    customize(DUI)
    apply(ns)
    local P, raw = ns.Player, ns.Layout.Peek("player")
    T.eq(raw.adopted.showName, false, "recorded for Porcelain")
    T.truthy(P.Set("architecture", "porcelain"))
    local st = P.Settings()
    T.eq(st.showName, false, "Porcelain: the name off, as Daylight UI's")
    T.eq(st["cast.width"], 200, "Porcelain: the cast bar's width")
    T.eq(st.predictHeals, false, "Porcelain: a signal")
    T.eq(P.Frame().px.W, 300, "Porcelain: the adopted width")
    T.truthy(P.Set("architecture", "v2"))
    curated(ns, raw, "V2 again")
end)

T.test("first use v2: a value set after first use is kept through switches and a reload", function()
    local DUI, ns = load()
    customize(DUI)
    apply(ns)
    local P = ns.Player
    T.truthy(P.Set("showName", false))
    T.truthy(P.Set("architecture", "porcelain"))
    T.truthy(P.Set("architecture", "v2"))
    T.eq(P.Settings().showName, false, "kept through switches")
    local saved = snapshot(ns.Layout.Peek("player"))
    local DUI2, ns2 = load()
    customize(DUI2)
    ns2.mod.db.instances = ns2.mod.db.instances or {}
    ns2.mod.db.instances.player = saved
    apply(ns2)
    T.eq(ns2.Player.Settings().showName, false, "and through a reload")
    T.isnil(rawget(ns2.Layout.Peek("player"), "nameLimitLen"), "a reload adopts nothing")
end)

-- A profile from before this rule: first use adopted into the store's own keys (Daylight UI's
-- values, or ones set by hand; the store cannot tell), the size rule ran.
local function preRule()
    return { sizeRule = "v2", inherited = true, signalsAdopted = true, lookAdopted = true, castAdopted = true,
        motionAdopted = true, swingAdopted = true, handColorsAdopted = true, adoptedSize = { w = 250 },
        showName = false, nameLimitLen = 10, powerHeight = 9, predictHeals = false, ["health.source"] = "custom",
        ["cast.width"] = 200, ["cast.at"] = "free", ["castSpell.custom"] = { 1, 0, 0 }, ["castSpell.source"] = "custom",
        ["swing.width"] = 150, ["swingMain.fillSource"] = "custom", ["swingMain.fillCustom"] = { 0, 1, 0 },
        fade = { mode = "always", alpha = 0.25, mouseover = true, target = true, targetEnemy = false, delay = 4.5,
            opacity = 1, fullHealth = false, fullMana = false },
        castFade = { mode = "always", alpha = 0.25, mouseover = true, target = true, targetEnemy = false, delay = 4.5,
            opacity = 1 },
        home = { x = 3, y = 4 }, castHome = { x = 5, y = 6 }, swingHome = { x = 7, y = 8 },
        ["glow.strength"] = 80 }
end

T.test("first use: a profile from before the rule takes the curated values once and keeps its positions", function()
    local DUI, ns = load()
    customize(DUI)
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = preRule()
    ns.mod.db.instances.player["glow.strength"] = nil
    apply(ns)
    local P, raw = ns.Player, ns.Layout.Peek("player")
    curated(ns, raw, "after the rule")
    T.eq(raw.sizeRule, P.SIZE_RULE, "the marker stored")
    T.isnil(rawget(raw, "adoptedSize"), "the old sizes moved")
    T.eq(raw.adopted.w, 250, "into the record")
    T.eq(raw.adopted.showName, false, "the old values kept for Porcelain")
    T.eq(raw.adopted.fade.mode, "always", "the old fade kept with them")
    T.eq(raw.home.x .. "," .. raw.home.y, "3,4", "the frame's spot kept")
    T.eq(raw.castHome.x .. "," .. raw.castHome.y, "5,6", "the cast bar's spot kept")
    T.eq(raw.swingHome.x .. "," .. raw.swingHome.y, "7,8", "the swing timer's spot kept")

    -- A second run changes nothing; a value the owner sets afterwards stays.
    T.truthy(P.Set("nameLimitLen", 12))
    local before = snapshot(raw)
    P.SizeRule(raw)
    T.deq(snapshot(raw), before, "a second run changes nothing")
    T.truthy(P.Set("architecture", "porcelain"))
    T.eq(P.Settings().showName, false, "Porcelain shows the profile as it was")
    T.eq(P.Settings().nameLimitLen, 12, "with the owner's later value")
    T.truthy(P.Set("architecture", "v2"))
    T.eq(P.Settings().nameLimitLen, 12, "kept under V2")
end)

T.test("first use: a setting no first use writes survives the rule", function()
    local _, ns = load()
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = preRule()
    apply(ns)
    T.eq(rawget(ns.Layout.Peek("player"), "glow.strength"), 80, "a V2 material setting is the owner's")
end)

T.test("first use: a profile that chose Porcelain keeps its values", function()
    local _, ns = load()
    local s = preRule()
    s.architecture = "porcelain"
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = s
    apply(ns)
    local raw = ns.Layout.Peek("player")
    T.eq(rawget(raw, "showName"), false, "its stored value")
    T.eq(raw.fade.mode, "always", "its fade")
    T.eq(raw.sizeRule, ns.Player.SIZE_RULE, "marked")
end)

T.test("first use: a profile from before V2 goes through both steps at once", function()
    local _, ns = load()
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = { w = 290, h = 33, inherited = true, showName = false }
    apply(ns)
    local raw = ns.Layout.Peek("player")
    T.eq(ns.Player.Frame().px.W .. "x" .. ns.Player.Frame().px.H, ns.Style.COMIC.width .. "x" .. ns.Style.COMIC.height,
        "V2's curated size")
    T.eq(raw.adopted.w .. "x" .. raw.adopted.h, "290x33", "the sizes recorded")
    T.isnil(rawget(raw, "showName"), "the name switch cleared")
    T.eq(raw.adopted.showName, false, "and recorded")
    T.truthy(ns.Player.Set("architecture", "porcelain"))
    T.eq(ns.Player.Frame().px.W, 348, "Porcelain draws the old width")
end)
