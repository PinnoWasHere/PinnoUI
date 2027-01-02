-- PenUltimate UI's experience bar, standing in for Daylight UI's (Daylight.Take "xpbar"): Daylight
-- UI's bar and the game's stay away while PenUltimate UI's shows. The stand-in is taken as the
-- module comes up, only while Daylight UI's bar is on. At the level cap the bar shows the
-- watched reputation, as Daylight UI's does.
--
-- It draws Study 036 B, Chromatic Current (D10): the well, full-height earned, banked and rested
-- gradients, nine ticks and a class-start border (Construct.XPDrawList through Render.Execute),
-- a bloom and a shadow outside the bar (Render.SoftPaint), and the Level, percent and right tags
-- inside it. The Material C construction (docs/contracts/xp.md) stays as the classic look, and
-- the trace and head as an option. Every setting it draws with is its own (xp.md 7), stored
-- only once set (XPBar.Set): look, lanes, the right tag's choice, labels, glide, edge,
-- intensity, each layer's switch, color, opacity and size, and the replacements for Daylight
-- UI's XP rows the stand-in makes unwritable (ledger 1.9ap, 1.9aq): text size, colors, the
-- banked switch, background and fade. A store takes the player's Daylight UI choices once, at first adoption; nothing
-- follows Daylight UI's values after that.
--
-- Motion (xp.md 4.6): a game event marks the bar dirty, and the frame after the last event of a
-- burst reads one snapshot and hands it to Construct.XPMotion, which glides or snaps. The bar
-- draws the motion's shown values. Its frame runs an OnUpdate only while a read is due or the
-- motion runs; at rest it has none.

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Style, Geometry, Construct = ns.Layout, ns.Render, ns.Style, ns.Geometry, ns.Construct

local XPBar = {}
ns.XPBar = XPBar

XPBar.KEY = "xp"
-- Px at local scale 1, at the bottom of the screen. The construction's own settings: lanes
-- "full", "overlap" or "split", tagRight "banked", "rested" or "none", labels, glide in ms, edge
-- (trace and head), intensity of Material C. The replacements (ledger 1.9aq (a)): tagSize in
-- Daylight UI's units (9, 11 px at the reference scale), color "blue", "ivory", "accent",
-- "class" or "custom" (customColor), restedColor and bankedColor, banked (finished quests
-- shown), trackColor and trackAlpha (the background or well, 0..1), and fade, a table the fade
-- engine reads.
--
-- The curated look is Study 036 B, Chromatic Current (look "current", D10): full-height
-- segments, the Blue earned pair, the well, a class-start border, bloom, shadow and nine ticks
-- (Style.XP_B). look "classic" is the Material C construction; its untouched keys take
-- XPBar.CLASSIC. Border, bloom, shadow and tick sizes are px at local scale 1.
local XB = Style.XP_B
XPBar.DEFAULTS = { w = ns.Geometry.ScreenPx(471), h = 20, font = Style.TYPE.numbers.font, home = { x = 0, y = -330 },
    look = "comic", barTexture = "Flat", lanes = "full", tagRight = "banked", labels = true, glide = Construct.XP_MOTION.glide,
    edge = false, intensity = 100, tagSize = 9, color = "blue", restedColor = XB.rested, bankedColor = XB.banked,
    banked = true, trackColor = XB.well, trackAlpha = 1,
    border = true, borderColor = "custom", borderCustom = XB.ink, borderAlpha = XB.border.alpha,
    borderSize = XB.border.size,
    bloom = false, bloomColor = "fill", bloomCustom = XB.earned[2], bloomAlpha = XB.bloom.alpha, bloomBlur = XB.bloom.sigma,
    bloomSpread = XB.bloom.spread,
    shadow = true, shadowColor = XB.black, shadowAlpha = XB.shadow.alpha, shadowBlur = XB.shadow.sigma, shadowY = XB.shadow.y,
    ticks = false, tickColor = XB.ticks.color, tickAlpha = XB.ticks.alpha, tickSize = XB.ticks.size,
    gainColor = "fill", gainCustom = XB.earned[2], gainAlpha = 1, gainSize = 11,
    flashColor = "fill", flashCustom = XB.earned[2], flashAlpha = 0.6, flashSize = 1,
    sweepColor = "class", sweepCustom = XB.earned[2], sweepAlpha = 0.85, sweepSize = 0.25,
    repColor = "standing", repCustom = XB.earned[2],
    lean = Style.XP_COMIC.lean, dotAlpha = 1, dotSize = Style.XP_COMIC.pitch,
    rimColor = Style.COMIC.white, rimAlpha = 1, rimSize = Style.XP_COMIC.rim,
    fade = { mode = "never", opacity = 1, alpha = 0, mouseover = true, target = false, targetEnemy = false, delay = 4.5 } }
-- Material C's curated values (xp contract 4.1, 4.2, 4.5): the untouched keys a store on the
-- classic look reads.
XPBar.CLASSIC = { lanes = "overlap", edge = true, color = "accent", restedColor = Style.XP_COLORS.rested,
    bankedColor = Style.XP_COLORS.banked, trackColor = Style.XP_COLORS.track, borderColor = "custom",
    borderCustom = XB.classicBorder, borderAlpha = Style.XP.borderAlpha, borderSize = 1, bloom = false,
    shadow = false, ticks = false }
-- The comic look's own (Study 074; XPComic.lua): the untouched keys a store on that look reads.
XPBar.COMIC = { bankedColor = Style.XP_COMIC.banked, tagSize = Style.XP_COMIC.text, trackColor = Style.COMIC.well, borderCustom = Style.COMIC.ink,
    borderSize = Style.XP_COMIC.border, shadowColor = Style.COMIC.drop.color, shadowAlpha = Style.COMIC.drop.alpha, shadowY = Style.XP_COMIC.shadow }
