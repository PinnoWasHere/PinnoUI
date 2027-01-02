-- The player's swing timer, standing in for Daylight UI's (Daylight.Take "swing"), on the player
-- frame's architecture (docs/tasks/player-timing.md T2). It follows the player module switch:
-- Player.lua runs it through Player.New's timing hooks, beside the cast bar (PlayerTiming.lua).
--
-- Layout (timing-power 4.1, 5.3, 6; owner 2026-12-11): attached under the cast bar (or the power
-- bar, or the health), main hand and off hand side by side, (W - 4) / 2 each, a single weapon one
-- full-width lane, and ranged on a full-width row below the melee lanes that collapses when idle.
-- The attached group opens and closes with the cast's Unfolding Reveal (240 ms, smoothstep,
-- downward, reversing from where it is; ledger 1.9bs item 1). Detached, the group stands on its
-- own mover with one signature, and a hand detached alone has its own mover and signature (5.1).
-- Both fade in and out (Passage). Each lane is the shared timing bar (PlayerTiming.lua PT.NewBar): track,
-- Porcelain fill in the hand's own color source (ledger 1.9bs item 3), border, and the tracer and
-- head while that hand's swing runs (attached lanes only, ledger 1.9bq). That is the "lanes" look.
-- The "joined" look (Study 030 E2-C, the V2 body's default; docs/tasks/p1-swing.yaml) puts the
-- hands of a row in one housing instead: Render.Housing's well and angle, the lanes at their share
-- and thickness in their pigments, the seam, each hand's pigment on its own stretch of the
-- outline, a tick on each moving edge and the texts under the housing.
--
-- Function (Daylight UI's Swing.lua v2.8.3, its code reused under ledger 1.9bk, each piece naming
-- its source): the client's PLAYER_SWING clocks, with a plain fallback when the duration is
-- secret; grace and late waits; the cast hold; weapons by slot; the client's range check and the
-- range text; queued attack colors; Auto Shot's wind-up line and "Stop moving"; weapon icons;
-- visibility modes. There is no combat log: a parried swing follows the client's re-report.
-- Daylight UI's swing.* rows are refused while PenUltimate UI stands in, so their meanings are
-- PenUltimate UI's replacements, adopted once (ledger 1.9ap). Each lane's OnUpdate runs only while its
-- swing runs or waits out its grace, and the reveal's only while it moves; nothing runs at rest.

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Style, Geometry, Construct, Daylight, Player, PT =
    ns.Layout, ns.Render, ns.Style, ns.Geometry, ns.Construct, ns.Daylight, ns.Player, ns.PlayerTiming

local PS = {}
ns.PlayerSwing = PS

local REF = Player.REF
local prop = Player.Prop
local Q = Style.TIMING_CUES

local function secret(v)
    local t = rawget(_G, "issecretvalue")
    return type(t) ~= "nil" and t(v) == true
end

local function plain(v)
    if secret(v) then return nil end
    return v
end

local function round(v) return math.floor(v + 0.5) end

local function game(name, ...)
    local fnn = rawget(_G, name)
    if type(fnn) ~= "function" then return nil end
    return fnn(...)
end

-- == Properties ==

local SWITCH, COLOR, LIST = "switch", "color", "list"
local A, C = "appearance", "content"
local VIS = { "swinging", "combat", "always" }

local function add(kind, group, key, default, spec)
    prop(kind, group, key, default, spec)
    Player.TIMING[key] = "swing"
end

-- The hands, top to bottom (Swing.lua rowDefs): the store prefix, Daylight UI's settings, the
-- inventory slot, which of UnitAttackSpeed's returns, the swing type's name.
PS.HANDS = {
    { key = "main", prefix = "swingMain", setting = "mainHand", slot = 16, speed = 1, type = "MainHand", melee = true,
      mover = "player.swingMain", daylightMover = "unitframes.swingMain", label = "SWING_TIMER_MAIN_HAND", word = "Main Hand",
      home = { x = 0, bottom = 124 }, short = "MH" },
    { key = "off", prefix = "swingOff", setting = "offHand", slot = 17, speed = 2, type = "OffHand", melee = true,
      mover = "player.swingOff", daylightMover = "unitframes.swingOff", label = "SWING_TIMER_OFF_HAND", word = "Off Hand",
      home = { x = 0, bottom = 100 }, short = "OH" },
    { key = "ranged", prefix = "swingRanged", setting = "ranged", slot = 18, speed = 3, type = "Ranged",
      mover = "player.swingRanged", daylightMover = "unitframes.swingRanged", label = "SWING_TIMER_RANGED", word = "Ranged",
      home = { x = 0, bottom = 76 }, short = "RNG" },
}

-- The weapon icon's sides of the housing: before and after it along the frame's orientation, above
-- and below it. Its size range and offset range in units.

PS.ICON_ANCHORS = { "start", "end", "above", "below" }
PS.ICON_SIZE = { lo = 1, hi = 60 }
PS.ICON_OFFSET = { lo = -100, hi = 100 }

-- A hand's icon size at first use: its housing's height with the stroke, at the hand's approved
-- thickness, in units.
function PS.IconSize(key)
    local W = Style.SWING
    local th = key == "off" and W.offThickness or W.mainThickness
    return (th + 2 * W.inset + 2 * math.ceil(W.edgeSize / 2)) / REF
end

-- The icon's top left in px, x right and y down, for a size px square gap px outside box (l, t,
-- w, h) on side anchor. Before is the left, or the right on a mirrored frame. Above and below
-- line up with the housing's leading end.
function PS.IconAt(anchor, mirrored, box, size, gap)
    local left, right = box.l - gap - size, box.l + box.w + gap
    local before, after = left, right
    if mirrored then before, after = right, left end
    local lead = mirrored and box.l + box.w - size or box.l
    if anchor == "above" then return lead, box.t - gap - size end
    if anchor == "below" then return lead, box.t + box.h + gap end
    local y = box.t + math.floor((box.h - size) / 2)
    if anchor == "end" then return after, y end
    return before, y
end

add(C, "swing", "swing.on", true, SWITCH)
add(C, "swing", "swing.main", true, SWITCH)
add(C, "swing", "swing.off", true, SWITCH)
add(C, "swing", "swing.ranged", true, SWITCH)
add(C, "swing", "swing.visibility", "swinging", VIS)
add(C, "swing", "swing.queue", true, SWITCH)
add(C, "swing", "swing.cleaveOwn", true, SWITCH)
add(C, "swing", "swing.stopCue", false, SWITCH)
add(C, "swing", "swing.rangeText", false, SWITCH)
add(C, "swing", "swing.showIcon", false, SWITCH)
add(C, "swing", "swing.reverse", false, SWITCH)
add(C, "swing", "swing.reveal", true, SWITCH)
add(C, "swing", "swing.motion", "none", LIST)
add(A, "swingCue", "swing.queuedColor", Q.queued, COLOR)
add(A, "swingCue", "swing.cleaveColor", Q.cleave, COLOR)
add("position", "swingPlace", "swing.attach", true, SWITCH)
add("position", "swingPlace", "swing.growUp", false, SWITCH)
add("size", "swingPlace", "swing.gap", 2 / REF, { lo = 0, hi = 40 })
add("size", "swingPlace", "swing.height", 12 / REF, { lo = 2, hi = 100 })
add("size", "swingPlace", "swing.width", 348 / REF, { lo = 40, hi = 1600 })
add("size", "swingPlace", "swing.laneGap", 4 / REF, { lo = 0, hi = 40 })
add("size", "swingPlace", "swing.spacing", 0, { lo = 0, hi = 40 })
for _, h in ipairs(PS.HANDS) do
    local p = h.prefix
    add("position", p, p .. ".detach", false, SWITCH)
    add("size", p, p .. ".width", 204, { lo = 40, hi = 1600 })
    add("size", p, p .. ".height", 12 / REF, { lo = 2, hi = 100 })
    add(C, p, p .. ".visibility", "swinging", VIS)
    add(C, p, p .. ".showName", true, SWITCH)
    add(C, p, p .. ".showTime", true, SWITCH)
    add(C, p, p .. ".showIcon", false, SWITCH)
    add(C, p, p .. ".reverse", false, SWITCH)
    add(A, p, p .. ".textSize", 0, { lo = 0, hi = 60 })

    -- The weapon icon of a hand on its own in the joined housing (D15): its side of the housing,
    -- read along the frame's orientation, its size in units and its offsets, X right and Y up.

    add("position", p, p .. ".iconAnchor", "start", PS.ICON_ANCHORS)
    add("size", p, p .. ".iconSize", PS.IconSize(h.key), PS.ICON_SIZE)
    add("position", p, p .. ".iconX", 0, PS.ICON_OFFSET)
    add("position", p, p .. ".iconY", 0, PS.ICON_OFFSET)

    -- The hand's own fill color source (ledger 1.9bs item 3): formula C on the class color, or
    -- a custom color.

    add(A, "swingFill", p .. ".fillSource", "class", { "class", "custom" })
    add(A, "swingFill", p .. ".fillCustom", Style.PLAYER.powerCustom, COLOR)
    Player.DEFAULTS[p .. "Home"] = { x = 0, y = 0 }
end
PT.LookProps("swing", "swing", true)

-- The group's fill color source, replaced by the hands' own: a saved value migrates once into the
-- three hands (PS.MigrateFill), then the keys are gone.
PS.RETIRED = { "swingFill.source", "swingFill.custom" }
Player.FOLLOW.retired = Player.FOLLOW.retired or {}
for _, k in ipairs(PS.RETIRED) do table.insert(Player.FOLLOW.retired, k) end
PT.TextProps("swing", "swingLabel", "body", "LEFT")
PT.TextProps("swing", "swingTime", "numbers", "RIGHT")

-- == The joined housing (Study 030 E2-C; docs/tasks/p1-swing.yaml) ==
--
-- "joined" draws both hands in one housing: the well, a seam, the angled outline with each
-- hand's pigment on its own stretch, the lanes in the pigments, the tick on each moving edge and
-- the texts under the housing. "lanes" is the two-lane look with its own keys above. Untouched,
-- the look follows the body: V2 draws joined, the Porcelain body keeps its lanes.

local W2 = Style.SWING
add(A, "swing", "swing.look", "joined", { "joined", "lanes" })
Player.ARCHITECTURE.v2["swing.look"] = "joined"
Player.ARCHITECTURE.porcelain["swing.look"] = "lanes"
Player.FOLLOW.computed["swing.look"] = function(t) return Player.ARCHITECTURE[Player.Body(t)]["swing.look"] end

local function lookOf(t)
    local v = rawget(t, "swing.look")
    if type(v) == "nil" then v = Player.ARCHITECTURE[Player.Body(t)]["swing.look"] end
    return v
end
PS.LookOf = lookOf

