-- The player's cast bar, standing in for Daylight UI's (Daylight.Take "playerCastbar"), on the
-- player frame's architecture (docs/tasks/player-timing.md T1): attached under the power bar (or
-- the health when power is hidden or on its own), or on its own mover ("free"). It follows the
-- player module switch: Player.lua runs it through Player.New's timing hooks.
--
-- Construction (docs/contracts/timing-power.md 4.1 to 4.4, 4.6, 4.7, 5.1, 5.2; ledger 1.9at):
-- the empty track, the Porcelain timing fill (formula C on the class color), the 1 px border, the
-- tracer and head on the fill's moving edge (attached bars only, ledger 1.9bq), the label and the
-- time. An attached cast appears with the Unfolding Reveal (240 ms, smoothstep, reversing from
-- where it is); a free bar shows at once and wears the detached signature (4.4).
--
-- Function (Daylight UI's CastBar.lua v2.8.3, its code reused under ledger 1.9bk, each piece
-- naming its source): casts and channels through UnitCastingDuration and UnitChannelDuration into
-- the status bar's own timer; pushback; the interrupt hold; the non-interruptible cue; channel
-- ticks; instant casts over the global cooldown with their light; craft batches; spell colors.
-- Daylight UI's casts.* rows stay its own and are read through public GetSetting; its
-- playerCastbar.* rows are refused while PenUltimate UI stands in, so their meanings are PenUltimate UI's
-- replacements, adopted once (ledger 1.9ap).
--
-- The shared timing bar (PT.NewBar, PT.PaintBar, PT.LayBar) also draws the swing lanes
-- (PlayerSwing.lua). Secret values reach only setters; no OnUpdate runs at rest.

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Style, Geometry, Construct, Daylight, Player, Media =
    ns.Layout, ns.Render, ns.Style, ns.Geometry, ns.Construct, ns.Daylight, ns.Player, ns.Media

local PT = {}
ns.PlayerTiming = PT

local REF = Player.REF
local prop = Player.Prop
local T = Style.TIMING

local function secret(v)
    local t = rawget(_G, "issecretvalue")
    return type(t) ~= "nil" and t(v) == true
end

local function round(v) return math.floor(v + 0.5) end

-- A game function by name, or nil.
local function game(name, ...)
    local fnn = rawget(_G, name)
    if type(fnn) ~= "function" then return nil end
    return fnn(...)
end

-- == Properties ==
--
-- Every key is a followed key of the player instance's store (Player.Prop), so presets,
-- resets, instances and the ownership sheet treat it as the frame's own. Sizes are logical
-- units; weights physical px; a text size of 0 follows the contract's rule (4.2, G:113).

local SHARE = { lo = 0, hi = 1 }
local GAIN = { lo = 0, hi = 2 }
local OFFSET = { lo = -600, hi = 600 }
local COLOR, LIST, SWITCH = "color", "list", "switch"
local A, C = "appearance", "content"
local SOURCES = { "class", "neutral", "custom" }
local OUTLINES = { "", "OUTLINE", "THICKOUTLINE" }
local ALIGNS = { "LEFT", "CENTER", "RIGHT" }

-- Which bar a key belongs to: "cast" or "swing".
local function mark(key, bar) Player.TIMING[key] = bar end

local function add(bar, kind, group, key, default, spec)
    prop(kind, group, key, default, spec)
    mark(key, bar)
end

-- The look of one timing bar under prefix p (cast or swing): fill, track, border, tracer and head,
-- the detached signature. bar names the owner for Player.TIMING. perHand leaves out the fill's
-- color source, which the swing timer keeps per hand (ledger 1.9bs item 3).
function PT.LookProps(bar, p, perHand)
    local P = Style.PLAYER
    if not perHand then
        add(bar, A, p .. "Fill", p .. "Fill.source", "class", { "class", "custom" })
        add(bar, A, p .. "Fill", p .. "Fill.custom", P.powerCustom, COLOR)
    end
    add(bar, A, p .. "Fill", p .. "Fill.build", "C", { "C", "A", "Flat" })
    add(bar, A, p .. "Fill", p .. "Fill.base", "dark", { "dark", "quiet" })
    add(bar, A, p .. "Fill", p .. "Fill.depth", Style.PORCELAIN_TIMING.depth.dark, { lo = 0, hi = 110 })
    add(bar, A, p .. "Fill", p .. "Fill.alpha", T.fillAlpha, SHARE)
    add(bar, A, p .. "Fill", p .. "Fill.saturation", 1, GAIN)
    add(bar, A, p .. "Fill", p .. "Fill.brightness", 1, GAIN)
    add(bar, A, p .. "Fill", p .. "Fill.texture", "Flat", LIST)
    add(bar, A, p .. "Track", p .. "Track.color", T.track, COLOR)
    add(bar, A, p .. "Track", p .. "Track.alpha", T.trackAlpha, SHARE)
    add(bar, A, p .. "Track", p .. "Track.texture", "Flat", LIST)
    add(bar, A, p .. "Border", p .. "Border.color", T.border, COLOR)
    add(bar, A, p .. "Border", p .. "Border.alpha", T.borderAlpha, SHARE)
    add(bar, A, p .. "Border", p .. "Border.size", 1, { lo = 0, hi = 8 })
    add(bar, A, p .. "Accent", p .. "Accent.on", true, SWITCH)
    add(bar, A, p .. "Accent", p .. "Accent.source", "class", SOURCES)
    add(bar, A, p .. "Accent", p .. "Accent.custom", P.cream, COLOR)
    add(bar, A, p .. "Accent", p .. "Accent.weight", T.weight, { lo = 1, hi = 8 })
    add(bar, A, p .. "Accent", p .. "Accent.strength", 100, { lo = 0, hi = 100 })
    add(bar, A, p .. "Accent", p .. "Accent.tracerAlpha", T.tracerAlpha, SHARE)
    add(bar, A, p .. "Accent", p .. "Accent.headAlpha", T.headAlpha, SHARE)
    add(bar, A, p .. "Signature", p .. "Signature.on", true, SWITCH)
    add(bar, A, p .. "Signature", p .. "Signature.source", "class", SOURCES)
    add(bar, A, p .. "Signature", p .. "Signature.custom", P.cream, COLOR)
    add(bar, A, p .. "Signature", p .. "Signature.alpha", T.signatureAlpha, SHARE)
    add(bar, A, p .. "Signature", p .. "Signature.weight", Construct.SIGNATURE.weight, { lo = 1, hi = 8 })
    add(bar, A, p .. "Signature", p .. "Signature.reach", Construct.SIGNATURE.reach, SHARE)
end

-- A timing text t (castSpell, castTime, swingLabel, swingTime) in its font role: shown, font,
-- size (0 fits the bar), outline, shadow, opacity, color source, alignment and offsets.
function PT.TextProps(bar, t, role, align)
    add(bar, C, "content", t .. ".show", true, SWITCH)
    add(bar, A, t, t .. ".font", Style.TYPE[role].font, LIST)
    add(bar, A, t, t .. ".size", 0, { lo = 0, hi = 60 })
    add(bar, A, t, t .. ".outline", "", OUTLINES)
    add(bar, A, t, t .. ".shadow", false, SWITCH)
    add(bar, A, t, t .. ".alpha", 1, SHARE)
    add(bar, A, t, t .. ".source", "neutral", SOURCES)
    add(bar, A, t, t .. ".custom", Style.PLAYER.cream, COLOR)
    add(bar, A, t, t .. ".align", align, ALIGNS)
    add(bar, A, t, t .. ".x", 0, OFFSET)
    add(bar, A, t, t .. ".y", 0, OFFSET)
end