-- What a gain draws (XPFeedback.lua): the "+N" (gain, its size in Daylight UI's units), the flash on
-- the gained piece and the light across the bar (their sizes a share of the bar's height and width).
XPBar.GAIN_KEYS = { "gainColor", "gainCustom", "gainAlpha", "gainSize", "flashColor", "flashCustom", "flashAlpha", "flashSize",
    "sweepColor", "sweepCustom", "sweepAlpha", "sweepSize", "repColor", "repCustom" }
-- The keys Study 036 B adds: each layer's switch, color, opacity and size.
XPBar.LAYER_KEYS = { "look", "barTexture", "border", "borderColor", "borderCustom", "borderAlpha", "borderSize", "bloom", "bloomColor",
    "bloomCustom", "bloomAlpha", "bloomBlur", "bloomSpread", "shadow", "shadowColor", "shadowAlpha", "shadowBlur",
    "shadowY", "ticks", "tickColor", "tickAlpha", "tickSize", "lean", "dotAlpha", "dotSize", "rimColor", "rimAlpha", "rimSize" }
-- The font follows PenUltimate UI's General numbers font from schema step 8 (Layout.Migrate); a
-- store still holding the Comic Page Num earlier builds filled in follows it too. The text
-- size earlier builds filled in is removed at schema step 10 and tagSize replaces it. Every key
-- but fade is stored only once set; fade is filled, as the Settings page's fade controls write
-- into it. One color starts at the accent the bar shows now.
XPBar.FOLLOW = { keys = { "font", "lanes", "tagRight", "labels", "glide", "edge", "intensity", "tagSize", "color",
        "customColor", "restedColor", "bankedColor", "banked", "trackColor", "trackAlpha" },
    filled = { font = Style.FILLED_FONTS.numbers }, since = { font = 8 }, retired = { "textSize" },
    computed = { customColor = function() return { Style.Color("accent") } end },
    styled = { key = "look", values = { classic = XPBar.CLASSIC, comic = XPBar.COMIC } } }
for _, list in ipairs({ XPBar.LAYER_KEYS, XPBar.GAIN_KEYS }) do
    for _, k in ipairs(list) do table.insert(XPBar.FOLLOW.keys, k) end
end
XPBar.FOLLOW.link, XPBar.FOLLOW.linked = ns.Links.Stage(XPBar.KEY)
ns.Links.Section(XPBar.KEY, "ground", { "trackColor", "trackAlpha" })
ns.Links.Section(XPBar.KEY, "border", { "border", "borderColor", "borderCustom", "borderAlpha", "borderSize" })
ns.Links.Section(XPBar.KEY, "text", { "font", "tagSize", "level.source", "level.custom", "percent.source", "percent.custom",
    "tag.source", "tag.custom" })
ns.Links.Section(XPBar.KEY, "shadow", { "shadow", "shadowColor", "shadowAlpha", "shadowBlur", "shadowY" })
-- The bar's three texts by their settings' prefix, each with its string on a face (XPBar.NewFace).
XPBar.TEXTS = { { "level", "left" }, { "percent", "center" }, { "tag", "right" } }
XPBar.MIN_W, XPBar.MAX_W, XPBar.MIN_H, XPBar.MAX_H = 120, 2400, 4, 60
-- The keys XPBar.Set takes and their values: a list of choices, "switch" (true or false),
-- "name" (a non-empty string), "color" ({ r, g, b }, 0..1), or { lo, hi } for a number. The
-- glide bound is an engineering limit. Fill strength reaches 300 (ledger 1.9aq item 2); the
-- text size takes Daylight UI's range for xp.textSize, and 6 for the smallest shared number size.
-- The blur bounds keep a Gaussian (Construct.SoftOutline needs a sigma above 0); the other
-- size bounds are engineering limits.
XPBar.SETTINGS = { lanes = { "full", "overlap", "split" }, tagRight = { "banked", "rested", "none" }, labels = "switch",
    edge = "switch", glide = { lo = 0, hi = 2500 }, intensity = { lo = 20, hi = 300 },
    w = { lo = XPBar.MIN_W, hi = XPBar.MAX_W }, h = { lo = XPBar.MIN_H, hi = XPBar.MAX_H }, font = "name",
    tagSize = { lo = 6, hi = 40 }, color = { "blue", "ivory", "accent", "class", "custom" }, customColor = "color",
    restedColor = "color", bankedColor = "color", banked = "switch", trackColor = "color", trackAlpha = { lo = 0, hi = 1 },
    look = { "comic", "current", "classic" }, barTexture = "name", lean = { lo = 0, hi = 1 },
    dotAlpha = { lo = 0, hi = 1 }, dotSize = { lo = 3, hi = 12 }, rimColor = "color", rimAlpha = { lo = 0, hi = 1 }, rimSize = { lo = 0, hi = 6 },
    border = "switch", borderColor = { "class", "graphite", "custom" }, borderCustom = "color",
    borderAlpha = { lo = 0, hi = 1 }, borderSize = { lo = 0, hi = 8 },
    bloom = "switch", bloomColor = { "fill", "custom" }, bloomCustom = "color", bloomAlpha = { lo = 0, hi = 1 },
    bloomBlur = { lo = 0.5, hi = 10 }, bloomSpread = { lo = 0, hi = 6 },
    shadow = "switch", shadowColor = "color", shadowAlpha = { lo = 0, hi = 1 }, shadowBlur = { lo = 0.5, hi = 10 },
    shadowY = { lo = -10, hi = 10 },
    ticks = "switch", tickColor = "color", tickAlpha = { lo = 0, hi = 1 }, tickSize = { lo = 0, hi = 4 },
    gainColor = { "fill", "class", "custom" }, gainCustom = "color", gainAlpha = { lo = 0, hi = 1 }, gainSize = { lo = 7, hi = 40 },
    flashColor = { "fill", "class", "custom" }, flashCustom = "color", flashAlpha = { lo = 0, hi = 1 }, flashSize = { lo = 0.1, hi = 1 },
    sweepColor = { "fill", "class", "custom" }, sweepCustom = "color", sweepAlpha = { lo = 0, hi = 1 }, sweepSize = { lo = 0.05, hi = 1 },
    repColor = { "standing", "custom" }, repCustom = "color" }
-- Each text's color, as the Player's texts have it: source "classdark" (dark in the color of the fill
-- under it, light on the track; XPText.lua), "custom" (one color) or "class" (a gradient from `from` to
-- `to`, the experience fill's own two until set), the darkness and the opacity.
for _, t in ipairs(XPBar.TEXTS) do
    local function add(field, default, spec, computed)
        local key = t[1] .. "." .. field
        XPBar.DEFAULTS[key], XPBar.SETTINGS[key] = default, spec
        XPBar.FOLLOW.computed[key] = computed
        table.insert(XPBar.FOLLOW.keys, key)
    end
    local function fillEnd(n)
        return function(st)
            local c = XPBar.Colors(nil, st).pairs.earned[n]
            return { c[1] / 255, c[2] / 255, c[3] / 255 }
        end
    end
    add("source", "classdark", { "classdark", "custom", "class" })
    add("custom", Style.PANEL.text, "color")
    add("from", nil, "color", fillEnd(1))
    add("to", nil, "color", fillEnd(2))
    add("dark", Style.TEXT_DARK.darkness, Style.TEXT_DARK.range)
    add("alpha", 1, { lo = 0, hi = 1 })
end
-- The fade table's fields and their values, with Daylight UI's ranges for xp.fade.*, but for alpha, which goes to 1. Visible
-- offers the modes a plugin's fade takes; Daylight UI's "Only when something changes" needs a
-- wake the bar does not send.
XPBar.FADE = { mode = { "never", "ooc", "combat", "always" }, opacity = { lo = 0, hi = 1 }, alpha = { lo = 0, hi = 1 },
    mouseover = "switch", target = "switch", targetEnemy = "switch", delay = { lo = 0, hi = 30 } }
-- The keys that lay the bar out again; the others only repaint.
XPBar.LAYOUT_KEYS = { w = true, h = true, font = true, tagSize = true, look = true, border = true, borderSize = true, rimSize = true }
-- The keys that resolve the colors again.
XPBar.TINT_KEYS = { lanes = true, intensity = true, color = true, customColor = true, restedColor = true,
    bankedColor = true, trackColor = true }
for _, list in ipairs({ XPBar.LAYER_KEYS, XPBar.GAIN_KEYS }) do
    for _, k in ipairs(list) do XPBar.TINT_KEYS[k] = true end
end
XPBar.EVENTS = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING",
    "UPDATE_FACTION", "PLAYER_ENTERING_WORLD" }
-- The quest events that change the banked sum (xp.md 5).
XPBar.QUEST_EVENTS = { QUEST_LOG_UPDATE = true, QUEST_TURNED_IN = true, QUEST_REMOVED = true }
-- First adoption (ledger 1.9aq (a)): the bar's key and the Daylight UI row it takes once.
XPBar.ADOPT = { { "tagSize", "xp.textSize" }, { "restedColor", "xp.restedColor" }, { "bankedColor", "xp.bankedColor" },
    { "banked", "xp.banked" } }
XPBar.FADE_FIELDS = { "mode", "opacity", "alpha", "mouseover", "target", "targetEnemy", "delay" }

local Daylight = ns.Daylight
-- { frame, view, left, center, right, grip, w, h, thin, list, colors, palette, origin, st, watch,
--   handles, step, motion, last, dirty }: origin is the frame's offset off the pixel grid, st the
--   store it drew with, last the Read the motion holds, dirty a read due next frame. frame, view,
--   the tags and soft are its face (XPBar.NewFace); fx is what a gain draws (XPFeedback.New).
local bar

-- == What the bar shows ==

-- A game call that may be missing on a client (or in a test): its result, or nil.
local function game(name, ...)
    local f = rawget(_G, name)
    if type(f) ~= "function" then return nil end
    return f(...)
end

-- A number the bar may do arithmetic on: plain, never a secret value.
local function plain(v)
    local secret = rawget(_G, "issecretvalue")
    return type(v) == "number" and not (secret and secret(v))
end

local function atCap()
    local max, level = game("GetMaxPlayerLevel"), game("UnitLevel", "player")
    return plain(max) and plain(level) and level >= max
end

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f and f(v) or false
end

local QUEST_CALLS = { "GetNumQuestLogEntries", "GetInfo", "IsComplete", "ReadyForTurnIn", "IsFailed" }

-- A quest log entry's quest id when it is a quest, not a header, and every field read is plain.
local function questId(info)
    if type(info) ~= "table" or secret(info) then return nil end
    local header, id = info.isHeader, info.questID
    if secret(header) or (header ~= nil and header ~= false) then return nil end
    return plain(id) and id or nil
end

-- One quest state call: ok (false when it raised), the value, and hidden (the value is a secret
-- and may not be compared).
local function state(f, id)
    local ok, v = Daylight.Guarded(f, id)
    if not ok then return false end
    if secret(v) then return true, nil, true end
    return true, v
end

-- A quest ready to turn in (complete or ready, not failed): ok (false when a call raised) and
-- whether the quest counts. A state that is not plain does not count.
local function counts(QL, id)
    local ok, failed, hidden = state(QL.IsFailed, id)
    if not ok then return false end
    if hidden or not (failed == false or failed == nil) then return true, false end
    local complete
    ok, complete, hidden = state(QL.IsComplete, id)
    if not ok then return false end
    if hidden then return true, false end
    if complete == true then return true, true end
    local ready
    ok, ready, hidden = state(QL.ReadyForTurnIn, id)
    if not ok then return false end
    return true, not hidden and ready == true
end

-- Banked quest XP (xp.md 4.3): q, the summed GetQuestLogRewardXP of the quests ready to turn in
-- (complete or ready, not failed), and known. Both returns of GetNumQuestLogEntries count, so
-- quests under collapsed headers count too. Every call runs guarded. known is false, and q 0,
-- when a call is missing or raises, the entry count is not a plain number, or a ready quest's
-- reward is not one. A header, a quest in progress, or an id or state that is not plain is not
-- counted. The third result is how many quests give that XP.
function XPBar.Banked()
    local QL = rawget(_G, "C_QuestLog")
    if type(QL) ~= "table" or type(rawget(_G, "GetQuestLogRewardXP")) ~= "function" then return 0, false end
    for _, name in ipairs(QUEST_CALLS) do
        if type(QL[name]) ~= "function" then return 0, false end
    end
    local ok, shown, quests = Daylight.Guarded(QL.GetNumQuestLogEntries)
    if not ok or not plain(shown) or secret(quests) or (quests ~= nil and not plain(quests)) then return 0, false end
    local q, n = 0, 0
    for i = 1, shown + (quests or 0) do
        local got, info = Daylight.Guarded(QL.GetInfo, i)
        if not got then return 0, false end
        local id = questId(info)
        if id then
            local fine, ready = counts(QL, id)
            if not fine then return 0, false end
            if ready then
                local rewarded, xp = Daylight.Guarded(rawget(_G, "GetQuestLogRewardXP"), id)
                if not rewarded or not plain(xp) then return 0, false end
                q, n = q + xp, xp > 0 and n + 1 or n
            end
        end
    end
    return q, true, n
end

-- Banked as the bar shows it: not read at the cap, and unknown while the bar's banked switch
-- is off.
local function banked()
    if atCap() or XPBar.Settings().banked == false then return 0, false end
    return XPBar.Banked()
end

-- The watched reputation as the bar shows it: a Read (below) with rep, the faction's color, its name as
-- the label and its reaction, or nil.
function XPBar.ReadRep(level)
    local rep = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
    if secret(rep) or type(rep) ~= "table" then return nil end

    -- The record, its name and its thresholds are tested for a secret before any truth
    -- test or default. A secret one shows no reputation.

    local name, lo, hi, at = rep.name, rep.currentReactionThreshold, rep.nextReactionThreshold, rep.currentStanding
    if secret(name) or secret(lo) or secret(hi) or not name then return nil end
    lo, hi = lo or 0, hi or 1
    if not (plain(lo) and plain(hi)) then return nil end
    at = plain(at) and at or lo
    local colors, reaction = rawget(_G, "FACTION_BAR_COLORS"), rep.reaction
    local c = colors and plain(reaction) and colors[reaction]
    local color = type(c) == "table" and not secret(c) and plain(c.r) and plain(c.g) and plain(c.b) and { c.r, c.g, c.b } or nil
    return { value = at - lo, max = math.max(1, hi - lo), rested = 0, banked = 0, known = false, rep = true,
             color = color, label = name, level = level, reaction = plain(reaction) and reaction or 0 }
end

-- The bar's numbers: value of max, rested past the value, banked and known, the level and the
-- left tag's label, and at the cap rep with the faction color (0..1, nil when the game has
-- none, or the reaction or a channel is not plain). nil when a value the bar moves by is not a plain number,
-- or the watched faction's record or name is secret.
function XPBar.Read()
    local level = game("UnitLevel", "player")
    if not plain(level) then return nil end
    if atCap() then return XPBar.ReadRep(level) end
    local xp, max = game("UnitXP", "player"), game("UnitXPMax", "player")
    if not (plain(xp) and plain(max)) or max <= 0 then return nil end
    local rested = game("GetXPExhaustion")
    local q, known, quests = banked()
    return { value = xp, max = max, rested = plain(rested) and rested or 0, banked = q, known = known, quests = quests,
             label = string.format("Level %d", level), level = level }
end

-- A read as the motion's snapshot (xp.md 4.6).
local function snapshot(d)
    return { e = d.value, r = d.rested, q = d.banked, max = d.max, level = d.level, known = d.known, rep = d.rep == true }
end
XPBar.Snapshot = snapshot

-- Two reads the bar draws alike: the numbers, the label and the faction color. A label or
-- color channel that is not plain never compares equal.
local function same(a, b)
    if a.value ~= b.value or a.max ~= b.max or a.rested ~= b.rested or a.banked ~= b.banked or a.known ~= b.known
        or a.level ~= b.level or (a.rep == true) ~= (b.rep == true) then return false end
    if secret(a.label) or secret(b.label) or a.label ~= b.label then return false end
    local x, y = a.color, b.color
    if x == nil or y == nil then return x == y end
    for i = 1, 3 do
        if not (plain(x[i]) and plain(y[i])) or x[i] ~= y[i] then return false end
    end
    return true
end

-- The player's class token, or nil when it is missing or secret. The secret test runs before
-- anything else touches the token.
local function classToken()
    local _, token = game("UnitClass", "player")
    if secret(token) or type(token) ~= "string" then return nil end
    return token
end

-- The player's Study 028 class pair { start, end } as bytes, or nil (no pair, or no plain
-- token).
local function classPair()
    local token = classToken()
    local pair = token and Style.R1Class(token)
    return pair and { Style.FloatBytes(pair[1]), Style.FloatBytes(pair[2]) } or nil
