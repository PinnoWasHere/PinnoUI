-- PenUltimate UI's player frame, standing in for Daylight UI's (Daylight.Take "player"): one secure
-- unit button that targets on a left click, opens the unit menu on a right click and carries
-- the player's click-cast bindings, drawing the approved player construction
-- (docs/contracts/unit.md 4.1 to 4.5, timing-power.md 4.5): the health body with its missing
-- region, remaining fill, material field, tint, border and origin signature; the name, amount
-- and percent; the power strip below on the same material (Study 030 E), or formula C from the
-- game's resource color under Porcelain. That health
-- body is the Porcelain architecture; the default is the Study 027-R1 V2 material
-- (Render.Material; docs/tasks/player-v2-health-plan.md).
--
-- Instances (P4, ledger 1.9bi, 1.9bl, 1.9bm): Player.New makes a frame with its own regions,
-- values, timers and store. The production instance (Player.KEY) is the stand-in; the Settings
-- Preview and the Developer Studio's lab make others. Every property of every element is a key
-- "<element>.<property>" in the instance's store, followed: it reads its curated default, or the
-- chosen preset's recipe value (Player.PRESETS), until the player sets it.
--
-- The module ships off (ledger 1.9at item 3, 1.9au item 5): only the Developer Studio's switch
-- turns it on until the player frame's parity is built and accepted.
--
-- Health and power reach the bars only through StatusBar and FontString setters; a secret value
-- is never compared or used in arithmetic. Pieces that follow the fill are anchored to the fill
-- texture (Render.FillUnder, FillOver, FillStops); color by health value goes through the
-- client's color curves. Work runs on events only.
--
-- Combat: the production button is protected. Taking, giving back, showing, hiding and laying it
-- out wait for the fight's end; the bars, colors and text update in it.
--
-- Sizes are stored in unrounded logical units (UIParent units at local scale 1) and snapped to
-- physical px when drawn. First adoption (Player.Inherit, Player.AdoptSignals, Player.AdoptLook)
-- reads the player's customized Daylight UI values once: under V2 only the positions reach the
-- store, and the rest goes to a record only Porcelain reads (Player.AdoptInto).

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Style, Geometry, Construct, Daylight = ns.Layout, ns.Render, ns.Style, ns.Geometry, ns.Construct,
    ns.Daylight

local Player = {}
ns.Player = Player

Player.KEY = "player"
Player.UNIT = "player"
Player.DAYLIGHT_MOVER = "unitframes.player"

-- The contract's references are physical px at 1440 and UI scale 0.64, 1.2 px per unit
-- (unit contract 3). Dimensions convert to units once, here; text positions convert at run time
-- through the actual scale (authored).
local REF = 1.2
Player.REF = REF

-- == Properties ==

-- Curated defaults (unit contract 6; ledger 1.9as items 2 and 3): w, the body's width; h, the
-- health height; gap, health to power; powerHeight, the power bar's height; preset "dark",
-- "quiet" or "class". home is the mover's default spot, a CENTER offset in UIParent units, set
-- at first adoption.
Player.DEFAULTS = { w = 348 / REF, h = 40 / REF, gap = 2 / REF, powerHeight = 14 / REF, preset = "dark",
    home = { x = 0, y = 0 } }
Player.FOLLOW = { keys = { "w", "h", "gap", "powerHeight", "preset" } }

-- Counts every key added to the defaults or the followed keys, at load or later (Player.Prop, a
-- module's own rows), so a store filled before an addition is filled again (Player.New store).
Player.keysAdded = 0

-- Each filled store: the description it was filled for, and Player.keysAdded then.
local FILLED = setmetatable({}, { __mode = "k" })
local FILLED_AT = setmetatable({}, { __mode = "k" })

-- A saved store this session has not filled yet reads through a detached, filled copy, so a
-- page or the Settings Preview that only reads writes nothing into it. The first edit fills the
-- store itself (an instance's Store), and reads move to it. t: the instance's tables. One copy
-- per store, made again after a key is added.
local DETACHED = setmetatable({}, { __mode = "k" })
local secretValue = rawget(_G, "issecretvalue") or function() return false end

-- A secret table is kept as it is, never walked.
local function deep(v)
    if type(v) ~= "table" or secretValue(v) then return v end
    local c = {}
    for k, x in next, v do c[k] = deep(x) end
    return c
end
function Player.Detached(s, t)
    local d = DETACHED[s]
    if not d or d.at ~= Player.keysAdded or d.defaults ~= t.defaults then
        d = { copy = Layout.Fill(deep(s), t.defaults, t.follow), at = Player.keysAdded, defaults = t.defaults }
        DETACHED[s] = d
    end
    return d.copy
end

-- The counting metatable stays on these two tables. A copy of them (a unit's built defaults,
-- Player.Tables) counts nothing, so building one never makes every other store stale.
local COUNTED = { __newindex = function(self, k, v)
    Player.keysAdded = Player.keysAdded + 1
    rawset(self, k, v)
end }
local function counted(t) return setmetatable(t, COUNTED) end
counted(Player.DEFAULTS)
counted(Player.FOLLOW.keys)

-- The keys Player.Set takes and their values (engineering bounds, never a reference limit). A power
-- bar goes down to 1 reference px.
Player.SETTINGS = {
    w = { lo = 40, hi = 1600 }, h = { lo = 4, hi = 300 }, gap = { lo = 0, hi = 40 }, powerHeight = { lo = 1 / REF, hi = 100 },
    preset = { "dark", "quiet", "class" },
}
Player.LAYOUT_KEYS = { w = true, h = true, gap = true, powerHeight = true, architecture = true }

-- The cast bar's and swing timer's keys; their own redraw handles them (PlayerTiming.lua).
Player.TIMING = {}

-- What each key is, for the resets (docs/product.md 7.4): "size", "appearance" (with its element
-- group), "content", "signals", "fade" or "position". Reset to Preset returns every appearance
-- key to the preset and keeps the rest.
Player.KIND = { w = "size", h = "size", gap = "size", powerHeight = "size", preset = "preset" }
Player.GROUP = {}

local OFFSET = { lo = -600, hi = 600 }
local SHARE = { lo = 0, hi = 1 }
local GAIN = { lo = 0, hi = 2 }
local COLOR = "color"
local LIST = "list"
local SWITCH = "switch"

local function prop(kind, group, key, default, spec)
    Player.DEFAULTS[key] = default
    Player.SETTINGS[key] = spec
    Player.KIND[key] = kind
    Player.GROUP[key] = group
    Player.FOLLOW.keys[#Player.FOLLOW.keys + 1] = key
end

-- The cast bar and swing timer register their properties here (PlayerTiming.lua, PlayerSwing.lua).
Player.Prop = prop

local P = Style.PLAYER
local U0, UP0 = Style.UNIT, Style.UNIT_POWER
local G = Style.HEALTH_GRADIENT

-- Health body (unit contract 4.1 to 4.3; 7.1): color source and its colors, saturation,
-- brightness, the preset's ceiling (Full Class), opacity, material; the Porcelain field's depth
-- and intensity.
local A = "appearance"
prop(A, "health", "health.source", "neutral", { "neutral", "class", "custom", "value" })
prop(A, "health", "health.neutral", P.neutral, COLOR)
prop(A, "health", "health.custom", P.neutral, COLOR)
prop(A, "health", "health.low", G[1], COLOR)
prop(A, "health", "health.mid", G[2], COLOR)
prop(A, "health", "health.high", G[3], COLOR)
prop(A, "health", "health.saturation", 1, GAIN)
prop(A, "health", "health.brightness", 1, GAIN)
prop(A, "health", "health.ceiling", 1, SHARE)
prop(A, "health", "health.alpha", 1, SHARE)
prop(A, "health", "health.material", "Porcelain", LIST)
prop(A, "field", "field.depth", U0.depth, { lo = 0, hi = 100 })
prop(A, "field", "field.intensity", Style.PORCELAIN.fill, SHARE)

-- The tint over the remaining fill (4.1 layer 4): on for Quiet Class.
prop(A, "tint", "tint.on", false, SWITCH)
prop(A, "tint", "tint.source", "class", { "class", "neutral", "custom" })
prop(A, "tint", "tint.custom", P.cream, COLOR)
prop(A, "tint", "tint.alpha", U0.quiet, SHARE)

-- The missing region (4.1 layer 1) and its texture: flat, a PenUltimate UI material or a SharedMedia
-- bar texture (ledger 1.9bo).
prop(A, "missing", "missing.color", P.missing, COLOR)
prop(A, "missing", "missing.alpha", U0.missingAlpha, SHARE)
prop(A, "missing", "missing.texture", "Flat", LIST)

-- The health border (4.1 layer 5): color, opacity, thickness in physical px, sides.
Player.SIDES = { all = { t = true, b = true, l = true, r = true }, topBottom = { t = true, b = true },
    leftRight = { l = true, r = true }, top = { t = true }, bottom = { b = true }, none = {} }
local SIDES = { "all", "topBottom", "leftRight", "top", "bottom", "none" }
prop(A, "border", "border.color", P.border, COLOR)
prop(A, "border", "border.alpha", U0.borderAlpha, SHARE)
prop(A, "border", "border.size", 1, { lo = 0, hi = 8 })
prop(A, "border", "border.sides", "all", SIDES)

-- The origin signature (4.4): on, color source, opacity, weight (physical px), reach, the leg's
-- cap (reference px), placement, the supporting stroke (look.md `support`, off by default).
-- Corner mode "full" is Deferred (docs/contracts/QUESTIONS.md Q-028).
prop(A, "signature", "signature.on", true, SWITCH)
prop(A, "signature", "signature.source", "class", { "class", "neutral", "custom" })
prop(A, "signature", "signature.custom", P.cream, COLOR)
prop(A, "signature", "signature.alpha", U0.signatureAlpha, SHARE)
prop(A, "signature", "signature.weight", U0.signatureWeight, { lo = 1, hi = 8 })
prop(A, "signature", "signature.reach", Construct.SIGNATURE.reach, SHARE)
prop(A, "signature", "signature.leg", Construct.SIGNATURE.unitLeg, { lo = 0, hi = 200 })
prop(A, "signature", "signature.place", "left", { "left", "right" })
prop(A, "signature", "signature.support", false, SWITCH)
prop(A, "signature", "signature.supportAlpha", 0.8, SHARE)

-- The power fill (timing-power 4.5): source, construction, base and depth of formula C or A,
-- opacity, saturation and brightness; its track and border.
prop(A, "power", "power.source", "power", { "power", "class", "custom" })
prop(A, "power", "power.custom", P.powerCustom, COLOR)
prop(A, "power", "power.build", "C", { "C", "A", "Flat" })
prop(A, "power", "power.base", "dark", { "dark", "quiet" })
prop(A, "power", "power.depth", Style.PORCELAIN_TIMING.depth.dark, { lo = 0, hi = 110 })
prop(A, "power", "power.texture", "Flat", LIST)
prop(A, "power", "power.alpha", UP0.fillAlpha, SHARE)
prop(A, "power", "power.saturation", 1, GAIN)
prop(A, "power", "power.brightness", 1, GAIN)
prop(A, "track", "track.color", P.track, COLOR)
prop(A, "track", "track.alpha", UP0.trackAlpha, SHARE)
prop(A, "track", "track.texture", "Flat", LIST)
prop(A, "powerBorder", "powerBorder.color", P.powerBorder, COLOR)
prop(A, "powerBorder", "powerBorder.alpha", UP0.borderAlpha, SHARE)
prop(A, "powerBorder", "powerBorder.size", 1, { lo = 0, hi = 8 })
prop(A, "powerBorder", "powerBorder.min", UP0.borderMin, { lo = 0, hi = 100 })

-- Texts (4.5; timing-power 4.5): each text's font, size (logical units), outline, shadow,
-- opacity, color source, alignment and offsets (logical units, y up). inset and base are the
-- approved arrangement in reference px; align picks where the text anchors on the body. The
-- class label (D8) follows the name: its baseline base px below the name's, starting gap px
-- after the name's measured end and at least after px after the name's start.
Player.TEXTS = { "name", "amount", "percent", "powerText", "level", "t1", "t2", "t3", "t4", "classLabel" }
Player.TEXT = {
    name = { x = 11, inset = 11, base = 17, size = 17, limit = 0, align = "LEFT", role = "body" },
    amount = { x = 11, inset = 11, base = 33, size = 12, align = "LEFT", role = "numbers" },
    percent = { inset = 13, base = 35, size = 34, sign = true, align = "RIGHT", role = "numbers" },
    powerText = { inset = 7, size = 12, drop = 0.34, align = "RIGHT", role = "numbers" },
    level = { size = 0, align = "RIGHT", role = "numbers" },
    t1 = { size = 11, align = "CENTER", role = "body" }, t2 = { size = 11, align = "CENTER", role = "body" },
    t3 = { size = 11, align = "CENTER", role = "body" }, t4 = { size = 11, align = "CENTER", role = "body" },
    classLabel = { base = -1, after = 50, gap = 8, size = 10.5, role = "numbers" },
}
Player.TEXT.power = Player.TEXT.powerText

-- Study 027-R1's assembly on the V2 body (renderParadigmV2, HTML 1748-1772; handoff 01 lines 24
-- and 33), reference px from the chassis' top-left. The name sits above the bar, its baseline 10 px
-- over its top and 10 px in. The amount and the percent sit on the bar (Study 068): the amount 29 px
-- in from its end, the percent ending 15 px from the other, its baseline 12.5 px below the middle.
-- The class label's baseline is 1 px above the name's (HTML 1751). The power text sits on the
-- power strip as Study 030 sets its percent (its power()): 9.5 px,
-- its end 6 px in from the strip's right end, its baseline 10.4 px down the 14 px strip (3.4
-- below the middle). The other texts keep Porcelain's places.
Player.TEXT_V2 = {
    name = { inset = 10, base = -10, size = 19 },
    amount = { inset = 29, base = 28, size = 16, align = "RIGHT", alpha = 1, font = ns.Media.DISPLAY, outline = "OUTLINE" },
    percent = { inset = 15, middle = 12.5, size = 36, font = ns.Media.DISPLAY, outline = "THICKOUTLINE" },
    powerText = { inset = 6, size = 9.5, drop = 3.4 / 9.5 },
}
local OUTLINES = { "", "OUTLINE", "THICKOUTLINE" }
local ALIGNS = { "LEFT", "CENTER", "RIGHT" }
-- The texts that can sit on the health bar. Under V2 each is Solid (D9; "neutral" at its Solid
-- default, Player.SolidInk, or "custom" at its own color) or Gradient ("class"; from start to
-- end along the text, Player.TextPair). Porcelain keeps its sources.
Player.BAR_TEXTS = { "name", "amount", "percent", "classLabel" }
local ON_BAR = {}
for _, t in ipairs(Player.BAR_TEXTS) do ON_BAR[t] = true end
for _, t in ipairs(Player.TEXTS) do
    local d = Player.TEXT[t]
    prop(A, t, t .. ".font", Style.TYPE[d.role].font, LIST)
    prop(A, t, t .. ".size", d.size / (t:find("^t%d") and 1 or REF), { lo = 0, hi = 100 })
    prop(A, t, t .. ".outline", "", OUTLINES)

    -- The shadow's switch follows the body (on under V2, Player.ARCHITECTURE); its look is the
    -- text's own (Player.TextShadow).

    for _, p in ipairs(Style.TextShadowProps(t .. ".", false)) do prop(A, t, p[1], p[2], p[3]) end
    prop(A, t, t .. ".alpha", 1, SHARE)
    if t ~= "level" then
        prop(A, t, t .. ".source", t == "classLabel" and "class" or "neutral", { "neutral", "class", "custom", "classdark" })
        prop(A, t, t .. ".custom", P.cream, COLOR)
    end

    -- A bar text's gradient ends; untouched, they follow the bar's pair (Player.TextPair). Its
    -- Class (dark) darkness (Player.DarkInk).

    if ON_BAR[t] then
        prop(A, t, t .. ".from", Style.M028.classes.DRUID[1], COLOR)
        prop(A, t, t .. ".to", Style.M028.classes.DRUID[2], COLOR)
        prop(A, t, t .. ".dark", Style.TEXT_DARK.darkness, Style.TEXT_DARK.range)
    end
    -- The class label is placed after the name (I.ClassLabel): it has no alignment of its own.
    if t ~= "classLabel" then prop(A, t, t .. ".align", d.align, ALIGNS) end
    prop(A, t, t .. ".x", 0, OFFSET)
    prop(A, t, t .. ".y", 0, OFFSET)
end

-- Text name's shadow from settings st, for Render.Font: false when off, its own look when it
-- has one, else true (Style.TEXT_SHADOW, for a text with only a switch). A secret switch reads
-- as off. A secret color, or one whose channels are not plain numbers from 0 to 1, gives the
-- switch's shadow. A secret, NaN or infinite offset takes its default, and an alpha outside 0
-- to 1 too, so the look never raises inside Render.Font. NaN fails every bound below.
local isSecret = rawget(_G, "issecretvalue") or function() return false end

local function unit01(v) return type(v) == "number" and not isSecret(v) and v >= 0 and v <= 1 end
local function finiteNumber(v) return type(v) == "number" and not isSecret(v) and v > -math.huge and v < math.huge end

function Player.TextShadow(st, name)
    local on = st[name .. ".shadow"]
    if isSecret(on) or on ~= true then return false end
    local c = st[name .. ".shadowColor"]
    if isSecret(c) or type(c) ~= "table" or not (unit01(c[1]) and unit01(c[2]) and unit01(c[3])) then return true end
    local S = Style.UNIT_TEXT_SHADOW
    local a, x, y = st[name .. ".shadowAlpha"], st[name .. ".shadowX"], st[name .. ".shadowY"]
    return { color = c, alpha = unit01(a) and a or S.alpha, x = finiteNumber(x) and x or S.x, y = finiteNumber(y) and y or S.y }
end

-- Content (1.9ap replacements of Daylight UI's player rows; product.md 7.4 keeps them through
-- Reset to Preset): the amount's format, the percent, the name, the power value, the level and
-- the four extra texts. Defaults are the approved arrangement (unit contract 4.5).
local C = "content"
Player.HEALTH_FORMATS = { "percent", "value", "full", "valuemax", "fullmax", "both", "fullboth", "percentboth", "missing" }
Player.POWER_FORMATS = { "value", "full", "percent", "valuemax", "both", "fullboth", "percentboth" }
Player.TEXT_SLOTS = { "t1", "t2", "t3", "t4" }
Player.TEXT_KINDS = { "level", "health", "power", "name", "class", "status", "group", "guild" }
Player.SEPS = { space = " ", dot = " \194\183 ", bar = " | ", slash = " / ", dash = " - " }
Player.SEP_ORDER = { "space", "dot", "bar", "slash", "dash" }
prop(C, "content", "healthText", "value", Player.HEALTH_FORMATS)
prop(C, "content", "showPercent", true, SWITCH)
prop(C, "content", "percentSign", Player.TEXT.percent.sign, SWITCH)
prop(C, "content", "hideFullHealth", false, SWITCH)
prop(C, "content", "bigNumber", true, SWITCH)
prop(C, "content", "showName", true, SWITCH)
prop(C, "content", "nameLimitLen", Player.TEXT.name.limit, { lo = 0, hi = 60 })
prop(C, "content", "showClassLabel", false, SWITCH)
prop(C, "content", "showPowerText", false, SWITCH)
prop(C, "content", "powerFormat", "value", Player.POWER_FORMATS)
prop(C, "content", "powerPercentSign", false, SWITCH)
prop(C, "content", "hideFullPower", false, SWITCH)
prop(C, "content", "showLevel", false, SWITCH)
prop(C, "content", "levelColor", "difficulty", { "difficulty", "white", "class", "custom" })
prop(A, "level", "levelCustom", Style.LEVEL.value, COLOR)
local MORE = { "none" }
for _, k in ipairs(Player.TEXT_KINDS) do MORE[#MORE + 1] = k end
for _, slot in ipairs(Player.TEXT_SLOTS) do
    prop(C, "content", slot .. ".show", false, SWITCH)
    prop(C, "content", slot .. ".kind", "level", Player.TEXT_KINDS)
    prop(C, "content", slot .. ".kind2", "none", MORE)
    prop(C, "content", slot .. ".kind3", "none", MORE)
    prop(C, "content", slot .. ".healthFormat", "value", Player.HEALTH_FORMATS)
    prop(C, "content", slot .. ".powerFormat", "value", Player.POWER_FORMATS)
    prop(C, "content", slot .. ".sep", "space", Player.SEP_ORDER)
end

-- Power shown (player-parity 3.3): a replacement of Daylight UI's showPower.
prop(C, "content", "showPower", true, SWITCH)

-- Detached power (pre-flight (j); player-parity 3.3): powerAt "free" puts the approved power bar
-- (timing-power 4.5) on its own mover, powerWidth wide; replacements of Daylight UI's powerAt and
-- powerWidth. Where it sits is the power bar's position (Reset position puts it back inside), its
-- width a size. Detaching and attaching never reset a value.
prop("position", "powerPlace", "powerAt", "inside", { "inside", "free" })
prop("size", "powerPlace", "powerWidth", Player.DEFAULTS.w, { lo = 40, hi = 1600 })
Player.LAYOUT_KEYS.powerAt, Player.LAYOUT_KEYS.powerWidth = true, true
Player.POWER_MOVER = "player.power"

-- The assembly under the health (docs/tasks/p1-player-assembly.yaml). "under" (Study 068) puts the
-- power strip and the swing timer under it at the percent's end, and the cast bar at almost the
-- whole width below them. "row" (Study 030) puts the
-- cast bar and the power strip side by side under the health and the swing timer right-aligned
-- under them. "stack" hangs each piece full width under the one above. Untouched, V2 takes
-- "under" and Porcelain the stack (Player.FOLLOW.computed below). rowSplit is the gap between the
-- cast bar and the power strip.
prop("position", "arrangement", "arrangement", "stack", { "under", "row", "stack" })
prop("size", "arrangement", "rowSplit", 8 / REF, { lo = 0, hi = 200 })
Player.LAYOUT_KEYS.arrangement, Player.LAYOUT_KEYS.rowSplit = true, true

-- The row's curated values in reference px (phase-i-values.json power.geometry, cast.geometry,
-- swing.latestPreview): the row 3 px under the health, the cast 14 tall, the power strip 162
-- wide, the swing 162 wide and 4 px under the row.
Player.ROW = { gap = 3, castHeight = 14, power = 162, swing = 162, swingGap = 4 }

-- "under" in reference px: the power strip gap under the health and inset in from the health's end,
-- the swing swingGap under it, the cast castGap under the health, castIn in from its angled end and
-- castLess narrower than it.
Player.UNDER = { gap = 7, inset = 12, castGap = 40, castHeight = 24, castIn = 5, castLess = 14, power = 206, swing = 203,
    swingGap = 3 }

-- The cast bar's and swing timer's keys that change a row piece's size or place, so the frame
-- lays out again before the part redraws. The frame's own keys (w, h, gap, powerHeight,
-- powerAt, powerWidth, showPower, arrangement, rowSplit, architecture) lay it out already.
Player.ROW_KEYS = { ["cast.on"] = true, ["cast.at"] = true, ["cast.from"] = true, ["cast.gap"] = true,
    ["cast.height"] = true, ["cast.width"] = true, ["swing.on"] = true, ["swing.attach"] = true,
    ["swing.width"] = true, ["swing.height"] = true, ["swing.gap"] = true, ["swing.look"] = true,
    ["swingMain.thickness"] = true, ["swingOff.thickness"] = true, ["swingRanged.thickness"] = true }

-- The cast bar hangs under the power bar on its own (cast.from "power"): it and the swing timer
-- under it leave the frame's row.
function Player.CastOnFreePower(t)
    return t["cast.at"] ~= "free" and t["cast.from"] == "power" and t.showPower ~= false and t.powerAt == "free"
end

-- The detached bar's first spot (a CENTER offset in UIParent units), set at first adoption
-- (Player.PowerHome).
Player.DEFAULTS.powerHome = { x = 0, y = 0 }
Player.DAYLIGHT_POWER_MOVER = "unitframes.playerPower"

-- Daylight UI's detached player power bar's first spot (Units.lua v2.8.2 POWER_MOVERS.player:
-- BOTTOM, 0, 215 from the screen's bottom).
Player.DAYLIGHT_POWER_HOME = { x = 0, bottom = 215 }

-- The frame's fade (pre-flight (i); player-parity 3.3): Daylight UI's fade engine runs it from
-- the store's fade table (me.RegisterFade, as Meter.Fade does), with the full-health and
-- full-mana waits. Daylight UI's player defaults, held as data (DaylightUI_UnitFrames/Defaults.lua
-- v2.8.2 player.fade, Fade.lua Fade.DEFAULT; ledger 1.9bh). The power bar's own fade
-- (powerOwnFade, powerFade with its empty and full waits) applies to a detached bar only, as
-- Daylight UI's does (Units.lua ns.OwnFade); otherwise the bar fades with the frame.
Player.FADE_MODES = { "never", "ooc", "combat", "always", "float" }
Player.DEFAULTS.fade = { mode = "never", alpha = 0, mouseover = true, target = true, targetEnemy = false, delay = 4.5,
    opacity = 1, fullHealth = false, fullMana = false }
Player.KIND.fade = "fade"
Player.DEFAULTS.powerFade = { mode = "never", alpha = 0, mouseover = true, target = true, targetEnemy = false, delay = 4.5,
    opacity = 1, empty = false, full = false }
Player.KIND.powerFade = "fade"
prop("fade", "fade", "powerOwnFade", false, SWITCH)
Player.FADE_FIELDS = { mode = Player.FADE_MODES, alpha = SHARE, opacity = SHARE, mouseover = SWITCH, target = SWITCH,
    targetEnemy = SWITCH, delay = { lo = 0, hi = 30 }, fullHealth = SWITCH, fullMana = SWITCH, empty = SWITCH,
    full = SWITCH }

-- Seconds a health change keeps the full-health wait awake, and a secret mana change the
-- full-mana wait while full health waits too (Units.lua v2.8.2 ns.HEALTH_WAKE, ns.MANA_QUIET).
Player.HEALTH_WAKE = 0.3
Player.MANA_QUIET = 7

-- Seconds a health change shows the frame at least in "float" (Fade.lua v2.8.3 Fade.WAKE).
Player.FLOAT_WAKE = 1

-- The signals' settings (docs/tasks/player-standin.md S1 pre-flight (iii)): curated defaults until
-- the player sets one. Offsets are logical units; the icon size is reference px (unit contract
-- 4.8, 28 by default).
local SIG = "signals"
local SIGNALS = {
    { "predictHeals", true, SWITCH }, { "predictAbsorbs", true, SWITCH }, { "showResting", true, SWITCH },
    { "showLeader", true, SWITCH }, { "showPvP", true, SWITCH }, { "showThreat", true, SWITCH },
    { "combatStyle", "sword", { "sword", "text" } }, { "iconSize", 28, { lo = 8, hi = 64 } },
    { "leftX", 0, OFFSET }, { "leftY", 0, OFFSET }, { "rightX", 0, OFFSET }, { "rightY", 0, OFFSET },
    { "druidMana", true, SWITCH }, { "costPreview", true, SWITCH }, { "regenSweep", "off", { "off", "on" } },
    { "regenTicks", false, SWITCH },
}
for _, s in ipairs(SIGNALS) do prop(SIG, "signals", s[1], s[2], s[3]) end

-- Per-instance prediction colors and opacities (unit.md 7.1): Daylight UI's global colors.* or
-- the instance's own ("custom"). Untouched, V2 draws its own and Porcelain follows Daylight UI
-- (Player.FOLLOW.computed below). The defaults here are Porcelain's.
Player.PREDICT_LAYERS = { "heals", "ownHeals", "absorbs", "overshield", "healAbsorbs" }
prop(A, "predict", "predict.source", "daylight", { "daylight", "custom" })
prop(A, "predict", "predict.heals", Style.PREDICTION.heals, COLOR)
prop(A, "predict", "predict.ownHeals", Style.PREDICTION.ownHeals, COLOR)
prop(A, "predict", "predict.absorbs", Style.PREDICTION.absorbs, COLOR)
prop(A, "predict", "predict.overshield", Style.PREDICTION.absorbs, COLOR)
prop(A, "predict", "predict.healAbsorbs", Style.PREDICTION.bad, COLOR)
for _, layer in ipairs(Player.PREDICT_LAYERS) do
    prop(A, "predict", "predict." .. layer .. "Alpha", Style.PREDICTION[layer .. "Alpha"], SHARE)
end

-- The incoming heal's look (pre-flight (h)): Daylight UI's colors.healStyle by default, or the
-- instance's own flat, glow or flow.
prop(A, "predict", "predict.look", "daylight", { "daylight", "flat", "glow", "flow" })

-- The health body's architecture (owner, 2026-12-12): "v2", the Study 027-R1 V2 material
-- (Render.Material, docs/tasks/player-v2-health-plan.md), or "porcelain", today's body, kept for
-- comparison and rollback. The material's own keys come from Style.MATERIAL_PROPS; the keys both
-- bodies share take the chosen architecture's default while untouched (Player.ARCHITECTURE).
prop("architecture", "architecture", "architecture", "v2", { "v2", "porcelain" })
for _, p in ipairs(Style.MaterialProps("health.", "", { ["tone.alpha"] = 0 })) do
    if not Player.SETTINGS[p.key] then prop(A, p.group, p.key, p.default, p.spec) end
end

-- The one flash switch for hits and heals became Damage flash and Healing flash (D15 Q8): a
-- stored choice reaches both once (Layout schema 11), and the old key is never written again.
Player.FOLLOW.split = { ["border.flash"] = { "border.damageFlash", "border.healFlash" } }

-- The identity rail over the V2 body (Study 030 G R1; docs/tasks/p1-player-rail.yaml): its
-- settings are Style.IDENTITY_RAIL_PROPS under "rail.", sizes in reference px.
Player.RAIL = "rail."
local RAIL = Player.RAIL
local RAIL_SPEC = { switch = SWITCH, color = COLOR, list = LIST }
for _, p in ipairs(Style.IDENTITY_RAIL_PROPS) do
    prop(A, p[2], Player.RAIL .. p[1], p[3], RAIL_SPEC[p[4]] or p[4])
end

-- The rail's offsets from its place, in logical units as the frame's other offsets (x right, y
-- up). They move the rail and nothing else (docs/tasks/rail-layered.yaml).
prop(A, "rail", "rail.x", 0, OFFSET)
prop(A, "rail", "rail.y", 0, OFFSET)
Player.RAIL_OFFSETS = { ["rail.x"] = true, ["rail.y"] = true, ["rank.x"] = true, ["rank.y"] = true }

-- A rail is a tag on the V2 body's top border (D36): RAIL_DEPTH levels under the health bar L, so
-- over it below 0. Its slab stands at L + 3, over the body's border, its texts at L + 5, under the
-- body's own, and its glow behind the body, RAIL_UNDER from the slab. The body's bars stand BODY_RISE levels over a child's own level. The body's bloom
-- and shadow keep their level under the frame (BODY_UNDER, from L), as before the rise.
Player.BODY_RISE = 4
Player.RAIL_DEPTH = -3
Player.RAIL_UNDER = Player.RAIL_DEPTH - Player.BODY_RISE
Player.BODY_UNDER = Render.MATERIAL_LEVELS.under - Player.BODY_RISE

-- Sets frame's level to level and every frame under it to its own distance from frame, so a
-- part docked on the body (the cast bar, the swing timer) stands over the risen bars as it stood
-- over them before. The levels are set whether or not the client moves children with their
-- parent, so both end the same.
function Player.HoldLevel(frame, level)
    local was = frame:GetFrameLevel()
    if was == level then return end
    local want = {}
    local function walk(fr)
        for _, c in ipairs({ fr:GetChildren() }) do
            want[#want + 1] = { c, c:GetFrameLevel() + level - was }
            walk(c)
        end
    end
    walk(frame)
    frame:SetFrameLevel(level)
    for _, w in ipairs(want) do w[1]:SetFrameLevel(math.max(0, w[2])) end
end

local R1 = Style.R1
Player.ARCHITECTURE = {
    porcelain = { w = Player.DEFAULTS.w, h = Player.DEFAULTS.h, ["missing.color"] = P.missing,
        ["missing.alpha"] = U0.missingAlpha, ["border.color"] = P.border, ["border.alpha"] = U0.borderAlpha,
        ["border.size"] = 1 },
    v2 = { w = Style.COMIC.width / REF, h = Style.COMIC.height / REF, ["missing.color"] = Style.COMIC.well, ["missing.alpha"] = 1,
        ["border.color"] = Style.COMIC.ink, ["border.alpha"] = 1, ["border.size"] = Style.COMIC.border },
}

-- The texts' sizes, the amount's alignment, opacity and format, every text's shadow switch and
-- the bar texts' color source follow the body (Player.TEXT_V2; D9's Solid). The amount and the
-- percent wear an outline under V2.
local TV2 = Player.TEXT_V2
local porcelainKeys = { "name.size", "amount.size", "percent.size", "powerText.size", "amount.align", "amount.alpha",
    "amount.outline", "amount.font", "percent.outline", "percent.font", "healthText", "name.source", "amount.source", "percent.source", "classLabel.source" }
for _, t in ipairs(Player.TEXTS) do porcelainKeys[#porcelainKeys + 1] = t .. ".shadow" end
for _, key in ipairs(porcelainKeys) do
    Player.ARCHITECTURE.porcelain[key] = Player.DEFAULTS[key]
end
local V2 = Player.ARCHITECTURE.v2
V2["name.size"], V2["amount.size"], V2["percent.size"] = TV2.name.size / REF, TV2.amount.size / REF, TV2.percent.size / REF
V2["powerText.size"] = TV2.powerText.size / REF
V2["amount.align"], V2["amount.alpha"], V2["amount.outline"] = TV2.amount.align, TV2.amount.alpha, TV2.amount.outline
V2["amount.font"] = TV2.amount.font
V2["percent.font"], V2["percent.outline"] = TV2.percent.font, TV2.percent.outline
for _, t in ipairs(Player.TEXTS) do V2[t .. ".shadow"] = false end
V2.healthText = "full"
for _, t in ipairs(Player.BAR_TEXTS) do V2[t .. ".source"] = "neutral" end
-- The body the live stand-in frame draws, by its store (weak keys; Player.Body). A body asked for
-- in a fight is stored at once but drawn only when the layout runs, so until then every default
-- resolved from that store follows the body drawn.
local APPLIED = setmetatable({}, { __mode = "k" })
Player.APPLIED = APPLIED

-- The body a store's defaults follow: the one its live frame draws, else the one it chose.
function Player.Body(t)
    local applied = APPLIED[t]
    if applied then return applied end
    return rawget(t, "architecture") == "porcelain" and "porcelain" or "v2"
end

Player.FOLLOW.computed = {}
for key in pairs(Player.ARCHITECTURE.v2) do
    Player.FOLLOW.computed[key] = function(t)
        local v = (APPLIED[t] == "v2" and V2 or Player.ARCHITECTURE[Player.Body(t)])[key]
        if type(v) == "table" then return { v[1], v[2], v[3] } end
        return v
    end
end

-- A bar text's shadow color and opacity default to the black shadow for every source
-- (Style.TextShadowColor); a split Class (dark) text casts it on both sides.
for _, t in ipairs(Player.BAR_TEXTS) do
    Player.FOLLOW.computed[t .. ".shadowColor"] = function() return Style.TextShadowColor() end
    Player.FOLLOW.computed[t .. ".shadowAlpha"] = function() return Style.TextShadowAlpha() end
end

-- Whether the identity rail is on: V2 with rail.on and a height. The rail replaces the floating
-- name, the class label and the level text (owner, Option A, 2026-12-13). While it is on they
-- are not drawn and their stored values wait. With the rail off every text lays out as before
-- the rail.
local RAIL_ON, RAIL_HEIGHT = Player.RAIL .. "on", Player.RAIL .. "height"
function Player.RailDrawn(t)
    if t[RAIL_ON] == false then return false end
    local h = t[RAIL_HEIGHT]
    return type(h) == "number" and h > 0 and Player.Body(t) == "v2"
end

-- The Player's amount stands at the body's start, opposite the percent. Every other frame's keeps the end (Player.Tables).
local alignOf = Player.FOLLOW.computed["amount.align"]
Player.FOLLOW.computed["amount.align"] = function(t)
    return Player.Body(t) == "v2" and "LEFT" or alignOf(t)
end

-- The record of what first use found on Daylight UI's frames (adopted; owner, 2026-12-12): only
-- Porcelain reads it, for a key the store does not hold. V2 never does.
Player.FOLLOW.over = function(t, k)
    if APPLIED[t] == "v2" or k == "architecture" or Player.Body(t) ~= "porcelain" then return nil end
    local rec = rawget(t, "adopted")
    if type(rec) ~= "table" then return nil end
    local v = rec[k]
    if type(v) == "table" then
        local c = {}
        for i, x in pairs(v) do c[i] = x end
        return c
    end
    return v
end

-- The health color's source, shared with V2's Chromatic fill: untouched, V2 draws the class pair
-- and Porcelain keeps its own default or its preset's. The custom color is V2's Chromatic start.
Player.ARCHITECTURE.porcelain["health.custom"] = Player.DEFAULTS["health.custom"]
Player.ARCHITECTURE.v2["health.custom"] = Style.M028.classes.DRUID[1]
Player.FOLLOW.computed["health.custom"] = function(t)
    local v = Player.ARCHITECTURE[Player.Body(t)]["health.custom"]
    return { v[1], v[2], v[3] }
end
Player.FOLLOW.computed["health.source"] = function(t)
    if Player.Body(t) == "v2" then return "class" end
    local set = Player.PRESETS[t.preset]
    if set and type(set["health.source"]) ~= "nil" then return set["health.source"] end
    return Player.DEFAULTS["health.source"]
end

-- The predictions' source, colors and opacities: untouched, V2 draws PenUltimate UI's own
-- (Style.PREDICTION_V2) and Porcelain keeps its defaults. Porcelain's overshield takes the
-- instance's absorb color until it is set.
local function copy(v)
    if type(v) == "table" then return { v[1], v[2], v[3] } end
    return v
end
Player.FOLLOW.computed["predict.source"] = function(t)
    if Player.Body(t) == "v2" then return "custom" end
    return Player.DEFAULTS["predict.source"]
end
for _, layer in ipairs(Player.PREDICT_LAYERS) do
    for _, key in ipairs({ layer, layer .. "Alpha" }) do
        Player.FOLLOW.computed["predict." .. key] = function(t)
            if Player.Body(t) == "v2" then return copy(Style.PREDICTION_V2[key]) end
            if key == "overshield" then return copy(t["predict.absorbs"]) end
            return copy(Player.DEFAULTS["predict." .. key])
        end
    end
end

-- The eye panel (Eyes.lua, Style.EYES): how high it stands at rest and open, when it has the
-- unit's color (the owner's Color cut: always), the dots over it and its outlines, and the way resting shows. The Player and the Target
-- draw it (D.eyes); every description has the keys.
Player.EYES = {}
do
    local E = Style.EYES
    for _, p in ipairs({
        { "on", true, SWITCH }, { "rest", E.rest, { lo = 20, hi = 160 } }, { "open", E.full, { lo = 20, hi = 160 } },
        { "time", E.time, { lo = 0, hi = 1 } }, { "tint", "always", { "always", "fight", "never" } },
        { "source", "class", { "class", "custom" } }, { "custom", Style.COMIC.white, COLOR }, { "alpha", 1, SHARE },
        { "dots", 1, SHARE }, { "cut", true, SWITCH },
        { "art", "eyes", { "eyes", "breakout", "splash" } }, { "layer", ns.Layers.DEFAULT, ns.Layers.LEVELS }, { "figure.scale", 1, { lo = 0.4, hi = 2 } },
        { "figure.x", 0, { lo = -200, hi = 200 } }, { "figure.y", 0, { lo = -200, hi = 200 } },
        { "figure.color", Style.TINT_WHITE, COLOR }, { "figure.alpha", 1, SHARE },
        { "print.on", false, SWITCH }, { "print.color", E.print.color, COLOR }, { "print.alpha", E.print.alpha, SHARE },
        { "print.size", E.print.size, { lo = 0, hi = 20 } },
        { "word", "shrip", { "shrip", "krakk", "none" } }, { "word.burst", true, SWITCH }, { "word.size", E.word.size, { lo = 60, hi = 400 } },
        { "word.alpha", 1, SHARE }, { "word.time", E.word.hold, { lo = 0.1, hi = 2 } },
        { "word.x", 0, { lo = -200, hi = 200 } }, { "word.y", 0, { lo = -200, hi = 200 } },
        { "border.color", Style.COMIC.ink, COLOR }, { "border.alpha", 1, SHARE }, { "border.size", E.border, { lo = 0, hi = 8 } },
        { "keyline.color", Style.COMIC.keyline.color, COLOR }, { "keyline.alpha", 1, SHARE },
        { "keyline.size", E.keyline, { lo = 0, hi = 8 } },
    }) do
        Player.EYES[#Player.EYES + 1] = "eyes." .. p[1]
        prop(A, "eyes", "eyes." .. p[1], p[2], p[3])
    end
    prop(A, "eyes", "rest.look", "zs", { "zs", "icon" })
    prop(A, "eyes", "rest.color", Style.COMIC.paper, COLOR)
    prop(A, "eyes", "rest.alpha", 1, SHARE)

    -- When the offset print shows on the Player and the Target (CombatEdge.lua), and the seconds its glide takes.

    prop(A, "eyes", "plate.when", "fight", { "always", "fight", "never" })
    prop(A, "eyes", "plate.time", E.time, { lo = 0, hi = 1 })
end

-- The comic styles by name, the default first (Study 068): each fills in the same settings, and every one of them
-- is the player's to change after.
Player.EYE_STYLES = {}
do
    local KEYS = { "on", "art", "tint", "print.on", "word", "word.burst" }
    local dots = Style.COMIC.tone.alpha
    for _, s in ipairs({
        { "cut", "Color cut", true, "eyes", "always", false, "shrip", true, 0 },
        { "ink", "Ink to color", true, "eyes", "fight", false, "shrip", true, 0 },
        { "living", "Living ink", true, "eyes", "never", false, "shrip", true, 0 },
        { "breakout", "Breakout", true, "breakout", "never", false, "shrip", false, 0 },
        { "panel", "Color panel", true, "eyes", "always", true, "shrip", true, dots },
        { "splash", "Splash page", true, "splash", "always", false, "krakk", false, dots },
        { "none", "No art", false, "eyes", "always", false, "shrip", true, 0 },
    }) do
        local values = {}
        for i, key in ipairs(KEYS) do values["eyes." .. key] = s[i + 2] end
        values["tone.alpha"] = s[#KEYS + 3]
        Player.EYE_STYLES[#Player.EYE_STYLES + 1] = { id = s[1], label = s[2], values = values }
    end
end

-- The power strip's look (docs/tasks/p1-power.yaml): "C" the comic strip, "E" Atmospheric Echo, "A"
-- Original Foot, "B" Quiet Chromatic and "D" Recessed Current draw the shared material
-- (Style.POWER_LOOK); "porcelain" keeps the formula C or A stops, with power.build, power.base
-- and power.depth. Untouched, V2 draws C and Porcelain keeps its stops. The material's keys are
-- "power." and its name; each follows the chosen look until the player sets it. The fill's colors
-- are power.source and power.custom, shared with the stops; power.custom2 follows power.custom, so
-- one custom color draws one color.
Player.POWER_LOOKS = { "C", "E", "A", "B", "D", "porcelain" }
prop(A, "power", "power.look", "C", Player.POWER_LOOKS)
Player.POWER_MATERIAL = { "cut", "tail", "mode", "tone.source", "tone.custom", "tone.alpha", "tone.pitch", "fade.alpha",
    "fade.width", "shine.color", "shine.alpha", "shine.size", "shine.y", "slant.color", "slant.alpha", "slant.size",
    "keyline.color", "keyline.alpha", "keyline.size", "plate.color", "plate.alpha", "plate.x", "plate.y", "custom2", "missing.color", "missing.alpha", "glow.strength", "glow.source",
    "glow.custom", "bloom.alpha", "bloom.softness", "bloom.spread", "bloom.source", "bloom.custom", "bloom.saturation",
    "shadow.alpha", "shadow.color", "shadow.softness", "shadow.spread", "shadow.x", "shadow.y", "fill.texture", "texture.kind",
    "ghost.color", "ghost.alpha", "texture.grainAlpha", "border.source", "border.color", "border.alpha", "border.size" }
do
    local wanted = {}
    for _, name in ipairs(Player.POWER_MATERIAL) do wanted["power." .. name] = name end
    for _, p in ipairs(Style.MaterialProps("power.", "power.", Style.PowerOver("C"))) do
        local name = wanted[p.key]
        if name then
            prop(A, "power", p.key, p.default, p.spec)
            Player.FOLLOW.computed[p.key] = function(t) return copy(Style.PowerDefault(name, t["power.look"])) end
        end
    end
end

-- The strip's own pieces (Style.POWER_PIECES): A's bridge, D's inset, inner glow and lit edge,
-- under "power." and their name, each following the chosen look until the player sets it.

Player.POWER_PIECES = {}
for _, p in ipairs(Style.POWER_PIECES) do
    local name, key = p[1], "power." .. p[1]
    Player.POWER_PIECES[#Player.POWER_PIECES + 1] = name
    prop(A, "power", key, copy(Style.PowerPieceDefault(name, "C")), p[3])
    Player.FOLLOW.computed[key] = function(t) return copy(Style.PowerPieceDefault(name, t["power.look"])) end
end
Player.DEFAULTS["power.custom2"] = P.powerCustom
Player.FOLLOW.computed["power.custom2"] = function(t) return copy(t["power.custom"]) end
Player.FOLLOW.computed["power.look"] = function(t) return Player.Body(t) == "porcelain" and "porcelain" or "C" end
Player.DEFAULTS["power.alpha"] = 1
Player.FOLLOW.computed["power.alpha"] = function(t) return t["power.look"] == "porcelain" and UP0.fillAlpha or 1 end

-- The arrangement follows the body. Under the row, an untouched size or gap of an attached
-- piece takes the row's value; a stored one keeps winning, and a piece on its own keeps the
-- stack's defaults. The cast fills the row's left: the body less the power strip and the split.
Player.FOLLOW.computed.arrangement = function(t) return Player.Body(t) == "porcelain" and "stack" or "under" end

local function under(t) return t.arrangement == "under" end
local function rowOf(t) return under(t) and Player.UNDER or Player.ROW end
local function inRow(t) return t.arrangement ~= "stack" end
local function powerInRow(t) return inRow(t) and t.showPower ~= false and t.powerAt ~= "free" end
local function castInRow(t) return inRow(t) and t["cast.at"] ~= "free" end
local function swingInRow(t) return inRow(t) and t["swing.attach"] ~= false end
Player.PowerInRow = powerInRow

Player.FOLLOW.computed.gap = function(t) return inRow(t) and rowOf(t).gap / REF or Player.DEFAULTS.gap end
Player.FOLLOW.computed.powerWidth = function(t)
    if inRow(t) and t.powerAt ~= "free" then return rowOf(t).power / REF end
    return Player.DEFAULTS.powerWidth
end
Player.FOLLOW.computed["cast.gap"] = function(t)
    if castInRow(t) then return under(t) and Player.UNDER.castGap / REF or t.gap end
    return Player.DEFAULTS["cast.gap"]
end
Player.FOLLOW.computed["cast.height"] = function(t)
    if castInRow(t) then return rowOf(t).castHeight / REF end
    return Player.DEFAULTS["cast.height"]
end
Player.FOLLOW.computed["cast.width"] = function(t)
    if not castInRow(t) then return Player.DEFAULTS["cast.width"] end
    if Player.CastOnFreePower(t) then return t.powerWidth end
    if under(t) then return math.max(1, t.w - Player.UNDER.castLess / REF) end
    if not powerInRow(t) then return t.w end
    return math.max(1, t.w - t.powerWidth - t.rowSplit)
end
Player.FOLLOW.computed["swing.width"] = function(t)
    if not swingInRow(t) then return Player.DEFAULTS["swing.width"] end
    if Player.CastOnFreePower(t) then return t.powerWidth end
    return not under(t) and powerInRow(t) and t.powerWidth or rowOf(t).swing / REF
end
Player.FOLLOW.computed["swing.gap"] = function(t)
    if swingInRow(t) then return rowOf(t).swingGap / REF end
    return Player.DEFAULTS["swing.gap"]
end

-- The once-only first-use rule (owner, 2026-12-12), its steps counted by the mark sizeRule ("v2"
-- is step 1). A store made from now on is marked when made. Values a step takes from the store,
-- adopted from Daylight UI's frames or set by hand (the store cannot tell them apart), move to
-- the record (adopted), where Porcelain still reads them; a value set after the rule is the
-- player's and stays through switches.
-- 1: a store from before V2 (no stored architecture) moves its width and height and stores its
--    architecture.
-- 2: a store that has not chosen Porcelain moves every value first use writes (Player.FirstUseKeys)
--    and its fade tables, which go back to their defaults; the positions stay.
-- 3: moverRoom, the head room 812a8ed recorded, goes. Nothing else changes: no saved spot moves.
Player.SIZE_RULE = 3

-- The record of store s, made when asked for.
local function record(s)
    local rec = rawget(s, "adopted")
    if type(rec) ~= "table" then
        rec = {}
        s.adopted = rec
    end
    return rec
end

local function move(s, rec, k)
    local v = rawget(s, k)
    if type(v) == "nil" then return end
    if type(rawget(rec, k)) == "nil" then rec[k] = v end
    rawset(s, k, nil)
end

function Player.SizeRule(s)
    if type(s) ~= "table" then return end
    local step = rawget(s, "sizeRule")
    if step == "v2" then step = 1 end
    if type(step) ~= "number" then step = 0 end
    if step >= Player.SIZE_RULE then return end
    local old = rawget(s, "adoptedSize")
    if type(old) == "table" then
        local rec = record(s)
        for k, v in pairs(old) do
            if type(rawget(rec, k)) == "nil" then rec[k] = v end
        end
        s.adoptedSize = nil
    end
    if step < 1 and type(rawget(s, "architecture")) == "nil" then
        if type(rawget(s, "w")) ~= "nil" or type(rawget(s, "h")) ~= "nil" then
            local rec = record(s)
            move(s, rec, "w")
            move(s, rec, "h")
            s.architecture = "v2"
        end
    end
    if step < 2 and rawget(s, "architecture") ~= "porcelain" then
        local rec
        for _, k in ipairs(Player.FirstUseKeys()) do
            if type(rawget(s, k)) ~= "nil" then
                rec = rec or record(s)
                move(s, rec, k)
            end
        end
        for _, area in ipairs(Player.FADE_AREAS) do
            local t = rawget(s, area)
            if type(t) == "table" and type(Player.DEFAULTS[area]) == "table" then
                rec = rec or record(s)
                move(s, rec, area)
                local fresh = {}
                for field, v in pairs(Player.DEFAULTS[area]) do fresh[field] = v end
                s[area] = fresh
            end
        end
    end
    s.moverRoom = nil
    s.sizeRule = Player.SIZE_RULE
end

table.sort(Player.FOLLOW.keys)

-- The element groups whose properties change only colors, materials and the draw list: a change
-- repaints the frame (I.Colors) without laying it out again.
Player.PAINT_GROUPS = { field = true, tint = true, missing = true, border = true, signature = true, power = true,
    track = true, powerBorder = true, ghost = true, glow = true, texture = true, identity = true, bloom = true,
    shadow = true }

-- The keys that move the signals' places; the others only repaint or read again.
Player.SIGNAL_LAYOUT = { iconSize = true, leftX = true, leftY = true, rightX = true, rightY = true, combatStyle = true }

-- Presets are recipes (ledger 1.9bj; unit contract 4.3): each fills untouched keys, and a key
-- the player set stays set through a switch. Quiet Class adds the tint and the Quiet power base
-- and depth; Full Class takes the class color under the OKLCH ceiling (MATERIAL_CEILING) and
-- follows Dark otherwise (pre-flight (e)).
Player.PRESETS = {
    dark = {},
    quiet = { ["tint.on"] = true, ["power.base"] = "quiet", ["power.depth"] = Style.PORCELAIN_TIMING.depth.quiet },
    class = { ["health.source"] = "class", ["health.ceiling"] = Style.MATERIAL_CEILING },
}
Player.FOLLOW.styled = { key = "preset", values = Player.PRESETS }

-- Global appearance (Links.lua): a linked key the store does not hold reads the stored global
-- value first. Links apply to the V2 body only; Porcelain keeps its own defaults.
local Links = ns.Links
function Player.LinksApply(t) return Player.Body(t) == "v2" end
Links.WHEN[Player.KEY] = Player.LinksApply
Player.FOLLOW.link, Player.FOLLOW.linked = Links.Stage(Player.KEY)

-- Use global, Follow global and Reset section remove values only while both the body drawn and
-- the body chosen are V2: a Porcelain chosen in a fight draws V2 until the fight ends, but its
-- settings are already Porcelain's.
-- Links.Editable asks it only once the links apply (the body drawn is V2).
function Player.LinksEdit(t)
    local chosen = rawget(t, "architecture")
    if type(chosen) == "nil" then return true end
    if secretValue(chosen) then return false end
    return chosen ~= "porcelain"
end
Links.EDIT[Player.KEY] = Player.LinksEdit

-- A global edit repaints the live frame through its own redraw, as a local edit does: paint at
-- once, in a fight too, and protected layout after it. A frame that is not running, or a key
-- with its own value, is left alone, so a stopped frame's store is never made or filled.
for id, name in pairs({ [Player.KEY] = "Production", target = "Target", targettarget = "TargetTarget", focus = "Focus",
        focustarget = "FocusTarget", pet = "Pet", arena = "Arena" }) do
    Links.REDRAW[id] = function(k)
        local inst = Player[name]
        if not (inst and inst.Redraw and inst.Running and inst.Running()) then return end
        if not Links.Follows(id, Layout.Peek(id), k) then return end
        inst.Redraw(k)
        return true
    end
end

-- The Player's and the Target's Health and Power sections, for Follow global and Reset section: the
-- V2 health material's keys, and the power strip's look, material, pieces and opacity. The other
-- single units add their own rows' (Secondary.lua).
do
    local health = {}
    for _, p in ipairs(Style.MaterialProps("health.", "")) do health[#health + 1] = p.key end
    local power = { "power.look", "power.alpha" }
    for _, name in ipairs(Player.POWER_MATERIAL) do power[#power + 1] = "power." .. name end
    for _, name in ipairs(Player.POWER_PIECES) do power[#power + 1] = "power." .. name end

    -- The name rail's keys, and the look of each text the page's Text choice offers.

    local rail, text, LOOK = { "rail.x", "rail.y" }, {}, {}
    for _, p in ipairs(Style.IDENTITY_RAIL_PROPS) do rail[#rail + 1] = "rail." .. p[1] end
    for field in ("font size outline shadow shadowColor shadowAlpha shadowX shadowY alpha source custom from to dark align x y"):gmatch("%a+") do
        LOOK[field] = true
    end
    for _, t in ipairs(Player.TEXTS) do
        for field in pairs(LOOK) do
            if type(Player.SETTINGS[t .. "." .. field]) ~= "nil" then text[#text + 1] = t .. "." .. field end
        end
    end
    table.sort(text)
    for _, id in ipairs({ Player.KEY, "target" }) do
        Links.Section(id, "health", health)
        Links.Section(id, "power", power)
        Links.Section(id, "rail", rail)
        Links.Section(id, "text", text)
    end
end

-- First adoption of the signals' replacements (ledger 1.9ap, 1.9aq (a); brief (iii)): the key and
-- Daylight UI's player row it takes once, only when that row is off its default. regenSweep's
-- looks all map to the one approved mark (on).
Player.ADOPT = { { "predictHeals", "predictHeals" }, { "predictAbsorbs", "predictAbsorbs" },
    { "showResting", "showResting" }, { "showPvP", "showPvP" }, { "showLeader", "showLeader" },
    { "showThreat", "showThreat" }, { "druidMana", "druidMana" }, { "costPreview", "costPreview" },
    { "regenSweep", "regenSweep" }, { "regenTicks", "regenTicks" } }

-- The P4 replacements adopted once, each by its meaning (pre-flight (c)): the key, Daylight UI's
-- row, and a map from its value (nil: the value as is; false: adopt nothing for that value).
Player.ADOPT_LOOK = {
    { "healthText", "healthText" }, { "showPercent", "showPercent" }, { "percentSign", "percentSign" },
    { "hideFullHealth", "hideFullHealth" }, { "bigNumber", "bigNumber" }, { "showName", "showName" },
    { "nameLimitLen", "nameLimitLen" }, { "showPowerText", "showPowerText" }, { "powerFormat", "powerFormat" },
    { "powerPercentSign", "powerPercentSign" }, { "hideFullPower", "hideFullPower" }, { "showPower", "showPower" },
    { "showLevel", "showLevel" }, { "levelColor", "levelColor" }, { "levelCustom", "levelCustom" },
    { "powerText.align", "powerTextPos", { inner = "RIGHT", center = "CENTER", outer = "LEFT" } },
    { "health.source", "colorHealth", { class = "class", custom = "custom", gradient = "value" } },
    { "health.custom", "colorHealthCustom", nil, { "colorHealth", "custom" } },
    { "power.source", "colorPower", { custom = "custom" } },
    { "power.custom", "colorPowerCustom", nil, { "colorPower", "custom" } },
    { "missing.color", "backHealthColor", nil, { "backHealth", "custom" } },
    { "missing.alpha", "backHealthAlpha", nil, { "backHealth", "custom" } },
    { "track.color", "backPowerColor", nil, { "backPower", "custom" } },
    { "track.alpha", "backPowerAlpha", nil, { "backPower", "custom" } },
    { "level.size", "levelTextSize" },
    { "name.size", "@playerText.name" }, { "percent.size", "@playerText.big" }, { "amount.size", "@playerText.percent" },
    { "powerText.size", "@playerText.power" },
    { "missing.texture", "media.healthBack", "lsm" }, { "track.texture", "media.powerBack", "lsm" },
    { "name.font", "media.nameFont" }, { "amount.font", "media.healthFont" }, { "percent.font", "media.healthFont" },
    { "powerText.font", "media.powerFont" }, { "level.font", "media.levelFont" },
    { "name.source", "nameColor", { class = "class", custom = "custom" } },
    { "name.custom", "nameCustom", nil, { "nameColor", "custom" } },
    { "percent.source", "percentColor", { class = "class", custom = "custom" } },
    { "percent.custom", "percentCustom", nil, { "percentColor", "custom" } },
}
for i = 1, 4 do
    local slot = "t" .. i
    for _, field in ipairs({ "show", "kind", "kind2", "kind3", "healthFormat", "powerFormat", "sep" }) do
        Player.ADOPT_LOOK[#Player.ADOPT_LOOK + 1] = { slot .. "." .. field, "texts." .. slot .. "." .. field }
    end
    Player.ADOPT_LOOK[#Player.ADOPT_LOOK + 1] = { slot .. ".size", "texts." .. slot .. ".size" }
end
for _, field in ipairs({ "mode", "alpha", "mouseover", "target", "targetEnemy", "delay", "opacity", "fullHealth", "fullMana" }) do
    Player.ADOPT_LOOK[#Player.ADOPT_LOOK + 1] = { "fade." .. field, "fade." .. field }
end
for _, row in ipairs({ { "powerAt", "powerAt" }, { "powerWidth", "powerWidth" }, { "powerOwnFade", "powerOwnFade" } }) do
    Player.ADOPT_LOOK[#Player.ADOPT_LOOK + 1] = row
end
for _, field in ipairs({ "mode", "alpha", "mouseover", "target", "targetEnemy", "delay", "opacity", "empty", "full" }) do
    Player.ADOPT_LOOK[#Player.ADOPT_LOOK + 1] = { "powerFade." .. field, "powerFade." .. field }
end

-- The fade tables of the frame, the detached power bar, the cast bar and the swing timer.
Player.FADE_AREAS = { "fade", "powerFade", "castFade", "swingFade" }

-- Every store key first use writes but the positions and the width and height: the rows of
-- every adoption list, the text sources a custom color picks, the hands' fill colors. The fade
-- tables are Player.FADE_AREAS.
function Player.FirstUseKeys()
    local keys, seen = {}, {}
    local function add(k)
        if k:find("^%a+Fade%.") or k:find("^fade%.") or seen[k] then return end
        seen[k] = true
        keys[#keys + 1] = k
    end
    add("powerHeight")
    for _, row in ipairs(Player.ADOPT) do add(row[1]) end
    for _, row in ipairs(Player.ADOPT_LOOK) do add(row[1]) end
    local PT, PS = ns.PlayerTiming, ns.PlayerSwing
    if PT then
        for _, rows in ipairs({ PT.ADOPT, PT.ADOPT_MOTION }) do
            for _, row in ipairs(rows) do add(row[1]) end
        end
        for _, k in pairs(PT.SOURCE_OF) do add(k) end
    end
    if PS then
        for _, row in ipairs(PS.ADOPT) do add(row[1]) end
        for _, h in ipairs(PS.HANDS) do
            add(h.prefix .. ".fillSource")
            add(h.prefix .. ".fillCustom")
        end
    end
    return keys
end

-- Daylight UI's player frame defaults (Units.lua ns.SPECS, v2.8.2): BOTTOM, -200, 240 from the
-- screen's bottom. Its border, separator and inside power make up its height (UF.OuterHeight).
Player.DAYLIGHT_HOME = { x = -200, bottom = 240 }
Player.SEPARATOR_PX = 2

-- Daylight UI's gap between a frame and its aura row (Auras.GAP, v2.8.2), in its units.
Player.AURA_GAP = 3

-- A healer's range spell for a group member, best first (game data, as Daylight UI's
-- UF.RANGE_SPELLS lists it): Flash Heal, Lesser Heal; Flash of Light, Holy Light; Lesser
-- Healing Wave, Healing Wave; Regrowth, Healing Touch.
Player.RANGE_SPELLS = { PRIEST = { 2061, 2050 }, PALADIN = { 19750, 635 }, SHAMAN = { 8004, 331 },
    DRUID = { 8936, 5185 } }

-- A helpful spell every low-level character of the class knows, best (lowest level) first, for a
-- target the player cannot attack. A harmful spell gives no answer for a friendly unit, and the
-- game's UnitInRange answers only for the group. Ids are Daylight UI's (UnitFrames.lua
-- RANGE_SPELLS; ActionBars/CdmSpells.lua for Arcane Intellect, Mark of the Wild, Power Word:
-- Fortitude). A class with no entry has no friendly range check, so its friendly target stays as is.
Player.FRIEND_SPELLS = { PRIEST = { 2050, 2061, 1243 }, PALADIN = { 635, 19750 }, SHAMAN = { 331, 8004 },
    DRUID = { 5185, 8936, 1126 }, MAGE = { 1459 } }

-- The group's unit tokens, searched for a unit the client hides (Player.GroupToken).
Player.PARTY_TOKENS, Player.RAID_TOKENS = {}, {}
for i = 1, 4 do Player.PARTY_TOKENS[i] = "party" .. i end
for i = 1, 40 do Player.RAID_TOKENS[i] = "raid" .. i end

-- The local player's class token, whose spells measure another unit's range; nil when the
-- client hides it.
function Player.OwnClass()
    local fnc = rawget(_G, "UnitClass")
    if type(fnc) ~= "function" then return nil end
    local _, token = fnc("player")
    local isSecret = rawget(_G, "issecretvalue")
    if (isSecret and isSecret(token)) or type(token) ~= "string" then return nil end
    return token
end

Player.UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
    "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
    "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FACTION", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_LEVEL" }
Player.EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_UPDATE_RESTING",
    "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_FLAGS_CHANGED", "PVP_TIMER_UPDATE", "ACTIONBAR_UPDATE_STATE",
    "PLAYER_LEVEL_UP", "LOADING_SCREEN_DISABLED" }

-- A polled unit (D.poll) reads everything again every this many reads (Daylight UI's
-- UF.POLL_FULL), its health on the others.
Player.POLL_FULL = 5

-- The state words Daylight UI's own frame writes in its health text (UF.STATE_TEXT).
local STATE_WORD = { offline = "OFFLINE", ghost = "GHOST", dead = "DEAD" }

-- == Units ==
--
-- A unit's description says what a frame instance draws for its unit: the unit token, whether
-- it is always a player, its store key, its property tables, its events, its movers, the Daylight
-- UI piece it stands in for and the parts it draws. Player.New(o) draws o.unit by the
-- description Player.UNITS names for it, or by o.description. Player.Describe makes another
-- description from a base by its differences, so a second unit shares every line of code.

-- The parts only some units draw. Each is off unless the description turns it on.
Player.DRAWS = { "cast", "swing", "cost", "regen", "druidMana", "resting", "combat", "pvpTimer" }

Player.SELF = {
    name = "player", unit = Player.UNIT, player = true, key = Player.KEY, label = "PenUltimate UI player frame",
    defaults = Player.DEFAULTS, settings = Player.SETTINGS, kind = Player.KIND, group = Player.GROUP,
    follow = Player.FOLLOW, unitEvents = Player.UNIT_EVENTS, events = Player.EVENTS,
    piece = "player", enabled = "player.enabled", powerMover = Player.POWER_MOVER,
    frameName = "PenUltimateUIPlayerFrame", powerName = "PenUltimateUIPlayerPowerBar", powerLabel = "PenUltimate UI player power bar",
    -- Daylight UI has no swing timer on retail (Swing.lua Supported).
    draws = { cast = true, swing = not Daylight.Retail(), cost = true, regen = true, druidMana = true, resting = true, combat = true,
        pvpTimer = true },
    noun = "player frame", daylightMover = Player.DAYLIGHT_MOVER,
}

-- The fields Player.Describe builds; every other field is copied from the base, then the spec.
local BUILT = { defaults = true, settings = true, kind = true, group = true, follow = true, draws = true, props = true,
    computed = true, base = true, spec = true }

-- A description from spec's differences to spec.base (Player.SELF when nil):
--   defaults  key = value, the default a declared key takes instead of the base's
--   props     { kind, group, key, default, setting } rows, declared as Player.Prop declares
--   computed  key = function(store), a default that follows other settings
--   draws     part = true or false, over the base's
-- Any other field (unit, player, key, label, events, unitEvents, swap, swapOn, poll, caption,
-- near, piece, enabled, powerMover) replaces the base's. A stated default wins over the base's
-- computed one.
function Player.Describe(spec)
    local base = spec.base or Player.SELF
    local D = { base = base, spec = spec, draws = {} }
    for k, v in pairs(base) do
        if not BUILT[k] then D[k] = v end
    end
    for k, v in pairs(spec) do
        if not BUILT[k] then D[k] = v end
    end
    for k, v in pairs(base.draws or {}) do D.draws[k] = v end
    for k, v in pairs(spec.draws or {}) do D.draws[k] = v == true end
    if type(spec.powerMover) == "nil" and type(spec.key) == "string" then D.powerMover = spec.key .. ".power" end
    return D
end

local function shallow(t)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    return c
end

-- A copy of v whose tables are all new, so an edit in place on the copy reaches no other.
local function deep(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local c = {}
    seen[v] = c
    for k, x in pairs(v) do c[k] = deep(x, seen) end
    local mt = getmetatable(v)
    if mt == COUNTED then return c end
    return setmetatable(c, mt)
end

-- The property tables of description D: the module's own for Player.SELF, else built from the
-- base's and the spec, again after a key was added (Player.keysAdded). Its defaults and setting
-- descriptors are its own copies, nested tables too.
function Player.Tables(D)
    if not D.spec then return D end
    if D.builtAt == Player.keysAdded then return D end
    local B, S = Player.Tables(D.base), D.spec
    D.defaults, D.settings = deep(B.defaults), deep(B.settings)
    D.kind, D.group = shallow(B.kind), shallow(B.group)
    local follow = shallow(B.follow)
    follow.keys = shallow(B.follow.keys)
    follow.computed = setmetatable({ ["amount.align"] = alignOf }, { __index = B.follow.computed })
    for _, p in ipairs(S.props or {}) do
        local kind, group, key, default, setting = p[1], p[2], p[3], p[4], p[5]
        if type(D.defaults[key]) == "nil" then follow.keys[#follow.keys + 1] = key end
        D.defaults[key], D.settings[key], D.kind[key], D.group[key] = deep(default), deep(setting), kind, group
    end
    for key, v in pairs(S.defaults or {}) do
        D.defaults[key] = deep(v)
        follow.computed[key] = false
    end
    for key, fn in pairs(S.computed or {}) do follow.computed[key] = fn end

    -- Each unit's links are its own store id's (Links.MAP), under the same body rule. A group
    -- resolves its links before its tiles read the snapshot, so a member's description has none.

    follow.link, follow.linked = nil, nil
    if type(D.key) == "string" and not D.member then
        if type(Links.WHEN[D.key]) == "nil" then Links.WHEN[D.key] = Player.LinksApply end
        if type(Links.EDIT[D.key]) == "nil" then Links.EDIT[D.key] = Player.LinksEdit end
        follow.link, follow.linked = Links.Stage(D.key)
    end
    table.sort(follow.keys)
    D.follow, D.builtAt = follow, Player.keysAdded
    return D
end

-- Units by name. A unit with no description of its own draws by the player's.
Player.UNITS = { player = Player.SELF }

-- The target (Study 029; docs/tasks/p1-target.yaml): not always a player, no swing timer, no
-- cost, regeneration or druid mana, no resting or combat cue and no PvP countdown; it draws
-- again when the target changes. It stands in for Daylight UI's target frame and its attached
-- cast bar while target.enabled is on, and shows only while a target exists (the game's unit
-- watch). Its body is mirrored: the bevel on the right and the fill anchored at the right. Its
-- rail stands on the body's top at the left with the level, the name and the rank's icon in a dark
-- box at its end (Study 090, owner, 2026-12-30). With the rail off the
-- name sits over the body's right end, at TARGET_TEXT_V2.name.
Player.TARGET_TEXT_V2 = {
    name = { inset = 8, base = -8, size = 19 },
    amount = TV2.amount, percent = TV2.percent, powerText = TV2.powerText,
}

Player.RANK_ORDER = { "normal", "elite", "rare", "rareElite", "boss" }

local RANK_PROPS = {}
do
    local R = Style.RANKS
    -- A Normal unit has no icon, so only the ranks have an ink.
    for _, r in ipairs(Player.RANK_ORDER) do
        if r ~= "normal" then
            RANK_PROPS[#RANK_PROPS + 1] = { A, "rank", "rank." .. r .. ".ink", R[r].ink, COLOR }
        end
    end
    local C = Style.RANK_CREST
    for _, p in ipairs({
        { "railCrest", "rail.crest.on", true, SWITCH }, { "railCrest", "rail.crest.source", "rank", { "rank", "custom" } },
        { "railCrest", "rail.crest.color", C.color, COLOR }, { "railCrest", "rail.crest.alpha", C.alpha, SHARE },
        { "railCrest", "rail.crest.size", C.size, { lo = 0, hi = 60 } },
        { "railCrest", "rail.crest.box.on", true, SWITCH }, { "railCrest", "rail.crest.box.color", C.well.color, COLOR },
        { "railCrest", "rail.crest.box.alpha", C.well.alpha, SHARE }, { "railCrest", "rail.crest.box.pad", C.pad, { lo = 0, hi = 30 } },
        { "railCrest", "rail.crest.line.on", true, SWITCH }, { "railCrest", "rail.crest.line.color", C.line.color, COLOR },
        { "railCrest", "rail.crest.line.alpha", C.line.alpha, SHARE }, { "railCrest", "rail.crest.line.size", C.line.size, { lo = 0, hi = 10 } },
    }) do
        RANK_PROPS[#RANK_PROPS + 1] = { A, p[1], p[2], p[3], p[4] }
    end
    RANK_PROPS[#RANK_PROPS + 1] = { "content", "content", "showAmount", true, SWITCH }
    RANK_PROPS[#RANK_PROPS + 1] = { "content", "content", "rangeFriend", "auto", LIST }
    local TS = Style.TARGET_SIGNALS
    for _, p in ipairs({
        { "aggro", "aggro.color", TS.aggro.color, COLOR }, { "aggro", "aggro.warn", TS.aggro.warn, COLOR },
        { "aggro", "aggro.alpha", 1, SHARE }, { "aggro", "aggro.size", TS.aggro.size, { lo = 0, hi = 8 } },
        { "aggro", "aggro.offset", TS.aggro.offset, { lo = 0, hi = 10 } },
        { "extras", "threatTag.alpha", 1, SHARE },
        { "extras", "threatTag.well.color", TS.tag.well, COLOR }, { "extras", "threatTag.well.alpha", TS.tag.wellAlpha, SHARE },
        { "extras", "threatTag.border.color", TS.tag.border, COLOR },
        { "extras", "threatTag.border.alpha", TS.tag.borderAlpha, SHARE },
        { "extras", "threatTag.border.size", TS.tag.borderSize, { lo = 0, hi = 8 } },
        { "extras", "dots.color", TS.dots.color, COLOR }, { "extras", "dots.alpha", TS.dots.alpha, SHARE },
        { "extras", "dots.edge.color", TS.dots.edge.color, COLOR }, { "extras", "dots.edge.alpha", TS.dots.edge.alpha, SHARE },
        { "extras", "dots.edge.size", TS.dots.edge.size, { lo = 0, hi = 8 } },
        { "extras", "dots.skull.color", TS.dots.skull.color, COLOR }, { "extras", "dots.skull.alpha", 1, SHARE },
        { "extras", "dots.skull.size", 0, { lo = 0, hi = 60 } },
    }) do
        RANK_PROPS[#RANK_PROPS + 1] = { A, p[1], p[2], p[3], p[4] }
    end
    RANK_PROPS[#RANK_PROPS + 1] = { "auras", "auras", "auras.maxOtherDebuffs", 3, { lo = 0, hi = 40 } }
    RANK_PROPS[#RANK_PROPS + 1] = { "auras", "auras", "auras.debuffFilter", "all", { "all", "mine" } }
    RANK_PROPS[#RANK_PROPS + 1] = { "auras", "auras", "auras.buffFilter", "all", { "all", "purge", "mine" } }
    RANK_PROPS[#RANK_PROPS + 1] = { "auras", "auras", "auras.buffTimed", false, SWITCH }
end

Player.UNITS.target = Player.Describe({
    name = "target", unit = "target", player = false, key = "target", label = "PenUltimate UI target frame",
    frameName = "PenUltimateUITargetFrame", powerName = "PenUltimateUITargetPowerBar", powerLabel = "PenUltimate UI target power bar",
    piece = "target", enabled = "target.enabled", swap = "PLAYER_TARGET_CHANGED", noun = "target frame",
    watch = true, mirror = true, ownAmount = true, rank = true, range = true, textV2 = Player.TARGET_TEXT_V2,
    daylightMover = "unitframes.target", daylightHome = { x = 200, bottom = 240 },
    castPiece = "targetCastbar", castName = "PenUltimateUITargetCastBar", castMover = "target.cast",
    castLabel = "PenUltimate UI target cast bar", castTest = "Target cast bar", auraNames = false, auraRules = "target",
    draws = { swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
        pvpTimer = false },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED" },
    events = { "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE",
        "LOADING_SCREEN_DISABLED", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "PLAYER_REGEN_ENABLED",
        "PLAYER_FLAGS_CHANGED" },
    props = RANK_PROPS,
    threat = "mob", follows = { ["target.showThreat"] = "showThreat" },

    -- The outline passes under the rail's texts and the power strip, and over the rail.

    aggro = function(f, ...)
        ns.Secondary.Aggro(f, ...)
        Render.Raise(f.aggro, nil, f.health:GetFrameLevel() - 2)
    end,

    -- Whether threat shows, and the shade's color and opacity until one is picked here, are Daylight UI's (Unit Frames, Colors).

    computed = {
        showThreat = function() return Daylight.Setting("UnitFrames", "target.showThreat") ~= false end,
        ["dots.color"] = function()
            local c = Daylight.Setting("UnitFrames", "colors.dotTint")
            return type(c) == "table" and { c[1] or 0, c[2] or 0, c[3] or 0 } or { unpack(Style.TARGET_SIGNALS.dots.color) }
        end,
        ["dots.alpha"] = function()
            local c = Daylight.Setting("UnitFrames", "colors.dotTint")
            return type(c) == "table" and type(c[4]) == "number" and c[4] or Style.TARGET_SIGNALS.dots.alpha
        end },
    defaults = {
        ["rail.flip"] = false, nameLimitLen = 0, ["name.align"] = "RIGHT",
        ["percent.align"] = "LEFT",
        ["auras.maxDebuffs"] = 5, ["auras.debuffRows"] = 1, ["auras.debuffGrow"] = "left", ["auras.buffGrow"] = "left", ["cast.reverse"] = true,
    },
})

local MANA = 0

-- == Reads ==

local function secret(v)
    local t = rawget(_G, "issecretvalue")
    return type(t) == "function" and t(v) == true
end

-- The last answer per read function and unit, for one frame time.
local groupSeen = setmetatable({}, { __mode = "k" })

-- The group token ("player", "partyN", "raidN") of unit while the game plainly says it is that
-- member; nil otherwise. game(name, ...) calls the game. The client hides who a polled unit is
-- in an instance (the target's target), yet still names a group member by its own token.
-- Daylight UI's UF.GroupToken as behavior (UnitFrames.lua:3763-3792). One search per frame time.
function Player.GroupToken(game, unit)
    if type(unit) ~= "string" then return nil end
    local now = GetTime()
    local seen = groupSeen[game]
    if seen and seen.unit == unit and seen.at == now then return seen.found or nil end
    local function same(g)
        local e = game("UnitExists", g)
        if secret(e) or e ~= true then return false end
        local r = game("UnitIsUnit", unit, g)
        return not secret(r) and r == true
    end
    local found
    if same("player") then
        found = "player"
    else
        local raid = game("IsInRaid")
        local list = (not secret(raid) and raid == true) and Player.RAID_TOKENS or Player.PARTY_TOKENS
        for _, g in ipairs(list) do
            if same(g) then found = g break end
        end
    end
    groupSeen[game] = { unit = unit, at = now, found = found or false }
    return found
end

-- Whether the player can attack unit: a boolean, a secret value, or nil without the API.
function Player.Attackable(unit)
    local fnc = rawget(_G, "UnitCanAttack")
    if type(fnc) ~= "function" then return nil end
    return fnc("player", unit)
end

-- A spell's name, or nil when the client gives none or hides it.
function Player.SpellName(id)
    local S = rawget(_G, "C_Spell")
    if not (type(S) == "table" and type(S.GetSpellName) == "function" and type(id) == "number") then return nil end
    local name = S.GetSpellName(id)
    if secret(name) or type(name) ~= "string" or name == "" then return nil end
    return name
end

-- Whether the player's spellbook holds spell id.
function Player.SpellKnown(id)
    local book = rawget(_G, "C_SpellBook")
    if not (type(book) == "table" and type(book.IsSpellKnown) == "function") then return false end
    local known = book.IsSpellKnown(id)
    return not secret(known) and known == true
end

-- The Friendly range spell dropdown's choices: Automatic, labelled with the spell it uses, then
-- each spell of the class's list the player knows. spellName maps an id to its name, or nil.
function Player.FriendChoices(known, spellName, class, current)
    local list = Player.FRIEND_SPELLS[class] or {}
    local choices, auto = {}, nil
    for _, id in ipairs(list) do
        if known(id) then
            local name = spellName(id)
            if name then
                auto = auto or name
                choices[#choices + 1] = { tostring(id), name }
            end
        end
    end
    local label = auto and ("Automatic (" .. auto .. ")") or "Automatic (no spell for your class)"
    table.insert(choices, 1, { "auto", label })
    local listed = false
    for _, c in ipairs(choices) do listed = listed or c[1] == current end
    if not listed and type(current) == "string" then
        local name = spellName(tonumber(current) or 0)
        choices[#choices + 1] = { current, name or ("Spell " .. current) }
    end
    return choices
end

local function plain(v) return type(v) == "number" and not secret(v) end

-- Setting key of st as a plain finite number, else fallback, so a secret, a NaN or a value of
-- another kind never reaches arithmetic.
local function finite(st, key, fallback)
    local v = st[key]
    if plain(v) and v == v and v > -math.huge and v < math.huge then return v end
    return fallback
end
Player.Finite = finite

-- Number setting key of st for description D: a plain finite value, else D's default (0 when
-- it has none).
local function numberOf(D, st, key)
    local v = finite(st, key)
    if type(v) == "number" then return v end
    return finite(Player.Tables(D).defaults, key, 0)
end

-- Whether st's combat mark is the COMBAT text. A secret style is never compared.
local function combatText(st)
    local v = st.combatStyle
    return not secret(v) and v == "text"
end

-- The first n characters of a plain name (UTF-8 aware); a secret name comes back whole.
function Player.Cut(name, n)
    if secret(name) or type(name) ~= "string" or not plain(n) or n <= 0 then return name end
    local count, stop = 0, #name
    for i = 1, #name do
        local b = name:byte(i)
        if b < 0x80 or b >= 0xC0 then
            count = count + 1
            if count > n then
                stop = i - 1
                break
            end
        end
    end
    return name:sub(1, stop)
end

-- == Numbers ==

-- Health and power numbers follow Daylight UI's General numbers style ("short", "exact", "full",
-- "upto"), read through public GetSetting. Built from Daylight UI's Health.Number, Health.TIERS
-- and configOf (DaylightUI/Health.lua v2.8.3), reused under ledger 1.9bk. AbbreviateNumbers and
-- BreakUpLargeNumbers take a secret, so the client formats the number.
local function tier(at, letter, sig, frac)
    return { breakpoint = at, abbreviation = letter, significandDivisor = sig, fractionDivisor = frac,
        abbreviationIsGlobal = false }
end
Player.NUMBER_TIERS = {
    exact = { tier(1e9, "B", 1e7, 100), tier(1e8, "M", 1e6, 1), tier(1e7, "M", 1e5, 10), tier(1e6, "M", 1e4, 100),
        tier(1e5, "K", 1e3, 1), tier(1e4, "K", 100, 10), tier(1e3, "K", 10, 100), tier(1, "", 1, 1) },
    upto = { tier(1e9, "B", 1e8, 10), tier(1e6, "M", 1e5, 10), tier(1e5, "K", 1e3, 1), tier(1, "", 1, 1) },
}

local numberStyle
local numberConfigs = {}

local function numberConfig(style)
    if type(numberConfigs[style]) == "nil" then
        numberConfigs[style] = false
        local make = rawget(_G, "CreateAbbreviateConfig")
        if Player.NUMBER_TIERS[style] and type(make) == "function" then
            local ok, c = Daylight.Guarded(make, Player.NUMBER_TIERS[style])
            if ok and c then numberConfigs[style] = { config = c } end
        end
    end
    return numberConfigs[style] or nil
end

-- General's numbers style, read once and kept until General changes (Player.ForgetNumbers).
function Player.NumberStyle()
    if type(numberStyle) == "nil" then
        local v = Daylight.Setting("general", "numbers")
        numberStyle = (type(v) == "string" and not secret(v)) and v or "short"
    end
    return numberStyle
end

function Player.ForgetNumbers() numberStyle = nil end

-- A health or power number in General's numbers style. A secret is fine.
function Player.Number(n)
    local abbreviate, breakUp = rawget(_G, "AbbreviateNumbers"), rawget(_G, "BreakUpLargeNumbers")
    if type(abbreviate) ~= "function" then return n end
    local style = Player.NumberStyle()
    if style == "full" and type(breakUp) == "function" then return breakUp(n) end
    local opts = style ~= "short" and numberConfig(style)
    if opts then
        local ok, s = Daylight.Guarded(abbreviate, n, opts)
        if ok then return s end
    end
    return abbreviate(n)
end

-- == Settings ==

-- The file under a missing region or a power track for its texture setting: Porcelain gives
-- its background field, every other material or SharedMedia bar its own file, flat by default.
function Player.BackFile(M, key)
    key = key or "Flat"
    return M.Backs[key] or M.BarFile(key)
end
local function backFile(...) return Player.BackFile(...) end

local function allowedBy(spec, value)
    if spec == SWITCH then
        if type(value) == "boolean" then return value end
        return nil
    end
    if spec == LIST then
        if type(value) == "string" and not secret(value) then return value end
        return nil
    end
    if spec == COLOR then
        -- Three finite numbers from 0 to 1 (NaN fails each bound).

        if type(value) ~= "table" or secret(value) then return nil end
        for i = 1, 3 do
            local c = value[i]
            if not plain(c) or not (c >= 0 and c <= 1) then return nil end
        end
        return { value[1], value[2], value[3] }
    end
    if type(spec) ~= "table" then return nil end
    if spec.lo then
        if not plain(value) or value ~= value then return nil end
        return math.max(spec.lo, math.min(spec.hi, value))
    end
    for _, v in ipairs(spec) do
        if v == value then return v end
    end
    return nil
end
Player.Allowed = allowedBy

-- The combined effective scale of Daylight UI's player frame: General scale times its piece
-- scale (Movers.Scale).
local function daylightScale()
    local master = Daylight.Setting("general", "scale")
    master = plain(master) and master > 0 and master or 1
    return master * Daylight.Mover.PieceScale(Player.DAYLIGHT_MOVER)
end

-- Health height compatible with the player's Daylight UI frame (docs/specs/player-parity.md
-- 4.1): its height less both shell borders, and with power inside and shown less the separator
-- and the power height. Borders and separator are physical px, converted at its scale. Nil
-- when a read is missing.
function Player.DaylightHealth()
    local function n(path)
        local v = Daylight.Setting("UnitFrames", "player." .. path)
        return plain(v) and v or nil
    end
    local height = n("height")
    if not height then return nil end
    local own = Daylight.Setting("UnitFrames", "player.shell.own") == true
    local borderPx = own and n("shell.borderPx") or Daylight.Setting("general", "borderPx")
    if not plain(borderPx) then borderPx = 0 end
    local k = Layout.PxPerUnit() * daylightScale()
    local T = borderPx / k
    local h = height - 2 * T
    if Daylight.Setting("UnitFrames", "player.powerAt") == "inside" and Daylight.Setting("UnitFrames", "player.showPower") ~= false then
        h = h - Player.SEPARATOR_PX / k - (n("powerHeight") or 0)
    end
    return h
end

-- The piece scale first adoption found on Daylight UI's player frame, until PenUltimate UI's mover
-- takes it (the production instance's adoptScale).
local scaleToAdopt

-- Where first adoption writes for store s (owner, 2026-12-12): the store itself once it chose
-- Porcelain, else the record only Porcelain reads (adopted; Player.FOLLOW.over), so V2 takes
-- nothing from Daylight UI's frames. Positions are the exception: they go on the store.
function Player.AdoptInto(s)
    if rawget(s, "architecture") == "porcelain" then return s end
    local rec = rawget(s, "adopted")
    if type(rec) == "table" then return rec end
    return {}
end

-- Keeps a record that adoption wrote into, and only then.
local function keep(s, into)
    if into ~= s and type(rawget(s, "adopted")) ~= "table" and next(into) then s.adopted = into end
end

-- Whether adoption may write key k: neither the store nor the record holds it.
local function open(s, into, k) return type(rawget(s, k)) == "nil" and type(rawget(into, k)) == "nil" end
Player.AdoptOpen = open

-- First adoption (ledger 1.9aq (a), 1.9au item 4): the player's customized Daylight UI sizes, once,
-- for new store s into the table into (Player.AdoptInto; s when not given), from public reads only;
-- a row on its default keeps the approved construction. The spot goes on the store: Daylight UI's
-- saved mover spot, else its default. The piece scale goes on PenUltimate UI's mover when the frame
-- first starts this session, only when adoption writes the store. Daylight UI is never written.
function Player.Inherit(s, into)
    into = into or s
    local function custom(path) return Daylight.IsDefault("UnitFrames", "player." .. path) == false end
    local S = Player.SETTINGS
    if custom("width") then into.w = allowedBy(S.w, Daylight.Setting("UnitFrames", "player.width")) end
    if custom("height") then into.h = allowedBy(S.h, Player.DaylightHealth()) end
    s.sizeRule = Player.SIZE_RULE
    if custom("powerHeight") then
        into.powerHeight = allowedBy(S.powerHeight, Daylight.Setting("UnitFrames", "player.powerHeight"))
    end
    local x, y = Daylight.Mover.Saved(Player.DAYLIGHT_MOVER)
    if x then
        s.home = { x = x, y = y }
    else
        -- The sizes are read from a scratch copy: filling the store here would put defaults
        -- where the adoptions that follow look for the player's own values.
        local scratch = {}
        for k, v in pairs(s) do scratch[k] = v end
        local st = Layout.Fill(scratch, Player.DEFAULTS, Player.FOLLOW)
        local tall = st.h + Player.Rest(st)
        local screen = UIParent:GetHeight() or 768
        s.home = { x = Player.DAYLIGHT_HOME.x, y = -screen / 2 + Player.DAYLIGHT_HOME.bottom + tall / 2 }
    end
    local scale = Daylight.Mover.PieceScale(Player.DAYLIGHT_MOVER)
    if into == s and plain(scale) and scale ~= 1 then scaleToAdopt = scale end
    s.inherited = true
end

-- First use of another unit's store s (description D): the spot of Daylight UI's frame for it
-- goes on the store, in Daylight UI's own order (Movers.Apply): its saved mover spot, else its
-- entry in Movers.DEFAULTS, else the default its module registered (D.daylightHome: x, and
-- bottom from the screen's bottom). Returns the piece scale of that frame when it is not 1, for
-- PenUltimate UI's mover to take at the frame's first start. Daylight UI is never written. D.firstSpot(s) answers the spot itself,
-- for frames whose holder is another size than Daylight UI's.
function Player.InheritSpot(s, D)
    -- A unit placed beside another frame (D.near) takes its spot from that frame's.

    if D.near then
        s.home = D.near(s)
        s.inherited = true
        return nil
    end
    local x, y = Daylight.Mover.Saved(D.daylightMover)
    if not x then x, y = Daylight.Mover.Default(D.daylightMover) end
    if D.firstSpot then
        s.home = D.firstSpot(s)
    elseif x then
        s.home = { x = x, y = y }
    else
        local scratch = {}
        for k, v in pairs(s) do scratch[k] = v end
        local t = Player.Tables(D)
        local st = Layout.Fill(scratch, t.defaults, t.follow)
        local tall = st.h + Player.Rest(st)
        local screen = UIParent:GetHeight() or 768
        local H = D.daylightHome or Player.DAYLIGHT_HOME
        s.home = { x = H.x, y = -screen / 2 + H.bottom + tall / 2 }
    end
    s.inherited = true
    local scale = Daylight.Mover.PieceScale(D.daylightMover)
    if plain(scale) and scale ~= 1 then return scale end
    return nil
end

-- First adoption of the signals' replacements, once per store (the mark signalsAdopted), for a new
-- store and for one made before the signals existed: each Daylight UI row off its default, never
-- over a value the player set here, into the table into (Player.AdoptInto; s when not given). Set
-- once any row answered; with the unit frames off nothing answers, so it runs at the next read.
-- Daylight UI is never written.
function Player.AdoptSignals(s, into)
    if type(rawget(s, "signalsAdopted")) ~= "nil" then return end
    into = into or s
    local answered = false
    for _, pair in ipairs(Player.ADOPT) do
        local key, path = pair[1], "player." .. pair[2]
        local d = Daylight.IsDefault("UnitFrames", path)
        if type(d) ~= "nil" then answered = true end
        if d == false and open(s, into, key) then
            local v = Daylight.Setting("UnitFrames", path)
            if key == "regenSweep" then v = (v ~= "off" and type(v) ~= "nil") and "on" or "off" end
            v = allowedBy(Player.SETTINGS[key], v)
            if type(v) ~= "nil" then into[key] = v end
        end
    end
    if answered then s.signalsAdopted = true end
end

-- Daylight UI's own bar fills by saved key, and the label it registers each under in SharedMedia
-- as "DaylightUI <label>" (DaylightUI/Media.lua v2.8.3 Media.BARS, Media.OWN_BAR,
-- Media.RegisterOwn; ledger 1.9bk).
Player.DAYLIGHT_BARS = { silk = "Silk", glass = "Glass", tube = "Tube", slant = "Slant", brushed = "Brushed",
    grain = "Grain" }
Player.DAYLIGHT_OWN_BAR = "DaylightUI"

-- A saved Daylight UI back texture as Media.BarFile reads it: a shared pick ("lsm:<name>",
-- Media.PREFIX) as saved, one of Daylight UI's own fills by its shared name, else nil. "general"
-- and "daylight" are Daylight UI's own backing, which the missing region and track replace.
function Player.DaylightBar(v)
    if type(v) ~= "string" or secret(v) then return nil end
    if v:sub(1, 4) == "lsm:" then return #v > 4 and v or nil end
    local label = Player.DAYLIGHT_BARS[v]
    return label and "lsm:" .. Player.DAYLIGHT_OWN_BAR .. " " .. label or nil
end

-- First adoption of the P4 replacements (pre-flight (c)), once per store (the mark lookAdopted):
-- each Daylight UI row off its default and meaning the same thing here, mapped by its value, never
-- over a value the player set. A row that needs another row's mode (a custom color) adopts only
-- while that mode holds; a back texture is adopted as Media.BarFile reads it (Player.DaylightBar).
-- Writes to the table into (Player.AdoptInto; s when not given). Daylight UI is never written.
function Player.AdoptLook(s, into)
    if type(rawget(s, "lookAdopted")) ~= "nil" then return end
    into = into or s
    local answered = false

    -- The fade fields the target held before this pass. A field adopted here never counts as
    -- held, so adopting one row does not stop its siblings.

    local had = {}
    for _, area in ipairs({ "fade", "powerFade" }) do
        had[area] = {}
        local t = rawget(into, area)
        if type(t) == "table" then
            for field, v in pairs(t) do
                if type(v) ~= "nil" then had[area][field] = true end
            end
        end
    end

    for _, row in ipairs(Player.ADOPT_LOOK) do
        local key, map, needs = row[1], row[3], row[4]
        local path = row[2]:sub(1, 1) == "@" and row[2]:sub(2) or "player." .. row[2]
        local d = Daylight.IsDefault("UnitFrames", path)
        if type(d) ~= "nil" then answered = true end
        local area, field = key:match("^(%a+)%.(.+)$")
        if area ~= "fade" and area ~= "powerFade" then area, field = nil, nil end
        local held = area and had[area][field] == true
        local ok = d == false and open(s, into, key) and not held
        if ok and needs then ok = Daylight.Setting("UnitFrames", "player." .. needs[1]) == needs[2] end
        if ok then
            local v = Daylight.Setting("UnitFrames", path)
            if map == "lsm" then
                v = Player.DaylightBar(v)
            elseif type(map) == "table" then
                v = map[v]
            end
            if key == "nameLimitLen" and v == 0 then v = nil end
            if area then
                -- false and 0 are values: only nil means nothing to adopt.
                if type(v) ~= "nil" then v = allowedBy(Player.FADE_FIELDS[field], v) end
                if type(v) ~= "nil" then
                    if type(rawget(into, area)) ~= "table" then into[area] = {} end
                    into[area][field] = v
                end
            else
                if type(v) ~= "nil" then v = allowedBy(Player.SETTINGS[key], v) end
                if type(v) ~= "nil" then into[key] = v end
            end
        end
    end
    -- A fade table the target now has is whole: the fields nothing set take the defaults.
    for _, area in ipairs({ "fade", "powerFade" }) do
        local t = rawget(into, area)
        if type(t) == "table" then
            for field, v in pairs(Player.DEFAULTS[area]) do
                if type(t[field]) == "nil" then t[field] = v end
            end
        end
    end
    if answered then s.lookAdopted = true end
end

-- Whether the player set key k in store st (a followed store; the defaults table is never set).
local function touched(st, k) return type(getmetatable(st)) ~= "nil" and type(rawget(st, k)) ~= "nil" end

-- General softness and brightness, read through Daylight UI's public GetSetting (the softened
-- by-value stops; ledger 1.9bk).
local function general(key)
    local v = Daylight.Setting("general", key)
    return plain(v) and v or nil
end

-- The resolved values Style.PlayerColors and Player.DrawList draw from (an instance's store).
function Player.Values(st)
    local v = {
        source = st["health.source"], neutral = st["health.neutral"], custom = st["health.custom"],
        stops = { st["health.low"], st["health.mid"], st["health.high"] },
        saturation = st["health.saturation"], brightness = st["health.brightness"],
        ceiling = (touched(st, "health.saturation") or touched(st, "health.brightness")) and 1 or st["health.ceiling"],
        bodyAlpha = st["health.alpha"], material = st["health.material"],
        fieldAlpha = st["field.depth"] / 100, intensity = st["field.intensity"],
        tintOn = st["tint.on"], tintSource = st["tint.source"], tintCustom = st["tint.custom"], tintAlpha = st["tint.alpha"],
        missingColor = st["missing.color"], missingAlpha = st["missing.alpha"], missingTexture = st["missing.texture"],
        borderColor = st["border.color"], borderAlpha = st["border.alpha"], borderSize = st["border.size"],
        borderSides = st["border.sides"],
        signatureOn = st["signature.on"], signatureSource = st["signature.source"],
        signatureCustom = st["signature.custom"], signatureAlpha = st["signature.alpha"],
        signatureWeight = st["signature.weight"], signatureReach = st["signature.reach"],
        signatureLeg = st["signature.leg"], signaturePlace = st["signature.place"],
        support = st["signature.support"], supportAlpha = st["signature.supportAlpha"],
        softness = general("softness"), generalBrightness = general("brightness"),
        texts = {},
    }
    for _, t in ipairs(Player.TEXTS) do v.texts[t] = { source = st[t .. ".source"], custom = st[t .. ".custom"] } end
    v.power = { source = st["power.source"], custom = st["power.custom"], build = st["power.build"],
        base = st["power.base"], depth = st["power.depth"], alpha = st["power.alpha"],
        texture = st["power.texture"],
        saturation = st["power.saturation"], brightness = st["power.brightness"],
        trackColor = st["track.color"], trackAlpha = st["track.alpha"], trackTexture = st["track.texture"],
        borderColor = st["powerBorder.color"], borderAlpha = st["powerBorder.alpha"],
        borderSize = st["powerBorder.size"], borderMin = st["powerBorder.min"] }
    v.showPower = st.showPower ~= false
    v.architecture = st.architecture == "porcelain" and "porcelain" or "v2"
    v.mat = Style.MaterialRead(st, "health.", "")
    v.powerLook = st["power.look"]
    v.powerMat = Style.MaterialRead(st, "power.", "power.", Style.PowerOver(v.powerLook))
    v.powerPiece = {}
    for _, name in ipairs(Player.POWER_PIECES) do
        local x = st["power." .. name]
        if type(x) == "nil" then x = Style.PowerPieceDefault(name, v.powerLook) end
        v.powerPiece[name] = x
    end

    -- The nested druid mana keeps the stops' opacity until the player sets one, or marks Power
    -- opacity to follow Global appearance (a calibrated consumer, Links.Follow).

    if touched(st, "power.alpha") then
        v.manaAlpha = st["power.alpha"]
    else
        local g = Links.Follow(Player.KEY, st, "power.alpha")
        v.manaAlpha = type(g) == "number" and g or UP0.fillAlpha
    end
    return v
end

-- Whether values v draw the power strip on the material (any look but "porcelain").
function Player.PowerOnMaterial(v)
    return type(v) == "table" and type(v.powerLook) ~= "nil" and v.powerLook ~= "porcelain"
end

local classPair = Style.ClassPair

-- The V2 fill's pair from values v (Player.Values) and a class token: the player's own
-- (health.source "custom": custom to custom2), else the class's pair (classPair); each under the
-- health saturation and brightness (Style.MaterialEnds). Returns from, to.
function Player.BarPair(v, token, pair)
    return Style.MaterialEnds(v.mat, pair or classPair(token))
end

-- A bar text's Solid default under V2 (D9): the class label in Study 027's highlight for the
-- class (else the class color, else cream), the percent and the amount white, every other text cream.
function Player.SolidInk(name, token)
    local R = Style.R1
    if name == "percent" or name == "amount" then return Style.COMIC.white end
    if name ~= "classLabel" then return Style.COMIC.text end
    if type(token) ~= "string" then return R.cream end
    return R.highlight[token] or Style.ClassColor(token)
end

-- A split text's widest amount is its format at the unit's last plain maximum or this, the
-- larger (I.TextBound), in each health text format (Player.HEALTH_FORMATS).
Player.REACH_MAX = 9999999

-- The size a split text's widest forms are measured at, in px; a text's width scales with its size.
Player.BOUND_PX = 64

-- A text's depth under its baseline, a share of its size: the percent draws digits, "%" and
-- capital state words, which sit on it; other texts reach their letters' descent.
Player.DESCENT = { percent = 0.05, text = 0.25 }

-- An outline's width on each side, in px.
Player.OUTLINE_PX = { OUTLINE = 1, THICKOUTLINE = 2 }

-- The switch that shows each bar text.
local SHOW_KEY = { name = "showName", amount = "showAmount", percent = "showPercent", classLabel = "showClassLabel" }

-- Whether settings st draw bar text name: its switch is on, and the rail does not take the name.
-- A text never drawn is not split (Render.TextSplit), so its writes cost what they did.
function Player.TextDrawn(st, name)
    if name == "classLabel" and st.showClassLabel ~= true then return false end
    if st[SHOW_KEY[name]] == false then return false end
    return name ~= "name" or not Player.RailDrawn(st)
end

-- A bar text's gradient from st and values v (Player.Values) for a class token: each end the
-- player set, else the end a profile saved under carry (a text whose ends it carries, the target
-- of target's "name" for its rail name), else the bar's pair at that end (Player.BarPair; pair, a
-- resolver, in place of the class's). Returns from, to.
function Player.TextPair(st, name, v, token, pair, carry)
    local from, to = Player.BarPair(v, token, pair)
    local function own(field, d)
        if touched(st, name .. field) then return st[name .. field] end
        if carry and touched(st, carry .. field) then return st[carry .. field] end
        return d
    end
    return own(".from", from), own(".to", to)
end

-- The fill modes drawn in Dark's grays, where a dark ink cannot read.
local DARK_FILLS = { dark = true, both = true }

-- A bar text's Class (dark) ink from st and values v (Player.Values) for a class token: the end
-- of the bar's pair (Player.BarPair; pair, a resolver of the unit's own) scaled toward black by
-- the text's darkness (Style.DarkInk). A fill drawn in Dark's grays (its mode, or lost true: I.ClassLost)
-- takes the Solid default instead.
function Player.DarkInk(st, name, v, token, pair, lost)
    local mode = type(v) == "table" and type(v.mat) == "table" and v.mat.mode
    if lost or DARK_FILLS[mode] then return Player.SolidInk(name, token) end
    local _, to = Player.BarPair(v, token, pair)
    return Style.DarkInk(to, st[name .. ".dark"]) or Player.SolidInk(name, token)
end

-- The V2 material's resolved values for Render.MaterialPaint from values v (Player.Values), with
-- the player's class pair (classPair) or pair, a resolver of the unit's own; a class with no color
-- to draw (lost true: I.ClassLost) takes the Dark fill flat (Style.MaterialValues).
function Player.MaterialValues(v, token, lost, pair)
    return Style.MaterialValues(v.mat, pair or classPair(token), { token = token, hidden = lost })
end

-- The power strip's pair resolver: source "class" takes the class's pair (classPair) while the
-- class is known, or its color at both ends when hidden; otherwise the resource token's approved pair (Style.MaterialPair), else the
-- color the resource resolves to (bytes S, Player.ResourceBytes) at both ends. "custom" is
-- Style.MaterialEnds' own.
function Player.PowerPair(source, token, S, classTok)
    return function()
        if source == "class" and type(classTok) == "string" then return classPair(classTok)() end
        if source == "class" and Style.Whole(classTok) then return { classTok, classTok } end
        local pair = Style.MaterialPair("resource", token)
        if pair then return pair end
        if type(S) ~= "table" then return nil end
        local c = { S[1] / 255, S[2] / 255, S[3] / 255 }
        return { c, c }
    end
end

-- The power strip's resolved values for Render.MaterialPaint from values v (Player.Values): the
-- resource token, its bytes S and the class token (Player.PowerPair). o: scale, w and h.
function Player.PowerValues(v, token, S, classTok, o)
    local pair = Player.PowerPair(v.power.source, token, S, classTok)
    local r = Style.MaterialValues(v.powerMat, pair, o)
    -- A resource outline follows the resource even on a custom fill.
    if v.powerMat.borderSource == "resource" then
        local resource = pair()
        r.border.color = resource and resource[2] or r.dark
    end
    return r
end

-- The strip's inset pieces for Render.MaterialInset from values v and the strip's resolved
-- values r (Player.PowerValues, with w, h and scale), in px; nil when nothing is on or the
-- strip has no area. The face spans inset.y to inset.y + inset.h as set, the strip showing the
-- part on it (D14), or the whole strip with the inset off; the glow blurs it and the lit edge is centered on its top, kept
-- whole inside the strip's rim (Construct.BorderRoom). The fill's opacity scales all three.
function Player.PowerInset(v, r)
    local p, H, k = v.powerPiece, r.h, r.scale or 1
    if not (p and H and r.w and H > 0 and r.w > 0) then return nil end
    local a = r.alpha or 1
    local y0, y1 = 0, H
    if p["inset.on"] == true then y0, y1 = p["inset.y"] * k, (p["inset.y"] + p["inset.h"]) * k end
    local function color(source, custom) return source == "custom" and custom or source == "start" and r.from or r.to end
    local o = {}
    if p["inset.on"] == true then o.face = { rows = Construct.Rows(H, y0, y1), from = r.from, to = r.to, alpha = a } end
    if p["innerGlow.on"] == true and p["innerGlow.alpha"] > 0 then
        local g = Construct.InsetGlow(H, y0, y1, Construct.BlurSigma(p["innerGlow.softness"]) * k)
        if g then
            o.glow = { rows = g.rows, reach = g.reach, alpha = p["innerGlow.alpha"] * a,
                color = color(p["innerGlow.source"], p["innerGlow.custom"]) }
        end
    end
    if p["litEdge.on"] == true and p["litEdge.alpha"] > 0 and p["litEdge.size"] > 0 and y0 < H then
        local rim = r.border and { size = (r.border.size or 0) * k, alpha = r.border.alpha }
        local size = p["litEdge.size"] * k
        o.lit = { rows = Construct.Rows(H, Construct.Settle(y0, size, Construct.BorderRoom(H, rim, size))), alpha = p["litEdge.alpha"] * a,
            color = color(p["litEdge.source"], p["litEdge.custom"]) }
    end
    if not (o.face or o.glow or o.lit) then return nil end
    return o
end

-- A flash of kind "hit" or "heal" from values v, for Render.MaterialFlash
-- (Style.MaterialFlashValues).
function Player.MaterialFlash(v, kind)
    return Style.MaterialFlashValues(v.mat, kind)
end

-- The room the texts above the housing take, in px over its top (0 when none sits above): the
-- top of the highest of the name, the amount, the percent and the class label each shown by
-- its settings, at the arrangement T (Player.TEXT or TEXT_V2) and k px per unit, and the
-- identity rail's top when g.railH (px) is set. While the rail is on, the name and the class
-- label take no room; g.noAmount: no amount; g.caption: a caption's baseline (px).
function Player.HeadRoom(st, T, g, k)
    local ascent = Style.UNIT.ascent
    local function base(ref) return math.floor(ref * k / REF + 0.5) end
    local function top(name, units, b)
        return b - math.floor(st[name .. ".y"] * k + 0.5) - ascent * units * k
    end
    local nameBase = T.name.fraction and g.H * T.name.fraction or base(T.name.base)
    local pbase = T.percent.fraction and g.H * T.percent.fraction
        or T.percent.middle and math.floor(g.H / 2 + T.percent.middle * k / REF + 0.5) or base(T.percent.base)
    local high = 0
    local function take(t) if t < high then high = t end end
    local rail = Player.RailDrawn(st)
    if st.showName ~= false and not rail then take(top("name", st["name.size"], nameBase)) end
    if not g.noAmount then take(top("amount", st["amount.size"], base(T.amount.base))) end
    if st.showPercent ~= false then
        take(top("percent", st.bigNumber ~= false and st["percent.size"] or st["amount.size"], pbase))
    end
    if st.showClassLabel == true and not rail then
        local b = nameBase - math.floor(st["name.y"] * k + 0.5) + base(Player.TEXT.classLabel.base)
        take(top("classLabel", st["classLabel.size"], b))
    end
    if g.railH then take(-g.railH) end
    if g.caption then take(top("caption", st["caption.size"], g.caption)) end
    return math.ceil(-high - 1e-9)
end

-- == Geometry and decoration ==

-- The body's geometry in physical px from the stored units at k px per unit: W, H (health),
-- y2 (the power bar's top), P (its height), total. Both ends of each span snap, so the gap
-- never opens or closes by rounding (unit contract 3). A hidden power bar, or one on its own
-- (free), takes no room in the assembly (total). frameH is the frame's own height: a bar on its
-- own keeps the attached height, as Daylight UI's frame keeps its height (UF.OuterHeight, v2.8.3),
-- so detaching never moves the body; the empty strip takes no clicks (I.Layout). bodyH is the
-- frame's height without the cast's lane under a row. mirror lays
-- the row out mirrored (Player.RowGeometry).
-- rows: the px retail's class resources take under the power strip, { under, deep } (Resources.lua), or nil.
function Player.Geometry(st, k, mirror, rows)
    local W = math.max(1, math.floor(st.w * k + 0.5))
    local H = math.max(1, math.floor(st.h * k + 0.5))
    local y2 = math.floor((st.h + st.gap) * k + 0.5)
    local y3 = math.floor((st.h + st.gap + st.powerHeight) * k + 0.5)
    local power = st.showPower ~= false
    local free = power and st.powerAt == "free"
    local attached = math.max(y3, y2 + 1)
    local g = { W = W, H = H, y2 = y2, P = math.max(1, y3 - y2), total = (power and not free) and attached or H,
        frameH = power and attached or H, k = k, power = power, free = free, mirror = mirror == true }
    g.bodyH = g.frameH
    if st.arrangement ~= "stack" then Player.RowGeometry(st, g, rows) end
    return g
end

-- The px a name tag h px tall takes over the body's top: its height and its lift.
function Player.TagRoom(h) return h + math.floor(Construct.TAG.lift * h + 0.5) end

-- Whether the row holds the cast bar: shown, attached, and not under a power bar on its own.
local function castHeld(st)
    return st["cast.on"] ~= false and st["cast.at"] ~= "free" and not Player.CastOnFreePower(st)
end

-- The row (Study 030) on geometry g, from the settings alone: the power strip right-aligned, x2
-- and PW; the cast at the left, its rect cast; the swing's rect swing, right-aligned under the
-- row's foot. The frame reaches the row's foot (frameH); clicks stay on the housing (total). A
-- power strip on its own keeps its room, so detaching moves nothing.
-- Each strip's height snaps on its own, apart from its top, so a gap moves it without resizing
-- it. Stored widths draw as set at any body width, so strips may overlap each other and run past
-- the body (D14). An untouched cast fills the room left of the split, at least 1 px. "under" insets
-- the strips by Player.UNDER and stands the swing under the power strip, over the cast.
-- Class resources (rows) push the swing down by rows.under, and a cast with no gap of its own past rows.deep. The
-- frame keeps its height, so the body stays where it is.
function Player.RowGeometry(st, g, rows)
    local k, W, H = g.k, g.W, g.H
    local function snap(u) return math.floor(u * k + 0.5) end
    local castAt = st["cast.at"]
    local onPower = castAt ~= "free" and st["cast.from"] == "power" and g.free
    local held = st["cast.on"] ~= false and castAt ~= "free" and not onPower
    local inRow = g.power and not g.free
    local split = snap(st.rowSplit)
    local foot = H
    local U = st.arrangement == "under" and Player.UNDER or nil
    local inset = U and snap(U.inset / REF) or 0
    g.row = true
    if g.power then
        g.P = math.max(1, snap(st.powerHeight))
        g.PW = math.max(1, snap(st.powerWidth))
        g.x2 = W - g.PW - inset
        foot = math.max(foot, g.y2 + g.P)
    end
    local strip = foot
    local under, deep = strip + (rows and rows.under or 0), strip + (rows and rows.deep or 0)
    if held then
        local top = snap(st.h + st["cast.gap"])
        local set = rawget(st, "cast.width")
        local cw = type(set) ~= "nil" and math.max(1, snap(st["cast.width"]))
            or math.max(1, U and W - snap(U.castLess / REF) or inRow and g.x2 - split or W)
        g.cast = { x = U and snap(U.castIn / REF) or 0, y = top, W = cw, H = math.max(1, snap(st["cast.height"])) }
        foot = math.max(foot, top + g.cast.H)
        if deep > strip and type(rawget(st, "cast.gap")) == "nil" then
            g.cast.y = math.max(top, deep + snap(Player.UNDER.swingGap / REF))
        end
    end
    if not onPower then
        local sw = math.max(1, snap(st["swing.width"]))
        g.swing = { x = W - sw - inset, y = U and under or math.max(foot, under), W = sw }
    end
    g.foot, g.total, g.frameH, g.bodyH = foot, H, foot, strip

    -- Mirrored (the Target, Study 029): the power strip at the left, the cast's outer end and
    -- the swing at the right. A body that leans "bottom" has its lower corner free at the left, so
    -- its strips stay there.

    if g.mirror and st.lean ~= "bottom" then
        if g.x2 then g.x2 = inset end
        if g.cast then g.cast.x = W - g.cast.W - g.cast.x end
        if g.swing then g.swing.x = inset end
    end
    return g
end

-- The room below the health in units: the frame's height less the health's (the grip, the first
-- spot).
function Player.Rest(s)
    local r = s.showPower ~= false and s.gap + s.powerHeight or 0
    if s.arrangement ~= "stack" and castHeld(s) then
        r = math.max(r, s["cast.gap"] + s["cast.height"])
    end
    return r
end

-- The power bar on its own (pre-flight (j)) at kh px per unit on its own mover: its width and
-- height in physical px.
function Player.FreeGeometry(st, kh)
    return { W = math.max(1, math.floor(st.powerWidth * kh + 0.5)), P = math.max(1, math.floor(st.powerHeight * kh + 0.5)),
        k = kh }
end

-- The detached bar's first spot, a CENTER offset in UIParent units: Daylight UI's saved spot for
-- its own detached player bar, else that bar's first spot (first adoption, ledger 1.9aq (a)).
function Player.PowerHome(s)
    local x, y = Daylight.Mover.Saved(Player.DAYLIGHT_POWER_MOVER)
    if x then return { x = x, y = y } end
    local screen = UIParent:GetHeight() or 768
    local H = Player.DAYLIGHT_POWER_HOME
    local tall = rawget(s, "powerHeight") or Player.DEFAULTS.powerHeight
    return { x = H.x, y = -screen / 2 + H.bottom + tall / 2 }
end

-- n px border rects on a W x H box at y0 for sides (Player.SIDES).
local function border(put, prefix, W, H, y0, n, sides, tint, alpha)
    local s = Player.SIDES[sides] or Player.SIDES.all
    if n <= 0 then return end
    local top, bottom = s.t and n or 0, s.b and n or 0
    if s.t then put(prefix .. "Top", 0, y0, W, n, tint, alpha) end
    if s.b then put(prefix .. "Bottom", 0, y0 + H - n, W, n, tint, alpha) end
    if s.l then put(prefix .. "Left", 0, y0 + top, n, H - top - bottom, tint, alpha) end
    if s.r then put(prefix .. "Right", W - n, y0 + top, n, H - top - bottom, tint, alpha) end
end

-- The decoration draw list (unit contract 4.1 layer 5, 4.4; timing-power 4.5): the health
-- border, the origin signature over it with its supporting stroke, and the power border on a
-- bar at least the power border's minimum tall. g is Player.Geometry's; colors c
-- (Style.PlayerColors) and pc (Style.PlayerPowerColors); v the values (Player.Values; the
-- defaults on the Porcelain body when nil). Under V2 only the power border is drawn here, and
-- none when the power strip draws the material, which has its own rim. Reads no game call, so a
-- Settings Preview can draw it.
function Player.DrawList(g, c, pc, host, v)
    host = host or "player"
    local porcelain = type(v) == "nil" or v.architecture ~= "v2"
    local powerRim = Player.PowerOnMaterial(v)
    v = v or Player.Values(Player.DEFAULTS)
    local list = Style.PanelContext({ unitBorder = c.border, unitSignature = c.signature or c.text,
        powerBorder = pc.border })
    local on = host
    local function put(key, x, y, w, h, tint, alpha, sub)
        if w <= 0 or h <= 0 then return end
        list[#list + 1] = { key = "player:" .. key, host = on, role = "body", layer = "ARTWORK", sub = sub or 0,
            x = x, y = y, w = w, h = h, alpha = alpha, tint = { a = tint } }
    end
    local W, H = g.W, g.H
    if v.underline then
        local u, k = v.underline, g.k / REF
        local size, rim = u.size * k, v.borderSize * k
        list.colors.unitUnderline = u.color
        local rows = Construct.RailUnderline(0, W, H, { size = size, border = rim,
            inset = math.max(rim / 2, v.mat.cut * k), clear = math.max(0, u.bottom * k - (size + rim) / 2) })
        for i, r in ipairs(rows) do
            put("underline" .. i, r.x, r.y, r.w, r.h, "unitUnderline", r.a * u.alpha, 7)
        end
    end
    if porcelain then border(put, "border", W, H, 0, v.borderSize or 1, v.borderSides, "unitBorder", c.borderAlpha) end

    -- The signature's leg caps at its reference px, converted at this scale: UnitSignature reads
    -- scale x screen / 768 as px per unit, so k and 768 give it the frame's own. The V2 material
    -- draws its own border and has no signature.

    if porcelain and v.signatureOn ~= false then
        local mirrored = v.signaturePlace == "right"
        local run, _, paint = Construct.UnitSignature(W, H, g.k, 768, mirrored, v.signatureWeight or Style.UNIT.signatureWeight,
            v.signatureReach, v.signatureLeg)
        for i, r in ipairs(paint) do put("signature" .. i, r.x, r.y, r.w, r.h, "unitSignature", c.signatureAlpha, 1) end
        if v.support and g.power ~= false and not g.free then
            local len = math.floor(run.w * Style.SUPPORT.length + 0.5)
            local r = Construct.Support({ l = 0, t = 0, r = W, b = H }, { t = g.y2 }, mirrored and "right" or "left", len,
                Style.SUPPORT.weight)
            if r then put("support", r.x, r.y, r.w, r.h, "unitSignature", c.supportAlpha or Style.SUPPORT.alpha, 1) end
        end
    end

    -- The power border, in the frame, or on the bar's own holder (host ":power") when it stands
    -- alone (g.free, its geometry g.pg). The detached bar draws no signature (Q-027).

    local P, y, PW, x0 = g.P, g.y2, g.PW or W, g.x2 or 0
    if g.free and g.pg then P, y, PW, x0, on = g.pg.P, 0, g.pg.W, 0, host .. ":power" end
    local function putPower(key, x, ...) put(key, x + x0, ...) end
    local pv = v.power or {}
    if g.power ~= false and not powerRim and P >= (pv.borderMin or Style.UNIT_POWER.borderMin) then
        border(putPower, "power", PW, P, y, pv.borderSize or 1, "all", "powerBorder", pc.borderAlpha)
    end

    -- A's bridge over the material strip's top, on the frame's view: over the health bar, under
    -- the strip's rim.

    local bp = v.powerPiece
    local pk = g.pg and g.pg.k or g.k
    if g.power ~= false and powerRim and bp and bp["bridge.on"] == true and pk then
        local k = pk / REF
        local cut = math.max(0, v.powerMat.cut or 0) * k
        list.colors.powerBridge, list.colors.powerBridgeLight = bp["bridge.color"], bp["bridge.light"]
        for _, it in ipairs(Construct.PowerBridge(PW, cut, { host = on, prefix = "player:", y = y,
            size = bp["bridge.size"] * k, alpha = bp["bridge.alpha"], lightSize = bp["bridge.lightSize"] * k,
            lightAlpha = bp["bridge.lightAlpha"], border = { size = (v.powerMat.borderSize or 0) * k, alpha = v.powerMat.borderAlpha } })) do
            it.x = it.x + x0
            if it.w > 0 and it.h > 0 then list[#list + 1] = it end
        end
    end
    return list
end

-- == Power signals (S3; ledger 1.9ax item 6, 1.9ay, 1.9az) ==

-- The nested split of a power bar P physical px tall (ledger 1.9ay item 3): primary, separator,
-- mana. 10/1/3 at 14, 8/1/3 at 12; 3/14 of the height, at least 2 px, the separator 1 px.
function Player.Nested(P)
    local sep = 1
    local mana = math.max(2, math.floor(3 * P / 14 + 0.5))
    return math.max(1, P - sep - mana), sep, mana
end

-- The next-swing attacks by class (game spell ids, every rank one name), checked with the
-- game's C_Spell.IsCurrentSpell as Daylight UI's ST.Queued does (Swing.lua v2.8.2, behavior).
Player.QUEUE_SPELLS = { WARRIOR = { 78, 845 }, DRUID = { 6807 } }

-- A spell's cost in power type kind, or nil (Daylight UI's UF.SpellCost as behavior): its entry
-- of that type, unless it needs an aura the player does not have. The cost may be secret, so
-- callers test it only through type() and hand it whole to the bar.
function Player.SpellCost(spellID, kind)
    local api = C_Spell and C_Spell.GetSpellPowerCost
    if type(api) ~= "function" or type(spellID) == "nil" or secret(spellID) or secret(kind) then return nil end
    local costs = api(spellID)
    if secret(costs) or type(costs) ~= "table" then return nil end
    for _, c in ipairs(costs) do
        if type(c) == "table" and not secret(c) and not secret(c.type) and c.type == kind then
            local aura, has = c.requiredAuraID, c.hasRequiredAura
            local needs = not secret(aura) and type(aura) == "number" and aura ~= 0
            if not (needs and not secret(has) and has ~= true) then return c.cost end
        end
    end
    return nil
end

-- Regeneration (ledger 1.9az item 1): the mark crosses the mana bar over the five seconds after
-- a mana-costing cast, then once per measured tick ("Keep ticking"), as Daylight UI's light does
-- (PowerBar.lua v2.8.2, behavior). Nothing for classes without mana.
Player.NO_MANA = { WARRIOR = true, ROGUE = true }
Player.TICK = { lo = 1, hi = 4, grace = 0.3 }

-- == Health predictions (S1; ledger 1.9av, 1.9aw) ==

-- Daylight UI's colors.* rows the signals read (public GetSetting).
Player.COLOR_FIELDS = { "healColor", "ownHealColor", "absorbColor", "overshieldPaint", "overshieldColor",
    "healAbsorbColor", "overshield", "overheal", "overshieldReverse", "ownHealPaint", "healAbsorbs", "healStyle",
    "absorbStyle", "overshieldStyle", "ghost", "ghostDrain", "ghostDelay" }

function Player.DaylightColors()
    local c = {}
    for _, k in ipairs(Player.COLOR_FIELDS) do c[k] = Daylight.Setting("UnitFrames", "colors." .. k) end
    return c
end

function Player.GhostOn(power)
    local w = Daylight.Setting("UnitFrames", "colors.ghost")
    return w == "both" or w == (power and "power" or "health")
end

-- The shield's file and whether it tiles (Daylight UI v2.8.2 UnitFrames.lua UF.ShieldTexture,
-- reused under ledger 1.9bk): plain is flat, a SharedMedia bar texture by its name (through
-- Media.lua's LibSharedMedia), anything else the game's stripes.
local function shieldFile(style)
    if style == "plain" then return nil, false end
    local shared = ns.Media.SharedBar(style)
    if shared then return shared, false end
    return ns.Media.SHIELD, true
end

-- Combat state, shared by every instance (PLAYER_REGEN events).
local fighting = false

-- Every running instance and every one with work held for a fight's end, for the combat
-- events. A stopped instance is in none.
local live = {}

-- Tiles of a description with rangeShared read their range on one ticker between them, so a
-- forty-member raid runs no per-frame work. Each entry: { tiles = { [I] = true }, ticker }.
local rangeShared = {}

-- The instances the combat events reach now, apart from changes their callbacks make.
local function liveNow()
    local list = {}
    for inst in pairs(live) do list[#list + 1] = inst end
    return list
end

Daylight.OnNamesChanged(function()
    for _, inst in ipairs(liveNow()) do Daylight.Run(inst.Renamed) end
    local W = ns.Workspace
    if W and W.IsOpen() then W.Refresh() end
end)

-- Setting changes so far, every instance's (I.Version), and those the predictions' look reads.
local settingsVersion, predictVersion = 0, 0

-- Daylight UI's own unit colors changed: each Settings Preview styles its predictions again at its next layout.
function Player.PredictionChanged() predictVersion = predictVersion + 1 end

local function predicts(key)
    return key == "predictHeals" or key == "predictAbsorbs" or (type(key) == "string" and key:sub(1, 8) == "predict.")
end

local function plainFlag(name, ...)
    local fnn = rawget(_G, name)
    if type(fnn) ~= "function" then return false end
    local v = fnn(...)
    return not secret(v) and v == true
end

-- A reference px value at this scale, snapped (unit contract 3): round(ref x k / 1.2).
local function authored(ref, k) return math.floor(ref * k / REF + 0.5) end

-- How far the frame's top left sits off the physical pixel grid, so every piece lands on whole
-- pixels when a frame centered at an odd size sits half a pixel off.
local function gridOrigin(frame)
    local l, _, t = Geometry.ScreenRect(frame)
    if not (l and t) then return { x = 0, y = 0 } end
    return { x = l - math.floor(l + 0.5), y = math.floor(t + 0.5) - t }
end

-- The level's self color (Daylight UI v2.8.2 UnitFrames.lua UF.PaintLevel, reused under ledger
-- 1.9bk): Daylight UI's INK.VALUE through public API.Colors.
local function levelInk() return Style.InkOf("VALUE") or Style.LEVEL.value end

-- ==========================================================================================
-- == Instances ==
-- ==========================================================================================

-- A resource's source bytes for the power formula and whether one was found: Daylight UI's
-- resolved color for the token, else the game's PowerBarColor (Style.ResourceColor).
function Player.ResourceBytes(token, kind)
    local c = Daylight.PowerColor(token)
    local b = c and Style.FloatBytes(c)
    if b then return b, true end
    return Style.ResourceColor(token, kind)
end

-- The player's threat on a unit the frame shows (D.threat "mob", the target and the focus), as Daylight UI's
-- UF.UpdateThreat reads it (UnitFrames.lua 4736-4766): "aggro" at status 2 or 3; "warn" at
-- status 1 or a plain scaled percent from warnPct, only while the threat is shared. With
-- secret answers, Daylight UI's plain level, else the secret tanking flag for the stroke's
-- opacity. Returns the level, that flag, and the percent of the pull (maybe secret) while the threat is shared.
-- fx: a fixture, which says itself whether it is (threatShared). Nothing secret is compared.
local function mobThreat(game, U, st, fx)
    if not U or st.showThreat == false then return nil end
    local shared
    if fx then shared = fx.threatShared == true else shared = Daylight.Threat.Shared() end
    local tanking, status, scaled = game("UnitDetailedThreatSituation", "player", U)
    if not shared then scaled = nil end
    if secret(status) or secret(tanking) then
        local level = Daylight.Threat.Level(U)
        if level == "aggro" or (level == "warn" and shared) then return level, nil, scaled end
        if secret(tanking) and type(level) == "nil" then return nil, tanking, scaled end
        return nil, nil, scaled
    end
    if not plain(status) then return nil, nil, scaled end
    if status >= 2 then return "aggro", nil, scaled end
    if shared and (status == 1 or (plain(scaled) and scaled >= Style.SECONDARY.aggro.warnPct)) then return "warn", nil, scaled end
    return nil, nil, scaled
end

-- The status icons of a unit frame (s, f.status; st its settings; k its px per UI unit) on a
-- portrait that shows (spot, Portrait.lua P.Spot). With a portrait showing, the icons ride on it
-- as Daylight UI's ride on its ring (DaylightUI_UnitFrames/UnitFrames.lua UF.LayoutStatus): the
-- crown on top, the Zzz on the outer shoulder, the PvP flag on the outer hip with its countdown
-- under it, and the combat mark in the Zzz's place at its size, the Zzz hidden while it shows.
-- Each icon's side is its share of the portrait's half side (Style.STATUS.portrait.size, from
-- Daylight UI's UF.STATUS), in whole px, so the icons scale with the portrait. Icon size
-- multiplies each share by its ratio to Style.STATUS.portrait.iconSize, as Daylight UI's per-icon
-- sizes multiply its ring sizes (UF.LayoutStatus: R * UF.STATUS[key].size * f.iconScale[key],
-- leaderSize, restSize and pvpSize at 1 by default); here it reaches the combat mark too, as
-- it does at home. The groups' X and Y move them as at home (D the frame's description).
-- Returns false when the client refused an icon's file.
local function statusOnPortrait(spot, s, st, k, D)
    local function num(_, key) return numberOf(D, st, key) end
    local scale = num(st, "iconSize") / Style.STATUS.portrait.iconSize
    local box, R = spot.box, spot.size / 2
    local out = spot.side == "right" and 1 or -1
    local SP = Style.STATUS.portrait
    local lx, ly = math.floor(num(st, "leftX") * k + 0.5), math.floor(num(st, "leftY") * k + 0.5)
    local rx, ry = math.floor(num(st, "rightX") * k + 0.5), math.floor(num(st, "rightY") * k + 0.5)
    local whole = true

    local function sideOf(key) return math.max(1, math.floor(R * SP.size[key] * scale + 0.5)) end

    -- The box's x and y from its top left for an icon z px square centered cx right and cy
    -- up of the portrait's middle, in whole px.

    local function corner(cx, cy, z)
        return math.floor(R + cx - z / 2 + 0.5), math.floor(R - cy - z / 2 + 0.5)
    end
    local function place(t, key, cx, cy)
        local z = sideOf(key)
        if Render.SetStatusIcon(t, key, z) == false then
            whole = false
            return
        end
        local x, y = corner(cx, cy, z)
        t:ClearAllPoints()
        Geometry.At(t, box, x, y, z, z)
        ns.Moves.Icon(t, key, true, s.turns[key])
    end
    local shoulderX, shoulderY = out * R * SP.shoulder + lx, R * SP.shoulder + ly
    local fight = s.shown.combat
    if s.shown.leader then place(s.icons.leader, "leader", lx, R * SP.crown + ly) else ns.Moves.Icon(s.icons.leader, "leader", false, s.turns.leader) end
    if s.shown.rest and not fight then
        place(s.icons.rest, "rest", shoulderX, shoulderY)
    else
        ns.Moves.Icon(s.icons.rest, "rest", false, s.turns.rest)
    end
    local skull = s.icons.pvp
    if s.shown.pvp then
        place(skull, "pvp", out * R * SP.hip + rx, -R * SP.hip + ry)
        local fs = s.countdown
        fs:ClearAllPoints()
        fs:SetJustifyH("CENTER")
        fs:SetPoint("TOP", skull, "BOTTOM", 0, 0)
    else
        ns.Moves.Icon(skull, "pvp", false, s.turns.pvp)
        ns.Passage.Frame(s.countdown, false)
    end
    local text = combatText(st)
    local sword = s.icons.combat
    if text or not fight then ns.Moves.Icon(sword, "combat", false, s.turns.combat) end
    ns.Passage.Frame(s.combatBar, fight and text and true or false)
    ns.Passage.Frame(s.combatText, fight and text and true or false)
    if fight and not text then
        place(sword, "combat", shoulderX, shoulderY)
    elseif fight then

        -- The bar, as tall as the combat mark, and the COMBAT text run outward from the Zzz's
        -- place.

        local S = Style.STATUS
        local z = sideOf("combat")
        local bw, gap = authored(S.combatBar, k), Geometry.Px(box, authored(S.combatGap, k))
        local x, y = corner(shoulderX, shoulderY, z)
        if out < 0 then x = x + z - bw end
        s.combatBar:ClearAllPoints()
        Geometry.At(s.combatBar, box, x, y, bw, z)
        local fs = s.combatText
        fs:ClearAllPoints()
        if out > 0 then
            fs:SetPoint("LEFT", s.combatBar, "RIGHT", gap, 0)
        else
            fs:SetPoint("RIGHT", s.combatBar, "LEFT", -gap, 0)
        end
    end
    return whole
end

-- A unit frame instance. o: unit (the unit it draws, "player" when nil), description (the
-- unit's description; Player.UNITS[unit] when nil), key (the store id and mover key), store (a
-- function returning the raw store; nil reads Layout.Store(key) with first adoption), standIn
-- (takes the description's Daylight UI piece, production only), mover (a PenUltimate UI mover),
-- secure (a secure unit button; otherwise a plain frame), events (unit events), fixture (game
-- reads replaced by these values, the Settings Preview), sample (the cast bar draws the sample
-- cast, the Settings Preview), auras (the aura rows: true for the unit's own, or a set of its own
-- that answers PlayerAuras.For's calls, the Settings Preview's samples), sealed (with a fixture: a read the
-- fixture lacks answers nil, never the game's, and no range is read; a Settings Preview), shows (a Settings
-- Preview: the store id of the frame it stands for, whose opacity it draws at), beside (a list of the frames its parts keep beside the
-- frame), movers (the movers the frame and its parts stand on, its own first, the Settings Preview),
-- stand(mover, frame, home) (puts a part on a mover of its own where that mover is, not by the frame: a /dui test
-- sample), partScale(mover) (the scale such a part takes next to the frame) and scales() (every one of
-- those movers' scales as a string; both the Settings Preview). Returns the instance's functions.
local NO_KIDS = {}

-- instance -> its guests (I.SetGuest), the one nearest the frame first: the combo points, then the druid bars.
local guests = setmetatable({}, { __mode = "k" })
local GUESTS = { combo = 1, resources = 1, druid = 2, threat = 3, pets = 4 }

function Player.New(o)
    o = o or {}
    local U = o.unit or Player.UNIT
    local D = o.description or Player.UNITS[U] or Player.SELF
    if D.member then U = o.unit end  -- A spare group button has no unit yet.
    local I = { key = o.key or D.key or Player.KEY, opts = o, unit = U, description = D }

    -- A Settings Preview is drawn by its page alone, which lays it out at its live frame's scale
    -- (WorkspacePreview.NewStage): no event, setting, fight or other watch reaches it.
    I.alone = o.sealed or type(o.shows) == "string"

    -- The description's property tables, built again after a key was added.
    local function tables() return Player.Tables(D) end
    local draws = D.draws or {}
    local powerMover = D.powerMover or (I.key .. ".power")
    local TV = D.textV2 or Player.TEXT_V2

    -- The frame's name in its reasons: the description's for a stand-in, else the player frame's.
    local noun = o.standIn and D.noun or "player frame"

    -- The piece scale first use found on Daylight UI's frame, until PenUltimate UI's mover takes it.
    local spotScale

    -- { frame, health, power, view, text, grip, events, origin, px, list, colors, powerColors,
    --   resource, clickCast, watch, handles, predict, cost, regen, status, level, extra }
    local f

    -- Work the fight holds back (secure instances only).
    local pending = { apply = false, layout = false }

    -- The fade's waits: when health last changed, and whether mana is short (I.FadeWake).
    local fadeState = {}

    -- == Reads ==

    local fx = o.fixture
    local function game(name, ...)
        if fx then
            local v = fx[name]
            if type(v) ~= "nil" then
                if type(v) == "function" then return v(...) end
                return v
            end
            -- A party sample has no connection to the live member under it, and a sealed
            -- preview none to the live unit.
            if D.member or o.sealed then return nil end
        end
        local fnn = rawget(_G, name)
        if type(fnn) ~= "function" then return nil end
        return fnn(...)
    end

    -- The unit's name as Daylight UI writes it on this frame. A fixture's plain name takes the same Name style.
    function I.UnitName()
        local sample = fx and fx.UnitName
        if type(sample) == "string" then return Daylight.StyleName(sample, fx.UnitLastName, D.name) end
        if type(sample) ~= "nil" or (fx and (D.member or o.sealed)) then return game("UnitName", U) end
        local name = Daylight.UnitName(U, D.name)
        if type(name) == "nil" then return game("UnitName", U) end
        return name
    end

    local function flag(name)
        local v = game(name, U)
        return not secret(v) and v == true
    end

    -- Unit amounts: a secret one whole, a missing one the fallback. Only the type is tested, so
    -- a secret is never truth-tested; setters take either.

    local function UnitHealth(u)
        local v = game("UnitHealth", u)
        if type(v) == "nil" then return 0 end
        return v
    end

    local function UnitHealthMax(u)
        local v = game("UnitHealthMax", u)
        if type(v) == "nil" then return 1 end
        return v
    end

    local function UnitPower(u, kind)
        local v = game("UnitPower", u, kind)
        if type(v) == "nil" then return 0 end
        return v
    end

    local function UnitPowerMax(u, kind)
        local v = game("UnitPowerMax", u, kind)
        if type(v) == "nil" then return 1 end
        return v
    end

    -- The unit's health and its most, each maybe secret: for a bar's setters.
    function I.Amounts() return UnitHealth(U), UnitHealthMax(U) end

    -- Whether the unit is a player: always for a description that says so, else the game's plain
    -- answer. A secret answer counts as a player only for a group member (Player.GroupToken).
    local function isPlayer()
        if D.player then return true end
        if D.member and not U then return false end
        local v = game("UnitIsPlayer", U)
        if secret(v) then return type(Player.GroupToken(game, U)) == "string" end
        return v == true
    end
    I.IsPlayer = isPlayer

    -- Whether the unit is there to draw: the player and a fixture's unit always are, another unit
    -- while the game plainly says it exists.
    function I.Present()
        if D.member then return type(U) == "string" end
        if D.player or fx then return true end
        return flag("UnitExists")
    end

    -- The unit's state: "offline", "ghost", "dead" or nil, and lifeless (the bar shows empty).
    -- Another unit's follows Daylight UI's UF.UnitState (UnitFrames.lua:5323-5337): the state
    -- word and whether the bar empties are separate, so a hunter feigning death reads "dead"
    -- with a full bar. The player's own frame keeps its rule: offline and ghost belong to
    -- players, and feigning reads as alive.
    function I.State()
        if D.member and not U then return nil, false end
        local player = isPlayer()
        if not D.player then
            local ghost, dead = flag("UnitIsGhost"), flag("UnitIsDead")
            local lifeless = ghost or (dead and not flag("UnitIsFeignDeath"))
            if player then
                local on = game("UnitIsConnected", U)
                if not secret(on) and on == false then return "offline", lifeless end
            end
            if ghost then return "ghost", lifeless end
            if dead then return "dead", lifeless end
            return nil, false
        end
        local ghost = player and flag("UnitIsGhost")
        local dead = not ghost and flag("UnitIsDeadOrGhost") and not flag("UnitIsFeignDeath")
        local lifeless = ghost or dead
        if player then
            local on = game("UnitIsConnected", U)
            if not secret(on) and on == false then return "offline", lifeless end
        end
        if ghost then return "ghost", true end
        if dead then return "dead", true end
        return nil, false
    end

    -- The unit's class name and token, for a player only. A class the client hides is read from
    -- the member's group token when there is one (Daylight UI's classOf, UnitFrames.lua:3794-3807);
    -- else it stays secret (I.HiddenClass).
    local function unitClass()
        if not U then return nil, nil end
        if not isPlayer() then return nil, nil end
        local name, token = game("UnitClass", U)
        if secret(token) then
            local g = Player.GroupToken(game, U)
            if g then name, token = game("UnitClass", g) end
        end
        return name, token
    end

    local function classToken()
        local _, token = unitClass()
        if secret(token) then return nil end
        return token
    end
    I.ClassToken = classToken

    -- Whether the client hides a player's class.
    function I.ClassHidden()
        local _, token = unitClass()
        return secret(token)
    end

    -- A hidden class's color (Daylight.HiddenClass), or nil for a class the client gives. Made anew
    -- at each read, since nothing may tell one hidden class from another.
    function I.HiddenClass()
        if not I.ClassHidden() then return nil end
        return Daylight.HiddenClass(U)
    end

    -- Whether a hidden class gives no color either, so the fill draws Dark (paintMaterial).
    function I.ClassLost() return I.ClassHidden() and not I.HiddenClass() end

    -- What a class-colored piece draws from: the class token, a hidden class's color, or nil.
    function I.ClassPaint() return classToken() or I.HiddenClass() end

    -- The color of class token (classToken's answer), a hidden one's included, else the neutral text color.
    function I.ClassColor(token) return not token and I.HiddenClass() or Style.ClassColor(token) end

    -- The body's pair resolver: a player's class pair, or a hidden class's color at both ends; another unit's tapped color (Daylight
    -- UI's colors.tapped) when the player cannot tap it, else its reaction's pair (Daylight UI's
    -- UF.UnitColor as behavior). A secret reaction or tap reads as none.
    local function bodyPair(token)
        if isPlayer() then
            local hid = not token and I.HiddenClass()
            if hid then return function() return { hid, hid } end end
            return classPair(token)
        end
        if flag("UnitIsTapDenied") then
            local c = Daylight.Setting("UnitFrames", "colors.tapped")
            return Style.UnitPair(nil, type(c) == "table" and c or Style.NPC_NEUTRAL)
        end
        return Style.UnitPair(Style.ReactionKey(game("UnitReaction", U, "player")))
    end
    I.BodyPair = bodyPair

    -- Which pair the body draws now, as plain text: the class token, tapped, or the reaction's
    -- key; nil for a player whose class is missing or secret, which is never cached. A polled
    -- unit (D.poll) repaints only when it changes.
    function I.PairKey()
        if isPlayer() then
            local token = classToken()
            if type(token) ~= "string" then return nil end
            return "class:" .. token
        end
        if flag("UnitIsTapDenied") then return "tapped" end
        return "reaction:" .. tostring(Style.ReactionKey(game("UnitReaction", U, "player")))
    end

    -- Whether the drawn body is mirrored: the description's, on the V2 body only.
    local function mirrored() return D.mirror == true and type(f) ~= "nil" and f.arch == "v2" end
    I.Mirrored = mirrored
    I.Game = game

    -- Whether the fill grows from the right: the description's own origin (D.fill, Daylight UI's
    -- direction for a secondary unit), else the mirrored body's.
    function I.FillRight()
        if D.fill then return D.fill() == "right" end
        return mirrored()
    end

    -- A flat signal bar that fills from its right end (on true) or its left.
    local function fillFromRight(bar, on) bar:SetReverseFill(on == true) end

    -- The resource the power bar shows: bytes of Daylight UI's color for it (timing-power 4.3, 4.6),
    -- else the game's PowerBarColor; whether one was found; the power type and token.
    function I.Resource()
        local kind, token = game("UnitPowerType", U)
        if secret(kind) then kind = nil end
        if secret(token) then token = nil end
        local S, found = Player.ResourceBytes(token, kind)
        return S, found, kind, token
    end

    -- == Store ==

    local function raw()
        if o.store then return o.store() end
        local s, new = Layout.Store(I.key)
        if s and new and o.inherit then
            local into = Player.AdoptInto(s)
            Player.Inherit(s, into)
            keep(s, into)
        end
        if s and new and o.spot then spotScale = Player.InheritSpot(s, D) end
        return s
    end

    -- A table is filled once, since filling again changes nothing (each followed key reads
    -- through its metatable, each filled key keeps its value). Instances of one description
    -- that share a store (a group's snapshot) share its fill. It is filled again after a key is
    -- added (Player.keysAdded) and when it lost its schema mark (wiped in place, or a schema
    -- step added at run time), so every key reads as on a fresh fill.
    local filledStore, filledKeys

    local function filled(s)
        if filledStore ~= s then
            if FILLED[s] ~= D or FILLED_AT[s] ~= Player.keysAdded then return false end
            filledStore, filledKeys = s, FILLED_AT[s]
        end
        if filledKeys ~= Player.keysAdded or not getmetatable(s) then return false end
        local v = rawget(s, "schema")
        return type(v) == "number" and v >= Layout.SCHEMA
    end

    local function fill(s)
        FILLED[s], FILLED_AT[s] = D, Player.keysAdded
        filledStore, filledKeys = s, Player.keysAdded
        local t = tables()
        return Layout.Fill(s, t.defaults, t.follow)
    end

    local function store()
        local s = raw()
        if not s then return tables().defaults end
        if o.inherit then
            Player.SizeRule(s)
            local into = Player.AdoptInto(s)
            Player.AdoptSignals(s, into)
            Player.AdoptLook(s, into)
            if ns.PlayerTiming then ns.PlayerTiming.Adopt(s, into) end
            keep(s, into)
            if type(rawget(s, "powerHome")) == "nil" then s.powerHome = Player.PowerHome(s) end
        end
        if filled(s) then return s end
        return fill(s)
    end
    I.Store = store

    -- Whether the power value takes a gradient here: the description has its two ends
    -- (Secondary.PROPS).
    I.powerFades = type(tables().settings["powerText.from"]) ~= "nil"

    -- A bar text's V2 colors for the settings' pickers (D9): its Solid default, the gradient's
    -- ends, each the player's own when set, and its Class (dark) ink, from the settings st.
    function I.TextColors(name, st)
        local token = classToken()
        local v = { saturation = st["health.saturation"], brightness = st["health.brightness"],
            mat = { source = st["health.source"], custom = st["health.custom"], custom2 = st["health.custom2"],
                mode = st["health.mode"] } }
        local carry = D.railCarry and name == RAIL .. "name" and D.railCarry or nil
        local from, to = Player.TextPair(st, name, v, token, bodyPair(token), carry)
        local dark = Player.DarkInk(st, name, v, token, bodyPair(token), not token and I.ClassLost())
        return Player.SolidInk(name, token), from, to, dark
    end

    -- The power fill's two ends for the settings' pickers, from the settings st. A solid fill draws one color.
    function I.PowerEnds(st)
        local S, _, _, token = I.Resource()
        local mat = Style.MaterialRead(st, "power.", "power.", Style.PowerOver(st["power.look"]))
        local from, to = Style.MaterialEnds(mat, Player.PowerPair(st["power.source"], token, S, I.ClassPaint()))
        return from, mat.mode == "solid" and from or to
    end

    -- The frame's settings for a page or probe, and whether they are the live store. Creates
    -- and fills nothing: with none saved it returns a table of the defaults and false, the same
    -- one each time, so a held slider's preview drawn into it is the one the Settings Preview
    -- reads. A saved store this session has not filled yet reads through a detached copy
    -- (Player.Detached). The saved table itself, or nil: never made or filled.
    local blank

    function I.Saved() return o.store and o.store() or (not o.store and Layout.Peek(I.key)) or nil end

    function I.Settings()
        local s = I.Saved()
        if s and filled(s) then return s, true end
        if s and type(FILLED[s]) == "nil" and type(getmetatable(s)) == "nil" then return Player.Detached(s, tables()), true end
        if s then return fill(s), true end
        local t = tables()
        if not (blank and blank.at == Player.keysAdded and blank.defaults == t.defaults) then
            blank = { copy = Layout.Fill({}, t.defaults, t.follow), at = Player.keysAdded, defaults = t.defaults }
        end
        return blank.copy, false
    end

    -- The instance's cast bar and swing timer (PlayerTiming.lua, PlayerSwing.lua), made on first
    -- use. timing(name, ...) runs that function on each.

    -- A count of the changes the cast bar and swing timer draw from (their keys, the preset and the
    -- cast bars' global values), across every instance, since the Settings Preview shares the production store. With the
    -- frame's geometry it tells the timing parts when to lay out again (PlayerTiming.Signature).
    function I.Version() return settingsVersion + Links.CastEdits() end
    local function changed(key)
        if ns.WorkspacePreview then ns.WorkspacePreview.Edited(key) end
        if type(key) == "nil" or Player.TIMING[key] or key == "preset" then settingsVersion = settingsVersion + 1 end
        if type(key) == "nil" or predicts(key) then predictVersion = predictVersion + 1 end
    end

    local parts

    -- The instance's aura rows (PlayerAuras.For), or nil without them.
    local function auras()
        if type(o.auras) == "table" then return o.auras end
        if not (o.auras and ns.PlayerAuras) then return nil end
        return ns.PlayerAuras.For(I.key, U, D.auraRules, D.groupAuras)
    end

    -- Places the aura rows again when the room above the frame, the frame's size or scale or the room
    -- the attached cast bar and swing timer take below it changed. Rows above sit above the
    -- texts over the housing; rows below sit under the lowest attached piece. Placing waits for a
    -- fight's end (PlayerAuras.Apply).
    -- A guest is a part from outside the instance that sits by the frame (the combo row, Combo.lua;
    -- the druid bars, Druid.lua). guest.room(head, foot) gives the room it takes above and below
    -- head and foot, the room of the frame and the guests nearer to it, in the frame's units;
    -- guest.moved(head, foot) hears that room each time it is worked out or a rail moves;
    -- guest.kids() lists frames that fade, dim and wake with the frame (I.SetGuest).

    -- The room the frame's own content takes above its top (the texts and the rail) and below
    -- its bottom (the attached cast bar and swing timer, their texts included), in the frame's
    -- units.
    function I.Room()
        if not (f and f.px) then return 0, 0 end
        local frame, g = f.frame, f.px
        local foot = 0
        for _, p in ipairs(parts or {}) do
            local r = p.Reach and p.Reach()
            if r then foot = math.max(foot, r - g.frameH) end
        end
        return Geometry.Px(frame, g.head or 0), Geometry.Px(frame, foot)
    end

    -- The top of the rail over the frame's top where its offsets put it, in the frame's
    -- units, 0 with none above.
    function I.RailTop()
        if not (f and f.px) then return 0 end
        local top = math.max(0, f.railBox and -f.railBox.t or 0)
        return Geometry.Px(f.frame, math.ceil(top - 1e-9))
    end

    -- Tells each guest of the room up to it, and answers the room with all of them in it. With upTo,
    -- the room before the guest in that slot, and none is told.
    function I.GuestRoom(head, foot, upTo)
        for _, g in ipairs(guests[I] or NO_KIDS) do
            if g.slot == upTo then break end
            if not upTo then g.moved(head, foot) end
            local up, down = g.room(head, foot)
            head, foot = head + up, foot + down
        end
        return head, foot
    end

    -- The room above and below the frame up to the guest in slot, in the frame's units.
    function I.RoomBefore(slot)
        local head, foot = I.Room()
        return I.GuestRoom(head, foot, slot)
    end

    -- The instance's aura rows (PlayerAuras newSet), nil for a frame with none.
    function I.AuraSet()
        local PA = auras()
        return PA and PA.Set()
    end

    -- The eye art reaches px over the frame's top now (Eyes.lua): the aura rows above stand on it. A guest that rides on
    -- the art too stands between them.
    -- turned: it is another picture than before.
    local lifted
    function I.Lift(px, turned)
        local PA = auras()
        if not (f and f.px) then return end
        lifted = px
        local h, over = Geometry.Px(f.frame, math.floor(px + 0.5)), 0
        for _, g in ipairs(guests[I] or NO_KIDS) do
            if g.lift then over = over + g.lift(h) end
        end
        if PA and PA.Lift then PA.Lift(h + over, turned) end
    end

    -- A guest's room over the art changed: the aura rows move with it.
    function I.LiftAgain()
        if lifted then I.Lift(lifted) end
    end

    -- A fight starts, and the art opens to px over the frame's top: the aura rows go there, over the guests' full room.
    function I.Brace(px)
        local PA = auras()
        if not (PA and PA.Brace and f and f.px) then return end
        local over = 0
        for _, g in ipairs(guests[I] or NO_KIDS) do
            if g.full then over = over + g.full() end
        end
        PA.Brace(Geometry.Px(f.frame, math.floor(px + 0.5)) + over)
    end

    function I.AuraRoom()
        local PA = auras()
        if PA and PA.Member and f then
            PA.Member(f, store(), U, fx)
            -- A layout can replace a row or edit its opacity without a range change.
            return PA.Fade(I.RangePaint, fadeState.m and fadeState.m[f.frame] or 1)
        end
        if not (f and f.px and (PA or guests[I])) then return end
        local frame, g = f.frame, f.px
        local up, down = I.Room()
        local head, foot = up, down
        if guests[I] then
            head, foot = I.GuestRoom(up, down)

            -- A guest told of the room can lay the frame out again, which changes it.

            local up2, down2 = I.Room()
            if up2 ~= up or down2 ~= down then head, foot = I.GuestRoom(up2, down2) end
        end
        if not PA then return end
        local above = PA.Head(head)
        local below = PA.Below(foot, Geometry.Px(frame, g.W), Geometry.Px(frame, g.frameH), Geometry.Px(frame, 1))
        if (above or below) and f.running then PA.Apply(frame, store()) end
    end

    -- The cast bar and the swing timer where the description draws them, then the description's
    -- own parts (D.parts: modules whose New(I, o) answers the same calls).
    local function timing(name, ...)
        if not parts then
            local made = {}
            for _, M in ipairs({ draws.cast and ns.PlayerTiming or false, draws.swing and ns.PlayerSwing or false,
                (D.watch and o.secure or D.passes and not o.fixture) and ns.Passage or false }) do
                if M then made[#made + 1] = M.New(I, o) end
            end
            for _, M in ipairs(D.parts or {}) do made[#made + 1] = M.New(I, o) end
            parts = made
        end
        for _, p in ipairs(parts) do
            if p[name] then p[name](...) end
        end
    end
    function I.Parts()
        timing("Parts")
        return parts
    end

    -- Shows the parts beside the frame again as their last layout left them, after the frame's
    -- parent hid its children (the Settings window's world, Workspace.Layout).
    function I.Shown()
        if f then timing("Shown") end
    end

    -- == Drawing ==

    -- Physical px per UIParent unit at the frame's local scale.
    local function pxPerUnit()
        return Layout.PxPerUnit() * Layout.Scale(f.frame)
    end

    -- A value as short text (Daylight UI's "value" health text) in General's numbers style.
    local short = Player.Number

    local function whole(v)
        if type(rawget(_G, "BreakUpLargeNumbers")) == "function" then return BreakUpLargeNumbers(v) end
        return short(v)
    end

    local function scaled(fnn, ...)
        local curves = rawget(_G, "CurveConstants")
        local curve = type(curves) == "table" and curves.ScaleTo100
        if type(curve) == "nil" then return nil end
        local args = { ... }
        args[#args + 1] = curve
        return game(fnn, unpack(args))
    end

    local function healthPercent() return scaled("UnitHealthPercent", U, true) end
    local function powerPercent(kind) return scaled("UnitPowerPercent", U, kind, false) end

    -- A health format's text and values (Daylight UI's Health.Format, DaylightUI/Health.lua v2.8.2,
    -- reused under ledger 1.9bk): every value whole to SetFormattedText.
    function I.HealthFormat(format, sign)
        local h = UnitHealth(U)
        if format == "value" then return "%s", short(h) end
        if format == "full" then return "%s", whole(h) end
        if format == "valuemax" then return "%s / %s", short(h), short(UnitHealthMax(U)) end
        if format == "fullmax" then return "%s / %s", whole(h), whole(UnitHealthMax(U)) end
        local pct = healthPercent()
        if type(pct) == "nil" then return "%s", short(h) end
        if format == "both" then return "%s | %.0f%%", short(h), pct end
        if format == "fullboth" then return "%s | %.0f%%", whole(h), pct end
        if format == "percentboth" then return "%.0f%% | %s", pct, short(h) end
        if format == "missing" then
            local m = game("UnitHealthMissing", U, true)
            return "-%s", short(type(m) == "nil" and 0 or m)
        end
        return sign and "%.0f%%" or "%.0f", pct
    end

    -- A power format's text and values (Daylight UI's Health.PowerFormat, DaylightUI/Health.lua
    -- v2.8.2, reused under ledger 1.9bk).
    function I.PowerFormat(format, kind, sign)
        local v = UnitPower(U, kind)
        local pct = powerPercent(kind)
        if format == "percent" and type(pct) ~= "nil" then return sign and "%.0f%%" or "%.0f", pct end
        if format == "full" then return "%s", whole(v) end
        if format == "valuemax" then return "%s / %s", short(v), short(UnitPowerMax(U, kind)) end
        if format == "both" and type(pct) ~= "nil" then return "%s | %.0f%%", short(v), pct end
        if format == "fullboth" and type(pct) ~= "nil" then return "%s | %.0f%%", whole(v), pct end
        if format == "percentboth" and type(pct) ~= "nil" then return "%.0f%% | %s", pct, short(v) end
        return "%s", short(v)
    end

    -- == Curves ==
    --
    -- Color by health value (pre-flight (g); Daylight UI's Health.GradientCurve and
    -- Health.ApplyGradient, DaylightUI/Health.lua v2.8.2, reused under ledger 1.9bk): a client color
    -- curve per layer, passed to UnitHealthPercent(unit, true, curve), its answer only to setters.
    -- Hide at full (Health.FullCurve): a plain curve 1 below full, 0 at full, through
    -- UnitHealthPercent and UnitPowerPercent.

    local curves = {}

    local function linear(c)
        local E = rawget(_G, "Enum")
        if E and E.LuaCurveType and c.SetType then Daylight.Guarded(c.SetType, c, E.LuaCurveType.Linear) end
    end

    local function colorCurve(points, stepped)
        local CU = rawget(_G, "C_CurveUtil")
        if not (CU and CU.CreateColorCurve) then return nil end
        local ok, c = Daylight.Guarded(CU.CreateColorCurve)
        if not ok or not c then return nil end
        if stepped then
            local step = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
            if not step or not Daylight.Guarded(c.SetType, c, step) then return nil end
        else
            linear(c)
        end
        for _, p in ipairs(points) do c:AddPoint(p[1], Style.ColorObject(p[2])) end
        return c
    end

    -- The curve at opacity a (plain, 1 when nil): a below full, 0 at full. One per opacity.
    local function fullCurve(a)
        a = type(a) == "number" and a or 1
        local key = a == 1 and "full" or "full" .. a
        if type(curves[key]) ~= "nil" then return curves[key] or nil end
        curves[key] = false
        local CU = rawget(_G, "C_CurveUtil")
        if not (CU and CU.CreateCurve) then return nil end
        local ok, c = Daylight.Guarded(CU.CreateCurve)
        if not ok or not c then return nil end
        linear(c)
        c:AddPoint(0, a)
        c:AddPoint(0.999, a)
        c:AddPoint(1, 0)
        curves[key] = c
        return c
    end
    I.FullCurve = fullCurve

    -- The curves for a "value" body, rebuilt when the stops change.
    local function valueCurves(c)
        if not c.stops then
            curves.value = nil
            return nil
        end
        local sig = {}
        for _, s in ipairs(c.stops) do
            for _, layer in ipairs({ s.base, s.field, s.ghost }) do
                for i = 1, 3 do sig[#sig + 1] = ("%.4f"):format(layer[i]) end
            end
        end
        sig = table.concat(sig, ",")
        local cv = curves.value
        if cv and cv.sig == sig then return cv end
        local function layer(name)
            local pts = {}
            for _, s in ipairs(c.stops) do pts[#pts + 1] = { s.at, s[name] } end
            return colorCurve(pts)
        end
        cv = { sig = sig, base = layer("base"), field = layer("field"), ghost = layer("ghost") }
        curves.value = cv
        return cv
    end
    I.Curves = function() return curves end

    local function healthColor(curve)
        if not curve then return nil end
        local ok, col = Daylight.Guarded(game, "UnitHealthPercent", U, true, curve)
        if ok and type(col) == "table" and not secret(col) and col.GetRGB then return col end
        return nil
    end

    -- Hand the client's RGB channels straight to the text setter. Without a
    -- color curve only a plain percent can select the dark ink.
    local function percentInk(p)
        local contrast = f.percentContrast
        local col = healthColor(curves.percent)
        if col then return { col:GetRGB() } end
        if type(p) == "nil" then p = healthPercent() end
        if plain(p) and p > contrast.darkAbove then return contrast.darkInk end
        return contrast.ink
    end

    -- == Text widths ==
    --
    -- A text's width in px, measured on a hidden string in its font (f.measure): its own text
    -- when plain, nil when it is secret or empty. The class label places itself after the name
    -- and hides before the amount by these widths (I.ClassLabel).

    local widths, nWidths = {}, 0
    local function textWidth(name, st)
        local b, fs, m = f.boxes and f.boxes[name], f.text[name], f.measure
        if not (b and fs and m) then return nil end
        local t = fs:GetText()
        if type(t) ~= "string" or secret(t) or t == "" then return nil end
        local font, outline = st[name .. ".font"], st[name .. ".outline"]
        local key = table.concat({ tostring(font), b.px, tostring(outline), t, Geometry.Px(fs, 1) }, "|")
        local wk = widths[key]
        if wk then return wk end
        nWidths = nWidths + 1
        if nWidths > 64 then widths, nWidths = {}, 1 end
        Render.Font(m, font, b.px, { outline = outline })
        m:SetText(t)
        local w = m:GetStringWidth()
        if secret(w) or type(w) ~= "number" then return nil end
        w = w / Geometry.Px(fs, 1)
        widths[key] = w
        return w
    end

    -- == Gradient spans (D9) ==
    --
    -- A Gradient text fades over its characters (Render.TextGradient). A plain text is counted
    -- as set; a secret one fades over the widest form it can take: the percent's "100%", the
    -- amount's format at the unit's maximum health, the name's length limit. Maximum health is
    -- read only when plain (in and out of fights in the game, 2026-12-13); when the client hides
    -- it, the last plain one stands.

    -- A format's text from its pieces: s the short number, w the whole one.
    local function formOf(format, sign, s, w)
        if type(s) ~= "string" or secret(s) or type(w) ~= "string" or secret(w) then return nil end
        local forms = { value = s, full = w, valuemax = s .. " / " .. s, fullmax = w .. " / " .. w,
            both = s .. " | 100%", fullboth = w .. " | 100%", percentboth = "100% | " .. s, missing = "-" .. s,
            percent = sign and "100%" or "100" }
        return forms[format]
    end

    -- The amount's text at full health for a plain maximum m.
    local function formAt(m, format, sign) return formOf(format, sign, short(m), whole(m)) end

    local function widestForm(format, sign)
        local m = game("UnitHealthMax", U)
        if plain(m) and m > 0 then f.maxPlain = m else m = f.maxPlain end
        if not plain(m) then return nil end
        return formAt(m, format, sign)
    end

    local function widest(format, sign)
        local s = widestForm(format, sign)
        if not s then return nil end
        return select(2, s:gsub("[^\128-\191]", ""))
    end

    function I.TextSpans()
        if not f then return end
        local st, t = store(), f.text
        local function on(name) return f.arch == "v2" and st[name .. ".source"] == "class" end
        if on("amount") then Render.TextGradientSpan(t.amount, widest(st.healthText, st.percentSign)) end
        if on("percent") then Render.TextGradientSpan(t.percent, st.percentSign and 4 or 3) end
        if on("name") then
            local limit = st.nameLimitLen
            Render.TextGradientSpan(t.name, (limit and limit > 0) and limit or nil)
        end
        if I.powerFades then I.PowerSpan(st, f.resource and f.resource.kind) end
    end

    -- A Gradient power value's span: its format at the maximum of resource kind, the last plain one
    -- while the client hides it. A percent is as wide at any maximum.
    function I.PowerSpan(st, kind)
        if f.arch ~= "v2" or st["powerText.source"] ~= "class" then return end
        local t = f.text.powerText
        if st.powerFormat == "percent" then return Render.TextGradientSpan(t, st.powerPercentSign and 4 or 3) end
        local m = game("UnitPowerMax", U, kind)
        if plain(m) and m > 0 then f.maxPower, f.maxPowerKind = m, kind
        else m = f.maxPowerKind == kind and f.maxPower or nil end
        local s = plain(m) and formAt(m, st.powerFormat, st.powerPercentSign)
        Render.TextGradientSpan(t, s and select(2, s:gsub("[^\128-\191]", "")) or nil)
    end

    -- Paints the body by health value (a secret health is fine): the base and the field.
    local function paintValue()
        local c = f and f.colors
        local cv = c and c.stops and curves.value
        if not cv then return end
        Render.FillCurve(f.health, healthColor(cv.base), healthColor(cv.field), c.baseAlpha, c.fieldAlpha)
    end

    -- Hide at full for a text (Health.Write's hideAtFull): alpha from the full curve.
    -- Text fs at its opacity alpha (plain, 1 when nil) below full and hidden at full, by the
    -- client's curve: the answer goes straight to SetAlpha.
    local function hideAtFull(fs, power, kind, alpha)
        alpha = type(alpha) == "number" and alpha or 1
        local c = fullCurve(alpha)
        if not c then return fs:SetAlpha(alpha) end
        local ok, a
        if power then
            ok, a = Daylight.Guarded(game, "UnitPowerPercent", U, kind, false, c)
        else
            ok, a = Daylight.Guarded(game, "UnitHealthPercent", U, true, c)
        end
        if ok and (secret(a) or plain(a)) then fs:SetAlpha(a) else fs:SetAlpha(alpha) end
    end

    -- == Predictions (S1) ==

    -- Each layer's color and its opacity under the flat look: the instance's own, else Daylight
    -- UI's colors.* at its fixed opacities.
    local function predictColors(dc)
        local st = store()
        local own = st["predict.source"] == "custom"
        local c = own and {} or Style.PredictionColors(dc, Style.InkOf("BAD"))
        c.own, c.alpha = own, {}
        for _, layer in ipairs(Player.PREDICT_LAYERS) do
            if own then c[layer] = st["predict." .. layer] end
            c.alpha[layer] = own and st["predict." .. layer .. "Alpha"] or Style.PREDICTION[layer .. "Alpha"]
        end
        return c
    end

    -- The shield texture a layer wears. The game's stripes are blue art a color cannot tint, so
    -- where the color is meant to show (on) they become Daylight UI's white stripes (by path,
    -- public API.Media), or a flat fill without them.
    local function tintable(file, tile, on)
        if not on or file ~= ns.Media.SHIELD then return file, tile end
        local stripes = ns.Media.Daylight("stripes")
        return stripes, type(stripes) ~= "nil"
    end

    -- On the material each layer is a slanted segment (Render.Segment) and its bar's own fill is clear; Porcelain draws the bars. Drawn
    -- again only when a look, the body's shape or its ink line changed (p.segmentsAt).
    function I.Segments()
        local p, m = f.predict, f.health.material
        local on = f.arch == "v2" and type(m) == "table" and type(m.laidH) == "number"
        local slant = on and f.material and f.material.comic and f.material.comic.slant
        local line = slant and (slant.alpha or 1) > 0 and f.px and slant.size * f.px.k / REF or 0
        local ink = slant and slant.color or Style.COMIC.ink
        local mirror = on and I.HealsLeft()
        local unit = Geometry.Px(f.health, 1)
        local lc, lt, rc, rt
        if on then lc, lt, rc, rt = ns.Construct.Ends(m.laidCut, m.mirror, m.shape) end
        local was = p.segmentsAt
        if was and was.on == on and (not on or was.H == m.laidH and was.lc == lc and was.lt == lt and was.rc == rc and was.rt == rt
                and was.mirror == mirror and was.line == line and was.unit == unit and Render.SegmentSame(was.ink, ink)) then return end
        p.segmentsAt = { on = on, H = m and m.laidH, lc = lc, lt = lt, rc = rc, rt = rt, mirror = mirror, line = line, unit = unit,
            ink = { ink[1], ink[2], ink[3] } }
        for _, key in ipairs({ "heals", "others", "absorbs", "healAbsorbs", "over" }) do
            local bar = p[key]
            local look = bar.look
            if look then
                local s = bar.segment or on and Render.Segment(bar)
                if on then
                    Render.SegmentPaint(s, look[1], look[2], ink, look[3], look[4])
                    Render.SegmentLay(m, s, mirror, line)
                end
                if s then Render.SegmentShown(s, on) end
                if on then bar:GetStatusBarTexture():SetTexture(ns.Media.COMIC.clear) else Render.Wear(bar, look[1], look[2], look[3], look[4]) end
            end
        end

        -- The shield's upright glow has no place on a slant, where the segment's ink line marks its edge.

        p.glow:SetShown(not on)

        -- A mask's edge texels run on past it, so the body's box cuts the segments too.

        p.room:SetClipsChildren(on)
    end

    local function stylePrediction()
        -- A layer's look, kept for the segment that draws it on the material.
        local function wear(bar, ...)
            if Render.SegmentWear(bar, ...) then f.predict.segmentsAt = nil end
        end
        local p, st = f.predict, store()
        local dc = Player.DaylightColors()
        local PR = Style.PREDICTION
        local c = predictColors(dc)
        p.colors = dc
        p.split = dc.ownHealPaint == "custom"
        p.overshieldOn = dc.overshield ~= false
        p.overflow = dc.overheal == false and 1 or PR.overflow
        p.overhealOn = dc.overheal ~= false
        p.reverse = dc.overshieldReverse == true
        p.healAbsorbsOn = dc.healAbsorbs == true and st.predictHeals == true

        -- The heal's look (UF.StylePrediction, v2.8.2): the instance's own, else Daylight UI's
        -- colors.healStyle; its block is clear under the glow and dim under the arrows.

        local look = st["predict.look"]
        if look == "daylight" then look = dc.healStyle end
        p.look = Style.HEAL_LOOKS[look] and look or "flat"
        p.healColor, p.ownColor = c.heals, p.split and c.ownHeals or nil
        local HB = Style.HealBlockAlpha
        local A = c.alpha
        if p.split then
            wear(p.heals, c.ownHeals, HB(p.look, A.ownHeals))
            wear(p.others, c.heals, HB(p.look, A.heals))
        else
            wear(p.heals, c.heals, HB(p.look, A.heals))
        end
        local file, tile = shieldFile(dc.absorbStyle)
        local oFile, oTile = file, tile
        if type(dc.overshieldStyle) == "string" and dc.overshieldStyle ~= "shield" then oFile, oTile = shieldFile(dc.overshieldStyle) end
        local aFile, aTile = tintable(file, tile, c.own)
        wear(p.absorbs, c.absorbs, A.absorbs, aFile, aTile)
        oFile, oTile = tintable(oFile, oTile, c.own)
        wear(p.over, c.overshield, A.overshield, oFile, oTile)
        if D.member then p.glow:SetAlpha(A.overshield) end

        -- The heal absorb always wears the tintable stripes, as Daylight UI's does.

        local hFile, hTile = tintable(file, tile, true)
        wear(p.healAbsorbs, c.healAbsorbs, A.healAbsorbs, hFile, hTile)
        I.Segments()
    end

    local function showPrediction()
        local p, st = f.predict, store()
        if f.memberState then
            for _, bar in ipairs({ p.heals, p.others, p.absorbs, p.healAbsorbs, p.over }) do bar:Hide() end
            return
        end
        p.heals:SetShown(st.predictHeals == true)
        p.others:SetShown(st.predictHeals == true and p.split == true)
        p.absorbs:SetShown(st.predictAbsorbs == true)
        p.healAbsorbs:SetShown(p.healAbsorbsOn == true)
        p.over:SetShown(st.predictAbsorbs == true and p.overshieldOn == true)
    end

    -- == The heal's look (pre-flight (h)) ==
    --
    -- Daylight UI v2.8.2 DaylightUI_UnitFrames/HealLook.lua (HL.Apply, layGlow, layFlow, HL.Feed,
    -- setGlow, fitOf, drive), reused under ledger 1.9bk: the pieces come
    -- from Render.HealLook, made once a look is picked; the flow's motion follows Daylight UI's
    -- public MotionOn.

    local function driveLook()
        local k = f and f.predict.lookParts
        if k then Render.HealDrive(k, Daylight.MotionOn()) end
    end
    I.DriveLook = driveLook

    -- Whether the heals grow leftward: they follow the fill, whichever end carries the bevel.
    function I.HealsLeft()
        if D.member then return store().fillFrom ~= "left" end
        return I.FillRight() == true
    end

    -- Lays the look out off the heal bars, w UI units long (the body's width). A member with a state word up has none.
    local function layLook(w)
        local p = f.predict
        local style = store().predictHeals == true and p.look or "flat"
        local k = p.lookParts
        p.lookW = w
        if style == "flat" or f.memberState then return Render.HealAway(k) end
        if not k then
            k = Render.HealLook(f.frame, f.health:GetFrameLevel() + (f.arch == "v2" and 4 or 2), f.health, p.heals, p.others)
            p.lookParts = k

            -- The client stops a hidden frame's motion.

            p.heals:HookScript("OnShow", driveLook)
        end

        -- The heals can end in the body's angled end, so the look is cut by it as they are.

        if f.arch == "v2" and f.health.material and not k.clipped then
            Render.HealClip(k, f.health.material, p.heals, p.others)
            k.clipped = true
        end
        Render.HealAway(k)
        k.look, k.mirror = style, I.HealsLeft()
        local near, far = k.mirror and "RIGHT" or "LEFT", k.mirror and "LEFT" or "RIGHT"

        -- Flow's line runs out past full health with the heal.

        Render.HealRooms(k, f.health, k.mirror, style == "glow")
        local heal = p.healColor
        local first = p.ownColor or heal
        local HL = Style.HEAL_LOOK
        if style == "glow" then
            local list = p.split and { k.fit, k.fitOther } or { k.fit }
            local anchor = f.health:GetStatusBarTexture()
            for _, s in ipairs(list) do
                s:ClearAllPoints()
                s:SetPoint("TOP" .. near, anchor, "TOP" .. far, 0, 0)
                s:SetPoint("BOTTOM" .. near, anchor, "BOTTOM" .. far, 0, 0)
                s:SetWidth(w)
                s:SetReverseFill(k.mirror)
                s:Show()
                anchor = s:GetStatusBarTexture()
            end
            local last = list[#list]
            Render.HealGate(k.lineGate, last, HL.glow.line, 0, k.mirror)
            Render.HealGate(k.glowGate, last, HL.glow.tipW, HL.glow.ahead, k.mirror)

            -- What runs past full health: from the body's end to the heal bar's end, fading out.

            local reach = (p.split and p.others or p.heals):GetStatusBarTexture()
            k.spill:ClearAllPoints()
            k.spill:SetPoint("TOP" .. near, f.health, "TOP" .. far, 0, 0)
            k.spill:SetPoint("BOTTOM" .. far, reach, "BOTTOM" .. far, 0, 0)
            Render.HealGlowPaint(k, first, heal, Style.HealTipColors(heal))
        else
            Render.HealGate(k.lineGate, p.split and p.others or p.heals, HL.flow.line, 0, k.mirror)
            Render.HealFlowPaint(k, first, heal, p.split, Style.Lift(heal, HL.glow.white))
        end
        driveLook()
    end

    -- A party token names the recipient. The split is always for the player's casts.
    local function healer(p)
        if p.split then return D.member and "player" or U end
    end

    -- The heal held to the health missing and whether it is bigger, from a calculator of the
    -- frame's own: all, yours, the others' and the flag, or nil without the client's calculator.
    local function fitOf()
        local p = f.predict
        local make, detail = rawget(_G, "CreateUnitHealPredictionCalculator"), rawget(_G, "UnitGetDetailedHealPrediction")
        if fx then
            if not fx.healCalculator then return nil end
            return fx.healCalculator(1):GetIncomingHeals()
        end
        if type(make) ~= "function" or type(detail) ~= "function" then return nil end
        local calc = p.fitCalc
        if not calc then
            local ok, made = Daylight.Guarded(make)
            if not ok or not made then return nil end
            calc = made
            local E = rawget(_G, "Enum") or {}
            local heal = E.UnitIncomingHealClampMode and E.UnitIncomingHealClampMode.MissingHealth
            if type(heal) == "number" and calc.SetIncomingHealClampMode then
                Daylight.Guarded(calc.SetIncomingHealClampMode, calc, heal)
            end
            if calc.SetIncomingHealOverflowPercent then Daylight.Guarded(calc.SetIncomingHealOverflowPercent, calc, 1) end
            p.fitCalc = calc
        end
        if type(p.mode) == "number" and p.fitMode ~= p.mode and calc.SetHealAbsorbMode then
            Daylight.Guarded(calc.SetHealAbsorbMode, calc, p.mode)
            p.fitMode = p.mode
        end
        if not Daylight.Guarded(detail, U, healer(p), calc) then return nil end
        return calc:GetIncomingHeals()
    end

    local function setFit(s, max, v)
        s:SetMinMaxValues(0, max)
        s:SetValue(v)
    end

    -- Feeds the look the heal's amounts: yours (the whole heal unless split), the others' and the
    -- whole; hasCalc when the client's calculator answered for them.
    function I.FeedLook(k, max, mine, others, whole, hasCalc)
        if k.look == "flow" then return k.lineGate:SetValue(whole) end
        local p, over = f.predict, nil
        if hasCalc and p.overhealOn ~= false then
            local all, own, rest, flag = fitOf()
            if type(all) ~= "nil" then
                whole, over = all, flag
                if not p.split then
                    mine, others = all, 0
                elseif type(own) ~= "nil" and type(rest) ~= "nil" then
                    mine, others = own, rest
                else
                    mine, others = 0, all
                end
            end
        end
        setFit(k.fit, max, mine)
        if p.split then setFit(k.fitOther, max, others) end
        k.lineGate:SetValue(whole)
        k.glowGate:SetValue(whole)
        Render.HealTip(k, over)
    end

    -- Lays the segments off the fill's edge at the body's width g.W (physical px) and k px per unit.
    local function layPrediction(g)
        local p = f.predict
        local fill = f.health:GetStatusBarTexture()
        local w = Geometry.Px(f.frame, g.W)
        local anchor = fill

        local mirror = I.HealsLeft()
        local near, far = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
        for _, s in ipairs(p.split and { p.heals, p.others, p.absorbs } or { p.heals, p.absorbs }) do
            s:ClearAllPoints()
            s:SetPoint("TOP" .. near, anchor, "TOP" .. far, 0, 0)
            s:SetPoint("BOTTOM" .. near, anchor, "BOTTOM" .. far, 0, 0)
            s:SetWidth(w)
            s:SetReverseFill(mirror)
            anchor = s:GetStatusBarTexture()
        end

        -- The overshield fills from the frame's end back over the health (from its start when
        -- reversed); its line sits on the edge it grows toward. Mirrored, the ends swap.

        local ov = p.over
        ov:ClearAllPoints()
        ov:SetAllPoints(f.health)
        ov:SetReverseFill((not p.reverse) ~= mirror)
        local free = (p.reverse ~= mirror) and "RIGHT" or "LEFT"
        local ofill = ov:GetStatusBarTexture()
        p.glow:ClearAllPoints()
        p.glow:SetPoint("TOP", ofill, "TOP" .. free, 0, 0)
        p.glow:SetPoint("BOTTOM", ofill, "BOTTOM" .. free, 0, 0)
        p.glow:SetWidth(Geometry.Px(f.frame, math.max(1, math.floor(Style.PREDICTION.glowWidth * g.k + 0.5))))
        local ha = p.healAbsorbs
        ha:ClearAllPoints()
        ha:SetPoint("TOP" .. far, fill, "TOP" .. far, 0, 0)
        ha:SetPoint("BOTTOM" .. far, fill, "BOTTOM" .. far, 0, 0)
        ha:SetWidth(w)
        fillFromRight(ha, not mirror)
        showPrediction()
        layLook(w)
    end

    local function amount(name)
        local v = game(name, U)
        if type(v) == "nil" then return 0 end
        return v
    end

    -- The frame's own heal prediction calculator, filled for the player, or nil (Daylight UI's
    -- filledCalc as behavior): absorbs clamped to the missing health, heals to the missing health
    -- plus the overflow share, heal absorbs to the health and reduced by heals while they show.
    -- A fixture can bring its own (healCalculator(overflow), WorkspacePreview.HealCalculator).
    local function calculator()
        local p = f.predict
        if fx then return fx.healCalculator and fx.healCalculator(p.overflow or 1) or nil end
        local make, detail = rawget(_G, "CreateUnitHealPredictionCalculator"), rawget(_G, "UnitGetDetailedHealPrediction")
        if type(make) ~= "function" or type(detail) ~= "function" then return nil end
        local E = rawget(_G, "Enum") or {}
        local calc = p.calc
        if not calc then
            local ok, made = Daylight.Guarded(make)
            if not ok or not made then return nil end
            calc = made
            local function mode(set, enum, key)
                local v = E[enum] and E[enum][key]
                if type(v) == "number" and calc[set] then Daylight.Guarded(calc[set], calc, v) end
            end
            mode("SetDamageAbsorbClampMode", "UnitDamageAbsorbClampMode", "MissingHealth")
            mode("SetIncomingHealClampMode", "UnitIncomingHealClampMode", "MissingHealth")
            mode("SetHealAbsorbClampMode", "UnitHealAbsorbClampMode", "CurrentHealth")
            p.modeWas = calc.GetHealAbsorbMode and calc:GetHealAbsorbMode() or nil
            p.mode = p.modeWas
            p.calc = calc
        end
        if p.overflowSet ~= p.overflow and calc.SetIncomingHealOverflowPercent then
            Daylight.Guarded(calc.SetIncomingHealOverflowPercent, calc, p.overflow)
            p.overflowSet = p.overflow
        end
        local want = p.modeWas
        if p.healAbsorbsOn then want = E.UnitHealAbsorbMode and E.UnitHealAbsorbMode.ReducedByIncomingHeals end
        if type(want) == "number" and p.mode ~= want and calc.SetHealAbsorbMode then
            Daylight.Guarded(calc.SetHealAbsorbMode, calc, want)
            p.mode = want
        end
        if not Daylight.Guarded(detail, U, healer(p), calc) then return nil end
        return calc
    end

    -- Heals: yours and everyone else's apart while split, else all in one, and the whole (each
    -- may be secret; UF.Heals, v2.8.2).
    local function heals(calc)
        local all
        if calc and calc.GetIncomingHeals then
            local fits, mine, others = calc:GetIncomingHeals()
            if type(fits) ~= "nil" then
                if f.predict.split and type(mine) ~= "nil" and type(others) ~= "nil" then return mine, others, fits end
                all = fits
            end
        end
        if type(all) == "nil" then all = amount("UnitGetIncomingHeals") end
        if f.predict.split then return 0, all, all end
        return all, 0, all
    end

    -- The absorbs that fit in the missing health and whether more is left (the overshield).
    local function absorbs(calc)
        if not calc then return amount("UnitGetTotalAbsorbs"), nil end
        local fits, over = calc:GetDamageAbsorbs()
        if type(fits) == "nil" then return amount("UnitGetTotalAbsorbs"), nil end
        return fits, over
    end

    local function setSegment(s, max, v, glide)
        s:SetMinMaxValues(0, max)
        s:SetValue(v, glide)
        if s.segment then Render.SegmentValue(s.segment, v, glide) end
    end

    -- Reads the predictions again and hands every amount to its segment.
    function I.Predict()
        if not (f and f.predict) or (D.member and (not U or f.memberState)) then return end
        local p, st = f.predict, store()
        local h, a, over, others, ha, whole = 0, 0, nil, 0, 0, 0
        local calc = (st.predictHeals or st.predictAbsorbs) and calculator() or nil
        if st.predictHeals then h, others, whole = heals(calc) end
        if st.predictAbsorbs then a, over = absorbs(calc) end
        if p.healAbsorbsOn and calc and calc.GetHealAbsorbs then
            local v = calc:GetHealAbsorbs()
            if type(v) ~= "nil" then ha = v end
        end
        local max, glide = UnitHealthMax(U), Render.SegmentGlide()
        setSegment(p.heals, max, h, glide)
        setSegment(p.absorbs, max, a, glide)
        if p.split then setSegment(p.others, max, others, glide) end
        if p.healAbsorbsOn then setSegment(p.healAbsorbs, max, ha, glide) end
        local k = p.lookParts
        if k and k.look then I.FeedLook(k, max, h, others, whole, type(calc) ~= "nil") end
        local ov = p.over
        if st.predictAbsorbs and p.overshieldOn and type(over) ~= "nil" then
            setSegment(ov, max, amount("UnitGetTotalAbsorbs"), glide)
            if not Daylight.Guarded(ov.SetAlphaFromBoolean, ov, over, 1, 0) then ov:SetAlpha(0) end
        else
            ov:SetAlpha(0)
        end
    end

    -- == Ghost bars (S1; ledger 1.9av, 1.9az item 3) ==
    --
    -- PenUltimate UI's code matching Daylight UI's ghost (UnitFrames.lua v2.8.2 UF.GhostOn, UF.GhostRange,
    -- UF.GhostFollow, UF.GhostHit, UF.GhostTrack, UF.GhostToken): a hidden helper bar keeps the
    -- value from before a drop, and the part just lost shows past the fill until a wait ends; then
    -- the client glides the helper down, or the ghost fades. Only a game value event starts a
    -- wait; the wait is one game timer, so nothing runs at rest.
    --
    -- Each body keeps its own ghost for the frame's life (bar.ghosts, by body): the one in use is
    -- bar.ghost. A ghost on a material (g.own) is the material's: its helper is the material's
    -- ghost bar, set through Render.MaterialGhost, its texture and dots live in the clip past
    -- the fill, it has no lift, and its color and opacity are the material's, never overridden.
    -- The health's switch, wait and style are PenUltimate UI's own keys (ghost.on, ghost.delay,
    -- ghost.style); Daylight UI's colors.ghost* are not read. The power ghost and Porcelain's
    -- follow Daylight UI's colors.ghost, colors.ghostDelay and colors.ghostDrain.

    local ghostColors

    local function newGhost(bar, own, key)
        if own then
            local m = bar.material or I.PowerMaterial()
            return { bar = bar, helper = m.ghostBar, tex = m.ghost, own = true, key = key, gen = 0 }
        end
        local helper = Render.SignalBar(bar)
        helper:SetAllPoints(bar)
        helper:SetAlpha(0)
        fillFromRight(helper, I.FillRight() and (bar ~= f.power or Player.PowerOnMaterial(f.values)))
        local tex, lift = Render.GhostParts(bar)
        local hfill = helper:GetStatusBarTexture()
        tex:SetAllPoints(hfill)
        lift:SetAllPoints(hfill)
        local g = { bar = bar, helper = helper, tex = tex, lift = lift, key = key, gen = 0 }
        I.MaskGhost(g)
        return g
    end

    -- The ghost's helper to v, at once or by the glide.
    local function ghostValue(g, v, glide)
        if g.own then return Render.MaterialGhost(g.bar.material, v, glide) end
        if glide then g.helper:SetValue(v, glide) else g.helper:SetValue(v) end
    end

    -- What the material of a ghost of its own was last painted from, and that ghost's opacity.
    local function drawn(g)
        if g.bar == f.power then return f.powerMat end
        return f.material
    end
    local function ownAlpha(g)
        local r = drawn(g)
        return r and r.ghostAlpha or Style.R1.ghostAlpha
    end

    -- Shows or hides the ghost's textures. A Porcelain ghost takes alpha when given; a material's
    -- ghost has the material's, and at 0 it stays hidden. That one shows only from a hit until it has
    -- gone (g.out): its slant reaches past the fill's end.
    local function ghostShown(g, on, alpha)
        if g.own then
            Render.MaterialGhostShown(g.bar.material, on and g.out == true and ownAlpha(g) > 0)
            return
        end
        for _, t in ipairs({ g.tex, g.lift }) do
            if alpha then t:SetAlpha(alpha) end
            t:SetShown(on)
        end
    end

    local function paintGhost(g, k)
        if g.own then
            local r = drawn(g)
            if r then Render.Paint(g.tex, r.ghost or Style.R1.ghost, ownAlpha(g)) end
            local dots, a, c = Render.GhostDots(g.bar.material)
            if dots then Render.Paint(dots, c, a) end
            return
        end
        if g.color then Render.GhostPaint(g.tex, g.lift, Style.GhostColors(g.color, k)) end
    end

    local function ghostGone(g)
        if not g.own then return end
        g.out = nil
        ghostShown(g, false)
    end

    -- Whether the material of bar draws its ghost now.
    function I.GhostOut(bar)
        local g = bar.ghost
        return type(g) == "table" and g.own == true and g.on == true and g.out == true and not g.clear
    end

    local function clearGhost(g)
        g.fading, g.clear, g.out = nil, true, nil
        ghostShown(g, false)
    end

    -- Ends a running fade at once and puts the ghost's own alpha back.
    local function unfade(g)
        for _, t in ipairs({ g.tex, g.lift }) do Daylight.FadeStop(t, g.own and ownAlpha(g) or 1) end
        local dots, a = nil, nil
        if g.own then dots, a = Render.GhostDots(g.bar.material) end
        if dots then Daylight.FadeStop(dots, a) end
        paintGhost(g)
    end

    local function stopGhost(g)
        g.gen, g.holding = g.gen + 1, nil
        if g.fading then
            unfade(g)
            clearGhost(g)
        end
    end

    -- A ghost leaving use: its wait, drain and fade end, and it hides.
    local function retireGhost(g)
        stopGhost(g)
        g.on = false
        ghostShown(g, false)
    end

    -- The V2 health ghost's settings, as the last paint resolved them.
    local function ownSetting(name)
        local v = f.values
        return v and v.mat and v.mat[name]
    end

    local function drainGhost(g)
        g.holding = nil
        local style = g.key == "v2" and ownSetting("ghostStyle") or Daylight.Setting("UnitFrames", "colors.ghostDrain")
        if style == "fade" then
            g.fading = true
            local gen = g.gen
            Daylight.Fade(g.tex, 0, Style.GHOST.fade)
            local over = g.lift or Render.GhostDots(g.bar.material)
            if over then Daylight.Fade(over, 0, Style.GHOST.fade) end
            C_Timer.After(Style.GHOST.fade, function()
                if g.gen ~= gen then return end
                clearGhost(g)
                if g.own then paintGhost(g) else for _, t in ipairs({ g.tex, g.lift }) do t:SetAlpha(1) end end
                ghostValue(g, g.to)
            end)
            return
        end
        local E = rawget(_G, "Enum")
        local glide = E and E.StatusBarInterpolation and E.StatusBarInterpolation.ExponentialEaseOut
        ghostValue(g, g.to, glide and Daylight.MotionOn() and glide or nil)
        if not g.own then return end
        local gen = g.gen
        C_Timer.After(Style.GHOST.drained, function() if g.gen == gen then ghostGone(g) end end)
    end

    local function holdGhost(g)
        g.holding, g.out, g.fading, g.clear = true, true, nil, nil
        ghostShown(g, true, 1)
        paintGhost(g)
        g.gen = g.gen + 1
        local gen = g.gen
        local d = g.key == "v2" and ownSetting("ghostDelay") or Daylight.Setting("UnitFrames", "colors.ghostDelay")
        C_Timer.After(plain(d) and d or Style.GHOST.delay, function()
            if g.gen == gen and g.holding then drainGhost(g) end
        end)
    end

    local function ghostRange(bar, max, power)
        if D.member then return end
        local own
        if power then own = Player.PowerOnMaterial(f.values) else own = bar == f.health and f.arch == "v2" end
        local key = power and (own and "powerMaterial" or "power") or own and "v2" or "porcelain"
        local g = bar.ghost
        if g and g.key ~= key then
            retireGhost(g)
            bar.ghost, g = nil, nil
        end
        local on
        if key == "v2" then on = ownSetting("ghostOn") == true else on = Player.GhostOn(power) end
        if fx or not on then
            if g and g.on then retireGhost(g) end
            return
        end
        if not g then
            bar.ghosts = bar.ghosts or {}
            g = bar.ghosts[key] or newGhost(bar, own, key)
            bar.ghosts[key] = g
            bar.ghost = g
        end
        if not g.on then
            g.on, g.fresh, g.clear = true, true, nil
            ghostShown(g, true)
            ghostColors()
        end
        g.helper:SetMinMaxValues(0, max)
    end

    local function ghostFollow(bar, v)
        local g = bar.ghost
        if not (g and g.on) then return end
        g.to, g.fresh = v, nil
        stopGhost(g)
        ghostValue(g, v)
        ghostGone(g)
    end

    local function ghostTrack(bar, v)
        local g = bar.ghost
        if not (g and g.on) then return end
        if g.fresh then return ghostFollow(bar, v) end
        g.to = v
        if not (g.holding or g.fading) then ghostValue(g, v) end
    end

    local function ghostHit(bar, v)
        local g = bar.ghost
        if not (g and g.on) then return end
        if g.fresh or not Daylight.MotionOn() then return ghostFollow(bar, v) end
        local was = g.to
        if plain(v) and plain(was) and v >= was then return ghostTrack(bar, v) end
        g.to = v
        if not (g.holding or g.fading) then holdGhost(g) end
    end

    local function ghostToken(bar, token, v)
        local g = bar.ghost
        if not (g and g.on) or secret(token) then return end
        if type(g.token) ~= "nil" and g.token ~= token then ghostFollow(bar, v) end
        g.token = token
    end

    -- The ghost's color: the fill's own as drawn (engineering: the health fill is its base and
    -- field, the power fill its middle stop). By health value, the ghost's own curve. On a
    -- material its color and opacity are the material's.
    ghostColors = function()
        local c, pc = f.colors, f.powerColors
        local hg = f.health.ghost
        if hg and hg.own then
            if not hg.fading then paintGhost(hg) end
        elseif hg and c then
            hg.color = Style.Mix(c.base, c.field, c.fieldAlpha)
            local cv = c.stops and curves.value
            local col = cv and healthColor(cv.ghost)
            if col then
                Render.GhostCurve(hg.tex, hg.lift, col, Style.GhostColors(hg.color))
            elseif not (hg.fading or hg.clear) then
                paintGhost(hg)
            end
        end
        if f.power.ghost and pc then
            f.power.ghost.color = pc.stops[2]
            if not (f.power.ghost.fading or f.power.ghost.clear) then paintGhost(f.power.ghost) end
        end
    end

    function I.GhostBusy()
        for _, bar in ipairs({ f and f.health, f and f.power }) do
            local g = bar and bar.ghost
            if g and (g.holding or g.fading) then return true end
        end
        return false
    end

    -- == Power signals (S3) ==

    -- Whether the nested mana shows (Daylight UI's UF.UpdateAltMana as behavior): on, a druid, the
    -- display power a plain token that is not mana, and Daylight UI's druid mana row not showing
    -- (its thin strip steps aside for that row on the same signal, UnitFrames.lua:5939).
    function I.ShowsMana()
        if not (draws.druidMana and store().druidMana) then return false end
        local _, token = game("UnitPowerType", U)
        if secret(token) or type(token) == "nil" or token == "MANA" then return false end
        if classToken() ~= "DRUID" then return false end
        return not Daylight.DruidBars.ShowsMana()
    end

    -- After each of Daylight UI's druid bar layouts: the split again when the mana row came or went.
    function I.DruidBarsChanged()
        if not (f and f.running and f.px and f.pg) then return end
        local want = (I.ShowsMana() and f.px.power) and true or false
        if want ~= (f.split and true or false) then I.Split() end
    end

    -- Splits the power region for the nested mana or gives it back whole. Non-protected regions
    -- only, so it runs in a fight and never waits on Layout.
    function I.Split()
        if not (f and f.px and f.pg) then return end
        local g = f.pg
        local og, x = g.og, g.x or 0
        local on = I.ShowsMana() and f.px.power
        local top = g.P
        if on then
            local sep, mana
            top, sep, mana = Player.Nested(g.P)
            f.mana:ClearAllPoints()
            Geometry.At(f.mana, g.host, x, g.y + top + sep, g.W, mana, og.x, og.y)
            f.mana:SetMinMaxValues(0, UnitPowerMax(U, MANA))
            f.mana:SetValue(UnitPower(U, MANA))
        end
        f.mana:SetShown(on and true or false)
        f.split = on
        f.power:ClearAllPoints()
        Geometry.At(f.power, g.host, x, g.y, g.W, top, og.x, og.y)
        f.powerTop = top
        f.track:ClearAllPoints()
        if Player.PowerOnMaterial(f.values) then

            -- On the material the strip's well is its own; the track shows only through the
            -- separator and under the mana.

            I.PaintPower()
            if on then Geometry.At(f.track, g.host, x, g.y + top, g.W, g.P - top, og.x, og.y) end
            f.track:SetShown(on and true or false)
        else
            Geometry.At(f.track, g.host, x, g.y, g.W, g.P, og.x, og.y)
            f.track:SetShown(f.px.power ~= false)
            if f.powerColors then
                Render.FillStops(f.power, f.powerColors.stops, f.powerColors.fillAlpha,
                    math.floor(top * Style.UNIT_POWER.split + 0.5), f.powerFile)
            end
        end
        if on and f.manaColors then
            local _, _, mana = Player.Nested(g.P)
            Render.FillStops(f.mana, f.manaColors.stops, f.manaColors.fillAlpha, math.floor(mana * Style.UNIT_POWER.split + 0.5),
                f.manaFile)
        end
    end

    local queueNames

    local function queueList()
        if queueNames then return queueNames end
        local list, complete = {}, true
        local get = C_Spell and C_Spell.GetSpellName
        for _, id in ipairs(Player.QUEUE_SPELLS[classToken() or ""] or {}) do
            local name = get and get(id)
            if type(name) == "string" and not secret(name) then list[#list + 1] = { id = id, name = name } else complete = false end
        end
        if complete and classToken() then queueNames = list end
        return list
    end

    -- The queued next-swing attack's spell id, or nil.
    function I.Queued()
        if fx then return nil end
        local current = C_Spell and C_Spell.IsCurrentSpell
        if type(current) ~= "function" then return nil end
        for _, q in ipairs(queueList()) do
            local on = current(q.name)
            if not secret(on) and on == true then return q.id end
        end
        return nil
    end

    -- The spell whose cost shows: the cast's own, else the queued attack. A secret spell id goes
    -- on whole and is tested only for its type.
    local function costSpell()
        local spell = f.cost.spell
        if secret(spell) or type(spell) == "number" then return spell end
        return I.Queued()
    end

    -- Shows the cost of spellID over the end of the power fill, or hides it.
    function I.Cost(spellID)
        if not (f and f.cost) then return end
        local c = f.cost
        if not (draws.cost and store().costPreview) then return ns.Passage.Frame(c.bar, false) end
        local kind = game("UnitPowerType", U)
        if secret(kind) then return ns.Passage.Frame(c.bar, false) end
        local cost
        if fx then cost = fx.SpellCost and fx.SpellCost() else cost = Player.SpellCost(spellID, kind) end
        if type(cost) == "nil" then return ns.Passage.Frame(c.bar, false) end
        c.bar:SetMinMaxValues(0, UnitPowerMax(U))
        c.bar:SetValue(cost)
        ns.Passage.Frame(c.bar, true)
    end

    -- The cast events (Daylight UI's UF.CreateCost as behavior): a cast's start holds its spell, only
    -- its own end clears it, and between casts the queued attack shows.
    local function onCost(e, castGUID, spellID)
        local c = f.cost
        if e == "UNIT_SPELLCAST_START" then
            c.spell, c.guid = spellID, castGUID
        elseif e ~= "ACTIONBAR_UPDATE_STATE" then
            local mine = secret(castGUID) or secret(c.guid) or type(c.guid) == "nil" or castGUID == c.guid
            if mine then c.spell, c.guid = nil, nil end
        end
        if not (draws.cost and store().costPreview) then return ns.Passage.Frame(c.bar, false) end
        I.Cost(costSpell())
    end

    function I.RegenOn()
        local class = classToken()
        if class then f.regen.class = class end
        return draws.regen == true and store().regenSweep == "on" and not Player.NO_MANA[f.regen.class or ""]
    end

    local function plainMana()
        local cur, max = UnitPower(U, MANA), UnitPowerMax(U, MANA)
        if not (plain(cur) and plain(max)) then return nil end
        return cur, max
    end

    local function onMana()
        local _, token = game("UnitPowerType", U)
        if not secret(token) then f.regen.onMana = token == "MANA" end
        return f.regen.onMana ~= false
    end

    local function armRegen(restart)
        local r = f.regen
        local on = (r.ends or r.ticking) and I.RegenOn() and onMana() and f.power:IsVisible()
        if not on then
            if r.holder:IsShown() then Daylight.Fade(r.holder, 0, "FAST") end
            return
        end
        if restart then r.holder:SetAlpha(0) end
        local E = rawget(_G, "Enum")
        r.timer:SetTimerDuration(r.ends and r.duration or r.tickDuration, E.StatusBarInterpolation.Immediate,
            E.StatusBarTimerDirection.ElapsedTime)
        if not r.holder:IsShown() then r.holder:Show() end
        Daylight.Fade(r.holder, 1, "FAST")
    end

    local startTick

    startTick = function(from)
        local r = f.regen
        local tick = r.tick
        if not (tick and store().regenTicks and I.RegenOn()) or r.ends then
            r.ticking = nil
            return
        end
        local cur, max = plainMana()
        if cur and cur >= max then
            r.ticking = nil
            return armRegen()
        end
        r.gen = r.gen + 1
        local gen, restart = r.gen, not r.ticking
        r.ticking = true
        r.tickDuration = r.tickDuration or C_DurationUtil.CreateDuration()
        r.tickDuration:SetTimeFromStart(from, tick)
        armRegen(restart)
        C_Timer.After(math.max(0, from + tick + Player.TICK.grace - GetTime()), function()
            if gen ~= r.gen then return end
            if plainMana() then
                r.ticking = nil
                armRegen()
            else
                startTick(from + tick)
            end
        end)
    end

    local function resumeTicks()
        local r = f.regen
        if not (r.tick and r.lastGain) then return false end
        local now = GetTime()
        startTick(r.lastGain + math.floor((now - r.lastGain) / r.tick) * r.tick)
        return r.ticking == true
    end

    -- A mana-costing cast ended: the five seconds start over.
    function I.RegenStart()
        local r = f.regen
        if not I.RegenOn() then return end
        r.gen = r.gen + 1
        local gen, now = r.gen, GetTime()
        local window = Style.POWER_SIGNALS.fiveSecond
        r.ends, r.ticking = now + window, nil
        r.duration = r.duration or C_DurationUtil.CreateDuration()
        r.duration:SetTimeFromStart(now, window)
        armRegen(true)
        C_Timer.After(window, function()
            if gen ~= r.gen then return end
            r.ends = nil
            if not (store().regenTicks and resumeTicks()) then armRegen() end
        end)
    end

    -- A plain mana rise is a gain; the gap between two gains in range is the tick.
    local function manaChanged()
        local r = f.regen
        local cur, max = plainMana()
        if not cur then return end
        local last = r.lastMana
        r.lastMana = cur
        if cur >= max then
            if r.ticking then
                r.gen, r.ticking = r.gen + 1, nil
                armRegen()
            end
            return
        end
        if not (last and cur > last) then return end
        local now = GetTime()
        if r.lastGain then
            local gap = now - r.lastGain
            if gap >= Player.TICK.lo and gap <= Player.TICK.hi then r.tick = gap end
        end
        r.lastGain = now
        if not r.ends and store().regenTicks and I.RegenOn() then startTick(now) end
    end

    -- Stops every run at once (turned off, the frame let go).
    function I.RegenStop()
        local r = f and f.regen
        if not r then return end
        r.gen, r.ends, r.ticking = r.gen + 1, nil, nil
        r.holder:SetAlpha(0)
        r.holder:Hide()
    end

    -- A cast's spell costs mana: a plain cost above 0, or any secret one.
    local function costsMana(spellID)
        if secret(spellID) then return false end
        local cost = Player.SpellCost(spellID, MANA)
        if type(cost) == "nil" then return false end
        return secret(cost) or (plain(cost) and cost > 0)
    end

    function I.RegenBusy()
        local r = f and f.regen
        return type(r) ~= "nil" and (type(r.ends) ~= "nil" or r.ticking == true)
    end

    -- == Status groups, combat and the PvP countdown (S2; unit contract 4.8; ledger 1.9ax, 1.9ay) ==
    --
    -- The left group in the portrait lane flush to its inner edge, the crown over the moon; the right
    -- group 2 px right of the frame, the skull over the sword or the COMBAT text, the countdown 3 px
    -- after the skull. States as Daylight UI reads them (UnitFrames.lua v2.8.2 UF.UpdateStatus,
    -- UF.UpdatePvPTimer, behavior); combat from the PLAYER_REGEN events. The icons take no mouse input.

    local function pvpTick()
        local s = f.status
        local left = s.pvpEnd and s.pvpEnd - GetTime()
        if not left or left <= 0 then
            s.pvpEnd = nil
            if s.ticker then
                s.ticker:Cancel()
                s.ticker = nil
            end
            ns.Passage.Frame(s.countdown, false)
            return
        end
        local n = math.floor(left)
        s.countdown:SetFormattedText("%02d:%02d", math.floor(n / 60), n % 60)
        ns.Passage.Frame(s.countdown, true)
        if not s.ticker then s.ticker = C_Timer.NewTicker(0.25, pvpTick) end
    end

    function I.PvPTimer()
        if not (f and f.status) then return end
        local s = f.status
        local left
        if s.pvpOn and not fx and plainFlag("IsPVPTimerRunning") then
            local v = game("GetPVPTimer")
            if plain(v) then left = v end
        end
        s.pvpEnd = (left and left > 0) and GetTime() + left / 1000 or nil
        pvpTick()
    end

    function I.PvPTicking() return type(f) ~= "nil" and type(f.status) ~= "nil" and type(f.status.ticker) ~= "nil" end

    local function gameFlag(name, ...)
        if fx then return fx[name] == true end
        return plainFlag(name, ...)
    end

    -- Whether the frame draws a fight: the player's own, or a fixture's. A Settings Preview draws its
    -- fixture's alone.
    local function inFight()
        return (fighting and not I.alone) or (fx and fx.combat == true) or false
    end

    I.InFight = inFight

    -- Whether the unit rests, as its settings show it.
    function I.Resting() return draws.resting and store().showResting and gameFlag("IsResting") or false end

    -- Each icon's state and the countdown.
    function I.Status()
        if not (f and f.status) then return end
        local s, st = f.status, store()
        local leader = gameFlag("UnitIsGroupLeader", U)
        local pvp = gameFlag("UnitIsPVP", U)
        local fight = inFight()
        s.shown.leader = st.showLeader and leader
        s.shown.rest = I.Resting() and not (f.arch == "v2" and st["eyes.on"] ~= false and st["rest.look"] == "zs" and not I.Rounded())
        s.shown.pvp = st.showPvP and pvp
        s.shown.combat = draws.combat and st.showThreat and fight
        s.pvpOn = (draws.pvpTimer and st.showPvP and pvp and not gameFlag("UnitIsPVPFreeForAll", U)) or false
        I.StatusTurned({ leader = leader, rest = gameFlag("IsResting"), pvp = pvp, combat = fight })
        if I.signals then I.signals.Moved() end
        I.PvPTimer()
        timing("Resting")
    end

    -- The spot of a portrait that shows beside the body (Portrait.lua P.Spot), or nil.
    function I.PortraitSpot()
        for _, p in ipairs(parts or I.Parts() or {}) do
            local spot = p.Spot and p.Spot()
            if spot then return spot end
        end
        return nil
    end

    -- Whether the unit's round portrait is on. It stands in for the eyes and the figure.
    function I.Rounded()
        for _, p in ipairs(parts or I.Parts() or {}) do
            if p.Rounded and p.Rounded() then return true end
        end
        return false
    end

    -- The icons, the countdown and the level go along with a portrait on a layer of its own (spot.over), and back.
    function I.Ride(spot)
        local to, s = spot and spot.over or f.text.layer, f.status
        if (f.rideOn or f.text.layer) == to then return end
        for _, t in pairs(s.icons) do t:SetParent(to) end
        s.countdown:SetParent(to)
        f.level:SetParent(to)
        f.rideOn = to
    end

    -- Whether the last status placement ran to its end. Every caller of I.PlaceStatus (the
    -- unit's events, a layout, the portrait) shares it, so a placement that raised or met a
    -- refused icon is made again by the next one that asks.
    function I.StatusWhole()
        return not (f and f.status and f.px) or f.statusWhole == true
    end

    -- Places the icons after the game's word on now, icon key -> on, was read. An icon whose word changed for the unit shown pops
    -- (Moves.Icon), but not a sample's. The rest mark also comes and goes as the combat mark takes its place.
    function I.StatusTurned(now)
        local s = f.status
        local was = s.was
        s.was = was or {}
        for key, on in pairs(now) do
            on = on == true
            s.turns[key] = not fx and type(was) == "table" and was[key] ~= on
            s.was[key] = on
        end
        s.turns.rest = s.turns.rest or s.turns.combat
        I.PlaceStatus()
        s.turns = {}
    end

    -- Places and shows the two groups from what shows (non-protected regions, in a fight too):
    -- on a portrait that shows beside the body, else in their own place. The level text goes
    -- with them. Returns whether every piece took its place (I.StatusWhole).
    function I.PlaceStatus()
        if not (f and f.status and f.px) then return true end
        f.statusWhole = false
        local s, st, g = f.status, store(), f.px
        local k = g.k
        local spot = I.PortraitSpot()
        I.Ride(spot)

        -- The level moves only when the portrait it rides on comes, goes or resizes; a layout
        -- places it otherwise (placeTexts). A level that fails is reported and placed again by
        -- the next call, and the icons still move.

        local levelOk = true
        if f.levelOn ~= (spot and spot.box or false) or (spot and f.levelSize ~= spot.size) then
            levelOk = Daylight.Run(I.PlaceLevel, spot) == true
        end
        if spot then
            f.statusWhole = statusOnPortrait(spot, s, st, k, D) and levelOk
            return f.statusWhole
        end
        local whole = levelOk
        local n = authored(numberOf(D, st, "iconSize"), k)
        local gap = authored(Style.STATUS.gap, k)
        local og = f.origin
        local function at(t, x, y, w, h)
            t:ClearAllPoints()
            Geometry.At(t, f.frame, x, y, w, h, og.x, og.y)
        end
        local function icon(t, key)
            if Render.SetStatusIcon(t, key, n) ~= false then return true end
            whole = false
            return false
        end
        local lx, ly = math.floor(numberOf(D, st, "leftX") * k + 0.5), -math.floor(numberOf(D, st, "leftY") * k + 0.5)
        local rx, ry = math.floor(numberOf(D, st, "rightX") * k + 0.5), -math.floor(numberOf(D, st, "rightY") * k + 0.5)

        -- A mirrored body mirrors the groups: the leader's outside its right end, the PvP flag's
        -- outside its left end. Both stand from the body's top down, clear of the rails above it.

        local mir = mirrored()
        local leftAt, rightAt = -gap - n, g.W + gap
        if mir then leftAt, rightAt = rightAt, leftAt end
        local y = 0
        for _, key in ipairs({ "leader", "rest" }) do
            local t = s.icons[key]
            if s.shown[key] then
                if icon(t, key) then
                    at(t, leftAt + lx, y + ly, n, n)
                    ns.Moves.Icon(t, key, true, s.turns[key])
                end
                y = y + n + gap
            else
                ns.Moves.Icon(t, key, false, s.turns[key])
            end
        end
        y = 0
        local x = rightAt + rx
        local skull = s.icons.pvp
        if s.shown.pvp then
            if icon(skull, "pvp") then
                at(skull, x, y + ry, n, n)
                ns.Moves.Icon(skull, "pvp", true, s.turns.pvp)
            end
            local size = authored(Style.STATUS.countdownSize, k)
            local base = y + math.floor((n - size) / 2) + size
            local fs = s.countdown
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", f.text.layer, "TOPLEFT", Geometry.Px(f.frame, x + n + authored(Style.STATUS.countdownGap, k) - og.x),
                -Geometry.Px(f.frame, base + ry - Style.UNIT.ascent * size - og.y))
            y = y + n + gap
        else
            ns.Moves.Icon(skull, "pvp", false, s.turns.pvp)
            ns.Passage.Frame(s.countdown, false)
        end
        local text = combatText(st)
        local sword = s.icons.combat
        local fighting = s.shown.combat and true or false
        ns.Moves.Icon(sword, "combat", fighting and not text, s.turns.combat)
        ns.Passage.Frame(s.combatBar, fighting and text and true or false)
        ns.Passage.Frame(s.combatText, fighting and text and true or false)
        if s.shown.combat and not text then
            if icon(sword, "combat") then at(sword, x, y + ry, n, n) end
        elseif s.shown.combat then
            local S = Style.STATUS
            at(s.combatBar, x, y + ry, authored(S.combatBar, k), n)
            local size = authored(S.combatSize, k)
            local base = y + math.floor((n - size) / 2) + size
            s.combatText:ClearAllPoints()
            s.combatText:SetPoint("TOPLEFT", f.text.layer, "TOPLEFT",
                Geometry.Px(f.frame, x + authored(S.combatBar + S.combatGap, k) - og.x),
                -Geometry.Px(f.frame, base + ry - Style.UNIT.ascent * size - og.y))
        end
        f.statusWhole = whole
        return whole
    end

    -- The status pieces' fonts and colors (the General font roles, ledger 1.9ay; brief (ii)).
    local function styleStatus()
        local s, k = f.status, f.px.k
        local S = Style.STATUS
        local red = S.red
        Render.Font(s.countdown, Style.TYPE.numbers.font, authored(S.countdownSize, k))
        Render.Font(s.combatText, Style.TYPE.body.font, authored(S.combatSize, k))
        Render.TextColor(s.countdown, red)
        Render.TextColor(s.combatText, red)
        Render.Paint(s.combatBar, red, 1)
        s.combatText:SetText(Daylight.Text("COMBAT") or "COMBAT")
    end

    function I.Fighting()
        if f and f.status then
            f.status.shown.combat = draws.combat and store().showThreat and inFight()
            I.StatusTurned({ combat = inFight() })
        end
        if f then timing("Fighting") end
    end

    -- == Level and extra texts (P4; ledger 1.9au item 2, 1.9az item 6) ==

    -- The level's color (Daylight UI's UF.PaintLevel for the player, UnitFrames.lua v2.8.2, reused
    -- under ledger 1.9bk): custom, the class text color eased by Style.LEVEL.lift, else Daylight
    -- UI's self color (INK.VALUE; its theme shift is not followed, docs/specs/player-parity.md 4.5).
    function I.LevelColor(st)
        local mode = st.levelColor
        if mode == "custom" and type(st.levelCustom) == "table" then return st.levelCustom end
        if mode == "class" then
            local token = classToken()
            if token then return Style.Lift(Style.ClassColor(token), Style.LEVEL.lift) end
            local hid = I.HiddenClass()
            if hid then return hid end
        end

        -- Another unit's level shows how hard it is for the player, as on its nameplate (Style.LevelTone);
        -- a secret level asks by the unit alone, and a sealed preview by its fixture's level alone.
        -- A group member's hidden level is no skull, so it is not red.

        if mode == "difficulty" and not D.player then
            local level = game("UnitLevel", U)
            level = plain(level) and level or nil
            local c = Style.LevelTone(not D.member and level or nil, Daylight.LevelColor(not (fx and o.sealed) and U or nil, level))
            if c then return c end
        end
        return levelInk()
    end

    -- The level box's color on the name tag, from its own { color, alpha }: another unit's shows how
    -- hard it is and a level color the player picked shows as picked, until the box has its own.
    function I.LevelBox(st, box)
        if touched(st, RAIL .. "box.color") then return box end
        if D.player and st.levelColor == "difficulty" then return box end
        return { color = I.LevelColor(st), alpha = box.alpha }
    end

    -- The level's own color on the tag: ink over its box; with the box off the text shows what the box would.
    function I.LevelInk(st)
        if st[RAIL .. "box.on"] ~= false and st[RAIL .. "box.alpha"] > 0 or D.player and st.levelColor == "difficulty" then return Style.IDENTITY_RAIL.ink end
        return I.LevelColor(st)
    end

    -- The level text, and the rail's level and name with it (I.Rail). While the rail is on it
    -- carries the level, so the level text is not drawn.
    function I.Level()
        if not (f and f.level) then return end
        I.Rail()
        local fs, st = f.level, store()
        if not st.showLevel or Player.RailDrawn(st) then return fs:Hide() end
        local level = game("UnitLevel", U)
        if type(level) == "nil" then return fs:Hide() end
        if secret(level) then
            fs:SetFormattedText("%d", level)
        elseif level < 1 then
            fs:SetText("??")
        else
            fs:SetFormattedText("%d", level)
        end
        Render.TextColor(fs, I.LevelColor(st), st["level.alpha"])
        fs:Show()
    end

    -- An extra text's parts (Daylight UI's Texts.lua v2.8.2 kinds, reused under ledger 1.9bk):
    -- each returns a color, a format and its values (whole, maybe secret), or nil when there is
    -- nothing to show.
    local PART = {}
    function PART.health(t)
        local state = I.State()
        if state then
            if t.wants.status then return nil end
            return Style.Ink("LABEL"), "%s", Daylight.Text(STATE_WORD[state])
        end
        return Style.Ink("VALUE"), I.HealthFormat(t.healthFormat, true)
    end
    function PART.power(t)
        local _, _, kind = I.Resource()
        return Style.Ink("VALUE"), I.PowerFormat(t.powerFormat, kind)
    end
    function PART.name()
        local name = I.UnitName()
        if type(name) == "nil" then return nil end
        return Style.Ink("VALUE"), "%s", name
    end
    function PART.class()
        local name, token = unitClass()
        if type(name) == "nil" then return nil end
        local c = Style.Ink("VALUE")
        if not secret(token) and type(token) == "string" then c = Style.ClassTextColor(token) or c end
        return I.HiddenClass() or c, "%s", name
    end
    function PART.level()
        local level = game("UnitLevel", U)
        if type(level) == "nil" then return nil end
        if secret(level) then return Style.Ink("VALUE"), "%d", level end
        if level < 1 then return Style.Ink("VALUE"), "%s", "??" end
        return levelInk(), "%d", level
    end
    function PART.status()
        local state = I.State()
        if state then return Style.Ink("LABEL"), "%s", Daylight.Text(STATE_WORD[state]) end
        if gameFlag("UnitIsAFK", U) then return Style.Ink("LABEL"), "%s", Daylight.Text("AFK") end
        if gameFlag("UnitIsDND", U) then return Style.Ink("LABEL"), "%s", Daylight.Text("DND") end
        return nil
    end
    function PART.group()
        local index = game("UnitInRaid", U)
        if not plain(index) or type(rawget(_G, "GetRaidRosterInfo")) ~= "function" then return nil end
        local _, _, group = GetRaidRosterInfo(index)
        if not plain(group) then return nil end
        return Style.Ink("LABEL"), "G%d", group
    end
    function PART.guild()
        local guild = game("GetGuildInfo", U)
        if type(guild) == "nil" then return nil end
        return Style.Ink("LABEL"), "<%s>", guild
    end

    local function slotOf(st, slot)
        local t = {}
        for _, field in ipairs({ "show", "kind", "kind2", "kind3", "healthFormat", "powerFormat", "sep" }) do
            t[field] = st[slot .. "." .. field]
        end
        t.kinds, t.wants = {}, {}
        for _, field in ipairs({ "kind", "kind2", "kind3" }) do
            local kind = t[field]
            if PART[kind] then
                t.kinds[#t.kinds + 1] = kind
                t.wants[kind] = true
            end
        end
        return t
    end

    -- Writes one extra text: a single part in its own color, several joined by the separator, each
    -- in its color, every value passed whole to SetFormattedText (Daylight UI's compose, reused
    -- under ledger 1.9bk). A custom color paints the whole text.
    local function writeText(fs, t, ink, alpha)
        local fmts, cols, args = {}, {}, {}
        for _, kind in ipairs(t.kinds) do
            local c, fmt, a, b = PART[kind](t)
            if fmt then
                fmts[#fmts + 1], cols[#cols + 1] = fmt, c
                if type(a) ~= "nil" then args[#args + 1] = a end
                if type(b) ~= "nil" then args[#args + 1] = b end
            end
        end
        if #fmts == 0 then return fs:SetText("") end
        local line
        if #fmts == 1 then
            line = fmts[1]
            Render.TextColor(fs, ink or cols[1], alpha)
        else
            if not ink then
                for i = 1, #fmts do fmts[i] = Style.TextCode(cols[i], fmts[i]) end
            end
            line = table.concat(fmts, Player.SEPS[t.sep] or Player.SEPS.space)
            Render.TextColor(fs, ink or Style.Ink("VALUE"), alpha)
        end
        fs:SetFormattedText(line, unpack(args))
    end

    function I.Texts()
        if not (f and f.extra) then return end
        local st = store()
        for i, slot in ipairs(Player.TEXT_SLOTS) do
            -- A hidden slot reads nothing more.
            local fs, t = f.extra[i], st[slot .. ".show"] and slotOf(st, slot)
            if t and #t.kinds > 0 then
                local ink = st[slot .. ".source"] ~= "neutral" and f.colors and f.colors.texts[slot] or nil
                writeText(fs, t, ink, st[slot .. ".alpha"])
                fs:Show()
            else
                fs:Hide()
            end
        end
    end

    -- == The V2 material (docs/tasks/player-v2-health-plan.md) ==
    --
    -- f.arch is the body drawn now: "v2" or "porcelain", set when the frame is laid out
    -- (applyBody). Health, the ghost, the flash and the paint read it, never the stored choice, so
    -- a change asked for in a fight waits for the layout with the drawn body whole.

    -- The material on the health bar, made on first use.
    local function material()
        local m = f.health.material
        if not m then
            m = Render.Material(f.health, { id = I.key .. ":material" })
            m.underLevel = Player.BODY_UNDER
        end
        return m
    end

    -- Ends any flash at once.
    local function flashOff()
        local m = f.health and f.health.material
        if m then Render.MaterialFlashStop(m) end
    end

    -- By health value under V2: the fill and glow take the base curve's answer, flat.
    local function paintFlat()
        local c, m = f.colors, f.health.material
        local cv = c and c.stops and curves.value
        if not (m and cv) then return end
        local col = healthColor(cv.base)
        if col then Render.MaterialFlat(m, col, c.baseAlpha) end
    end

    -- Paints the material from the last resolved values and the flash, and shows its fill unless
    -- the player is lifeless or the body's opacity is 0. The material repaints only what changed.
    local function paintMaterial()
        local v = f.values
        local _, raw = unitClass()
        local hid = secret(raw) and I.HiddenClass() or nil
        local lost = secret(raw) and not hid
        local token
        if not secret(raw) and type(raw) == "string" then token = raw end
        local fm = f.health and f.health.material
        local running = fm and fm.flash and fm.flash.kind
        if running and not Style.MaterialFlashOn(v.mat, running) then flashOff() end
        local r = Player.MaterialValues(v, token, lost, bodyPair(token))
        if D.mirror then r.side, r.fillFrom = "right", "right" end
        if D.fill then r.fillFrom = D.fill() end
        if D.material then D.material(r, store(), hid or token, f.memberState, f.lifeless, f) end
        if f.px then r.w, r.h, r.scale = f.px.W, f.px.H, f.px.k / REF end
        f.material = r
        r.ghostOn = I.GhostOut(f.health)

        -- The rails take their edge from these values in the same pass.

        I.Rail()
        local m = material()
        Render.MaterialPaint(m, r)
        I.Segments()
        if v.mat.mode == "value" then paintFlat() end
        local _, lifeless = I.State()
        Render.FillShown(f.health, not lifeless and (r.alpha or 1) > 0)
    end

    -- == The power strip on the material (Study 030; docs/tasks/p1-power.yaml) ==

    -- A ghost that is not the material's own wears the strip's angles once the strip has a
    -- material, so it never shows past an angled end.
    function I.MaskGhost(g)
        local m = g.bar.material
        if g.own or g.masked or not m then return end
        Render.MaterialWear(m, g.tex)
        Render.MaterialWear(m, g.lift)
        g.masked = true
    end

    -- The cost preview and the regeneration sweep and its mark draw over the strip too, from
    -- their own holder frames. Unmasked, either shows past an angled end as a plain rectangle, so
    -- each wears the strip's angles once, as a ghost of another material does.
    function I.MaskCost()
        local m = f.power.material
        if f.cost.masked or not m then return end
        Render.MaterialWear(m, f.cost.bar:GetStatusBarTexture())
        Render.MaterialWear(m, f.cost.edge)
        f.cost.masked = true
    end

    function I.MaskRegen()
        local m = f.power.material
        if f.regen.masked or not m then return end
        Render.MaterialWear(m, f.regen.timer:GetStatusBarTexture())
        Render.MaterialWear(m, f.regen.mark)
        f.regen.masked = true
    end

    -- The strip's material, made on first use.
    function I.PowerMaterial()
        return f.power.material or Render.Material(f.power, { id = I.key .. ":powerMaterial" })
    end

    -- Paints the strip from the last resolved values (I.Colors) at its laid-out size: the bar's
    -- width and the part above the nested mana. The material is made on first use and repaints
    -- only what changed.
    function I.PaintPower()
        local v, res, g = f.values, f.resource or {}, f.pg
        if not Player.PowerOnMaterial(v) then return end

        -- A hidden strip puts its bloom and shadow away too; they stand outside the bar.

        if f.px and f.px.power == false then
            I.PowerAway()
            return
        end
        local o = g and { scale = g.k / REF, w = g.W, h = f.powerTop or g.P } or nil
        local r = Player.PowerValues(v, res.token, res.bytes, I.ClassPaint(), o)
        if f.memberState then r.alpha = r.alpha * store()["state.fillAlpha"] end
        local inset = Player.PowerInset(v, r)

        -- The face's switch counts with the values, so turning it off paints the fill again.

        r.inset = inset and inset.face and 1 or 0
        if D.mirror then r.side, r.fillFrom = "right", "right" end
        if D.fill then r.fillFrom = D.fill() end
        f.powerMat, f.powerInset = r, inset
        r.ghostOn = I.GhostOut(f.power)
        local m = I.PowerMaterial()
        m.underLevel = not f.docked and Player.BODY_UNDER or nil
        for _, gh in pairs(f.power.ghosts or {}) do I.MaskGhost(gh) end
        I.MaskCost()
        I.MaskRegen()
        Render.MaterialPaint(m, r)
        Render.MaterialInset(m, inset)
    end

    -- Puts the strip's material and its inset pieces away.
    function I.PowerAway()
        local m = f.power.material
        f.powerInset = nil
        if not m then return end
        Render.MaterialInset(m, nil)
        Render.MaterialAway(m)
    end

    -- A wound or heal on the player (UNIT_COMBAT; the amount is never read) flashes the V2 border:
    -- its own layer over the border at rest, fading over border.hitFade or border.healFade (read
    -- at each flash). Damage flash switches the hit, Healing flash the heal. Hit shows over heal:
    -- a hit takes over a heal's fade, and a heal while a hit fades is dropped.
    function I.Flash(action)
        if not (f and f.values) or secret(action) or f.arch ~= "v2" then return end
        local kind = action == "WOUND" and "hit" or action == "HEAL" and "heal" or nil
        local m = f.health.material
        if not (kind and m) or not Style.MaterialFlashOn(f.values.mat, kind) then return end
        if kind == "heal" and m.flash.kind == "hit" then return end
        Render.MaterialFlash(m, kind, Player.MaterialFlash(f.values, kind))
    end

    -- Frame levels over the health bar L (unit contract 5.1). Porcelain: predictions L + 2, the
    -- overshield L + 3, text L + 4. V2 puts its clip, overlay and flash at L + 1 to L + 3
    -- (Render.MATERIAL_LEVELS), so the predictions, overshield and text sit two higher. The
    -- rail stands between the body's border and its texts (Player.RAIL_DEPTH).
    local function levels()
        local L = f.health:GetFrameLevel()
        local up = f.arch == "v2" and Render.MATERIAL_LEVELS.flash - 1 or 0
        local p = f.predict
        for _, s in ipairs({ p.heals, p.others, p.absorbs, p.healAbsorbs }) do s:SetFrameLevel(L + 2 + up) end
        p.over:SetFrameLevel(L + 3 + up)
        local k = p.lookParts
        if k then
            for _, s in ipairs({ k.fit, k.fitOther, k.spillGate, k.lineGate, k.glowGate }) do s:SetFrameLevel(L + 2 + up) end
        end
        f.text.layer:SetFrameLevel(L + 4 + up)
        for _, name in ipairs(Player.BAR_TEXTS) do Render.TextSplitLevel(f.text[name], L + 4 + up) end
        Render.IdentityRailLevel(f.rail, L - Player.RAIL_DEPTH)
    end

    -- Makes arch the body drawn. The leaving body's flash and health ghost end (its wait, drain
    -- and fade with it), and the material is put away for Porcelain. Each body's parts are made
    -- once and kept; the paint that follows (I.Colors) draws the body taking over.
    local function applyBody(arch)
        if f.arch == arch then return end
        f.arch = arch
        flashOff()
        local g = f.health.ghost
        if g then
            retireGhost(g)
            f.health.ghost = nil
        end
        if arch ~= "v2" and f.health.material then Render.MaterialAway(f.health.material) end
        I.Segments()
    end

    -- == Colors ==

    -- Inks one text from the resolved colors c and values v.
    function I.TextInk(name, st, c, v, token, arch)
        local ink, from, split = c.texts[name], nil, false
        local past = Player.SolidInk(name, token)
        local src = st[name .. ".source"]
        local fades = ON_BAR[name] or (name == "powerText" and I.powerFades)
        if name == "percent" and f.memberState then
            ink = st["state.color"]
        elseif name == "percent" and f.percentContrast then
            ink = percentInk()
        elseif name == "percent" and f.percentSplit then
            past, split = ink, Player.TextDrawn(st, name)
            ink = f.percentSplit
        elseif arch == "v2" and fades and src == "class" then
            from, ink = Player.TextPair(st, name, v, token, bodyPair(token))
        elseif arch == "v2" and ON_BAR[name] and src ~= "custom" then
            if src == "classdark" then
                ink = Player.DarkInk(st, name, v, token, bodyPair(token), not token and I.ClassLost())
                split = Player.TextDrawn(st, name)
            else
                ink = Player.SolidInk(name, token)
            end
        elseif arch == "v2" and name == "powerText" and src == "neutral" then
            ink = Player.SolidInk(name, token)
        end
        local t, alpha = f.text[name], st[name .. ".alpha"]
        Render.TextColor(t, ink, alpha)
        if name == "percent" and D.lowHealthWarn then f.percentInk, curves.lowHealth = { ink = ink, from = from }, nil end

        if fades then Render.TextGradient(t, from, ink, alpha) end

        -- A bar text's shadow follows its source (Player.FOLLOW), so a new source swaps it with
        -- the ink, in a fight too.

        -- Class (dark) splits at the fill edge: dark over the fill, cream (its Solid default)
        -- everywhere else (docs/tasks/text-split.yaml).

        if ON_BAR[name] then
            if split and not Render.TextSplitOn(t) then I.SplitReach(name) end
            Render.TextSplit(t, split and f.health or nil, past, alpha)
            local was = f.inkSource or {}
            f.inkSource = was
            if was[name] ~= src then
                was[name] = src
                Render.Shadow(t, Player.TextShadow(st, name))
            end
        end
    end

    -- Whether a member's percent takes the contrast ink, for the class token as read now. A
    -- hidden class cannot say, so its percent is split at the fill's edge, dark over the fill.
    function I.PercentContrast(st, token)
        local contrast = D.member and st.percentContrast
        f.percentContrast = contrast and contrast.darkClasses[token] and contrast
        local hid = contrast and not token and I.HiddenClass()
        f.percentSplit = hid and Style.DarkInk(hid) or nil
        if f.percentContrast and not curves.percent then
            -- Step includes its lower bound. Start just above 85% so exactly 85% stays light.
            local at = contrast.darkAbove / 100 + 1e-7
            curves.percent = colorCurve({ { 0, contrast.ink }, { at, contrast.darkInk } }, true)
        end
    end

    -- Resolves and applies every color: the body, the power bar's stops and the text.
    function I.Colors()
        if not f then return end
        local st = store()
        local v = Player.Values(st)
        if D.member then v.underline = st.underline end

        -- The body drawn, not the one asked for, until the layout applies it. Under V2 the fill's
        -- mode decides color by health; the Porcelain health color does not apply.

        local arch = f.arch or "porcelain"
        v.architecture = arch
        if arch == "v2" then v.source = v.mat.mode == "value" and "value" or "neutral" end
        local token = classToken()
        local class = I.ClassColor(token)
        local c = Style.PlayerColors(v, class, Style.Whole(class) and class
            or token and Style.ClassTextColor(token) or Style.PANEL.text)
        local S, found, kind, ptoken = I.Resource()
        local pc = Style.PlayerPowerColors(v.power, S, class)
        f.values, f.colors, f.powerColors = v, c, pc
        f.resource = { bytes = S, found = found, kind = kind, token = ptoken }
        local health, power = f.health, f.power
        local M = ns.Media
        if arch == "v2" then
            Render.FillUnder(health, nil)
            Render.FillOver(health, nil)
            valueCurves(c)
            paintMaterial()
        else
            if health.material then Render.MaterialAway(health.material) end
            local material = v.material
            Render.BarFiles(health, M.BarFile(material), backFile(M, v.missingTexture))
            local fieldAlpha = material == "Flat" and 0 or c.fieldAlpha
            Render.BarColors(health, c.field, c.missing, c.missingAlpha, nil, fieldAlpha)
            Render.FillUnder(health, c.base, c.baseAlpha)
            Render.FillOver(health, c.tint, c.tintAlpha)
            valueCurves(c)
            if c.stops then
                c.fieldAlpha = fieldAlpha
                paintValue()
            end
        end
        f.powerFile = M.BarFile(v.power.texture or "Flat")

        -- The nested mana wears the texture of the strip it is in.

        f.manaFile = Player.PowerOnMaterial(v) and M.BarFile(v.powerMat.fillTexture) or f.powerFile
        if Player.PowerOnMaterial(v) then
            local p = power.onFill
            if p and p.stopsTop then
                p.stopsTop:Hide()
                p.stopsLow:Hide()
            end
            power.stopsOn = false
            I.PaintPower()
        else
            if power.material then
                I.PowerAway()
                Render.FillShown(power, true)
            end
            f.powerMat = nil
            Render.BarFiles(power, M.WHITE, backFile(M, v.power.trackTexture))
            Render.BarColors(power, pc.track, pc.track, pc.trackAlpha)
            Render.FillStops(power, pc.stops, pc.fillAlpha, f.pg and math.floor(f.pg.P * Style.UNIT_POWER.split + 0.5) or 0,
                f.powerFile)
        end

        -- The cost and regeneration marks sit over the material's rim and grain, under the text.

        local over = power:GetFrameLevel() + (Player.PowerOnMaterial(v) and Render.MATERIAL_LEVELS.flash or 2)
        f.cost.holder:SetFrameLevel(over)
        f.regen.holder:SetFrameLevel(over)

        -- The nested mana takes the power bar's construction from the game's mana color (ledger
        -- 1.9ay item 3); the region's track shows through the separator.

        local manaValues = {}
        for k2, x in pairs(v.power) do manaValues[k2] = x end
        manaValues.source = "power"
        manaValues.alpha = v.manaAlpha
        f.manaColors = Style.PlayerPowerColors(manaValues, (Player.ResourceBytes("MANA", MANA)), class)
        Render.BarColors(f.mana, f.manaColors.track, f.manaColors.track, f.manaColors.trackAlpha)
        Render.Paint(f.track, pc.track, pc.trackAlpha)
        local PS = Style.POWER_SIGNALS
        Render.Wear(f.cost.bar, PS.costBand, PS.costBandAlpha)
        Render.Paint(f.cost.edge, PS.costEdge, PS.costEdgeAlpha)
        Render.Wear(f.regen.timer, PS.regen, 0)
        Render.Paint(f.regen.mark, PS.regen, PS.regenAlpha)
        -- Under V2 a bar text is Solid (its default, or its own color) or Gradient ("class": the
        -- string in the end color under its twin in the start color). Any other stored source
        -- reads as Solid at the default. The color's alpha is overwritten, so the health texts'
        -- opacity follows (I.HealthAlphas).

        I.PercentContrast(st, token)
        for _, name in ipairs({ "name", "amount", "percent", "powerText", "classLabel" }) do
            I.TextInk(name, st, c, v, token, arch)
        end
        if f.text.caption then Render.TextColor(f.text.caption, st["caption.color"], st["caption.alpha"]) end
        if D.poll then f.pairKey = I.PairKey() end
        I.TextSpans()
        I.HealthAlphas()
        I.PowerAlpha(st, kind)
        ghostColors()
        if f.px then
            I.Split()
            f.list = Player.DrawList(f.px, c, pc, I.key, v)
            Render.Execute(f.view, f.list, f.origin)
            if f.powerView then Render.Execute(f.powerView, f.list, f.pg and f.pg.og) end
            styleStatus()
        end
        I.Level()
        I.Texts()

        -- Parts that take the body's pair (the portrait's class or reaction edge) follow it.

        timing("Colors")
    end

    -- A member's state reaches only the material, the strip's opacity, the percent's ink and
    -- opacity and the ghosts that take their colors. The rest of I.Colors stays as it was. The
    -- percent's contrast follows the class as read now, which a state change can reveal.
    function I.StateColors()
        if not (f.values and f.colors) or f.arch ~= "v2" then return I.Colors() end
        paintMaterial()
        I.PaintPower()
        local st, token = store(), classToken()
        I.PercentContrast(st, token)
        I.TextInk("percent", st, f.colors, f.values, token, f.arch)
        I.HealthAlphas()
        ghostColors()
    end

    -- == Values ==

    -- A member's highest threat on any enemy. Only a plain tanking status
    -- can light the outline. Losing that information clears the old cue.
    function I.Threat()
        local a = f and f.aggro
        if not a then return end
        -- The stroke is drawn when a level first shows after a layout or a change of its look
        -- (f.aggroFresh), and again when the level changes.

        if D.threat == "mob" then
            local st = store()
            local level, flag, pct = mobThreat(game, U, st, fx)
            if I.signals then I.signals.Threat(level, pct) end
            local want = level or (type(flag) ~= "nil" and "aggro") or nil
            if want and D.aggro and (not f.aggroFresh or want ~= f.aggroLevel) then
                f.aggroLevel, f.aggroFresh = want, true
                D.aggro(f, st, want)
            end
            if type(flag) ~= "nil" then
                a.layer:Show()
                if not Daylight.Guarded(a.layer.SetAlphaFromBoolean, a.layer, flag, 1, 0) then a.layer:Hide() end
                return
            end
            a.layer:SetAlpha(1)
            ns.Passage.Frame(a.layer, type(level) ~= "nil")
            return
        end
        local on = false
        if U and not f.memberState and a.strokes and #a.strokes > 0 then
            local status = game("UnitThreatSituation", U)
            on = plain(status) and (status == 2 or status == 3)
        end
        ns.Passage.Frame(a.layer, on)
    end

    local placePercent

    -- The health percent 0..100 for "%.0f" (the game's ScaleTo100 curve), or nil when it cannot
    -- be had without arithmetic on a secret.
    local function percent()
        local p = healthPercent()
        if type(p) ~= "nil" then return p end
        local h, m = game("UnitHealth", U), game("UnitHealthMax", U)
        if plain(h) and plain(m) and m > 0 then return h / m * 100 end
        return nil
    end

    -- Keeps a member's new state and lays its word out; true when it changed. The caller repaints.
    function I.TakeState(state, lifeless)
        if not (D.member and (state ~= f.memberState or (state and lifeless ~= f.lifeless))) then return false end
        f.memberState, f.lifeless = state, lifeless
        local st = store()
        placePercent(st, f.px, TV)
        -- The name moves only when the state layout puts it elsewhere.
        if type(st["state.y"]) == "number" and (st["state.nameY"] ~= st["name.y"] or st["state.name"] == false) then
            I.PlaceName(st, f.px, TV)
            f.text.name:SetShown(I.NameShown(st))
        end
        showPrediction()
        if f.predict.lookW then layLook(f.predict.lookW) end
        return true
    end

    -- Health: the bar, the state, the amount and the percent. A lifeless player shows no fill and
    -- the state word where the amount sits (unit contract 5.3; brief (e)). hit: UNIT_HEALTH, the
    -- only update that starts the ghost's wait; the predictions follow every change.
    function I.Health(hit)
        if not f or (D.member and not U) then return end
        local health, t, st = f.health, f.text, store()
        local state, lifeless = I.State()
        -- Health, flags or connection can be the only event on a transition.
        -- Change the artwork once, including when a ghost goes offline or a
        -- feigning hunter really dies without a change of word.
        if I.TakeState(state, lifeless) then
            I.StateColors()
            I.Threat()
            I.Range()
            timing("MemberState")
        end
        local max = UnitHealthMax(U)
        local v2 = f.arch == "v2"
        if v2 then
            local v = lifeless and 0 or UnitHealth(U)
            Render.MaterialValue(material(), 0, max, v)
            ghostRange(health, max)
            if hit then fadeState.healthAt = GetTime() end
            if hit then ghostHit(health, v) else ghostTrack(health, v) end
            local r = f.material
            Render.FillShown(health, not lifeless and (not r or (r.alpha or 1) > 0))
            if f.values and f.values.source == "value" then paintFlat() end
        else
            health:SetMinMaxValues(0, max)
            ghostRange(health, max)
            local v = lifeless and 0 or UnitHealth(U)
            health:SetValue(v)
            if hit then fadeState.healthAt = GetTime() end
            if hit then ghostHit(health, v) else ghostTrack(health, v) end
            Render.FillShown(health, not lifeless)
            paintValue()
        end
        I.Predict()
        if I.signals then I.signals.Health() end
        I.Texts()

        -- The Target and group members use the percent's place for the state word.

        if D.ownAmount then t.amount:SetShown(st.showAmount == true and not state) end
        if state and D.ownAmount then
            t.percent:SetText(Daylight.Text(STATE_WORD[state]))
            t.percent:SetAlpha(D.member and st["state.alpha"] or 1)
            t.percent:Show()
            return
        end
        if state then
            t.amount:SetText(Daylight.Text(STATE_WORD[state]))
            t.amount:SetAlpha(1)
            t.percent:Hide()
            return
        end
        -- A Gradient amount fades over its widest form, which follows maximum health.

        if f.arch == "v2" and st["amount.source"] == "class" then I.TextSpans() end
        t.amount:SetFormattedText(I.HealthFormat(st.healthText, st.percentSign))
        I.RailMax()
        I.NameRoom()
        if t.classLabel:IsShown() then I.ClassLabel() end
        I.HealthAlphas()
        if not st.showPercent then return t.percent:Hide() end

        -- A description that writes Daylight UI's health text in the percent's place (D.healthText)
        -- writes its other formats there whole.

        if D.healthText and st.healthText ~= "percent" then
            t.percent:SetFormattedText(I.HealthFormat(st.healthText, st.percentSign))
            return t.percent:Show()
        end
        local p = percent()
        if type(p) == "nil" then return t.percent:Hide() end
        if f.percentContrast then Render.TextColor(t.percent, percentInk(p), st["percent.alpha"]) end
        if D.lowHealthWarn then
            -- The game's own curve colors the percent even where its value is hidden. Without one (no C_CurveUtil) only a
            -- plain percent can be told low. Over the line the percent wears its own ink, a gradient's both ends.
            local ink, from = f.percentInk.ink, f.percentInk.from
            local ends = curves.lowHealth
            if not ends then
                local low, at = st["percent.lowColor"], st["percent.lowAt"] / 100 + 1e-7
                ends = { ink = colorCurve({ { 0, low }, { at, ink } }, true), from = from and colorCurve({ { 0, low }, { at, from } }, true) }
                curves.lowHealth = ends
            end
            local col, first = healthColor(ends.ink), healthColor(ends.from)
            if not col and plain(p) then
                local low = p <= st["percent.lowAt"] and st["percent.lowColor"]
                col, first = low or ink, not low and from or nil
            end
            if col then
                Render.TextColor(t.percent, col, st["percent.alpha"])
                Render.TextGradient(t.percent, first, col, st["percent.alpha"])
            end
        end
        t.percent:SetFormattedText(st.percentSign and "%.0f%%" or "%.0f", p)
        t.percent:Show()
    end

    -- The amount's and the percent's opacity. The client keeps one alpha per text, its color's
    -- and SetAlpha's, the later winning, so this runs after every ink they take: a state word
    -- at full, hidden at full health when asked, else each one's setting.
    function I.HealthAlphas()
        if not f then return end
        local st, t = store(), f.text
        if I.State() then
            t.amount:SetAlpha(1)
            if D.ownAmount then t.percent:SetAlpha(D.member and st["state.alpha"] or 1) end
            return
        end
        if st.hideFullHealth or st.healthText == "missing" then
            hideAtFull(t.amount)
        else
            t.amount:SetAlpha(st["amount.alpha"])
        end
        -- Daylight UI's missing health hides at full health wherever it is written (Health.Write):
        -- here the percent's place carries it (D.healthText).

        if st.hideFullHealth or (D.healthText and st.healthText == "missing") then
            hideAtFull(t.percent, nil, nil, st["percent.alpha"])
        else
            t.percent:SetAlpha(st["percent.alpha"])
        end
    end

    -- Power: the bar, its ghost, the nested mana and the value text, in the active resource. hit:
    -- UNIT_POWER_FREQUENT, the update that starts the ghost's wait.
    function I.Power(hit)
        if not f then return end
        local st = store()
        local _, _, kind, token = I.Resource()
        local power = f.power
        local max = UnitPowerMax(U, kind)
        power:SetMinMaxValues(0, max)
        ghostRange(power, max, true)
        local v = UnitPower(U, kind)
        power:SetValue(v)
        if hit then ghostHit(power, v) else ghostTrack(power, v) end
        ghostToken(power, token, v)
        if f.split then
            f.mana:SetMinMaxValues(0, UnitPowerMax(U, MANA))
            f.mana:SetValue(UnitPower(U, MANA))
        end
        local t = f.text.powerText
        if t:IsShown() then
            if I.powerFades then I.PowerSpan(st, kind) end
            t:SetFormattedText(I.PowerFormat(st.powerFormat, kind, st.powerPercentSign))
            I.PowerAlpha(st, kind)
        end
    end

    -- The power value's opacity in resource kind: its setting, or hidden at full power when
    -- asked. Like I.HealthAlphas it runs after every ink the value takes, since the later of the
    -- color's alpha and SetAlpha wins.
    function I.PowerAlpha(st, kind)
        local t = f.text.powerText
        if st.hideFullPower then
            hideAtFull(t, true, kind, st["powerText.alpha"])
        else
            t:SetAlpha(st["powerText.alpha"])
        end
    end

    -- A description's state layout can give a state word the name's place (st["state.name"]).
    function I.NameShown(st)
        return st.showName ~= false and not Player.RailDrawn(st) and not (f.memberState and st["state.name"] == false)
    end

    function I.Name()
        if not f then return end
        local st = store()
        local name = I.UnitName()

        -- A secret name goes whole to the text; it is tested only by issecretvalue and type.

        if secret(name) then
            f.text.name:SetText(name)
        elseif type(name) ~= "string" then
            f.text.name:SetText("")
        else
            local limit = st.nameLimitLen
            if plain(limit) and limit > 0 then name = Player.Cut(name, limit) end
            f.text.name:SetText(ns.Media.Spelled(st["name.font"], name))
        end
        f.text.name:SetShown(I.NameShown(st))
        I.Rail()
        I.ClassLabel()
    end

    -- The unit's name is written differently now, for the same unit.
    function I.Renamed()
        if not (f and f.running) then return end
        I.Name()
        I.Texts()
    end

    -- The class label (D8): the unit's class name in capitals, after the name's measured end by
    -- its gap and never nearer the name's start than its minimum, its baseline the name's plus
    -- its own base. It hides when off, when the class is secret, or when it would run into the
    -- amount beside it (the amount carries health and keeps its place). While the identity rail
    -- is on it is not drawn.
    function I.ClassLabel()
        if not (f and f.px) then return end
        local st, fs = store(), f.text.classLabel
        if Player.RailDrawn(st) then return fs:Hide() end
        local cls = unitClass()
        if st.showClassLabel ~= true or secret(cls) or type(cls) ~= "string" or cls == "" then return fs:Hide() end
        fs:SetText(cls:upper())
        local k, og, T = f.px.k, f.origin, Player.TEXT.classLabel
        local nb = f.boxes and f.boxes.name
        if not nb then return fs:Hide() end
        local px = st["classLabel.size"] * k
        Render.Font(fs, st["classLabel.font"], px, { outline = st["classLabel.outline"],
            shadow = Player.TextShadow(st, "classLabel") })
        local start = nb.x
        local nw = f.text.name:IsShown() and textWidth("name", st) or 0
        if nb.align == "RIGHT" then start = nb.x - nw elseif nb.align == "CENTER" then start = nb.x - nw / 2 end
        local x = math.max(start + authored(T.after, k), start + nw + authored(T.gap, k))
            + math.floor(st["classLabel.x"] * k + 0.5)
        local base = nb.top + Style.UNIT.ascent * nb.px + authored(T.base, k)
        local top = base - math.floor(st["classLabel.y"] * k + 0.5) - Style.UNIT.ascent * px
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f.text.layer, "TOPLEFT", Geometry.Px(f.frame, x - og.x), -Geometry.Px(f.frame, top - og.y))
        fs:SetJustifyH("LEFT")
        f.boxes.classLabel = { x = x, align = "LEFT", top = top, px = px }

        -- The amount's left end, at the widest plain text it has shown. The game's health is secret, so
        -- a preview's plain amount is not measured either.

        local ab, w = f.boxes.amount, textWidth("classLabel", st)
        local aw = not fx and f.text.amount:IsShown() and textWidth("amount", st)
        if aw then f.amountW = math.max(f.amountW or 0, aw) end
        aw = f.amountW
        if ab and aw and w then
            local a0 = ab.align == "RIGHT" and ab.x - aw or ab.align == "CENTER" and ab.x - aw / 2 or ab.x
            local rows = top < ab.top + ab.px and ab.top < top + px
            if rows and x + w + authored(T.gap, k) > a0 then return fs:Hide() end
        end
        fs:Show()
    end

    -- == The identity rail (Study 030 G R1; docs/tasks/p1-player-rail.yaml) ==
    --
    -- The rail stands on the V2 body's top: flipped, ending at its right end; else starting over
    -- the top of the body's angle. A plain name is measured. A secret name goes whole to the text
    -- and the rail takes the name's widest box, so no secret is measured, compared or joined. The
    -- widest box is rail.maxWidth as set; the rail may run past the body (D14 U4).

    -- The rail's frame on the body, or nil when it draws nothing and takes no room: off, on
    -- Porcelain or no height.
    -- Returns its values r, the scale k, the body's values v, the inset of its anchored end, its
    -- height h, its chrome and the construction's description d. The layout makes it before the
    -- colors resolve, so the rail reads v and the inset again at paint time (railAt).
    local function railAt(rf, g)
        local v = f.values or Player.Values(store())
        rf.v = v
        rf.inset = rf.r.flip == mirrored() and math.floor((v.mat and v.mat.cut or 0) * rf.k + 0.5) or 0
        return rf
    end

    -- Anchors a rail's frame by point on the body's top left, x and y px off, unless it already
    -- stands there.
    local function place(frame, point, x, y)
        local key = ("%s|%s|%s|%s"):format(point, x, y, Geometry.Px(f.frame, 1))
        if frame.placed == key then return end
        frame.placed = key
        frame:ClearAllPoints()
        frame:SetPoint(point, f.frame, "TOPLEFT", Geometry.Px(f.frame, x), Geometry.Px(f.frame, y))
    end

    -- The rail's places: a group member's from its store, a description's own (D.railLayout: a
    -- rail fitted to its name, at least minW wide), else the identity rail's.
    function I.RailPlaces(st)
        if D.member then return st.railLayout end
        local at = D.railLayout
        if at and at.leveled and st[RAIL .. "level.on"] ~= false then return at.leveled end
        return at or Style.IDENTITY_RAIL
    end

    local function railFrame(st, g)
        if f.arch ~= "v2" or st[RAIL .. "on"] == false then return nil end
        local r = Style.IdentityRailValues(st, RAIL, I.ClassPaint())
        local k, IR = g.k / REF, I.RailPlaces(st)

        -- The rail's anchored end sits over the body's square end, or past the bevel's top when
        -- the bevel is on that end (the player's unflipped rail, a secondary frame's; a mirrored
        -- body's flipped one).
        -- The Target's rail always stands at the body's square end.

        if D.rank then r.flip = false end
        local DV = IR.divider
        local d = { k = k, height = r.height, cut = r.cut, flip = r.flip, level = IR.level,
            divider = { x = DV.x, top = DV.top, bottom = DV.bottom, size = r.divider.size }, name = IR.name, maxW = 0 }
        local chrome, h = Construct.IdentityRailChrome(d)
        if h <= 0 then return nil end
        return railAt({ r = r, k = k, h = h, chrome = chrome, d = d }, g)
    end

    -- The unit's rank (Study 029): "elite", "rare", "rareElite" or "boss", or nil for a normal
    -- unit or a secret classification, which draws no icon (Style.RankOf). Only a description with
    -- ranks reads it.
    function I.Rank()
        if not D.rank then return nil end
        return Style.RankOf(U, game)
    end

    -- == The rails on the body's top border (D36; docs/tasks/comic-look.yaml) ==
    --
    -- Every rail is a name tag (Construct.Tag) on levels over the body's border (levels). It stands Construct.TAG.lift of its height over the body's top line and runs
    -- TAG.out of it out from the place it is given. Where a tag overlaps the body, the tag draws in front, under the body's texts.
    -- The player's offsets move a tag and nothing else.

    -- The body's values a rail reads, as one string: its size and cut, its drawn border color,
    -- its bloom's color and whether the amount takes room (the Target's Show amount setting; the
    -- Player's amount as shown). A change to any of them lays the rails out again in the same
    -- pass (I.Rail).
    local function joinKey(g)
        local m, v = f.material, f.values
        local b, bloom = m and m.border, m and m.bloom
        local bc, gc = b and b.color or {}, bloom and bloom.color or {}
        local amount
        if D.ownAmount then amount = store().showAmount == true else amount = f.text.amount:IsShown() end
        return ("%s|%s|%s|%s|%s|%s|%s|%s|%s|%s"):format(g.W, g.H, g.k, v and v.mat and v.mat.cut or 0,
            tostring(bc.GetRGB or bc[1]), tostring(bc[2]), tostring(bc[3]), tostring(gc.GetRGB or gc[1]), tostring(gc[2]),
            tostring(gc[3]))
            .. (amount and "|a" or "")
    end

    -- A rail's edge from st on housing h: the body's drawn border color for the border and its
    -- bloom color for the glow (the body's pair start by default), or each one's own color.
    local function railEdge(st, h)
        local m = f.material
        local start = bodyPair()()[1]
        local body = { border = m and m.border and m.border.color or start,
            glow = m and m.bloom and m.bloom.color or start }
        for _, layer in ipairs({ "border", "glow" }) do
            if st[RAIL .. layer .. ".source"] ~= "custom" then h[layer].color = body[layer] end
        end
    end

    -- The rail's offsets from st, in px: x right, y up.
    local function railOffset(st)
        local k = f.px.k
        return math.floor((st[RAIL .. "x"] or 0) * k + 0.5), math.floor((st[RAIL .. "y"] or 0) * k + 0.5)
    end

    -- Anchors rail by its box on the body's top (px from the body's top left, y down), at the tag's
    -- place over it and moved dx right and dy up, its geometry g. Returns the moved box.
    local function railPlace(rail, face, g, dx, dy)
        local og, T = f.origin, Construct.TAG
        local left = g.side == "left"
        dx = dx + (left and 1 or -1) * math.floor(T.out * g.h + 0.5)
        dy = dy + math.floor(T.lift * g.h + 0.5)
        local box = { l = face.l + dx, r = face.r + dx, t = face.t - dy, b = face.b - dy }
        place(rail.frame, left and "BOTTOMRIGHT" or "BOTTOMLEFT", (left and box.r or box.l) - og.x, og.y - box.b)
        rail.face = { w = face.r - face.l, h = face.b - face.t, foot = 0, run = 0, side = g.side }
        rail.trail = g.trail
        return box
    end

    -- A rail text's look from st: Solid (its default solid or its own color) or Gradient (D9).
    local function railLook(st, t, solid, v, token, k)
        local p = RAIL .. t .. "."
        local src = st[p .. "source"]
        local from, ink = nil, solid
        if src == "class" then
            local carry = t == "name" and D.railCarry or nil
            from, ink = Player.TextPair(st, RAIL .. t, v, token, bodyPair(token), carry)
        elseif src == "custom" then
            ink = st[p .. "custom"]
        end
        return { on = st[p .. "on"] ~= false, font = st[p .. "font"], px = st[p .. "size"] * k,
            outline = st[p .. "outline"], shadow = st[p .. "shadow"] == true, alpha = st[p .. "alpha"],
            ink = ink, from = from }
    end

    -- The level's cell and its digits by settings st, for a place that draws the two outside the tag (TipLook.lua): their colors as the
    -- tag wears them, the digits' gradient at its middle. With the box off the digits stay ink, since that place draws its cell.
    function I.LevelTag(st)
        local token = classToken()
        local box = I.LevelBox(st, Style.IdentityRailValues(st, RAIL, token).box)
        local look = railLook(st, "level", box.alpha > 0 and I.LevelInk(st) or Style.IDENTITY_RAIL.ink, Player.Values(st), token, 1)
        return box.color, look.from and Style.Mix(look.from, look.ink, 0.5) or look.ink
    end

    -- A name the client keeps secret, when text look t draws it: the rail then ends where the name does (Render.IdentityRailPaint). Else nil.
    local function hiddenName(name, t)
        if secret(name) and t.on and t.px > 0 and t.alpha > 0 then return name end
    end

    -- The px the name's widest box gives up to the icons after the name (f.railTrail, FrameIcons.lua), so the rail keeps the room it
    -- has. A width the player set stays as set (D15).
    function I.TrailCut(st)
        return Layout.Touched(st, "rail.maxWidth") and 0 or f.railTrail or 0
    end

    -- The skull in the level's place on a rail h px high, in the level's look t.
    function I.LevelSkull(t, h)
        return t.on and { icon = "skull", alpha = t.alpha, size = ns.Media.SkullSize(t.px, h),
            color = t.ink == Style.IDENTITY_RAIL.ink and Style.COMIC.paper or t.ink } or nil
    end

    -- == The Target's rail (Study 090) ==
    --
    -- The rail stands over the body's square left end from start: the level, the name, and for a ranked unit its icon in a dark box at the
    -- end, in the identity rail's construction inside one outline. It takes its own width as set and may run past a narrow body (D14 U4). A
    -- secret name's least box is a plain stand-in's, "W...".

    local function rankedRail(st, rf, name, token, rank, levelText, skull, start)
        local rail, k, IR = f.rail, rf.k, Style.IDENTITY_RAIL
        local r, v = rf.r, rf.v

        -- The name's least box: its first letter and "...", or its whole width when shorter. A
        -- name the rail does not draw (off, size 0, opacity 0, or a widest box under its least)
        -- is emptied.

        local nameText = railLook(st, "name", IR.ink, v, token, k)
        local maxName = r.maxWidth * k
        local nameW, first
        if secret(name) then
            first = "W"
        else
            nameW = name == "" and 0 or Render.RailWidth(rail, nameText.font, nameText.px, nameText.outline, name)
            first = name:match("^[%z\1-\127\194-\244][\128-\191]*")
        end
        local least = 0
        if first then
            local w = Render.RailWidth(rail, nameText.font, nameText.px, nameText.outline, first .. "...") or 0
            least = nameW and math.min(nameW, w) or w
        end
        if not (nameText.on and nameText.px > 0 and nameText.alpha > 0) or least > maxName then
            name, nameW = "", 0
            rail.name:SetText("")
        end

        -- The icon draws at its set size, past the rail when taller (D14), and its box is as wide as it needs. Size 0 is off; any size
        -- over 0 draws at least one physical px.

        local C, B = Style.RANK_CREST, RAIL .. "crest."
        local size, crest, last = st[B .. "size"], nil, nil
        if rank and st[B .. "on"] ~= false and size > 0 then
            local alpha = st[B .. "alpha"]
            local px = math.max(1, math.floor(size * k + 0.5))
            last = { color = st[B .. "box.color"], alpha = st[B .. "box.on"] ~= false and st[B .. "box.alpha"] * alpha or 0 }
            last.line = { color = st[B .. "line.color"], size = st[B .. "line.size"],
                alpha = st[B .. "line.on"] ~= false and st[B .. "line.alpha"] * last.alpha or 0 }
            crest = { icon = rank, size = px, alpha = alpha, bare = last.alpha > 0,
                color = st[B .. "source"] == "custom" and st[B .. "color"] or st["rank." .. rank .. ".ink"] }
        end

        local d = rf.d
        d.nameW, d.maxW, d.trail, d.base = nameW, math.max(0, maxName - I.TrailCut(st)), f.railTrail or 0, nil
        d.last = crest and { w = crest.size + 2 * math.floor(st[B .. "box.pad"] * k + 0.5), gap = math.floor(C.gap * k + 0.5) } or nil
        local geo = Construct.IdentityRail(d)
        railEdge(st, r.housing)

        local dx, dy = railOffset(st)
        local moved = railPlace(rail, { l = start, r = start + geo.w, t = -geo.h, b = 0 }, geo, dx, dy)
        Render.IdentityRailPaint(rail, { g = geo, scale = k, hidden = hiddenName(name, nameText),
            housing = r.housing, box = I.LevelBox(st, r.box), divider = r.divider, level = levelText, name = nameText, last = last, crest = crest,
            skull = skull and I.LevelSkull(levelText, geo.h) or nil })
        f.railBox = { l = moved.l, r = moved.r, t = moved.t, b = moved.b, geo = geo, border = r.housing.border }
    end

    -- With no plain maximum health and no plain amount seen, the amount reserves the widest of
    -- its format's forms at stand-in maxima of one to nine 8s, in General's numbers style. The
    -- stand-ins are plain, so no secret is read.
    local STAND_INS = { 8, 88, 888, 8888, 88888, 888888, 8888888, 88888888, 888888888 }
    local function reserveWidth(st, px)
        local key = table.concat({ tostring(st.healthText), tostring(st.percentSign), tostring(st["amount.font"]), px,
            tostring(st["amount.outline"]), Player.NumberStyle() }, "|")
        local r = f.amountReserve
        if r and r.key == key then return r.w end
        local w
        for _, m in ipairs(STAND_INS) do
            local s = formAt(m, st.healthText, st.percentSign)
            local sw = s and Render.TextWidth(f.rail.measure, st["amount.font"], px, st["amount.outline"], s)
            if sw and not (w and w >= sw) then w = sw end
        end
        f.amountReserve = { key = key, w = w }
        return w
    end

    -- == The Target's amount box (docs/tasks/p1-target-rail-two.yaml, corrections round two) ==
    --
    -- With Show amount on, the Target's amount owns a fixed box on the body's top row. Its width
    -- comes from plain facts only: the format, the percent sign, the font, its size and outline
    -- and General's numbers style. Each stand-in value of one to nine digits goes through the
    -- same formatters the amount uses (Player.Number and whole), so the box sees every
    -- abbreviated form and its rounding edge (999,999,999 can round up a digit). Each slot of
    -- the format takes the widest piece, each digit drawn as the font's widest digit. It never
    -- reads the unit, so health, death and a new target leave it alone. The amount aligns inside
    -- it by its own alignment, from its anchor, and its font string is the box's width, one
    -- line, so the client cuts a longer value (ten digits and up) inside the box with "...".

    local DIGITS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }

    -- Per digit count: all 9s (the rounding edge), all 8s, the lowest and a mixed value.
    local BOX_VALUES = {}
    for d = 1, 9 do
        for _, s in ipairs({ ("9"):rep(d), ("8"):rep(d), "1" .. ("0"):rep(d - 1), ("123456789"):sub(1, d) }) do
            BOX_VALUES[#BOX_VALUES + 1] = tonumber(s)
        end
    end

    -- The widest text fmt gives for a stand-in value, its digits as digit.
    local function widestPiece(fmt, fs, font, px, outline, digit)
        local best, bw
        for _, v in ipairs(BOX_VALUES) do
            local s = fmt(v)
            if type(s) == "string" and not secret(s) then
                s = s:gsub("%d", digit)
                local w = Render.TextWidth(fs, font, px, outline, s)
                if w and not (bw and bw >= w) then best, bw = s, w end
            end
        end
        return best
    end

    -- The settings the box's width follows, as one string.
    local function amountBoxKey(st, px)
        return table.concat({ tostring(st.showAmount == true), tostring(st.healthText), tostring(st.percentSign),
            tostring(ns.Media.FontFile(st["amount.font"])), px, tostring(st["amount.outline"]), Player.NumberStyle(),
            Geometry.Px(f.rail.measure, 1) }, "|")
    end

    local function amountBoxWidth(st, px)
        local key = amountBoxKey(st, px)
        local r = f.amountBox
        if r and r.key == key then return r.w end
        local font, outline, fs = st["amount.font"], st["amount.outline"], f.rail.measure
        local digit, dw = "8", nil
        for _, d in ipairs(DIGITS) do
            local w = Render.TextWidth(fs, font, px, outline, d)
            if w and not (dw and dw >= w) then digit, dw = d, w end
        end
        local s = formOf(st.healthText, st.percentSign, widestPiece(short, fs, font, px, outline, digit),
            widestPiece(whole, fs, font, px, outline, digit))
        local w = s and Render.TextWidth(fs, font, px, outline, (s:gsub("%d", digit)))

        -- Whole px and one to spare, so the client never cuts the widest nine-digit text.

        if w then w = math.ceil(w - 1e-9) + 1 end
        f.amountBox = { key = key, w = w, form = s }
        return w
    end

    -- The Target's amount box across and down (px from the body's top left), or nil with Show
    -- amount off or nothing to measure.
    local function fixedAmount(st)
        local ab = f.boxes and f.boxes.amount
        if not (ab and st.showAmount == true) then return nil end
        local w = amountBoxWidth(st, ab.px)
        if not w then return nil end
        local a0 = ab.align == "RIGHT" and ab.x - w or ab.align == "CENTER" and ab.x - w / 2 or ab.x
        return a0, a0 + w, ab.top, ab.top + ab.px
    end

    -- The amount's span across and down at its widest form (px from the body's top left, before
    -- any shift), or nil.
    local function amountSpan(st)
        if D.ownAmount and not st.showAmount then return nil end
        local ab = f.boxes and f.boxes.amount
        if not (ab and f.text.amount:IsShown()) then return nil end
        local s = widestForm(st.healthText, st.percentSign)
        local w = s and Render.RailWidth(f.rail, st["amount.font"], ab.px, st["amount.outline"], s) or f.amountW
            or reserveWidth(st, ab.px)
        if not w then return nil end
        local a0 = ab.align == "RIGHT" and ab.x - w or ab.align == "CENTER" and ab.x - w / 2 or ab.x
        return a0, a0 + w, ab.top, ab.top + ab.px
    end

    -- Anchors the amount at its place moved across by shift px. Returns whether it moved.
    local function shiftAmount(shift)
        local ab = f.boxes and f.boxes.amount
        if not ab or (ab.shift or 0) == shift then return false end
        ab.shift = shift
        local fs, og = f.text.amount, f.origin
        local point = ab.align == "RIGHT" and "TOPRIGHT" or ab.align == "CENTER" and "TOP" or "TOPLEFT"
        fs:ClearAllPoints()
        fs:SetPoint(point, f.text.layer, "TOPLEFT", Geometry.Px(f.frame, ab.x + shift - og.x),
            -Geometry.Px(f.frame, ab.top - og.y))
        return true
    end

    -- The Target's amount font string as wide as its box (w px), one line, word wrap off: the
    -- client cuts a longer text inside the box. Nil gives it back its own width.
    local function boxAmount(w)
        local fs = f.text.amount
        local key = w and (w .. "|" .. Geometry.Px(f.frame, 1)) or nil
        if key == f.amountBoxed then return end
        f.amountBoxed = key
        if w then
            fs:SetWordWrap(false)
            fs:SetWidth(Geometry.Px(f.frame, w))
        else
            fs:SetWidth(0)
        end
    end

    -- Whether two reads of the game are the same plain value (a secret is never compared).
    local function same(a, b) return not secret(a) and not secret(b) and a == b end

    -- Lays the rail out and paints it. A layout or a new maximum health marks it (f.railDirty);
    -- otherwise it runs again only when the name, level or class the game reports changed.
    local function layRails()
        if not (f and f.rail and f.px) then return end
        if not (f.railDirty or f.railOn) then return end
        local st, rail, g = store(), f.rail, f.px
        local join = f.railOn and joinKey(g) or nil
        if join and join ~= f.railJoin then f.railDirty = true end
        local rf
        if f.railDirty then
            rf = f.railPlan and railAt(f.railPlan, g)
            if not f.railPlan then rf = railFrame(st, g) end
            f.railPlan, f.railOn = nil, type(rf) ~= "nil"
        end
        local function away()
            f.railBox = nil
            shiftAmount(0)
            boxAmount(nil)
            if not f.railAway then
                f.railAway = true
                Render.IdentityRailAway(rail)
            end
        end
        if not f.railOn then
            f.railDirty, f.railLast, f.railJoin = false, nil, join
            return away()
        end
        local level, name, token = game("UnitLevel", U), I.UnitName(), classToken()
        local rank = I.Rank()
        local last = f.railLast
        if not f.railDirty and last and same(last.level, level) and same(last.name, name) and last.token == token
            and last.rank == rank then
            return
        end
        rf = rf or railFrame(st, g)
        if not rf then
            f.railOn, f.railDirty, f.railLast = false, false, nil
            return away()
        end
        f.railDirty, f.railLast, f.railJoin = false, { level = level, name = name, token = token, rank = rank },
            join or joinKey(g)
        local k, IR, r, v = rf.k, I.RailPlaces(st), rf.r, rf.v

        -- The level as the level text writes it; the name cut to its length when plain.

        -- A plain level under 1 is the skull, but "??" for the player and a group member.

        local skull
        if type(level) == "nil" then
            rail.level:SetText("")
        elseif secret(level) or level >= 1 then
            rail.level:SetFormattedText("%d", level)
        else
            rail.level:SetText("??")
            skull = not (D.player or D.member)
        end
        local limit = st.nameLimitLen
        local cut = plain(limit) and limit > 0
        if type(name) == "nil" then name = "" elseif cut then name = Player.Cut(name, limit) end
        if not secret(name) then name = ns.Media.Spelled(st["rail.name.font"], name) end
        rail.name:SetText(name)
        Render.TextGradientSpan(rail.name, cut and limit or nil)
        -- The Target's rail runs from the body's square end. An amount box on its rows keeps its place, and the rail takes the wider room
        -- beside it, the pad clear of it (the left room on a tie). Its start is a whole px.

        if D.rank then
            shiftAmount(0)
            local start, stop = 0, g.W - math.floor((v.mat and v.mat.cut or 0) * k + 0.5)
            local a0, a1, top, bottom = fixedAmount(st)
            boxAmount(a0 and a1 - a0)
            if a0 and top < 0 and bottom > -rf.h and a1 > start and a0 < stop then
                local pad = math.floor(IR.name.pad * k + 0.5)
                local left, right = math.floor(a0 - pad), math.ceil(a1 + pad)
                if left - start < stop - right then start = right end
            end
            f.railAway = false
            return rankedRail(st, rf, name, token, rank, railLook(st, "level", I.LevelInk(st), v, token, k), skull, start)
        end

        -- Each text Solid (its default or its own color) or Gradient (D9). The level's color goes to
        -- its box (I.LevelBox), or to its text while the box is off (I.LevelInk).

        local nameText = railLook(st, "name", IR.ink, v, token, k)
        local nameW
        if not secret(name) then
            nameW = name == "" and 0 or Render.RailWidth(rail, nameText.font, nameText.px, nameText.outline, name)
        end

        -- The name's widest box is rail.maxWidth as set (D14 U4). An amount on the rail's rows,
        -- not past the anchored end, moves clear of the rail's inner end by the gap, on its own
        -- side, but no further than the body's edge; past that the two overlap. A description's
        -- own rail (D.railLayout) is fitted to its name and at least its minW wide. A group
        -- member's rail has no width control, so its box still fits the room: the body's width,
        -- or up to the amount's widest form.

        local W, inset, chrome = g.W, rf.inset, rf.chrome
        local room = W - inset
        local a0, a1, top, bottom = amountSpan(st)
        local m = game("UnitHealthMax", U)
        if plain(m) then f.railMax = m end
        local over = a0 and top < 0 and bottom > -rf.h and (r.flip and a0 < W - inset or not r.flip and a1 > inset)
        local gap = math.floor(IR.name.pad * k + 0.5)
        if over then
            local reach = r.flip and (W - inset - a1 - gap) or (a0 - gap - inset)
            room = math.max(chrome, math.min(room, reach))
        end
        local d = rf.d
        d.trail = f.railTrail or 0
        local least = (D.member or D.railLayout) and IR.minW * k - chrome - d.trail or 0
        if nameW then nameW = math.max(nameW, least) end
        local widest = math.max(0, r.maxWidth * k - I.TrailCut(st))
        if D.member then
            room = room - math.ceil(math.max(IR.inset, v.mat.cut) * k - 1e-9)
            widest = math.min(widest, room - chrome - d.trail)
        end
        d.nameW, d.maxW = nameW, math.max(0, widest)
        local geo = Construct.IdentityRail(d)
        if D.member and f.railBox and geo.w ~= f.railBox.geo.w then
            local A = auras()
            if A and A.DeferRail(U, function()
                if not (f.running and U) then return end
                f.railDirty = true
                I.Rail()
            end) then
                -- Paint the new name inside the existing tab until release.
                geo = f.railBox.geo
            end
        end

        local shift = 0
        if over then
            if r.flip then
                local edge = W - inset - geo.w - gap
                if a1 > edge then shift = math.max(math.floor(edge - a1), -math.max(0, math.floor(a0))) end
            else
                local edge = inset + geo.w + gap
                if a0 < edge then shift = math.min(math.ceil(edge - a0), math.max(0, math.floor(W - a1))) end
            end
        end
        shiftAmount(shift)
        f.railAway = false

        local levelText = railLook(st, "level", I.LevelInk(st), v, token, k)
        if not D.member then railEdge(st, r.housing) end
        local face = { l = r.flip and W - inset - geo.w or inset, r = r.flip and W - inset or inset + geo.w, t = -geo.h, b = 0 }
        local dx, dy = railOffset(st)
        local moved = railPlace(rail, face, geo, dx, dy)
        Render.IdentityRailPaint(rail, { g = geo, scale = k, housing = r.housing, box = I.LevelBox(st, r.box), divider = r.divider,
            level = levelText, name = nameText, least = least, hidden = geo.side == "right" and hiddenName(name, nameText) or nil,
            skull = skull and I.LevelSkull(levelText, geo.h) or nil })
        f.railBox = { l = moved.l, r = moved.r, t = moved.t, b = moved.b, geo = geo, border = r.housing.border }
    end

    -- The rails laid out.
    function I.Rail()
        layRails()
        if I.icons then I.icons.Rail() end
    end

    -- A new plain maximum health changes the amount's widest form, so the rail lays out again.
    -- The Target's amount box never reads the unit; only its settings move it.
    function I.RailMax()
        if not f.railOn then return end
        if D.ownAmount then
            local ab = f.boxes and f.boxes.amount
            if ab and f.amountBox and f.amountBox.key ~= amountBoxKey(store(), ab.px) then
                f.railDirty = true
                I.Rail()
            end
            return
        end
        local m = game("UnitHealthMax", U)
        if plain(m) and m ~= f.railMax then
            f.railDirty = true
            I.Rail()
        end
    end

    -- Everything the game says, read again.
    function I.Refresh()
        if not f then return end
        I.Name()
        I.Health()
        I.Power()
        I.Status()
        if D.aggro then I.Threat() end
        I.Level()
        I.Texts()
    end

    local showPresent

    -- The unit is another one now (the description's swap event). The old unit's flash ends,
    -- and each ghost ends its wait, hold, drain and fade and takes the new unit's value at once;
    -- the fade's waits and the range are read from the new unit; the colors, the rail, the
    -- texts, the aura rows and the cast bar start from it. With no unit there the whole
    -- instance hides.
    function I.Swap()
        if not f then return end
        flashOff()
        for _, bar in ipairs({ f.health, f.power }) do
            local g = bar.ghost
            if g then
                stopGhost(g)
                g.fresh, g.token = true, nil
            end
        end
        f.railDirty, f.railMax, f.amountW, f.maxPlain, f.maxPower = true, nil, nil, nil, nil
        f.status.was = nil
        showPresent()
        I.FreshHolds()
        -- The new unit's state first, so its colors paint once and I.Health finds no change. With no unit there
        -- the frame keeps the last picture of the old one while it fades out (Passage.lua).
        local here = not D.watch or I.Present()
        local turned = here and U and I.TakeState(I.State())
        if here then
            I.Colors()
            I.Refresh()
        end
        f.range = nil
        I.Range()
        if turned then timing("MemberState") end
        timing("Swap")
        local A = auras()
        if A and A.Refresh then A.Refresh(U) end
    end

    -- Places a text by its element's settings: font, size (units), outline and shadow; anchored by
    -- its alignment at the approved inset (start), the body's middle or its end, plus its offsets;
    -- its baseline base px below the body's top (Style.UNIT.ascent).
    -- The room a fitted name leaves the percent at k px per unit, in px: the percent's widest
    -- text ("100%", or "100" with no sign, and each state word) in its font and size, and the gap
    -- TV.name.gap. Plain strings only are measured.
    -- With the percent off, a unit whose state word takes the percent's place (D.ownAmount) still
    -- keeps the room of its widest state word. A description writing Daylight UI's health text
    -- there (D.healthText) keeps its format's widest form, at the unit's last plain maximum, else
    -- a six-digit stand-in.
    function I.PercentRoom(st, k)
        local px = (st.bigNumber ~= false and st["percent.size"] or st["amount.size"]) * k
        local widest = 0
        local texts = { Daylight.Text(STATE_WORD.offline), Daylight.Text(STATE_WORD.ghost), Daylight.Text(STATE_WORD.dead) }
        if st.showPercent ~= false then
            local value = D.healthText and st.healthText ~= "percent"
                and (widestForm(st.healthText, st.percentSign) or formAt(999999, st.healthText, st.percentSign))
            texts[#texts + 1] = value or (st.percentSign == false and "100" or "100%")
        end
        for _, s in ipairs(texts) do
            local w = Render.RailWidth(f.rail, st["percent.font"], px, st["percent.outline"], s) or 0
            if w > widest then widest = w end
        end
        return math.ceil(widest - 1e-9) + authored(TV.name.gap or 0, k)
    end

    -- What the fitted name's room depends on beyond the layout: the widest health text a
    -- description writes in the percent's place (D.healthText), which follows the occupant's
    -- maximum. False when the settings alone fix the room.
    function I.NameRoomKey(st)
        if not (D.healthText and st.showPercent ~= false and st.healthText ~= "percent") then return false end
        return widestForm(st.healthText, st.percentSign) or ""
    end

    -- The fitted name's width at its last place (f.nameFit), less the percent's room.
    function I.FitName(st)
        local n = f.nameFit
        local room = TV.name.gap and (st.showPercent ~= false or D.ownAmount) and I.PercentRoom(st, n.k) or 0
        n.width = math.max(1, n.W - 2 * n.inset - room)
        f.text.name:SetWidth(Geometry.Px(n.host, n.width))
    end

    -- Fits the name again when the unit or its plain maximum gives the percent's text a new
    -- widest form (a summoned pet, a new maximum).
    function I.NameRoom()
        local n = f and f.nameFit
        if not n then return end
        local st = store()
        local key = I.NameRoomKey(st)
        if key == n.key then return end
        n.key = key
        I.FitName(st)
    end

    -- == Split reach (docs/tasks/text-split.yaml) ==
    --
    -- A split Class (dark) text draws a cream copy past its bar only on the sides its box can
    -- reach (Render.TextSplitReach). The box comes from settings: its place, size, justification
    -- and shadow, and a width no wider than the text's widest form. Health is never read. Only a
    -- split text works it out: at each layout, and when its split starts.

    -- The widest bar text name can draw at px, in px: the fitted name's box; the percent's
    -- "100%" and the state words that take its place; the amount (and a percent a description
    -- writes health into, D.healthText) at the widest of its formats, signed, and the state
    -- words. nil when nothing bounds it (a name with no box). The forms are measured once at
    -- Player.BOUND_PX and scaled to px, and kept per text until its font, outline or the
    -- maximum changes.
    function I.TextBound(name, px, font, outline)
        if name == "name" then return f.nameFit and f.nameFit.width or nil end
        local max = f.maxPlain
        f.bounds = f.bounds or {}
        local c = f.bounds[name]
        if c and c.font == font and c.outline == outline and c.max == max then return c.w and c.w * px end
        local forms = { "100%", Daylight.Text(STATE_WORD.offline), Daylight.Text(STATE_WORD.ghost),
            Daylight.Text(STATE_WORD.dead) }
        if name ~= "percent" or D.healthText then
            local m = math.max(max or 0, Player.REACH_MAX)
            for _, format in ipairs(Player.HEALTH_FORMATS) do forms[#forms + 1] = formAt(m, format, true) or "" end
        end
        local widest, at = 0, Player.BOUND_PX
        for _, s in ipairs(forms) do
            local w = Render.RailWidth(f.rail, font, at, outline, s)
            if not w then
                widest = nil
                break
            end
            if w > widest then widest = w end
        end
        widest = widest and widest / at
        f.bounds[name] = { font = font, outline = outline, max = max, w = widest }
        return widest and widest * px
    end

    -- Tells the split of bar text name where its box (f.boxes) can reach past the body (f.px):
    -- from its point at its justification and its top (the ascent line) down to its descent
    -- (Player.DESCENT), widened by its outline and its shadow's offset (physical px, as the box)
    -- on the side it falls.
    function I.SplitReach(name)
        local bx, g = f.boxes and f.boxes[name], f.px
        if not (bx and g) then return end
        local x, top, px, sh = bx.x, bx.top, bx.px, bx.shadow
        local sx, sy = 0, 0
        if type(sh) == "table" then sx, sy = sh.x, sh.y elseif sh then sx, sy = 1, -1 end

        -- The same box on the same body as last time reaches where it did.

        local fit = name == "name" and f.nameFit and f.nameFit.width
        f.reached = f.reached or {}
        local was = f.reached[name]
        if was and was.x == x and was.top == top and was.px == px and was.align == bx.align and was.font == bx.font
            and was.outline == bx.outline and was.sx == sx and was.sy == sy and was.W == g.W and was.H == g.H
            and was.max == f.maxPlain and was.fit == fit then
            return
        end
        f.reached[name] = { x = x, top = top, px = px, align = bx.align, font = bx.font, outline = bx.outline, sx = sx,
            sy = sy, W = g.W, H = g.H, max = f.maxPlain, fit = fit }
        local line = Player.OUTLINE_PX[bx.outline] or 0
        local w = I.TextBound(name, px, bx.font, bx.outline) or math.huge
        local l, r = x, x + w
        if bx.align == "RIGHT" then l, r = x - w, x elseif bx.align == "CENTER" then l, r = x - w / 2, x + w / 2 end
        l, r = l - line - math.max(0, -sx), r + line + math.max(0, sx)
        local t = top - line - math.max(0, sy)
        local b = top + (Style.UNIT.ascent + (Player.DESCENT[name] or Player.DESCENT.text)) * px + line + math.max(0, -sy)
        Render.TextSplitReach(f.text[name], l < 0, r > g.W, t < 0, b > g.H, b > 0 and t < g.H)
    end

    local function setText(fs, name, st, units, k, base, W, inset, on)
        local px = units * k
        local font, outline, shadow = st[name .. ".font"], st[name .. ".outline"], Player.TextShadow(st, name)
        Render.Font(fs, font, px, { outline = outline, shadow = shadow })
        local og = on and on.og or f.origin
        local layer, host = on and on.layer or f.text.layer, on and on.host or f.frame
        local align = st[name .. ".align"]
        local x
        if align == "RIGHT" then
            x = W - inset
        elseif align == "CENTER" then
            x = math.floor(W / 2 + 0.5)
        else
            x = inset
        end
        x = x + math.floor(st[name .. ".x"] * k + 0.5)
        local top = base - math.floor(st[name .. ".y"] * k + 0.5) - Style.UNIT.ascent * px
        fs:ClearAllPoints()
        local point = align == "RIGHT" and "TOPRIGHT" or align == "CENTER" and "TOP" or "TOPLEFT"
        fs:SetPoint(point, layer, "TOPLEFT", Geometry.Px(host, x - og.x), -Geometry.Px(host, top - og.y))
        fs:SetJustifyH(align)

        -- A fitted name keeps to the body between both insets, less the percent's room beside it
        -- (TV.name.gap: I.PercentRoom). The client cuts a long or secret name itself, so the name
        -- is never measured here.

        if name == "name" and TV.name.fit then
            f.nameFit = { W = W, inset = inset, host = host, k = k, key = I.NameRoomKey(st) }
            I.FitName(st)
            fs:SetWordWrap(false)
        end
        if not on then
            f.boxes = f.boxes or {}
            f.boxes[name] = { x = x, align = align, top = top, px = px, font = font, outline = outline, shadow = shadow }
            if ON_BAR[name] and Render.TextSplitOn(fs) then I.SplitReach(name) end
        end
    end

    -- A description's state layout (st["state.y"], st["state.nameY"]) moves the state word and the
    -- name while a state shows.
    local function stateView(st, key, y)
        if not (f.memberState and type(y) == "number") then return st end
        return setmetatable({ [key] = y }, { __index = st })
    end

    placePercent = function(st, g, T)
        local base = T.percent.fraction and g.H * T.percent.fraction
            or T.percent.middle and math.floor(g.H / 2 + T.percent.middle * g.k / REF + 0.5)
            or authored(T.percent.base, g.k)
        local size = st.bigNumber ~= false and st["percent.size"] or st["amount.size"]
        if f.memberState then size = st["state.size"] / REF end
        setText(f.text.percent, "percent", stateView(st, "percent.y", st["state.y"]), size, g.k, base, g.W,
            authored(T.percent.inset, g.k))
    end

    -- The name at its inset: the description's (st["name.inset"]) or the text's. Its baseline is
    -- a share of the body's height when the text gives one (T.name.fraction), as the percent's.
    function I.PlaceName(st, g, T)
        local base = T.name.fraction and g.H * T.name.fraction or authored(T.name.base, g.k)
        setText(f.text.name, "name", stateView(st, "name.y", st["state.nameY"]), st["name.size"], g.k,
            base, g.W, authored(st["name.inset"] or T.name.inset, g.k))
    end

    -- == The mover's box over the texts above the housing (D8) ==
    --
    -- The button stays the housing assembly, so its saved spot, grip, hit rect, aura anchors and
    -- scale are the mover's as they always were. f.head, a plain frame on the button's top as
    -- tall as the head room, is the area the mover's box adds above its handle in unlock mode
    -- (Daylight.Mover.Cap).

    function I.Cap()
        if not (o.mover and f and f.head and f.joined) then return end
        local head = f.px and f.px.head or 0
        Daylight.Mover.Cap(Layout.MoverKey(I.key), head > 0 and f.head or nil)
    end

    -- == Detached power (pre-flight (j)) ==
    --
    -- The power bar, its track, cost and regeneration, nested mana and value text move onto a
    -- holder of their own: not secure, on its own PenUltimate UI mover (Units.lua v2.8.2
    -- POWER_MOVERS, PowerBar.lua PB.Create as behavior). Moving them waits for the fight's end with
    -- the frame's layout.

    local function holder()
        if f.powerHolder then return f.powerHolder end
        local parent = o.mover and UIParent or f.frame:GetParent() or UIParent
        local h = CreateFrame("Frame", o.secure and D.powerName or nil, parent)
        h:SetFrameStrata(f.frame:GetFrameStrata())
        h:SetFrameLevel(f.frame:GetFrameLevel())
        h:Hide()
        local layer = CreateFrame("Frame", nil, h)
        layer:SetAllPoints(h)
        layer:EnableMouse(false)
        f.powerHolder, f.powerLayer = h, layer
        f.powerView = Render.NewView(h, { id = I.key .. ":power" })
        if o.mover then
            local home = store().powerHome
            h:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
            Layout.Mover(h, powerMover, D.powerLabel or "PenUltimate UI power bar", home)
        end
        return h
    end

    -- Puts the power pieces on the frame, or on the holder when free, at levels matching the
    -- frame's (bars, border view, signals, text).
    local function dock(free)
        if (f.docked == true) == free then return end
        f.docked = free
        local host = free and holder() or f.frame
        local L = free and host:GetFrameLevel() + 1 or f.health:GetFrameLevel()
        for _, bar in ipairs({ f.power, f.mana }) do
            bar:SetParent(host)
            bar:SetFrameLevel(L)
        end

        -- The strip's bloom and shadow stand beside it, on the same parent.

        if f.power.material then f.power.material.under:SetParent(host) end
        f.track:SetParent(host)
        f.cost.holder:SetParent(host)
        f.cost.holder:SetFrameLevel(L + 2)
        f.regen.holder:SetParent(host)
        f.regen.holder:SetFrameLevel(L + 2)
        f.text.powerText:SetParent(free and f.powerLayer or f.text.layer)
        if free then
            Render.Raise(f.powerView, nil, L + 1)
            f.powerLayer:SetFrameLevel(L + 4)
        end
    end

    -- The power geometry: on the frame below the health (x from its left; the row's right end
    -- under the row), or on the holder.
    local function powerGeometry(st, g)
        if not g.free then
            return { host = f.frame, x = g.x2 or 0, y = g.y2, W = g.PW or g.W, P = g.P, k = g.k, og = f.origin,
                layer = f.text.layer }
        end
        local h = holder()
        if o.partScale then h:SetScale(o.partScale(powerMover)) end
        local kh = Layout.PxPerUnit() * Layout.Scale(h)
        local fg = Player.FreeGeometry(st, kh)
        if o.stand then
            o.stand(powerMover, h, st.powerHome)
        elseif not o.mover then
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", f.frame, "TOPLEFT", 0, -Geometry.Px(f.frame, g.H + math.floor(st.gap * g.k + 0.5)))
        end
        h:SetSize(Geometry.Px(h, fg.W), Geometry.Px(h, fg.P))
        return { host = h, x = 0, y = 0, W = fg.W, P = fg.P, k = kh, og = gridOrigin(h), layer = f.powerLayer, free = true }
    end

    -- Places the level text. On a portrait that shows (spot, Portrait.lua P.Spot) it centers on
    -- the portrait's foot, as Daylight UI's level badge does (UnitFrames.lua UF.LayoutStatus).
    -- Without one it sits right-aligned in the portrait lane left of the frame, its baseline on
    -- the lowest strip's bottom: the power bar's in the stack, the row's foot in the row, at its
    -- own text size. Its X and Y move it in either place.
    function I.PlaceLevel(spot)
        if not (f and f.level and f.px) then return end
        local st, g = store(), f.px
        local k, og = g.k, f.origin
        local fs = f.level
        local lx, ly = math.floor(numberOf(D, st, "level.x") * k + 0.5), math.floor(numberOf(D, st, "level.y") * k + 0.5)

        -- The place is kept (levelOn, levelSize) only once it is anchored, so a placement that
        -- raises is made again by the next I.PlaceStatus.

        f.levelOn, f.levelSize = nil, nil

        -- The look is checked whole before anything moves, and the text is anchored before its
        -- font is applied, so a styling failure leaves it in its new place, uncommitted.

        local font, outline = st["level.font"], st["level.outline"]
        if isSecret(font) or type(font) ~= "string" then font = nil end
        if isSecret(outline) or type(outline) ~= "string" then outline = "" end
        local look = { outline = outline, shadow = Player.TextShadow(st, "level") }
        fs:ClearAllPoints()
        if spot then

            -- Its text grows and shrinks with the portrait, as Daylight UI sizes its level digits
            -- from the ring: max(8, round(R * 0.38)) for R the half side (UF.LayoutStatus
            -- textPx), 8 px at 32 and 12 at 64.

            local SP = Style.STATUS.portrait
            local R = spot.size / 2
            local foot = math.floor(R * SP.foot + 0.5)
            fs:SetJustifyH("CENTER")
            fs:SetPoint("CENTER", spot.box, "CENTER", Geometry.Px(spot.box, lx), Geometry.Px(spot.box, ly - foot))
            Render.Font(fs, font, math.max(authored(SP.levelMin, k), math.floor(R * SP.levelText + 0.5)), look)
            f.levelOn, f.levelSize = spot.box, spot.size
            return
        end
        fs:SetJustifyH("RIGHT")
        local size = numberOf(D, st, "level.size")
        if size <= 0 then size = numberOf(D, st, "amount.size") end
        local px = size * k
        local x = -authored(Style.STATUS.gap, k) + lx
        local base = (g.row and g.foot or g.total) - ly
        fs:SetPoint("TOPRIGHT", f.text.layer, "TOPLEFT", Geometry.Px(f.frame, x - og.x),
            -Geometry.Px(f.frame, base - Style.UNIT.ascent * px - og.y))
        Render.Font(fs, font, px, look)
        f.levelOn = false
    end

    -- Places the level (I.PlaceLevel) and the extra texts. An extra text is centered on the
    -- health body.
    local function placeTexts(st, g)
        local k, og = g.k, f.origin
        I.PlaceLevel(I.PortraitSpot())
        for i, slot in ipairs(Player.TEXT_SLOTS) do
            local ef = f.extra[i]
            local tpx = st[slot .. ".size"] * k
            Render.Font(ef, st[slot .. ".font"], tpx, { outline = st[slot .. ".outline"], shadow = Player.TextShadow(st, slot) })
            local align = st[slot .. ".align"]
            ef:SetJustifyH(align)
            ef:ClearAllPoints()
            local point = align == "RIGHT" and "RIGHT" or align == "LEFT" and "LEFT" or "CENTER"
            local ax = align == "RIGHT" and g.W or align == "LEFT" and 0 or g.W / 2
            ef:SetPoint(point, f.text.layer, "TOPLEFT", Geometry.Px(f.frame, ax + st[slot .. ".x"] * k - og.x),
                -Geometry.Px(f.frame, g.H / 2 - st[slot .. ".y"] * k - og.y))
        end
    end

    -- A description's caption (D.caption) over the body of geometry g, at its TV.caption in
    -- reference px. A rail on the body's top (rf, its railFrame) lifts it by the room its tag takes
    -- and its upward offset, so the two never meet. The caption sits on no protected region, so it
    -- moves in a fight too.
    function I.PlaceCaption(st, g, rf)
        local cap = f.text.caption
        g.caption = nil
        if not cap then return end
        local C, k = TV.caption, g.k
        local lift = 0
        if rf then lift = Player.TagRoom(rf.h) + math.max(0, math.floor((st[RAIL .. "y"] or 0) * k + 0.5)) end
        local base = authored(C.base, k) - lift
        setText(cap, "caption", st, st["caption.size"], k, base, g.W, authored(C.inset, k))
        cap:SetShown(st["caption.show"] == true)
        if st["caption.show"] == true then g.caption = base end
    end

    -- Lays the frame out from its settings at its local scale: the button's size, both bars, the
    -- decoration list and the text. Out of combat only for a secure instance (I.Layout).
    local function place()
        local st, frame = store(), f.frame
        -- The stand-in applies the stored body and records it for the store's defaults; any other
        -- instance on that store draws the body the stand-in draws.

        if o.standIn then
            applyBody(st.architecture == "porcelain" and "porcelain" or "v2")
            if st ~= tables().defaults then Player.APPLIED[st] = f.arch end
        else
            applyBody(Player.Body(st))
        end
        local k = pxPerUnit()
        local g = Player.Geometry(st, k, mirrored(), I.rowRoom and I.rowRoom())
        local T = f.arch == "v2" and TV or Player.TEXT
        frame:SetSize(Geometry.Px(frame, g.W), Geometry.Px(frame, g.frameH))
        if o.button then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", o.button, "TOPLEFT", 0, -Geometry.Px(frame, Player.TagRoom(authored(st["rail.height"], k))))
        end
        frame:SetHitRectInsets(0, 0, 0, Geometry.Px(frame, g.frameH - g.total))
        f.px, f.origin = g, gridOrigin(frame)
        local og = f.origin
        f.health:ClearAllPoints()
        Geometry.At(f.health, frame, 0, 0, g.W, g.H, og.x, og.y)
        dock(g.free)
        local pg = powerGeometry(st, g)
        -- A description can fit the strip inside its own outline (Raid's bottom lean).
        if D.powerFit then D.powerFit(pg, st, g) end
        f.pg, g.pg = pg, pg
        if f.powerHolder then
            ns.Passage.Frame(f.powerHolder, g.free == true and frame:IsShown())
            if o.mover then Layout.Active(powerMover, g.free and frame:IsShown()) end
        end
        f.power:ClearAllPoints()
        Geometry.At(f.power, pg.host, pg.x, pg.y, pg.W, pg.P, pg.og.x, pg.og.y)
        f.power:SetShown(g.power)
        f.track:SetShown(g.power)
        f.cost.holder:SetShown(g.power)

        -- The name, amount and percent at the drawn body's arrangement: V2's percent baseline
        -- follows the bar's middle, so it stays inside at any height.

        I.PlaceName(st, g, T)
        setText(f.text.amount, "amount", st, st["amount.size"], k, authored(T.amount.base, k), g.W,
            authored(T.amount.inset, k))
        placePercent(st, g, T)
        I.ClassLabel()

        local rf = railFrame(st, g)
        I.PlaceCaption(st, g, rf)

        -- The room the texts and the rail above the housing take, which the mover's box covers
        -- (I.Cap).

        g.railH, f.railPlan = rf and Player.TagRoom(rf.h) or nil, rf
        f.railDirty = true
        g.noAmount = D.ownAmount == true and st.showAmount ~= true
        g.head = Player.HeadRoom(st, T, g, k)
        f.head:ClearAllPoints()
        f.head:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 0)
        f.head:SetSize(Geometry.Px(frame, g.W), Geometry.Px(frame, g.head))
        I.Cap()


        -- The power value (timing-power 4.5; Study 030 under V2) at its set size, its baseline at
        -- h / 2 + drop x size from the bar's top, inset px in from its anchor. On a strip shorter
        -- than the text it runs past the strip, as Daylight UI's text on a thin power bar does
        -- (CB.FitText; D14 U3).

        local tp = f.text.powerText
        if st.showPowerText and g.power then
            local units = st["powerText.size"]
            local base = pg.y + math.floor(pg.P / 2 + T.powerText.drop * units * pg.k + 0.5)
            setText(tp, "powerText", st, units, pg.k, base, pg.W, authored(T.powerText.inset, pg.k),
                { layer = pg.layer, og = { x = pg.og.x - pg.x, y = pg.og.y }, host = pg.host })
            tp:Show()
        else
            tp:Hide()
        end
        placeTexts(st, g)
        f.track:ClearAllPoints()
        Geometry.At(f.track, pg.host, pg.x, pg.y, pg.W, pg.P, pg.og.x, pg.og.y)
        levels()
        layPrediction(g)

        -- The cost band over the end of the power fill, 1 px inside the bar's top and bottom, its
        -- 2 px edge where it starts; the regeneration mark at the timer's moving edge, 2 px inside.

        local PS = Style.POWER_SIGNALS
        local ph, pk = pg.host, pg.k
        local fill, w = f.power:GetStatusBarTexture(), Geometry.Px(ph, pg.W)
        local inset = Geometry.Px(ph, authored(PS.costInset, pk))
        local c = f.cost
        c.bar:ClearAllPoints()
        c.bar:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, -inset)
        c.bar:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, inset)
        c.bar:SetWidth(w)
        local cfill = c.bar:GetStatusBarTexture()
        c.edge:ClearAllPoints()
        c.edge:SetPoint("TOPLEFT", cfill, "TOPLEFT", 0, 0)
        c.edge:SetPoint("BOTTOMLEFT", cfill, "BOTTOMLEFT", 0, 0)
        c.edge:SetWidth(Geometry.Px(ph, authored(PS.costEdgeW, pk)))
        local r = f.regen
        local rin = Geometry.Px(ph, authored(PS.regenInset, pk))
        local tfill = r.timer:GetStatusBarTexture()
        r.mark:ClearAllPoints()
        r.mark:SetPoint("TOPRIGHT", tfill, "TOPRIGHT", 0, -rin)
        r.mark:SetPoint("BOTTOMRIGHT", tfill, "BOTTOMRIGHT", 0, rin)
        r.mark:SetWidth(Geometry.Px(ph, authored(PS.regenW, pk)))
        if f.grip then f.grip.Place() end
        I.Colors()
        if fx then I.Cost() end
        timing("Layout")
        I.AuraRoom()
    end

    -- Lays the frame out and reads the game again. A secure instance waits for a fight's end, as
    -- the button's size and place are protected.
    function I.Layout()
        if not f then return end
        if o.secure and InCombatLockdown() then
            pending.layout = true
            return
        end
        pending.layout = false

        -- A Settings Preview hears no change of its own: it draws the store the live frame wrote, and a
        -- member's store is replaced whole.

        if D.member or (fx and f.predictAt ~= predictVersion) then stylePrediction() end
        f.predictAt = predictVersion
        place()
        if D.threat == "mob" then
            f.aggroFresh = false
        elseif D.aggro then
            D.aggro(f, store(), f.aggroLevel)
        end
        I.Refresh()
        I.Rest()
        if o.mover then f.stood = I.Stand() end
    end

    -- Where the frame and its power bar stand (Layout.Stand), nil before they have a spot.
    function I.Stand()
        local at, bar = Layout.Stand(f.frame), f.powerHolder and Layout.Stand(f.powerHolder) or ""
        return at and at .. " " .. bar
    end

    -- A mover was placed (key), or every layout may have changed (nil). Daylight UI puts each mover on its spot again at
    -- every General setting, so a frame that stands as it was laid out is left as it is.
    -- One off the screen waits for the hidden parts of a redraw that goes on (late: it has waited).
    function I.Placed(key, late)
        if not late and f and Daylight.Unseen(f.frame) then return Daylight.Late(I.Placed, key, true) end
        if key and f and f.stood and I.Stand() == f.stood then return end
        I.Layout()
    end

    -- == Building ==

    local function tooltipShow(self)
        if D.member and not (f and f.running and U) then return end
        local tip = rawget(_G, "GameTooltip")
        if type(tip) ~= "table" or not flag("UnitExists") then return end
        if type(rawget(_G, "GameTooltip_SetDefaultAnchor")) == "function" then GameTooltip_SetDefaultAnchor(tip, self) end
        tip:SetUnit(U)
        tip:Show()
    end

    local function tooltipHide()
        local tip = rawget(_G, "GameTooltip")
        if type(tip) == "table" then tip:Hide() end
    end

    -- Makes secure button b target its unit on a left click, open its menu on a right one (or do D.rightClick) and tell its
    -- tooltip.
    function I.Clickable(b)
        b:SetAttribute("*type1", "target")
        b:SetAttribute("*type2", D.rightClick or "togglemenu")
        b:RegisterForClicks("AnyUp")
        b:HookScript("OnEnter", tooltipShow)
        b:HookScript("OnLeave", tooltipHide)
    end

    local PREDICT = { UNIT_HEAL_PREDICTION = true, UNIT_ABSORB_AMOUNT_CHANGED = true, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = true }
    local CAST = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_FAILED = true,
        UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_SUCCEEDED = true, ACTIONBAR_UPDATE_STATE = true }
    local STATUS = { PLAYER_UPDATE_RESTING = true, PARTY_LEADER_CHANGED = true, GROUP_ROSTER_UPDATE = true,
        PLAYER_FLAGS_CHANGED = true, UNIT_FACTION = true }
    local HEALTH = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_CONNECTION = true, UNIT_FLAGS = true,
        PLAYER_DEAD = true, PLAYER_ALIVE = true, PLAYER_UNGHOST = true }
    local LEVEL = { UNIT_LEVEL = true, PLAYER_LEVEL_UP = true }

    local function unitEvents(rebind)
        if o.events == false then return end
        for _, e in ipairs(D.unitEvents or {}) do
            if rebind then f.events:UnregisterEvent(e) end
            f.events:RegisterUnitEvent(e, U)
        end
    end

    local function onEvent(_, e, a1, a2, a3)

        -- The header can empty this slot on the same event, before the tile hears it.

        if D.member and not U then return end
        if D.aggro and (e == "UNIT_THREAT_SITUATION_UPDATE" or e == "PLAYER_REGEN_ENABLED"
            or e == "UNIT_THREAT_LIST_UPDATE") then
            if D.threat == "mob" then

                -- A fight tells of every mob and member many times a second: only yours and this unit's count.

                if not secret(a1) and type(a1) == "string" and a1 ~= "player" and a1 ~= U then return end
                return I.Threat()
            end
            -- A player change, an unreadable token or combat ending can affect
            -- every tile. A known member's event only needs that member.
            if e == "PLAYER_REGEN_ENABLED" or secret(a1) or type(a1) ~= "string" or a1 == "player" or a1 == U then
                I.Threat()
            end
            return
        end
        if e == D.swap or D.member and e == "UNIT_NAME_UPDATE" then
            -- A roster change can replace the member without changing the token.
            if D.member then unitEvents(true) end
            return I.Swap()
        end

        -- Another unit's event that changes who this unit is (D.swapOn: event to unit), such as
        -- the target picking a new target. The unit is tested for a secret before the comparison.

        if D.swapOn and D.swapOn[e] then
            if not secret(a1) and a1 == D.swapOn[e] then return I.Swap() end
            return
        end

        -- Another unit's reaction, tap and rank can change while it stays the unit. The rail's
        -- border and glow can follow the body's pair, so the rail paints again with it.

        if not D.player and not D.member and (e == "UNIT_FACTION" or e == "UNIT_FLAGS") then
            I.Colors()
            if f then f.railDirty = true end
            I.Rail()
        end
        if e == "UNIT_CLASSIFICATION_CHANGED" then
            if f then f.railDirty = true end
            return I.Level()
        end
        if e == "UNIT_DISPLAYPOWER" then
            I.Colors()
            I.Split()
            I.Power()
            I.Cost(costSpell())
            return armRegen()
        end
        if e == "UNIT_NAME_UPDATE" then return I.Name() end
        if HEALTH[e] then return I.Health(e == "UNIT_HEALTH") end
        if e == "UNIT_POWER_FREQUENT" then
            I.Power(true)

            -- The token is tested for secrecy before it is compared.

            local hidden = secret(a2)
            local mana = not hidden and a2 == "MANA"
            if mana or hidden then
                if mana then manaChanged() end
                I.FadeMana()
            end
            I.Texts()
            return
        end
        if e == "UNIT_MAXPOWER" then
            I.FadeMana()
            return I.Power()
        end
        if PREDICT[e] then return I.Predict() end
        if CAST[e] then
            onCost(e, a2, a3)
            if e == "UNIT_SPELLCAST_SUCCEEDED" and costsMana(a3) then I.RegenStart() end
            return
        end
        if STATUS[e] then
            I.Status()
            return I.Texts()
        end
        if LEVEL[e] then
            I.Level()
            return I.Texts()
        end
        if e == "PVP_TIMER_UPDATE" then return I.PvPTimer() end

        -- An animation started behind a loading screen can stay "playing" without moving, so the
        -- arrows start over once it is gone (HealLook.lua v2.8.2).

        if e == "LOADING_SCREEN_DISABLED" then return driveLook() end
        I.Refresh()
    end

    local function make(parent)
        local st = store()
        local frame
        if o.secure then
            frame = CreateFrame("Button", o.name or D.frameName, o.holder and o.holder() or UIParent,
                "SecureUnitButtonTemplate, PingableUnitFrameTemplate")
            frame:SetAttribute("unit", U)
            frame:SetFrameStrata(ns.Layers.DEFAULT)

            -- A button the unit watch shows and hides takes its detached power bar and that
            -- bar's mover along.

            if D.watch then
                frame:HookScript("OnShow", function() I.PowerShown() end)
                frame:HookScript("OnHide", function() I.PowerShown() end)
            end
        else
            frame = CreateFrame("Frame", o.name, parent or UIParent)
        end
        -- On a group slot the header supplies the button and assigns its unit.
        local button = o.secure and frame or o.button
        if button then I.Clickable(button) end
        frame:Hide()

        -- Levels (unit contract 5.1): bars, then the border and signature, then the functional
        -- overlays (predictions, cost, regeneration), then text and the status icons. The bars
        -- stand Player.BODY_RISE over a child's own level.

        local health = Render.Bar(frame, "Porcelain")
        local power = Render.Bar(frame, "Flat")
        local mana = Render.Bar(frame, "Flat")
        mana:Hide()
        local L = frame:GetFrameLevel() + 1 + Player.BODY_RISE
        for _, bar in ipairs({ health, power, mana }) do bar:SetFrameLevel(L) end
        local view = Render.NewView(frame, { id = I.key, level = L + 1 })
        local track = Render.Solid(frame, "BACKGROUND", -1)
        local room = CreateFrame("Frame", nil, frame)
        room:SetAllPoints(health)
        room:EnableMouse(false)
        local predict = { heals = Render.SignalBar(room, L + 2), others = Render.SignalBar(room, L + 2),
            absorbs = Render.SignalBar(room, L + 2), healAbsorbs = Render.SignalBar(room, L + 2),
            over = Render.SignalBar(room, L + 3), room = room }
        predict.glow = Render.ShieldGlow(predict.over)
        predict.over:SetAlpha(0)

        local costHolder = CreateFrame("Frame", nil, frame)
        costHolder:SetAllPoints(power)
        costHolder:SetFrameLevel(L + 2)
        costHolder:SetClipsChildren(true)
        local costBar = Render.SignalBar(costHolder)
        costBar:SetReverseFill(true)
        costBar:Hide()
        local cost = { holder = costHolder, bar = costBar, edge = Render.Solid(costBar, "OVERLAY") }

        local regenHolder = CreateFrame("Frame", nil, frame)
        regenHolder:SetAllPoints(power)
        regenHolder:SetFrameLevel(L + 2)
        regenHolder:SetClipsChildren(true)
        regenHolder:Hide()
        local timer = Render.SignalBar(regenHolder)
        timer:SetAllPoints(regenHolder)
        local regen = { holder = regenHolder, timer = timer, mark = Render.Solid(timer, "OVERLAY"), gen = 0 }

        local layer = CreateFrame("Frame", nil, frame)
        layer:SetAllPoints(frame)
        layer:SetFrameLevel(L + 4)
        layer:EnableMouse(false)
        local text = { layer = layer, name = Render.Text(layer, nil, Style.PANEL.text),
            amount = Render.Text(layer, nil, Style.READOUT.muted), percent = Render.Text(layer, nil, Style.PANEL.text),
            powerText = Render.Text(layer, nil, Style.PANEL.text) }
        text.power = text.powerText
        text.classLabel = Render.Text(layer, nil, Style.PANEL.text)

        -- Each bar text's gradient twin (D9), made before anything is set on the text.

        for _, name in ipairs(Player.BAR_TEXTS) do Render.TextTwin(text[name]) end
        if I.powerFades then Render.TextTwin(text.powerText) end
        text.name:SetWordWrap(false)
        text.powerText:Hide()
        text.classLabel:SetWordWrap(false)
        text.classLabel:Hide()
        if D.caption then
            text.caption = Render.Text(layer, nil, Style.PANEL.text)
            text.caption:SetWordWrap(false)
            text.caption:SetText(D.caption)
            text.caption:Hide()
        end
        local status = { icons = {}, shown = {}, turns = {}, countdown = Render.Text(layer, nil, Style.PANEL.text),
            combatText = Render.Text(layer, nil, Style.PANEL.text), combatBar = Render.Solid(layer, "ARTWORK") }
        for _, key in ipairs({ "leader", "rest", "pvp", "combat" }) do
            status.icons[key] = Render.StatusIcon(layer)
            status.icons[key]:Hide()
        end
        status.countdown:Hide()
        status.combatText:Hide()
        status.combatBar:Hide()
        local level = Render.Text(layer, nil, Style.PANEL.text)
        level:Hide()
        local extra = {}
        for i = 1, #Player.TEXT_SLOTS do
            extra[i] = Render.Text(layer, nil, Style.PANEL.text)
            extra[i]:SetWordWrap(false)
            extra[i]:Hide()
        end

        local events = CreateFrame("Frame")
        events:SetScript("OnEvent", onEvent)
        local combat = CreateFrame("Frame")
        combat:SetScript("OnEvent", function(_, _, _, action) I.Flash(action) end)
        local measure = Render.Text(layer)
        measure:SetWordWrap(false)
        measure:Hide()
        local head = CreateFrame("Frame", nil, frame)

        -- Each rail under the frame, so it fades with it.

        local function newRail(id)
            local rail = Render.IdentityRail(frame, { id = id, under = Player.RAIL_UNDER })
            rail.frame:Hide()
            return rail
        end
        f = { frame = frame, health = health, power = power, mana = mana, track = track, view = view, text = text,
            events = events, predict = predict, cost = cost, regen = regen, status = status, level = level, extra = extra,
            origin = { x = 0, y = 0 }, combat = combat, measure = measure, head = head, rail = newRail(I.key .. ":rail") }
        f.railAway = true
        if D.aggro then
            f.aggro = Render.NewView(health, { id = I.key .. ":aggro" })
            f.aggro.layer:Hide()
        end
        stylePrediction()

        -- Sized before it joins Daylight UI's movers: the mover takes its handle from the frame.

        local k = pxPerUnit()
        local g = Player.Geometry(st, k)
        frame:SetSize(Geometry.Px(frame, g.W), Geometry.Px(frame, g.frameH))
        f.made = true
    end

    -- The frame joins Daylight UI's movers and gets its grip, each once. With o.holder, that frame is its parent and takes the
    -- mover for it (Carriers.lua).
    local function join()
        if not o.mover then return end
        local st, frame = store(), f.frame
        if not f.joined then
            local moved = o.holder and o.holder() or frame
            moved:SetPoint("CENTER", UIParent, "CENTER", st.home.x, st.home.y)

            -- A unit placed beside another frame (D.near) is homed again on a reset, so its
            -- mover reads the store's home each time it places the frame. Without a mover it, and
            -- a unit that needs its own (D.ownMover), stays unjoined, and Apply gives Daylight
            -- UI's frame back.

            local home = st.home
            if D.near then home = function() return store().home end end
            f.joined = Layout.Mover(moved, I.key, D.label or "PenUltimate UI frame", home)
                or not (D.near or D.ownMover)
        end
        if f.grip or not f.joined then return end
        -- Below the health: the room the frame keeps there (Player.Rest). A bar on its own keeps
        -- the frame's attached height (Player.Geometry frameH), so the grip counts its room too.
        local rest = Player.Rest
        f.grip = Layout.Grip(frame, {
            mover = I.key,
            bounds = function()
                local s, ppu = store(), Layout.PxPerUnit()
                local S = tables().settings
                local r = rest(s)
                return S.w.lo * ppu, (S.h.lo + r) * ppu, S.w.hi * ppu, (S.h.hi + r) * ppu
            end,
            onResize = function(w, h)
                local s, ppu = store(), Layout.PxPerUnit()
                local t = tables()
                if s == t.defaults then return end
                s.w = allowedBy(t.settings.w, w / ppu) or s.w
                s.h = allowedBy(t.settings.h, h / ppu - rest(s)) or s.h
                I.Layout()
            end,
        })
    end

    -- A build that raised before the frame's parts were all made starts again on a new frame:
    -- nothing outside holds the old one, and the new button takes its global name. Once they are
    -- made the frame is kept, so a mover or grip that joins on a later try binds to the frame
    -- that shows (Daylight UI registers a mover's key once).
    local function build(parent)
        if f and f.built then return end
        if not (f and f.made) then
            f = nil
            make(parent)
        end
        join()
        f.built = true
    end
    I.Build = function(parent) build(parent) return f end

    -- == Fades (pre-flight (i)) ==
    --
    -- Daylight UI's fade engine runs the frame's fade from the store's fade table (public
    -- me.RegisterFade; its `paint`, `wake` and `whole` fields are undocumented, recorded in
    -- docs/reference/internals.md). The waits reuse Daylight UI's code under ledger 1.9bk, reading
    -- this store: UF.FullHealthAlpha, UF.FullManaAlpha and setFaded
    -- (DaylightUI_UnitFrames/UnitFrames.lua v2.8.2), ns.FadeWake, ns.HealthWake, ns.ManaWake and
    -- ns.WatchMana (Units.lua v2.8.2). With the fields ignored the engine fades by mode alone.

    local function showsMana()
        local kind = game("UnitPowerType", U)
        return not secret(kind) and kind == MANA
    end

    -- Plain mana is read on each change; a secret change only counts as activity (ns.WatchMana).
    local function fadeMana()
        local fd = store().fade
        if not (type(fd) == "table" and fd.fullMana == true) then
            fadeState.manaShort = nil
            return
        end
        local short = false
        if showsMana() then
            local cur, max = UnitPower(U, MANA), UnitPowerMax(U, MANA)
            if plain(cur) and plain(max) then short = cur < max else short = nil end
        end
        fadeState.manaShort, fadeState.manaAt = short, GetTime()
    end
    I.FadeMana = fadeMana

    -- Daylight UI's area for the frame PenUltimate UI's stands in for. A scene or a flight that hushes it hushes the frame.
    local area = "UnitFrames." .. (D.piece or I.key)

    -- The wake: a health change, a mana change, or mana short (ns.FadeWake). In "float" a health
    -- change also shows the frame for max(Player.HEALTH_WAKE, Player.FLOAT_WAKE - delay) seconds.
    -- Daylight UI's own frame gets this from Fade.Wake (an internal) moving its delay anchor, which
    -- never shows a hushed frame; so the float wake stays off during a hush.
    function I.FadeWake()
        local fd = store().fade
        if type(fd) ~= "table" then return false end
        local now = GetTime()
        if fd.mode == "float" and fadeState.healthAt and not Daylight.Hushed(area) then
            local delay = plain(fd.delay) and math.max(0, fd.delay) or 0
            if now - fadeState.healthAt <= math.max(Player.HEALTH_WAKE, Player.FLOAT_WAKE - delay) then return true end
        end
        if fd.fullHealth == true and fadeState.healthAt and now - fadeState.healthAt <= Player.HEALTH_WAKE then return true end
        if fd.fullMana == true then
            if fadeState.manaShort == true then return true end
            local t = fadeState.manaAt
            if t and showsMana() then
                local wait = Player.HEALTH_WAKE
                if type(fadeState.manaShort) == "nil" and fd.fullHealth == true then wait = Player.MANA_QUIET end
                if now - t <= wait then return true end
            end
        end
        return false
    end

    local function fullHealthAlpha(a, hi)
        local c = Player.FadeCurve(a, hi)
        if c then
            local ok, v = Daylight.Guarded(game, "UnitHealthPercent", U, true, c)
            if ok and type(v) ~= "nil" then return v end
        end
        local hp, max = game("UnitHealth", U), game("UnitHealthMax", U)
        if not plain(hp) or not plain(max) then return hi end
        return hp >= max and a or hi
    end

    -- With the health wait on too and mana secret, health takes the curve and mana waits by its
    -- changes (I.FadeWake).
    local function fullManaAlpha(a, hi, health)
        local cur, max = UnitPower(U, MANA), UnitPowerMax(U, MANA)
        if plain(cur) and plain(max) then
            if cur < max then return hi end
            if health then return fullHealthAlpha(a, hi) end
            return a
        end
        if health then return fullHealthAlpha(a, hi) end
        local c = Player.FadeCurve(a, hi)
        if c then
            local ok, v = Daylight.Guarded(game, "UnitPowerPercent", U, MANA, false, c)
            if ok and type(v) ~= "nil" then return v end
        end
        return hi
    end

    -- Paints the fade's alpha m on frame (Daylight UI's setFaded, UnitFrames.lua:6287-6325):
    -- below the frame's opacity, a full wait holds the frame at its opacity until health (or
    -- mana) is full. A secret curve answer goes whole to SetAlpha.
    local function waited(frame, m)
        local fd = store().fade
        fd = type(fd) == "table" and fd or {}
        local health = fd.fullHealth == true
        local mana = fd.fullMana == true and showsMana()
        if health or mana then
            local hi = plain(fd.opacity) and fd.opacity or 1
            if m < hi then
                local a
                if mana then a = fullManaAlpha(m, hi, health) else a = fullHealthAlpha(m, hi) end
                if not plain(a) then
                    if Daylight.Guarded(frame.SetAlpha, frame, a) then return a end
                else
                    m = a
                end
            end
        end
        frame:SetAlpha(m)
        return m
    end

    -- Whether the kept range answer decides the alpha: read or unchecked.
    local function rangeAnswers()
        local r = f and f.range
        return r and (r.read == "read" or r.read == "unchecked") or false
    end

    -- The final alpha of frame from the fade's alpha m and the kept range answer, painted. A
    -- range answer, read or unchecked, takes precedence and the waits apply only where the range
    -- gives none (Daylight UI's paintAlpha, UnitFrames.lua:6476-6508). The fade paint and the
    -- range repaint both come here, so the last paint never depends on which came first.
    local function faded(frame, m)
        fadeState.m = fadeState.m or {}
        fadeState.m[frame] = m
        fadeState.paint = fadeState.paint or {}
        fadeState.paint[frame] = faded
        if D.member and frame == f.frame then
            local A = auras()
            if A then A.Fade(I.RangePaint, m) end
        end
        if rangeAnswers() then return I.RangePaint(frame, m) end
        return waited(frame, m)
    end

    -- Target fades each aura container with the frame (Daylight UI's
    -- Units.lua:1343-1344 and UnitFrames.lua:6573-6599). Party also factors
    -- in row opacity when painting the containers inside its holders above.
    local function auraKids()
        local out = {}
        local A = D.range and not D.member and auras()
        local S = A and A.Set()
        if not S then return out end
        for _, kind in ipairs({ "debuff", "buff" }) do
            if S[kind] then out[#out + 1] = S[kind] end
        end
        return out
    end

    -- The guests' frames, or none.
    function I.GuestKids()
        local mine = guests[I]
        if not mine then return NO_KIDS end
        if not mine[2] then return mine[1].kids() end
        local out = {}
        for _, g in ipairs(mine) do
            for _, kid in ipairs(g.kids()) do out[#out + 1] = kid end
        end
        return out
    end

    -- The frame's fade at alpha m: the frame, and its aura rows and its guest's frames with it.
    function I.FadePaint(frame, m)
        local a = faded(frame, m)
        if f and frame == f.frame then
            for _, kid in ipairs(auraKids()) do faded(kid, m) end
            if guests[I] then
                for _, kid in ipairs(I.GuestKids()) do faded(kid, m) end
            end
        end
        return a
    end

    -- A frame forgotten by the fade and the range: it takes no more paints from them.
    function I.FadeForget(frame)
        if fadeState.m then fadeState.m[frame] = nil end
        if fadeState.paint then fadeState.paint[frame] = nil end
    end

    -- Sets or ends the guest in slot, the combo points' when left out (I.AuraRoom). Its frames
    -- leave the fade and the range when it ends.
    function I.SetGuest(g, slot)
        slot = slot or "combo"
        local mine, was = {}, NO_KIDS
        for _, old in ipairs(guests[I] or NO_KIDS) do
            if old == g then return end
            if old.slot == slot then was = old.kids() else mine[#mine + 1] = old end
        end
        if g then
            g.slot = slot
            mine[#mine + 1] = g
            table.sort(mine, function(a, b) return GUESTS[a.slot] < GUESTS[b.slot] end)
        end
        guests[I] = mine[1] and mine or nil
        for _, kid in ipairs(was) do I.FadeForget(kid) end
    end

    -- The guest's frames painted now with the frame's last fade alpha and range answer.
    function I.GuestPaint()
        local m = f and fadeState.m and fadeState.m[f.frame]
        if type(m) ~= "number" then return end
        for _, kid in ipairs(I.GuestKids()) do faded(kid, m) end
    end

    -- A part with a fade of its own that dims with the frame's range (the cast bar): its alpha m
    -- times the range answer.
    function I.RangeKid(frame, m)
        fadeState.m = fadeState.m or {}
        fadeState.m[frame] = m
        fadeState.paint = fadeState.paint or {}
        fadeState.paint[frame] = I.RangeKid
        return I.RangePaint(frame, m)
    end

    -- The opacity the frame's fade area ("fade", "powerFade", "castFade" or "swingFade") draws at while
    -- it is not faded.
    function I.Opacity(area)
        return Daylight.FadeOpacity("instances." .. (o.shows or I.key) .. "." .. area, I.Settings()[area])
    end

    -- A Settings Preview at the opacity its frame has while shown: it is never faded, so there is
    -- always something to look at.
    function I.Rest()
        if not o.shows then return end
        local m = I.Opacity("fade")
        I.FadePaint(f.frame, m)
        if f.powerHolder then f.powerHolder:SetAlpha(I.OwnFade() and I.Opacity("powerFade") or m) end
        if I.cast and I.cast.holder then I.cast.holder:SetAlpha(I.Opacity("castFade")) end
        if not (I.swing and I.swing.holder) then return end
        local a = I.Opacity("swingFade")
        I.swing.holder:SetAlpha(a)
        for _, lane in pairs(I.swing.lanes) do
            if lane.pod then lane.pod:SetAlpha(a) end
        end
    end

    -- == Range (Daylight UI's readRange and paintAlpha, UnitFrames.lua, as behavior) ==
    --
    -- A description with range (D.range) dims its frame by Daylight UI's range rows (range.enabled,
    -- range.alpha, range.spell; TQ13): a group member by the healer's spell or UnitInRange,
    -- anyone else by the picked spell only. A secret answer goes to SetAlphaFromBoolean. The
    -- reading runs five times a second on a driver under the frame, so it stops with it.

    local RANGE_TICK = 0.2

    -- Your party or raid, never you or your own pet (UF.InGroup, UnitFrames.lua:6332-6336): the
    -- game's check reads a pet as out of range beside you.
    local function inGroup()
        for _, who in ipairs({ "player", "pet" }) do
            local same = game("UnitIsUnit", U, who)
            if not secret(same) and same == true then return false end
        end
        local party, raid = game("UnitInParty", U), game("UnitInRaid", U)
        return (not secret(party) and party == true) or plain(raid) or false
    end
    local function knownRangeSpell(spells)
        local cls = Player.OwnClass()
        if secret(cls) or type(cls) ~= "string" then return nil end
        local list = (spells or Player.RANGE_SPELLS)[cls]
        local book = rawget(_G, "C_SpellBook")
        if not (list and type(book) == "table" and type(book.IsSpellKnown) == "function") then return nil end
        for _, id in ipairs(list) do
            local known = book.IsSpellKnown(id)
            if not secret(known) and known == true then return id end
        end
        return nil
    end

    -- The helpful spell that asks a friendly target's range: the one picked on the Target's
    -- Visibility tab, or by default the class's first one the player knows. Nil when there is none.
    function I.FriendSpell()
        local pick = store().rangeFriend
        if not secret(pick) and type(pick) == "string" and pick ~= "auto" then return tonumber(pick) end
        return knownRangeSpell(Player.FRIEND_SPELLS)
    end

    -- Asks by id, then by the spell's name when the id gives no answer. The range card keeps the
    -- rank the spellbook showed when it was picked, and the name reaches the rank the player
    -- knows now (Daylight UI's nameplate range asks by name for this, Range.lua:13-15).

    local function spellInRange(id)
        local S = rawget(_G, "C_Spell")
        if not (id and type(S) == "table" and type(S.IsSpellInRange) == "function") then return nil end
        local v = S.IsSpellInRange(id, U)
        if secret(v) or type(v) ~= "nil" or type(S.GetSpellName) ~= "function" then return v end
        local name = S.GetSpellName(id)
        if secret(name) or type(name) ~= "string" or name == "" then return nil end
        return S.IsSpellInRange(name, U)
    end

    -- The player on any token: "player", or the raid token the roster gives them. A secret
    -- answer reads as someone else.
    local function isSelf()
        if U == "player" then return true end
        local same = game("UnitIsUnit", U, "player")
        return not secret(same) and same == true
    end

    -- The range answer: "none" (no dim), "unchecked" (full) or "read" with the answer (maybe
    -- secret, never compared here but for a plain one).
    function I.ReadRange()
        if D.member and (not U or (f and f.memberState) or isSelf()) then return "none" end
        if not D.range or (fx and o.sealed) then return "none" end
        local enabled = Daylight.Setting("UnitFrames", "range.enabled")
        if secret(enabled) or enabled ~= true or not I.Present() then return "none" end
        if D.member and fx then return "read", fx.inRange end
        -- Header tokens are already group units, even if the game hides
        -- membership. Never try an enemy spell against them.
        if not D.member and not inGroup() then
            local pick = tonumber(Daylight.Setting("UnitFrames", "range.spell") or "")
            local v = spellInRange(pick)
            if secret(v) or type(v) ~= "nil" then return "read", v end

            -- A harmful spell gives no answer for a friend. A target the player cannot attack
            -- then takes a helpful spell; a secret UnitCanAttack is no answer.

            local attack = Player.Attackable(U)
            if not secret(attack) and attack == false then
                v = spellInRange(I.FriendSpell())
                if secret(v) or type(v) ~= "nil" then return "read", v end
            end
            return "none"
        end
        -- Prefer the group heal. Classes without one can still have a
        -- helpful spell, such as Arcane Intellect, in the Target's list.
        local id = knownRangeSpell()
        if D.member and not id then id = I.FriendSpell() end
        local v = spellInRange(id)
        if secret(v) or type(v) ~= "nil" then return "read", v end
        local inRange, checked = game("UnitInRange", U)
        if secret(checked) or checked == true then return "read", inRange end
        return "unchecked"
    end

    local function rangeAlpha()
        if D.member then
            local own = Daylight.Setting("UnitFrames", "range.groupOwn")
            if not secret(own) and own == true then
                local group = Daylight.Setting("UnitFrames", "range.alphaGroup")
                if plain(group) then return group end
            end
        end
        return Daylight.Setting("UnitFrames", "range.alpha")
    end

    -- Paints frame's alpha m times the kept range answer.
    function I.RangePaint(frame, m)
        local r = f and f.range
        if not (r and r.read == "read") then
            frame:SetAlpha(m)
            return m
        end
        -- Share the member's saved setting across the tile, both rows and cue.
        local dim = r.dim
        if not D.member then dim = rangeAlpha() end
        dim = plain(dim) and math.max(0, math.min(1, dim)) or 1
        if secret(r.v) then
            if Daylight.Guarded(frame.SetAlphaFromBoolean, frame, r.v, m, m * dim) then return m end
            frame:SetAlpha(m)
            return m
        end
        local a = m * (r.v == true and 1 or dim)
        frame:SetAlpha(a)
        return a
    end

    -- Reads the range and paints the frame and every part that dims with it again when the
    -- answer or Daylight UI's range alpha changed (a secret answer each time, since it cannot be
    -- compared): the detached power bar, the aura rows and the cast bar.
    function I.Range()
        if not (f and D.range) then return end
        -- Sight can change without a change in spell range or range fading.
        local A = D.member and auras()
        if A and A.Sight then A.Sight() end
        local read, v = I.ReadRange()
        local dim = rangeAlpha()
        if secret(dim) then dim = nil end
        local r = f.range or {}
        if r.read == read and r.dim == dim and not secret(v) and not secret(r.v) and r.v == v then return end
        f.range = { read = read, v = v, dim = dim }

        local ms, how = fadeState.m or {}, fadeState.paint or {}
        local base = ms[f.frame] or 1
        local function repaint(frame, m, default)
            local paint = how[frame] or default
            paint(frame, m)
        end
        repaint(f.frame, base, faded)
        if f.powerHolder then repaint(f.powerHolder, ms[f.powerHolder] or 1, faded) end
        for _, kid in ipairs(auraKids()) do repaint(kid, ms[kid] or base, faded) end
        if guests[I] then
            for _, kid in ipairs(I.GuestKids()) do repaint(kid, ms[kid] or base, faded) end
        end
        for _, p in ipairs(parts or {}) do
            local h = p.cast and p.cast.holder
            -- A member's strip lives inside the tile and inherits its fade.
            if h and not D.member then repaint(h, ms[h] or 1, I.RangeKid) end
        end
    end

    -- While range fading is on, a running frame draws as one picture, so it fades whole and no piece shows through another
    -- (Daylight UI's paintAlpha, UnitFrames.lua:6481). Daylight UI changes that out of combat only, so it is asked for before
    -- any range answer: a first one in a fight would leave the frame lit while its rows and cast bar dim. A Settings Preview never is: a frame
    -- with a buffer of its own keeps no opacity of what holds it, so it would show while its page is still being made.
    function I.RangeWhole()
        if I.alone or not (f and D.range) then return end
        local set = Daylight.Setting("UnitFrames", "range.enabled")
        local on = f.running == true and not secret(set) and set == true
        if f.rangeWhole == on then return end
        f.rangeWhole = on
        for _, frame in ipairs({ f.frame, f.powerHolder }) do Daylight.FadeWhole(frame, "puui:range", on) end
    end
    local function rangeDriver()
        if not D.range or (D.member and fx) or (fx and o.sealed) then return end
        if D.rangeShared then
            local s = rangeShared[D] or { tiles = {} }
            rangeShared[D], s.tiles[I] = s, true
            -- A stopped tile leaves the ticker until it starts again. The ticker ends with the
            -- last running tile and starts again with the next.
            s.ticker = s.ticker or C_Timer.NewTicker(RANGE_TICK, function()
                local any = false
                for it in pairs(s.tiles) do
                    if it.RangeTick() then any = true else s.tiles[it] = nil end
                end
                if not any then
                    s.ticker:Cancel()
                    s.ticker = nil
                end
            end)
            return
        end
        if f.rangeDriver then return end
        local d = CreateFrame("Frame", nil, f.frame)
        local wait = 0
        d:SetScript("OnUpdate", function(_, dt)
            wait = wait - dt
            if wait > 0 then return end
            wait = RANGE_TICK
            I.Range()
        end)
        f.rangeDriver = d
    end

    -- One shared range tick: reads the range while the tile runs and shows. True while it runs.
    function I.RangeTick()
        if not (f and f.running) then return false end
        if f.frame:IsVisible() then I.Range() end
        return true
    end

    -- == The power bar's own fade (Units.lua v2.8.2 ns.OwnFade, ns.PowerEndsCap, watchEnds;
    -- UnitFrames.lua UF.PowerEndsAlpha, endsCurve, paintEnds; reused under ledger 1.9bk) ==
    --
    -- A detached bar with its own fade leaves the frame's area for one of its own. "Fade when
    -- empty" and "Fade when full" fade it while its power rests at an end, whatever Visible says,
    -- its delay after it got there. Plain power is read each tick; secret power waits for its
    -- events to go quiet and leaves the end to the game's curve at paint time. The public call
    -- hands the cap no goal (API.lua v2.8.2 View.RegisterFade), so paintEnds' goal test is left out.

    local ends = {}

    function I.OwnFade()
        local st = store()
        return type(f) ~= "nil" and type(f.px) ~= "nil" and f.px.free == true and st.powerOwnFade == true
    end

    local function watchEnds(on)
        local w = f.endsWatch
        if ((w and w.on) or false) == on then return end
        if not w then
            w = CreateFrame("Frame")
            w:SetScript("OnEvent", function(_, e, _, kind)
                if e == "UNIT_POWER_FREQUENT" then
                    if not secret(kind) and type(kind) ~= "nil" then
                        local _, token = game("UnitPowerType", U)
                        if not secret(token) and type(token) ~= "nil" and token ~= kind then return end
                    end
                else
                    ends.since = nil
                end
                ends.at = GetTime()
            end)
            f.endsWatch = w
        end
        w.on = on
        if on then
            w:RegisterUnitEvent("UNIT_POWER_FREQUENT", U)
            w:RegisterUnitEvent("UNIT_DISPLAYPOWER", U)
        else
            w:UnregisterAllEvents()
            for key in pairs(ends) do ends[key] = nil end
        end
    end

    -- The power area's cap: its faded opacity while the power rests at an end, else nil. A
    -- stopped frame watches nothing, and its settings are not made for the asking.
    function I.PowerCap()
        if not f.running then
            watchEnds(false)
            return nil
        end
        local t = store().powerFade
        t = type(t) == "table" and t or {}
        local empty, full = t.empty == true, t.full == true
        local on = (empty or full) and I.OwnFade()
        watchEnds(on)
        if not on then return nil end
        ends.on, ends.empty, ends.full = false, empty, full
        local opacity = plain(t.opacity) and t.opacity or 1
        local alpha = math.max(0, math.min(opacity, plain(t.alpha) and t.alpha or 0))
        local delay = plain(t.delay) and math.max(0, t.delay) or 0
        local now = GetTime()
        local v, max = game("UnitPower", U), game("UnitPowerMax", U)
        local quiet
        if plain(v) and plain(max) then
            ends.secret = false
            if not ((empty and v <= 0) or (full and max > 0 and v >= max)) then
                ends.since = nil
                return nil
            end
            ends.since = ends.since or now
            quiet = now - ends.since >= delay
        else
            ends.secret, ends.since = true, nil
            quiet = now - (ends.at or 0) >= delay
        end
        if not quiet then return nil end
        ends.on = true
        return alpha
    end

    -- Paints the power area's alpha m: a range answer takes precedence (faded); else with secret
    -- power resting at an end, the game decides through the ends curve; otherwise m as is.
    function I.PowerPaint(frame, m)
        fadeState.m = fadeState.m or {}
        fadeState.m[frame] = m
        fadeState.paint = fadeState.paint or {}
        fadeState.paint[frame] = I.PowerPaint
        if ends.on and ends.secret and not rangeAnswers() then
            local t = store().powerFade
            local hi = type(t) == "table" and plain(t.opacity) and t.opacity or 1
            if m < hi then
                local c = Player.EndsCurve(m, hi, ends.empty, ends.full)
                if c then
                    local ok, a = Daylight.Guarded(game, "UnitPowerPercent", U, nil, false, c)
                    if ok and type(a) ~= "nil" and Daylight.Guarded(frame.SetAlpha, frame, a) then return a end
                end
            end
        end
        return I.RangePaint(frame, m)
    end

    -- Every fade wait read again from the unit now there (a new occupant): no health or mana
    -- change seen on it yet, mana short by its own reading, and the power bar's end wait
    -- counted from its arrival. Nothing the old unit did holds the frame.
    function I.FreshHolds()
        fadeState.healthAt = nil
        fadeMana()
        fadeState.manaAt = nil
        ends.since, ends.at, ends.on, ends.secret = nil, GetTime(), false, nil
    end

    -- Registers the frame's fade and the detached bar's own once (production only; the lab and
    -- the preview never fade). The frame's area holds the detached bar unless it fades alone.
    -- Registering a key again replaces it, so a failed pair is registered whole on the next start.
    local function registerFade()
        if f.fadeOn or not o.fade then return end
        local list, mine = {}, {}
        local base = "instances." .. I.key
        local frameFade = Daylight.RegisterFade({ key = I.key, scope = "PenUltimateUI", path = base .. ".fade",
            frames = function()
                local n = 0
                local function add(frame) n = n + 1; list[n] = frame end
                if f.frame:IsShown() then
                    add(f.frame)
                    local h = f.powerHolder
                    if h and h:IsShown() and not I.OwnFade() then add(h) end

                    -- The guest's frames are the area's too, so the mouse over one wakes it.

                    for _, kid in ipairs(I.GuestKids()) do add(kid) end
                end
                for i = #list, n + 1, -1 do list[i] = nil end
                return list
            end,
            paint = function(frame, a) I.FadePaint(frame, a) end, whole = true, wake = function() return I.FadeWake() end }, area)
        local powerFade = Daylight.RegisterFade({ key = powerMover, scope = "PenUltimateUI", path = base .. ".powerFade",
            frames = function()
                local h = f.powerHolder
                mine[1] = (h and h:IsShown() and I.OwnFade()) and h or nil
                return mine
            end,
            cap = function() return I.PowerCap() end, paint = function(frame, a) I.PowerPaint(frame, a) end, whole = true,
            float = false }, area)
        f.fadeOn = frameFade and powerFade
    end

    -- Stores one field of the frame's fade ("fade") or the power bar's ("powerFade").
    function I.SetFade(area, field, value)
        local spec = Player.FADE_FIELDS[field]
        local st, defaults = store(), tables().defaults
        if not spec or st == defaults or type(st[area]) ~= "table" or type(defaults[area]) ~= "table"
            or type(defaults[area][field]) == "nil" then return false end
        if type(value) == "nil" then value = defaults[area][field] end
        local v = allowedBy(spec, value)
        if type(v) == "nil" then return false end
        st[area][field] = v
        if field == "fullMana" then fadeMana() end
        return true
    end

    -- == Lifecycle ==

    -- Daylight UI's colors.* rows restyle the predictions, the ghosts and the auras' dispel colors; its aura
    -- lists reach the aura rows (public SettingChanged). The aura rows hear its style repaint themselves (PlayerAuras).
    local function onSetting(scope, path)
        if type(path) ~= "string" or not f then return end
        if scope == "general" and path == "motion" then return driveLook() end
        if scope == "general" and path == "numbers" then
            Player.ForgetNumbers()
            return I.Refresh()
        end
        if scope == "general" and (path == "rpNames" or path:find("^lastNames")) then return I.Renamed() end

        if scope ~= "UnitFrames" then return end

        -- A secondary unit follows its own Daylight UI rows (D.follows: full path -> key) where
        -- the store holds no value of its own, and its fill direction (D.fill).

        local key = D.follows and D.follows[path]
        if key then
            changed(key)
            return I.Redraw(key)
        end
        if D.fill and D.piece and path == D.piece .. ".reverseFill" then return I.Orient() end
        if path:find("^colors%.") then
            stylePrediction()
            if f.px then layPrediction(f.px) end
            I.Refresh()
            ghostColors()
            local A = path:find("^colors%.dispel") and auras()
            if A and A.Repaint then A.Repaint() end
        elseif path:find("^auraLists") and not D.member and auras() then
            auras().ListsChanged()
        elseif path:find("^range%.") then
            I.RangeWhole()
            I.Range()
        end
    end

    -- The fill's origin again (D.fill changed): the material, the strip, the predictions and the
    -- ghosts that are not the material's own.
    function I.Orient()
        if not f then return end
        for _, bar in ipairs({ f.health, f.power }) do
            local g = bar.ghost
            if g and g.helper and not g.own then
                fillFromRight(g.helper, I.FillRight() and (bar ~= f.power or Player.PowerOnMaterial(f.values)))
            end
        end
        if f.px then layPrediction(f.px) end
        I.Colors()
        I.Predict()
    end

    -- Each handle is kept as soon as it is made, so a failed second one leaves the first to release.
    -- A Settings Preview takes none: its page draws it again (Workspace, SettingChanged and StyleChanged).
    local function listen()
        if I.alone or f.handles or not (ns.me and ns.me.On) then return end
        local hs = {}
        f.handles = hs
        hs[#hs + 1] = ns.me.On("StyleChanged", function()
            Player.ForgetNumbers()
            I.Colors()
            I.Health()
            I.Power()
        end)
        hs[#hs + 1] = ns.me.On("SettingChanged", onSetting)
        hs[#hs + 1] = ns.me.On("UnlockChanged", function() I.Cap() end)
    end

    local function unlisten()
        local hs = f.handles
        f.handles = nil
        for _, h in ipairs(hs or {}) do Daylight.Release(h) end
    end

    -- The piece scale Daylight UI's player frame had, once, on PenUltimate UI's mover (first adoption).
    local function adoptScale()
        local v
        if o.spot then
            v, spotScale = spotScale, nil
        else
            v, scaleToAdopt = scaleToAdopt, nil
        end
        local key = Layout.MoverKey(I.key)
        if type(v) == "nil" or type(Daylight.Mover.SavedScale(key)) ~= "nil" then return end
        Daylight.Mover.SetPieceScale(key, v)
    end

    -- Gives the frame scale v on its mover. Before the frame is made it is saved for it, 100% too, so the frame
    -- does not start at the scale of Daylight UI's.
    function I.SetScale(v)
        if not o.mover then return false end
        local key = Layout.MoverKey(I.key)
        if f then return Daylight.Mover.SetPieceScale(key, v) end
        return Daylight.Mover.SaveScale(key, v, true)
    end

    -- Shows the frame while its unit is there and hides it otherwise; the detached power bar
    -- follows the frame. A secure frame always shows; its unit's presence is the game's.
    -- A secure frame of a unit that comes and goes (D.watch) shows by the game's unit watch,
    -- registered out of combat with its first answer set at once; the parts outside the button
    -- follow its OnShow and OnHide. The watch is FrameXML's (SecureStateDriver.lua), absent from
    -- the API index; Daylight UI's target frame uses it (Units.lua ns.SetEnabled).
    showPresent = function()
        if o.secure and D.watch then
            local watch = rawget(_G, "RegisterUnitWatch")
            if not f.unitWatch and not InCombatLockdown() then
                if type(watch) == "function" then
                    watch(f.frame)
                    f.unitWatch = true
                end
                f.frame:SetShown(I.Present())
            end
        elseif o.secure then
            return f.frame:Show()
        else
            f.frame:SetShown(I.Present())
        end
        I.PowerShown()
    end

    -- The detached power bar and its mover follow the frame: shown and in unlock mode while the
    -- frame shows with the bar free. The holder is a plain frame and Daylight UI places a mover
    -- after the fight (Movers.Apply), so this runs in a fight too.
    function I.PowerShown()
        if not (f and f.powerHolder) then return end
        local on = f.px and f.px.free == true and f.frame:IsShown() or false
        ns.Passage.Frame(f.powerHolder, on)
        if o.mover then Layout.Active(powerMover, on) end
    end

    local function registerEvents()
        local ev = f.events
        if o.events ~= false then
            unitEvents()
            for _, e in ipairs(D.events or {}) do ev:RegisterEvent(e) end
            for e, unit in pairs(D.swapOn or {}) do ev:RegisterUnitEvent(e, unit) end
            -- A polled unit (D.poll) gets no unit events and draws no hit flash.

            if not D.member and not D.poll and not f.combatWatch then f.combatWatch = Player.WatchCombat(f.combat, U) end
        end
    end

    -- A unit the game sends no unit events for (D.poll: seconds a read; the target of target)
    -- is read on a driver under the frame, so it reads only while the frame shows: its health
    -- each read, everything every Player.POLL_FULL reads, as Daylight UI's UF.EnablePolling.
    -- A poll starts no ghost wait (I.Health without a hit). A pair key of nil (a missing or
    -- secret class) is never cached, so the colors read again on each full read. An instance
    -- with no events (a Settings Preview) is never polled.
    function I.Poll(full)
        if not (f and f.running) then return end
        if not full then return I.Health() end
        local key = I.PairKey()
        if type(key) == "nil" or key ~= f.pairKey then I.Colors() end
        I.Refresh()
    end

    -- The first read waits one period (start reads everything). Time past a period counts
    -- toward the next, so reads keep their rate at any frame rate; a long stall reads once.
    function I.PollDriver()
        if not D.poll or o.events == false or f.pollDriver then return end
        local d = CreateFrame("Frame", nil, f.frame)
        local wait, n = D.poll, 0
        d:SetScript("OnUpdate", function(_, dt)
            wait = wait - dt
            if wait > 1e-6 then return end
            wait = wait + D.poll
            if wait < 0 then wait = D.poll end
            n = n % Player.POLL_FULL
            I.Poll(n == 0)
            n = n + 1
        end)
        f.pollDriver = d
    end

    -- Events on, click-casting on, shown, laid out and read, auras placed.
    local function start()
        if not I.alone then live[I] = true end
        f.running = true
        registerEvents()
        if o.secure and not f.clickCast then f.clickCast = Daylight.ClickCast(f.frame) end
        if o.mover then
            if not f.watch then f.watch = Layout.Watch({ I.key }, I.Placed) end
            if not f.powerWatch then f.powerWatch = Layout.Watch({ powerMover }, I.Placed) end
            Layout.Active(I.key, true)
            adoptScale()
        end
        listen()
        if draws.druidMana and not I.alone then Daylight.DruidBars.Watch(I, I.DruidBarsChanged) end
        I.RangeWhole()
        rangeDriver()
        I.PollDriver()
        showPresent()
        fighting = InCombatLockdown() == true
        f.regen.lastMana = plainMana()
        fadeMana()
        registerFade()
        I.Layout()
        local A = auras()
        if A and A.Apply then A.Apply(f.frame, store()) end
        timing("Start")
        I.Rest()
    end

    -- The frame hidden and every event, watcher, listener, binding, timer and aura row let go.
    -- Each step runs on its own, so one that raises or meets a half-built part skips none of the
    -- others.
    local releases = {
        function()
            for _, p in ipairs(parts or {}) do
                if p.Stop then Daylight.Run(p.Stop) end
            end
        end,
        function() f.events:UnregisterAllEvents() end,
        function() if not I.alone then Daylight.DruidBars.Watch(I, nil) end end,
        function()
            local w = f.combatWatch
            f.combatWatch = nil
            if w then w:UnregisterAllEvents() end
        end,
        function() flashOff() end,
        function()
            local h = f.clickCast
            f.clickCast = nil
            if h then Daylight.Release(h) end
        end,
        function()
            local unwatch = rawget(_G, "UnregisterUnitWatch")
            if f.unitWatch and not InCombatLockdown() and type(unwatch) == "function" then
                unwatch(f.frame)
                f.unitWatch = nil
            end
        end,
        function() f.frame:Hide() end,
        function()
            local A = auras()
            if A then A.Hide() end
        end,
        function() I.RegenStop() end,
        function()
            for _, bar in ipairs({ f.health, f.power }) do
                if bar.ghost then stopGhost(bar.ghost) end
            end
        end,
        function()
            f.status.pvpOn = false
            I.PvPTimer()
        end,
        function() if f.powerHolder then f.powerHolder:Hide() end end,
        function()
            if not f.endsWatch then return end
            f.endsWatch.on = false
            f.endsWatch:UnregisterAllEvents()
        end,
        function() unlisten() end,
        function()
            local w = f.watch
            f.watch = nil
            if w then Layout.Unwatch(w) end
        end,
        function()
            local w = f.powerWatch
            f.powerWatch = nil
            if w then Layout.Unwatch(w) end
        end,
        function() if o.mover then Layout.Active(I.key, false) end end,
        function() if o.mover then Layout.Active(powerMover, false) end end,
    }

    local function stop()
        if not pending.apply then live[I] = nil end
        if not f then return end
        f.running = false
        local shared = rangeShared[D]
        if shared then shared.tiles[I] = nil end
        for _, step in ipairs(releases) do Daylight.Run(step) end
        I.RangeWhole()
        if D.range then f.range = nil end
    end

    -- A secure header owns the button and its unit. Only its plain child follows an assignment.
    -- All reads close over U. Rebind the event filter before swapping, including in combat.
    if D.member then
        function I.SetUnit(unit, relayout)
            if secret(unit) or type(unit) ~= "string" or unit == "" then
                if f.running then stop() end
                U, I.unit, o.unit = nil, nil, nil
                -- Prime even the empty header slots before a possible combat join.
                if relayout then I.AuraRoom() end
                return
            end
            local changed = unit ~= U
            U, I.unit, o.unit = unit, unit, unit
            if not f.running then
                f.range = nil
                start()
                I.Range()
            else
                unitEvents(true)
                if relayout then I.Layout() end
                if changed or not relayout then I.Swap() end
            end
        end
    end

    -- Why the live frame is not showing, or nil while it shows.
    local why = "the " .. noun .. " is off"

    -- The Daylight UI piece a stand-in instance takes for its unit, or nil.
    local piece = o.standIn and type(D.piece) == "string" and D.piece or nil
    local applying = false

    -- Gives Daylight UI's frame back while PenUltimate UI holds it. A frame the player switched back
    -- on is already theirs, and its yield stays so no later pass of this Apply takes it again.
    local function giveBack()
        if piece and Daylight.Holds(piece) then Daylight.Give(piece) end
    end

    local function apply()
        if InCombatLockdown() then
            pending.apply = true
            live[I] = true
            why = "the change waits for the fight to end"
            return
        end
        pending.apply = false
        if not piece then
            why = "this unit stands in for no Daylight UI frame"
            return stop()
        end
        if not ns.IsOn("enabled") or not ns.IsOn(D.enabled) then
            why = not ns.IsOn("enabled") and "PenUltimate UI is turned off (Enabled)" or "the " .. noun .. " is off"
            Daylight.Give(piece)
            return stop()
        end

        -- A unit whose frame stays Daylight UI's in this game, and why.

        if D.stays then
            why = D.stays
            Daylight.Give(piece)
            return stop()
        end
        if not Daylight.Take(piece, function() I.Apply() end) then
            local yielded, by = Daylight.Yielded(piece)
            if by == "player" then
                why = "the player turned Daylight UI's " .. noun .. " back on"
            elseif by then
                why = by .. " switched Daylight UI's " .. noun .. " back on"
            elseif yielded then
                why = "something switched Daylight UI's " .. noun .. " back on (the player, a profile or another addon)"
            elseif Daylight.Setting("UnitFrames", piece .. ".enabled") == true then
                local info = Daylight.SettingInfo("UnitFrames", piece .. ".enabled")
                local by = info and info.heldBy
                if type(by) == "string" and by ~= "" then
                    why = by .. " keeps Daylight UI's " .. noun .. " switched on"
                else
                    why = "Daylight UI's " .. noun .. " stayed on when PenUltimate UI asked for it"
                end
            else
                why = "Daylight UI's " .. noun .. " is off"
            end
            return stop()
        end
        build()
        if o.mover and not f.joined then
            why = "Daylight UI did not register the " .. noun .. "'s mover"
            giveBack()
            return stop()
        end

        -- The live frame is the player's unit button: it shows only with its click-cast
        -- bindings. Without them Daylight UI's frame goes back and nothing is held, so the
        -- next Apply starts clean.

        if o.secure and not f.clickCast then
            f.clickCast = Daylight.ClickCast(f.frame)
            if not f.clickCast then
                why = "click casting could not be registered with Daylight UI"
                giveBack()
                return stop()
            end
        end
        start()
        why = nil
    end

    -- After an error anywhere in apply: nothing held, the frame hidden, the reason kept.
    local function unwind()
        why = "the " .. noun .. " raised an error (reported once)"
        giveBack()
        stop()
    end

    -- Shows PenUltimate UI's frame while the stand-in is held and its bindings are registered; off
    -- gives Daylight UI's frame back. No frame shows when Daylight UI's was off, was not taken,
    -- the player turned it back on, or click casting was refused. In a fight everything waits
    -- for its end. A call made while one is under way is noted and runs once that one ends, so
    -- a change made from a callback still lands. A caller that asks again on every pass gets
    -- at most RERUNS more passes; the last pass's state stands.
    --
    -- An error is reported once, unwound and ends this Apply: calls queued during it are dropped
    -- and its reason stands until the next Apply from outside.
    local RERUNS = 2
    local again = false

    function I.Apply()
        Player.WatchRegen()
        if applying then
            again = true
            return
        end
        applying = true
        local passes = 0
        repeat
            again = false
            passes = passes + 1
            if not Daylight.Run(apply) then
                Daylight.Run(unwind)
                again = false
            end
        until not again or passes > RERUNS
        applying, again = false, false
    end

    function I.Why() return why end

    -- A frame that takes no stand-in (the Settings Preview, the lab): built on parent and shown.
    -- The lab's instance is built out of combat (pre-flight (n)).
    function I.Start(parent)
        build(parent)
        start()
        return f
    end

    function I.Stop() stop() end

    function I.StoodIn() return (o.standIn and piece and Daylight.Holds(piece)) or false end
    function I.Frame() return f end
    function I.Running() return type(f) ~= "nil" and f.running == true end
    function I.Pending() return pending.apply, pending.layout end

    -- The fight's end: work it held back.
    function I.RegenEnded()
        if f then fadeMana() end
        if pending.apply then return I.Apply() end
        if pending.layout then return I.Layout() end
        if f and f.frame:IsShown() and f.grip then f.grip.Place() end
    end

    function I.RegenBegan()
        if f and f.grip then f.grip:Hide() end
    end

    -- == Settings and resets ==

    -- A shown caption stands above the rail's top. When a rail key moves that top (offset,
    -- height, on), the caption follows at once on the last layout, in a fight too; the mover's
    -- head room follows with the next full layout.
    function I.LiftCaption(key)
        if not (D.caption and f.px and type(key) == "string" and key:sub(1, #RAIL) == RAIL) then return end
        local st = store()
        if st["caption.show"] == true then I.PlaceCaption(st, f.px, railFrame(st, f.px)) end
    end

    -- Redraws what key changes. The signals and the look sit on non-protected regions, so their
    -- places and styles change in a fight too; only the button's own layout waits (I.Layout).
    local function redraw(key)
        if not f then return end
        if Player.TIMING[key] then
            -- Under the row the cast's and swing's places are the frame's: it lays out first.
            if Player.ROW_KEYS[key] and store().arrangement ~= "stack" then I.Layout() end
            timing("Redraw", key)
            return I.AuraRoom()
        end
        if Player.LAYOUT_KEYS[key] or key == "showPower" then return I.Layout() end

        -- A rail's offsets move that rail alone, in a fight too: it sits on no protected region.

        if Player.RAIL_OFFSETS[key] then
            f.railDirty = true
            I.Rail()
            I.GuestRoom(I.Room())
            if D.caption and key == RAIL .. "y" and store()["caption.show"] == true then
                I.LiftCaption(key)
                I.Layout()
            end
            return
        end

        -- The detached bar moving between the frame's fade and its own starts from full opacity;
        -- the area it joins paints it at its next step.

        if key == "powerOwnFade" then
            if f.powerHolder then f.powerHolder:SetAlpha(1) end
            return
        end
        local A = auras()
        if A and (ns.PlayerAuras.KEYS[key] or tables().kind[key] == "auras") then return A.Apply(f.frame, store()) end
        if not f.px then return end

        -- The unit's own threat stroke (D.threat "mob") draws again with its new look.

        if D.threat == "mob" and tables().group[key] == "aggro" then
            f.aggroFresh = false
            if I.signals then I.signals.Repaint() end
            return I.Threat()
        end
        if I.signals and tables().group[key] == "extras" then return I.signals.Changed() end
        if predicts(key) then
            stylePrediction()
            layPrediction(f.px)
            return I.Predict()
        end
        if key == "regenSweep" and store().regenSweep == "off" then I.RegenStop() end
        if key == "costPreview" then I.Cost(costSpell()) end
        if key == "druidMana" then I.Split() end
        if key == "regenTicks" then f.regen.lastMana = plainMana() end

        -- A paint-only property repaints the frame in place; nothing moves.

        local kind, group = tables().kind[key], tables().group[key]
        if kind == "appearance" and Player.PAINT_GROUPS[group] then
            I.Colors()
            if group == "ghost" then I.Health() end
            return
        end

        -- Text and level placement sit on the non-protected text layer, but they are placed with
        -- the button, so in a fight they wait for its layout at the fight's end.

        if kind == "appearance" or kind == "content" or key == "preset" then
            if not (o.secure and InCombatLockdown()) then
                place()

                -- The unit's own threat stroke follows the frame's new shape, as after a layout.

                if D.threat == "mob" then
                    f.aggroFresh = false
                    I.Threat()
                end
            else

                -- The rail sits on the non-protected layer: it follows the setting now, on the
                -- last layout, and its room follows with the layout after the fight.

                pending.layout = true
                f.railPlan, f.railDirty = nil, true
                I.LiftCaption(key)
                I.Colors()
            end
            return I.Refresh()
        end
        I.Colors()
        I.Refresh()
    end
    I.Redraw = redraw

    -- Puts one key back to its default (the preset's for an appearance key; never Daylight UI's
    -- value) and redraws.
    function I.Reset(key)
        local t = tables()
        if not t.settings[key] then return false end
        local st = store()
        if st == t.defaults then return false end
        Layout.Reset(st, t.defaults, { key })
        changed(key)
        redraw(key)
        return true
    end

    -- Stores one key (Player.SETTINGS) and redraws. nil resets it. False when refused.
    function I.Set(key, value)
        if type(value) == "nil" then return I.Reset(key) end
        local t = tables()
        local v = allowedBy(t.settings[key], value)
        if type(v) == "nil" then return false end
        local st = store()
        if st == t.defaults then return false end
        st[key] = v
        changed(key)
        redraw(key)
        return true
    end

    -- Draws key's value from the store as I.Set does once it wrote it: a Settings Preview whose
    -- store a held slider wrote.
    function I.Redraw(key)
        changed(key)
        redraw(key)
    end

    -- The independent resets of docs/product.md 7.4: "position", "size" (width, health, gap and
    -- power), "scale", "appearance" (Reset to Preset: every appearance key follows the chosen
    -- preset again; ledger 1.9bj), an element group's name (that element's appearance), "preset"
    -- (the preset choice) and "component" (all of PenUltimate UI's customization, the preset
    -- included). None touches a Daylight UI value. Scale and position need the frame's mover.
    function I.ResetPart(part)
        changed()
        if part == "component" then
            local a = I.ResetPart("size")
            I.ResetPart("appearance")
            I.ResetPart("preset")
            I.ResetPart("architecture")
            for _, kind in ipairs({ "content", "signals", "fade", "auras" }) do I.ResetPart(kind) end
            I.ResetPart("position")
            I.ResetPart("scale")
            return a
        end
        if part == "scale" then
            local ok = I.SetScale(1)
            I.Layout()
            return ok
        end
        if part == "position" then
            local t = tables()

            -- With none saved nothing is made: the frame's first use picks its spot.

            local none = not (f or I.Saved() or select(2, Layout.Peek(I.key)))
            local st = none and t.defaults or store()

            -- A unit placed beside another frame (D.near) or on its own mover (D.ownMover) keeps
            -- its spot while its mover is locked, its lock cannot be read, or a fight is on.

            if (D.near or D.ownMover) and o.mover and (InCombatLockdown()
                or Daylight.Mover.Locked(Layout.MoverKey(I.key)) ~= false or (st == t.defaults and not none)) then
                return false
            end
            if st ~= t.defaults then Layout.Reset(st, t.defaults, Player.Part("position", D)) end
            if not o.mover then
                if f then I.Layout() end
                return false
            end

            -- A unit placed beside another frame (D.near) goes back beside where that frame
            -- stands now.

            if D.near and not none then
                st.home = D.near(st)
                Layout.Rehome(I.key)
            end
            local ok = Daylight.Mover.ResetPosition(Layout.MoverKey(I.key))
            if not f or f.powerHolder then Daylight.Mover.ResetPosition(Layout.MoverKey(powerMover)) end
            timing("ResetPosition")
            I.Layout()
            return ok
        end
        local keys = Player.Part(part, D)
        if not keys or #keys == 0 then return false end
        local st, t = store(), tables()
        if st == t.defaults then return false end
        Layout.Reset(st, t.defaults, keys)

        -- Reset to Preset (and Reset everything) drops the Global appearance follow marks too:
        -- a calibrated key keeps its own default again.

        if part == "appearance" then rawset(st, ns.Links.FOLLOW_KEY, nil) end
        if f then
            I.Layout()
            local A = auras()
            if A then A.Apply(f.frame, store()) end
        end
        return true
    end

    return I
end

-- The fade's full-wait curve (UF.fullCurves, UnitFrames.lua v2.8.2, reused under ledger 1.9bk):
-- hi below full, a at full, one per step of a and hi, or nil without the client's curves.
local fadeCurves = {}
function Player.FadeCurve(a, hi)
    local lo, top = math.floor(a * 100 + 0.5), math.floor(hi * 100 + 0.5)
    local key = top * 1000 + lo
    local c = fadeCurves[key]
    if type(c) == "nil" then
        c = false
        local CU = rawget(_G, "C_CurveUtil")
        if CU and CU.CreateCurve then
            local ok, made = Daylight.Guarded(CU.CreateCurve)
            if ok and made then
                local E = rawget(_G, "Enum")
                if E and E.LuaCurveType and made.SetType then Daylight.Guarded(made.SetType, made, E.LuaCurveType.Linear) end
                made:AddPoint(0, top / 100)
                made:AddPoint(0.999, top / 100)
                made:AddPoint(1, lo / 100)
                c = made
            end
        end
        fadeCurves[key] = c
    end
    return c or nil
end

-- The power ends curve (UnitFrames.lua v2.8.2 endsCurve and UF.endsCurves, reused under ledger
-- 1.9bk): lo at each end that is on, hi in between, one per step of lo and hi and the ends.
local endsCurves = {}
function Player.EndsCurve(lo, hi, empty, full)
    local l, t = math.floor(lo * 100 + 0.5), math.floor(hi * 100 + 0.5)
    local key = ((empty and 2 or 0) + (full and 1 or 0)) * 1000000 + t * 1000 + l
    local c = endsCurves[key]
    if type(c) == "nil" then
        c = false
        local CU = rawget(_G, "C_CurveUtil")
        if CU and CU.CreateCurve then
            local ok, made = Daylight.Guarded(CU.CreateCurve)
            if ok and made then
                local E = rawget(_G, "Enum")
                if E and E.LuaCurveType and made.SetType then Daylight.Guarded(made.SetType, made, E.LuaCurveType.Linear) end
                made:AddPoint(0, (empty and l or t) / 100)
                made:AddPoint(0.001, t / 100)
                made:AddPoint(0.999, t / 100)
                made:AddPoint(1, (full and l or t) / 100)
                c = made
            end
        end
        endsCurves[key] = c
    end
    return c or nil
end

-- The keys of a reset part: "size", "appearance" (every appearance key), "preset", "content",
-- "signals", "fade", or an element group ("health", "signature", "name"...). D: the unit's
-- description, the player's when nil.
function Player.Part(part, D)
    local t = Player.Tables(D or Player.SELF)
    local out = {}
    for key, kind in pairs(t.kind) do
        if kind == part or t.group[key] == part then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end
Player.PARTS = setmetatable({}, { __index = function(_, part)
    local keys = Player.Part(part)
    return #keys > 0 and keys or nil
end })

-- == Combat events, shared ==

local regen

local function onRegen(_, e)
    if e == "PLAYER_REGEN_DISABLED" then
        fighting = true
        for _, inst in ipairs(liveNow()) do
            if live[inst] then inst.Fighting() end
            if live[inst] then inst.RegenBegan() end
        end
        return
    end
    fighting = false
    for _, inst in ipairs(liveNow()) do
        if live[inst] then inst.Fighting() end
        if live[inst] then inst.RegenEnded() end
    end
end

function Player.WatchRegen()
    if regen then return end
    regen = CreateFrame("Frame")
    regen:SetScript("OnEvent", onRegen)
    regen:RegisterEvent("PLAYER_REGEN_ENABLED")
    regen:RegisterEvent("PLAYER_REGEN_DISABLED")
end

-- Registers frame for the unit's UNIT_COMBAT (the V2 border flash; the player's when unit is
-- nil) and returns it: the handle an instance's stop lets go.
function Player.WatchCombat(frame, unit)
    frame:RegisterUnitEvent("UNIT_COMBAT", unit or Player.UNIT)
    return frame
end

-- Combat began or ended for every instance (the PLAYER_REGEN events; tests call it too).
function Player.Fighting(on)
    fighting = on == true
    for _, inst in ipairs(liveNow()) do
        if live[inst] then inst.Fighting() end
    end
end

-- == The player's druid form, shared ==

-- The form the player's own druid is in, by what it runs on: "cat", "bear" or "caster". Known while
-- someone watches it (Settings, while it shows); no event is heard else. Any other class reads "caster".
local FORMS = { ENERGY = "cat", RAGE = "bear" }
local form, formWatch, formHeard = "caster", nil, nil
function Player.Form() return form end

local function readForm()
    local _, token = UnitPowerType(Player.UNIT)
    if secret(token) then return end
    local now = FORMS[token] or "caster"
    if now == form then return end
    form = now
    if formHeard then formHeard() end
end

-- Reads a druid's form now and calls heard at each change from here on; nil stops.
function Player.WatchForm(heard)
    if not formWatch then
        formWatch = CreateFrame("Frame")
        formWatch:SetScript("OnEvent", readForm)
    end
    formHeard = nil
    formWatch:UnregisterAllEvents()
    if not heard then return end
    formWatch:RegisterUnitEvent("UNIT_DISPLAYPOWER", Player.UNIT)
    formWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
    readForm()
    formHeard = heard
end

-- == The production instance ==

local prod = Player.New({ unit = Player.UNIT, key = Player.KEY, standIn = true, mover = true, secure = true, inherit = true,
    auras = true, fade = true })
Player.Production = prod
for _, name in ipairs({ "State", "Resource", "Settings", "Predict", "GhostBusy", "ShowsMana", "Split", "Queued", "Cost",
    "RegenOn", "RegenStart", "RegenStop", "RegenBusy", "PvPTimer", "PvPTicking", "Status", "PlaceStatus", "Colors",
    "Health", "Power", "Name", "Refresh", "Layout", "Apply", "Why", "StoodIn", "Frame", "Pending", "Set", "Reset", "ResetPart",
    "LevelColor", "LevelInk", "Level", "Texts", "HealthFormat", "PowerFormat", "FullCurve", "Curves", "Store", "FadeWake",
    "FadePaint", "SetFade", "SetScale", "FadeMana", "OwnFade", "PowerCap", "PowerPaint", "DriveLook", "Parts", "Flash",
    "TextColors", "Rail", "Saved", "Running", "Redraw" }) do
    Player[name] = prod[name]
end

-- The production Target (docs/tasks/p1-target.yaml): the same factory on unit "target". It
-- ships off; target.enabled turns it on (Options.lua).
Player.Target = Player.New({ unit = "target", key = "target", standIn = true, mover = true, secure = true, spot = true,
    auras = true, fade = true })
