-- Study 042-A's secondary frames (docs/tasks/p2-secondary.yaml): the target of target and the
-- focus in B Compact Engraved, the pet in C Quiet Chromatic. Each is a unit factory description
-- whose look is built here from Style.SECONDARY: its recipe's defaults, the fill's hatch (a
-- D.material hook) and, for B, the name rail's places (D.railLayout).

local _, ns = ...
if not ns.ready then return end

local Player, Style, Daylight = ns.Player, ns.Style, ns.Daylight
local REF, S = Player.REF, Style.SECONDARY

local Secondary = {}
ns.Secondary = Secondary

local A = "appearance"
local SHARE = { lo = 0, hi = 1 }

-- The fill's hatch: its color, opacity and spacing in reference px. Opacity 0 draws none. And the
-- power value's gradient ends; untouched, they follow the body's pair (Player.TextPair).
Secondary.PROPS = {
    { A, "powerText", "powerText.from", Style.M028.classes.DRUID[1], "color" },
    { A, "powerText", "powerText.to", Style.M028.classes.DRUID[2], "color" },
    { A, "hatch", "hatch.color", S.hatch.color, "color" },
    { A, "hatch", "hatch.alpha", S.hatch.alpha, SHARE },
    { A, "hatch", "hatch.pitch", S.hatch.pitch, { lo = 2, hi = 24 } },
}

-- The name tag over the body's top left. It is fitted to the name and at least minW wide. The name
-- sits x in with its baseline base over the tag's bottom.
local R = S.rail
Secondary.RAIL = { minW = R.minW, inset = 0, ink = R.ink,
    level = { x = R.x, base = R.base }, divider = { x = 0, top = 0, bottom = 0 },
    name = { x = R.x, base = R.base, pad = R.pad } }

-- The name tag with the level's box before the name: the focus, whose level Daylight UI shows.
Secondary.LEVEL_RAIL = { minW = R.minW, inset = 0, ink = R.ink,
    level = { x = R.x, base = R.base }, divider = { x = 25, top = 0, bottom = R.h, size = 0 },
    name = { x = 31, base = R.base, pad = R.pad } }

-- The name rail's free room on a w reference px body with bevel cut, in reference px: the body
-- less its bevel, where the rail starts, and the rail's fixed parts (the name's x, its pad and
-- the rail's own bevel railCut).
function Secondary.RailRoom(w, cut, places, railCut)
    local chrome = ns.Construct.IdentityRailChrome({ k = 1, name = places.name, cut = railCut, height = 1 })
    return math.max(0, w - cut - chrome)
end

-- The default Maximum name width for store s: the room on its body as sized now, in whole px. A
-- value the player sets is drawn as set (D15).
local function roomOf(s, places)
    return math.floor(Secondary.RailRoom(s.w * REF, s["health.cut"], places, s["rail.cut"]) + 1e-6)
end

-- The texts inside the body: C's name at the start, the percent at the end. The name leaves the
-- percent's room and a gap of 4 px.
Secondary.TEXT = {
    name = { inset = S.name.inset, fraction = S.name.fraction, size = S.name.size, fit = true, gap = 4 },
    percent = { inset = S.value.inset, fraction = S.value.fraction, size = S.value.size, font = ns.Media.DISPLAY,
        outline = "THICKOUTLINE" },
    amount = Player.TEXT_V2.amount, powerText = Player.TEXT_V2.powerText,
}

-- The material hook: the hatch over the fill alone.
function Secondary.Material(r, st)
    r.accents = { fillOnly = true,
        hatch = { color = st["hatch.color"], alpha = st["hatch.alpha"], pitch = st["hatch.pitch"] } }
end

-- A recipe's defaults ("B" with the name tag, "C" with the name inside) for a w by h reference px
-- body. o.power and o.cast turn those lanes on.
function Secondary.Defaults(recipe, w, h, o)
    o = o or {}
    local size = Style.SecondaryValueSize(h)
    local P, lane = S.power, 12
    local d = {
        w = w / REF, h = h / REF, arrangement = "under", ["identity.kind"] = "none",
        ["border.damageFlash"] = false, ["border.healFlash"] = false,
        showPercent = true, percentSign = true, bigNumber = true, healthText = "percent", ["percent.size"] = size / REF,
        ["percent.align"] = "RIGHT",
        showName = true, nameLimitLen = 0, ["name.size"] = math.min(h * S.name.share, S.name.size) / REF, ["name.align"] = "LEFT",
        ["name.font"] = ns.Media.NAME, ["name.outline"] = "THICKOUTLINE",
        showLevel = false, showLeader = false, showPvP = false, showThreat = false,
        predictHeals = true, predictAbsorbs = true,
        showPower = o.power == true, ["cast.on"] = o.cast == true,
    }
    for name, v in pairs(Style.ComicSmall(h)) do d[(name == "cut" or name == "tail") and "health." .. name or name] = v end
    if recipe == "C" then
        d["rail.on"] = false
        d["rail.maxWidth"] = Secondary.RailRoom(w, d["health.cut"], Style.IDENTITY_RAIL, Style.IDENTITY_RAIL.cut)
    else
        d["rail.on"], d["rail.flip"], d["rail.height"], d["rail.cut"] = true, false, R.h, R.cut
        d["rail.maxWidth"] = Secondary.RailRoom(w, d["health.cut"], Secondary.RAIL, R.cut)
        d["rail.border.size"] = R.rim
        d["rail.level.on"], d["rail.divider.on"], d["rail.divider.size"] = false, false, 0
        d["rail.name.size"], d["rail.level.size"] = R.size, R.size - 1
        d["rail.name.font"], d["rail.level.font"] = S.font, S.font
    end

    -- The power lane's look on every recipe: a unit whose power Daylight UI shows (o.power, or
    -- its own showPower) draws it.

    d.powerHeight, d.gap, d.powerWidth = P.h / REF, P.gap / REF, (w - lane - 2) / REF
    d.showPowerText = false
    d["power.cut"], d["power.tail"], d["power.border.size"], d["power.tone.alpha"], d["power.shine.alpha"] = 2, 2, P.rim, 0, 0
    if o.cast then
        local C = S.cast
        d["castText.place"], d["cast.height"] = "inside", C.h / REF
        d["castBurst.size"], d["castShatter.size"] = C.burst, C.burst
        d["castSpell.size"], d["castTime.size"] = C.text / REF, C.text / REF
    end
    return d