end

-- The player's class color as bytes, or the accent's when the class token is not plain.
local function classColor()
    return Style.FloatBytes({ Style.Color(classToken() and "class" or "accent") })
end

local WHITE = { 255, 255, 255 }

-- A pair from its end color c, the start a shade m of it.
local function shaded(c, m) return { Style.XPShade(c, m), c } end

-- The bar's colors as bytes from its own settings st (xp.md 4.1, 4.2; ledger 1.9aq (b); Study
-- 036 B): earned, rested, banked and track, the three segment pairs { start, end }, and the
-- border, bloom, shadow and tick colors. The earned pair is Blue, Ivory gold, the class pair
-- (Material C: the class color), a shade of the accent or of One color; earned is its end. At
-- the cap the faction color earns, its pair a .66 shade of it. The bloom takes the earned end
-- unless it has its own; the border the class pair's start, Graphite or its own. mode is the
-- earned color's choice. gain, flash and sweep are what a gain draws, lifted toward white to show on the
-- fill they come from; the "+N" takes the rested color while rested XP is left, as Daylight UI's does.
function XPBar.Colors(d, st)
    st = st or XPBar.Settings()
    local B, F = Style.XP_B, Style.FloatBytes
    local mode, classic = st.color, st.look == "classic"
    local pair
    local standing = d and d.rep and (st.repColor == "custom" and F(st.repCustom) or F(d.color))
    if standing then
        pair = shaded(standing, B.shade.rep)
    elseif mode == "blue" then pair = { F(B.earned[1]), F(B.earned[2]) }
    elseif mode == "ivory" then pair = { F(B.ivory[1]), F(B.ivory[2]) }
    elseif mode == "class" then pair = not classic and classPair() or shaded(classColor(), B.shade.earned)
    elseif mode == "custom" and F(st.customColor) then pair = shaded(F(st.customColor), B.shade.earned) end
    pair = pair or shaded(F({ Style.Color("accent") }), B.shade.earned)
    local earned = pair[2]
    local rested, banked = F(st.restedColor) or earned, F(st.bankedColor) or earned
    local border
    if st.borderColor == "class" then
        local p = classPair()
        border = p and p[1] or classColor()
    elseif st.borderColor == "custom" then border = F(st.borderCustom) end
    local function lit(key, fill)
        local mine = st[key .. "Color"] == "custom" and F(st[key .. "Custom"])
        return mine or Style.Blend(st[key .. "Color"] == "class" and classColor() or fill, WHITE, B.lift)
    end
    return { earned = earned, rested = rested, banked = banked,
             gain = lit("gain", d and not d.rep and d.rested > 0 and rested or earned),
             flash = lit("flash", earned), sweep = lit("sweep", earned),
             track = F(st.trackColor) or Style.Bytes(Style.XP.track), mode = mode,
             pairs = { earned = pair, rested = shaded(rested, B.shade.rested), banked = shaded(banked, B.shade.banked) },
             border = border or F(B.graphite),
             bloom = st.bloomColor == "custom" and F(st.bloomCustom) or earned,
             shadow = F(st.shadowColor) or F(B.black), tick = F(st.tickColor) or F(B.ticks.color) }
