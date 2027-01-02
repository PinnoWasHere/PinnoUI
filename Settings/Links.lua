-- Global appearance and its links (docs/tasks/p3-settings-global.yaml; D13).
--
-- Global values live in instances.general, beside the General fonts. A module key that links to
-- a global key reads, in order:
--   1. its own stored value (false and 0 count),
--   2. the stored global value,
--   3. its own default, as before.
-- A global value is stored only when the player sets one, so nothing on screen moves until then.
-- Nothing is copied into a module's store: a global edit moves every key that follows it, and
-- a key with its own value keeps it.
--
-- A calibrated link keeps the module's own default even while a global value is stored (D13:
-- a module whose shipped value differs keeps it until the player changes it). "Use global" marks
-- such a key to follow (the store's globalFollow set); a marked key follows the global value,
-- stored or default. A key whose default depends on the look is calibrated in the looks where
-- that default differs from the global one.
--
-- Every stored value is checked before it is compared or used: a secret value, or a color with a
-- secret channel, reads as none. An operation the module refuses returns false and leaves the
-- key's value and mark as they were.

local _, ns = ...
if not ns.ready then return end

local Layout, Media, Style = ns.Layout, ns.Media, ns.Style

local Links = {}
ns.Links = Links

local secret = rawget(_G, "issecretvalue") or function() return false end

Links.STORE = Media.GENERAL_KEY
Links.FOLLOW_KEY = "globalFollow"

-- == Global keys ==

-- Each global key: its default (today's V2 Player value, so a new or existing player sees no
-- change), its kind and range, and its label. Ranges are the Player keys' own. follows names the
-- global color an unset one shows, and desc is its row's tooltip. choices are a list's words, and
-- list: they open as a dropdown. shows(): what its row shows while it is not set. needs = { key, value } the choice of another global key while which its row takes input. takes = g: a color
-- picked for global key g counts as its own, so what follows this key moves with g too. step is its slider's. palette: a color preset can
-- give it a value (Look/Palette.lua), which is its default then.

local SHARE = { lo = 0, hi = 1 }
Links.GLOBAL = {
    ["unit.bloom"] = { default = Style.MaterialDefault("bloom.alpha"), spec = SHARE, label = "Bloom opacity" },
    ["unit.texture"] = { default = Style.MaterialDefault("texture.kind"), spec = { "grain", "smooth" }, label = "Texture" },
    ["unit.healthWell"] = { default = Style.MaterialDefault("missing.color"), spec = "color", label = "Health background color" },
    ["unit.healthBorderOpacity"] = { default = Style.M028.border.alpha, spec = SHARE, label = "Health border opacity" },
    ["unit.healthBorderWidth"] = { default = Style.MaterialDefault("border.size"), spec = { lo = 0, hi = 8 },
        label = "Health border thickness (px)" },
    ["unit.healthShadowAlpha"] = { default = Style.MaterialDefault("shadow.alpha"), spec = SHARE,
        label = "Health shadow opacity" },
    ["unit.damageFlash"] = { default = Style.MaterialDefault("border.damageFlash"), spec = "switch", label = "Damage flash" },
    ["unit.healFlash"] = { default = Style.MaterialDefault("border.healFlash"), spec = "switch", label = "Healing flash" },
    ["unit.hitColor"] = { default = Style.MaterialDefault("border.hitColor"), spec = "color", label = "Hit flash color" },
    ["unit.healColor"] = { default = Style.MaterialDefault("border.healColor"), spec = "color", label = "Heal flash color" },
    ["unit.powerOpacity"] = { default = 1, spec = SHARE, label = "Power opacity" },
    ["unit.powerTrack"] = { default = Style.PowerDefault("missing.color", "C"), spec = "color", label = "Power background color" },
}

-- The Global appearance page's tabs that hold them: each tab's sections and their keys, in order.
Links.GLOBAL_TABS = {
    units = {
        { id = "health", title = "Health", keys = { "unit.bloom", "unit.texture", "unit.healthWell",
            "unit.healthBorderOpacity", "unit.healthBorderWidth", "unit.healthShadowAlpha", "unit.damageFlash",
            "unit.hitColor", "unit.healFlash", "unit.healColor" } },
        { id = "power", title = "Power", keys = { "unit.powerOpacity", "unit.powerTrack" } },
    },
    casts = {},
    text = {
        { id = "textBody", title = "Body text", fonts = { { "Font", "font" }, { "Window font", "windowTextFont" } }, keys = { "text.body", "text.color", "text.muted" } },
        { id = "textHeadings", title = "Headings", fonts = { { "Heading font", "headingFont" } }, keys = { "text.heading" } },
        { id = "textNumbers", title = "Names and numbers", fonts = { { "Numbers font", "numberFont" } },
            keys = { "text.name", "text.number", "text.value" } },
    },
    panels = {
        { id = "ground", title = "Background", keys = { "panel.ground", "panel.groundOpacity" } },
        { id = "border", title = "Border", keys = { "panel.borderSource", "panel.borderColor", "panel.borderOpacity",
            "panel.borderSize", "panel.keylineColor", "panel.keylineOpacity", "panel.keylineSize" } },
        { id = "tag", title = "Title tags and buttons", keys = { "panel.tag", "panel.tagColor", "panel.tagOpacity", "panel.tagText", "panel.slant" } },
        { id = "motion", title = "Button animations", keys = { "panel.buttonMotion" } },
        { id = "bars", title = "Meter bars", keys = { "panel.barEnd", "panel.barDots" } },
        { id = "shadow", title = "Shadow", keys = { "panel.shadowColor", "panel.shadowOpacity" } },
    },
    endings = {
        { id = "ending", title = "When a timer runs out", keys = { "ending.style", "ending.speed", "ending.size" } },
    },
    bursts = {
        { id = "burst", title = "Burst", keys = { "burst.lineColor", "burst.lineOpacity", "burst.lineSize", "burst.edgeColor", "burst.edgeOpacity",
            "burst.edgeSize" } },
        { id = "burstText", title = "Big lettering", keys = { "burst.textColor", "burst.textOpacity", "burst.textSize" } },
    },
}

-- == The shared text (059-J, Typography) ==
--
-- One size and one color for each kind of text. A size is in px as drawn at a scale of 1 on a 1440 px high
-- screen with Daylight UI's 0.64 UI scale: a setting in UI units takes it over Player.REF, one in reference px or
-- the panels' own px takes it as it is. The defaults are the identity rail's (name) and the meters' (the rest).

do
    local G, SIZE = Links.GLOBAL, { lo = 8, hi = 32 }
    local function size(name, default, label, desc)
        G["text." .. name] = { default = default, spec = SIZE, step = 0.5, label = label .. " (px)", desc = desc }
    end
    size("body", 16, "Body size", "Row text on the damage meters and the threat window. The minimap's data texts keep their own size until Use "
        .. "global on their page.")
    size("heading", Style.TYPE.title.size, "Heading size", "The titles of the damage meters and the threat window.")
    size("name", Style.IDENTITY_RAIL.name.size, "Name size", "Unit names, and the levels beside them.")
    size("number", 15, "Number size", "Numbers on the damage meters and the threat window. Health and power numbers, the experience bar's and the "
        .. "unread count keep their own size until Use global on their page.")
    G["text.color"] = { default = Style.COMIC.text, spec = "color", label = "Text color",
        desc = "Raid names, spell names on cast bars and the minimap's data texts. Names on a name rail and the text in window controls "
            .. "keep their own color until Use global on their page." }
    G["text.muted"] = { default = Style.METER_RAIL.label, spec = "color", label = "Muted text color",
        desc = "Dim labels, such as those of the damage meters' totals." }
    G["text.value"] = { default = Style.METER_RAIL.value, spec = "color", label = "Value color",
        desc = "The damage meters' totals. Health and power numbers, the experience bar's and the unread count keep their own color until Use global on their page." }
end

-- == The panels' global keys ==
--
-- The ground, border and shadow of the chat, the meters, the threat window, the experience bar, the
-- minimap and its strip, the tooltips and the shared window look. The defaults are the chat's and the
-- meters'. A thickness goes as far as every panel's own row does.

do
    local R, G = Style.WINDOW_RAIL, Links.GLOBAL
    G["panel.ground"] = { default = R.body.color, spec = "color", label = "Panel background color" }
    G["panel.groundOpacity"] = { default = R.body.alpha, spec = SHARE, label = "Panel background opacity" }
    G["panel.borderSource"] = { default = "custom", spec = { "class", "graphite", "custom" }, label = "Panel border color",
        choices = { { "class", "Class color" }, { "graphite", "Graphite" }, { "custom", "Custom" } } }
    G["panel.borderColor"] = { default = R.border.color, spec = "color", label = "Panel custom border color",
        needs = { "panel.borderSource", "custom" } }
    G["panel.borderOpacity"] = { default = R.border.alpha, spec = SHARE, label = "Panel border opacity" }
    G["panel.borderSize"] = { default = R.border.size, spec = { lo = 0, hi = 8 }, label = "Panel border thickness (px)" }
    local K, OUTER = Style.COMIC.keyline, "The line round the border of every panel, window, map and tooltip. A tooltip with round corners has none."
    G["panel.keylineColor"] = { default = K.color, spec = "color", label = "Panel outer line color", desc = OUTER }
    G["panel.keylineOpacity"] = { default = 1, spec = SHARE, label = "Panel outer line opacity", desc = OUTER }
    G["panel.keylineSize"] = { default = K.size, spec = { lo = 0, hi = 4 }, step = 0.25, label = "Panel outer line thickness (px)", desc = OUTER }
    local TAG = "The tag behind the title of a window and of the damage meters, behind the open chat tab and behind the map's zone name."
    G["panel.tag"] = { default = true, spec = "switch", label = "Title tags", desc = TAG }
    G["panel.tagColor"] = { default = Style.COMIC.gold, spec = "color", label = "Title tag color", desc = "The map's zone name keeps its own color, as its tag's.", needs = { "panel.tag", true } }
    G["panel.tagOpacity"] = { default = 1, spec = SHARE, label = "Title tag opacity", desc = TAG, needs = { "panel.tag", true } }
    G["panel.tagText"] = { default = Style.COMIC.ink, spec = "color", label = "Title tag text color", desc = TAG, needs = { "panel.tag", true } }
    G["panel.slant"] = { default = true, spec = "switch", label = "Slanted buttons", desc = "The word buttons in windows. Square buttons stay square." }
    G["panel.buttonMotion"] = { default = true, spec = "switch", label = "Comic button animations",
        desc = "How the buttons in windows light up and press, and the slash of light over a main one until you click it. Off, they move as Daylight UI's do." }
    local ENDS = "The damage meters' and the threat window's bars."
    G["panel.barEnd"] = { default = true, spec = "switch", label = "Slanted bar ends", desc = ENDS }
    G["panel.barDots"] = { default = Style.COMIC.barEnd.dots, spec = SHARE, label = "Bar dots opacity", desc = ENDS, needs = { "panel.barEnd", true } }
    G["panel.shadowColor"] = { default = R.shadow.color, spec = "color", label = "Panel shadow color" }
    G["panel.shadowOpacity"] = { default = R.shadow.alpha, spec = SHARE, label = "Panel shadow opacity" }
end

-- == How a thing that runs out goes (Look/Ending.lua) ==

do
    local G, WHERE = Links.GLOBAL, "How a totem's timer goes when the totem does."
    G["ending.style"] = { default = "quick", spec = { "quick", "burst", "deflate" }, label = "Style", desc = WHERE,
        choices = { { "quick", "Quick pop" }, { "burst", "Burst" }, { "deflate", "Deflate" } } }
    G["ending.speed"] = { default = 1, spec = { lo = 0.5, hi = 2 }, step = 0.05, label = "Speed", desc = WHERE }
    G["ending.size"] = { default = 1, spec = { lo = 0.5, hi = 1.5 }, step = 0.05, label = "Size", desc = "How far the pop reaches. The timer keeps its own size." }
end

-- == Bursts and the line round big lettering (Look/Burst.lua) ==

do
    local G, SIZE, C = Links.GLOBAL, { lo = 0, hi = 2 }, Style.COMIC
    local BURST = "The burst behind a level, on the level up and pull timer banners and in windows."
    local WORDS = "The line round the number on a burst, the death banner's words and the AFK clock."
    local function line(name, color, label, desc)
        G["burst." .. name .. "Color"] = { default = color, spec = "color", label = label .. " color", desc = desc }
        G["burst." .. name .. "Opacity"] = { default = 1, spec = SHARE, label = label .. " opacity", desc = desc }
        G["burst." .. name .. "Size"] = { default = 1, spec = SIZE, step = 0.05, label = label .. " thickness", desc = desc }
    end
    line("line", C.ink, "Burst line", BURST)
    line("edge", C.white, "Burst outer line", BURST)
    line("text", C.ink, "Lettering line", WORDS)
end

-- == The cast bars' global keys ==
--
-- Every color, opacity and size of the Ivory Pulse look that the Player's, Target's, Focus's and
-- Party's cast bars all have. A cast bar's shape, place, texture and switches are its own.
--
-- CAST is the links of a bar with every key, by module key. A color whose module key has a
-- source beside it also sets that source (to), so the color shows: once "Rim color" is picked, a
-- bar that follows it draws its rim in it, in place of the cast's own color.

local CAST = {}
do
    local CA = Style.CAST
    local CUSTOM = function() return "custom" end
    local SIZE8, SOFT, OFFSET = { lo = 0, hi = 8 }, { lo = 0, hi = 20 }, { lo = -20, hi = 20 }
    local section

    local function open(id, title)
        section = { id = id, title = title, keys = {} }
        table.insert(Links.GLOBAL_TABS.casts, section)
    end

    local function global(name, k, default, spec, label, more)
        local g = { default = default, spec = spec, label = label }
        for field, v in pairs(more or {}) do g[field] = v end
        Links.GLOBAL[name] = g
        table.insert(section.keys, name)
        CAST[k] = name
    end

    -- A color with a source. from: its default, or the global color of the cast that the layer takes,
    -- which its swatch shows until it is picked.

    local function sourced(name, k, from, label, desc)
        local g = Links.GLOBAL[from]
        global(name, k .. ".custom", g and g.default or from, "color", label, { follows = g and from, desc = desc })
        CAST[k .. ".source"] = { global = name, to = CUSTOM, color = k .. ".custom", shows = "custom" }
    end

    -- rim: the state's own, drawn once it is picked (PlayerTiming.IvoryState).

    local function state(name, group, label, colors, rim)
        for i, part in ipairs({ "Start", "Middle", "End" }) do
            global("cast." .. name .. part, group .. ".color" .. i, colors[i], "color", label .. " " .. part:lower())
        end
        if rim then
            global("cast." .. name .. "Rim", group .. ".rim", rim, "color", label .. " rim",
                { desc = "The rim of a cast in this state. Until you pick it, the rim has the Cast rim color. A Cast rim color you picked comes first." })
        end
    end

    local function layer(name, k, label, alpha, size, sizeSpec, sizeLabel)
        global("cast." .. name .. "Opacity", k .. ".alpha", alpha, SHARE, label .. " opacity")
        if size then
            global("cast." .. name .. "Size", k .. ".size", size, sizeSpec, label .. " " .. (sizeLabel or "size") .. " (px)")
        end
    end

    open("castFill", "Fill and track")
    state("fill", "castNormal", "Cast", CA.states.normal)
    global("cast.fillOpacity", "castFace.alpha", 1, SHARE, "Cast fill opacity")
    global("cast.track", "castWell.color", CA.well, "color", "Cast track color")
    global("cast.trackOpacity", "castWell.alpha", 1, SHARE, "Cast track opacity")

    -- One color over the whole fill gives way to the three.

    CAST["castFill.source"] = { global = "cast.fillStart", to = function() return "class" end }

    -- Text sizes are in UI units, 1.2 reference px each.

    local TEXT = { lo = 5, hi = 40 }
    open("castText", "Texts")
    global("cast.spellColor", "castSpell.custom", CA.text.ink, "color", "Spell name color",
        { takes = "text.color", desc = "Until you pick it, a Text color picked on Fonts colors the spell names too." })
    CAST["castSpell.source"] = { global = "cast.spellColor", to = CUSTOM, color = "castSpell.custom", shows = "custom" }
    layer("spell", "castSpell", "Spell name", 1)
    global("cast.spellSize", "castSpell.size", CA.text.label / 1.2, TEXT, "Spell name size")
    sourced("cast.timeColor", "castTime", CA.text.ink, "Cast time color", "One color for the time on every cast bar.")
    CAST["castTime.stateInk"] = { global = "cast.timeColor", to = function() return false end, color = "castTime.custom", shows = false }
    layer("time", "castTime", "Cast time", 1)
    global("cast.timeSize", "castTime.size", CA.text.time / 1.2, TEXT, "Cast time size")

    open("castStates", "States")
    state("channel", "castChannel", "Channel", CA.states.channel)
    state("protected", "castProtected", "Can't interrupt", CA.states.protected, CA.rim.protected)
    state("interrupted", "castInterrupted", "Interrupted", CA.states.interrupted, CA.rim.interrupted)
    state("completed", "castCompleted", "Completed", CA.states.completed)

    open("castEdges", "Rim, bloom and shadow")
    sourced("cast.rimColor", "castRim", CA.border.color, "Cast rim color", "One rim color in every state.")
    layer("rim", "castRim", "Cast rim", CA.border.alpha, CA.border.size, SIZE8)
    sourced("cast.bloomColor", "castBloom", "cast.fillMiddle", "Cast bloom color",
        "One bloom color in every state. Until you pick it, the bloom takes the cast's own color.")
    layer("bloom", "castBloom", "Cast bloom", CA.bloom.alpha)
    global("cast.bloomSoftness", "castBloom.softness", CA.bloom.sigma, SOFT, "Cast bloom softness (px)")
    global("cast.bloomSpread", "castBloom.spread", CA.bloom.spread, SOFT, "Cast bloom spread (px)")
    global("cast.shadowColor", "castShadow.color", CA.shadow.color, "color", "Cast shadow color")
    layer("shadow", "castShadow", "Cast shadow", CA.shadow.alpha)
    global("cast.shadowSoftness", "castShadow.softness", CA.shadow.sigma, SOFT, "Cast shadow softness (px)")
    global("cast.shadowSpread", "castShadow.spread", CA.shadow.spread, SOFT, "Cast shadow spread (px)")
    global("cast.shadowX", "castShadow.x", 0, OFFSET, "Cast shadow X (px)")
    global("cast.shadowY", "castShadow.y", -CA.shadow.y, OFFSET, "Cast shadow Y (px)")

    open("castLead", "Leading glow and edge")
    sourced("cast.glowColor", "castGlow", "cast.fillEnd", "Glow color",
        "One glow color in every state. Until you pick it, the glow takes the color of the cast's end.")
    layer("glow", "castGlow", "Glow", CA.lead.glowAlpha, CA.lead.glow, { lo = 0, hi = 60 })
    sourced("cast.edgeColor", "castEdge", CA.lead.color, "Edge color", "One edge color in every state.")
    layer("edge", "castEdge", "Edge", CA.lead.edgeAlpha, CA.lead.edge, SIZE8)

    open("castMarks", "Ticks, diagonal lines and crack")
    for _, m in ipairs({ { "tick", "castTicks", "Tick", CA.ticks, CA.ticks.width, SIZE8 },
        { "hatch", "castHatch", "Diagonal line", CA.hatch, CA.hatch.pitch, { lo = 0, hi = 30 }, "spacing" },
        { "fault", "castFault", "Crack", CA.fault, CA.fault.width, SIZE8 } }) do
        global("cast." .. m[1] .. "Color", m[2] .. ".color", m[4].color, "color", m[3] .. " color")
        layer(m[1], m[2], m[3], m[4].alpha, m[5], m[6], m[7])
    end
end

-- == The color presets and what each sets (Look/Palette.lua) ==

do
    local G, P = Links.GLOBAL, Style.PRESET
    local colors, accents, first = {}, {}, {}
    for i, p in ipairs(Style.PRESETS) do first[i] = { p[1], p[2] } end
    G["color.preset"] = { default = Style.PRESETS[1][1], label = "Preset", choices = first, list = true, spec = {},
        desc = "Colors for everything PenUltimate UI draws. Picking one sets every color on this page. A color you changed on another page stays." }
    for i, c in ipairs(first) do G["color.preset"].spec[i] = c[1] end
    for _, p in ipairs(Style.SHADES) do
        G[p[1]] = { default = p.color, spec = "color", label = p[2], desc = p[3], palette = true }
        local list = Style.ACCENTS[p[1]] and accents or colors
        list[#list + 1] = p[1]
    end
    local FROM = { { "none", "Plain" }, { "class", "Class color" }, { "custom", "Custom" } }
    local function part(name, label, desc)
        G[name .. ".source"] = { default = "none", spec = { "none", "class", "custom" }, choices = FROM, label = label, desc = desc, palette = true }
        G[name .. ".color"] = { default = P.custom, spec = "color", label = label .. " custom color", desc = desc, needs = { name .. ".source", "custom" }, palette = true }
        G[name .. ".opacity"] = { default = 1, spec = SHARE, label = label .. " opacity", desc = desc, palette = true }
    end
    part("bar", "Title bars", "The top of every window, the chat, the meters and the quest list.")
    local DOTS = "The dots that grow toward the right end of a title bar."
    G["bar.dotsColor"] = { default = P.custom, spec = "color", label = "Title bar dots color", palette = true, shows = function() return ns.Palette.Dots() end,
        desc = DOTS .. " Until you pick it, they are a lighter shade of the bar." }
    G["bar.dots"] = { default = 1, spec = SHARE, label = "Title bar dots opacity", desc = DOTS, palette = true }
    part("box", "Box headers", "The header of each box inside a window.")
    local FOOT = "The band along the lower part of health, power, cast and meter bars."
    G["foot.color"] = { default = P.foot, spec = "color", label = "Bar strip color", desc = FOOT, palette = true }
    G["foot.opacity"] = { default = 0, spec = SHARE, label = "Bar strip opacity", desc = FOOT, palette = true }
    G["foot.size"] = { default = P.footSize, spec = SHARE, label = "Bar strip height", desc = FOOT, palette = true }
    Links.GLOBAL_TABS.colors = {
        { id = "colorPreset", title = "Color preset", keys = { "color.preset" } },
        { id = "colorGround", title = "Backgrounds and words", keys = colors },
        { id = "colorBar", title = "Title bars", keys = { "bar.source", "bar.color", "bar.opacity", "bar.dotsColor", "bar.dots" } },
        { id = "colorBox", title = "Box headers", keys = { "box.source", "box.color", "box.opacity" } },
        { id = "colorFoot", title = "Bar strip", keys = { "foot.color", "foot.opacity", "foot.size" } },
        { id = "colorAccent", title = "Accents", keys = accents },
    }
end

-- The global keys follow their default in the General store until set (touched-value storage). A default is a copy, so no change to a color of
-- Style's own reaches it.
for key, g in pairs(Links.GLOBAL) do
    if type(g.default) == "table" then g.default = { g.default[1], g.default[2], g.default[3] } end
    Media.GENERAL_DEFAULTS[key] = g.default
    Media.GENERAL_FOLLOW.inherits[key] = g.follows
    Media.GENERAL_FOLLOW.keys[#Media.GENERAL_FOLLOW.keys + 1] = key
end

-- The one global flash switch became Damage flash and Healing flash (D15 Q8; Layout schema 11).
Media.GENERAL_FOLLOW.split = { ["unit.hitFlash"] = { "unit.damageFlash", "unit.healFlash" } }

-- == Links ==

-- Whether t's look under key is look. A secret look is never compared: the key keeps its own default.
local function lookIs(t, key, look)
    local v = t[key]
    if secret(v) then return true end
    return v == look
end

-- A single unit's keys. An entry is the global key's name, or { global = name, calibrated = c, to = f }.
-- c is true, or a function of the store that says whether the key's own default differs from the
-- global default now (a default that depends on the look). f gives the key's value for a global
-- value, where the two are not the same (a source for its color, another unit). color and shows
-- mark the source of a color: the color's key, and the source's value that shows it. with names a
-- second global key f reads.
local UNIT = {
    ["bloom.alpha"] = "unit.bloom",
    ["texture.kind"] = "unit.texture",
    ["missing.color"] = "unit.healthWell",
    ["border.alpha"] = "unit.healthBorderOpacity",
    ["border.size"] = "unit.healthBorderWidth",
    ["shadow.alpha"] = "unit.healthShadowAlpha",
    ["border.damageFlash"] = "unit.damageFlash",
    ["border.hitColor"] = "unit.hitColor",
    ["border.healFlash"] = "unit.healFlash",
    ["border.healColor"] = "unit.healColor",

    -- The Porcelain stops draw at their own 90%. The nested druid mana keeps its own 90% too:
    -- it follows a global value only once the key is marked (Links.Follow).

    ["power.alpha"] = { global = "unit.powerOpacity", calibrated = function(t) return lookIs(t, "power.look", "porcelain") end },

    -- The global well is C's and Porcelain's. Each other look has its own.

    ["power.missing.color"] = { global = "unit.powerTrack", calibrated = function(t)
        local look = t["power.look"]
        return secret(look) or look ~= "C" and look ~= "porcelain"
    end },
}

-- A group tile's keys (Party, and Raid at each size). A tile draws no damage or healing flash and
-- no grain, so the flashes, their colors and Texture have no key here. Its diagonal stripes are a
-- layer of their own.
local TILE = {
    ["bloom.alpha"] = "unit.bloom",
    ["well.color"] = "unit.healthWell",
    ["rim.alpha"] = "unit.healthBorderOpacity",
    ["rim.size"] = { global = "unit.healthBorderWidth", calibrated = true },
    ["shadow.alpha"] = "unit.healthShadowAlpha",
    ["strip.fill.alpha"] = "unit.powerOpacity",
    ["strip.well.color"] = "unit.powerTrack",
}

-- A setting in UI units for a global size in px.
local function units(v) return v / ns.Player.REF end

-- map with text's color and its source linked to global. calibrated: the frame draws another color.
local function inked(map, text, global, calibrated)
    map[text .. ".custom"] = { global = global, calibrated = calibrated }
    map[text .. ".source"] = { global = global, calibrated = calibrated, to = function() return "custom" end,
        color = text .. ".custom", shows = "custom" }
end

-- A single unit's texts. rail: how the size of its name rail stands to the global one ("shared" where they are the
-- same, nil for a frame with no rail). more: its page has the health amount, the rail's level and the extra texts as
-- well. The bar texts have sizes and colors of their own, and a rail's name has its own ink. A level on the rail has
-- its difficulty's color, so only its size is linked.
local function unitText(rail, more)
    local map = { ["name.size"] = { global = "text.name", calibrated = true, to = units } }
    inked(map, "name", "text.color", true)
    for _, t in ipairs(more and { "percent", "powerText", "amount" } or { "percent", "powerText" }) do
        inked(map, t, "text.value", true)
        map[t .. ".size"] = { global = "text.number", calibrated = true, to = units }
    end
    if rail then
        inked(map, "rail.name", "text.color", true)
        map["rail.name.size"] = { global = "text.name", calibrated = rail == "own" or nil }
    end
    if more then
        map["rail.level.size"] = { global = "text.name", calibrated = true }
        for i = 1, 4 do
            inked(map, "t" .. i, "text.color", true)
            map["t" .. i .. ".size"] = { global = "text.body", calibrated = true, to = units }
        end
    end
    return map
end

-- A group tile's text on its health: its color, source and size, which are its own.
local function tileText(map, text, color, size)
    map[text .. ".color"] = { global = color, calibrated = true }
    map[text .. ".source"] = { global = color, calibrated = true, to = function() return "custom" end, color = text .. ".color",
        shows = "custom" }
    map[text .. ".size"] = { global = size, calibrated = true }
    return map
end

-- The global keys a frame that never flashes has no use for: the Target of Target is polled, and the
-- game sends it no hits or heals.
local FLASHES = { "border.damageFlash", "border.hitColor", "border.healFlash", "border.healColor" }

-- An entry's global key, calibration and conversion.
local function parts(e)
    if type(e) == "table" then return e.global, e.calibrated, e.to end
    return e, nil, nil
end

-- The links of base for a module whose own defaults differ from the global ones on keys: those are
-- calibrated (by calibrated, true when left out).
local function links(base, keys, calibrated)
    local map = {}
    for k, e in pairs(base) do map[k] = e end
    for _, k in ipairs(keys or {}) do
        local e = { global = base[k] }
        if type(base[k]) == "table" then
            for field, v in pairs(base[k]) do e[field] = v end
        end
        e.calibrated = calibrated or true
        map[k] = e
    end
    return map
end

-- map with more's links added.
local function with(map, more)
    for k, e in pairs(more) do map[k] = e end
    return map
end

-- A single unit's cast bar. The Porcelain look fits its texts to the bar and has inks of its own.
local function unitCast(own)
    local map = links(CAST, { "castSpell.size", "castTime.size", "castSpell.custom", "castSpell.source", "castTime.custom",
        "castTime.source", "castTime.stateInk" }, function(t) return lookIs(t, "cast.look", "porcelain") end)
    return links(map, own)
end

-- A party member's cast bar (Study 031): thinner lines, a tighter bloom and shadow, smaller texts and
-- one ink for both. Its texts have no source, and their sizes are in reference px.
local function partyCast()
    local map = links(CAST, { "castTime.custom", "castShadow.softness", "castShadow.y", "castBloom.softness", "castRim.size",
        "castGlow.size", "castEdge.size", "castTicks.size", "castFault.size", "castSpell.size", "castTime.size" })
    for _, k in ipairs({ "castFill.source", "castSpell.source", "castTime.source", "castTime.stateInk" }) do map[k] = nil end
    for _, k in ipairs({ "castSpell.size", "castTime.size" }) do
        map[k].to = function(v) return v * ns.Player.REF end
    end
    return map
end

-- The smaller frames have a thinner border and no flashes. still: the frame never flashes.
local function secondary(still)
    local map = links(UNIT, { "border.size", "border.damageFlash", "border.healFlash" })
    for _, k in ipairs(still and FLASHES or {}) do map[k] = nil end
    return map
end

-- A raid tile. Its name has the shared text color at a size of its own.
local function raid()
    local map = tileText(tileText(links(TILE), "name", "text.color", "text.name"), "percent", "text.value", "text.number")
    map["name.color"].calibrated, map["name.source"].calibrated = nil, nil
    return map
end

-- A party member's name and level on its rail, smaller than a single unit's, and its percent.
local function partyText()
    return tileText({
        ["rail.name.color"] = { global = "text.color", calibrated = true },
        ["rail.level.color"] = { global = "text.color", calibrated = true },
        ["rail.name.size"] = { global = "text.name", calibrated = true },
        ["rail.level.size"] = { global = "text.name", calibrated = true },
    }, "percent", "text.value", "text.number")
end

-- The rows and the title of the meters and the threat window. Thin Track and Full Row have smaller rows.
local function rowText()
    local function small(t) return not lookIs(t, "rowStyle", "chromatic") end
    return {
        textSize = { global = "text.body", calibrated = small },
        valueSize = { global = "text.number", calibrated = small },
        titleSize = "text.heading",
        ["title.color"] = { global = "text.color", calibrated = true },
    }
end

-- The meters' title, fight label, totals strip, readout and row number colors. The readout's large sizes are its own.
local function meterText()
    local map = rowText()
    map["fight.color"] = { global = "text.muted", calibrated = true }
    for _, part in ipairs({ "Label", "ShareLabel" }) do
        map["readout" .. part .. ".color"] = { global = "text.muted", calibrated = true }
    end
    for _, part in ipairs({ "Total", "Share" }) do
        map["readout" .. part .. ".color"] = { global = "text.value", calibrated = true }
    end
    map["value.color"] = { global = "text.value", calibrated = true }
    map["totalsLabel.color"] = "text.muted"
    map["totalsValue.color"] = "text.value"
    map["totalsValue.size"] = { global = "text.number", calibrated = true }
    map["totalsShare.size"] = { global = "text.number", calibrated = true }
    return map
end

-- The chat's unread count, in the class color. The chat's other texts are Daylight UI's settings.
local function unread()
    return {
        unreadSize = { global = "text.number", calibrated = true },
        unreadColor = { global = "text.value", calibrated = true },
        unreadSource = { global = "text.value", calibrated = true, to = function() return "custom" end, color = "unreadColor", shows = "custom" },
    }
end

-- A set of the nameplates' settings. A level has its difficulty's color, so only its size is linked.
-- The ground under the health is the unit frames', unless both sets have one the player picked.
local function plates()
    return {
        wellColor = { global = "unit.healthWell", calibrated = function() return ns.Plates.OwnWell() end },
        nameColor = { global = "text.color", calibrated = true },
        nameSize = { global = "text.name", calibrated = true },
        levelSize = { global = "text.name", calibrated = true },
    }
end

-- The druid form bars (042-B A), a unit frame's bars with a glow of their own, a harder shadow and one
-- thinner edge each.
local function druidBars()
    return {
        wellColor = "unit.powerTrack",
        fillAlpha = "unit.powerOpacity",
        edgeAlpha = "unit.healthBorderOpacity",
        edgeSize = { global = "unit.healthBorderWidth", calibrated = true },
        shadowAlpha = { global = "unit.healthShadowAlpha", calibrated = true },
        glowAlpha = { global = "unit.bloom", calibrated = true },
    }
end

-- The outlined body of the chat, the meters and the threat window (Style.WINDOW_RAIL_PROPS), its keys
-- under prefix.
local function rail(prefix)
    return {
        [prefix .. "body.color"] = "panel.ground",
        [prefix .. "body.alpha"] = "panel.groundOpacity",
        [prefix .. "border.source"] = { global = "panel.borderSource", color = prefix .. "border.color", shows = "custom" },
        [prefix .. "border.color"] = "panel.borderColor",
        [prefix .. "border.alpha"] = "panel.borderOpacity",
        [prefix .. "border.size"] = "panel.borderSize",
        [prefix .. "shadow.color"] = "panel.shadowColor",
        [prefix .. "shadow.alpha"] = "panel.shadowOpacity",
    }
end

-- The experience bar's border is thicker, its background is full and its shadow is its own. Material C has a
-- background and a border of its own.
local function xp()
    local function classic(t) return lookIs(t, "look", "classic") end
    local map = {
        trackColor = { global = "panel.ground", calibrated = classic },
        trackAlpha = { global = "panel.groundOpacity", calibrated = true },
        borderColor = { global = "panel.borderSource", calibrated = classic, color = "borderCustom", shows = "custom" },
        borderCustom = { global = "panel.borderColor", calibrated = classic },
        borderAlpha = { global = "panel.borderOpacity", calibrated = classic },
        borderSize = { global = "panel.borderSize", calibrated = true },
        shadowColor = { global = "panel.shadowColor", calibrated = true },
        shadowAlpha = { global = "panel.shadowOpacity", calibrated = true },
        tagSize = { global = "text.number", calibrated = true, to = units },
    }
    inked(map, "level", "text.color", true)
    inked(map, "percent", "text.value", true)
    inked(map, "tag", "text.value", true)
    return map
end

-- A border whose source is "class" or "custom" alone: Graphite is a custom color there.
local function border(source, color, alpha, size)
    return {
        [source] = { global = "panel.borderSource", to = function(v) return v == "class" and v or "custom" end,
            color = color, shows = "custom" },
        [color] = { global = "panel.borderColor", with = "panel.borderSource", to = function(v)
            if Links.Global("panel.borderSource") ~= "graphite" then return v end
            local c = Style.GRAPHITE
            return { c[1], c[2], c[3] }
        end },
        [alpha] = "panel.borderOpacity",
        [size] = "panel.borderSize",
    }
end

-- The map's border and its strip's. The strip has the background, full by default; each casts a shadow of its own.
local function minimap()
    local map = with(border("mapBorderColor", "mapBorderCustom", "mapBorderAlpha", "mapBorderSize"),
        border("stripBorderColor", "stripBorderCustom", "stripBorderAlpha", "stripBorderSize"))
    return with(map, {
        textColor = "text.color",
        textSize = "text.body",
        buttonColor = "text.color",
        wellColor = "panel.ground",
        wellAlpha = { global = "panel.groundOpacity", calibrated = true },
        shadowColor = "panel.shadowColor",
        shadowAlpha = "panel.shadowOpacity",
        stripShadowColor = "panel.shadowColor",
        stripShadowAlpha = "panel.shadowOpacity",
    })
end

-- The shared window look. Its background is fuller.
local function windows()
    return with(border("borderSource", "borderColor", "borderAlpha", "borderSize"), {
        controlTextColor = "text.color",
        bodyColor = "panel.ground",
        bodyAlpha = { global = "panel.groundOpacity", calibrated = true },
        keylineColor = "panel.keylineColor",
        keylineAlpha = "panel.keylineOpacity",
        keylineSize = "panel.keylineSize",
        dropColor = "panel.shadowColor",
        dropAlpha = "panel.shadowOpacity",
    })
end

-- Module key to global key, by store id. Every meter window is one id, "meter". druidBars, minimap, tooltips and
-- windows are module settings (Links.MODULES); the nameplates' two sets are read by Plates.Opt.
Links.MAP = {
    player = with(with(links(UNIT), unitCast()), unitText("shared", true)),
    target = with(with(links(UNIT), unitCast()), unitText("shared", true)),
    targettarget = with(with(secondary(true), unitText("own")), { ["caption.color"] = "text.muted" }),
    focustarget = with(with(secondary(true), unitText("own")), { ["caption.color"] = "text.muted" }),
    pet = with(secondary(), unitText()),
    focus = with(with(secondary(), unitCast({ "castSpell.size", "castTime.size" })), unitText("own")),
    arena = with(secondary(), unitText("own")),
    party = with(with(links(TILE), partyCast()), partyText()),
    raid10 = raid(), raid20 = raid(), raid = raid(),
    chat = with(rail("window."), unread()), meter = with(rail(""), meterText()), threat = with(rail(""), rowText()), xp = xp(),
    ["plates.target"] = plates(), ["plates.other"] = plates(),
    druidBars = druidBars(), minimap = minimap(), tooltips = border("borderSource", "borderColor", "borderAlpha", "borderSize"), windows = windows(),
}

-- == A color and its source ==
--
-- A color shows only while the source beside it says so, so the two act as one setting. A source
-- does not follow its global value while the store holds a color of its own, a pick of the color
-- stores the source with it (Links.Carried), and Use global on either clears both.

-- By store id: each source's color, and each color's sources with the value that shows it. A
-- source that shows at false is a switch, which turns off by itself once the other is stored.
local COLOR_OF, SOURCES, NONE = {}, {}, {}
for id, map in pairs(Links.MAP) do
    local colors, sources = {}, {}
    for k, e in pairs(map) do
        if type(e) == "table" and e.color then
            colors[k] = e.color
            sources[e.color] = sources[e.color] or {}
            table.insert(sources[e.color], { key = k, shows = e.shows })
        end
    end
    COLOR_OF[id], SOURCES[id] = colors, sources
end

-- A module's sections by store id, each a list of its keys: linked and local-only. Modules
-- register their own (Links.Section), under the global page's ids or "edges", the outline, bloom
-- and shadow a group page shows on a tab of their own, "cast", the cast bar's page, "rail", the name
-- rail's, "text", the texts', "ground", a panel's background, "icons", the map's buttons', or one of the data texts' own, which are
-- the minimap's settings on a page apart.
Links.SECTIONS = {}
local ORDER = { { id = "health", title = "Health" }, { id = "edges", title = "Edges" }, { id = "power", title = "Power" },
    { id = "rail", title = "Rail" }, { id = "text", title = "Text" },
    { id = "cast", title = "Cast bar" }, { id = "ground", title = "Background" }, { id = "border", title = "Border" },
    { id = "shadow", title = "Shadow" }, { id = "icons", title = "Button icons" }, { id = "stripText", title = "Text" },
    { id = "stripGround", title = "Background" }, { id = "stripBorder", title = "Border" }, { id = "stripShadow", title = "Shadow" } }

function Links.Section(id, section, keys)
    Links.SECTIONS[id] = Links.SECTIONS[id] or {}
    Links.SECTIONS[id][section] = keys
end

-- The titles of a list of sections ({ title }), as one phrase: "Health and Power".
function Links.Titles(list)
    local names = {}
    for i, sec in ipairs(list) do names[i] = sec.title end
    local last = table.remove(names)
    return #names > 0 and table.concat(names, ", ") .. " and " .. last or last or ""
end

-- Store id's sections in page order, each { id, title, keys }, and those of them holding a linked
-- key. only (optional) is the id of the one section wanted, or a list of ids.
function Links.Sections(id, only)
    local all, linked, wanted = {}, {}, nil
    if only ~= nil then
        wanted = {}
        for _, name in ipairs(type(only) == "table" and only or { only }) do wanted[name] = true end
    end
    for _, g in ipairs(ORDER) do
        local keys = Links.SECTIONS[id] and Links.SECTIONS[id][g.id]
        if keys and (wanted == nil or wanted[g.id]) then
            local sec, links = { id = g.id, title = g.title, keys = keys }, false
            for _, k in ipairs(keys) do links = links or Links.Of(id, k) ~= nil end
            all[#all + 1] = sec
            if links then linked[#linked + 1] = sec end
        end
    end
    return all, linked
end

-- When each store id's links apply (a function of the store), registered by its module. A store
-- id with none registered always applies.
Links.WHEN = {}

-- When an operation that removes a store's values (Use global, Follow global, Reset section) may
-- run, beside Links.WHEN, registered by its module. The Player draws its applied body, but a body
-- chosen in a fight is already the player's choice: its settings are never removed.
Links.EDIT = {}

-- How each store id repaints one of its keys after its global value changed (the module's
-- own redraw: paint now, protected layout after a fight), registered by its module. True once it
-- drew the key. With force it draws a key that does not follow, too.
Links.REDRAW = {}

-- The outer line has no setting of a panel's own but the windows'. These store ids draw the global one round
-- their border, the one of the key named here.
local KEYLINED = { chat = "window.border.size", meter = "border.size", threat = "border.size", minimap = "mapBorderSize",
    tooltips = "borderSize" }
local TAGGED = { chat = "window.border.size", meter = "border.size", threat = "border.size", windows = "borderSize",
    minimap = "mapBorderSize" }
local TAG = { ["panel.tag"] = true, ["panel.tagColor"] = true, ["panel.tagOpacity"] = true, ["panel.tagText"] = true }
local BUTTONS = { ["panel.slant"] = true }
for _, tab in ipairs(Links.GLOBAL_TABS.panels) do
    if tab.id == "motion" then for _, g in ipairs(tab.keys) do BUTTONS[g] = true end end
end
local BARS, BARRED = { ["panel.barEnd"] = true, ["panel.barDots"] = true }, { meter = "border.size", threat = "border.size" }
local KEYLINE = { ["panel.keylineColor"] = true, ["panel.keylineOpacity"] = true, ["panel.keylineSize"] = true }

local least = 0

-- Runs f(...) with the global outer line at least px wide where it shows. For a picture drawn at full size and then shown smaller: a line
-- under one pixel of the screen comes and goes with its place.
function Links.LineFrom(px, f, ...)
    local was = least
    least = px
    ns.Daylight.Run(f, ...)
    least = was
end

-- An outer line's px under LineFrom. One that is off stays off.
function Links.LineSize(px) return px > 0 and math.max(px, least) or px end

-- The global outer line, { color, alpha, size }, and the flat shadow, { color, alpha, size }, as Render.BoxPrint takes them.
-- share: the panel's Overall opacity.
function Links.Keyline(share)
    return { color = Links.Global("panel.keylineColor"), alpha = Links.Global("panel.keylineOpacity") * (share or 1),
        size = Links.LineSize(Links.Global("panel.keylineSize")) }
end

-- The title tags' look { color, alpha, text }, or nil while they are off.
function Links.TitleTag()
    local a = Links.Global("panel.tagOpacity")
    if not Links.Global("panel.tag") or a <= 0 then return nil end
    return { color = Links.Global("panel.tagColor"), alpha = a, text = Links.Global("panel.tagText") }
end

function Links.FlatShadow()
    return { color = Links.Global("panel.shadowColor"), alpha = Links.Global("panel.shadowOpacity"), size = Style.COMIC.drop.x }
end

-- The link of key k in store id: the global key's name, its calibration (nil, true or a
-- function of the store) and its conversion (nil or a function of the global value), or nil.
function Links.Of(id, k)
    local map = id and Links.MAP[id]
    local e = map and map[k]
    return parts(e)
end

-- Whether store id has any links.
function Links.Has(id) return id ~= nil and Links.MAP[id] ~= nil end

-- Whether t's links apply now (the module's own condition, a body for the units).
local function applies(id, t)
    local when = Links.WHEN[id]
    return when == nil or when(t) == true
end
Links.Applies = applies

-- Whether t's linked values may be removed now: its links apply, and its module allows it.
local function editable(id, t)
    if not applies(id, t) then return false end
    local edit = Links.EDIT[id]
    return edit == nil or edit(t) == true
end
Links.Editable = editable

-- Whether calibration cal holds for store t now.
local function calibratedNow(cal, t)
    if cal == true then return true end
    return type(cal) == "function" and cal(t) == true
end

-- Whether key k of store id keeps its own default now, while not marked to follow.
function Links.Calibrated(id, t, k)
    local g, cal = Links.Of(id, k)
    return g ~= nil and cal ~= nil and calibratedNow(cal, t)
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for i, x in pairs(v) do c[i] = x end
    return c
end

local function plain(v) return type(v) == "number" and not secret(v) and v == v and v > -math.huge and v < math.huge end

-- v as global key g takes it, or nil when it is not a value g holds (the module keys' rules). A
-- color comes back as a new table of three plain channels.
function Links.Allowed(g, v)
    local spec = Links.GLOBAL[g] and Links.GLOBAL[g].spec
    if not spec or secret(v) then return nil end
    if spec == "switch" then
        if type(v) == "boolean" then return v end
        return nil
    end
    if spec == "color" then
        if type(v) ~= "table" then return nil end
        for i = 1, 3 do
            local c = v[i]
            if not plain(c) or c < 0 or c > 1 then return nil end
        end
        return { v[1], v[2], v[3] }
    end
    if type(spec) ~= "table" then return nil end
    if spec.lo then
        if not plain(v) then return nil end
        return math.max(spec.lo, math.min(spec.hi, v))
    end
    for _, x in ipairs(spec) do
        if x == v then return v end
    end
    return nil
end

-- The stored global value of key g, or nil when none is stored, the store cannot be read, or
-- the stored value is not one g holds (a secret value, a secret color channel). A table comes
-- back as a copy, so a caller can never change the stored global.
function Links.Stored(g)
    local s = Layout.Peek(Links.STORE)
    if type(s) ~= "table" then return nil end

    -- A store not yet brought to the schema is filled first, so a split key reads its new keys.

    local schema = rawget(s, "schema")
    if not secret(schema) and schema ~= Layout.SCHEMA then Media.GeneralStore() end
    local v = rawget(s, g)
    if secret(v) or v == nil then return nil end
    return Links.Allowed(g, v)
end

-- The value global key e takes from another (its takes): that one's stored value, or nil while it is at its default.
local function taken(e)
    local v = e and e.takes and Links.Stored(e.takes)
    if v and not Layout.Alike(v, Links.GLOBAL[e.takes].default) then return v end
end

-- The global value that reaches what follows key g: its own stored one, else the one it takes. Nil with neither.
local function reaching(g)
    local v = Links.Stored(g)
    if v == nil then return taken(Links.GLOBAL[g]) end
    return v
end

-- The default of global key g, as a copy: the value it takes, or that of the one it follows, if any.
function Links.Default(g)
    local e = Links.GLOBAL[g]
    if e and e.follows then return Links.Global(e.follows) end
    local v = e and taken(e)
    if v or not e then return v end
    if e.palette then
        v = ns.Palette.Given(g)
        if v == nil then v = e.default end
        return copy(v)
    end
    return copy(ns.Palette.Of(e.default))
end

-- The global value of g now: the stored one, else its default.
function Links.Global(g)
    local v = Links.Stored(g)
    if v == nil then v = Links.Default(g) end
    return v
end

-- Whether global key g changes anything as the page stands: a layer's color, size and place wait for its opacity, a flash's color for
-- its flash. One the player set keeps its row.
local WAITS = { ["unit.healthBorderWidth"] = "unit.healthBorderOpacity", ["unit.hitColor"] = "unit.damageFlash", ["unit.healColor"] = "unit.healFlash",
    ["cast.track"] = "cast.trackOpacity", ["panel.ground"] = "panel.groundOpacity" }
local LAYER = { Color = true, Size = true, Softness = true, Spread = true, X = true, Y = true }
function Links.Draws(g)
    local layer, part = g:match("^(.-)(%u%l*)$")
    local on = WAITS[g] or LAYER[part] and Links.GLOBAL[layer .. "Opacity"] and layer .. "Opacity"
    if not on or Links.Stored(g) ~= nil then return true end
    local v = Links.Global(on)
    return v ~= 0 and v ~= false
end

-- Whether t marks key k to follow its link: true or false, or nil when the mark cannot be read
-- (a secret mark set or entry).
local function markOf(t, k)
    local m = rawget(t, Links.FOLLOW_KEY)
    if secret(m) then return nil end
    if type(m) ~= "table" then return false end
    local x = rawget(m, k)
    if secret(x) then return nil end
    return x == true
end
local function marked(t, k) return markOf(t, k) == true end

local own = {}             -- module id (Links.MODULES) -> its linked keys' own defaults

-- Whether store id's t holds a value of its own for key k, one the setting can have (Links.Held).
local function held(id, t, k)
    if type(rawget(t, k)) == "nil" then return false end
    return own[id] == nil or type(Links.Held(id, t, k)) ~= "nil"
end

-- The link stage for store id, for Layout.Fill's follow.link and follow.linked: a function
-- giving the global value a linked key the store does not hold follows (nil: the key reads its
-- own default), and the live set of linked keys, so a key with no link costs Layout one table
-- read. A shared key follows the stored global value; its own default is the global default.
-- A calibrated key keeps its own default until marked, then follows the global value, stored or
-- default.
function Links.Stage(id)
    if not Links.Has(id) then return nil, nil end
    local colors = COLOR_OF[id]
    return function(t, k)
        local g, cal, to = Links.Of(id, k)
        if not g or cal == true and not marked(t, k) then return nil end
        local v = reaching(g)
        if v == nil then
            if not (cal and marked(t, k) and calibratedNow(cal, t)) then return nil end
            v = Links.Default(g)
        elseif cal and calibratedNow(cal, t) and not marked(t, k) then
            return nil
        end
        if not applies(id, t) then return nil end

        -- A source stays the store's own beside a color of its own.

        local color = colors[k]
        if color and held(id, t, color) then return nil end
        if to then return to(v) end
        return v
    end, Links.MAP[id]
end

-- The global value a second consumer of key k with a default of its own takes (the nested druid
-- mana under power.alpha): the global value, stored or default, once t marks k to follow, else
-- nil. t's own value of k is the caller's to read first.
function Links.Follow(id, t, k)
    local g = Links.Of(id, k)
    if not g or type(t) ~= "table" or secret(t) or not marked(t, k) or not applies(id, t) then return nil end
    return Links.Global(g)
end

-- == Source and operations ==

-- Whether linked key k of t keeps a value of its own: a stored one, or a calibrated default not
-- marked to follow.
local function keeps(id, t, k)
    local _, cal = Links.Of(id, k)
    return held(id, t, k) or (cal and calibratedNow(cal, t) and not marked(t, k)) == true
end

-- Whether linked key k of t takes its global value: it keeps none of its own, and its pair keeps
-- none that is in the way.
local function takes(id, t, k)
    if keeps(id, t, k) then return false end
    local color = COLOR_OF[id][k]
    if color then return not held(id, t, color) end
    for _, s in ipairs(SOURCES[id][k] or NONE) do
        if keeps(id, t, s.key) and not lookIs(t, s.key, s.shows) then return false end
    end
    return true
end

-- Where key k of store t takes its value: "local" (stored, a calibrated key not marked to
-- follow, or half of a pair whose other half keeps the global color from showing) or "global";
-- nil when k has no link, or its links do not apply or take no edit now.
function Links.Source(id, t, k)
    if not Links.Of(id, k) or type(t) ~= "table" or secret(t) or not editable(id, t) then return nil end
    return takes(id, t, k) and "global" or "local"
end

-- Whether key k of store t draws its global value now: it has a link that applies, and nothing
-- of the store's own in its place.
function Links.Follows(id, t, k)
    if not Links.Of(id, k) or type(t) ~= "table" or secret(t) or not applies(id, t) then return false end
    return takes(id, t, k)
end

-- The source a pick of color k in store t stores with it, and its value: one that shows the color
-- only by following a global value would leave the pick undrawn. Nil when there is none to store.
function Links.Carried(id, t, k)
    for _, s in ipairs(SOURCES[id] and SOURCES[id][k] or NONE) do
        if s.shows and Layout.Linked(t, s.key) == s.shows then return s.key, s.shows end
    end
end

-- Marks key k of t to follow (on) or clears its mark. False when the mark set or k's own mark
-- cannot be read.
local function mark(t, k, on)
    if markOf(t, k) == nil then return false end
    local m = rawget(t, Links.FOLLOW_KEY)
    if on then
        if type(m) ~= "table" then
            m = {}
            rawset(t, Links.FOLLOW_KEY, m)
        end
        rawset(m, k, true)
    elseif type(m) == "table" then
        rawset(m, k, nil)
        if next(m) == nil then rawset(t, Links.FOLLOW_KEY, nil) end
    end
    return true
end

-- Whether t's mark set can be read and written.
local function markable(t)
    return not secret(rawget(t, Links.FOLLOW_KEY))
end

-- Links.UseGlobal for key k alone, without the rest of its pair.
local function useOne(id, t, k, reset)
    local g, cal = Links.Of(id, k)
    if not g or type(t) ~= "table" or secret(t) or not editable(id, t) then return false end
    local was = markOf(t, k)
    if was == nil then return false end
    if cal == nil then return reset(k) ~= false end
    if not mark(t, k, true) then return false end
    if reset(k) == false then
        if not was then mark(t, k, false) end
        return false
    end
    return true
end

-- Use global on one key: its own value goes (through reset(k), the module's own reset, which
-- redraws), and a calibrated key is marked to follow. The other keys of its pair that keep a
-- value go with it. False when refused: no link, links that take no edit now (Links.Editable), a
-- store, mark set or mark that cannot be read, or reset(k) returning false. A refusal leaves the
-- refused key's value and mark as they were.
function Links.UseGlobal(id, t, k, reset)
    if not useOne(id, t, k, reset) then return false end
    local color, ok = COLOR_OF[id][k] or k, true
    if color ~= k and keeps(id, t, color) then ok = useOne(id, t, color, reset) end
    for _, s in ipairs(SOURCES[id][color] or NONE) do
        if s.key ~= k and keeps(id, t, s.key) then ok = useOne(id, t, s.key, reset) and ok end
    end
    return ok
end

-- Follow global on a section: Use global on each of its linked keys. Local-only keys stay.
-- Returns the keys that follow now and whether every one did.
function Links.FollowSection(id, t, section, reset)
    local keys = Links.SECTIONS[id] and Links.SECTIONS[id][section]
    if not keys or type(t) ~= "table" or secret(t) or not editable(id, t) or not markable(t) then return 0, false end
    local n, ok = 0, true
    for _, k in ipairs(keys) do
        if Links.Of(id, k) then
            if useOne(id, t, k, reset) then n = n + 1 else ok = false end
        end
    end
    return n, ok
end

-- Reset section: each of its keys loses its own value and its follow mark, so a linked key
-- follows global again (or its calibration) and a local-only key returns to its default. Keys
-- outside the section are untouched, and nothing happens while the links take no edit (the
-- section's keys then hold another body's settings). A key whose mark cannot be read is left
-- alone; a key whose reset is refused keeps its mark. Returns the keys that held a value or a
-- mark and lost it, and whether every key was reset.
function Links.ResetSection(id, t, section, reset)
    local keys = Links.SECTIONS[id] and Links.SECTIONS[id][section]
    if not keys or type(t) ~= "table" or secret(t) or not editable(id, t) or not markable(t) then return 0, false end
    local n, ok = 0, true
    for _, k in ipairs(keys) do
        local was = markOf(t, k)
        if was == nil then
            ok = false
        else
            local held = type(rawget(t, k)) ~= "nil"
            mark(t, k, false)
            if reset(k) == false then
                if was then mark(t, k, true) end
                ok = false
            elseif held or was then
                n = n + 1
            end
        end
    end
    return n, ok
end

-- == Module settings ==
--
-- These modules keep their settings with Daylight UI's own (ns.mod.db.<id>), which fills every key it has
-- a default for and drops a value equal to that default at logout. A linked key has no default there
-- (Links.Registered), so a missing one is one the player did not set, and one set to the default stays.
-- A missing one reads as in an instance store: through its link, then as PenUltimate UI's own default. Daylight UI
-- checks no kind of value for a key it has no default for, so every read goes through Links.Held.

Links.MODULES = { "druidBars", "minimap", "tooltips", "windows" }

local metas = {}           -- module id -> the metatable its settings read a missing linked key through

-- Module id's saved settings, or nil.
function Links.Module(id)
    local db = ns.mod and ns.mod.db
    local t = type(db) == "table" and not secret(db) and db[id]
    if secret(t) or type(t) ~= "table" then return nil end
    if getmetatable(t) ~= metas[id] then setmetatable(t, metas[id]) end
    return t
end

local function channel(n) return type(n) == "number" and n >= 0 and n <= 1 end

-- Linked key k's own value in settings t of module id, or nil when t holds none the setting can have (another
-- kind, a source or an opacity there is not). A color gets the channels Daylight UI left out (Links.Whole). A
-- secret, or a color with one, comes back as it is. Writes nothing.
function Links.Held(id, t, k)
    local v = rawget(t, k)
    local kind = type(v)
    if kind == "nil" or secret(v) then return v end
    local d = own[id][k]
    if kind ~= type(d) then return nil end
    if kind == "string" then return (v == "class" or v == "custom") and v or nil end
    if kind == "number" then return v >= 0 and v < math.huge and (v <= 1 or not k:find("Alpha$")) and v or nil end
    local r, g, b = v[1], v[2], v[3]
    if secret(r) or secret(g) or secret(b) then return v end
    if r == nil and g == nil and b == nil then return nil end
    if r == nil or g == nil or b == nil then
        v = Links.Whole(v, d)
        r, g, b = v[1], v[2], v[3]
    end
    if channel(r) and channel(g) and channel(b) then return v end
    return nil
end

-- How linked key k of module id reads in its settings t.
local function reads(id, t, k)
    local v = Links.Held(id, t, k)
    if type(v) == "nil" then return metas[id].__index(t, k) end
    return v
end

-- What the module reads from settings t of family id of ns.DEFAULTS, by key. defaults: the family's.
function Links.View(id, t, defaults)
    return setmetatable({}, { __index = function(_, k)
        if own[id] and own[id][k] ~= nil then return reads(id, t, k) end
        local v = t[k]
        if v == nil then return ns.Palette.Of(defaults[k]) end
        return ns.Palette.Read(v, defaults[k])
    end })
end

-- defaults as Daylight UI is to register them: every key but the modules' linked ones. ns.Linked takes
-- how each of those reads in settings db, by its path. found: what the read of it gave, so a key the settings
-- do not hold is not looked up again.
function Links.Registered(defaults)
    local out = {}
    for k, v in pairs(defaults) do out[k] = v end
    for _, id in ipairs(Links.MODULES) do
        local mine, stage, follows = {}, Links.Stage(id), {}
        own[id], out[id] = mine, {}
        metas[id] = { follows = follows, link = stage, __index = function(t, k)
            if mine[k] == nil then return nil end
            local v = stage(t, k)
            if v == nil then v = copy(ns.Palette.Of(mine[k])) end
            return v
        end }
        for k, v in pairs(defaults[id]) do
            if Links.Of(id, k) then
                mine[k], follows[k] = v, true
                ns.Linked[id .. "." .. k] = function(db, found)
                    local t = db[id]
                    if type(rawget(t, k)) == "nil" and type(found) ~= "nil" then return found end
                    return reads(id, t, k)
                end
            else
                out[id][k] = v
            end
        end
    end
    return out
end

-- Saved value v of the setting whose default is default, whole, or nil for a secret. Daylight UI saves a color
-- without the channels that are its default's (DB.lua 144-155), so those are filled in.
function Links.Whole(v, default)
    if secret(v) then return nil end
    if type(v) ~= "table" or type(default) ~= "table" then return v end
    local out = {}
    for i = 1, 3 do
        local n = rawget(v, i)
        if secret(n) then return nil end
        if n == nil then n = default[i] end
        out[i] = n
    end
    return out
end

-- Brings settings t of module id to what the player set: a color gets its missing channels back, in marked
-- settings too, since an earlier build used after this one leaves them out again. unmarked: t was saved while
-- Daylight UI had defaults for the linked keys, so a value equal to the default, which it would have dropped at
-- logout, goes. A copy made between two logouts holds such values, as the game wrote them (Layout.Alike).
-- Settings are settled once in a session: no other build writes to them while this one runs. only names the
-- keys that were saved with a Daylight UI default, where not all of them were. A default that changed with the
-- comic look was the former one then, and what is the present one was the player's pick (Former.lua).
local settled = setmetatable({}, { __mode = "k" })
function Links.Settle(id, t, unmarked, only)
    if settled[t] and not unmarked then return end
    settled[t] = true
    for k, d in pairs(own[id]) do
        local filled = unmarked and (only == nil or only[k])
        if filled or type(d) == "table" then
            local v = Links.Held(id, t, k)
            if filled and Links.Whole(v, v) ~= nil and ns.Former.Shipped(id, k, v, d) then
                rawset(t, k, nil)
            elseif type(v) == "table" and not rawequal(v, rawget(t, k)) then
                rawset(t, k, v)
            end
        end
    end
end

-- Draws module id's key k as it reads now, as Daylight UI tells of an edit of it: in a fight, once it ends.
function Links.Tell(id, k)
    local mod, path = ns.mod, id .. "." .. k
    ns.Daylight.AfterCombat(function() mod:OnSettingChanged(path) end, "setting:" .. path)
end

for _, id in ipairs(Links.MODULES) do
    Links.REDRAW[id] = function(k, force)
        local t = Links.Module(id)
        if not t or not (force or Links.Follows(id, t, k)) then return false end
        Links.Tell(id, k)
        return true
    end
end

-- == Global values ==

-- Stores global value v for g (nil removes it). False when refused: an unknown key, a value g
-- does not hold, or a General store that cannot be made or read.
function Links.SetGlobal(g, v)
    if not Links.GLOBAL[g] or secret(v) then return false end
    local s, hidden = Layout.Peek(Links.STORE)
    if hidden then return false end
    if v ~= nil then
        v = Links.Allowed(g, v)
        if v == nil then return false end
    end
    if not s then
        if v == nil then return true end
        s = Media.GeneralStore(true)
        if s == Media.GENERAL_DEFAULTS then return false end
    end
    rawset(s, g, v)
    return true
end

-- Whether an edit of global key g reaches what follows global key name.
local function moves(g, name)
    local e = Links.GLOBAL[name]
    return name == g or e ~= nil and e.takes == g
end

-- The keys of each module an edit of global key g reaches (id to its list), found once: a held slider asks on every
-- step, and Links.MAP is whole before the first edit.
local reached = {}
local function reachedBy(g)
    local by = reached[g]
    if by then return by end
    by = {}
    for id, map in pairs(Links.MAP) do
        by[id] = {}
        for k, e in pairs(map) do
            if moves(g, (parts(e))) or type(e) == "table" and e.with == g then by[id][#by[id] + 1] = k end
        end
    end
    reached[g] = by
    return by
end

-- A count of the cast bars' global edits. A cast bar is laid out again only when its settings'
-- version changed (Player I.Version), and one not drawn during the edit hears of it here.
local castEdits = 0
function Links.CastEdits() return castEdits end

-- The colors changed under the settings: every cast bar is laid out again.
function Links.Recolored() castEdits = castEdits + 1 end

-- Repaints what links to g through its module's redraw (Links.REDRAW), which skips a
-- frame that is not running or a key that does not follow: a global edit reaches the live
-- frames as a local edit does, paint at once and protected layout after a fight. Several keys of
-- one frame that follow g (a color and its source) are parts of one piece, drawn once. True when the
-- settings window is drawn too.
function Links.Changed(g)
    if g == "color.preset" or ns.Palette.Holds(g) then return ns.Palette.Changed() end
    for _, name in pairs(CAST) do
        if moves(g, parts(name)) then
            castEdits = castEdits + 1
            break
        end
    end
    for id, keys in pairs(reachedBy(g)) do
        local redraw = Links.REDRAW[id]
        local whole = KEYLINE[g] and KEYLINED[id] or TAG[g] and TAGGED[id] or BARS[g] and BARRED[id]
            or BUTTONS[g] and id == "windows" and "buttonEdgeSize"
        if redraw and whole then
            redraw(whole, true)
        elseif redraw then
            for _, k in ipairs(keys) do
                if redraw(k) then break end
            end
        end
    end
    if TAG[g] or BARS[g] then ns.FlightLook.Apply() end     -- it has no settings store
    if g:find("^burst%.") then ns.Burst.Refresh() end
    if g:find("^cast%.") then ns.Plates.Repaint() end       -- a plate's cast bar takes them all, with no key of its own
end

-- Removes the stored global values of a Global appearance section (its id) and nothing else.
-- Returns the count of values removed, whether every removal was taken, and the keys removed.
function Links.ResetGlobalSection(id)
    local keys
    for _, tab in pairs(Links.GLOBAL_TABS) do
        for _, sec in ipairs(tab) do
            if sec.id == id then keys = sec.keys end
        end
    end
    local n, ok, gone = 0, true, {}
    local s, hidden = Layout.Peek(Links.STORE)
    if hidden or not keys then return 0, false, gone end
    for _, g in ipairs(keys) do
        if type(s) == "table" and type(rawget(s, g)) ~= "nil" then
            if Links.SetGlobal(g, nil) then
                n = n + 1
                gone[#gone + 1] = g
            else
                ok = false
            end
        end
    end
    return n, ok, gone
end