end

-- == Daylight UI's own choices for the unit (docs/tasks/p2-secondary.yaml, settings-precedence) ==
--
-- Each followed key reads Daylight UI's UnitFrames "<unit>.<path>" while the PenUltimate UI store holds
-- none (the description's computed defaults); a value the player set here wins, false and 0
-- included. An unreadable setting gives the recipe's default. PenUltimate UI never writes them.

-- PenUltimate UI key -> Daylight UI's path under the unit.
Secondary.FOLLOW = { showPower = "showPower", showName = "showName", showPowerText = "showPowerText",
    healthText = "healthText", predictHeals = "predictHeals", predictAbsorbs = "predictAbsorbs",
    hideFullHealth = "hideFullHealth", hideFullPower = "hideFullPower", powerFormat = "powerFormat",
    powerPercentSign = "powerPercentSign", nameLimitLen = "nameLimitLen" }

-- Keys 042-A draws its own way (the value and its sign on every frame): they follow Daylight UI's
-- only while the player has set it away from Daylight UI's default (API.IsDefault false).
Secondary.FOLLOW_SET = { showPercent = "showPercent", percentSign = "percentSign" }

-- The values a followed key takes; any other gives the recipe's default.
local CHOICES = { healthText = Player.HEALTH_FORMATS, powerFormat = Player.POWER_FORMATS,
    ["castTime.format"] = { "left", "total" } }
local ALLOWED = {}
for key, list in pairs(CHOICES) do
    ALLOWED[key] = {}
    for _, v in ipairs(list) do ALLOWED[key][v] = true end
end

-- The computed defaults for unit following keys over the description's defaults d, and the full
-- path -> key map SettingChanged redraws by. Keys are Secondary.FOLLOW and extra (paths under the
-- unit), Secondary.FOLLOW_SET, and whole (whole UnitFrames paths, the focus's cast bar texts).
function Secondary.Follow(unit, d, extra, whole)
    local keys = {}
    for k, v in pairs(Secondary.FOLLOW) do keys[k] = unit .. "." .. v end
    for k, v in pairs(Secondary.FOLLOW_SET) do keys[k] = unit .. "." .. v end
    for k, v in pairs(extra or {}) do keys[k] = unit .. "." .. v end
    for k, v in pairs(whole or {}) do keys[k] = v end
    local computed, paths = {}, {}
    for key, full in pairs(keys) do
        local fallback = d[key]
        if type(fallback) == "nil" then fallback = Player.DEFAULTS[key] end
        local onlySet = Secondary.FOLLOW_SET[key] ~= nil

        -- Whether Daylight UI's value is its default, asked again only when the value changes
        -- (the store reads it on every health read).

        local seen, atDefault
        computed[key] = function()
            local v = Daylight.Setting("UnitFrames", full)
            if onlySet then
                if v ~= seen or atDefault == nil then
                    seen, atDefault = v, Daylight.IsDefault("UnitFrames", full) ~= false
                end
                if atDefault then return fallback end
            end
            if type(v) ~= type(fallback) then return fallback end
            if ALLOWED[key] and not ALLOWED[key][v] then return fallback end
            return v
        end
        paths[full] = key
    end

    -- The cast lane stands under the power lane while that shows.

    if d["cast.on"] then
        computed["cast.gap"] = function(s)
            local lane = s.showPower ~= false and s.gap + s.powerHeight or 0
            return lane + S.cast.gap / REF
        end
    end
    return computed, paths
end

-- The rail name's widest box follows the body's room. The name carries the in-body name's choices
-- until its own are set: its switch follows showName (stored, or Daylight UI's). o.carry also carries the stored name.* values a profile
-- saved before the rail (the target of target's 029-B ones): name.size in units, the rest as is.
local CARRY = { "alpha", "source", "custom", "from", "to", "font", "outline", "shadow" }

function Secondary.RailName(computed, d, o)
    computed["rail.maxWidth"] = function(t) return roomOf(t, Secondary.RAIL) end
    computed["rail.name.on"] = function(t) return t.showName ~= false end
    if not (o and o.carry) then return computed end
    computed["rail.name.size"] = function(t)
        local v = rawget(t, "name.size")
        if type(v) == "number" then return v * REF end
        return d["rail.name.size"]
    end
    for _, field in ipairs(CARRY) do
        local key = "rail.name." .. field
        computed[key] = function(t)
            local v = rawget(t, "name." .. field)
            if type(v) ~= "nil" then return v end
            v = d[key]
            if type(v) == "nil" then v = Player.DEFAULTS[key] end
            if type(v) == "table" then return { v[1], v[2], v[3] } end
            return v
        end
    end
    return computed
end

-- The level on the rail before the name, at Daylight UI's own switch, color and text size for unit (0 fits it to the rail).
-- Adds its keys to the computed defaults and follows of a body with defaults d; the switch and color are in
-- the unit's own Secondary.Follow. Returns the rail's places (D.railLayout).
function Secondary.RailLevel(unit, d, computed, follows)
    local LEVEL = Secondary.LEVEL_RAIL
    local size = unit .. ".levelTextSize"
    computed["rail.divider.on"] = function(s) return s["rail.level.on"] ~= false end
    computed["rail.divider.size"] = function(s) return s["rail.level.on"] ~= false and LEVEL.divider.size or 0 end
    computed["rail.level.size"] = function()
        local v = Daylight.Setting("UnitFrames", size)
        return type(v) == "number" and v > 0 and v * REF or d["rail.name.size"]
    end
    computed["rail.maxWidth"] = function(s) return roomOf(s, s["rail.level.on"] ~= false and LEVEL or Secondary.RAIL) end
    follows[size] = "rail.level.size"
    return setmetatable({ leveled = LEVEL }, { __index = Secondary.RAIL })
end

-- The end the fill grows from for unit: Daylight UI's own (its slant, "left" or "right", xor its
-- reverseFill; UnitFrames.lua 2240-2245). The bevel stays where 042-A draws it.
function Secondary.FillFrom(unit, slant)
    local path = unit .. ".reverseFill"
    return function()
        local reverse = Daylight.Setting("UnitFrames", path) == true
        return ((slant == "left") ~= reverse) and "right" or "left"
    end
end

-- == Follow global and Reset section (Links.lua) ==
--
-- Each page's Health, Rail, Text and Power sections: every key its tab of that name shows. The pet has no Rail tab.
do
    local Links = ns.Links
    local function with(keys, more)
        local all = {}
        for _, list in ipairs({ keys, more }) do
            for _, k in ipairs(list) do all[#all + 1] = k end
        end
        return all
    end
    local base = Links.SECTIONS[Player.KEY]
    local health = with(base.health, { "health.alpha", "hatch.color", "hatch.alpha", "hatch.pitch" })
    local power = with(base.power, { "showPower", "powerHeight", "gap", "power.source", "power.custom", "showPowerText",
        "powerText.source", "powerText.custom", "powerText.from", "powerText.to", "powerText.alpha", "powerText.size" })
    local text = { "showPercent", "percentSign", "showName" }
    for _, k in ipairs(base.text) do
        if k:find("^name%.") or k:find("^percent%.") then text[#text + 1] = k end
    end
    for _, id in ipairs({ "targettarget", "focus", "focustarget", "pet", "arena" }) do
        Links.Section(id, "health", health)
        Links.Section(id, "power", power)
        if id ~= "pet" then Links.Section(id, "rail", base.rail) end
        Links.Section(id, "text", id:find("target$") and with(text, { "caption.show", "caption.color", "caption.alpha", "caption.size" }) or text)
    end
end

-- == The focus's aggro (docs/tasks/p2-secondary.yaml, focus-aggro) ==

local AG = S.aggro
Secondary.AGGRO_PROPS = {
    { A, "aggro", "aggro.color", AG.color, "color" },
    { A, "aggro", "aggro.warn", AG.warn, "color" },
    { A, "aggro", "aggro.alpha", 1, SHARE },
    { A, "aggro", "aggro.size", AG.size, { lo = 0, hi = 8 } },
    { A, "aggro", "aggro.offset", AG.offset, { lo = 0, hi = 10 } },
}

-- The stroke for level ("aggro" or "warn") on frame f, parallel to the body's outline, its cut
-- on the side the body draws it.
function Secondary.Aggro(f, st, level)
    local m = f.material
    if not (m and m.w and f.aggro) then return end
    local box = { w = m.w, h = m.h, cut = (m.cut or 0) * m.scale, shape = f.health.material.shape, scale = m.scale,
        mirror = m.side == "right" }
    ns.GroupHeader.Aggro(f, st, box, level == "warn" and st["aggro.warn"] or st["aggro.color"])
end