end

-- The palette the draw list takes from colors c (XPBar.Colors) and settings st: Material C's
-- stops and lanes (Style.XPColors), the segment pairs, and the border and tick colors.
function XPBar.Palette(c, st)
    local p = Style.XPColors(c.earned, c.rested, c.banked, st.intensity, st.lanes, c.track)
    p.pairs, p.border, p.tick = c.pairs, c.border, c.tick
    return p
end

-- The bar's text size (tagSize, in Daylight UI's units) in px at local scale 1, as the chat
-- converts its consumed sizes: round(units x PxPerUnit). 9 units is 11 px at 1.2.
function XPBar.TextPx(st)
    local units = (st or XPBar.Settings()).tagSize
    if not plain(units) or units <= 0 then units = XPBar.DEFAULTS.tagSize end
    return math.floor(units * Layout.PxPerUnit() + 0.5)
end

-- A value v as spec allows it (XPBar.SETTINGS, XPBar.FADE): a listed choice, a switch, a
-- name, a color or a number clamped to its bounds. nil when it is none of them.
local function allowedBy(spec, value)
    if spec == "switch" then
        if type(value) == "boolean" then return value end
        return nil
    end
    if spec == "name" then
        if type(value) == "string" and value ~= "" then return value end
        return nil
    end
    if spec == "color" then
        if type(value) ~= "table" then return nil end
        local c = {}
        for i = 1, 3 do
            local v = value[i]
            if type(v) ~= "number" or v ~= v then return nil end
            c[i] = math.max(0, math.min(1, v))
        end
        return c
    end
    if type(spec) ~= "table" then return nil end
    if spec.lo then
        if type(value) ~= "number" or value ~= value then return nil end
        return math.max(spec.lo, math.min(spec.hi, value))
    end
    for _, v in ipairs(spec) do
        if v == value then return v end
    end
