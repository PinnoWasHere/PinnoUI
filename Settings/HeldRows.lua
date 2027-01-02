-- The rows of Daylight UI's options that rule something PenUltimate UI draws in its own way (docs/tasks/lane-final-holds.yaml).
-- A row that changes nothing while PenUltimate UI draws it is gray, and its tooltip names where PenUltimate UI has the same
-- setting. One that still rules other frames stays, and its tooltip says which. Daylight.WatchRows puts the answers on
-- the pages; no setting is read for writing or written here.

local _, ns = ...
if not ns.ready then return end

local Daylight = ns.Daylight

local Rows = {}
ns.HeldRows = Rows

-- Pages of PenUltimate UI's settings, as its list and section tabs name them (tests/Settings/test_held_rows.lua).
local METER, THREAT, XP, CHAT = "Info & Chat > Damage meters", "Info & Chat > Threat", "Info & Chat > Experience bar", "Info & Chat > Chat"
local MINIMAP, TEXTS = "Info & Chat > Minimap > General", "Info & Chat > Data texts > Texts"
local PLATES = "Combat > Enemy nameplates"
local UNITS = "Unit frames > "

-- An answer is a state and the words for the row's tooltip, or nil for a row left as Daylight UI has it. States:
-- "gone" (it does nothing now), "hidden" (it does not apply), "partly" (it rules other frames alone) and "live" (it rules
-- PenUltimate UI's too, which Daylight UI grays with its own switched off).
local function set(where) return "gone", "PenUltimate UI draws this in its own way. Set it in /puui: " .. where .. "." end

local function starts(key, prefix) return key:sub(1, #prefix) == prefix end

local function keys(...)
    local t = {}
    for _, k in ipairs({ ... }) do t[k] = true end
    return t
end

-- == The boxes ==

-- The rows of a box in PenUltimate UI's shared look (Shells.lua), whose settings start with at. Its own values shape that box while it does not follow
-- the shared look. The comic box has no band and square corners.
local PANELS = "General > Global appearance > Panels"
local FOLLOWS = "In PenUltimate UI's look this follows " .. PANELS .. " in /puui while it is on. Turn it off to give this part its own border, shadow and background."

local function box(key, at)
    if not starts(key, at) or ns.Shells.State() ~= "on" then return nil end
    local name = key:sub(#at + 1)
    if name == "heavyBorder" or name == "cornerPx" then return "gone", "PenUltimate UI's boxes have one line and square corners. Their look is in /puui: " .. PANELS .. "." end
    if name == "global" then return "live", FOLLOWS end
end

-- == Class icons ==

local ART = "Their Art style is in /puui: " .. UNITS .. "Portraits > General."
local ICONS = "PenUltimate UI's class portraits show here, not the icons picked under Portrait Icons. " .. ART

local SYMBOLS = "PenUltimate UI's class symbols show here, not the icons picked under Portrait Icons: the player's spec once it is known, their class until then."

local function icons()
    if Daylight.ClassIconsHeld() then return "live", ICONS end
end

local function iconsAt(at)
    return function(key) if key == at then return icons() end end
end

local function plateIcons(key)
    if key == "friendly.classIcon" and Daylight.ClassIconsHeld() then return "live", SYMBOLS end
end

-- == Meters ==

-- What PenUltimate UI's windows still take from Daylight UI's settings.
local METER_LIVE = keys("enabled", "mode", "session", "header", "classText", "nameColorBy", "nameColor")
local THREAT_LIVE = keys("enabled", "pullLine", "pullColor", "nameColorBy", "nameColor")

-- The section of PenUltimate UI's page that has the rest; Appearance where none is named.
local SECTION = { rank = "Content", showTotal = "Content", showRate = "Content", showShare = "Content", showMe = "Content",
    headerTotal = "Content", inGroup = "Visibility", inCombat = "Visibility", inInstance = "Visibility", clickThrough = "Visibility", auto = "Visibility",
    rowHeight = "Layout", rowGap = "Layout", width = "Layout", height = "Layout", rows = "Layout", belowRows = "Layout", at = "Layout",
    header = "Layout", angled = "Layout", angledLeft = "Layout", slant = "Layout" }

-- Whether Daylight UI still draws a window of kind (a meter or summary, or a threat window), of the player's own too.
local function draws(threat)
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if (w.kind == "threat") == threat and Daylight.Meter.Setting(w.id, "enabled") == true then return true end
    end
    return false
end

local function anyMeter()
    for _, w in ipairs(Daylight.Meter.Windows()) do if Daylight.Holds("meter:" .. w.id) then return true end end
    return false
end

local function meters(key, path)
    if key == "meter.numbers" and anyMeter() then
        return "partly", "PenUltimate UI's meters have their own in /puui: " .. METER .. " > Content. This one is for reports and Daylight UI's own windows."
    end
    if starts(key, "meter.fade.") or key == "meter.ownFade" then
        if anyMeter() and not draws(false) then return set(METER .. " > Visibility") end
        return nil
    end
    if starts(key, "threat.fade.") then
        if Daylight.Holds("threat") and not draws(true) then return set(THREAT .. " > Visibility") end
        return nil
    end
    if starts(key, "media.meter") then
        if (anyMeter() or Daylight.Holds("threat")) and not draws(false) and not draws(true) then
            return set(METER .. " > Appearance")
        end
        return nil
    end
    if key == "meter.detached" or key == "map.meterSide" then
        if Daylight.Holds("meter:main") and Daylight.Meter.Setting("threat", "enabled") ~= true then
            return "gone", "PenUltimate UI's meter is a window of its own. Move it with /puui unlock."
        end
        return nil
    end
    if not starts(key, "win.") then return nil end

    -- A row of the window picked on the page: path is that window's setting.

    local id = starts(path, "meter.") and "main" or starts(path, "threat.") and "threat" or path:match("^meters%.windows%.([^.]+)%.")
    local name = key:match("^win%.([^.]+)")
    if id == "threat" and Daylight.Holds("threat") then
        if THREAT_LIVE[name] then return "live" end
        return set(THREAT .. " > " .. (SECTION[name] or "Appearance"))
    end
    if name == "icons" then
        if Daylight.ClassIconsHeld() then return "live", SYMBOLS end
        return nil
    end
    if not id or not Daylight.Holds("meter:" .. id) then return nil end
    if METER_LIVE[name] then return "live" end
    if id == "main" and name == "width" and Daylight.Setting("Chat", "matchInfo") == true then
        return "partly", "PenUltimate UI's meter has its own in /puui: " .. METER .. " > Layout. This one still sizes the chat while it matches the info panel."
    end
    return set(METER .. " > " .. (SECTION[name] or "Appearance"))
end

-- == Experience bar ==

-- What the reputation bar in the experience bar's look (RepBar.lua) takes from that bar.
local REP = keys("rep.gradient", "rep.shell.cornerPx")

local function xp(key)
    if not Daylight.Holds("xpbar") then return nil end
    if ns.RepBar.On() and (REP[key] or starts(key, "rep.shell.glow")) then return set(XP .. " > Appearance") end
    if key == "rep.textSize" and ns.RepBar.On() and Daylight.IsDefault("InfoPanel", key) then
        return "live", "The same as the experience bar's text size until you set another here."
    end
    if (key == "media.xp" or key == "media.xpBack") and (ns.RepBar.On() or Daylight.Setting("InfoPanel", "rep.enabled") ~= true) then
        return set(XP .. " > Appearance")
    end
    if key == "xp.gameBar" then return "hidden" end
    if key == "xpGain" or key == "xp.tipSide" then return "live" end
    if starts(key, "orbs.") then
        return "gone", "PenUltimate UI's experience bar shows a gain without orbs. How it does is in /puui: " .. XP .. " > Gains."
    end
    if starts(key, "xp.shell.glow") then return set(XP .. " > Appearance") end
end

-- == Data texts ==

-- The rows that rule more than Daylight UI's own strip under the map.
local DATA_LIVE = keys("data.goldChars", "data.soulBag")

local function data(key)
    if not Daylight.Minimap.Held() then return nil end
    if key == "media.font" then
        return "partly", "The strip under PenUltimate UI's minimap has a font of its own in /puui: " .. TEXTS .. ". This one is for the data bar and the texts on the map."
    end
    if not starts(key, "data.") or DATA_LIVE[key] then return nil end
    if starts(key, "data.slot") then return "gone", "PenUltimate UI's strip is under the map now. Pick its texts in /puui: " .. TEXTS .. "." end
    if key == "data.textSize" or starts(key, "data.number") then return set(TEXTS) end
    if key == "data.ownFade" or starts(key, "data.fade.") then
        return "gone", "PenUltimate UI's strip is under the map now. It fades with the info panel."
    end
    return "gone", "PenUltimate UI's strip is under the map now, with four texts and their labels. Its settings are in /puui: " .. TEXTS .. "."
end

-- == Cast bars ==

-- Each unit's cast bar: the switches that have Daylight UI draw one, the piece PenUltimate UI holds for it, and its section.
local CASTS = {
    player = { on = { "playerCastbar.enabled" }, piece = "playerCastbar", at = UNITS .. "Player frame > Cast bar" },
    target = { on = { "targetCastbar.enabled" }, piece = "targetCastbar", at = UNITS .. "Target frame > Cast bar" },
    focus = { on = { "focus.enabled", "focusCastbar.enabled" }, piece = "focus", at = UNITS .. "Focus > Cast bar" },
    party = { on = { "party.enabled", "partyCastbar.enabled" }, piece = "party", at = UNITS .. "Party > Cast" },
}
local ALL, OWN, OTHERS, ENEMY = { "player", "target", "focus", "party" }, { "player" }, { "target", "focus", "party" }, { "target", "focus" }

-- Where PenUltimate UI has the settings of units' cast bars: nil while Daylight UI draws one of them, or PenUltimate UI none.
local function castsAt(units)
    local out = {}
    for _, unit in ipairs(units) do
        local c = CASTS[unit]
        local drawn = true
        for _, path in ipairs(c.on) do drawn = drawn and Daylight.Setting("UnitFrames", path) == true end
        if drawn then return nil end
        if Daylight.Holds(c.piece) then out[#out + 1] = c.at end
    end
    return out[1] and table.concat(out, ", ") or nil
end

local function said(units, words)
    local where = castsAt(units)
    if not where then return nil end
    if words then return "gone", words end
    return set(where)
end

local OWN_BAR = keys("casts.classColor", "casts.cast", "casts.channel", "casts.interrupted", "casts.locked", "casts.instant", "casts.instantFill",
    "casts.latency", "casts.latencyColor")

local function casts(key)
    if key == "casts.fill" then return said(ALL) end
    if OWN_BAR[key] or starts(key, "casts.customGradient.") then return said(OWN) end
    if starts(key, "targetCasts.") or key == "casts.kickStyle" then return said(OTHERS) end
    if key == "casts.kickMark" then return said(ENEMY, "PenUltimate UI's cast bars have no such mark.") end
    if key == "casts.kickedByPos" then return said(OTHERS, "PenUltimate UI's cast bars say who interrupted on the bar itself.") end
    if starts(key, "focusCastbar.barFx.") then return said({ "focus" }) end
    if starts(key, "partyCastbar.barFx.") then return said({ "party" }) end
end

-- == Unit colors ==

local function on(scope, path) return Daylight.Setting(scope, path) == true end
local function anyOn(scope, paths)
    for _, path in ipairs(paths) do if on(scope, path) then return true end end
    return false
end

local FRAMES = {}
for _, unit in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "party", "raid", "boss", "arena" }) do
    FRAMES[#FRAMES + 1] = unit .. ".enabled"
end

-- The colors PenUltimate UI's unit frames have settings of their own for, and where.
local STATES, THREATS, REACTIONS = UNITS .. "Party > States, " .. UNITS .. "Raid > States",
    UNITS .. "Target frame > Threat and damage, " .. UNITS .. "Party > States", "General > Global appearance > Gradients"
local COLORS = { ["colors.dead"] = STATES, ["colors.offline"] = STATES, ["colors.hostile"] = REACTIONS, ["colors.neutral"] = REACTIONS,
    ["colors.friendly"] = REACTIONS, ["colors.threat"] = THREATS, ["colors.threatColor"] = THREATS, ["colors.threatWarn"] = THREATS }

-- The heals' and shields' colors, which a unit frame reads only while its Prediction colors are Daylight UI's, and the ghost bar's pace.
local PREDICTED = keys("colors.healColor", "colors.ownHealColor", "colors.healAbsorbColor", "colors.absorbColor", "colors.overshieldPaint",
    "colors.overshieldColor")
local PACE = keys("colors.ghostDrain", "colors.ghostDelay")
local LOOKS = UNITS .. "Player frame > Appearance, " .. UNITS .. "Target frame > Appearance"
local DRAWN_TOO = { "personal.enabled", unpack(FRAMES) }

local function followed()
    for _, unit in ipairs({ "Player", "Target", "TargetTarget", "Focus", "FocusTarget", "Pet", "Boss", "Arena" }) do
        local I = unit == "Player" and ns.Player or ns.Player[unit]
        if type(I) == "table" and I.Store and Daylight.Holds(unit:lower()) and I.Store()["predict.source"] == "daylight" then return true end
    end
    return false
end

local function colors(key)
    local own = PREDICTED[key] or PACE[key]
    local where = COLORS[key] or own and LOOKS
    if not where or not Daylight.Holds("player") and not Daylight.Holds("target") and not Daylight.Holds("party") then return nil end
    if PREDICTED[key] and followed() then return nil end
    if not anyOn("UnitFrames", own and DRAWN_TOO or FRAMES) then return set(where) end
    return "partly", "PenUltimate UI's unit frames have their own in /puui: " .. where .. ". This one is for the frames Daylight UI draws."
end

-- == Combo points ==

local TARGET_POINTS = UNITS .. "Target frame > Combo points"

-- The parts of a combo point PenUltimate UI draws on its Target frame: its ends and its empty part. With its combo points off that frame has
-- none. The border still sizes the personal display's points.
local POINT = keys("combo.slant", "combo.slantOuter", "combo.slantUnder", "combo.slantUnderOuter", "combo.media.barBack", "combo.empty")

local function points(key)
    if ns.Player.Target.StoodIn() ~= true then return nil end
    if POINT[key] then
        if (key == "combo.empty" or key == "combo.media.barBack") and ns.Personal.State() ~= "on" then
            return "partly", "The points on your target have PenUltimate UI's in /puui: " .. TARGET_POINTS .. ". This one is for the personal display."
        end
        return set(TARGET_POINTS)
    end
    if key == "combo.border" then
        return "partly", "The points on your target have PenUltimate UI's edge, in /puui: " .. TARGET_POINTS .. ". This one is for the personal display."
    end
end

-- == Chat ==

-- The rows the box's size still follows.
local BOX_LIVE = keys("frameStyle.global", "frameStyle.borderPx")

-- The bubbles go with the windows' other boxes (Shells.lua). Their size stays Daylight UI's.
local BUBBLE = keys("bubbleBand", "bubbleColor", "bubbleAlpha", "bubbleCut")

local function chat(key)
    if BUBBLE[key] and ns.Shells.State() == "on" then return set(CHAT .. " > Speech bubbles") end
    if key == "tileArt" then return icons() end
    if ns.ChatPanel.State() ~= "taken" then return nil end
    if key == "topLine" then return "gone", "PenUltimate UI's chat has no such line. Its border is in /puui: " .. CHAT .. " > Appearance." end
    if key == "sideAlphaOwn" or key == "sideAlpha" then return set(CHAT .. " > Appearance") end

    -- The whispers beside the chat have this look too, unless PenUltimate UI dresses them with its windows.

    if starts(key, "frameStyle.") and not BOX_LIVE[key] and ns.ModuleOn("windows") then return set(CHAT .. " > Appearance") end
end

-- == Nameplates ==

local OTHERS_TOO = " This one is for friendly plates and those of pets and totems."
local NAME = keys("nameColor", "nameX", "nameY", "redEnemyPlayers", "media.nameFont")
local LEVEL = keys("levelSize", "levelPos", "levelX", "levelY", "media.levelFont")
local BAR = keys("media.health", "media.healthBack", "backAlpha", "backMode", "backBrightness")
local OUTLINE = keys("targetStyle", "targetAccent", "targetOutline", "targetLight")

-- Whether test(set) holds on both sets of plates, the targeted one's and the others'.
local function both(test) return test("target") and test("other") end

local function opt(key, value)
    return both(function(name) return ns.Plates.Opt(key, name) ~= value end)
end

-- The cast bar's colors, which Friendly plates still take from Daylight UI.
local function plateCasts(key)
    if not ns.Plates.On() or ns.Plates.Opt("castLook") ~= "comic" then return nil end
    if key == "castFill" or key == "castColor" or starts(key, "castGradient.") or starts(key, "barFx.cast.") or key == "media.cast" then
        return "partly", "Enemy plates have PenUltimate UI's in /puui: General > Global appearance > Cast bars." .. OTHERS_TOO, nil, "other plates"
    end
end

local CC_SPOT = keys("ccSpot", "ccX", "ccY")
local function plateAuras(key)
    if CC_SPOT[key] and ns.Plates.On() and ns.Plates.Opt("ccBeside") == true and Daylight.Plates.Setting("debuffs") == true then
        return "gone", "PenUltimate UI has crowd control beside your debuffs. Switch that off to place it here, in /puui: " .. PLATES .. " > Auras."
    end
end

-- What PenUltimate UI's points on a plate have rows of their own for: the row's width and the empty part.
local PLATE_POINTS = keys("comboWidth", "media.comboBack")

local function plates(key)
    if not ns.Plates.On() then return nil end
    if PLATE_POINTS[key] and ns.Combo.PlateWanted() then return "hidden" end
    local rail = opt("rail", false)
    if key == "eliteDragon" then
        if rail and opt("crest", false) and opt("crestAlpha", 0) then return set(PLATES .. " > Rail") end
    elseif key == "healthColor" or key == "healthCustom" or starts(key, "healthGradient.") then
        if opt("faceAlpha", 0) then return set(PLATES .. " > Body") end
    elseif rail and (NAME[key] or LEVEL[key]) then
        return "partly", "Enemy plates have PenUltimate UI's in /puui: " .. PLATES .. " > Rail." .. OTHERS_TOO, nil, "other plates"
    elseif BAR[key] then
        return "partly", "Enemy plates have PenUltimate UI's in /puui: " .. PLATES .. " > Body." .. OTHERS_TOO, nil, "other plates"
    elseif OUTLINE[key] and ns.Plates.Opt("targetOutline", "target") ~= true then
        return "partly", "PenUltimate UI hides the outline on a targeted enemy's plate. \"Daylight UI's target outline\" shows it, in /puui: "
            .. PLATES .. " > General."
    end
end

-- == Tooltips ==

-- The rows of Daylight UI's border and of the light along it, which PenUltimate UI's border takes the place of. The border's thickness and
-- corners shape PenUltimate UI's too.
local TIP_BORDER = keys("classBorder", "borderGradient", "qualityBorder", "cardLight", "frameStyle.heavyBorder", "frameStyle.gradientBorder", "frameStyle.borderAlpha", "frameStyle.borderColor", "frameStyle.borderCustom")

-- The bar under a plain tooltip. A card has one of its own.
local TIP_BAR = keys("healthBar", "barHeight", "media.health", "media.healthBack", "barGradient")

local tipIcons = iconsAt("portraits")
local function tips(key)
    if (TIP_BAR[key] or starts(key, "barStops.")) and Daylight.Setting("Tooltip", "style") == "rich" then
        return "partly", "A card has a health bar of its own, in the unit's color. This one is under the plain tooltips, which the game's hidden names in "
            .. "raids and battlegrounds still get."
    end
    if TIP_BORDER[key] and ns.Tooltips.State() == "on" then return set("General > Global appearance > Panels") end
    return tipIcons(key)
end

-- == Minimap ==

local function minimap(key)
    if starts(key, "map.frameStyle.") and Daylight.Minimap.Held() then return set(MINIMAP) end
    return box(key, "map.frameStyle.")
end

-- == Action bars ==

local BARS = "Combat > Action bars > Look"

-- The rows with nothing to say while PenUltimate UI draws another: the corners of a square button, and the parts of the glow.
local WITH = { corners = "shape", glowPx = "glowPart", glowAlpha = "glowPart", glowColor = "glowPart", glowCustom = "glowPart", glowCustom2 = "glowPart" }

-- The key's color and place, which its tag decides.
local KEY_TAG = keys("keybindColor", "keybindPos", "keybindX", "keybindY")

local function bars(key)
    local field = key:match("^look%.(.+)$")
    if KEY_TAG[field] and Daylight.ActionBars.Keyed("shape") then return set(BARS) end
    if field and Daylight.ActionBars.Rules(WITH[field] or field) then return set(BARS) end
end

local function cooldowns(key)
    local field = key:match("^barLooks%.cdm%.(.+)$")
    if field and Daylight.Cooldowns.Keyed(WITH[field] or field) then return set(BARS) end
end

-- == Buffs ==

local BUFFS = "Buffs & Auras > Buffs > General"

-- The texts of both bars, which PenUltimate UI sizes and outlines itself.
local AURA_TEXT = keys("settings.timeSize", "settings.countSize", "settings.textOutline")

local function buffs(key)
    if AURA_TEXT[key] and ns.Buffs.State() == "on" then return set(BUFFS) end
    if (key == "settings.borderPx" or key == "settings.debuff.borderPx") and ns.Buffs.Paper() then return set(BUFFS) end
    if key == "settings.categoryGap" and ns.Buffs.Paper() and Daylight.Buffs.CategoryGapUnset() then
        return "live", "With PenUltimate UI's paper tags every gap is the same until you set another value here."
    end
end

-- == Zone title ==

local ZONE = "Info & Chat > Text banners > Zone title"

-- The line, the diamond on it, and the glow and light behind the name, which the cards stand in for.
local ZONE_LINE = keys("zoneTitleLineColor", "zoneTitleLineColorCustom", "zoneTitleGem", "zoneTitleHaze", "zoneTitleShine")

local function zone(key)
    if ns.Banners.State("zone") ~= "on" then return nil end
    if key == "zoneTitleSubSize" or key == "zoneTitleNameSize" then return set(ZONE) end
    if ZONE_LINE[key] then return "gone", "PenUltimate UI's zone title stands on cards, with no line or light. Their colors are in /puui: " .. ZONE .. "." end
end

-- == Flight timer ==

local LANDING = "Info & Chat > Text banners > Flight landing"

local function flight(key)
    if key == "flightAccentLine" and ns.FlightLook.On() then return "gone", "PenUltimate UI's flight timer has no such line." end
    if key == "flightWelcomeSize" and ns.Banners.Wanted("flight") then return set(LANDING) end
    return box(key, "flightFrame.")
end

-- == Loot feed ==

local RIBBON = keys("lootFeedLeft", "lootFeedRight", "lootFeedFlipLeft", "lootFeedFlipRight", "lootFeedAngle")

-- What a placard has no part for.
local CARD = keys("lootFeedFrame.heavyBorder", "lootFeedFrame.gradientBorder", "lootFeedFrame.cornerPx")

local function loot(key)
    if not ns.LootFeed.On() then return nil end
    if RIBBON[key] or CARD[key] or starts(key, "lootFeedFrame.glow") then
        return "gone", "PenUltimate UI's loot feed is placards of one shape, with a stripe in the item's quality."
    end
    if key == "lootFeedFrame.global" then return "live", "In PenUltimate UI's look the feed has its own placards while this is on. Turn it off to set their border, shadow and background." end
end

-- == Loot rolls ==

local function rolls(key)
    if not ns.RollCards.On() then return nil end
    if key == "rolls.qualityLine" then
        return "gone", "PenUltimate UI's cards have one border and no such line. The item's quality is the color of the card's title."
    end
    if key == "rolls.twins" then return "partly", "PenUltimate UI's cards have the tags and no line that joins them." end
end

-- == Quest log ==

local function journal(key)
    if key ~= "journalOpacity" or not (ns.ModuleOn("windows") and ns.Switch("windows." .. ns.Style.WindowSwitch("journal"), true)) then return nil end
    return set(PANELS)
end

-- == Quest tracker ==

-- PenUltimate UI's box, and its badges and tags behind the headings and the zone names.
local TRACKER = "Windows > Windows > Quest tracker"
local function tracked() return ns.ModuleOn("windows") and ns.Switch("windows." .. ns.Style.WindowSwitch("tracker"), true) end

local function tracker(key)
    if starts(key, "frameStyle.") and tracked() then return set(PANELS) end
end

local HEADING = keys("colors.headerMode", "colors.header", "colors.headerLineMode", "colors.headerLine", "colors.zoneMode", "colors.zone")
local function trackerColors(key)
    if HEADING[key] and tracked() then return set(TRACKER) end
end

-- == The info panel ==

-- The box of this page is the one round Daylight UI's experience bar.
local function panel(key)
    if starts(key, "frameStyle.") and Daylight.Holds("xpbar") then return set(XP .. " > Appearance") end
    return box(key, "frameStyle.")
end

Rows.PAGES = { ["InfoPanel.meter"] = meters, ["InfoPanel.xp"] = xp, ["InfoPanel.data"] = data, ["UnitFrames.castbars"] = casts, ["UnitFrames.colors"] = colors, ["UnitFrames.extras"] = points, ["Chat.chat"] = chat, ["Skins.rolls"] = rolls,
    ["Nameplates.plates"] = plates, ["Nameplates.target"] = plates, ["Nameplates.bars"] = plates, ["Nameplates.cast"] = plateCasts, ["Nameplates.auras"] = plateAuras,
    ["ActionBars.bars"] = bars, ["cdm.layout"] = cooldowns, ["Buffs.buffs"] = buffs, ["Buffs.debuffs"] = buffs, ["QoL.zone"] = zone, ["QoL.flight"] = flight, ["QoL.loot"] = loot,
    ["QoL.qol"] = function(key) return box(key, "bgFrame.") end, ["InfoPanel.panel"] = panel, ["Quests.tracker"] = tracker, ["Quests.colors"] = trackerColors,
    ["InfoPanel.map"] = minimap, ["Quests.map"] = journal, ["Nameplates.friendly"] = plateIcons, ["Tooltip.tooltip"] = tips }

-- == Gradients ==

local BARS_TOO = { "personal.enabled", "druid.enabled", "healerMana.enabled" }

local function power()
    return anyOn("UnitFrames", FRAMES) or anyOn("UnitFrames", BARS_TOO) or anyOn("Nameplates", { "power", "friendly.power" })
end

local function castBars() return castsAt(ALL) == nil end
-- A plate's cast takes its pairs while that is its fill, and the interrupt's while Interrupt colors is on. Only retail tells which cannot be interrupted.
local function plateCast() return castBars() or Daylight.Setting("Nameplates", "castFill") == "pair" end
local function kick() return on("UnitFrames", "casts.kickColor") or on("Nameplates", "castKickColor") end
local function shielded() return Daylight.Retail() and kick() end
local function swing() return not Daylight.Retail() and on("UnitFrames", "swing.enabled") end

-- Mobs take the threat pairs, and combo points theirs, while that is the color picked for them.
local function threat() return on("Nameplates", "threat") and Daylight.Setting("Nameplates", "threatFill") == "pair" end
local function points(mode) return function() return Daylight.Setting("UnitFrames", "combo.colorMode") == mode end end
local eachPoint = points("points")

-- What draws in a pair of Daylight UI's gradients: whether any of it is on the screen. A pair not named here always may be.
local PAIRS = { MANA = power, RAGE = power, ENERGY = power, FOCUS = power, CAST_INTERRUPTED = castBars, CAST_LOCKED = castBars,
    CAST = plateCast, CHANNEL = plateCast, CAST_WAIT = kick, CAST_SHIELDED = shielded,
    SWING_MAIN = swing, SWING_OFF = swing, SWING_RANGED = swing, SWING_QUEUED = swing, SWING_CLEAVE = swing,
    TIMER_FLIGHT = function() return not ns.FlightLook.On() end,
    THREAT_ON = threat, THREAT_WARN = threat, THREAT_LOST = threat, THREAT_OFFTANK = threat, COMBO = points("gradient") }
for i = 1, 10 do PAIRS["COMBO_" .. i] = eachPoint end

-- Whether a row of the Gradients page changes anything now.
function Rows.PairShown(row)
    local draws = PAIRS[Daylight.PairOf(row.item)]
    return draws == nil or draws()
end

-- Puts the answers on the pages there are now. Again after a page comes. Portrait Icons is one gallery with no row to say it on.
function Rows.Install()
    Daylight.WatchRows(Rows.PAGES)
    Daylight.PageNote("UnitFrames.portraits", Daylight.ClassIconsHeld()
        and "With PenUltimate UI on, class icons picked here show on Daylight UI's own unit frames alone. Friendly nameplates, meters and lists have PenUltimate UI's class and spec symbols, and everywhere else its class portraits. " .. ART
        or nil)
end