add("size", "swingJoined", "swing.share", W2.share, { lo = 1, hi = 99 })
add("size", "swingJoined", "swing.splitGap", W2.splitGap / REF, { lo = 0, hi = 40 })
add("size", "swingJoined", "swing.cut", W2.cut / REF, { lo = 0, hi = 40 })
add(C, "swingJoined", "swing.single", "expand", { "expand", "split" })
add(C, "swingJoined", "swing.progress", "fill", { "fill", "drain" })
add(A, "swingPigment", "swingPigment.alpha", W2.fillAlpha, { lo = 0, hi = 1 })
add(A, "swingPigment", "swingPigment.texture", "Flat", "list")
add(A, "swingWell", "swingWell.color", W2.well, COLOR)
add(A, "swingWell", "swingWell.alpha", 1, { lo = 0, hi = 1 })
add(A, "swingSeam", "swingSeam.color", W2.seam, COLOR)
add(A, "swingSeam", "swingSeam.alpha", 1, { lo = 0, hi = 1 })
add(A, "swingSeam", "swingSeam.size", W2.seamSize, { lo = 0, hi = 8 })
add(A, "swingEdge", "swingEdge.on", false, SWITCH)
add(A, "swingEdge", "swingEdge.alpha", W2.edgeAlpha, { lo = 0, hi = 1 })
add(A, "swingEdge", "swingEdge.size", W2.edgeSize, { lo = 0, hi = 8 })
add(A, "swingTick", "swingTick.on", false, SWITCH)
add(A, "swingTick", "swingTick.color", W2.tick, COLOR)
add(A, "swingTick", "swingTick.alpha", W2.tickAlpha, { lo = 0, hi = 1 })
add(A, "swingTick", "swingTick.size", W2.tickSize, { lo = 0, hi = 8 })

-- Each hand's thickness and pigment. Ranged has no approved pigment and takes the main hand's.
-- Untouched, a hand whose stored fill source is custom (the player's or one adopted from Daylight
-- UI) draws its custom color as its pigment, the stored one or the custom default, so a saved
-- choice keeps winning.

PS.PIGMENTS = { main = W2.main, off = W2.off, ranged = W2.main }
PS.THICKNESS = { main = W2.mainThickness, off = W2.offThickness, ranged = W2.mainThickness }
for _, h in ipairs(PS.HANDS) do
    local p = h.prefix
    add("size", p, p .. ".thickness", PS.THICKNESS[h.key] / REF, { lo = 0.5, hi = 40 })
    add(A, "swingFill", p .. ".pigment", PS.PIGMENTS[h.key], COLOR)
    Player.FOLLOW.computed[p .. ".pigment"] = function(t)
        local c = PS.PIGMENTS[h.key]
        if rawget(t, p .. ".fillSource") == "custom" then
            c = rawget(t, p .. ".fillCustom")
            if type(c) ~= "table" then c = Style.PLAYER.powerCustom end
        end
        return { c[1], c[2], c[3] }
    end
end

-- The texts' ink: "hand" is the hand's pigment. Untouched, the joined look's texts take it and
-- the two-lane look's stay neutral.

PS.TEXT_SOURCES = { "class", "neutral", "custom", "hand" }
for _, t in ipairs({ "swingLabel", "swingTime" }) do
    Player.SETTINGS[t .. ".source"] = PS.TEXT_SOURCES
    Player.FOLLOW.computed[t .. ".source"] = function(st_) return lookOf(st_) == "lanes" and "neutral" or "hand" end
end

-- The "under" arrangement stands the swing between the power strip and the cast bar, where its texts
-- have no room, so untouched they are off there. A hand on its own has the room, and shows them.

function PS.TextOn(s, key, own)
    return s[key .. ".show"] ~= false or (own and type(rawget(s, key .. ".show")) == "nil") == true
end

for _, t in ipairs({ "swingLabel", "swingTime" }) do
    Player.FOLLOW.computed[t .. ".show"] = function(st_) return st_.arrangement ~= "under" or st_["swing.attach"] == false end
end
Player.DEFAULTS.swingHome = { x = 0, y = 0 }
Player.DEFAULTS.swingFade = PT.FadeDefaults()
Player.KIND.swingFade = "fade"
Player.TIMING.swingFade = "swing"
table.sort(Player.FOLLOW.keys)
Player.PRESETS.quiet["swingFill.base"] = "quiet"
Player.PRESETS.quiet["swingFill.depth"] = Style.PORCELAIN_TIMING.depth.quiet

PS.MOVER = "player.swing"
PS.DAYLIGHT_MOVER = "unitframes.swing"
PS.DAYLIGHT_HOME = { x = 0, bottom = 150 }

-- Swing.lua's timings and data (v2.8.3): ST.GRACE, ST.RANGED_GRACE, ST.AUTO_ATTACK,
-- ST.AUTO_REPEAT, ST.WINDUP, ST.WINDUP_LAG, ST.WINDUP_MAX_SHARE, ST.PING_FALLBACK, ST.RANGE_TICK,
-- ST.RANGE_ITEMS, ST.DEAD_ZONE_YD, ST.CLEAVE_ID, ST.SAMPLE, ST.SAMPLE_BAND, ST.TEXT_TICK.
PS.GRACE = 0.1
PS.RANGED_GRACE = 0.8
PS.AUTO_ATTACK = 6603
PS.AUTO_REPEAT = { 75, 5019 }
PS.WINDUP = 0.5
PS.WINDUP_LAG = 0.10
PS.WINDUP_MAX_SHARE = 0.9
PS.PING_FALLBACK = 0.12
PS.RANGE_TICK = 0.2
PS.TEXT_TICK = 0.05
PS.CLEAVE_ID = 845
PS.DEAD_ZONE_YD = 15
PS.RANGE_ITEMS = {
    { yd = 10, items = { 17626, 10699, 17689 } }, { yd = 15, items = { 4559 } },    -- look-ok: item ids, not a color
    { yd = 20, items = { 10645, 1191, 4388 } }, { yd = 25, items = { 13289 } },     -- look-ok: item ids, not a color
    { yd = 30, items = { 7734, 17202, 835, 2091 } }, { yd = 35, items = { 18904, 1399, 1402 } },    -- look-ok: item ids
}
PS.SAMPLE = { main = { 0.62, "1.4" }, off = { 0.3, "1.9" }, ranged = { 0.8, "0.6" } }
PS.SAMPLE_BAND = 30

-- Short words Daylight UI's lanes show (ledger 1.9bq; wording reuse, folder CLAUDE.md).
PS.WORDS = { stop = "Stop moving", melee = "Melee", dead = "Dead zone", max = "Max range", far = "Out of range",
    yards = "%d yd" }

-- The keys whose change lays the swing timer out again.
PS.LAYOUT = { ["swing.on"] = true, ["swing.main"] = true, ["swing.off"] = true, ["swing.ranged"] = true,
    ["swing.attach"] = true, ["swing.showIcon"] = true, ["swing.reverse"] = true, ["swing.growUp"] = true,
    ["swing.visibility"] = true }

-- == First adoption (ledger 1.9ap, 1.9aq (a)) ==