end

local function copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = v end
    return o
end

-- First adoption (ledger 1.9aq (a)): the player's compatible Daylight UI choices, taken once
-- into store s through public reads. Only a row Daylight UI reports off its default is taken,
-- and never over a value the player already set here. Class color comes over unless the old
-- xp.classColor switch is off; Blue and Custom gradient have no single color, so the bar keeps
-- Accent color. The fade comes over only with xp.ownFade on, field by field. The mark (adopted)
-- is set once any row answered; with the info panel off nothing answers, so it runs at the
-- next read. Daylight UI is never written.
local function adopt(s)
    if rawget(s, "adopted") ~= nil then return end
    local answered = false
    local function changed(path)
        local d = Daylight.IsDefault("InfoPanel", path)
        if d ~= nil then answered = true end
        return d == false
    end
    local function read(path) return Daylight.Setting("InfoPanel", path) end
    for _, pair in ipairs(XPBar.ADOPT) do
        local key, path = pair[1], pair[2]
        if changed(path) and rawget(s, key) == nil then
            local v = allowedBy(XPBar.SETTINGS[key], read(path))
            if v ~= nil then s[key] = v end
        end
    end
    if changed("xp.color") and rawget(s, "color") == nil and read("xp.color") == "class" and read("xp.classColor") ~= false then
        s.color = "class"
    end
    if changed("xp.ownFade") and read("xp.ownFade") == true then
        local f = type(rawget(s, "fade")) == "table" and s.fade or copy(XPBar.DEFAULTS.fade)
        for k, v in pairs(XPBar.DEFAULTS.fade) do
            if f[k] == nil then f[k] = v end
        end
        for _, k in ipairs(XPBar.FADE_FIELDS) do
            local path = "xp.fade." .. k
            if f[k] == XPBar.DEFAULTS.fade[k] and changed(path) then
                local v = allowedBy(XPBar.FADE[k], read(path))
                if v ~= nil then f[k] = v end
            end
        end
        s.fade = f
    end
    if answered then s.adopted = true end
end

-- The bar's saved settings. While none can be made or read (before PenUltimate UI's settings exist,
-- or a secret store) it is a fresh copy of the defaults, marked spare. A write to it is dropped,
-- the setters refuse it, and the shared defaults never change.
-- inherited is SIZED in a store made while there is no bar: build takes the spot again, where Daylight
-- UI's bar stands then.
local spare, SIZED = setmetatable({}, { __mode = "k" }), "size"
local function store()
    local s, new = Layout.Store(XPBar.KEY)
    if not s then
        s = Layout.Fill({}, XPBar.DEFAULTS, XPBar.FOLLOW)
        spare[s] = true
        return s
    end
    if new then
        XPBar.Inherit(s)
        if not bar then s.inherited = SIZED end
    else
        adopt(s)
    end
    return Layout.Fill(s, XPBar.DEFAULTS, XPBar.FOLLOW)
end

-- First adoption of a new store, once: Daylight UI's bar's size (xp.width, xp.height in its
-- units) when the player changed either from Daylight UI's default, else the curated size; and
-- the spot: where the player saved it (mover "infopanel.xp"), else Daylight UI's own default,
-- the bottom center 6 units up; then the player's choices (adopt). Its frame is never placed
-- while PenUltimate UI stands in, so it can't be measured. inherited records that adoption ran;
-- nothing reads it, and a store never takes the size again.
function XPBar.Inherit(s)
    local k = Layout.PxPerUnit()
    local function n(key, fallback)
        local v = ns.Daylight.Setting("InfoPanel", "xp." .. key)
        return type(v) == "number" and v or fallback
    end
    local function changed(key) return ns.Daylight.IsDefault("InfoPanel", "xp." .. key) == false end
    if changed("width") or changed("height") then
        s.w = math.floor(n("width", 207) * k + 0.5)
        s.h = math.floor(n("height", 11) * k + 0.5)
    else
        s.w, s.h = XPBar.DEFAULTS.w, XPBar.DEFAULTS.h
    end
    XPBar.InheritSpot(s)
    adopt(s)
end

-- The spot alone.
function XPBar.InheritSpot(s)
    local x, y = Daylight.Mover.Saved("infopanel.xp")
    if x then
        s.home = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    else
        local tall = Daylight.Setting("InfoPanel", "xp.height")
        tall = type(tall) == "number" and tall or 11
        s.home = { x = 0, y = math.floor(-(UIParent:GetHeight() or 768) / 2 + tall / 2 + 6 + 0.5) }
    end
    s.inherited = true
end

-- == Drawing ==

-- The clock Apply and Frame share, in ms.
local function clock() return GetTime() * 1000 end

-- The bar's colors for read d at the stored intensity and lanes, kept until the next read or
-- setting change. The store is kept with them for the frames between.
local function tint(d)
    local st = store()
    local c = XPBar.Colors(d, st)
    bar.st, bar.colors = st, c
    bar.palette = XPBar.Palette(c, st)
end

-- The glide in force, ms: the stored value, read on every motion made and every SetMotion.
local function glide()
    local g = store().glide
    return type(g) == "number" and g or Construct.XP_MOTION.glide
end

-- The right tag's text for the shown values s and read d (xp.md 4.4 Right choices), or nil.
-- Banked and rested read the actual value; rested never shows at the cap.
local function rightText(choice, s, d)
    local pct = function(v) return math.floor(100 * v / d.max + 0.5) end
    if choice == "banked" and s.known and d.known and d.banked > 0 then
        return string.format("+%d%% XP", pct(d.banked))
    elseif choice == "rested" and not d.rep and d.rested > 0 then
        return string.format("+%d%% Rested", pct(d.rested))
    end
end

-- A size setting v in px at local scale k; 0 for anything but a number.
local function scaled(v, k) return type(v) == "number" and v * (k or 1) or 0 end

