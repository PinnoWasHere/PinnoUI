local stub = require("stub")
local W = require("profiles_world")
local RETAIL = os.getenv("PENULTIMATEUI_GAME") == "retail"

-- The rows of Daylight UI's options while PenUltimate UI draws what they rule (PenUltimateUI/Settings/HeldRows.lua): gray where they do
-- nothing, with words that name where PenUltimate UI has the same setting, and as Daylight UI has them where they work.

local function settle()
    for _ = 1, 6 do stub.RunTimers() end
    stub.RunDrivers()
end

local function world()
    local DUI, ns = W.fresh()
    DUI, ns = W.reload(DUI)
    settle()
    return DUI, ns
end

-- Row key of page id: "gray", "hidden" or "live", and its tooltip.
local function row(DUI, id, key)
    local O = DUI.Options
    local page = O.GetPage(id)
    for _, group in ipairs(page.groups) do
        for _, item in ipairs(group.items) do
            if item.key == key or item.ends and item.ends.on == key then
                local state = O.IsHidden(page, item) and "hidden" or O.IsDisabled(page, item) and "gray" or "live"
                return state, O.Desc(page, item) or ""
            end
        end
    end
    error(id .. " has no row " .. key)
end

-- Each key of list reads state, and its tooltip has words (or none of PenUltimate UI's when nil).
local function all(DUI, id, state, words, list)
    for key in list:gmatch("%S+") do
        local got, tip = row(DUI, id, key)
        T.eq(got, state, id .. ": " .. key)
        if words then
            T.truthy(tip:find(words, 1, true), key .. " says where: " .. tip)
        else
            T.falsy(tip:find("/puui", 1, true), key .. " has Daylight UI's words alone: " .. tip)
        end
    end
end

local METER_GONE = "win.rowHeight win.rowGap win.textSize win.rank win.showTotal win.showRate win.showShare win.showMe win.headerTotal"
    .. " win.barColor win.angled win.angledLeft win.gradient win.trackAlpha win.inGroup win.inCombat win.inInstance win.clickThrough"
local METER_LIVE = "win.mode win.session win.header win.classText win.nameColorBy win.nameColor meters.sameFight"
    .. " meters.backToCurrent meter.onJoin meter.onInstance"

T.test("held rows: the Meters page, for PenUltimate UI's meter and its threat window", function()
    local DUI, ns = world()
    local METERS = "InfoPanel.meter"
    T.truthy(ns.Daylight.Holds("meter:main") and ns.Daylight.Holds("threat"))
    all(DUI, METERS, "gray", "Info & Chat > Damage meters", METER_GONE .. " meter.ownFade media.meter media.meterFont")
    all(DUI, METERS, "live", nil, METER_LIVE)
    all(DUI, METERS, "live", "class symbols", "win.icons")
    all(DUI, METERS, "live", "for reports", "meter.numbers")
    all(DUI, METERS, "gray", "/puui unlock", "meter.detached map.meterSide")
    all(DUI, METERS, "gray", "Info & Chat > Threat > Visibility", "threat.fade.mode")

    -- The width sizes the chat too, while the chat matches the info panel.

    all(DUI, METERS, "live", "sizes the chat", "win.width")
    DUI:Set("Chat", "matchInfo", false)
    all(DUI, METERS, "gray", "Damage meters > Layout", "win.width")

    DUI:GetModule("InfoPanel").ns.MeterOptions.Pick("threat")
    all(DUI, METERS, "gray", "Info & Chat > Threat", "win.rowHeight win.textSize win.rows win.at win.header win.barColor win.trackAlpha win.width")
    all(DUI, METERS, "gray", "Info & Chat > Threat > Visibility", "win.auto")
    all(DUI, METERS, "live", nil, "win.pullLine win.pullColor win.nameColorBy win.nameColor")
end)

T.test("held rows: a window of the player's own has its rows, and what Daylight UI still draws keeps its rows live", function()
    local DUI, ns = world()
    local METERS, MO = "InfoPanel.meter", DUI:GetModule("InfoPanel").ns.MeterOptions
    local id = MO.New("healing")
    settle()
    T.truthy(ns.Daylight.Holds("meter:" .. id))
    MO.Pick(id)
    all(DUI, METERS, "live", nil, "win.mode win.session")
    all(DUI, METERS, "gray", "Damage meters > Visibility", "win.inGroup win.inCombat")

    -- A fight summary is Daylight UI's own window.

    local summary = MO.New("summary")
    settle()
    T.truthy(summary)
    MO.Pick(summary)
    all(DUI, METERS, "live", nil, "win.session win.textSize meter.ownFade media.meter media.meterFont")
    all(DUI, METERS, "gray", "Info & Chat > Threat", "threat.fade.mode")
end)

T.test("held rows: the Experience bar page", function()
    local DUI, ns = world()
    local XP = "InfoPanel.xp"
    T.eq(row(DUI, XP, "xp.gameBar"), "hidden", "the bar is on")
    all(DUI, XP, "gray", "Info & Chat > Experience bar > Gains", "orbs.size orbs.flight orbs.color")
    all(DUI, XP, "gray", "Info & Chat > Experience bar > Appearance", "xp.shell.glowPart")
    all(DUI, XP, "live", nil, "xpGain xp.tipSide rep.enabled")
    all(DUI, XP, "gray", "Info & Chat > Experience bar > Appearance", "media.xp media.xpBack")

    -- The reputation bar in the experience bar's look takes its colors from it. Its text size and border can be its own.

    DUI:Set("InfoPanel", "rep.shell.own", true)
    _G.C_Reputation = { GetWatchedFactionData = function()
        return { name = "Argent Dawn", factionID = 529, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4500 }
    end }
    DUI:Set("InfoPanel", "rep.enabled", true)
    settle()
    ns.RepBar.Draw()
    T.truthy(ns.RepBar.On())
    all(DUI, XP, "gray", "Info & Chat > Experience bar > Appearance", "rep.gradient rep.shell.cornerPx rep.shell.glowPart media.xp")
    all(DUI, XP, "live", nil, "rep.textSize rep.shell.own rep.shell.borderPx rep.shell.borderColor rep.shell.shadowPx rep.enabled rep.width rep.height rep.showName rep.showText")
    T.truthy(ns.Daylight.SettingGone("InfoPanel", "rep.gradient"))
    T.falsy(ns.Daylight.SettingGone("InfoPanel", "rep.height"))
end)

T.test("held rows: the buff bars' texts, and their border under the paper tags", function()
    local DUI, ns = world()
    local AT, TEXT = "Buffs & Auras > Buffs > General", "settings.timeSize settings.countSize settings.textOutline"
    ns.Daylight.SetOwn("buffs.look", "paper")
    settle()
    T.truthy(ns.Buffs.Paper())
    all(DUI, "Buffs.buffs", "gray", AT, TEXT .. " settings.borderPx")
    all(DUI, "Buffs.debuffs", "gray", AT, "settings.debuff.borderPx")
    all(DUI, "Buffs.buffs", "live", nil, "settings.iconSize settings.spacing settings.showTimers")

    ns.Daylight.SetOwn("buffs.look", "plain")
    settle()
    all(DUI, "Buffs.buffs", "gray", AT, TEXT)
    all(DUI, "Buffs.buffs", "live", nil, "settings.borderPx")

    ns.Daylight.SetOwn("buffs.enabled", false)
    settle()
    all(DUI, "Buffs.buffs", "live", nil, TEXT .. " settings.borderPx")
end)

T.test("held rows: the boxes, the loot feed, the flight timer and the zone title in PenUltimate UI's look", function()
    local w = require("banner_world").load()
    local DUI, ns = w.DUI, w.ns
    ns.Daylight.SetOwn("windows.enabled", true)
    for _, look in ipairs({ "flightFrame", "bgFrame", "lootFeedFrame" }) do DUI:Set("QoL", look .. ".global", false) end
    settle()
    T.eq(ns.Shells.State(), "on")
    local LOOT = "lootFeedLeft lootFeedRight lootFeedFrame.heavyBorder lootFeedFrame.cornerPx lootFeedFrame.glowPart"
    local OWN = "borderPx borderAlpha borderColor shadowPx shadowAlpha shadowColor windowAlpha windowTint"
    local function own(at) return (OWN:gsub("%S+", at .. ".%0")) end
    local PANELS, ZONE = "General > Global appearance > Panels", "zoneTitleLineColor zoneTitleGem zoneTitleHaze zoneTitleShine zoneTitleNameSize"
    all(DUI, "QoL.flight", "gray", PANELS, "flightFrame.heavyBorder flightFrame.cornerPx")
    all(DUI, "QoL.flight", "live", nil, own("flightFrame"))
    all(DUI, "QoL.flight", "live", PANELS, "flightFrame.global")
    all(DUI, "QoL.flight", "gray", nil, "flightAccentLine")
    all(DUI, "QoL.flight", "gray", "Text banners > Flight landing", "flightWelcomeSize")
    all(DUI, "QoL.flight", "live", nil, "flightFrame.glowPart flightLabel flightStops")
    if not RETAIL then
        all(DUI, "QoL.qol", "gray", PANELS, "bgFrame.heavyBorder bgFrame.cornerPx")
        all(DUI, "QoL.qol", "live", nil, own("bgFrame"))
    end
    all(DUI, "QoL.loot", "gray", nil, LOOT)
    all(DUI, "QoL.loot", "live", nil, "lootFeed lootFeedBack lootFeedShine lootFeedNameColor lootFeedFlip " .. own("lootFeedFrame"))
    all(DUI, "QoL.zone", "gray", "Text banners > Zone title", ZONE)
    all(DUI, "QoL.zone", "live", nil, "zoneTitleSub zoneTitleCaps zoneTitleHold")

    ns.Daylight.SetOwn("windows.otherOn", false)
    ns.Daylight.SetOwn("banners.enabled", false)
    settle()
    all(DUI, "QoL.flight", "live", nil, "flightFrame.global flightFrame.borderPx flightAccentLine flightWelcomeSize")
    all(DUI, "QoL.loot", "live", nil, LOOT)
    all(DUI, "QoL.zone", "live", nil, ZONE)
end)

T.test("held rows: the data texts' page, while PenUltimate UI's minimap has the strip", function()
    local w = require("minimap_parity").load()
    local DUI, ns = w.DUI, w.ns
    local DATA, AT = "InfoPanel.data", "Info & Chat > Data texts > Texts"
    local GONE = "data.enabled data.count data.labels data.textSize data.numberColor data.slot1 data.slot4"
    T.truthy(ns.Daylight.Minimap.Held())
    T.eq(ns.Workspace.Label("datatexts") .. " > " .. ns.Workspace.TabLabels("datatexts")[1], "Data texts > Texts", "the place the words name")
    all(DUI, DATA, "gray", AT, GONE)
    all(DUI, DATA, "gray", nil, "data.ownFade")
    all(DUI, DATA, "live", nil, "data.goldChars data.soulBag")
    all(DUI, DATA, "live", AT, "media.font")

    ns.Daylight.SetOwn("minimap.enabled", false)
    ns.Minimap.Apply()
    settle()
    all(DUI, DATA, "live", nil, GONE .. " data.ownFade media.font")
end)

T.test("held rows: the Cast Bars page, by the bars Daylight UI still draws", function()
    local DUI, ns = world()
    local CASTS = "UnitFrames.castbars"
    if DUI:Get("UnitFrames", "party.enabled") == true then DUI:Set("UnitFrames", "partyCastbar.enabled", false) end
    all(DUI, CASTS, "gray", "Unit frames > Player frame > Cast bar", "casts.fill casts.classColor")
    all(DUI, CASTS, "gray", "Unit frames > Target frame > Cast bar", "targetCasts.classColor casts.kickStyle")
    all(DUI, CASTS, "gray", "no such mark", "casts.kickMark")
    all(DUI, CASTS, "gray", "on the bar itself", "casts.kickedByPos")
    all(DUI, CASTS, "live", nil, "casts.flash casts.channelTicks casts.kickedBy casts.kickColor")

    -- Daylight UI's own focus frame has its cast bar.

    ns.Daylight.SetOwn("focus.enabled", false)
    settle()
    all(DUI, CASTS, "live", nil, "casts.fill targetCasts.classColor casts.kickStyle casts.kickMark casts.kickedByPos")
    all(DUI, CASTS, "gray", "Unit frames > Player frame > Cast bar", "casts.classColor")
end)

T.test("held rows: the Chat page", function()
    local DUI, ns = world()
    DUI:Set("Chat", "frameStyle.global", false)
    settle()
    T.eq(ns.ChatPanel.State(), "taken")
    all(DUI, "Chat.chat", "gray", "Info & Chat > Chat > Appearance", "topLine frameStyle.glowPart frameStyle.borderColor frameStyle.shadowPx")
    all(DUI, "Chat.chat", "live", nil, "frameStyle.global frameStyle.borderPx matchInfo tabDots")

    DUI:Set("Chat", "sideAlphaOwn", true)
    all(DUI, "Chat.chat", "gray", "Info & Chat > Chat > Appearance", "sideAlphaOwn sideAlpha")

    -- Without PenUltimate UI's windows the whispers have Daylight UI's look, so its rows rule them.

    ns.Daylight.SetOwn("windows.enabled", false)
    settle()
    all(DUI, "Chat.chat", "live", nil, "frameStyle.glowPart frameStyle.borderColor")
end)

T.test("held rows: the Tooltips page, while PenUltimate UI draws the border", function()
    local w = require("tooltips_parity").load("rich")
    local DUI, ns = w.DUI, w.ns
    DUI:Set("Tooltip", "frameStyle.global", false)
    settle()
    T.eq(ns.Tooltips.State(), "on")
    local BORDER = "classBorder borderGradient qualityBorder cardLight frameStyle.heavyBorder frameStyle.borderAlpha frameStyle.borderColor"
    all(DUI, "Tooltip.tooltip", "gray", "General > Global appearance > Panels", BORDER)
    all(DUI, "Tooltip.tooltip", "live", "A card has a health bar of its own", "healthBar barHeight barGradient")
    all(DUI, "Tooltip.tooltip", "live", nil, "frameStyle.global frameStyle.borderPx frameStyle.cornerPx frameStyle.shadowAlpha frameStyle.windowAlpha cardWash")
    ns.Daylight.SetOwn("tooltips.enabled", false)
    settle()
    all(DUI, "Tooltip.tooltip", "live", nil, "classBorder qualityBorder cardLight frameStyle.heavyBorder frameStyle.borderAlpha frameStyle.borderColor")
end)

T.test("held rows: the Minimap page's box, which PenUltimate UI's minimap hides", function()
    local w = require("minimap_parity").load()
    local DUI, ns = w.DUI, w.ns
    DUI:Set("InfoPanel", "map.frameStyle.global", false)
    settle()
    local BOX = "map.frameStyle.global map.frameStyle.borderPx map.frameStyle.borderAlpha map.frameStyle.shadowAlpha map.frameStyle.glowPart map.frameStyle.windowAlpha"
    all(DUI, "InfoPanel.map", "gray", "Info & Chat > Minimap > General", BOX)
    ns.Daylight.SetOwn("minimap.enabled", false)
    settle()
    all(DUI, "InfoPanel.map", "live", nil, BOX)
end)

T.test("held rows: the speech bubbles' rows, while PenUltimate UI draws the bubbles", function()
    local DUI, ns = world()
    all(DUI, "Chat.chat", "gray", "Info & Chat > Chat > Speech bubbles", "bubbleBand bubbleColor bubbleAlpha bubbleCut")
    all(DUI, "Chat.chat", "live", nil, "bubbles bubbleSize")

    ns.Daylight.SetOwn("windows.otherOn", false)
    settle()
    all(DUI, "Chat.chat", "live", nil, "bubbleBand bubbleColor bubbleAlpha bubbleCut")
end)

T.test("held rows: the Nameplates pages", function()
    local DUI, ns = world()
    local BARS = "Nameplates.bars"
    all(DUI, BARS, "gray", "Combat > Enemy nameplates > Body", "healthColor")
    all(DUI, BARS, "gray", "Combat > Enemy nameplates > Rail", "eliteDragon")
    all(DUI, BARS, "live", "for friendly plates", "nameColor levelSize media.levelFont")
    all(DUI, "Nameplates.plates", "live", "for friendly plates", "media.nameFont media.health")
    all(DUI, "Nameplates.target", "live", "Combat > Enemy nameplates > General", "targetStyle")
    all(DUI, BARS, "live", nil, "bossBar rareBar casterBar questBar enemyPlayerBar percent reverseFill")

    -- What PenUltimate UI's settings give back to Daylight UI.

    ns.Daylight.SetOwn("plates.other", { crest = false, faceAlpha = 0 })
    ns.Daylight.SetOwn("plates.target", { targetOutline = true })
    all(DUI, BARS, "live", nil, "healthColor eliteDragon")
    all(DUI, "Nameplates.target", "live", nil, "targetStyle")
end)

T.test("held rows: the quest log's background opacity, while PenUltimate UI draws that background", function()
    local DUI, ns = require("quests_world").load()
    for _, on in ipairs({ true, false }) do
        ns.Daylight.SetOwn("windows.enabled", on)
        settle()
        all(DUI, "Quests.map", on and "gray" or "live", on and "Global appearance > Panels" or nil, "journalOpacity")
    end
end)

T.test("held rows: with PenUltimate UI off every row is as Daylight UI has it", function()
    local DUI, ns = world()
    ns.Daylight.SetOwn("enabled", false)
    settle()
    all(DUI, "InfoPanel.meter", "live", nil, METER_GONE .. " " .. METER_LIVE .. " meter.numbers meter.ownFade media.meter meter.detached win.width")
    all(DUI, "InfoPanel.xp", "live", nil, "orbs.size xp.shell.glowPart xpGain xp.tipSide")
    all(DUI, "UnitFrames.castbars", "live", nil, "casts.fill casts.kickMark casts.kickStyle casts.kickedByPos")
    all(DUI, "Chat.chat", "live", nil, "topLine")
    all(DUI, "Nameplates.bars", "live", nil, "healthColor eliteDragon nameColor levelSize")
    T.eq(row(DUI, "InfoPanel.xp", "xp.gameBar"), "hidden")
    DUI:Set("InfoPanel", "xp.enabled", false)
    T.eq(row(DUI, "InfoPanel.xp", "xp.gameBar"), "live")
end)

T.test("held rows: every place the words name is a page and a section of PenUltimate UI's settings", function()
    local DUI, ns = world()
    local places = {}
    for _, group in ipairs(ns.WorkspaceSpine.GROUPS) do
        for _, id in ipairs(group.items) do
            for _, tab in ipairs(ns.Workspace.TabLabels(id)) do
                places[group.label .. " > " .. ns.Workspace.Label(id) .. " > " .. tab] = true
            end
        end
    end
    local seen = 0
    for id in pairs(ns.HeldRows.PAGES) do
        local page = DUI.Options.GetPage(id)
        for _, pick in ipairs(id == "InfoPanel.meter" and { "main", "threat" } or { "main" }) do
            DUI:GetModule("InfoPanel").ns.MeterOptions.Pick(pick)
            for _, group in ipairs(page and page.groups or {}) do    -- AccentRows names pages of modules not loaded here
                for _, item in ipairs(group.items) do
                    local where = (DUI.Options.Desc(page, item) or ""):match("in /puui: (.-)%.%f[%s%z]")
                    if where then
                        seen = seen + 1
                        for place in (where .. ", "):gmatch("(.-), ") do T.truthy(places[place], tostring(item.key) .. ": " .. place) end
                    end
                end
            end
        end
    end
    T.truthy(seen > 60, "rows with a place: " .. seen)
end)

T.test("held rows: the quest tracker's box and headings, while PenUltimate UI draws them", function()
    local DUI, ns = require("quests_world").load()
    DUI:Set("Quests", "box", true)
    for _, mode in ipairs({ "headerMode", "headerLineMode", "zoneMode" }) do DUI:Set("Quests", "colors." .. mode, "custom") end
    for _, on in ipairs({ true, false }) do
        ns.Daylight.SetOwn("windows.enabled", on)
        settle()
        all(DUI, "Quests.tracker", on and "gray" or "live", on and "Global appearance > Panels" or nil, "frameStyle.global")
        all(DUI, "Quests.colors", on and "gray" or "live", on and "Windows > Windows > Quest tracker" or nil, "colors.headerMode colors.header colors.headerLineMode colors.zone")
        all(DUI, "Quests.colors", "live", nil, "colors.titleMode colors.objective colors.count colors.done colors.barMode")
    end
end)

T.test("held rows: the info panel's box, which is Daylight UI's experience bar's", function()
    local DUI, ns = world()
    all(DUI, "InfoPanel.panel", "gray", "Info & Chat > Experience bar > Appearance", "frameStyle.global")
    ns.Daylight.SetOwn("xp.enabled", false)
    settle()
    all(DUI, "InfoPanel.panel", "live", nil, "fade.mode")
    local state = row(DUI, "InfoPanel.panel", "frameStyle.global")
    T.eq(state, "live")
end)

T.test("held rows: the unit frames' colors, and those a frame reads once it has Daylight UI's prediction colors", function()
    local DUI, ns = world()
    DUI:Set("UnitFrames", "personal.enabled", false)
    for _, unit in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "party", "raid", "boss", "arena" }) do
        if DUI:Get("UnitFrames", unit .. ".enabled") then DUI:Set("UnitFrames", unit .. ".enabled", false) end
    end
    for _, key in ipairs({ "player", "target", "party" }) do ns.Daylight.SetOwn(key .. ".enabled", true) end
    settle()
    local HEALS = "colors.healColor colors.absorbColor"
    all(DUI, "UnitFrames.colors", "gray", "Unit frames > Player frame > Appearance", HEALS .. " colors.ghostDelay")
    all(DUI, "UnitFrames.colors", "gray", "Unit frames > Party > States", "colors.dead colors.offline")
    all(DUI, "UnitFrames.colors", "live", nil, "colors.tapped colors.overheal")
    T.truthy(ns.Player.Target.Set("predict.source", "daylight"))
    all(DUI, "UnitFrames.colors", "live", nil, HEALS)
    all(DUI, "UnitFrames.colors", "gray", "Unit frames > Player frame > Appearance", "colors.ghostDelay")
end)