PS.ADOPT = {
    { "swing.attach", "swing.attach" }, { "swing.main", "swing.mainHand" }, { "swing.off", "swing.offHand" },
    { "swing.ranged", "swing.ranged" }, { "swing.width", "swing.width" }, { "swing.height", "swing.height" },
    { "swing.visibility", "swing.visibility" }, { "swing.stopCue", "swing.stopCue" },
    { "swing.rangeText", "swing.rangeText" }, { "swing.queue", "swing.queue" }, { "swing.showIcon", "swing.showIcon" },
    { "swing.reverse", "swing.reverseFill" }, { "swing.spacing", "swing.spacing" }, { "swing.growUp", "swing.growUp" },
    { "swing.cleaveOwn", "swing.cleaveOwn" }, { "swing.queuedColor", "swing.colors.queued" },
    { "swing.cleaveColor", "swing.colors.cleave" },
    { "swingLabel.show", "swing.showText" }, { "swingTime.show", "swing.showText" },
    { "swingLabel.size", "swing.textSize" }, { "swingTime.size", "swing.textSize" },
    { "swingTrack.texture", "swing.media.barBack", "lsm" },
    { "swingLabel.font", "swing.media.font", "font" }, { "swingTime.font", "swing.media.font", "font" },
}
for _, h in ipairs(PS.HANDS) do
    local d, p = "swing.bars." .. h.key .. ".", h.prefix .. "."
    for _, f in ipairs({ { "detach", "detach" }, { "width", "width" }, { "height", "height" }, { "visibility", "visibility" },
        { "showName", "showName" }, { "showTime", "showTime" }, { "showIcon", "showIcon" }, { "reverse", "reverseFill" },
        { "textSize", "textSize" } }) do
        PS.ADOPT[#PS.ADOPT + 1] = { p .. f[1], d .. f[2] }
    end
end

-- Whether a hand already holds a fill color source or custom color of its own.
local function handSet(s, h)
    return type(rawget(s, h.prefix .. ".fillSource")) ~= "nil" or type(rawget(s, h.prefix .. ".fillCustom")) ~= "nil"
end

local function copy3(c) return { c[1], c[2], c[3] } end

-- The group fill a store saved before the hands had their own (ledger 1.9bs item 3). Only a
-- stored source "custom" showed a custom color, so only it migrates: the custom color (or the
-- default one it showed) into each hand that holds nothing of its own. The group keys then go.
function PS.MigrateFill(s)
    local src, custom = rawget(s, "swingFill.source"), rawget(s, "swingFill.custom")
    if type(src) == "nil" and type(custom) == "nil" then return end
    if src == "custom" then
        local c = Player.Allowed(COLOR, custom) or Style.PLAYER.powerCustom
        for _, h in ipairs(PS.HANDS) do
            if not handSet(s, h) then
                s[h.prefix .. ".fillSource"] = "custom"
                s[h.prefix .. ".fillCustom"] = copy3(c)
            end
        end
    end
    for _, k in ipairs(PS.RETIRED) do s[k] = nil end
end

-- Daylight UI's per-hand swing colors, adopted once (mark handColorsAdopted) into the table
-- (Player.AdoptInto; s when not given), each only while Daylight UI shows it (swing.fill "plain",
-- swing.classColor off; Options.lua v2.8.3 swing card), only when off its default, and never into a
-- hand that holds a value of its own.
function PS.AdoptHands(s, into)
    if type(rawget(s, "handColorsAdopted")) ~= "nil" then return end
    into = into or s
    local answered = false
    local plainFill = Daylight.Setting("UnitFrames", "swing.fill") == "plain"
        and Daylight.Setting("UnitFrames", "swing.classColor") ~= true
    for _, h in ipairs(PS.HANDS) do
        local path = "swing.colors." .. h.key
        local d = Daylight.IsDefault("UnitFrames", path)
        if type(d) ~= "nil" then answered = true end
        if d == false and plainFill and not handSet(s, h) and not handSet(into, h) then
            local v = Player.Allowed(COLOR, Daylight.Setting("UnitFrames", path))
            if v then
                into[h.prefix .. ".fillSource"] = "custom"
                into[h.prefix .. ".fillCustom"] = v
            end
        end
    end
    if answered then s.handColorsAdopted = true end
end

-- First adoption of the swing timer's replacements (mark swingAdopted) and hand colors into the
-- table (Player.AdoptInto; s when not given); the spots go on the store.
function PS.Adopt(s, into)
    into = into or s
    if type(rawget(s, "swingAdopted")) == "nil" then
        local a = PT.AdoptRows(s, PS.ADOPT, into)
        local b = PT.AdoptFade(s, "swingFade", "swing", into)
        if a or b then s.swingAdopted = true end
    end
    PS.MigrateFill(s)
    PS.AdoptHands(s, into)
    if type(rawget(s, "swingHome")) == "nil" then
        s.swingHome = PT.Home(PS.DAYLIGHT_MOVER, PS.DAYLIGHT_HOME, rawget(s, "swing.height") or Player.DEFAULTS["swing.height"])
    end
    for _, h in ipairs(PS.HANDS) do
        if type(rawget(s, h.prefix .. "Home")) == "nil" then
            s[h.prefix .. "Home"] = PT.Home(h.daylightMover, h.home, rawget(s, h.prefix .. ".height") or Player.DEFAULTS[h.prefix .. ".height"])
        end
    end
end

-- Whether the client has the swing API (ST.Supported).
function PS.Supported()
    return type(rawget(_G, "C_SwingTimer")) == "table" and type(rawget(_G, "Enum")) == "table" and Enum.PlayerSwingType ~= nil
end

-- == Reads (Swing.lua v2.8.3, reused under ledger 1.9bk) ==

-- A hand's speed, raw and plain (speedOf).
local function speedOf(h)
    local raw
    if h.speed == 3 and type(rawget(_G, "UnitRangedDamage")) == "function" then raw = UnitRangedDamage("player") end
    if type(raw) == "nil" then raw = (select(h.speed, game("UnitAttackSpeed", "player"))) end
    return raw, plain(raw)
end

-- Whether a weapon is in the slot (weaponInSlot), nil when the client won't say.
local function weaponInSlot(slot)
    if type(rawget(_G, "GetInventoryItemLink")) ~= "function" or not (C_Item and C_Item.GetItemInfoInstant) then return nil end
    local link = GetInventoryItemLink("player", slot)
    if secret(link) then return nil end
    if type(link) == "nil" then return false end
    local _, _, _, _, _, class = C_Item.GetItemInfoInstant(link)
    class = plain(class)
    if type(class) ~= "number" then return nil end
    return class == (Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2)
end

-- Whether the hand has something to swing (hasWeapon).
local function hasWeapon(h)
    if h.speed == 1 then return true end
    local inSlot = weaponInSlot(h.slot)
    if type(inSlot) ~= "nil" then return inSlot end
    local raw, s = speedOf(h)
    if type(raw) ~= "nil" and s == nil then return true end
    return type(s) == "number" and s > 0
end

local function shootsAutoShot()
    local _, class = game("UnitClass", "player")
    return plain(class) == "HUNTER"
end

local function ping()
    if type(rawget(_G, "GetNetStats")) ~= "function" then return PS.PING_FALLBACK end
    local _, _, _, world = GetNetStats()
    world = plain(world)
    if type(world) == "number" and world > 0 and world < 2000 then return world / 1000 end
    return PS.PING_FALLBACK
end

-- The ranged weapon's printed speed (readBowSpeed), read once per weapon.
local bowSpeed, bowLink
local function readBowSpeed()
    local link = type(rawget(_G, "GetInventoryItemLink")) == "function" and plain(GetInventoryItemLink("player", 18)) or nil
    if link == bowLink and bowSpeed then return bowSpeed end
    bowLink, bowSpeed = link, nil
    if not (link and C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
    local data = C_TooltipInfo.GetInventoryItem("player", 18)
    if not (type(data) == "table" and type(data.lines) == "table") then return nil end
    local word = rawget(_G, "SPEED") or "Speed"
    for _, line in ipairs(data.lines) do
        local t = plain(line.rightText)
        if type(t) == "string" then
            t = t:gsub(",", ".")
            local i = t:find(word, 1, true)
            local n = i and tonumber(t:match("(%d+%.?%d*)", i))
            if n and n > 0.5 and n < 10 then
                bowSpeed = n
                return n
            end
        end
    end
    return nil
end

-- How long before the end of a shot of dur seconds you must stand still (ST.Windup). sample: a Settings Preview's,
-- at a usual latency and no known bow, so nothing of the player's is read.
function PS.Windup(dur, sample)
    local base = PS.WINDUP
    local speed = not sample and readBowSpeed()
    if speed and dur and dur > 0 then base = base * dur / speed end
    local block = base + (sample and PS.PING_FALLBACK or ping()) + PS.WINDUP_LAG
    if dur and dur > 0 then block = math.min(block, dur * PS.WINDUP_MAX_SHARE) end
    return block
end

local function itemInRange(id)
    if not (C_Item and C_Item.IsItemInRange) then return nil end
    local r = plain(C_Item.IsItemInRange(id, "target"))
    if r == true or r == 1 then return true end
    if r == false or r == 0 then return false end
    return nil
end

local function swingReach(t)
    local S = rawget(_G, "C_SwingTimer")
    if not (S and S.IsTargetWithinSwingRange) then return nil end
    local r = plain(S.IsTargetWithinSwingRange(t))
    if type(r) == "boolean" then return r end
    return nil
end

-- How far the target is (ST.RangeBand): "melee", "dead", yards, "max", "far" or nil.
function PS.RangeBand()
    if plain(game("UnitExists", "target")) ~= true then return nil end
    if type(rawget(_G, "UnitCanAttack")) == "function" and plain(UnitCanAttack("player", "target")) ~= true then return nil end
    if type(rawget(_G, "UnitIsDeadOrGhost")) == "function" and plain(UnitIsDeadOrGhost("target")) == true then return nil end
    local E = Enum.PlayerSwingType
    if swingReach(E.MainHand) == true then return "melee" end
    local shoots = swingReach(E.Ranged)
    local known = shoots ~= nil
    for _, rung in ipairs(PS.RANGE_ITEMS) do
        local yes = false
        for _, id in ipairs(rung.items) do
            local r = itemInRange(id)
            if r ~= nil then known = true end
            if r == true then yes = true break end
        end
        if yes then
            if shoots == false and rung.yd <= PS.DEAD_ZONE_YD then return "dead" end
            return rung.yd
        end
    end
    if shoots == true then return "max" end
    return known and "far" or nil
end

-- The next-swing attack queued now (ST.Queued over Player.QUEUE_SPELLS): its id and name.
function PS.Queued()
    if not (C_Spell and C_Spell.IsCurrentSpell and C_Spell.GetSpellName) then return nil end
    local _, class = game("UnitClass", "player")
    class = plain(class)
    for _, id in ipairs(Player.QUEUE_SPELLS[class] or {}) do
        local name = C_Spell.GetSpellName(id)
        if type(name) == "string" and plain(name) and plain(C_Spell.IsCurrentSpell(name)) == true then return id, name end
    end
    return nil
end

local function readMoving()
    if type(rawget(_G, "GetUnitSpeed")) ~= "function" then return false end
    local sp = plain(GetUnitSpeed("player"))
    return type(sp) == "number" and sp > 0
end

-- == A swing timer instance ==

PS.EVENTS = { "PLAYER_SWING", "PLAYER_SWING_RANGE_UPDATE", "PLAYER_TARGET_CHANGED", "WEAPON_SLOT_CHANGED",
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_IN_COMBAT_CHANGED",
    "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT",
    "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL", "ACTIONBAR_UPDATE_STATE" }

-- The settings of the queued attack. A preview shows one queued while the last setting changed is one of
-- them: a queued attack covers the melee hands' own colors.
local QUEUE_KEYS = { ["swing.queue"] = true, ["swing.queuedColor"] = true, ["swing.cleaveOwn"] = true, ["swing.cleaveColor"] = true }

-- Instance I's swing timer. The production instance (o.standIn) follows the game. Any other (a Settings Preview)
-- runs the same lanes on its fixture's facts and asks the client nothing: I's class, every hand armed and part way
-- through its swing (PS.SAMPLE), its icons, its latency, the target's range and the queued attack.
function PS.New(I, o)
    local S = { lanes = {} }
    I.swing = S
    local live = o.standIn == true
    local holder, view, events, revealer
    local state = { taken = false, started = false, reveal = 0, target = 0,
        stats = { swings = 0, secret = 0, speed = 0, last = 0, rereport = 0 } }
    S.state = state

    local function st() return I.Store() end

    local function class()
        if live then return PT.ClassToken() end
        return I.ClassToken()
    end

    -- What a preview's lanes depend on past their settings.
    local function facts() return live and "" or tostring(class()) .. ":" .. tostring(state.queuedId) end

    local function weaponIcon(h)
        if live then return game("GetInventoryItemTexture", "player", h.slot) end
        return ns.Media.WEAPON_SAMPLE[h.key]
    end

    local function swingType(h)
        local E = rawget(_G, "Enum") and Enum.PlayerSwingType
        return E and E[h.type]
    end

    -- == Building ==

    -- The parts are published only once all are made, so a build that raised leaves none and the
    -- next one starts again.
    local function build()
        if holder then return end
        local pf = I.Frame()
        local parent = pf and pf.frame:GetParent() or UIParent
        local group = CreateFrame("Frame", live and "PenUltimateUIPlayerSwing" or nil, parent)
        group:SetClipsChildren(true)
        group:EnableMouse(false)
        group:Hide()

        -- The group, and each hand's pod, stands Player.BODY_RISE over its own level from the
        -- start, where it stands attached to the frame (S.Place), so attaching never moves it and
        -- a lane keeps its level in either.

        group:SetFrameLevel(group:GetFrameLevel() + Player.BODY_RISE)
        local v = Render.NewView(group, { id = I.key .. ":swing", level = group:GetFrameLevel() + 8 })
        local ev = CreateFrame("Frame")
        ev:SetScript("OnEvent", function(_, e, ...) S.OnEvent(e, ...) end)

        -- The reveal's driver lives on UIParent: the client runs no OnUpdate under a hidden parent,
        -- and the group stays hidden until the reveal opens it.

        local reveal = CreateFrame("Frame", nil, UIParent)
        local lanes = {}
        for _, h in ipairs(PS.HANDS) do
            local lane = { h = h }
            lane.b = PT.NewBar(group, I.key .. ":swing:" .. h.key)
            if not live then lane.b.classOf = class end
            lane.driver = CreateFrame("Frame", nil, lane.b.frame)
            if not h.melee then
                lane.line = Render.Solid(lane.b.marks, "OVERLAY")
                lane.line:Hide()
                lane.ranger = CreateFrame("Frame", nil, lane.b.frame)
            end
            lanes[h.key] = lane
        end
        holder, view, events, revealer = group, v, ev, reveal
        S.holder, S.revealer = holder, revealer
        for key, lane in pairs(lanes) do S.lanes[key] = lane end
    end

    local function laneFor(t)
        for _, h in ipairs(PS.HANDS) do
            if swingType(h) == t then return S.lanes[h.key] end
        end
    end

    -- == Which lanes show (usable, wanted) ==

    local function usable(lane)
        local s = st()
        if s["swing.on"] == false or s["swing." .. lane.h.key] == false then return false end
        return state.test or not live or hasWeapon(lane.h)
    end

    local function liveLane(lane) return lane.start ~= nil or lane.graceUntil ~= nil or lane.waiting == true end

    local function alone(lane) return st()[lane.h.prefix .. ".detach"] == true end

    local function fighting() return plain(game("UnitAffectingCombat", "player")) == true end

    local function wanted(lane)
        if not usable(lane) then return false end
        if state.test or not live then return true end
        local vis = alone(lane) and st()[lane.h.prefix .. ".visibility"] or st()["swing.visibility"]
        if vis == "always" then return true end
        if vis == "combat" then return liveLane(lane) or fighting() end
        return liveLane(lane)
    end

    -- == Painting a lane ==

    local function joinedLook() return lookOf(st()) ~= "lanes" end

    -- A hand's pigment in the joined look.
    local function pigment(lane) return st()[lane.h.prefix .. ".pigment"] end

    -- A text's ink by its source; "hand" is the hand's pigment.
    local function textColor(lane, fs, key)
        local s = st()
        if s[key .. ".source"] == "hand" then return Render.TextColor(fs, pigment(lane), s[key .. ".alpha"]) end
        PT.TextColor(fs, s, key, lane.b.colors or {})
    end

    local function paintText(lane)
        local b, s = lane.b, st()
        local text, ink = (lane.joined and lane.h.short) or _G[lane.h.label] or lane.h.word, nil
        local band = lane.band
        if lane.stopWarn then
            text, ink = PS.WORDS.stop, "WARN"
        elseif lane.h.melee and state.queued then
            text = state.queued
        elseif band == "melee" then
            text = PS.WORDS.melee
        elseif band == "dead" then
            text, ink = PS.WORDS.dead, "WARN"
        elseif band == "max" then
            text = PS.WORDS.max
        elseif band == "far" then
            text = PS.WORDS.far
        elseif type(band) == "number" then
            text = PS.WORDS.yards:format(band)
        end
        b.label:SetText(text)
        local out = lane.outOfRange and not state.test
        if ink and (not out or lane.stopWarn) then
            Render.TextColor(b.label, Style.CueInk(ink), s["swingLabel.alpha"])
        elseif out then
            Render.TextColor(b.label, Q.outOfRange, s["swingLabel.alpha"])
        else
            textColor(lane, b.label, "swingLabel")
        end
        if out then
            Render.TextColor(b.time, Q.outOfRange, s["swingTime.alpha"])
        else
            textColor(lane, b.time, "swingTime")
        end
    end

    -- The hand's own fill color source (ledger 1.9bs item 3), read by PT.PaintBar.
    local function handFill(lane)
        local s, p = st(), lane.h.prefix
        lane.b.hand = { source = s[p .. ".fillSource"], custom = s[p .. ".fillCustom"] }
    end

    -- Whether a lane's moving-edge pieces show: the joined look's tick, or the two-lane look's
    -- tracer and head.
    local function shown(lane, running)
        if lane.joined then
            PT.AccentShown(lane.b, st(), "swing", false)
            Render.LaneTick(lane.b.bar, running)
            return
        end
        PT.AccentShown(lane.b, st(), "swing", running)
    end

    -- A joined lane's direction: a hand on its own takes its own, the group's lanes the group's.
    local function joinedReverse(lane)
        local s = st()
        if lane.own then return s[lane.h.prefix .. ".reverse"] == true end
        return s["swing.reverse"] == true
    end

    -- Whether the lane's fill grows from its right end, read from the settings, so a cue placed
    -- before the next paint lands where the fill will be.
    local function fillsFromRight(lane)
        if lane.joined then return joinedReverse(lane) ~= (st()["swing.progress"] == "drain") end
        return lane.b.bar.reversed == true
    end

    -- The joined lane's pigment (or the queued color), drain or fill, direction and tick.
    local function paintJoined(lane, override)
        local s = st()
        local tick
        if s["swingTick.on"] ~= false then
            tick = { color = s["swingTick.color"], alpha = s["swingTick.alpha"],
                size = (lane.k or REF) / REF * s["swingTick.size"] }
        end
        Render.LanePaint(lane.b.bar, { color = override or pigment(lane), alpha = s["swingPigment.alpha"],
            file = ns.Media.BarFile(s["swingPigment.texture"]), drain = s["swing.progress"] == "drain", reverse = joinedReverse(lane), tick = tick })
        lane.b.colors = { token = class() }
    end

    -- The queued attack's color on the melee lanes (setColor): Cleave's own, or the queued one.
    local function paint(lane)
        local s = st()
        local override
        if lane.h.melee and state.queued then
            override = (s["swing.cleaveOwn"] ~= false and state.queuedId == PS.CLEAVE_ID) and s["swing.cleaveColor"]
                or s["swing.queuedColor"]
        end
        lane.b.override = override
        if lane.joined then
            paintJoined(lane, override)
        else
            handFill(lane)
            local c = PT.PaintBar(lane.b, s, "swing", override)
            lane.b.list = PT.DrawList(lane.b, s, "swing", c, lane.Href or 12, lane.k or 1)
            Render.Execute(lane.b.view, lane.b.list, lane.b.origin)
        end
        shown(lane, (lane.start ~= nil and not lane.graceUntil and not lane.held) or state.test == true)
        paintText(lane)
    end

    local function setStopWarn(lane, on)
        on = on and true or nil
        if lane.stopWarn == on then return end
        lane.stopWarn = on
        paintText(lane)
    end

    -- The wind-up line at share of the lane from where it fills (placeLine), nil hides it.
    local function placeLine(lane, share)
        local line = lane.line
        if not line then return end
        lane.lineShare = share
        if not share or not lane.W then
            line:Hide()
            return
        end
        local w = lane.W
        local lw = math.max(1, round(Q.lineW * (lane.k or 1)))
        local x = math.max(0, math.min(round(w * share), w - lw))
        if fillsFromRight(lane) then x = w - x - lw end
        Render.Paint(line, Style.CueInk("TEXT"), Q.lineAlpha)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", lane.b.bar, "TOPLEFT", Geometry.Px(lane.b.frame, x), 0)
        line:SetPoint("BOTTOMLEFT", lane.b.bar, "BOTTOMLEFT", Geometry.Px(lane.b.frame, x), 0)
        line:SetWidth(Geometry.Px(lane.b.frame, lw))
        line:Show()
    end

    local function cueOn(lane)
        if lane.line == nil or st()["swing.stopCue"] ~= true then return false end
        if not live then return class() == "HUNTER" end
        return state.test or shootsAutoShot()
    end

    -- == The clocks (idle, wait, onUpdate, start) ==

    local onUpdate

    local function idle(lane)
        lane.start, lane.dur, lane.graceUntil, lane.held, lane.block, lane.waiting = nil, nil, nil, nil, nil, nil
        lane.driver:SetScript("OnUpdate", nil)
        lane.b.bar:SetValue(0)
        lane.b.time:SetText("")
        setStopWarn(lane, false)
        shown(lane, false)
    end

    local function attackOn(lane)
        if not fighting() then return false end
        if lane.h.melee then return state.attacking == true end
        return state.shooting == true
    end

    local function late(lane) return not lane.cast and attackOn(lane) end

    local function wait(lane)
        idle(lane)
        lane.waiting = true
        lane.b.bar:SetValue(1)
    end

    local function onUpdate_(driver, dt)
        local lane = driver.lane
        local now = GetTime()
        if lane.held then
            if state.moving then return end
            lane.held = nil
            setStopWarn(lane, false)
            lane.graceUntil = now + (lane.block or 0) + PS.RANGED_GRACE
            return
        end
        if lane.graceUntil then
            if now < lane.graceUntil then return end
            if late(lane) then return wait(lane) end
            idle(lane)
            lane.cast = nil
            return S.Place()
        end
        local left = lane.start + lane.dur - now
        if lane.block then setStopWarn(lane, state.moving and left <= lane.block) end
        if left <= 0 and lane.block and state.moving then
            lane.held = true
            lane.b.bar:SetValue(1)
            lane.b.time:SetText("")
            shown(lane, false)
            return
        end
        if left <= 0 and late(lane) then return wait(lane) end
        if left <= 0 then
            idle(lane)
            lane.graceUntil = now + (lane.h.melee and PS.GRACE or PS.RANGED_GRACE)
            driver:SetScript("OnUpdate", onUpdate)
            return
        end
        lane.b.bar:SetValue((lane.dur - left) / lane.dur)
        lane.tick = (lane.tick or 0) + dt
        if lane.tick >= PS.TEXT_TICK then
            lane.tick = 0
            if PS.TextOn(st(), "swingTime", alone(lane)) then lane.b.time:SetFormattedText("%.1f", left) end
        end
    end
    onUpdate = onUpdate_

    local function start(lane, dur)
        if type(dur) ~= "number" or dur <= 0 or dur ~= dur then return end
        lane.start, lane.dur, lane.tick, lane.graceUntil, lane.held, lane.waiting = GetTime(), dur, 0, nil, nil, nil
        lane.cast = nil
        lane.b.bar:SetMinMaxValues(0, 1)
        lane.b.bar:SetValue(0)
        if PS.TextOn(st(), "swingTime", alone(lane)) then lane.b.time:SetFormattedText("%.1f", dur) end
        if cueOn(lane) then
            lane.block = PS.Windup(dur)
            placeLine(lane, 1 - lane.block / dur)
        else
            lane.block = nil
            placeLine(lane, nil)
        end
        setStopWarn(lane, false)
        lane.driver.lane = lane
        lane.driver:SetScript("OnUpdate", onUpdate)
        shown(lane, true)
    end

    -- == Range, queue, attack ==

    local function setOutOfRange(lane, out)
        out = out and true or false
        if lane.outOfRange == out then return end
        lane.outOfRange = out
        Daylight.Fade(lane.b.frame, (out and not state.test) and Q.outAlpha or 1, "FAST")
        paintText(lane)
    end

    local function checkRange()
        local SW = rawget(_G, "C_SwingTimer")
        if not SW then return end
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            local on = state.taken and usable(lane) or false
            Daylight.Guarded(SW.EnableRangeCheck, swingType(h), on)
            if on and SW.IsTargetWithinSwingRange then
                setOutOfRange(lane, plain(SW.IsTargetWithinSwingRange(swingType(h))) == false)
            else
                setOutOfRange(lane, false)
            end
        end
    end

    local function pollRange(ranger, dt)
        ranger.tick = (ranger.tick or 0) + dt
        if ranger.tick < PS.RANGE_TICK then return end
        ranger.tick = 0
        local lane = S.lanes.ranged
        local band = PS.RangeBand()
        if band ~= lane.band then
            lane.band = band
            paintText(lane)
        end
    end

    -- The range readout runs only while on and the ranged lane shows (UpdateRangeText).
    local function rangeText()
        local lane = S.lanes.ranged
        if not lane then return end
        local on = st()["swing.rangeText"] == true and state.taken and lane.b.frame:IsShown()
        if state.test or not live then
            lane.ranger:SetScript("OnUpdate", nil)
            lane.band = st()["swing.rangeText"] == true and PS.SAMPLE_BAND or nil
        elseif on then
            if lane.ranger:GetScript("OnUpdate") ~= pollRange then lane.band = nil end
            lane.ranger.tick = PS.RANGE_TICK
            lane.ranger:SetScript("OnUpdate", pollRange)
        else
            lane.ranger:SetScript("OnUpdate", nil)
            lane.band = nil
        end
        paintText(lane)
    end

    -- A preview's queued attack: Cleave after a change of Cleave's settings, else its class's first.
    local function sampleQueued()
        local key = ns.WorkspacePreview.LastEdit()
        if not QUEUE_KEYS[key] or st()["swing.queue"] == false then return nil end
        local list = Player.QUEUE_SPELLS[class() or ""] or {}
        local id = list[1]
        for _, q in ipairs(list) do
            if q == PS.CLEAVE_ID and key:find("cleave", 1, true) then id = q end
        end
        return id, id and C_Spell.GetSpellName(id)
    end

    local function updateQueue()
        local id, q
        if live and st()["swing.queue"] ~= false then id, q = PS.Queued() end
        if q == state.queued and id == state.queuedId then return end
        state.queued, state.queuedId = q, id
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if h.melee and lane.W then paint(lane) end
        end
    end

    local function readAttack()
        local is = C_Spell and C_Spell.IsCurrentSpell
        state.attacking = type(is) == "function" and plain(is(PS.AUTO_ATTACK)) == true
        local rep = C_Spell and C_Spell.IsAutoRepeatSpell
        state.shooting = false
        if type(rep) == "function" then
            for _, id in ipairs(PS.AUTO_REPEAT) do
                if plain(rep(id)) == true then state.shooting = true end
            end
        end
    end

    local function attackStopped(melee)
        local now = GetTime()
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if lane.waiting and (h.melee == true) == melee then
                lane.waiting = nil
                lane.graceUntil = now + (melee and PS.GRACE or PS.RANGED_GRACE)
                lane.driver.lane = lane
                lane.driver:SetScript("OnUpdate", onUpdate)
            end
        end
    end

    local function castStarted(spellID)
        spellID = plain(spellID)
        for _, id in ipairs(PS.AUTO_REPEAT) do
            if spellID == id then return end
        end
        local now = GetTime()
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if liveLane(lane) then
                lane.cast = true
                if lane.waiting then
                    lane.waiting = nil
                    lane.graceUntil = now + (h.melee and PS.GRACE or PS.RANGED_GRACE)
                    lane.driver.lane = lane
                    lane.driver:SetScript("OnUpdate", onUpdate)
                end
            end
        end
    end

    -- A swing (PLAYER_SWING). In a fight the length can be secret, so the hand's speed, else the
    -- last length seen, keeps the lane going; a re-report mid-swing (a parry's haste) restarts it.
    local function swung(dur, t)
        local lane = laneFor(t)
        if not (lane and state.taken and not state.test and usable(lane)) then return end
        local stats = state.stats
        stats.swings = stats.swings + 1
        if lane.start and lane.dur and GetTime() < lane.start + lane.dur - PS.TEXT_TICK then stats.rereport = stats.rereport + 1 end
        local d = plain(dur)
        if type(d) ~= "number" or d <= 0 then
            stats.secret = stats.secret + 1
            local _, sp = speedOf(lane.h)
            d = sp
            if type(d) == "number" and d > 0 then
                stats.speed = stats.speed + 1
            else
                d = lane.lastDur
                if d then stats.last = stats.last + 1 end
            end
        end
        lane.lastDur = d or lane.lastDur
        start(lane, d)
        S.Place()
    end

    function S.OnEvent(e, ...)
        if e == "PLAYER_SWING" then return swung(...) end
        if e == "PLAYER_SWING_RANGE_UPDATE" then
            local t, inRange, checks = ...
            local lane = laneFor(t)
            if lane then setOutOfRange(lane, plain(checks) == true and plain(inRange) == false) end
            return
        end
        if e == "PLAYER_TARGET_CHANGED" then return checkRange() end
        if e == "ACTIONBAR_UPDATE_STATE" then return updateQueue() end
        if e == "PLAYER_ENTER_COMBAT" then state.attacking = true return end
        if e == "PLAYER_LEAVE_COMBAT" then
            state.attacking = false
            return attackStopped(true)
        end
        if e == "START_AUTOREPEAT_SPELL" then state.shooting = true return end
        if e == "STOP_AUTOREPEAT_SPELL" then
            state.shooting = false
            return attackStopped(false)
        end
        if e == "PLAYER_REGEN_ENABLED" then
            readAttack()
            attackStopped(true)
            attackStopped(false)
            return S.Place()
        end
        if e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
            local unit, _, spellID = ...
            if plain(unit) == "player" then castStarted(spellID) end
            return
        end
        if e == "PLAYER_STARTED_MOVING" then state.moving = true return end
        if e == "PLAYER_STOPPED_MOVING" then state.moving = false return end
        if e == "WEAPON_SLOT_CHANGED" or e == "UNIT_ATTACK_SPEED" or e == "PLAYER_ENTERING_WORLD" then
            if e == "PLAYER_ENTERING_WORLD" then
                state.moving = readMoving()
                readAttack()
            end
            S.Layout()

            -- A weapon in or out changes the rows the group can show, so the room it takes.

            state.reachSig = nil
            return I.AuraRoom and I.AuraRoom()
        end
        S.Place()
    end

    -- == Layout ==

    -- Where the group hangs: under the row's right end (Player.RowGeometry), under the cast bar
    -- (its foot), else under the power bar or the health, on the same host; nil when the frame is
    -- not laid out. In the row it never follows a cast, and drops below the cast's texts only
    -- where it reaches under the cast. Under the row on a power bar on its own it hangs below the
    -- cast's whole room at its own width, its right end on the strip's. full places it under a fully revealed
    -- cast (S.Reach).
    local function anchor(full)
        local pf = I.Frame()
        local g = pf and pf.px
        if not g then return nil end
        local s = st()
        local gap = s["swing.gap"]
        local cast = I.cast
        local C = cast and cast.state.at
        if g.row and g.swing and not (C and C.onPower) then
            local r, y = g.swing, g.swing.y
            if C and C.row and C.top <= y and cast.state.shown and r.x < C.x + C.W then y = math.max(y, C.top + C.H + (C.band or 0)) end
            return { host = pf.frame, k = g.k, og = pf.origin, x = r.x, y = y + round(gap * g.k), W = r.W }
        end
        if g.row and C and C.onPower and C.top then
            local pg = pf.pg
            local y = cast.state.shown and C.top + C.H + (C.band or 0) or pg.P
            local W = math.max(1, round(s["swing.width"] * pg.k))
            return { host = C.host, k = pg.k, og = pg.og, x = pg.W - W, y = y + round(gap * pg.k), W = W }
        end
        local y, host = nil, nil
        if cast then y, host = cast.Foot(full) end
        if host then
            local P = cast.state.at
            return { host = host, k = P.k, og = P.og, y = y + round(gap * P.k), W = P.W }
        end
        local pg = pf.pg
        local onPower = cast and cast.state.at and cast.state.at.onPower
        if onPower then return { host = pf.powerHolder, k = pg.k, og = pg.og, y = pg.P + round(gap * pg.k), W = pg.W } end
        return { host = pf.frame, k = g.k, og = pf.origin, y = g.total + round(gap * g.k), W = g.W }
    end

    local function active(key, on)
        if not (state.movers and state.movers[key]) then return end
        Layout.Active(key, on)
        state.scaleWatches = state.scaleWatches or {}
        state.scaleWatches[key] = Layout.WatchScale(state.scaleWatches[key], key, on, S.Layout)
    end

    local function mover(key, frame, home, on)
        if not (live and o.mover) then return end
        state.movers = state.movers or {}
        if on and not state.movers[key] then
            state.movers[key] = true
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
            Layout.Mover(frame, key, "PenUltimate UI " .. key:gsub("^player%.", "player "), home)
        end
        active(key, on == true)
    end

    -- A lane laid out W x H px at k, attached or on its own, with or without a signature.
    -- Laid out again only when its size, place, settings or the sample changed: a swing that
    -- starts or lands only shows, hides or moves its lane.
    local function layLane(lane, W, H, k, attached, signature, own)
        local sig = table.concat({ I.Version(), W, H, k, attached and 1 or 0, signature and 1 or 0, own and 1 or 0,
            state.test and 1 or 0, state.layouts or 0, facts() }, ":")
        if lane.sig == sig then return end
        lane.sig = sig
        local s = st()
        local h = lane.h
        if lane.joined then
            lane.joined = false
            Render.LaneAway(lane.b.bar)
        end
        lane.W, lane.H, lane.k = W, H, k
        local p = h.prefix
        local hRef = own and s[p .. ".height"] or s["swing.height"]
        lane.Href = hRef * REF
        local reverse = not attached and ((own and s[p .. ".reverse"]) or (not own and s["swing.reverse"])) == true
        local icon = not attached and ((own and s[p .. ".showIcon"]) or (not own and s["swing.showIcon"])) == true
        handFill(lane)
        PT.LayBar(lane.b, s, { p = "swing", kind = "swing", W = W, H = H, k = k, Href = lane.Href, attached = attached,
            signature = signature, reverse = reverse, label = "swingLabel", time = "swingTime", icon = icon,
            labelOn = PS.TextOn(s, "swingLabel", own), timeOn = PS.TextOn(s, "swingTime", own) })
        if icon then Render.SetIcon(lane.b.icon, weaponIcon(h)) end
        if own then
            local size = s[p .. ".textSize"] or 0
            if size > 0 and lane.Href >= Style.TIMING.textMin then
                PT.PlaceText(lane.b, lane.b.label, s, "swingLabel", size * k, k, lane.b.iconLead)
                PT.PlaceText(lane.b, lane.b.time, s, "swingTime", size * k, k)
            end
            if s[p .. ".showName"] == false then lane.b.label:Hide() end
            if s[p .. ".showTime"] == false then lane.b.time:Hide() end
        end
        if lane.line then placeLine(lane, cueOn(lane) and lane.lineShare or nil) end
        PT.Motion(lane.b.bar, "swing", s["swing.motion"], "player", not live and class)
        paint(lane)
    end

    -- == The joined housing (Study 030 E2-C) ==

    -- Places a text of a joined lane: its font at px, by its alignment along the lane, its
    -- baseline base px under the lane's top, plus its offsets.
    local function placeJoinedText(lane, fs, key, px, base, k)
        local s, b = st(), lane.b
        Render.Font(fs, s[key .. ".font"], px, { outline = s[key .. ".outline"], shadow = s[key .. ".shadow"] == true })
        local align = s[key .. ".align"]
        local x = align == "RIGHT" and b.W or align == "CENTER" and round(b.W / 2) or 0
        x = x + round(s[key .. ".x"] * k)
        local top = base - round(s[key .. ".y"] * k) - Style.UNIT.ascent * px
        fs:ClearAllPoints()
        local point = align == "RIGHT" and "TOPRIGHT" or align == "CENTER" and "TOP" or "TOPLEFT"
        fs:SetPoint(point, b.layer, "TOPLEFT", Geometry.Px(b.frame, x), -Geometry.Px(b.frame, top))
        fs:SetJustifyH(align)
    end

    -- A text's size in px in the joined look: a hand on its own's text size, else the text's own
    -- size, else the study's 9 reference px.
    local function joinedTextPx(key, k, lane, own)
        local s = st()
        local mine = own and lane and s[lane.h.prefix .. ".textSize"] or 0
        if mine > 0 then return mine * k end
        local set = s[key .. ".size"]
        if set and set > 0 then return set * k end
        return W2.text * k / REF
    end

    -- A lane of a joined housing, W x H px at k, its texts' baselines base and timeBase px under
    -- its top. Laid out again only when its size, place, settings or the sample changed.
    local function layJoinedLane(lane, W, H, k, attached, base, timeBase, own)
        local sig = table.concat({ "joined", I.Version(), W, H, k, base, timeBase, attached and 1 or 0, own and 1 or 0,
            state.test and 1 or 0, state.layouts or 0, facts() }, ":")
        if lane.sig == sig then return end
        lane.sig = sig
        local s, b, p = st(), lane.b, lane.h.prefix
        lane.joined, lane.own = true, own == true
        lane.W, lane.H, lane.k, lane.Href = W, H, k, H * REF / k
        b.W, b.H, b.attached, b.signature = W, H, attached == true, false
        b.frame:SetSize(Geometry.Px(b.frame, W), Geometry.Px(b.frame, H))
        Render.Execute(b.view, {})
        b.icon:Hide()
        b.iconLead = 0
        local labelOn = PS.TextOn(s, "swingLabel", own) and not (own and s[p .. ".showName"] == false)
        local timeOn = PS.TextOn(s, "swingTime", own) and not (own and s[p .. ".showTime"] == false)
        if labelOn then placeJoinedText(lane, b.label, "swingLabel", joinedTextPx("swingLabel", k, lane, own), base, k) end
        if timeOn then placeJoinedText(lane, b.time, "swingTime", joinedTextPx("swingTime", k, lane, own), timeBase, k) end
        b.label:SetShown(labelOn)
        b.time:SetShown(timeOn)

        -- Daylight UI's bar animation follows the status bar's own fill, which this lane keeps
        -- clear, so the joined lane runs none.

        PT.Motion(b.bar, "swing", "none", "player", not live and class)
        paint(lane)
        if lane.line then placeLine(lane, cueOn(lane) and lane.lineShare or nil) end
    end

    -- The housing named key on parent: a frame holding the well (Render.Housing) and a view for
    -- the perimeter and the seam. Made on first use.
    local function house(key, parent)
        S.houses = S.houses or {}
        local o = S.houses[key]
        if not o then
            local f = CreateFrame("Frame", nil, parent)
            f:EnableMouse(false)
            o = { frame = f, h = Render.Housing(f, { id = I.key .. ":swing:well:" .. key }) }
            o.edge = Render.NewView(f, { id = I.key .. ":swing:edge:" .. key })
            S.houses[key] = o
        end
        if o.frame:GetParent() ~= parent then o.frame:SetParent(parent) end
        return o
    end

    -- Puts a housing away: no well, no strokes, hidden.
    local function houseAway(o)
        if not o.on then return end
        o.on, o.edgeKey, o.sig = false, nil, nil
        Render.HousingAway(o.h)
        Render.Execute(o.edge, {})
        o.frame:Hide()
    end

    -- A housing's measures for lanes (the main hand first) W px wide at k px a unit: its stroke,
    -- inset, icon, the hands' widths and thicknesses, its size and the row's height with the
    -- texts under it. layHouse draws by them; S.Reach counts the rows by them.
    local function measure(lanes, W, k, split, own)
        local s = st()
        local kr = k / REF
        local edgeOn = s["swingEdge.on"] ~= false and s["swingEdge.size"] > 0 and s["swingEdge.alpha"] > 0
        local stroke = edgeOn and s["swingEdge.size"] * kr or 0
        local pad = math.ceil(stroke / 2)
        local e = math.max(1, round(W2.inset * kr))

        -- A hand on its own with its icon on draws it outside the housing at its own size (D15).
        -- The housing keeps its whole width.

        local iconOn = own and s[lanes[1].h.prefix .. ".showIcon"] == true
        local iconSide = iconOn and math.max(1, round(s[lanes[1].h.prefix .. ".iconSize"] * k)) or 0
        local inner = math.max(1, W - 2 * pad - 2 * e)

        -- The gap draws as set; each hand keeps at least a px, so a wide gap runs the pair past
        -- the housing (D14).

        local gap = split and math.max(0, round(s["swing.splitGap"] * k)) or 0
        local share = s["swing.share"] / 100

        -- The pair's widths after the gap: the main hand's share and the rest. Both hands take
        -- them; one hand keeping its share takes its own rectangle of the pair, the other hand's
        -- part left undrawn; one hand expanded takes the whole width.

        local pairW = {}
        if split then
            pairW[1] = math.max(1, math.min(inner - gap - 1, round((inner - gap) * share)))
            pairW[2] = math.max(1, inner - gap - pairW[1])
        end
        local widths, shift, partner = {}, 0, nil
        if #lanes == 2 then
            widths[1], widths[2] = pairW[1], pairW[2]
        elseif split then
            local isOff = lanes[1].h.key == "off"
            widths[1] = isOff and pairW[2] or pairW[1]
            shift = isOff and pairW[1] + gap or 0
            partner = isOff and S.lanes.main or S.lanes.off
        else
            widths[1] = inner
        end
        local used = widths[1] + (widths[2] and gap + widths[2] or 0)
        local ths, maxH = {}, 1
        for i, lane in ipairs(lanes) do
            ths[i] = math.max(1, round(s[lane.h.prefix .. ".thickness"] * k))
            maxH = math.max(maxH, ths[i])
        end

        -- The missing hand's thickness still sets the pair's height, so the lane sits where it
        -- sits in dual wield.

        if partner then maxH = math.max(maxH, math.max(1, round(s[partner.h.prefix .. ".thickness"] * k))) end
        local HW, HH = used + 2 * e, maxH + 2 * e
        local startX = shift
        local textPx = math.max(joinedTextPx("swingLabel", k, lanes[1], own), joinedTextPx("swingTime", k, lanes[1], own))
        local drop = round(W2.textDrop * kr)
        local labelOn = PS.TextOn(s, "swingLabel", own)
        local textOn = labelOn or PS.TextOn(s, "swingTime", own)
        local tall = HH + 2 * pad
        if textOn then
            local lowest = 0
            for i = 1, #lanes do
                if labelOn and widths[i] < round(W2.narrow * kr) then lowest = math.max(lowest, drop) end
            end
            tall = math.max(tall, pad + e + maxH + drop + lowest + math.ceil(W2.descent * textPx))
        end
        return { kr = kr, edgeOn = edgeOn, stroke = stroke, pad = pad, e = e, iconOn = iconOn, iconSide = iconSide,
            gap = gap, widths = widths, ths = ths, maxH = maxH, HW = HW, HH = HH, startX = startX, drop = drop,
            labelOn = labelOn, tall = tall }
    end

    -- Lays housing o at x0, y0 px of its parent holding lanes (the main hand first) W px wide at
    -- k px a unit, the whole perimeter inside that box. split keeps the hands apart: both
    -- hands, or one at its own share. Returns the height with the texts under the housing.
    local function layHouse(o, lanes, W, k, x0, y0, attached, split, own)

        -- Laid out again only when its inputs changed or a lane was laid or moved elsewhere.

        local parent = o.frame:GetParent()
        local sig = table.concat({ I.Version(), W, k, x0, y0, attached and 1 or 0, split and 1 or 0, own and 1 or 0,
            lanes[1].h.key, lanes[2] and lanes[2].h.key or "", state.test and 1 or 0, state.layouts or 0, facts(),
            Geometry.Px(o.frame, 1) }, ":")
        if o.on and o.sig == sig then
            local same = true
            for i, lane in ipairs(lanes) do
                if lane.sig ~= o.laneSigs[i] or lane.b.frame:GetParent() ~= parent then same = false end
            end
            if same then return o.tall end
        end
        local s = st()
        local m = measure(lanes, W, k, split, own)
        local kr, edgeOn, stroke, pad, e = m.kr, m.edgeOn, m.stroke, m.pad, m.e
        local iconOn, iconSide, gap, widths, ths, maxH = m.iconOn, m.iconSide, m.gap, m.widths, m.ths, m.maxH
        local HW, HH, startX = m.HW, m.HH, m.startX

        -- The housing: its well and angle, the cut no deeper than 5/14 of its height.

        local level = lanes[1].b.frame:GetFrameLevel() or 0
        o.frame:SetFrameLevel(level)
        o.frame:ClearAllPoints()
        o.frame:SetPoint("TOPLEFT", o.frame:GetParent(), "TOPLEFT", Geometry.Px(o.frame, x0 + startX + pad), -Geometry.Px(o.frame, y0 + pad))
        o.frame:SetSize(Geometry.Px(o.frame, HW), Geometry.Px(o.frame, HH))
        o.frame:Show()
        o.on = true
        local cut = math.min(s["swing.cut"] * k, HH * W2.cutShare)
        for _, lane in ipairs(lanes) do Render.LaneClip(o.h, lane.b.bar) end
        Render.HousingPaint(o.h, { w = HW, h = HH, scale = 1, cut = cut, side = "left",
            well = { color = s["swingWell.color"], alpha = s["swingWell.alpha"] } })
        Render.Raise(o.edge, nil, level + 6)

        -- The lanes, each centered on the housing's middle, and their texts under it.

        local drop = m.drop
        local x = e
        for i, lane in ipairs(lanes) do
            local w, th = widths[i], ths[i]
            local dy = math.floor((maxH - th) / 2)
            local base = maxH - dy + drop
            local timeBase = base + ((m.labelOn and w < round(W2.narrow * kr)) and drop or 0)
            if lane.b.frame:GetParent() ~= o.frame:GetParent() then lane.b.frame:SetParent(o.frame:GetParent()) end
            lane.b.frame:ClearAllPoints()
            lane.b.frame:SetPoint("TOPLEFT", o.frame:GetParent(), "TOPLEFT", Geometry.Px(o.frame, x0 + startX + pad + x),
                -Geometry.Px(o.frame, y0 + pad + e + dy))
            layJoinedLane(lane, w, th, k, attached, base, timeBase, own)
            lane.timeDrop = timeBase > base
            x = x + w + gap
        end
        if iconOn then
            local icon, p = lanes[1].b.icon, lanes[1].h.prefix
            local ix, iy = PS.IconAt(s[p .. ".iconAnchor"], I.Mirrored and I.Mirrored() == true,
                { l = x0 + startX, t = y0, w = HW + 2 * pad, h = HH + 2 * pad }, iconSide, e)
            ix = ix + round(s[p .. ".iconX"] * k)
            iy = iy - round(s[p .. ".iconY"] * k)
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", o.frame:GetParent(), "TOPLEFT", Geometry.Px(o.frame, ix), -Geometry.Px(o.frame, iy))
            icon:SetSize(Geometry.Px(o.frame, iconSide), Geometry.Px(o.frame, iconSide))
            Render.SetIcon(icon, weaponIcon(lanes[1].h))
            icon:Show()
        end

        -- The perimeter in each hand's pigment, split at the seam, and the seam itself.

        local id = o.edge.id
        local seamAt
        if #lanes == 2 then seamAt = e + widths[1] + math.floor(gap / 2) end
        local seamW = s["swingSeam.size"] > 0 and math.max(1, round(s["swingSeam.size"] * kr)) or 0
        local cm, co, cs = pigment(lanes[1]), pigment(lanes[2] or lanes[1]), s["swingSeam.color"]

        -- Built and drawn again only when its shape, alphas, colors or the size of a px change.

        local key = table.concat({ HW, HH, cut, stroke, tostring(seamAt), seamW, maxH, e, s["swingEdge.alpha"],
            s["swingSeam.alpha"], cm[1], cm[2], cm[3], co[1], co[2], co[3], cs[1], cs[2], cs[3],
            Geometry.Px(o.frame, 1) }, ":")
        if o.edgeKey ~= key then
            local list = Style.PanelContext({ swingEdgeMain = cm, swingEdgeOff = co, swingSeam = cs })
            if edgeOn then
                local left, right = Construct.SplitRing(HW, HH, cut, stroke, seamAt)
                for _, part in ipairs({ { "main", left, "swingEdgeMain" }, { "off", right, "swingEdgeOff" } }) do
                    for i, r in ipairs(part[2]) do
                        list[#list + 1] = { key = id .. ":" .. part[1] .. i, host = id, role = "body", layer = "ARTWORK",
                            sub = 2, x = r.x, y = r.y, w = r.w, h = r.h, alpha = r.a * s["swingEdge.alpha"],
                            tint = { a = part[3] } }
                    end
                end
            end
            if seamAt and seamW > 0 and s["swingSeam.alpha"] > 0 then
                list[#list + 1] = { key = id .. ":seam", host = id, role = "body", layer = "ARTWORK", sub = 1,
                    x = seamAt - math.floor(seamW / 2), y = e, w = seamW, h = maxH, alpha = s["swingSeam.alpha"],
                    tint = { a = "swingSeam" } }
            end
            o.list, o.edgeKey = list, key
            Render.Execute(o.edge, list)
        end

        -- The row's height: the housing with its stroke, and the texts' lowest baseline with
        -- room for descenders.

        local tall = m.tall
        o.W, o.H, o.cut, o.e, o.pad, o.seamAt, o.widths, o.tall = HW, HH, cut, e, pad, seamAt, widths, tall
        o.sig, o.laneSigs = sig, {}
        for i, lane in ipairs(lanes) do o.laneSigs[i] = lane.sig end
        return tall
    end

    -- == The reveal (timing-power 4.7; ledger 1.9bs item 1) ==

    -- Whether the group opens and closes with the Unfolding Reveal now: attached, on the live
    -- frame, outside the sample, with the reveal and Daylight UI's motion on.
    local function revealing(attached)
        return live and attached and not state.test and st()["swing.reveal"] ~= false and Daylight.MotionOn()
    end

    -- Whether timers on movers of their own fade in and out now, as any other frame does.
    local function fading() return live and not state.test and ns.Passage.Moves() end

    -- Shows a timer on its own mover or hides it. gone runs once it has faded out.
    local function stood(f, shown, gone)
        if fading() then return ns.Passage.Frame(f, shown, gone) end
        ns.Passage.End(f)
        f:SetShown(shown)
        if gone and not shown then gone() end
    end

    -- Sizes the group's clip to the rows the reveal shows now, from its top down to the moving
    -- foot (Construct.CastVisible over the group's height), and shows it while any row shows.
    local function fold()
        local tall = state.tall or 1
        local h, shown = tall, state.on == true and (state.rows or 0) > 0
        if state.free then
            holder:SetHeight(Geometry.Px(holder, math.max(h, 0.01)))
            return stood(holder, shown and not state.closing, state.closing and S.Place or nil)
        end
        ns.Passage.End(holder)
        if state.reveal < 1 then
            h = Construct.CastVisible({ health = { t = 0, b = 0 }, cast = { t = 0, b = tall } }, Construct.Ease(state.reveal))
            shown = shown and h > 0
        end
        holder:SetHeight(Geometry.Px(holder, math.max(h, 0.01)))
        holder:SetShown(shown)
    end

    local function step(_, dt)
        state.reveal = Construct.Step(state.reveal, state.target, dt * 1000, PT.REVEAL_MS)
        fold()
        if state.reveal == state.target then
            revealer:SetScript("OnUpdate", nil)
            if state.target == 0 then S.Place() end
        end
    end

    -- Moves the reveal toward target (1 open, 0 closed) from where it is; at once when the group
    -- does not reveal. A call on the way never restarts it.
    local function toward(attached, target)
        state.target = target
        if not revealing(attached) then
            state.reveal = target
            revealer:SetScript("OnUpdate", nil)
        elseif state.reveal ~= target and revealer:GetScript("OnUpdate") ~= step then
            revealer:SetScript("OnUpdate", step)
        end
        fold()
    end

    -- Puts a preview's lane where the sample's swing is, once it was laid out again.
    local function stand(lane)
        if not lane.b.W or lane.stood == lane.sig then return end
        lane.stood = lane.sig
        local done, left = unpack(PS.SAMPLE[lane.h.key])
        local total = tonumber(left) / (1 - done)
        lane.b.bar:SetMinMaxValues(0, 1)
        lane.b.bar:SetValue(done)
        lane.b.time:SetText(PS.TextOn(st(), "swingTime", alone(lane)) and left or "")
        placeLine(lane, cueOn(lane) and 1 - PS.Windup(total, true) / total or nil)
    end

    -- Places the group and the lanes on their own: which lanes show, their rows and sizes, the
    -- group's signature when detached. Runs on every swing that starts or ends, and as the cast
    -- bar above reveals.
    function S.Place()
        if not holder then return end
        if not live then state.queuedId, state.queued = sampleQueued() end
        local s = st()
        local on = s["swing.on"] ~= false and (state.taken or not live)
        local attached = s["swing.attach"] ~= false
        local a = attached and anchor() or nil
        local k, W
        if attached then
            if not a then return end
            mover(PS.MOVER, holder, s.swingHome or Player.DEFAULTS.swingHome, false)
            if holder:GetParent() ~= (a.host:GetParent() or UIParent) then holder:SetParent(a.host:GetParent() or UIParent) end
            holder:SetScale(a.host:GetScale())
            holder:SetFrameStrata(a.host:GetFrameStrata())
            local pf = I.Frame()
            Player.HoldLevel(holder, a.host:GetFrameLevel() + (pf and a.host == pf.frame and Player.BODY_RISE or 0))
            holder:ClearAllPoints()
            holder:SetPoint("TOPLEFT", a.host, "TOPLEFT", Geometry.Px(a.host, (a.x or 0) - a.og.x), -Geometry.Px(a.host, a.y - a.og.y))
            k, W = a.k, a.W
        else
            mover(PS.MOVER, holder, s.swingHome or Player.DEFAULTS.swingHome, on and live)
            holder:SetFrameStrata(I.Frame().frame:GetFrameStrata())
            if not live then
                local pf = I.Frame()
                holder:ClearAllPoints()
                holder:SetPoint("TOPLEFT", pf.frame, "BOTTOMLEFT", 0, -Geometry.Px(pf.frame, 40))
                holder:SetScale(o.partScale and o.partScale(PS.MOVER) or 1)
            else
                holder:SetScale(Layout.MoverScale(PS.MOVER))
            end
            k = Layout.PxPerUnit() * Layout.Scale(holder)
            W = math.max(1, round(s["swing.width"] * k))
        end
        local H = math.max(1, round(s["swing.height"] * k))
        local gap, laneGap = round(s["swing.gap"] * k), round(s["swing.laneGap"] * k)
        if not attached then gap = round(s["swing.spacing"] * k) end

        -- The group's lanes: melee side by side when both hands swing, ranged on its own row.

        local main, off, ranged = S.lanes.main, S.lanes.off, S.lanes.ranged
        local grouped = {}
        for _, h in ipairs(PS.HANDS) do grouped[h.key] = on and not alone(S.lanes[h.key]) and usable(S.lanes[h.key]) end
        local dual = grouped.main and grouped.off
        local meleeUp = (grouped.main and wanted(main)) or (grouped.off and wanted(off))
        local rangedUp = grouped.ranged and wanted(ranged)
        local melee = {}
        if grouped.main then melee[#melee + 1] = main end
        if grouped.off then melee[#melee + 1] = off end
        local order = {}
        if meleeUp and #melee > 0 then order[#order + 1] = "melee" end
        if rangedUp then order[#order + 1] = "ranged" end

        -- A group closing with the reveal, or fading out on its own mover, keeps its rows laid out and
        -- shown until it is gone; its lanes' clocks stopped before it closed. The end places it again.

        local closing = on and #order == 0 and (revealing(attached) and state.reveal > 0
            or not attached and fading() and holder:IsVisible())
        state.free, state.closing = not attached, closing
        local joined = joinedLook()
        local housed = {}
        if not closing then
            local rows, y = 0, 0
            local up = not attached and s["swing.growUp"] == true
            local function row(lanes, key)
                if joined then
                    local o = house(key, holder)
                    housed[o] = true
                    local split = #lanes == 2 or s["swing.single"] == "split" and key == "melee"
                    local tall = layHouse(o, lanes, W, k, 0, y, attached, split, false)
                    for _, lane in ipairs(lanes) do lane.b.frame:SetShown(wanted(lane)) end
                    rows = rows + 1
                    y = y + tall + gap
                    return
                end
                -- The gap draws as set; each lane keeps at least a px, so a wide gap runs the pair
                -- past the timer's width (D14).

                local x, between = 0, math.max(0, laneGap)
                for i, lane in ipairs(lanes) do
                    if lane.b.frame:GetParent() ~= holder then lane.b.frame:SetParent(holder) end
                    local half = math.max(1, math.floor((W - between) / 2))
                    local w = #lanes == 1 and W or (i == 1 and half or math.max(1, W - half - between))
                    lane.b.frame:ClearAllPoints()
                    lane.b.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", Geometry.Px(holder, x), -Geometry.Px(holder, y))
                    layLane(lane, w, H, k, attached, false, false)
                    lane.b.frame:SetShown(wanted(lane))
                    x = x + w + between
                end
                rows = rows + 1
                y = y + H + gap
            end
            if up then order = { order[2], order[1] } end
            for _, which in ipairs(order) do
                if which == "melee" then row(melee, "melee") else row({ ranged }, "ranged") end
            end
            for _, h in ipairs(PS.HANDS) do
                local lane = S.lanes[h.key]
                if grouped[h.key] and not ((h.melee and meleeUp) or (not h.melee and rangedUp)) then
                    lane.b.frame:Hide()
                    if lane.start or lane.waiting then idle(lane) end
                end
                if not on or (not grouped[h.key] and not alone(lane)) then lane.b.frame:Hide() end
            end
            state.rows = rows
            state.tall = rows > 0 and (y - gap) or 1
            for _, o in pairs(S.houses or {}) do
                if not housed[o] and o.frame:GetParent() == holder then houseAway(o) end
            end
        end
        holder:SetWidth(Geometry.Px(holder, W))
        state.dual, state.W, state.k, state.on = dual, W, k, on
        toward(attached, (not closing and on and state.rows > 0) and 1 or 0)

        -- One signature for a detached group (5.1), on its top left; none while attached.

        local list = Style.PanelContext({ timingSignature = PT.Sourced(s, "swingSignature", Style.ClassColor(class())) })
        if not joined and not attached and state.rows > 0 and s["swingSignature.on"] ~= false then
            local run, _, paint_ = Construct.TimingSignature(W, s["swing.height"] * REF, k, 768, false, s["swingSignature.weight"])
            if s["swingSignature.reach"] ~= Construct.SIGNATURE.reach then
                paint_[1] = { x = 0, y = 0, w = round(W * s["swingSignature.reach"]), h = run.h }
            end
            for i, r in ipairs(paint_) do
                list[#list + 1] = { key = I.key .. ":swing:signature" .. i, host = I.key .. ":swing", role = "body",
                    layer = "ARTWORK", sub = 1, x = r.x, y = r.y, w = r.w, h = r.h, alpha = s["swingSignature.alpha"],
                    tint = { a = "timingSignature" } }
            end
        end
        state.groupList = list
        Render.Execute(view, list)

        -- Each hand on its own: its own pod, mover and signature. Off the live frame each stands under the
        -- last (over).

        local over = holder
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if alone(lane) and on and usable(lane) then
                if not lane.pod then
                    lane.pod = CreateFrame("Frame", live and ("PenUltimateUISwing" .. h.key) or nil, holder:GetParent() or UIParent)
                    lane.pod:SetSize(1, 1)
                    lane.pod:SetFrameLevel(lane.pod:GetFrameLevel() + Player.BODY_RISE)
                end
                local pod = lane.pod
                mover(h.mover, pod, s[h.prefix .. "Home"] or Player.DEFAULTS[h.prefix .. "Home"], live)
                if live then pod:SetScale(Layout.MoverScale(h.mover)) end
                if not live then
                    pod:SetScale(o.partScale and o.partScale(h.mover) or 1)
                    pod:ClearAllPoints()
                    pod:SetPoint("TOPLEFT", over, "BOTTOMLEFT", 0, -Geometry.Px(over, 8))
                    over = pod
                end
                local kk = Layout.PxPerUnit() * Layout.Scale(pod)
                local w, hh = math.max(1, round(s[h.prefix .. ".width"] * kk)), math.max(1, round(s[h.prefix .. ".height"] * kk))
                if joined then
                    hh = layHouse(house("pod:" .. h.key, pod), { lane }, w, kk, 0, 0, false, false, true)
                    pod:SetSize(Geometry.Px(pod, w), Geometry.Px(pod, hh))
                else
                    if S.houses and S.houses["pod:" .. h.key] then houseAway(S.houses["pod:" .. h.key]) end
                    pod:SetSize(Geometry.Px(pod, w), Geometry.Px(pod, hh))
                    if lane.b.frame:GetParent() ~= pod then lane.b.frame:SetParent(pod) end
                    lane.b.frame:ClearAllPoints()
                    lane.b.frame:SetPoint("TOPLEFT", pod, "TOPLEFT", 0, 0)
                    layLane(lane, w, hh, kk, false, true, true)
                end
                local shown = wanted(lane)
                if shown then lane.b.frame:Show() end
                stood(pod, shown, function() lane.b.frame:Hide() end)
            else
                if S.houses and S.houses["pod:" .. h.key] then houseAway(S.houses["pod:" .. h.key]) end
                if lane.pod then
                    ns.Passage.End(lane.pod)
                    lane.pod:Hide()
                    mover(h.mover, lane.pod, s[h.prefix .. "Home"] or Player.DEFAULTS[h.prefix .. "Home"], false)
                end
                if lane.b.frame:GetParent() ~= holder then lane.b.frame:SetParent(holder) end
            end
        end
        if not live then
            for _, h in ipairs(PS.HANDS) do stand(S.lanes[h.key]) end
        end
        rangeText()
    end

    -- Lays every lane out again (a weapon, the style, a start) and asks the client for reach.
    function S.Layout()
        build()
        state.layouts = (state.layouts or 0) + 1
        S.Place()
        if not live then return end
        checkRange()
        updateQueue()
    end

    -- == The sample (test mode, unlock, the Settings Preview) ==

    function S.Sample(on)
        if not holder then return end
        if not on then
            if not state.test then return end
            state.test = nil
            for _, h in ipairs(PS.HANDS) do idle(S.lanes[h.key]) end
            return S.Layout()
        end
        state.test = true
        S.Place()
        if not live then return end
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            local smp = PS.SAMPLE[h.key]
            -- Only the lanes S.Place laid out: a hand the player cannot use has no size.
            if lane.b.W then
                lane.driver:SetScript("OnUpdate", nil)
                lane.start, lane.held, lane.block, lane.waiting = nil, nil, nil, nil
                setStopWarn(lane, false)
                lane.b.bar:SetMinMaxValues(0, 1)
                lane.b.bar:SetValue(smp[1])
                lane.b.time:SetText(PS.TextOn(st(), "swingTime", alone(lane)) and smp[2] or "")
                placeLine(lane, cueOn(lane) and 1 - PS.Windup(3) / 3 or nil)
                paint(lane)
            end
        end
        rangeText()
    end

    local function previewing()
        return live and Daylight.Previewing(PS.MOVER)
    end

    -- == Lifecycle ==

    -- Each handle is kept as soon as it is made, so one that fails leaves the others to release.
    local function listen()
        if state.handles or not (ns.me and ns.me.On) then return end
        local hs = {}
        state.handles = hs
        hs[#hs + 1] = ns.me.On("TestModeChanged", function() S.Sample(previewing()) end)
        hs[#hs + 1] = ns.me.On("UnlockChanged", function() S.Sample(previewing()) end)
        hs[#hs + 1] = ns.me.On("StyleChanged", function() S.Layout() end)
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
            state.fadeOn = Daylight.RegisterFade({ key = PS.MOVER, scope = "PenUltimateUI", path = "instances." .. I.key .. ".swingFade",
                frames = function()
                    for i = 1, 4 do list[i] = nil end
                    if not state.taken then return list end
                    if holder and holder:IsShown() then list[#list + 1] = holder end
                    for _, h in ipairs(PS.HANDS) do
                        local pod = S.lanes[h.key] and S.lanes[h.key].pod
                        if pod and pod:IsShown() then list[#list + 1] = pod end
                    end
                    return list
                end, whole = true, float = false }, "UnitFrames.swing")
        end
        if not state.testPart and type(me.RegisterTestPart) == "function" then
            me.RegisterTestPart(PS.MOVER, "Player swing timer")
            state.testPart = true
        end
    end

    -- The timers on movers of their own: the group and each hand on its own.
    local function onOwn()
        local out = {}
        if not state.on then return out end
        if st()["swing.attach"] == false then out[1] = holder end
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if alone(lane) and lane.pod then out[#out + 1] = lane.pod end
        end
        return out
    end

    function S.Start()
        build()
        if state.started then return S.Layout() end
        state.started = true
        if live and PS.Supported() then
            state.taken = Daylight.Take("swing", function()
                state.taken = false
                S.Halt()
            end) == true
            if state.taken then
                for _, e in ipairs(PS.EVENTS) do Daylight.Guarded(events.RegisterEvent, events, e) end
                Daylight.Guarded(events.RegisterUnitEvent, events, "UNIT_ATTACK_SPEED", "player")
                Daylight.Guarded(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_START", "player")
                Daylight.Guarded(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_CHANNEL_START", "player")
                state.moving = readMoving()
                readAttack()
                listen()
                registerFade()
                Daylight.Personal.Follow("swing", onOwn)
            end
        end
        S.Layout()
        if not live or previewing() then S.Sample(true) end
    end

    -- Stops drawing and listening, every lane's clock and the range poll; the stand-in stays.
    function S.Halt()
        if not holder then return end
        events:UnregisterAllEvents()
        unlisten()
        if live then Daylight.Personal.Leave("swing") end
        state.test = nil
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            idle(lane)
            if lane.ranger then lane.ranger:SetScript("OnUpdate", nil) end
            lane.b.frame:Hide()
            if lane.pod then
                ns.Passage.End(lane.pod)
                lane.pod:Hide()
            end
            if live then active(h.mover, false) end
        end
        local SW = rawget(_G, "C_SwingTimer")
        if SW and state.taken then
            for _, h in ipairs(PS.HANDS) do Daylight.Guarded(SW.EnableRangeCheck, swingType(h), false) end
        end
        revealer:SetScript("OnUpdate", nil)
        state.reveal, state.target, state.rows = 0, 0, 0
        for _, o in pairs(S.houses or {}) do houseAway(o) end
        ns.Passage.End(holder)
        holder:Hide()
        if live then active(PS.MOVER, false) end
    end

    function S.Stop_()
        Daylight.Run(S.Halt)
        if live then Daylight.Give("swing") end
        state.taken, state.started = false, false
    end

    function S.Redraw(key)
        if not holder then return end
        S.Place()
        if not live then return end
        if key == "swing.queue" then updateQueue() end
        if key == "swing.on" or key == "swing.main" or key == "swing.off" or key == "swing.ranged" then checkRange() end
        if state.test then S.Sample(true) end
    end

    function S.ResetPosition()
        if not live then return end
        if I.Frame() then
            for key in pairs(state.movers or {}) do Daylight.Mover.ResetPosition(Layout.MoverKey(key)) end
            return
        end

        -- No frame yet: the spots saved for the group and each hand.

        Daylight.Mover.ResetPosition(Layout.MoverKey(PS.MOVER))
        for _, h in ipairs(PS.HANDS) do Daylight.Mover.ResetPosition(Layout.MoverKey(h.mover)) end
    end

    function S.Taken() return state.taken end

    -- Shows the group and the hands on their own again as the last placing left them, after
    -- their parent hid its children (the Settings window's world, Workspace.Layout). Parts
    -- already shown cost nothing.
    function S.Shown()
        if not holder then return end
        local stale = state.on == true and (state.rows or 0) > 0 and state.reveal > 0 and not holder:IsShown()
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if lane.pod and not lane.pod:IsShown() and alone(lane) and wanted(lane) then stale = true end
        end
        if stale then S.Place() end
    end

    -- A preview's class or Daylight UI's style changed (WorkspacePreview.ClassStamp): its next layout paints every
    -- lane again. A live one hears both itself.
    local function restyle()
        local stamp = not live and ns.WorkspacePreview and ns.WorkspacePreview.ClassStamp()
        if state.stamp == stamp then return end
        state.stamp, state.sig, state.layouts = stamp, nil, (state.layouts or 0) + 1
    end

    -- The frame's layout reaches the lanes only when a setting, the frame's geometry or a preview's queued
    -- attack changed.
    local function layout()
        local sig = PT.Signature(I)
        if sig and not live and QUEUE_KEYS[ns.WorkspacePreview.LastEdit()] then sig = sig .. ns.WorkspacePreview.LastEdit() end
        if not sig or sig == state.sig then return end
        state.sig = sig
        build()
        S.Place()
    end
    -- How far under the frame's top the attached group reaches with every row it can show, in
    -- px; nil when it is off, on its own or hangs elsewhere. The aura rows below clear it. Kept
    -- until the frame's current layout signature (every swing setting counts in it), the cast's
    -- showing or a weapon changes.
    local function reach()
        local s = st()
        local pf = I.Frame()
        if not (holder and pf) or s["swing.on"] == false or s["swing.attach"] == false then return nil end
        local a = anchor(true)
        if not a or a.host ~= pf.frame then return nil end
        local melee, rows = {}, {}
        local ranged
        for _, h in ipairs(PS.HANDS) do
            local lane = S.lanes[h.key]
            if lane and not alone(lane) and usable(lane) then
                if h.melee then melee[#melee + 1] = lane else ranged = lane end
            end
        end
        if #melee > 0 then rows[#rows + 1] = melee end
        if ranged then rows[#rows + 1] = { ranged } end
        if #rows == 0 then return nil end
        local k, W = a.k, a.W
        local gap, H = round(s["swing.gap"] * k), math.max(1, round(s["swing.height"] * k))
        local tall = 0
        for i, lanes in ipairs(rows) do
            local t = H
            if joinedLook() then
                local split = #lanes == 2 or (s["swing.single"] == "split" and lanes[1].h.melee == true)
                t = measure(lanes, W, k, split, false).tall
            end
            tall = tall + t + (i > 1 and gap or 0)
        end
        return a.y + tall
    end

    function S.Reach()
        local shown = I.cast and I.cast.state.shown == true
        local sig = PT.Signature(I)
        if sig and state.reachSig == sig and state.reachShown == shown then return state.reach end
        state.reach, state.reachSig, state.reachShown = reach(), sig, shown
        return state.reach
    end

    return { Layout = layout, Colors = restyle, Shown = S.Shown, Start = S.Start, Stop = S.Stop_,
        Redraw = function(key) if Player.TIMING[key] == "swing" then S.Redraw(key) end end,
        ResetPosition = S.ResetPosition, Parts = function() end, Reach = S.Reach, swing = S }
end