-- The draw list for a w by h px bar: shown values s, palette (XPBar.Palette) and the bar's
-- options o (look, lanes, edge, trackAlpha, the border's and ticks' switches, sizes and
-- opacities) at local scale k (1 when nil). The background's opacity reaches the track item
-- only; the fill, lanes, border, ticks, trace and head keep their own. A layer switched off
-- draws nothing. file is the bar texture's file, o's own when nil. Reads no game call, so a Settings Preview can draw
-- fixture values.
function XPBar.DrawList(w, h, s, palette, o, k, file)
    local border = { size = 0, alpha = 0 }
    if o.border ~= false then

        -- The classic look's untouched border is 1 physical px at every scale (xp.md 4.1). A
        -- border size the player set, a global one, and the curated look's, scale with the bar.

        local size = scaled(o.borderSize, k)
        if o.look == "classic" and not Layout.Touched(o, "borderSize") and Layout.Linked(o, "borderSize") == nil then size = 1 end
        border = { size = size, alpha = o.borderAlpha }
    end
    local ticks = o.ticks ~= false and { count = Style.XP_B.ticks.count, size = scaled(o.tickSize, k), alpha = o.tickAlpha }
        or nil
    local list = Construct.XPDrawList(w, h, s, Style.XPContext(palette), { host = "xp", lanes = o.lanes, edge = o.edge,
        look = o.look, border = border, ticks = ticks,
        file = file or ns.Media.BarFile(o.barTexture) })
    local a = o.trackAlpha
    if type(a) == "number" and a ~= 1 then
        for _, it in ipairs(list) do
            if it.key == "xp:track" then it.alpha = a end
        end
    end
    return list
end

-- The bloom and the shadow (Study 036 B) for colors c (XPBar.Colors) and options o at local
-- scale k, as Render.SoftPaint takes them: the bloom the bar grown by its spread, the shadow the
-- bar moved shadowY px down, each blurred by a Gaussian of its blur (Construct.BlurSigma) and
-- drawn outside the bar. A layer switched off has alpha 0 and draws nothing.
function XPBar.Soft(c, o, k)
    local function floats(b) return { b[1] / 255, b[2] / 255, b[3] / 255 } end
    local function sigma(v) return type(v) == "number" and v > 0 and Construct.BlurSigma(v) * (k or 1) or 0 end
    return { sigma = sigma(o.bloomBlur), spread = scaled(o.bloomSpread, k), color = floats(c.bloom),
            alpha = o.bloom ~= false and o.bloomAlpha or 0 },
        { sigma = sigma(o.shadowBlur), spread = 0, y = scaled(o.shadowY, k), color = floats(c.shadow),
            alpha = o.shadow ~= false and o.shadowAlpha or 0 }
end

-- Draws the bloom and the shadow on soft host (Render.SoftHost) around a w by h px bar.
function XPBar.PaintSoft(host, w, h, c, o, k)
    local bloom, shadow = XPBar.Soft(c, o, k)
    Render.SoftPaint(host.bloom, w, h, bloom)
    Render.SoftPaint(host.shadow, w, h, shadow)
end

-- The three tags for shown values s and read d with the bar's options o (labels, tagRight):
-- { left, center, right, leftShown, centerShown, rightShown }. Level and percent come from s,
-- the right tag from the actual value (xp.md 4.4); at the cap the left tag is the faction name.
-- Labels off or a thin bar hides all three; right is nil when no right tag shows. Reads no
-- game call.
function XPBar.Tags(s, d, o, thin)
    local right = rightText(o.tagRight, s, d)
    local tags = o.labels ~= false and not thin
    return { left = d.rep and d.label or string.format("Level %d", s.level),
        center = string.format("%d%%", math.floor(100 * s.e / s.max + 0.5)), right = right,
        leftShown = tags, centerShown = tags, rightShown = right ~= nil and tags }
end

-- How far frame's top left sits off the physical pixel grid, as Render.Execute's origin, so
-- every draw item lands on whole pixels (the 1 px trace, head and border, xp.md 4.1). A frame
-- centered at an odd size sits half a pixel off. nil while its rect cannot be read.
function XPBar.GridOrigin(frame)
    local l, _, t = Geometry.ScreenRect(frame)
    if not (l and t) then return nil end
    return { x = l - math.floor(l + 0.5), y = math.floor(t + 0.5) - t }
end

-- == A face ==
--
-- What one bar is drawn on: { frame, view, left, center, right, soft }, then w, h (px), scale, origin and
-- thin once laid out. The live bar, the reputation it turns to and each Settings Preview have one.

function XPBar.NewFace(frame)
    local view = Render.NewView(frame, { id = "xp" })
    local function tag()
        local fs = Render.Text(view.layer, nil, Style.PANEL.text)
        Render.TextTwin(fs)
        return fs
    end
    local face = { frame = frame, view = view, left = tag(), center = tag(), right = tag(), w = 1, h = 1, scale = 1,
        soft = Render.SoftHost(frame) }
    face.left:SetJustifyH("LEFT")
    face.right:SetJustifyH("RIGHT")
    return face
end

-- Places the tags for settings st at local scale s (xp.md 4.4): Level 6 px in from the left, the
-- percent centered at round(W / 2), the right tag end-anchored 6 px in from the right, all on the
-- bar's midline. Reads no game call.
function XPBar.LayFace(face, st, s)
    local f = face.frame
    face.scale, face.origin = s, XPBar.GridOrigin(f)
    if ns.XPComic.On(st) then return ns.XPComic.Lay(face, st, s) end
    local size, inset = math.max(4, Layout.Px(XPBar.TextPx(st), s)), Layout.Px(Style.XP.tagInset, s)
    for _, fs in ipairs({ face.left, face.center, face.right }) do
        Render.Font(fs, st.font, size)
        fs:ClearAllPoints()
    end
    face.left:SetPoint("LEFT", f, "LEFT", Geometry.Px(f, inset), 0)
    face.center:SetPoint("CENTER", f, "LEFT", Geometry.Px(f, math.floor(face.w / 2 + 0.5)), 0)
    face.right:SetPoint("RIGHT", f, "LEFT", Geometry.Px(f, face.w - inset), 0)

    -- U-X4 (approved, ledger 1.9ar): the tags hide on a bar under 9 reference px tall, as
    -- 017-G hides its text.

    face.thin = face.h < Layout.Px(Style.XP.thinTags, s)
end

-- Draws shown values s and read d with settings st, colors c (XPBar.Colors) and their palette. file is
-- another bar texture than the settings' own.
function XPBar.DrawFace(face, s, d, st, c, palette, file)
    if ns.XPComic.On(st) then return ns.XPComic.DrawFace(face, s, d, st, c, file) end
    ns.XPComic.Away(face)
    face.list = XPBar.DrawList(face.w, face.h, s, palette, st, face.scale, file)
    Render.Execute(face.view, face.list, face.origin)
    Render.Bands(face.view, face.list)
    XPBar.PaintSoft(face.soft, face.w, face.h, c, st, face.scale)
    local t = XPBar.Tags(s, d, st, face.thin)
    face.left:SetText(t.left)
    face.center:SetText(t.center)
    if t.right then face.right:SetText(t.right) end
    face.left:SetShown(t.leftShown)
    face.center:SetShown(t.centerShown)
    face.right:SetShown(t.rightShown)
    ns.XPText.Paint(face, st, c)
end

-- Draws the motion's shown values in the stored lanes, edge and tags.
local function paint()
    XPBar.DrawFace(bar, bar.motion.shown, bar.last, bar.st or store(), bar.colors, bar.palette)
end