-- Daylight UI's fade fields for a bar's own fade (Fade.lua v2.8.3 Fade.DEFAULT, as the player's).
local function fadeDefaults()
    return { mode = "never", alpha = 0, mouseover = true, target = true, targetEnemy = false, delay = 4.5, opacity = 1 }
end
PT.FadeDefaults = fadeDefaults

-- The cast bar's own keys (T1 pre-flight; player-parity.md 3.7).
add("cast", C, "cast", "cast.on", true, SWITCH)
add("cast", "position", "castPlace", "cast.at", "below", { "below", "free" })
add("cast", "position", "castPlace", "cast.from", "frame", { "frame", "power" })
add("cast", "size", "castPlace", "cast.gap", 2 / REF, { lo = 0, hi = 40 })
add("cast", "size", "castPlace", "cast.height", 24 / REF, { lo = 4, hi = 100 })
add("cast", "size", "castPlace", "cast.width", 348 / REF, { lo = 40, hi = 1600 })
add("cast", C, "cast", "cast.reverse", false, SWITCH)
add("cast", C, "cast", "cast.reveal", true, SWITCH)
add("cast", C, "cast", "cast.motion", "none", LIST)
add("cast", C, "cast", "castIcon.show", false, SWITCH)

-- Instant casts over the global cooldown: Daylight UI's casts.instant row is disabled while its
-- cast bar is off (Options.lua v2.8.3 castbars page, off("playerCastbar.enabled")), so it and the
-- direction it gates are replacements here (ledger 1.9ap).
add("cast", C, "cast", "cast.instant", false, SWITCH)
add("cast", C, "cast", "cast.instantFill", "drain", { "drain", "fill" })

-- The interrupt hold's and the non-interruptible cue's colors: Daylight UI hides casts.interrupted
-- and casts.locked under its default fill "pair" (Options.lua v2.8.3 castbars, fillIs("casts.fill",
-- "pair")) and refuses their public write there, so both are replacements here (ledger 1.9ap).
add("cast", A, "cast", "cast.interruptedColor", Style.TIMING_CUES.interrupted, COLOR)
add("cast", A, "cast", "cast.lockedColor", Style.TIMING_CUES.locked, COLOR)
add("cast", C, "castTime", "castTime.format", "left", { "left", "total" })
PT.LookProps("cast", "cast")
PT.TextProps("cast", "castSpell", "body", "LEFT")
PT.TextProps("cast", "castTime", "numbers", "RIGHT")

-- The texts' switches reset with their text, so Reset cast bar reaches them.

Player.GROUP["castSpell.show"], Player.GROUP["castTime.show"] = "castSpell", "castTime"

-- == The material look (docs/tasks/p1-cast.yaml) ==
--
-- cast.look is "ivory", the cast on the material (Render.Material) in the comic print with
-- its state looks, or "porcelain", the look before it, whose keys all stay. Untouched it
-- follows the body: V2 draws Ivory, Porcelain draws Porcelain. Each state has its three colors
-- and a switch (off: the cast's own colors); each layer its switch, color, opacity and size.
-- Sizes are reference px (Style.CAST).

local CA = Style.CAST
local SIZE8, SOFT, ANGLE = { lo = 0, hi = 8 }, { lo = 0, hi = 20 }, { lo = 0, hi = 40 }
local OWN = { "state", "custom" }
add("cast", A, "cast", "cast.look", "ivory", { "ivory", "porcelain" })
add("cast", A, "castShape", "castShape.cut", CA.cut, ANGLE)
add("cast", A, "castShape", "castShape.tail", CA.tail, ANGLE)
add("cast", A, "castFace", "castFace.stop", CA.stopAt, SHARE)
add("cast", A, "castFace", "castFace.alpha", 1, SHARE)
add("cast", A, "castFace", "castFace.texture", "Flat", LIST)
add("cast", A, "castFace", "castWell.color", CA.well, COLOR)
add("cast", A, "castFace", "castWell.alpha", 1, SHARE)

-- The states in the order a hold, the flag and a channel pick them, each with its key group.
PT.STATES = { "normal", "channel", "protected", "interrupted", "completed" }
PT.STATE_GROUP = {}
for _, k in ipairs(PT.STATES) do
    local g = "cast" .. k:sub(1, 1):upper() .. k:sub(2)
    PT.STATE_GROUP[k] = g
    if k ~= "normal" then add("cast", A, g, g .. ".on", true, SWITCH) end
    for i = 1, 3 do add("cast", A, g, g .. ".color" .. i, CA.states[k][i], COLOR) end
end
add("cast", A, "castProtected", "castProtected.rim", CA.rim.protected, COLOR)
add("cast", A, "castInterrupted", "castInterrupted.rim", CA.rim.interrupted, COLOR)
add("cast", A, "castCompleted", "castCompleted.hold", CA.hold, { lo = 0, hi = 3 })

add("cast", A, "castRim", "castRim.on", true, SWITCH)
add("cast", A, "castRim", "castRim.source", "custom", OWN)
add("cast", A, "castRim", "castRim.custom", CA.border.color, COLOR)
add("cast", A, "castRim", "castRim.alpha", CA.border.alpha, SHARE)
add("cast", A, "castRim", "castRim.size", CA.border.size, SIZE8)
add("cast", A, "castBloom", "castBloom.on", true, SWITCH)
add("cast", A, "castBloom", "castBloom.source", "state", OWN)
add("cast", A, "castBloom", "castBloom.custom", CA.states.normal[2], COLOR)
add("cast", A, "castBloom", "castBloom.alpha", CA.bloom.alpha, SHARE)
add("cast", A, "castBloom", "castBloom.softness", CA.bloom.sigma, SOFT)
add("cast", A, "castBloom", "castBloom.spread", CA.bloom.spread, SOFT)
add("cast", A, "castShadow", "castShadow.on", true, SWITCH)
add("cast", A, "castShadow", "castShadow.color", CA.shadow.color, COLOR)
add("cast", A, "castShadow", "castShadow.alpha", CA.shadow.alpha, SHARE)
add("cast", A, "castShadow", "castShadow.softness", CA.shadow.sigma, SOFT)
add("cast", A, "castShadow", "castShadow.spread", CA.shadow.spread, SOFT)
add("cast", A, "castShadow", "castShadow.x", 0, { lo = -100, hi = 100 })
add("cast", A, "castShadow", "castShadow.y", -CA.shadow.y, { lo = -100, hi = 100 })
for _, layer in ipairs({ { "castGlow", CA.lead.glowAlpha, CA.lead.glow, { lo = 0, hi = 60 }, "state", CA.states.normal[3] },
    { "castEdge", CA.lead.edgeAlpha, CA.lead.edge, SIZE8, "custom", CA.lead.color } }) do
    local g = layer[1]
    add("cast", A, g, g .. ".on", true, SWITCH)
    add("cast", A, g, g .. ".source", layer[5], OWN)
    add("cast", A, g, g .. ".custom", layer[6], COLOR)
    add("cast", A, g, g .. ".alpha", layer[2], SHARE)
    add("cast", A, g, g .. ".size", layer[3], layer[4])
end
for _, layer in ipairs({ { "castDots", CA.dots, CA.dots.pitch, { lo = 3, hi = 14 } },
    { "castBurst", CA.burst, CA.burst.size, { lo = 0, hi = 200 } } }) do
    local g = layer[1]
    add("cast", A, g, g .. ".on", true, SWITCH)
    add("cast", A, g, g .. ".color", layer[2].color, COLOR)
    add("cast", A, g, g .. ".alpha", layer[2].alpha, SHARE)
    add("cast", A, g, g .. ".size", layer[3], layer[4])
end
add("cast", A, "castBurst", "castBurst.rate", CA.burst.rate, { lo = 0, hi = 30 })
add("cast", A, "castShatter", "castShatter.on", true, SWITCH)
add("cast", A, "castShatter", "castShatter.color", CA.shatter.color, COLOR)
add("cast", A, "castShatter", "castShatter.slash", CA.shatter.slash, COLOR)
add("cast", A, "castShatter", "castShatter.alpha", CA.shatter.alpha, SHARE)
add("cast", A, "castShatter", "castShatter.size", CA.shatter.size, { lo = 0, hi = 200 })
add("cast", A, "castShatter", "castShatter.speed", CA.shatter.speed, { lo = 0.25, hi = 3 })
add("cast", A, "castTicks", "castTicks.color", CA.ticks.color, COLOR)
add("cast", A, "castTicks", "castTicks.alpha", CA.ticks.alpha, SHARE)
add("cast", A, "castTicks", "castTicks.size", CA.ticks.width, SIZE8)
add("cast", A, "castHatch", "castHatch.on", true, SWITCH)
add("cast", A, "castHatch", "castHatch.color", CA.hatch.color, COLOR)
add("cast", A, "castHatch", "castHatch.alpha", CA.hatch.alpha, SHARE)
add("cast", A, "castHatch", "castHatch.size", CA.hatch.pitch, { lo = 0, hi = 30 })
add("cast", A, "castFault", "castFault.on", true, SWITCH)
add("cast", A, "castFault", "castFault.color", CA.fault.color, COLOR)
add("cast", A, "castFault", "castFault.alpha", CA.fault.alpha, SHARE)
add("cast", A, "castFault", "castFault.size", CA.fault.width, SIZE8)
add("cast", C, "castText", "castText.place", "inside", { "below", "inside" })
add("cast", A, "castTime", "castTime.stateInk", false, SWITCH)

-- The look's defaults: untouched, the look follows the body, and the texts' font, outline and
-- sizes follow the look (Porcelain's fit inside the bar).
local LOOK_OF = { v2 = "ivory", porcelain = "porcelain" }
Player.FOLLOW.computed["cast.look"] = function(t) return LOOK_OF[Player.Body(t)] or "ivory" end
local function byLook(ivory, porcelain)
    return function(t) if t["cast.look"] == "porcelain" then return porcelain end return ivory end
end
Player.FOLLOW.computed["castSpell.size"] = byLook(CA.text.label / REF, 0)
Player.FOLLOW.computed["castTime.size"] = byLook(CA.text.time / REF, 0)
for _, t in ipairs({ "castSpell", "castTime" }) do
    Player.FOLLOW.computed[t .. ".font"] = byLook(Media.DISPLAY, Player.DEFAULTS[t .. ".font"])
    Player.FOLLOW.computed[t .. ".outline"] = byLook("THICKOUTLINE", Player.DEFAULTS[t .. ".outline"])
end

-- Whether store s draws the cast in Ivory Pulse.
function PT.Ivory(s) return s["cast.look"] ~= "porcelain" end

Player.DEFAULTS.castHome = { x = 0, y = 0 }
Player.DEFAULTS.castFade = fadeDefaults()
Player.KIND.castFade = "fade"
mark("castFade", "cast")
table.sort(Player.FOLLOW.keys)

-- Quiet Class fills the timing bars at the Quiet base and depth too (timing-power 4.3).
Player.PRESETS.quiet["castFill.base"] = "quiet"
Player.PRESETS.quiet["castFill.depth"] = Style.PORCELAIN_TIMING.depth.quiet

-- The Cast bar page's section for Follow global and Reset section (Links.lua): every cast setting but
-- the fade.
do
    local keys = {}
    for key, bar in pairs(Player.TIMING) do
        if bar == "cast" and key ~= "castFade" then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for _, id in ipairs({ Player.KEY, "target", "focus" }) do ns.Links.Section(id, "cast", keys) end
end

PT.MOVER = "player.cast"
PT.DAYLIGHT_MOVER = "unitframes.playerCastbar"

-- Daylight UI's cast bar's first spot (Units.lua v2.8.3: BOTTOM, 0, 180 from the screen's bottom).
PT.DAYLIGHT_HOME = { x = 0, bottom = 180 }

-- The keys whose change lays the cast bar out again; the rest repaint it.
PT.LAYOUT = { ["cast.at"] = true, ["cast.from"] = true, ["cast.gap"] = true, ["cast.height"] = true,
    ["cast.width"] = true, ["cast.on"] = true, ["cast.reverse"] = true, ["castIcon.show"] = true }

-- == First adoption ==
--
-- Each replacement takes Daylight UI's playerCastbar row once, by its meaning, only when the row
-- is off its default and never over a value set here (ledger 1.9ap, 1.9aq (a)). "above" and
-- "middle" are T3's: such a bar is adopted as "below" (player-parity.md 4.6). The bar animation
-- (barFx.style) is adopted once too, for the cast bar and the swing lanes, under its own mark
-- (ledger 1.9bs item 2; PT.ADOPT_MOTION).

local POS = { left = "LEFT", center = "CENTER", right = "RIGHT" }
PT.ADOPT = {
    { "cast.at", "playerCastbar.at", { free = "free" } },
    { "cast.from", "playerCastbar.from", { power = "power" } },
    { "cast.width", "playerCastbar.width" }, { "cast.height", "playerCastbar.height" },
    { "cast.reverse", "playerCastbar.reverseFill" }, { "castIcon.show", "playerCastbar.showIcon" },
    { "cast.instant", "casts.instant" }, { "cast.instantFill", "casts.instantFill" },
    { "cast.interruptedColor", "casts.interrupted" }, { "cast.lockedColor", "casts.locked" },
    { "castSpell.show", "playerCastbar.spell.show" }, { "castSpell.size", "playerCastbar.spell.size" },
    { "castSpell.align", "playerCastbar.spell.pos", POS }, { "castSpell.x", "playerCastbar.spell.x" },
    { "castSpell.y", "playerCastbar.spell.y" }, { "castSpell.custom", "playerCastbar.spell.color" },
    { "castTime.show", "playerCastbar.time.show" }, { "castTime.format", "playerCastbar.time.format" },
    { "castTime.size", "playerCastbar.time.size" }, { "castTime.align", "playerCastbar.time.pos", POS },
    { "castTime.x", "playerCastbar.time.x" }, { "castTime.y", "playerCastbar.time.y" },
    { "castTime.custom", "playerCastbar.time.color" },
    { "castTrack.texture", "playerCastbar.media.barBack", "lsm" },
    { "castSpell.font", "playerCastbar.media.font", "font" }, { "castTime.font", "playerCastbar.media.font", "font" },
}
PT.ADOPT_FADE = { "mode", "alpha", "mouseover", "target", "targetEnemy", "delay", "opacity" }

-- Daylight UI's bar animation on the cast bar and on the swing timer, adopted once (mark
-- motionAdopted), apart from the bars' first adoptions so a store that ran them still takes it.
PT.ADOPT_MOTION = {
    { "cast.motion", "playerCastbar.barFx.style", "motion" },
    { "swing.motion", "swing.barFx.style", "motion" },
}

-- A custom text color adopted also picks the custom source.
local SOURCE_OF = { ["castSpell.custom"] = "castSpell.source", ["castTime.custom"] = "castTime.source" }

-- Whether style is one of the bar animations Daylight UI offers now (API.BarMotions).
local function motionOffered(style)
    if type(style) ~= "string" or secret(style) then return false end
    for _, c in ipairs(Daylight.BarMotions()) do
        if c[1] == style then return true end
    end
    return false
end

-- Adopts rows (key, path, map) for store s into the table into (Player.AdoptInto; s when not
-- given); true when any row answered. map: "lsm" (a back texture), "font", "motion" (an offered bar
-- animation), or a table of values.
function PT.AdoptRows(s, rows, into)
    into = into or s
    local answered = false
    for _, row in ipairs(rows) do
        local key, path, map = row[1], row[2], row[3]
        local d = Daylight.IsDefault("UnitFrames", path)
        if type(d) ~= "nil" then answered = true end
        if d == false and Player.AdoptOpen(s, into, key) then
            local v = Daylight.Setting("UnitFrames", path)
            if map == "lsm" then
                v = Player.DaylightBar(v)
            elseif map == "font" then
                v = (type(v) == "string" and not secret(v) and v ~= "general") and v or nil
            elseif map == "motion" then
                v = motionOffered(v) and v or nil
            elseif type(map) == "table" then
                v = map[v]
            end
            if type(v) ~= "nil" then v = Player.Allowed(Player.SETTINGS[key], v) end
            if type(v) ~= "nil" then
                into[key] = v
                if SOURCE_OF[key] then into[SOURCE_OF[key]] = "custom" end
            end
        end
    end
    return answered
end
PT.SOURCE_OF = SOURCE_OF

-- Adopts a fade table area from Daylight UI's path.fade.* rows into the table into (s when not
-- given).
function PT.AdoptFade(s, area, path, into)
    into = into or s
    local answered = false

    -- The fields the target held before this pass. A field adopted here never counts as held,
    -- so adopting one row does not stop its siblings.

    local had = {}
    local before = rawget(into, area)
    if type(before) == "table" then
        for field, v in pairs(before) do
            if type(v) ~= "nil" then had[field] = true end
        end
    end

    for _, field in ipairs(PT.ADOPT_FADE) do
        local full = path .. ".fade." .. field
        local d = Daylight.IsDefault("UnitFrames", full)
        if type(d) ~= "nil" then answered = true end
        if d == false and not had[field] then
            local v = Player.Allowed(Player.FADE_FIELDS[field], Daylight.Setting("UnitFrames", full))
            if type(v) ~= "nil" then
                if type(rawget(into, area)) ~= "table" then into[area] = {} end
                into[area][field] = v
            end
        end
    end

    -- A fade table the target now has is whole: the fields nothing set take the defaults.
    local t = rawget(into, area)
    if type(t) == "table" then
        for field, v in pairs(fadeDefaults()) do
            if type(t[field]) == "nil" then t[field] = v end
        end
    end
    return answered
end

-- A detached bar's first spot (a CENTER offset in UIParent units): Daylight UI's saved spot for
-- its own, else its first spot, BOTTOM-anchored at bottom with height units.
function PT.Home(mover, home, height)
    local x, y = Daylight.Mover.Saved(mover)
    if x then return { x = x, y = y } end
    local screen = UIParent:GetHeight() or 768
    return { x = home.x, y = -screen / 2 + home.bottom + height / 2 }
end

-- First adoption of the cast bar's replacements, once per store (mark castAdopted), of the bar
-- animation (mark motionAdopted), and of the swing timer's (PlayerSwing.Adopt), into the table
-- (Player.AdoptInto; s when not given). The bar's spot goes on the store. Daylight UI is never
-- written.
function PT.Adopt(s, into)
    into = into or s
    if type(rawget(s, "castAdopted")) == "nil" then
        local a = PT.AdoptRows(s, PT.ADOPT, into)
        local b = PT.AdoptFade(s, "castFade", "playerCastbar", into)
        if a or b then s.castAdopted = true end
    end
    if type(rawget(s, "motionAdopted")) == "nil" and PT.AdoptRows(s, PT.ADOPT_MOTION, into) then
        s.motionAdopted = true
    end
    if type(rawget(s, "castHome")) == "nil" then
        s.castHome = PT.Home(PT.DAYLIGHT_MOVER, PT.DAYLIGHT_HOME, rawget(s, "cast.height") or Player.DEFAULTS["cast.height"])
    end
    if ns.PlayerSwing then ns.PlayerSwing.Adopt(s, into) end
end

-- == The timing bar ==
--
-- One bar (timing-power 4.2): its frame, the status bar (track and fill), a view one level up for
-- the border and the detached signature, a clipping frame over the bar for the tracer and head,
-- a frame above that for Daylight UI's marks (ticks, the wind-up line), and the text layer on top.

function PT.NewBar(parent, id)
    local b = {}
    local frame = CreateFrame("Frame", nil, parent)
    local bar = Render.Bar(frame, "Flat")
    bar:SetAllPoints(frame)
    local L = bar:GetFrameLevel()
    b.view = Render.NewView(frame, { id = id, level = L + 1 })
    local clip = CreateFrame("Frame", nil, frame)
    clip:SetAllPoints(bar)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(L + 2)
    clip:EnableMouse(false)
    b.acc = Render.Tracer(bar, clip)
    local marks = CreateFrame("Frame", nil, frame)
    marks:SetAllPoints(bar)
    marks:SetFrameLevel(L + 3)
    marks:EnableMouse(false)
    local layer = CreateFrame("Frame", nil, frame)
    layer:SetAllPoints(frame)
    layer:SetFrameLevel(L + 4)
    layer:EnableMouse(false)
    b.frame, b.bar, b.clip, b.marks, b.layer, b.id = frame, bar, clip, marks, layer, id
    b.label = Render.Text(layer, nil, T.text)
    b.time = Render.Text(layer, nil, T.text)
    b.label:SetWordWrap(false)
    b.icon = Render.Icon(layer)
    b.icon:Hide()
    b.origin = { x = 0, y = 0 }
    frame:Hide()
    return b
end

-- Whether a texture key is one of PenUltimate UI's material fields (Media.MATERIALS with a file).
function PT.IsField(key)
    for _, m in ipairs(Media.MATERIALS) do
        if m == key and Media.BarFile(key) ~= Media.WHITE then return true end
    end
    return false
end

-- The values a timing bar's colors come from (prefix p of store st), for Style.PlayerPowerColors.
-- hand, a swing lane's own { source, custom }, stands for the bar's fill color source.
function PT.FillValues(st, p, override, hand)
    local v = { source = st[p .. "Fill.source"], custom = st[p .. "Fill.custom"], build = st[p .. "Fill.build"],
        base = st[p .. "Fill.base"], depth = st[p .. "Fill.depth"], alpha = st[p .. "Fill.alpha"],
        saturation = st[p .. "Fill.saturation"], brightness = st[p .. "Fill.brightness"],
        trackColor = st[p .. "Track.color"], trackAlpha = st[p .. "Track.alpha"],
        borderColor = st[p .. "Border.color"], borderAlpha = st[p .. "Border.alpha"] }
    if hand then v.source, v.custom = hand.source, hand.custom end

    -- A state or spell color overrides the source hue (timing-power 4.3, ledger 1.9s item 5).

    if override then v.source, v.custom = "custom", override end
    return v
end

-- Daylight UI's bar animation style on bar, for a kind ("cast" or "swing") of unit. sample: a function giving the
-- class token of a Settings Preview, whose bar Daylight UI does not keep.
function PT.Motion(bar, kind, style, unit, sample)
    if sample then return Daylight.SampleMotion(bar, kind, style or "none", sample()) end
    return Daylight.BarMotion(bar, kind, style or "none", unit)
end

-- A color source: the class color, cream, or custom.
local function sourced(st, key, class)
    local s = st[key .. ".source"]
    if s == "custom" and type(st[key .. ".custom"]) == "table" then return st[key .. ".custom"] end
    if s == "neutral" then return Style.PLAYER.cream end
    return class
end
PT.Sourced = sourced

-- The class token the bars take their color from (the player's).
function PT.ClassToken()
    local _, token = game("UnitClass", "player")
    if secret(token) then return nil end
    return token
end

-- The class token of bar b's unit: its instance's (b.classOf), else the player's.
local function classOf(b)
    if b and b.classOf then return b.classOf() end
    return PT.ClassToken()
end
PT.ClassOf = classOf

-- Paints bar b from prefix p of store st: the fill's three stops from the class color, a swing
-- lane's own source (b.hand) or the override (a state or spell color), the track, and the tracer
-- and head colors at strength. Returns the colors used.
function PT.PaintBar(b, st, p, override)
    local token = classOf(b)
    local hid = b.hidden and b.hidden()
    local class = hid or Style.ClassColor(token)
    local v = PT.FillValues(st, p, override, b.hand)
    local pc = Style.PlayerPowerColors(v, Style.FloatBytes(Style.ClassColor(token)), class)
    local M = Media
    local reversed = b.bar.reversed == true

    -- A reversed bar never wears a field texture (ledger 1.9bj, 1.9br): the status bar would crop
    -- it from its left edge.

    local fillKey = st[p .. "Fill.texture"] or "Flat"
    if reversed and PT.IsField(fillKey) then fillKey = "Flat" end
    b.fillFile = M.BarFile(fillKey)
    Render.BarFiles(b.bar, M.WHITE, Player.BackFile(M, st[p .. "Track.texture"]))
    Render.BarColors(b.bar, pc.track, pc.track, pc.trackAlpha)
    Render.FillStops(b.bar, pc.stops, pc.fillAlpha, b.H and round(b.H * T.split) or 0, b.fillFile)
    local s = (st[p .. "Accent.strength"] or 100) / 100
    local ac = sourced(st, p .. "Accent", class)
    Render.Paint(b.acc.tracer, ac, (st[p .. "Accent.tracerAlpha"] or T.tracerAlpha) * s)
    Render.Paint(b.acc.head, ac, (st[p .. "Accent.headAlpha"] or T.headAlpha) * s)
    b.colors = { stops = pc.stops, fillAlpha = pc.fillAlpha, track = pc.track, class = class, token = token, hidden = hid,
        border = pc.border, borderAlpha = pc.borderAlpha, accent = ac, strength = s,
        signature = sourced(st, p .. "Signature", class) }
    return b.colors
end

-- Whether the tracer and head draw on bar b now: an attached bar, the accent on, strength above
-- 0, a running fill (ledger 1.9bq: a detached bar draws none until 8.4 is ruled).
function PT.AccentShown(b, st, p, running)
    local on = running and b.attached and st[p .. "Accent.on"] ~= false and (st[p .. "Accent.strength"] or 100) > 0
    b.acc.tracer:SetShown(on)
    b.acc.head:SetShown(on)
    return on
end

-- The decoration draw list of bar b: the border on its outer rows, and the detached signature
-- (4.4) when the bar is on its own.
function PT.DrawList(b, st, p, c, Href, k)
    local list = Style.PanelContext({ timingBorder = c.border, timingSignature = c.signature })
    local id = b.id
    local function put(key, x, y, w, h, tint, alpha, sub)
        if w <= 0 or h <= 0 then return end
        list[#list + 1] = { key = id .. ":" .. key, host = id, role = "body", layer = "ARTWORK", sub = sub or 0,
            x = x, y = y, w = w, h = h, alpha = alpha, tint = { a = tint } }
    end
    local W, H, n = b.W, b.H, st[p .. "Border.size"] or 1
    if n > 0 then
        put("borderTop", 0, 0, W, n, "timingBorder", c.borderAlpha)
        put("borderBottom", 0, H - n, W, n, "timingBorder", c.borderAlpha)
        put("borderLeft", 0, n, n, H - 2 * n, "timingBorder", c.borderAlpha)
        put("borderRight", W - n, n, n, H - 2 * n, "timingBorder", c.borderAlpha)
    end
    if b.signature and st[p .. "Signature.on"] ~= false then
        local run, _, paint = Construct.TimingSignature(W, Href, k, 768, false, st[p .. "Signature.weight"])
        if (st[p .. "Signature.reach"] or Construct.SIGNATURE.reach) ~= Construct.SIGNATURE.reach then
            local R = round(W * st[p .. "Signature.reach"])
            paint[1] = { x = 0, y = 0, w = R, h = run.h }
        end
        for i, r in ipairs(paint) do put("signature" .. i, r.x, r.y, r.w, r.h, "timingSignature", st[p .. "Signature.alpha"], 1) end
    end
    return list
end

-- The label and time sizes in px for a bar Href reference px tall (4.2, G:113). A set size
-- (units) draws as set on any bar. Unset, they are min(12 or 10, H - 2) and min(17 or 12, H - 1)
-- reference px, and nil under 9.
function PT.TextSizes(st, kind, labelKey, timeKey, Href, k)
    local function size(key, ref, minus)
        local set = st[key .. ".size"]
        if set and set > 0 then return set * k end
        if Href < T.textMin then return nil end
        return math.min(ref, Href - minus) * k / REF
    end
    return size(labelKey, T.label[kind], 2), size(timeKey, T.time[kind], 1)
end

-- Places a text fs on bar b: its font at px, anchored by its alignment at the contract's inset,
-- the bar's middle or its end, its baseline at h / 2 + 0.34 x size (4.2), plus offsets. at
-- (optional) gives its own inset and baseline in px (the Ivory look's texts under the strip).
function PT.PlaceText(b, fs, st, key, px, k, lead, at)
    Render.Font(fs, st[key .. ".font"], px, { outline = st[key .. ".outline"], shadow = st[key .. ".shadow"] == true })
    local align = st[key .. ".align"]
    local inset = at and at.inset or round(T.inset * k / REF)
    local W = b.W
    local x
    if align == "RIGHT" then
        x = W - inset
    elseif align == "CENTER" then
        x = round(W / 2)
    else
        x = inset + (lead or 0)
    end
    x = x + round(st[key .. ".x"] * k)
    local base = (at and at.base or round(b.H / 2 + 0.34 * px)) - round(st[key .. ".y"] * k)
    local top = base - Style.UNIT.ascent * px
    fs:ClearAllPoints()
    local point = align == "RIGHT" and "TOPRIGHT" or align == "CENTER" and "TOP" or "TOPLEFT"
    fs:SetPoint(point, b.layer, "TOPLEFT", Geometry.Px(b.frame, x), -Geometry.Px(b.frame, top))
    fs:SetJustifyH(align)
end

-- Text colors for a timing text key: the source's color at its opacity. neutral (optional) is the
-- look's own default ink.
function PT.TextColor(fs, st, key, c, neutral, share)
    local ink = neutral or T.text
    local s = st[key .. ".source"]
    if s == "custom" and type(st[key .. ".custom"]) == "table" then ink = st[key .. ".custom"] end
    if s == "class" and (c.token or c.hidden) then ink = c.hidden or Style.ClassTextColor(c.token) end
    Render.TextColor(fs, ink, st[key .. ".alpha"] * (share or 1))
end

-- Sets bar b to fill from the right (on) or the left: the only reverse fill on the timing bars.
function PT.Reverse(b, on)
    b.bar:SetReverseFill(on)
    b.bar.reversed = on
end

-- Lays bar b out W x H physical px: the tracer and head n px, the decoration list, the texts.
-- o: { attached, signature, Href, k, kind, label, time, icon, reverse, p }.
function PT.LayBar(b, st, o)
    local p, k = o.p, o.k
    b.W, b.H, b.attached, b.signature = o.W, o.H, o.attached == true, o.signature == true
    b.frame:SetSize(Geometry.Px(b.frame, o.W), Geometry.Px(b.frame, o.H))
    PT.Reverse(b, o.reverse == true)
    Render.LayTracer(b.acc, st[p .. "Accent.weight"] or T.weight)
    local c = PT.PaintBar(b, st, p, b.override)
    b.list = PT.DrawList(b, st, p, c, o.Href, k)
    Render.Execute(b.view, b.list, b.origin)
    local lead = 0
    if o.icon then
        local s = o.H
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b.layer, "TOPLEFT", 0, 0)
        b.icon:SetSize(Geometry.Px(b.frame, s), Geometry.Px(b.frame, s))
        b.icon:Show()
        lead = s
    else
        b.icon:Hide()
    end
    b.iconLead = lead
    local lpx, tpx = PT.TextSizes(st, o.kind, o.label, o.time, o.Href, k)
    local labelOn, timeOn = o.labelOn, o.timeOn
    if labelOn == nil then labelOn = st[o.label .. ".show"] ~= false end
    if timeOn == nil then timeOn = st[o.time .. ".show"] ~= false end
    labelOn, timeOn = lpx ~= nil and labelOn, tpx ~= nil and timeOn
    if labelOn then PT.PlaceText(b, b.label, st, o.label, lpx, k, lead) end
    if timeOn then PT.PlaceText(b, b.time, st, o.time, tpx, k) end
    b.label:SetShown(labelOn)
    b.time:SetShown(timeOn)
    PT.TextColor(b.label, st, o.label, c)
    PT.TextColor(b.time, st, o.time, c)
end

-- == The Ivory Pulse bar (the cast's; Study 030) ==

-- Whether settings colors a and b are the same.
local function alike(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

-- Whether a state's own rim can show in s: no rim color was picked for every state.
function PT.StateRim(s)
    local rim = s["castRim.custom"]
    return s["castRim.source"] ~= "custom" or rim ~= nil and alike(rim, CA.border.color)
end

-- The rim of state kind in s, nil for the cast's own color. The shipped rim color gives way to a state's rim
-- once the player picked that one.
local function rimOf(s, kind)
    local own = CA.rim[kind] and s[PT.STATE_GROUP[kind] .. ".rim"]
    if s["castRim.source"] ~= "custom" then return own or nil end
    local rim = s["castRim.custom"]
    if own and PT.StateRim(s) and not alike(own, CA.rim[kind]) then return own end
    return rim
end

-- State kind's look in store s: its three stops (flat, a spell's color or the cast's custom fill,
-- draws them in one color), its border, its bloom, its glow and edge, and the time's ink.
function PT.IvoryState(s, kind, flat)
    local g = PT.STATE_GROUP[kind]
    local stops = flat and { flat, flat, flat } or { s[g .. ".color1"], s[g .. ".color2"], s[g .. ".color3"] }
    local mid, last = stops[2], stops[3]
    return { kind = kind, stops = stops, ink = last,
        rim = rimOf(s, kind) or mid,
        bloom = s["castBloom.source"] == "custom" and s["castBloom.custom"] or mid,
        glow = s["castGlow.source"] == "custom" and s["castGlow.custom"] or last,
        edge = s["castEdge.source"] == "custom" and s["castEdge.custom"] or last }
end

local function onKey(s, key) return s[key] ~= false end

-- The color of stops when all three are the same, else nil.
local function oneColor(stops)
    local a = stops[1]
    for i = 2, 3 do
        for j = 1, 3 do if stops[i][j] ~= a[j] then return nil end end
    end
    return a
end

-- Whether any state of settings s fills its strip with more than one color.
function PT.Blends(s)
    if s["castFill.source"] == "custom" then return false end
    for _, g in pairs(PT.STATE_GROUP) do
        if s[g .. ".on"] ~= false and not oneColor({ s[g .. ".color1"], s[g .. ".color2"], s[g .. ".color3"] }) then return true end
    end
    return false
end

-- Whether an interrupt on a bar of settings s shatters.
function PT.Shatters(s)
    return PT.Ivory(s) and onKey(s, "castShatter.on") and (s["castShatter.alpha"] or 0) > 0 and (s["castShatter.size"] or 0) > 0
        and Daylight.MotionOn()
end

-- Render.MaterialPaint's values for look (PT.IvoryState) on a W by H px strip at scale px per
-- reference px: right fills it from the right; running draws the glow and edge on its free end.
-- look.ended is how a live cast just ended, nil otherwise: the spark goes with it.
-- The protected look carries the hatch, the interrupted one the fault line. mirror puts the
-- angle on the right end and the tail on the left (the Target's 0,0 193,0 198,14 4,14).
function PT.IvoryValues(s, look, W, H, scale, right, running, mirror)
    local acc = {}
    if running then
        acc.lead = { color = look.glow, edgeColor = look.edge, edge = 0, edgeAlpha = 0,
            glow = onKey(s, "castGlow.on") and s["castGlow.size"] or 0, glowAlpha = s["castGlow.alpha"] }
    end
    local dots, burst = onKey(s, "castDots.on"), (running or look.ended) and onKey(s, "castBurst.on")
    local cut = look.ended == "interrupted"
    local breaks = cut and PT.Shatters(s)
    local speed = s["castShatter.speed"] or 1
    local comic = {
        inked = true, tone = dots and { color = s["castDots.color"], alpha = s["castDots.alpha"], pitch = s["castDots.size"] } or nil,
        slant = { color = look.edge, alpha = onKey(s, "castEdge.on") and s["castEdge.alpha"] or 0, size = s["castEdge.size"] },
        burst = burst and { color = s["castBurst.color"], alpha = s["castBurst.alpha"], size = s["castBurst.size"],
            rate = Daylight.MotionOn() and s["castBurst.rate"] or 0, pop = CA.burst.pop, land = CA.burst.land,
            swell = breaks and 0 or cut and CA.burst.snuff or CA.burst.swell, held = breaks and CA.shatter.freeze / speed or nil,
            finish = breaks and (CA.shatter.freeze + 0.05) / speed or CA.burst.finish, ending = look.ended } or nil,
        shatter = look.kind == "interrupted" and onKey(s, "castShatter.on") and { color = s["castShatter.color"], slash = s["castShatter.slash"],
            ink = look.rim, alpha = s["castShatter.alpha"], size = s["castShatter.size"], speed = speed,
            play = breaks or look.sample and PT.Shatters(s), sample = look.sample } or nil,
    }
    if look.kind == "protected" and onKey(s, "castHatch.on") then
        acc.hatch = { color = s["castHatch.color"], alpha = s["castHatch.alpha"], pitch = s["castHatch.size"] }
    end
    if look.kind == "interrupted" and onKey(s, "castFault.on") then
        acc.fault = { color = s["castFault.color"], alpha = s["castFault.alpha"], width = s["castFault.size"],
            inset = CA.fault.inset, bottom = CA.fault.bottom }
    end
    local flat = oneColor(look.stops)
    return {
        w = W, h = H, scale = scale, side = mirror and "right" or "left", lean = "top",
        fillFrom = right and "right" or "left",
        cut = s["castShape.cut"], tail = { cut = s["castShape.tail"], lean = "bottom" },
        mode = flat and "flat" or "stops", flat = flat, stops = look.stops, stopAt = s["castFace.stop"], alpha = s["castFace.alpha"], texture = s["castFace.texture"],
        well = s["castWell.color"], wellAlpha = s["castWell.alpha"],
        ghostOn = false, glow = 0, grain = 0, identity = { kind = "none" },
        border = { color = look.rim, alpha = onKey(s, "castRim.on") and s["castRim.alpha"] or 0, size = s["castRim.size"] },
        bloom = { color = look.bloom, alpha = onKey(s, "castBloom.on") and s["castBloom.alpha"] or 0,
            sigma = s["castBloom.softness"], spread = s["castBloom.spread"], saturation = 1 },
        shadow = { color = s["castShadow.color"], alpha = onKey(s, "castShadow.on") and s["castShadow.alpha"] or 0,
            sigma = s["castShadow.softness"], spread = s["castShadow.spread"], x = s["castShadow.x"], y = s["castShadow.y"] },
        accents = acc, comic = comic,
    }
end

-- Render.MaterialFlag's values for the protected look (a secret not-interruptible flag).
function PT.IvoryFlag(s, look, running)
    return { stops = look.stops, stopAt = s["castFace.stop"], alpha = s["castFace.alpha"],
        border = { color = look.rim, alpha = onKey(s, "castRim.on") and s["castRim.alpha"] or 0, size = s["castRim.size"] },
        lead = running and look.glow or nil,
        bloom = onKey(s, "castBloom.on") and look.bloom or nil,
        hatch = onKey(s, "castHatch.on") and { color = s["castHatch.color"], alpha = s["castHatch.alpha"],
            pitch = s["castHatch.size"] } or nil }
end

-- What the Ivory strip needs around it, in px, at k px per unit on an H px strip: pad, the
-- bloom's and the shadow's reach past it on every side, band, the texts under it, and how far the spark
-- reaches past its ends and past its top. All 0 for Porcelain.
function PT.IvoryExtent(s, H, k)
    if not PT.Ivory(s) then return 0, 0, 0, 0 end
    local scale = k / REF
    local function reach(layer)
        if not onKey(s, layer .. ".on") or (s[layer .. ".alpha"] or 0) <= 0 then return 0 end
        local sigma = s[layer .. ".softness"] or 0
        return (s[layer .. ".spread"] or 0) + (sigma > 0 and Construct.SOFT_REACH * Construct.BlurSigma(sigma) or 0)
    end
    local moved = math.max(math.abs(s["castShadow.x"] or 0), math.abs(s["castShadow.y"] or 0))
    local shadow = reach("castShadow")
    local pad = math.ceil(math.max(reach("castBloom"), shadow > 0 and shadow + moved or 0) * scale)
    local band = 0
    if s["castText.place"] ~= "inside" then
        local lpx, tpx = PT.TextSizes(s, "cast", "castSpell", "castTime", s["cast.height"] * REF, k)
        for key, px in pairs({ castSpell = lpx, castTime = tpx }) do
            if px and s[key .. ".show"] ~= false then
                local base = H + round(CA.text.below * scale) - round(s[key .. ".y"] * k)
                band = math.max(band, base + math.ceil((1 - Style.UNIT.ascent) * px) - H)
            end
        end
    end
    if not onKey(s, "castBurst.on") or (s["castBurst.alpha"] or 0) <= 0 then return pad, band, 0, 0 end
    local S = Media.COMIC.burst
    local w = (s["castBurst.size"] or 0) * scale / S.star
    return pad, band, math.ceil(w * (0.5 + S.x)), math.max(0, math.ceil((w / S.aspect * (1 + CA.burst.swell) - H) / 2))
end

-- Lays the cast's bar b out in Ivory Pulse, W x H physical px: the material (made on the first
-- Ivory layout), Porcelain's pieces put away, the icon and the texts (under the strip, at the
-- study's places, or inside it). o as PT.LayBar's.
function PT.LayIvory(b, st, o)
    local k = o.k
    local scale = k / REF
    b.W, b.H, b.attached, b.signature = o.W, o.H, o.attached == true, false
    b.frame:SetSize(Geometry.Px(b.frame, o.W), Geometry.Px(b.frame, o.H))
    PT.Reverse(b, o.reverse == true)
    if not b.mat then b.mat = Render.Material(b.bar, { id = b.id .. ":mat" }) end
    Render.FillStops(b.bar, nil)
    if b.bar.onFill and b.bar.onFill.flag then Render.FillFlag(b.bar, st["cast.lockedColor"], 1, nil) end
    PT.AccentShown(b, st, "cast", false)
    b.list = {}
    Render.Execute(b.view, b.list, b.origin)
    local lead = 0
    if o.icon then
        local s = o.H
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b.layer, "TOPLEFT", 0, 0)
        b.icon:SetSize(Geometry.Px(b.frame, s), Geometry.Px(b.frame, s))
        b.icon:Show()
        lead = s
    else
        b.icon:Hide()
    end
    b.iconLead = lead
    local lpx, tpx = PT.TextSizes(st, "cast", o.label, o.time, o.Href, k)
    local labelOn = lpx ~= nil and st[o.label .. ".show"] ~= false
    local timeOn = tpx ~= nil and st[o.time .. ".show"] ~= false
    local at
    if st["castText.place"] ~= "inside" then
        at = { inset = round(CA.text.inset * scale), base = o.H + round(CA.text.below * scale) }
    end
    if labelOn then PT.PlaceText(b, b.label, st, o.label, lpx, k, lead, at) end
    if timeOn then PT.PlaceText(b, b.time, st, o.time, tpx, k, nil, at) end
    b.label:SetShown(labelOn)
    b.time:SetShown(timeOn)
end

-- == The cast bar's function (Daylight UI CastBar.lua v2.8.3, reused under ledger 1.9bk) ==

PT.EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "UNIT_SPELLCAST_SUCCEEDED" }

-- CB.HOLD, CB.GCD_SPELL, CB.INSTANT_MIN, CB.INSTANT_GAP, CB.BATCH_GAP, the time text's tick.
PT.HOLD = 0.6

-- How long an interrupted bar holds with the interrupter's name on it (Motion.KICKED_BY_FOR), and the
-- name a sample shows.
PT.KICKED_HOLD = 2.2
PT.SAMPLE_KICKER = { name = "Kestrel", token = "ROGUE" }
PT.GCD_SPELL = 29515
PT.INSTANT_MIN = 1.0
PT.INSTANT_GAP = 0.15
PT.BATCH_GAP = 1
PT.TEXT_TICK = 0.05

-- How long a cast past its end waits for the game to say how it ended, before the bar closes by itself.
PT.OVERDUE = 0.5

-- The reveal (look.md reveal row; timing-power 4.7), in ms.
PT.REVEAL_MS = 240

-- How many times each channel hits, every rank (CB.CHANNEL_TICKS), as data.
PT.CHANNEL_TICKS = {}
for n, ids in pairs({
    [3] = { 15407, 17311, 17312, 17313, 17314, 18807, 5143, 402174, 1240720, 1240721, 1316995 },
    [4] = { 5144, 12051, 5740, 6219, 11677, 11678 },
    [5] = { 5145, 8416, 8417, 10211, 10212, 25345, 689, 699, 709, 7651, 11699, 11700, 5138, 6226, 11703, 11704,
            1120, 8288, 8289, 11675, 740, 8918, 9862, 9863 },
    [6] = { 1510, 14294, 14295, 1316697 },
    [8] = { 10, 6141, 8427, 10185, 10186, 10187 },
    [10] = { 755, 3698, 3699, 3700, 11693, 11694, 11695, 16914, 17401, 17402 },
    [15] = { 1949, 11683, 11684 },    -- look-ok: spell ids, not a color
}) do
    for _, id in ipairs(ids) do PT.CHANNEL_TICKS[id] = n end
end

-- A sample spell per class for test mode and the Settings Preview (CB.INSTANT_SAMPLES).
PT.SAMPLES = { ROGUE = 1752, MAGE = 2136, PRIEST = 589, DRUID = 8921, HUNTER = 3044, WARRIOR = 1715, PALADIN = 20271,
    WARLOCK = 172, SHAMAN = 8042 }

-- The sample cast, in seconds, its share done, and a sample channel's ticks.
PT.SAMPLE_CAST = { total = 2.5, left = 1.2 }
PT.SAMPLE_VALUE = 1 - PT.SAMPLE_CAST.left / PT.SAMPLE_CAST.total
PT.SAMPLE_TICKS = 5
local STILL = { GetRemainingDuration = function() return PT.SAMPLE_CAST.left end,
    GetTotalDuration = function() return PT.SAMPLE_CAST.total end, GetElapsedPercent = function() return PT.SAMPLE_VALUE end }

-- Daylight UI's casts.* row (public GetSetting), or nil.
local function casts(key) return Daylight.Setting("UnitFrames", "casts." .. key) end

-- Whether the global cooldown runs (gcdRunning): isActive is never secret.
local function gcdRunning()
    local read = C_Spell and C_Spell.GetSpellCooldown
    if type(read) ~= "function" then return false end
    local info = read(PT.GCD_SPELL)
    return type(info) == "table" and not secret(info.isActive) and info.isActive == true
end

local function plainAll(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" or secret(v) then return false end
    end
    return true
end

-- The crafts left after the one under way (recastsLeft; the profession window's count is
-- Daylight UI's internal, so only the client's is read).
local function recastsLeft()
    local ts = rawget(_G, "C_TradeSkillUI")
    local fnn = type(ts) == "table" and ts.GetRemainingRecasts
    if type(fnn) ~= "function" then return 0 end
    local v = fnn()
    if plainAll(v) then return math.max(0, v) end
    return 0
end

-- The spell's own color on the player's bar (CB.SpellColor), matched by name, the latest pick.
local function spellColor(id)
    local list = casts("spellColors")
    if type(list) ~= "table" or #list == 0 then return nil end
    if secret(id) or type(id) ~= "number" then return nil end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
    if secret(name) or type(name) ~= "string" then return nil end
    local want = name:lower()
    for i = #list, 1, -1 do
        local e = list[i]
        if type(e) == "table" and type(e.name) == "string" and type(e.color) == "table" and e.name:lower() == want then
            return { e.color[1], e.color[2], e.color[3] }
        end
    end
    return nil
end

-- What the timing parts' layout depends on in player instance I: its settings' version, the
-- frame's geometry, scale and power placement, and in a Settings Preview the scale of each mover a part
-- may stand on (a live part watches its own, Layout.WatchScale). nil before the frame is laid out.
function PT.Signature(I)
    local pf = I.Frame()
    local g = pf and pf.px
    if not g then return nil end
    local pg, og = pf.pg or {}, pf.origin or {}
    local holder = pf.powerHolder
    local c, w = g.cast or {}, g.swing or {}
    return table.concat({ I.Version(), g.W, g.H, g.total, g.k, og.x or 0, og.y or 0, pg.W or 0, pg.P or 0, pg.k or 0,
        pf.frame:GetScale(), holder and holder:IsShown() and 1 or 0, g.row and 1 or 0, c.x or 0, c.y or 0, c.W or 0,
        c.H or 0, w.x or 0, w.y or 0, w.W or 0,
        I.opts.scales and I.opts.scales() or 0 }, ":")
end

-- == A cast bar instance ==

-- Instance I's cast bar. The production instance (o.standIn) takes Daylight UI's cast bar and
-- shows its unit's casts while it holds it. An instance with o.sample (the Settings Preview)
-- draws the sample cast. Any other instance with events shows its own unit's casts and hides
-- with its unit.
function PT.New(I, o)
    local Ca = {}
    I.cast = Ca
    local live = o.standIn == true
    local sample = o.sample == true

    -- The Daylight UI piece, mover and names the description gives; the player's by default.
    local D = I.description or {}
    local U = I.unit
    if not D.member and not U then U = "player" end
    -- A description with castPiece false has no Daylight UI cast bar to take: its unit's cast bar
    -- is part of the frame Daylight UI hands over (the focus's). The bar draws while the instance
    -- stands in and Daylight UI's bar would leave with that frame (D.castLeaves); otherwise
    -- Daylight UI's bar stays and this one keeps out of its way.
    local PIECE, MOVER = D.castPiece or "playerCastbar", D.castMover or PT.MOVER
    if D.castPiece == false then PIECE = nil end
    local function leaves() return not D.castLeaves or D.castLeaves() == true end
    local CAST_NAME, CAST_LABEL = D.castName or "PenUltimateUIPlayerCastBar", D.castLabel or "PenUltimate UI player cast bar"

    -- The crafting queue and the global cooldown are the local player's, so only the player's
    -- own unit reads them.
    local own = not D.member and U == "player"
    local holder, b, events, ticker, revealer, lightDriver, turner
    local state = { taken = false, listening = false, started = false, active = false, reveal = 0, target = 0, ticks = {} }
    Ca.state = state

    -- The cached identity of a cast whose castGUID is secret: no success matches it.
    local UNKNOWN = {}

    -- Forever can deliver STOP before INTERRUPTED. The identity belongs to
    -- this assignment and outlives the visible bar until the next cast.
    -- Only a START's plain GUID can also authorize the completed look.
    local cast
    local function public(v)
        if not secret(v) then return v end
    end

    local function identity(guid, spell, barID)
        return { castID = public(guid), spellID = public(spell), barID = public(barID) }
    end

    -- Prefer the public bar ID. A spell can rule out a match, but two
    -- successive casts of it need distinct IDs. nil means inconclusive.
    local function matches(guid, spell, barID)
        if not cast then return false end
        local bar, key, sid = public(barID), public(guid), public(spell)
        if bar and cast.barID then return bar == cast.barID end
        if key and cast.castID then return key == cast.castID end
        if sid and cast.spellID and sid ~= cast.spellID then return false end
    end

    -- == A cast's own end ==
    --
    -- The game's end event can stay out: the unit is out of range, or the spell has none. So the bar watches the cast's end itself.
    -- An end the client hides is watched by a Cooldown of the client's, which only tells that it is over.

    local overdue

    local function wait(n, secs)
        C_Timer.After(secs, function()
            if state.watch ~= n then return end
            local left = state.due and state.due - GetTime() or 0
            if left > 0 then return wait(n, left) end
            overdue()
        end)
    end

    local function unwatch()
        state.watch, state.due = (state.watch or 0) + 1, nil
        if Ca.finish then
            state.armed = false
            Ca.finish:Clear()
        end
    end

    -- Watches the cast shown for the end in ms the client gives with it, or for duration's where that is hidden or missing.
    local function watch(ends, duration)
        unwatch()
        if plainAll(ends) and ends > 0 then
            state.due = ends / 1000 + PT.OVERDUE
            return wait(state.watch, math.max(0, state.due - GetTime()))
        end

        -- The template fills its parent. Without a parent it hangs on the bare screen, and the client then refuses UIParent as an anchor.

        local f = Ca.finish
        if not f then
            f = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
            f:SetAlpha(0)
            f:EnableMouse(false)
            f:SetHideCountdownNumbers(true)
            f:SetScript("OnCooldownDone", function()
                if state.armed then wait(state.watch, PT.OVERDUE) end
            end)
            Ca.finish = f
        end
        state.armed = true
        f:SetCooldownFromDurationObject(duration)
    end

    -- Whether the cast the client names is over: its end is past and the bar did not see it start (seen), or it is the one that ran
    -- out here. The client goes on naming the last cast of a unit it no longer hears.
    local function past(ends, bar, seen)
        if plainAll(ends) and ends > 0 then return ends / 1000 <= GetTime() and (state.over ~= nil or not seen) end
        return state.over == true or (state.over ~= nil and state.over == bar)
    end

    -- The cast's time is up and nothing said how it ended. The client is asked once more, for a delay not told of.
    function overdue()
        if not state.active or state.holding or state.test or not state.duration then return end
        state.over = cast and cast.barID or true
        state.batch = nil
        Ca.Refresh()
        if state.over == true then state.over = nil end
    end

    local function st() return I.Store() end

    -- Whether the bar is on and PenUltimate UI's to draw.
    local function ours() return state.on and state.taken end

    -- state.taken for an instance that takes nothing. A Settings Preview answers as its live frame
    -- does, or would once on. A group button and the lab own their bars.
    local function borrowed()
        if not sample or D.member then return true end
        if not PIECE then return leaves() end
        return Daylight.Holds(PIECE) or (not Daylight.Holds(D.piece) and Daylight.Offers(PIECE))
    end

    -- Whether the instance's unit is there to draw.
    local function present() return not I.Present or I.Present() end

    -- The bar's range, value and timer, handed to the material's split helper too once it is
    -- made, so an Ivory fill's stops follow the same client values. state.drive keeps the last
    -- value or timer, so a material made later starts its helper where the bar is.
    local function range()
        if b.mat then return Render.MaterialValue(b.mat, 0, 1) end
        b.bar:SetMinMaxValues(0, 1)
    end

    -- interp glides there (Enum.StatusBarInterpolation).
    local function value(v, interp)
        state.drive = { v = v }
        if b.mat then return Render.MaterialValue(b.mat, 0, 1, v, interp) end
        b.bar:SetMinMaxValues(0, 1)
        b.bar:SetValue(v)
    end

    local function timer(d, interp, dir)
        state.drive = { d = d, dir = dir }
        if b.mat then return Render.MaterialTimer(b.mat, d, interp, dir) end
        b.bar:SetTimerDuration(d, interp, dir)
    end

    -- Starts a new material's split helper on the bar's range and its last value or timer.
    local function catchUp()
        local dr = state.drive
        Render.MaterialValue(b.mat, 0, 1)
        if not dr then return end
        if dr.d then
            Render.MaterialTimer(b.mat, dr.d, Enum.StatusBarInterpolation.Immediate, dr.dir, true)
        else
            b.mat.split:SetValue(dr.v)
        end
    end

    -- == Building ==

    -- The parts are published only once all are made, so a build that raised leaves none and the
    -- next one starts again.
    local function build()
        if holder then return end
        local pf = I.Frame()
        -- A group bar belongs to the plain art. It inherits its one range fade
        -- and disappears with it on a swap or when samples cover the header.
        local parent = pf and (D.member and pf.frame or pf.frame:GetParent()) or UIParent
        local h = CreateFrame("Frame", live and CAST_NAME or nil, parent)
        h:SetClipsChildren(true)
        h:EnableMouse(false)
        h:Hide()
        local bar = PT.NewBar(h, I.key .. ":cast")
        bar.classOf, bar.hidden = I.ClassToken, I.HiddenClass
        bar.frame:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
        bar.light = Render.Light(bar.marks, Media.Daylight("glow"))
        local ev = CreateFrame("Frame")
        ev:SetScript("OnEvent", function(_, e, ...) Ca.OnEvent(e, ...) end)
        local tick = CreateFrame("Frame", nil, bar.frame)
        -- The reveal's driver lives on UIParent: the client runs no OnUpdate under a hidden parent,
        -- and the holder stays hidden until the reveal opens it.
        local reveal = CreateFrame("Frame", nil, UIParent)
        local light, turn = CreateFrame("Frame", nil, bar.frame), CreateFrame("Frame", nil, bar.frame)
        holder, b, events, ticker, revealer, lightDriver, turner = h, bar, ev, tick, reveal, light, turn
        Ca.bar, Ca.holder, Ca.revealer, Ca.turner = b, holder, revealer, turner
    end

    -- == Geometry ==

    -- Where the bar sits: attached under the power bar (or the health), under the power bar on
    -- its own (from "power"), at the row's left (the frame's geometry, Player.RowGeometry), or
    -- free on its own mover. Returns the host frame, its px per unit, its grid origin, its width,
    -- and the rest (the foot with no cast up); in the row also its x, top and height.
    local function place()
        local pf = I.Frame()
        local s = st()
        local g = pf.px
        if not g then return nil end
        if s["cast.at"] == "free" then return { free = true } end
        local pg = pf.pg
        if s["cast.from"] == "power" and g.free and pg and pg.free and pf.powerHolder and pf.powerHolder:IsShown() then
            local W = g.row and math.max(1, round(s["cast.width"] * pg.k)) or pg.W
            return { host = pf.powerHolder, k = pg.k, og = pg.og, rest = pg.P, W = W, onPower = true }
        end
        local r = g.row and g.cast
        if r then
            return { host = pf.frame, k = g.k, og = pf.origin, rest = g.H, W = r.W, x = r.x, top = r.y, H = r.H, row = true }
        end
        return { host = pf.frame, k = g.k, og = pf.origin, rest = g.total, W = g.W }
    end

    local function mover(on)
        if not (live and o.mover) then return end
        if on and not state.moverMade then
            state.moverMade = true
            local home = st().castHome or Player.DEFAULTS.castHome
            holder:ClearAllPoints()
            holder:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
            Layout.Mover(holder, MOVER, CAST_LABEL, home)
        end
        if not state.moverMade then return end
        Layout.Active(MOVER, on == true)
        state.scaleWatch = Layout.WatchScale(state.scaleWatch, MOVER, on == true, Ca.Layout)
    end

    -- What stands under the bar hangs from its foot, which the reveal moves by amount a (0..1, eased). The texts under an
    -- Ivory strip count as the bar's rows.
    local function foot(a)
        local P = state.at
        if not P or P.free then return nil end
        local rects = { health = { t = 0, b = P.rest }, cast = { t = P.top, b = P.top + P.H + (P.band or 0) } }
        return Construct.Foot(rects, a)
    end

    -- Draws the reveal: the bar fades over all of it, and unfolds from its top with "Unfolding reveal" on. Tells the swing
    -- timer below. The clip reaches pad px past the strip (an Ivory strip's bloom and shadow), its foot's share by the reveal.
    local function reveal()
        local P = state.at
        if not P then return end
        local pad = P.pad or 0
        if P.free then
            holder:SetHeight(Geometry.Px(holder, P.H + (P.band or 0) + 2 * pad))
            b.frame:SetAlpha(1)
        else
            local a = Construct.Ease(state.reveal)
            local open = st()["cast.reveal"] == false and 1 or a
            holder:SetHeight(Geometry.Px(holder, round((P.H + (P.band or 0)) * open) + pad + round(pad * open)))
            holder:SetClipsChildren(open < 1)
            b.frame:SetAlpha(a)
            holder:SetShown(a > 0 and state.shown == true)
        end
        if I.swing then I.swing.Place() end
    end

    -- The swing timer's top under this bar (px from the host's top) and the host, or nil when it
    -- hangs elsewhere; full gives it under the fully revealed bar.
    function Ca.Foot(full)
        local P = state.at
        if not P or P.free or not state.shown then return nil end
        return foot(full and 1 or Construct.Ease(state.reveal)), P.host
    end

    -- How far under the frame's top the bar and its texts reach when shown, in px; nil when it
    -- hangs elsewhere, is off or is Daylight UI's again. The aura rows and combo points below the
    -- frame clear it. It is the same with no unit there, so they stay put as the unit comes and goes.
    function Ca.Reach()
        local P = state.at
        local pf = I.Frame()
        if not P or P.free or not pf or P.host ~= pf.frame or state.onFree or not ours() then return nil end
        return P.top + P.H + (P.band or 0)
    end

    -- A free bar's holder, shown while it has something to draw.
    local function freeShown()
        ns.Passage.Frame(holder, (state.shown and (state.active or state.test or sample)) and true or false)
    end

    -- Shows the bar again as its last layout left it, after its host's parent hid its siblings
    -- (the Settings window's world, Workspace.Layout). A bar already shown costs nothing.
    function Ca.Shown()
        local P = state.at
        if not (holder and P) or holder:IsShown() then return end
        if P.free then return freeShown() end
        reveal()
    end

    local spellIcon

    function Ca.Layout()
        build()
        local s = st()
        local P = place()
        state.at = P
        if not live then state.taken = borrowed() end
        state.on, state.onFree = s["cast.on"] ~= false, Player.CastOnFreePower(s)
        state.shown = ours() and present()
        if not P then return end
        local k, W, H, x, y
        if P.free then
            mover(state.shown and live)
            holder:SetScale(live and Layout.MoverScale(MOVER) or o.partScale and o.partScale(MOVER) or 1)
            holder:SetFrameStrata(I.Frame().frame:GetFrameStrata())
            if o.stand then
                o.stand(MOVER, holder, s.castHome or Player.DEFAULTS.castHome)
            elseif not live then
                local pf = I.Frame()
                holder:ClearAllPoints()
                holder:SetPoint("TOPLEFT", pf.frame, "BOTTOMLEFT", 0, -Geometry.Px(pf.frame, 4))
            end
            k = Layout.PxPerUnit() * Layout.Scale(holder)
            W, H = math.max(1, round(s["cast.width"] * k)), math.max(1, round(s["cast.height"] * k))
            P.pad, P.band = PT.IvoryExtent(s, H, k)
            P.side = P.pad
            holder:SetWidth(Geometry.Px(holder, W + 2 * P.pad))
            P.H = H
            b.origin = { x = 0, y = 0 }
        else
            mover(false)
            local host = P.host
            local parent = D.member and host or host:GetParent() or UIParent
            if holder:GetParent() ~= parent then holder:SetParent(parent) end
            holder:SetScale(D.member and 1 or host:GetScale())
            holder:SetFrameStrata(host:GetFrameStrata())
            local pf = I.Frame()
            Player.HoldLevel(holder, host:GetFrameLevel() + (pf and host == pf.frame and Player.BODY_RISE or 0))
            k = P.k
            W = P.W
            H = P.row and P.H or math.max(1, round(s["cast.height"] * k))
            local top = P.row and P.top or P.rest + round(s["cast.gap"] * k)
            P.top, P.H = top, H
            local pad, band, across, over = PT.IvoryExtent(s, H, k)
            P.pad, P.side, P.band = math.max(pad, over), math.max(pad, across), band
            x, y = P.x or 0, top
            holder:ClearAllPoints()
            holder:SetPoint("TOPLEFT", host, "TOPLEFT", Geometry.Px(host, x - P.og.x - P.side),
                -Geometry.Px(host, y - P.og.y - P.pad))
            holder:SetWidth(Geometry.Px(holder, W + 2 * P.side))
            b.origin = { x = 0, y = 0 }
        end
        state.k = k
        -- Only an attached bar folds, and only while it does it needs its clip (reveal): an interrupt's shards fly past it.

        if P.free then holder:SetClipsChildren(false) end
        if P.pad ~= state.pad or P.side ~= state.side then
            state.pad, state.side = P.pad, P.side
            Ca.Jolt(0, 0)
        end
        local icon = P.free and s["castIcon.show"] == true

        -- The bar is painted again only when its size, place or settings changed; a move (a gap,
        -- the health above) only places it.

        -- On a mirrored frame the attached bar mirrors too, and its fill's direction is
        -- selectable (cast.reverse) as a free bar's is.

        local mirror = D.mirror == true and not P.free
        local reverse = (P.free or mirror) and s["cast.reverse"] == true
        b.mirror = mirror
        local sig = table.concat({ I.Version(), W, H, k, P.free and 1 or 0, P.onPower and 1 or 0, reverse and 1 or 0,
            icon and 1 or 0, mirror and 1 or 0 }, ":")
        if sig ~= state.barSig then
            state.barSig = sig
            local o = { p = "cast", kind = "cast", W = W, H = H, k = k, Href = s["cast.height"] * REF,
                attached = not P.free, signature = P.free and not P.onPower, reverse = reverse,
                label = "castSpell", time = "castTime", icon = icon }
            if PT.Ivory(s) then
                local fresh = not b.mat
                PT.LayIvory(b, s, o)
                if (D.member or D.castClock) and s["castSpell.show"] then
                    -- Reserve the clock's column without measuring either secret text: a member
                    -- by its size; a description with castClock by its format's widest plain
                    -- specimen in its own font, and a gap.
                    local clock = s["castTime.show"] and 3.5 * s["castTime.size"] * k or 0
                    local pf = I.Frame()
                    if D.castClock and s["castTime.show"] and pf and pf.rail then
                        local spec = s["castTime.format"] == "total" and "88.8 / 88.8" or "88.8"
                        local w = Render.RailWidth(pf.rail, s["castTime.font"], s["castTime.size"] * k,
                            s["castTime.outline"], spec)
                        if w then clock = math.ceil(w - 1e-9) + round(T.inset * k / REF) end
                    end
                    b.label:SetWidth(Geometry.Px(b.frame, math.max(1, W - 2 * round(T.inset * k / REF) - clock)))
                    b.label:SetWordWrap(false)
                end
                if fresh then catchUp() end
            else
                if b.mat then Render.MaterialAway(b.mat) end
                PT.LayBar(b, s, o)
            end
            if not icon then b.icon:Hide() end

            -- The sample casts on, so an icon turned on takes its spell's texture here.

            if icon and sample and state.test and not D.member then Render.SetIcon(b.icon, spellIcon(state.spell)) end
            Ca.Motion()
            if state.active or state.test then Ca.Paint() end
            Ca.PlaceTicks(state.tickCount or 0)
            if state.test then Ca.Still() end
        end
        Ca.Reword()
        reveal()
        if P.free then freeShown() end
    end

    -- The player's class in a preview: the fixture's on the player's own frame, else the real one.
    local function player()
        if own then return I.ClassToken() end
        return ns.WorkspacePreview and ns.WorkspacePreview.OwnClass()
    end

    -- Daylight UI's bar animation on the bar (PT.Motion), "none" by default. It follows a live bar's size and
    -- Daylight UI's style by itself, and a preview's at each layout.
    function Ca.Motion()
        if D.member then return end
        local style = st()["cast.motion"] or "none"
        if state.motion == style and not sample then return end
        state.motion = style
        PT.Motion(b.bar, "cast", style, U, sample and player)
    end

    -- Holds the bar x, y px from its place in the holder.
    function Ca.Jolt(x, y)
        b.frame:ClearAllPoints()
        b.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", Geometry.Px(holder, (state.side or 0) + x), -Geometry.Px(holder, (state.pad or 0) + y))
    end

    -- == The reveal ==

    local function step(_, dt)
        state.reveal = Construct.Step(state.reveal, state.target, dt * 1000, PT.REVEAL_MS)
        reveal()
        if state.reveal == state.target then
            revealer:SetScript("OnUpdate", nil)
            if state.target == 0 then Ca.Rest() end
        end
    end

    -- Moves the reveal toward on (1) or off (0), from where it is; at once with Daylight UI's motion off. A free bar fades
    -- as any other frame does.
    local function revealTo(on)
        local P = state.at
        local target = on and 1 or 0
        state.target = target
        if not P then return end
        if P.free then
            state.reveal = target
            ns.Passage.Frame(holder, on == true and state.shown == true, Ca.Rest)
            if I.swing then I.swing.Place() end
            return
        end
        if not Daylight.MotionOn() then
            state.reveal = target
            reveal()
            if not on then Ca.Rest() end
            return
        end
        if state.reveal ~= target then
            b.frame:Show()
            revealer:SetScript("OnUpdate", step)
        end
    end

    -- Put away: the bar hidden, its accents and timers off.
    function Ca.Rest()
        if state.active or state.test then return end
        b.frame:Hide()
        PT.AccentShown(b, st(), "cast", false)
    end

    -- == Painting ==

    -- The Ivory look: the state picks the colors (a hold's outcome, a plain not-interruptible
    -- flag, a channel; a spell's color or the cast's custom fill over a cast or channel). A secret
    -- flag reaches the protected look only through Render.MaterialFlag's FromBoolean setters.
    -- Whether the bar wears the color of an interrupt on cooldown (Interrupt colors): on an enemy's cast, and on a sample of one.
    local function waits()
        if own or D.member or state.holding or not Daylight.Kick.On() then return false end
        if sample then return state.sampled == "normal" end
        local can = game("UnitCanAttack", "player", U)
        return not secret(can) and can == true and Daylight.Kick.Waiting()
    end

    local function paintIvory(s)
        local ni, spell = state.ni, state.spell
        local niSecret = secret(ni)
        local G = PT.STATE_GROUP
        local kind = "normal"
        state.waits = waits()
        if state.holding then
            local held = state.outcome == "completed" and "completed" or "interrupted"
            if s[G[held] .. ".on"] ~= false then kind = held end
        elseif not niSecret and ni == true and s["castProtected.on"] ~= false then
            kind = "protected"
        elseif state.channel == true and s["castChannel.on"] ~= false then
            kind = "channel"
        end
        local flat
        if kind == "normal" or kind == "channel" then
            if not D.member and not secret(spell) and spell then flat = spellColor(spell) end
            if not flat and s["castFill.source"] == "custom" and type(s["castFill.custom"]) == "table" then
                flat = s["castFill.custom"]
            end
            if state.waits then flat = Daylight.Kick.Color() or flat end
        end
        b.override = nil
        local look, turn = PT.IvoryState(s, kind, flat), state.turn
        if turn and turn.from then
            local to = look.stops
            look.stops = {}
            for i = 1, 3 do look.stops[i] = Style.Mix(turn.from[i], to[i], turn.at) end
        end
        state.drawn = look.stops
        look.ended = not sample and state.holding and state.outcome or nil
        look.sample = sample
        local running = (state.active or state.test == true) and not state.holding
        local scale = (state.k or REF) / REF
        local r = PT.IvoryValues(s, look, b.W, b.H, scale, b.bar.reversed == true, running, b.mirror)
        local spark = r.comic.burst
        if spark then spark.back, spark.landed = state.channel == true, state.test == true end
        if r.comic.shatter and not sample then r.comic.shatter.jolt = Ca.Jolt end
        local flagged = niSecret and not state.holding and s["castProtected.on"] ~= false
        local flagLook = flagged and PT.IvoryFlag(s, PT.IvoryState(s, "protected"), running) or nil
        if D.member and s.lean == "bottom" then
            r.lean, r.tail.lean = "bottom", "top"
            if r.accents.hatch then r.accents.hatch.flip = true end
            if flagLook and flagLook.hatch then flagLook.hatch.flip = true end
        end
        Render.MaterialPaint(b.mat, r)
        Render.MaterialFlag(b.mat, ni, flagLook)
        PT.AccentShown(b, s, "cast", false)
        local c = { token = classOf(b), hidden = b.hidden and b.hidden() }

        -- As a cast ends its time fades out, and on an interrupt the spell's name does, then the word fades in.

        if turn and turn.tint then turn = nil end
        local late = turn and 1 - turn.at or 1
        PT.TextColor(b.label, s, "castSpell", c, CA.text.ink, turn and state.outcome == "interrupted" and math.abs(1 - 2 * turn.at) or 1)
        if s["castTime.stateInk"] ~= false then
            Render.TextColor(b.time, look.ink, s["castTime.alpha"] * late)
        else
            PT.TextColor(b.time, s, "castTime", c, CA.text.ink, late)
        end
    end

    function Ca.Paint()
        local s = st()
        if PT.Ivory(s) and b.mat then return paintIvory(s) end

        -- The flag and the spell may be secret (Daylight UI's guard, CastBar.lua v2.8.3): the
        -- secret test comes before any comparison, and a secret flag reaches only FillFlag's
        -- FromBoolean setter.
        local ni, spell = state.ni, state.spell
        local niSecret = secret(ni)
        local override
        if state.holding and state.outcome ~= "completed" then
            override = s["cast.interruptedColor"]
        elseif not niSecret and ni == true then
            override = s["cast.lockedColor"]
        elseif not secret(spell) and spell then
            override = spellColor(spell)
        end
        b.override = override
        local c = PT.PaintBar(b, s, "cast", override)
        if niSecret then
            Render.FillFlag(b.bar, s["cast.lockedColor"], c.fillAlpha, ni)
        else
            Render.FillFlag(b.bar, s["cast.lockedColor"], 1, nil)
        end
        PT.AccentShown(b, s, "cast", (state.active or state.test) and not state.holding)
        b.list = PT.DrawList(b, s, "cast", c, s["cast.height"] * REF, state.k or 1)
        Render.Execute(b.view, b.list, b.origin)
    end

    -- == Time text ==

    local function writeTime()
        local d = state.duration
        local fs = b.time
        if not d or st()["castTime.show"] == false then return end
        local left = d:GetRemainingDuration()
        if st()["castTime.format"] == "total" and d.GetTotalDuration then
            fs:SetFormattedText("%.1f / %.1f", left, d:GetTotalDuration())
        else
            fs:SetFormattedText("%.1f", left)
        end
    end

    local function tick(self, dt)
        self.elapsed = (self.elapsed or 0) + dt
        if self.elapsed < PT.TEXT_TICK then return end
        self.elapsed = 0
        if state.duration then writeTime() end
        if state.instant then Ca.InstantTick() end
    end

    local function ticking(on)
        ticker:SetScript("OnUpdate", on and tick or nil)
    end

    -- == Channel ticks (CB.PlaceTicks), drawn as Daylight UI draws them (ledger 1.9bq) ==

    -- In Ivory Pulse each tick is its own color, opacity and width, centered on its place and
    -- inset from the strip's top and bottom (Style.CAST.ticks); width or opacity 0 draws none.
    function Ca.PlaceTicks(n)
        state.tickCount = n
        local lines = state.ticks
        local W = b.W or 0
        local s = st()
        local Q = Style.TIMING_CUES
        local ink, alpha, w, inset, half = Style.CueInk("VALUE"), Q.tickAlpha, Q.tickW, 0, 0
        if PT.Ivory(s) then
            local scale = (state.k or REF) / REF
            ink, alpha, w = s["castTicks.color"], s["castTicks.alpha"], s["castTicks.size"] * scale
            inset, half = CA.ticks.inset * scale, w / 2
            if w <= 0 or alpha <= 0 then n = 0 end
            if n > 1 and not b.tickMask then
                b.tickMask, b.tickTail = Render.MaterialClip(b.mat, b.marks, lines, true)
            end
        end
        for i = 1, math.max(n - 1, #lines) do
            local t = lines[i]
            if i < n and W > 0 then
                if not t then
                    t = Render.Solid(b.marks, "OVERLAY")
                    lines[i] = t
                    -- The material reattaches the whole pool on a look change.
                    if b.tickMask and b.mat.angled ~= false then
                        t:AddMaskTexture(b.tickMask)
                        t:AddMaskTexture(b.tickTail)
                    end
                end
                Render.Paint(t, ink, alpha)
                t:ClearAllPoints()
                local x = round(W * i / n) - half
                t:SetPoint("TOPLEFT", b.bar, "TOPLEFT", Geometry.Px(b.frame, x), -Geometry.Px(b.frame, inset))
                t:SetPoint("BOTTOMLEFT", b.bar, "BOTTOMLEFT", Geometry.Px(b.frame, x), Geometry.Px(b.frame, inset))
                t:SetWidth(Geometry.Px(b.frame, w))
                t:Show()
            elseif t then
                t:Hide()
            end
        end
    end

    local function ticksOf(spell, channel)
        if not channel or (not D.member and casts("channelTicks") ~= true) then return 0 end
        if secret(spell) or type(spell) ~= "number" then return 0 end
        return PT.CHANNEL_TICKS[spell] or 0
    end

    -- == The label and icon of a spell id ==

    -- A spell's name or texture may be secret: each is tested for a secret before any truth test,
    -- and a secret one goes to the text or texture whole.

    local function iconShown()
        return st()["castIcon.show"] == true and state.at ~= nil and state.at.free == true
    end

    -- The spell's name, fallback when the client has none.
    local function nameOf(id, fallback)
        local get = C_Spell and C_Spell.GetSpellName
        local name
        if type(get) == "function" then name = get(id) end
        if not secret(name) and type(name) == "nil" then return fallback end
        return name
    end

    -- The spell's name for the label: "" with the label off.
    local function spellName(id, fallback)
        if st()["castSpell.show"] == false then return "" end
        return nameOf(id, fallback)
    end

    -- The spell's texture for the icon, nil when the icon is off.
    function spellIcon(id)
        local get = C_Spell and C_Spell.GetSpellTexture
        if not iconShown() or type(get) ~= "function" then return nil end
        return get(id)
    end

    -- == The instant light (CB.Light, Motion.Sweep), as Daylight UI draws it ==

    local function lightStep(self, dt)
        local L = state.light
        L.t = L.t + dt
        local p = math.min(1, L.t / L.dur)
        local t = b.light
        local w = b.W or 0
        local full = Style.TIMING_CUES.lightW
        local x = p * Geometry.Px(b.frame, w)
        local from = x - full / 2
        local l, r = math.max(0, from), math.min(Geometry.Px(b.frame, w), from + full)
        if r - l < 1 then
            t:SetAlpha(0)
        else
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", b.bar, "TOPLEFT", l, 0)
            t:SetPoint("BOTTOMLEFT", b.bar, "BOTTOMLEFT", l, 0)
            t:SetWidth(r - l)
            t:SetTexCoord((l - from) / full, (r - from) / full, 0, 1)
            local a = p < 0.15 and p / 0.15 or (p > 0.75 and (1 - p) / 0.25 or 1)
            t:SetAlpha(Style.TIMING_CUES.lightAlpha * a)
        end
        if p >= 1 then
            t:Hide()
            self:SetScript("OnUpdate", nil)
            state.light = nil
        end
    end

    function Ca.Light()
        if not (b.light and Media.Daylight("glow")) or not Daylight.MotionOn() then return end
        Render.Paint(b.light, Style.CueInk("TEXT"), 1)
        b.light:SetAlpha(0)
        b.light:Show()
        state.light = { t = 0, dur = Daylight.Speed("NORMAL") }
        lightDriver:SetScript("OnUpdate", lightStep)
    end

    function Ca.LightOff()
        if not b then return end
        lightDriver:SetScript("OnUpdate", nil)
        state.light = nil
        if b.light then b.light:Hide() end
    end

    -- == Showing and stopping ==

    local function showBar()
        state.active = true
        b.frame:Show()
        revealTo(true)
    end

    -- The shown cast's label, from what Ca.Refresh or an instant read: its spell name with the
    -- label on, else only a batch's count. A hold keeps its word. The name may be
    -- secret; it goes to the text whole.
    function Ca.Label()
        local l = state.label
        if not (b and l and (state.active or state.test)) or state.holding then return end
        if st()["castSpell.show"] ~= false then b.label:SetText(l.name) else b.label:SetText(l.count or "") end
    end

    function Ca.Stop()
        if cast and not cast.stopped then cast = nil end
        unwatch()
        state.active, state.duration, state.holding, state.label = false, nil, nil, nil
        ticking(false)
        Ca.LightOff()
        Ca.PlaceTicks(0)
        PT.AccentShown(b, st(), "cast", false)
        revealTo(false)
    end

    -- == Batches (CB.Batch, CB.BatchWait, CB.BatchMade) ==

    local function batch(spell, from, to)
        if not plainAll(spell, from, to) or to <= from then
            state.batch = nil
            return nil
        end
        local bt = state.batch
        if bt and bt.spell ~= spell then bt, state.batch = nil, nil end
        if bt and bt.castFrom == from then return bt.d end
        local left = recastsLeft()
        if not bt then
            if left < 1 then return nil end
            local CD = rawget(_G, "C_DurationUtil")
            if type(CD) ~= "table" or type(CD.CreateDuration) ~= "function" then return nil end
            bt = { spell = spell, done = 0, start = from / 1000, d = CD.CreateDuration() }
            state.batch = bt
        end
        bt.castFrom, bt.waiting = from, nil
        bt.total = bt.done + left + 1
        local per = (to - from) / 1000
        local pace = bt.done > 0 and (from / 1000 - bt.start) / bt.done or per
        bt.d:SetTimeSpan(bt.start, from / 1000 + per + left * pace)
        return bt.d
    end

    local function batchWait()
        local bt = state.batch
        if not bt then return false end
        if bt.done >= bt.total then
            state.batch = nil
            return false
        end
        bt.waiting = (bt.waiting or 0) + 1
        local mine = bt.waiting
        unwatch()
        C_Timer.After(PT.BATCH_GAP, function()
            if state.batch == bt and bt.waiting == mine then
                state.batch = nil
                Ca.Refresh()
            end
        end)
        return true
    end

    local function batchMade(spell)
        local bt = state.batch
        if not bt or not plainAll(spell) or spell ~= bt.spell then return end
        bt.done = bt.done + 1
        if bt.done >= bt.total and bt.waiting then
            state.batch = nil
            Ca.Refresh()
        end
    end

    -- == Instants (CB.Instant, CB.ShowInstant, CB.InstantTick) ==

    local function instantWay()
        local dir = Enum.StatusBarTimerDirection
        return st()["cast.instantFill"] == "fill" and dir.ElapsedTime or dir.RemainingTime
    end

    local function showInstant(refill, light)
        local i = state.instant
        local get = C_Spell and C_Spell.GetSpellCooldownDuration
        local d = i and type(get) == "function" and get(PT.GCD_SPELL) or nil
        if type(d) == "nil" then
            state.instant = nil
            return false
        end
        local how, fill = Enum.StatusBarInterpolation, st()["cast.instantFill"] == "fill"
        cast = nil
        unwatch()
        Ca.TurnEnd()
        range()
        timer(d, (refill and not fill) and how.ExponentialEaseOut or how.Immediate, instantWay())
        state.duration, state.ni, state.channel, state.spell, state.holding = nil, false, false, i.spell, nil
        i.ended = nil
        Ca.PlaceTicks(0)
        state.label = { name = nameOf(i.spell, "") }
        b.label:SetText(spellName(i.spell, ""))
        b.time:SetText("")
        Render.SetIcon(b.icon, spellIcon(i.spell))
        state.active = true
        Ca.Paint()
        showBar()
        ticking(true)
        if light then Ca.Light() end
        return true
    end

    local function instant(guid, spell)
        if not own or not live or not state.taken or st()["cast.instant"] ~= true then return end

        -- An interruption holds the bar against instants. The completed hold gives way to one,
        -- as it gives way to a new cast.

        if state.test or state.batch or (state.holding and state.outcome ~= "completed") then return end
        if secret(guid) or secret(spell) or type(spell) ~= "number" then return end
        if type(guid) ~= "nil" and guid == state.castGuid then return end
        local rep = C_Spell and C_Spell.IsAutoRepeatSpell
        if type(rep) == "function" then
            local auto = rep(spell)
            if secret(auto) or auto == true then return end
        end
        if type((game("UnitCastingInfo", U))) ~= "nil" or type((game("UnitChannelInfo", U))) ~= "nil" then return end
        if not gcdRunning() then return end
        local was = state.instant
        if was and GetTime() - was.at < PT.INSTANT_MIN then return end
        state.instant = { spell = spell, at = GetTime() }
        showInstant(type(was) ~= "nil" and holder:IsShown(), true)
    end

    function Ca.InstantTick()
        local i = state.instant
        if gcdRunning() then
            i.ended = nil
            return
        end
        i.ended = i.ended or GetTime()
        if GetTime() - i.ended < PT.INSTANT_GAP then return end
        state.instant = nil
        Ca.Refresh()
    end

    -- == Interrupts (CB.Interrupted) ==

    -- Who interrupted the cast, { name, token }, for guid by (a sample's own name in a preview); nil
    -- with none known, on the player's own bar, or while Daylight UI's casts.kickedBy is off.
    local function kickerOf(by)
        if (own and not D.kicked) or casts("kickedBy") == false then return nil end
        if sample then return PT.SAMPLE_KICKER end
        if type(by) == "nil" then return nil end
        local name, token = Daylight.KickerName(by, U)
        if type(name) == "nil" then return nil end
        return { name = name, token = token }
    end

    -- An interrupted bar's text: "Kicked by" and the name in its class color, else "Interrupted".
    -- The name and the class may be secret; a secret class leaves the name in the text's color.
    local function interruptWord()
        local k = state.kicker
        if not k then return b.label:SetText(rawget(_G, "INTERRUPTED") or "Interrupted") end
        local part, token = "%s", k.token
        if not secret(token) and type(token) == "string" then part = Style.TextCode(Style.ClassTextColor(token), part) end
        b.label:SetFormattedText("%s " .. part, Daylight.Text("Kicked by"), k.name)
    end

    -- The sample's interrupter again, after a setting it reads.
    function Ca.Reword()
        if not sample or not state.holding or state.outcome ~= "interrupted" then return end
        state.kicker = kickerOf()
        interruptWord()
    end

    -- == The turn: a cast's end moves from the running look to its own ==

    local turnStep

    function Ca.TurnEnd()
        local turn = state.turn
        if not turn then return end
        state.turn = nil
        if turn.word then turn.word() end
        turner:SetScript("OnUpdate", nil)
        if not turn.tint then b.time:SetText("") end
    end

    -- The interrupt went on or came off cooldown in a cast: the color eases over.
    function Ca.Kick()
        if not state.active or state.holding or not (b.mat and PT.Ivory(st())) or waits() == (state.waits == true) then return end
        if Daylight.MotionOn() and b.frame:IsVisible() and state.drawn then
            state.turn = { from = state.drawn, at = 0, wait = 0, tint = true }
            turner:SetScript("OnUpdate", turnStep)
        end
        Ca.Paint()
    end

    function turnStep(_, dt)
        local turn = state.turn
        if turn.wait > 0 then
            turn.wait = turn.wait - dt
            return
        end
        turn.at = math.min(1, turn.at + dt / CA.turn)
        if turn.word and turn.at >= 0.5 then
            turn.word()
            turn.word = nil
        end
        if turn.at >= 1 then Ca.TurnEnd() end
        Ca.Paint()
    end

    -- How far the bar's cast has got, maybe secret: a channel's is what is left of it. nil when its duration does not say.
    local function reached()
        local d = state.duration
        local percent = d and (state.channel and d.GetRemainingPercent or d.GetElapsedPercent)
        return percent and percent(d)
    end

    -- Shows a cast that ended as outcome ("interrupted" or "completed"): no time and no ticks, and
    -- the word on an interrupt. An Ivory bar stays where an interrupt stopped it, any other end fills
    -- it. A bar in sight glides there. The caller paints it, and times the hold if there is one.
    local function ended(outcome)
        Ca.TurnEnd()
        unwatch()
        local stop
        if outcome == "interrupted" and PT.Ivory(st()) then stop = reached() end
        local stays = type(stop) ~= "nil"
        state.duration = nil
        state.holding, state.outcome = true, outcome
        ticking(false)
        if not sample and b.mat and PT.Ivory(st()) and b.frame:IsVisible() and Daylight.MotionOn() then
            local cut = outcome == "interrupted"
            state.turn = { from = state.drawn, at = 0, word = cut and interruptWord or nil,
                wait = cut and PT.Shatters(st()) and CA.shatter.freeze / st()["castShatter.speed"] or 0 }
            turner:SetScript("OnUpdate", turnStep)
            if stays then value(stop) else value(1, Enum.StatusBarInterpolation.ExponentialEaseOut) end
        else
            if stays then value(stop) else value(1) end
            b.time:SetText("")
        end
        if outcome == "interrupted" and not state.turn then interruptWord() end
        Ca.PlaceTicks(0)
    end

    local function interrupted(kicker)
        state.kicker = kicker
        ended("interrupted")
        state.holdN = (state.holdN or 0) + 1
        local n = state.holdN
        state.active = true
        Ca.Paint()
        showBar()
        local hold = kicker and PT.KICKED_HOLD or PT.HOLD
        if PT.Shatters(st()) then hold = math.max(hold, CA.shatter.hold / st()["castShatter.speed"]) end
        C_Timer.After(hold, function()
            if state.holding and state.holdN == n then
                state.holding = nil
                Ca.Refresh()
            end
        end)
    end

    -- == Completion (Ivory Pulse; Study 030-C C) ==

    -- Whether a UNIT_SPELLCAST_SUCCEEDED with castGUID guid ends the cast this bar shows: the
    -- bar showing, the cast's own GUID (never a secret one), a cast and not a channel, an instant
    -- or a craft batch, under Ivory with the completed look on and a hold above 0.
    function Ca.Completes(guid)
        if not state.listening or not state.active or state.holding or state.test then return false end
        if not holder:IsShown() then return false end
        if state.instant or state.batch or state.channel ~= false or not state.duration then return false end
        local s = st()
        if not PT.Ivory(s) or s["castCompleted.on"] == false or (s["castCompleted.hold"] or 0) <= 0 then return false end
        if secret(guid) or type(guid) == "nil" or secret(state.castGuid) then return false end
        return guid == state.castGuid
    end

    -- The completed look: the fill full in the completed colors for the hold, as an interrupt
    -- holds; only a new cast takes it over. The spell's name stays; no word is added.
    local function completed()
        ended("completed")
        state.holdN = (state.holdN or 0) + 1
        local n = state.holdN
        Ca.Paint()
        showBar()
        C_Timer.After(st()["castCompleted.hold"], function()
            if state.holding and state.holdN == n then
                state.holding = nil
                Ca.Refresh()
            end
        end)
    end

    -- == Reading the game (CB.Refresh) ==

    function Ca.Refresh()
        if not b then return end
        if state.test then return end
        Ca.TurnEnd()
        state.holding = nil
        if sample then return end
        if not state.listening or st()["cast.on"] == false or (own and Daylight.CastElsewhere()) then
            state.instant = nil
            return Ca.Stop()
        end
        if st()["cast.instant"] ~= true then state.instant = nil end
        local channel = false
        local real, name, texture, from, to, craft, castID, ni, spell, barID = game("UnitCastingInfo", U)
        local bd
        if own and not secret(craft) and craft == true then
            ni = false
            bd = batch(spell, from, to)
        elseif type(real) ~= "nil" then
            state.batch = nil
        end
        if type(real) == "nil" then
            local _
            real, name, texture, _, to, _, ni, spell, _, _, barID = game("UnitChannelInfo", U)
            channel = true

            -- Most channels show only the word "Channeling" for a name. A secret one cannot be compared: the spell's own name too.

            if secret(name) or name == rawget(_G, "CHANNELING") then name = real end
            if type(real) ~= "nil" then state.batch = nil end
        end
        if type(real) == "nil" then
            if state.instant and gcdRunning() and showInstant(false, false) then return end
            state.instant = nil
            if not batchWait() then Ca.Stop() end
            return
        end
        state.instant = nil
        Ca.LightOff()
        if type(name) == "nil" then name = real end
        local duration, count = bd, nil
        if bd then
            local bt = state.batch
            count = string.format("%d/%d", math.min(bt.done + 1, bt.total), bt.total)
            if not secret(name) then name = string.format("%s %s", name, count) end
        elseif channel then
            duration = game("UnitChannelDuration", U)
        else
            duration = game("UnitCastingDuration", U)
        end
        if type(duration) == "nil" then return Ca.Stop() end
        -- A newly assigned unit can already be casting. The query supplies
        -- the bar ID in slot 10 for casts and slot 11 for channels.
        local bar = public(barID)
        local seen = cast and not cast.stopped and not (bar and cast.barID and bar ~= cast.barID)
        if past(to, bar, seen and not (cast.succeeded and not channel)) then
            state.batch = nil
            return Ca.Stop()
        end
        if not seen then
            state.castGuid = nil
            cast = identity(castID, spell, bar)
        else
            cast.barID = bar or cast.barID
            cast.spellID = cast.spellID or public(spell)
        end
        local dir = Enum.StatusBarTimerDirection
        timer(duration, Enum.StatusBarInterpolation.Immediate, channel and dir.RemainingTime or dir.ElapsedTime)
        state.duration, state.ni, state.channel, state.spell = duration, ni, channel, spell
        Ca.PlaceTicks(ticksOf(spell, channel))
        state.label = { name = name, count = count }
        if not iconShown() then texture = nil end
        Render.SetIcon(b.icon, texture)
        state.active = true
        Ca.Label()
        Ca.Paint()
        showBar()
        writeTime()
        ticking(not D.member or st()["castTime.show"])
        watch(to, duration)
    end

    -- An event (CB.OnEvent): an interrupt holds the bar a moment while Daylight UI's casts.flash
    -- is on or the interrupter has a name to show, and while it holds only a new cast takes it over. The success of the cast on the bar
    -- holds it in the completed look (Ivory Pulse).
    function Ca.OnEvent(e, ...)
        if state.test then return end
        local guid, spell, barID = select(2, ...)

        -- While a scene shows the cast, the bar only keeps count of the batch.

        if own and Daylight.CastElsewhere() then
            if e == "UNIT_SPELLCAST_SUCCEEDED" then
                batchMade(spell)
            elseif e == "UPDATE_TRADESKILL_CAST_STOPPED" then
                state.batch = nil
            elseif e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
                state.castGuid = secret(guid) and UNKNOWN or guid
            end
            return Ca.Refresh()
        end
        if e == "UNIT_SPELLCAST_SUCCEEDED" then
            batchMade(spell)
            if not state.channel and matches(guid, spell, barID) then
                cast.succeeded = true
                if Ca.Completes(guid) then return completed() end
            end
            return instant(guid, spell)
        end
        if e == "UPDATE_TRADESKILL_CAST_STOPPED" then
            if not state.batch then return end
            state.batch = nil
            return Ca.Refresh()
        end
        if e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
            cast = identity(guid, spell, barID)
            state.castGuid = secret(guid) and UNKNOWN or guid
            state.outcome, state.over = nil, nil
            return Ca.Refresh()
        end
        if e == "UNIT_SPELLCAST_DELAYED" or e == "UNIT_SPELLCAST_CHANNEL_UPDATE" then state.over = nil end
        if state.holding then return end

        -- INTERRUPTED and CHANNEL_STOP insert interruptedBy before castBarID.
        -- Its presence is enough here. It may be secret, so only kickerOf takes it.
        local channelStop = e == "UNIT_SPELLCAST_CHANNEL_STOP"
        local stop = e == "UNIT_SPELLCAST_STOP"
        local failed = e == "UNIT_SPELLCAST_FAILED"
        local interrupt = e == "UNIT_SPELLCAST_INTERRUPTED"
        if not (stop or channelStop or interrupt or failed) then return Ca.Refresh() end
        local interruptedBy
        if interrupt or channelStop then
            interruptedBy = barID
            barID = select(5, ...)
            interrupt = interrupt or type(interruptedBy) ~= "nil"
        end
        local mine = matches(guid, spell, barID)
        if cast and (mine == false or (channelStop and not state.channel) or (stop and state.channel)) then return end
        if failed or interrupt then
            local bt = state.batch
            if bt and not secret(spell) and spell == bt.spell then state.batch = nil end
        end
        if interrupt then
            if not cast then return end
            if cast.succeeded then return Ca.Refresh() end
            -- With no comparable IDs only a running cast that just
            -- disappeared can be interrupted. Never revive an unknown stop.
            if not mine and (not state.duration or type((game("UnitCastingInfo", U))) ~= "nil"
                or type((game("UnitChannelInfo", U))) ~= "nil") then return end
            cast = nil
            local kicker = kickerOf(interruptedBy)
            if D.member or kicker or casts("flash") ~= false then return interrupted(kicker) end
        elseif cast and (stop or channelStop) then
            if not cast.succeeded then
                cast.stopped = true
                cast.barID = cast.barID or public(barID)
                cast.castID = cast.castID or public(guid)
            end
            -- A matching STOP is authoritative even while the query still
            -- returns this cast. A craft batch spans more than one stop.
            if mine and not state.batch then return Ca.Stop() end
        end
        Ca.Refresh()
    end

    -- == The sample (test mode, unlock, the Settings Preview) ==

    -- The state a fixture's sample is in, and whether the live bar would still show it: a
    -- completed cast held for no time is gone at once.
    local function sampleKind()
        local kind = o.fixture and o.fixture.castState or "normal"
        return kind, kind ~= "completed" or (st()["castCompleted.hold"] or 0) > 0
    end

    function Ca.Sample(on)
        if not b then return end
        if not on then
            if not state.test then return end
            state.test = nil
            Ca.PlaceTicks(0)
            Ca.Stop()
            return Ca.Refresh()
        end
        state.test = true
        cast = nil
        Ca.TurnEnd()
        ticking(false)
        state.duration, state.instant, state.holding, state.ni, state.spell, state.label = nil, nil, nil, nil, nil, nil

        -- A fixture's cast can be in any of the bar's states (PT.STATES), under a name of its own.

        local kind, shows = sampleKind()
        state.ni = kind == "protected" or nil
        state.channel = kind == "channel" or nil
        state.outcome, state.sampled, state.gone = nil, kind, not shows
        state.token = classOf(b)
        local id = PT.SAMPLES[state.token] or PT.SAMPLES.MAGE
        value(state.channel and 1 - PT.SAMPLE_VALUE or PT.SAMPLE_VALUE)
        local named = o.fixture and o.fixture.cast
        state.duration, state.label = STILL, { name = named or nameOf(id, "Frostbolt") }
        if not named then state.spell = id end
        Ca.Still()
        if not D.member then Render.SetIcon(b.icon, spellIcon(id)) end
        Ca.PlaceTicks(state.channel and PT.SAMPLE_TICKS or 0)
        state.kicker = kickerOf()
        if kind == "interrupted" or kind == "completed" then ended(kind) end
        Ca.Paint()
        b.frame:Show()
        local share = shows and 1 or 0
        state.reveal, state.target = share, share
        if state.at and state.at.free then ns.Passage.Frame(holder, state.shown == true) else reveal() end
    end

    -- Whether the preview's class or Daylight UI's style changed since the bar was last painted
    -- (WorkspacePreview.ClassStamp). A live bar hears both itself.
    local function restyled()
        local stamp = sample and ns.WorkspacePreview and ns.WorkspacePreview.ClassStamp()
        if state.stamp == stamp then return false end
        state.stamp, state.sig, state.barSig = stamp, nil, nil
        return true
    end

    -- The sample's spell is its class's: another picked class casts its own.
    function Ca.Reclass()
        restyled()
        if sample and state.test and classOf(b) ~= state.token then Ca.Sample(true) end
    end

    -- The sample takes the color Daylight UI's list gives its spell now. A live cast hears the list change.
    local function recolor()
        if not (sample and state.test) then return end
        if waits() ~= (state.waits == true) then Ca.Paint() end
        local c = spellColor(state.spell)
        local tint = c and table.concat(c, " ")
        if state.tint == tint then return end
        state.tint = tint
        Ca.Paint()
    end

    -- The sample's texts again, after a setting they read.
    function Ca.Still()
        Ca.Label()
        writeTime()
    end

    local function previewing()
        return live and Daylight.Previewing(MOVER)
    end

    -- == Lifecycle ==

    -- Each handle is kept as soon as it is made, so one that fails leaves the others to release.
    local function listen()
        if state.handles or not (ns.me and ns.me.On) then return end
        local hs = {}
        state.handles = hs
        hs[#hs + 1] = ns.me.On("SettingChanged", function(scope, path)
            if scope ~= "UnitFrames" or type(path) ~= "string" then return end
            for _, p in ipairs(D.castWatch or {}) do
                if path:sub(1, #p) == p then
                    Ca.Label()
                    return Ca.Recheck()
                end
            end
            if not path:find("^casts%.") then return end
            if state.active or state.test then
                Ca.Paint()
                Ca.PlaceTicks(ticksOf(state.spell, state.channel))
            end
        end)
        hs[#hs + 1] = ns.me.On("TestModeChanged", function() Ca.Sample(previewing()) end)
        hs[#hs + 1] = ns.me.On("UnlockChanged", function() Ca.Sample(previewing()) end)
        hs[#hs + 1] = ns.me.On("StyleChanged", function()
            state.barSig = nil
            if D.castLeaves then Ca.Recheck() end
            if holder then Ca.Layout() end
        end)
    end

    local function unlisten()
        local hs = state.handles
        state.handles = nil
        for _, h in ipairs(hs or {}) do Daylight.Release(h) end
    end

    -- Registering the key again replaces it, so a failed one is registered on the next start.
    local function registerFade()
        local me = ns.me
        if not (o.fade and me) then return end
        if not state.fadeOn then
            local list = {}
            -- A unit with a range fade dims its cast bar with the frame (Daylight UI's fadeKids).
            local paint = D.range and function(frame, a) I.RangeKid(frame, a) end or nil
            -- Daylight UI keeps the player's cast bar out of its scenes, and another unit's goes with the unit's frame.
            state.fadeOn = Daylight.RegisterFade({ key = "cast." .. I.key, scope = "PenUltimateUI", path = "instances." .. I.key .. ".castFade",
                frames = function()
                    list[1] = (holder and state.taken and holder:IsShown()) and holder or nil
                    return list
                end, paint = paint, whole = true, float = false }, own and "PlayerCastbar" or "UnitFrames." .. I.key)
        end
        if not state.testPart and type(me.RegisterTestPart) == "function" then
            me.RegisterTestPart(MOVER, D.castTest or "Player cast bar")
            state.testPart = true
        end
    end

    -- Starts the bar: production takes Daylight UI's cast bar and listens while it holds it; a
    -- sample instance draws the sample; any other listens to its unit's casts.
    function Ca.Start()
        build()
        if state.started then return Ca.Layout() end
        state.started = true
        if live and PIECE then
            state.taken = Daylight.Take(PIECE, function()
                state.taken = false
                Ca.Halt()
                I.AuraRoom()
            end) == true
        elseif live then
            state.taken = leaves()
        end
        state.listening = (live and state.taken) or (not live and not sample and o.events ~= false)
        if state.listening then
            for _, e in ipairs(PT.EVENTS) do events:RegisterUnitEvent(e, U) end
            if live then
                events:RegisterEvent("UPDATE_TRADESKILL_CAST_STOPPED")
                listen()
                if not (own or state.hearsKick) then
                    state.hearsKick = true
                    Daylight.Kick.Follow(Ca.Kick)
                end
                registerFade()
                if own then
                    if not state.hearsScenes then Daylight.OnCastElsewhere(Ca.Refresh) end
                    state.hearsScenes = true
                    Daylight.Personal.Follow("castbar", function() return { state.on and state.at and state.at.free and holder or nil } end)
                end
            end
        elseif live and D.castLeaves then
            -- Not drawn now: it still hears the settings that would hand it the bar.
            listen()
        end
        Ca.Layout()
        if sample or previewing() then Ca.Sample(true) else Ca.Refresh() end
    end

    -- The unit is another one: the old unit's cast, hold, outcome and batch end. The bar shows
    -- the new unit's cast; with none it closes at once, so no closing reveal shows the old
    -- unit's label on the new one. With no unit there it hides with the instance.
    function Ca.Swap()
        if not b or sample then return end
        cast = nil
        state.holding, state.outcome, state.instant, state.batch, state.castGuid = nil, nil, nil, nil, nil
        Ca.Layout()
        if state.shown then
            Ca.Refresh()
            if state.active then return end
        else
            Ca.Stop()
        end
        revealer:SetScript("OnUpdate", nil)
        state.reveal, state.target = 0, 0
        b.label:SetText("")
        b.time:SetText("")
        reveal()
        Ca.Rest()
        if not state.shown then holder:Hide() end
    end

    -- Stops drawing and listening to casts: the cast in hand ends and the bar hides.
    local function quiet()
        cast, state.castGuid = nil, nil
        state.listening = false
        events:UnregisterAllEvents()
        state.test = nil
        state.active, state.duration, state.instant, state.holding, state.batch = false, nil, nil, nil, nil
        state.label = nil
        unwatch()
        ticking(false)
        Ca.LightOff()
        revealer:SetScript("OnUpdate", nil)
        state.reveal, state.target = 0, 0
        b.frame:Hide()
        holder:Hide()
        mover(false)
        if I.swing then I.swing.Place() end
    end

    -- Stops drawing and listening, without giving Daylight UI's piece back (a yield).
    function Ca.Halt()
        if not b then return end
        quiet()
        unlisten()
        if live and own then Daylight.Personal.Leave("castbar") end
    end

    -- A bar with no piece of its own (D.castLeaves) asks again whether Daylight UI's bar leaves
    -- with the frame: taken, it hears its unit's casts and shows the one in progress; given up,
    -- it drops the cast and hides, still hearing the settings.
    --
    -- In a fight Daylight UI saves the setting at once but lays its bars out after the fight, so
    -- the bar keeps the side it has until then and asks again once Daylight UI's layout has run.
    function Ca.Recheck()
        if not (live and not PIECE and state.started and b) then return end
        if InCombatLockdown() then return Daylight.AfterCombat(Ca.Recheck, "castRecheck:" .. tostring(I.key)) end
        local now = leaves()
        if now == state.taken then return end
        state.taken = now
        if now then
            state.listening = true
            for _, e in ipairs(PT.EVENTS) do events:RegisterUnitEvent(e, U) end
            events:RegisterEvent("UPDATE_TRADESKILL_CAST_STOPPED")
            registerFade()
            Ca.Layout()
            Ca.Refresh()
        else
            quiet()
            Ca.Layout()
        end
    end

    -- Gives Daylight UI's cast bar back and lets every timer and listener go.
    function Ca.Stop_()
        Daylight.Run(Ca.Halt)
        if live and PIECE then Daylight.Give(PIECE) end
        state.taken, state.started = false, false
    end

    function Ca.Redraw(key)
        if not holder then return end
        if key == "cast.on" or PT.LAYOUT[key] or Player.KIND[key] == "size" or Player.KIND[key] == "position" then
            Ca.Layout()
            if key == "cast.on" then Ca.Refresh() end
            return
        end
        if key == "cast.motion" then return Ca.Motion() end
        Ca.Layout()
        if key == "castSpell.show" then Ca.Label() end
    end

    function Ca.ResetPosition()
        if live and (state.moverMade or not I.Frame()) then Daylight.Mover.ResetPosition(Layout.MoverKey(MOVER)) end
    end

    function Ca.Taken() return state.taken end

    -- Group buttons live longer than their units. Even an unchanged partyN can
    -- now mean somebody else. Release the old filter, timer and hold before
    -- reading the new unit. Only the one casting specimen needs a sample bar.
    if D.member then
        local occupant
        local function memberGUID()
            if sample then return end
            local id = game("UnitGUID", I.unit)
            if not secret(id) then return id end
        end
        local function release()
            if state.started then Ca.Stop_() end
            occupant = nil
            U, state.shown, state.castGuid, state.outcome = nil, false, nil, nil
            state.drive, state.ni, state.channel, state.spell, state.tickCount = nil, nil, nil, nil, 0
            if b then
                b.label:SetText("")
                b.time:SetText("")
            end
        end
        local function layout()
            local s = st()
            if not I.unit or not s["cast.on"] or (o.events == false and not (sample and o.fixture.cast)) then
                if state.started then release() end
                return
            end
            if state.started and U ~= I.unit then release() end
            U = I.unit
            -- Party replaces the shared appearance snapshot on each layout.
            restyled()
            if state.store ~= s then state.store, state.barSig = s, nil end
            if not state.started then
                occupant = memberGUID()
                return Ca.Start()
            end
            Ca.Layout()
            if sample then
                local kind, shows = sampleKind()
                if state.sampled ~= kind or state.gone == shows then return Ca.Sample(true) end
            end
            if state.active and not state.holding then Ca.Refresh() end
        end
        local function swap()
            -- Roster and name notifications also reach unchanged assignments.
            -- Only a known occupant on the same token keeps its cast and hold.
            if U == I.unit and occupant and occupant == memberGUID() then return end
            release()
            layout()
        end
        -- A disconnect can arrive without a spell stop. A reconnect can
        -- reveal an in-progress channel. Never query a previous occupant.
        local function memberState()
            if state.listening and U == I.unit then
                cast, state.castGuid = nil, nil
                Ca.Refresh()
            end
        end
        return { Layout = layout, Swap = swap, MemberState = memberState, Stop = release, Reach = Ca.Reach, cast = Ca }
    end

    -- The part's functions under Player.New's timing names. The frame's layout reaches the bar only
    -- when a setting or the frame's geometry changed (a Settings window resize lays the preview
    -- out without either).
    local function layout()
        recolor()
        local sig = PT.Signature(I)
        if not sig or sig == state.sig then return end
        state.sig = sig
        Ca.Layout()
    end
    return { Layout = layout, Shown = Ca.Shown, Start = Ca.Start, Swap = Ca.Swap, Colors = Ca.Reclass,
        Stop = Ca.Stop_, Redraw = function(key) if Player.TIMING[key] == "cast" then Ca.Redraw(key) end end,
        ResetPosition = Ca.ResetPosition, Parts = function() end, Reach = Ca.Reach, cast = Ca }
end