-- The driver off and the motion let go: the next read draws at once.
local function halt()
    bar.frame:SetScript("OnUpdate", nil)
    bar.dirty, bar.motion, bar.last = nil, nil, nil
    bar.fx:Drop()
end

local function drive() bar.frame:SetScript("OnUpdate", bar.step) end

-- Hands read d to the motion, or starts one on it. True while the driver must run.
local function take(d)
    local was = bar.last
    bar.last = d
    if not bar.motion then
        bar.motion = Construct.XPMotion(snapshot(d), glide(), Daylight.MotionOn())
        return false
    end
    bar.motion:SetMotion(Daylight.MotionOn(), glide())
    local running = bar.motion:Apply(snapshot(d), clock())
    bar.fx:Gained(was, d)
    return running
end

-- Rereads the game and draws in the same call. A changed read goes to the motion, which glides
-- or snaps; an equal one redraws the shown values. No read hides the bar.
function XPBar.Draw()
    if not bar then return end
    if not Daylight.Holds("xpbar") then
        halt()
        return bar.frame:Hide()
    end
    local d = XPBar.Read()
    if not d then
        halt()
        return bar.frame:Hide()
    end
    bar.frame:Show()
    local running = bar.motion and bar.motion:Running()
    if not (bar.last and same(bar.last, d)) then running = take(d) end
    tint(d)
    paint()
    if running or bar.dirty then drive() end
end

-- One frame of the driver: the read due after a burst, then the motion's frame. It clears
-- itself once no read is due and the motion rests.
local function step()
    local moved = false
    if bar.dirty then
        bar.dirty = nil
        local d = XPBar.Read()
        if not d then
            halt()
            return bar.frame:Hide()
        end
        if not same(bar.last, d) then
            take(d)
            tint(d)
            moved = true
        end
    end
    local m = bar.motion
    if m:Running() then
        m:Frame(clock())
        moved = true
    end
    if moved then paint() end
    if not (bar.dirty or m:Running()) then bar.frame:SetScript("OnUpdate", nil) end
end

-- A game event. While the bar shows, the read waits for the frame after the burst; a hidden
-- bar runs no OnUpdate, so it reads at once.
function XPBar.Changed()
    if not bar then return end
    if bar.frame:IsShown() and bar.motion then
        bar.dirty = true
        drive()
    else
        XPBar.Draw()
    end
end

-- Daylight UI's motion switch or the glide changed: no glide left (motion off or glide 0) lands
-- a running glide on the latest snapshot at once. A running track keeps its clock.
function XPBar.MotionChanged()
    if not (bar and bar.motion) then return end
    local running = bar.motion:SetMotion(Daylight.MotionOn(), glide())
    if not Daylight.MotionOn() then bar.fx:Still() end
    paint()
    if not (running or bar.dirty) then bar.frame:SetScript("OnUpdate", nil) end
end

-- Sizes the bar from its settings at its local scale and lays its face out. Reads no game call. In the comic look it can stand on the data
-- bar's top edge instead, as wide as that (DataBarLook.Dock), and its own place waits.
local function place()
    local st, f = store(), bar.frame
    local s = Layout.Scale(f)
    local w, h = Layout.Px(st.w, s), math.max(1, Layout.Px(st.h, s))
    local edge, was = ns.XPComic.On(st) and ns.DataBarLook.Dock() or nil, bar.dock
    bar.dock = edge
    if edge then
        local D = Style.XP_COMIC.dock
        w, h = edge.wide, D.high
        Layout.Active(XPBar.KEY, false)
        f:ClearAllPoints()
        f:SetPoint("BOTTOM", edge.at, "TOP", 0, Geometry.Px(f, D.line))
        bar.level = bar.level or f:GetFrameLevel()
        f:SetFrameLevel(edge.level)
    elseif was then
        Layout.Active(XPBar.KEY, true)
        f:SetFrameLevel(bar.level)
        Daylight.Mover.Place(Layout.MoverKey(XPBar.KEY))
    end
    f:SetSize(Geometry.Px(f, w), Geometry.Px(f, h))
    bar.w, bar.h = w, h
    XPBar.LayFace(bar, st, s)
    bar.grip.Place()
end

-- Lays the bar out and rereads the game.
function XPBar.Layout()
    if not bar then return end
    place()
    XPBar.Draw()
    bar.fx:Restyle()
end

-- The data bar's edge came, went or changed. The bar fades out where it stands and in at its new place.
function XPBar.Redock()
    if not (bar and Daylight.Holds("xpbar")) then return end
    local edge = ns.XPComic.On(store()) and ns.DataBarLook.Dock() or nil
    if (edge ~= nil) == (bar.dock ~= nil) then return edge and XPBar.Layout() end
    if not bar.frame:IsShown() then return XPBar.Layout() end
    ns.Passage.Frame(bar.frame, false, function()
        XPBar.Layout()
        if bar.frame:IsShown() then ns.Passage.In(bar.frame) end
    end)
end

-- Redraws after key changed. Size, font and text size lay the built bar out again. The banked
-- switch reads the game again, so banked turned back on is known again (xp.md 4.3). The other
-- keys draw without a game read while the bar holds a motion and a read: the colors resolve
-- again for a TINT_KEYS key, glide goes to the motion, the rest repaint from the last read.
local function redraw(key)
    if not bar then return end
    ns.RepBar.Draw()
    if XPBar.LAYOUT_KEYS[key] then place() end
    if key == "look" then
        ns.DataBarLook.Edge()
        if bar.frame:IsShown() then ns.Passage.In(bar.frame) end
    end
    if key == "banked" then return XPBar.Draw() end
    if not (bar.motion and bar.last) then return end
    if key == "glide" then return XPBar.MotionChanged() end
    if XPBar.TINT_KEYS[key] then tint(bar.last) else bar.st = store() end
    paint()
    bar.fx:Restyle()
end
XPBar.Redraw = redraw

-- A global value the bar follows (Links.lua).
ns.Links.REDRAW[XPBar.KEY] = function(k)
    if not (bar and ns.Links.Follows(XPBar.KEY, store(), k)) then return false end
    redraw(k)
    return true
end

-- Puts one of the bar's settings (XPBar.SETTINGS) back and redraws. A followed key loses its
-- stored value and follows its curated default again, never Daylight UI's value. w and h take
-- the engine default through Layout.Reset, as Reset size (XPBar.ResetPart) does for both.
-- False for any other key.
function XPBar.Reset(key)
    if not XPBar.SETTINGS[key] then return false end
    local st = store()
    if spare[st] then return false end
    Layout.Reset(st, XPBar.DEFAULTS, { key })
    redraw(key)
    return true
end

-- Stores one of the bar's settings (XPBar.SETTINGS) and redraws (redraw). It stores while the
-- bar is off or hidden too; nothing is written before PenUltimate UI's settings exist. A nil value
-- resets the key (XPBar.Reset), as the Binder's reset mark asks. False when the key or value
-- is refused.
function XPBar.Set(key, value)
    if value == nil then return XPBar.Reset(key) end
    local v = allowedBy(XPBar.SETTINGS[key], value)
    if v == nil then return false end
    local st = store()
    if spare[st] then return false end
    st[key] = v
    redraw(key)
    return true
end

-- The bar's settings for a Settings page, and whether they are the live store. A saved store
-- comes back filled, its followed keys reading their defaults, without the size copy
-- (XPBar.Inherit); a store not yet adopted takes the player's choices first (adopt), so no page
-- write comes before them. With none saved it returns a fresh table of the defaults and false.
-- It never creates the store.
function XPBar.Settings()
    local s = Layout.Peek(XPBar.KEY)
    if s then
        adopt(s)
        return Layout.Fill(s, XPBar.DEFAULTS, XPBar.FOLLOW), true
    end
    return Layout.Fill({}, XPBar.DEFAULTS, XPBar.FOLLOW), false
end

local draft = Layout.Drafts(function(s, new)
    if new then XPBar.Inherit(s) end
    Layout.Fill(s, XPBar.DEFAULTS, XPBar.FOLLOW)
end)

-- The settings a Settings page shows: the saved ones (XPBar.Settings), else those the first edit or
-- the bar's first use would start from (Layout.Drafts), which saves nothing.
function XPBar.Shown()
    local s, saved = XPBar.Settings()
    return saved and s or draft(XPBar.KEY)
end

-- The table an edit goes into, made when none is saved, or nil when none can be.
function XPBar.Edit()
    local s = store()
    return not spare[s] and s or nil
end

local function build()
    local st = store()
    if st.inherited == SIZED then XPBar.InheritSpot(st) end
    local f = CreateFrame("Frame", "PenUltimateUIXPBar", UIParent)
    f:SetFrameStrata("LOW")
    bar = XPBar.NewFace(f)
    bar.step = step
    bar.fx = ns.XPFeedback.New(bar, { store = function() return bar.st or store() end, colors = function() return bar.colors end,
        motion = function() return bar.motion end })
    -- Sized before it joins Daylight UI's movers: the mover takes its handle from the frame.
    local s = Layout.Scale(f)
    f:SetSize(Geometry.Px(f, Layout.Px(st.w, s)), Geometry.Px(f, math.max(1, Layout.Px(st.h, s))))
    f:SetPoint("CENTER", UIParent, "CENTER", st.home and st.home.x or 0, st.home and st.home.y or 0)
    Layout.Mover(f, XPBar.KEY, "PenUltimate UI experience bar", st.home)
    bar.grip = Layout.Grip(f, {
        mover = XPBar.KEY,
        bounds = function() return XPBar.MIN_W, XPBar.MIN_H, XPBar.MAX_W, XPBar.MAX_H end,
        onResize = function(w, h)
            local s = store()
            s.w, s.h = w, h
            XPBar.Layout()
        end,
    })
    f:SetScript("OnEvent", function(_, event)
        XPBar.Changed()
        if event == "UPDATE_FACTION" or event == "PLAYER_ENTERING_WORLD" then
            ns.XPFeedback.Faction(bar, event == "UPDATE_FACTION")
        end
    end)
    ns.XPFeedback.Hover(bar)
    f:HookScript("OnShow", function() ns.DataBarLook.Edge() end)
    f:HookScript("OnHide", function() ns.DataBarLook.Edge() end)

    -- The bar's own fade (ledger 1.9aq item 1) through Daylight UI's public fade engine, which
    -- reads the store's fade table. Only a bar PenUltimate UI stands in with fades. float = false
    -- keeps Daylight UI's float-all switch off the bar, which has no wake (internals.md).

    Daylight.RegisterFade({ key = XPBar.KEY, scope = "PenUltimateUI", path = "instances." .. XPBar.KEY .. ".fade", float = false,
        frames = function() return bar and Daylight.Holds("xpbar") and bar.frame:IsShown() and { bar.frame } or {} end }, "InfoPanel.xp")
end

-- == Lifecycle ==

-- Daylight UI's style (the accent) redraws the bar while it shows; its motion switch reaches
-- the motion. No Daylight UI XP setting reaches the bar.
local function listen()
    if bar.handles or not (ns.me and ns.me.On) then return end
    bar.handles = {
        ns.me.On("SettingChanged", function(scope, path)
            if scope == "general" and path == "motion" then return XPBar.MotionChanged() end
        end),
        ns.me.On("StyleChanged", function() XPBar.Draw() end),
    }
end

local function unlisten()
    if bar.handles and ns.API.Off then
        for _, h in ipairs(bar.handles) do ns.API.Off(h) end
    end
    bar.handles = nil
end

-- PenUltimate UI's bar hidden, its bloom and shadow put away (Render.SoftAway), and its events,
-- driver, motion, listeners, watcher and mover handle let go.
local function stop()
    if not bar then return end
    bar.frame:UnregisterAllEvents()
    halt()
    Daylight.XPTip.Hide(bar.frame)
    bar.frame:Hide()
    ns.RepBar.Draw()
    Render.SoftAway(bar.soft)
    unlisten()
    Layout.Unwatch(bar.watch)
    bar.watch = nil
    Layout.Active(XPBar.KEY, false)
end

-- Shows PenUltimate UI's bar while the stand-in is held; off gives Daylight UI's bar back at once.
-- No bar shows when Daylight UI's was off, was not taken, or the player turned it back on.
function XPBar.Apply()
    local on = ns.IsOn("enabled") and ns.IsOn("xp.enabled")
    if not on then
        Daylight.Give("xpbar")
        return stop()
    end
    if not Daylight.Take("xpbar", stop) then return stop() end
    if not bar then build() end
    if not bar.watch then bar.watch = Layout.Watch(XPBar.KEY, function() XPBar.Layout() end) end
    Layout.Active(XPBar.KEY, true)
    for _, e in ipairs(XPBar.EVENTS) do bar.frame:RegisterEvent(e) end
    for e in pairs(XPBar.QUEST_EVENTS) do bar.frame:RegisterEvent(e) end
    listen()
    XPBar.Layout()
    ns.XPFeedback.Faction(bar, false)
    ns.RepBar.Apply()
end

function XPBar.StoodIn() return Daylight.Holds("xpbar") end
function XPBar.Bar() return bar end

-- Puts one group back: "size", "position" or "scale".
function XPBar.ResetPart(part)
    if part == "scale" then
        local ok = Daylight.Mover.SetPieceScale(Layout.MoverKey(XPBar.KEY), 1)
        XPBar.Layout()
        return ok
    end
    if part == "size" then Layout.Reset(store(), XPBar.DEFAULTS, { "w", "h" })
    elseif part == "position" then ns.Daylight.Mover.ResetPosition(Layout.MoverKey(XPBar.KEY)) end
    XPBar.Layout()
end
