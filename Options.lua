-- PenUltimate UI's module: its settings, its options page, and repainting when they change.

local _, ns = ...
if not ns.ready then return end

local DUI, Frames, Style = ns.DUI, ns.Frames, ns.Style
local PL = Style.PLATES
local MINIMAP = Style.MINIMAP
local BUFFS = Style.BUFFS
local PAPER = Style.AURA.paper
local TOTEMS = Style.TOTEMS
local DRUID, PERSONAL = Style.DRUID, Style.PERSONAL
local PORTRAIT = Style.PORTRAIT
local COMBO = Style.COMBO
local COMBO_PLATE = Style.COMBO_PLATE
local BORDER = Style.WINDOW_RAIL.border.size         -- the chat's and the meters' border, every box's default

local function copy(c) return { c[1], c[2], c[3] } end

local DEFAULTS = {
    enabled = true,
    -- The meter module: on means PenUltimate UI draws Daylight UI's meter windows. Each window's
    -- own settings live in instances["meter.<id>"] (Layout.Store).
    meter = { enabled = true },
    -- The threat module: on means PenUltimate UI draws Daylight UI's threat window
    -- (instances.threat, Threat.lua).
    threat = { enabled = true },
    -- The chat module: on means PenUltimate UI dresses Daylight UI's chat (instances.chat, ChatPanel.lua).
    chat = { enabled = true },
    -- The experience bar: on means PenUltimate UI's bar stands in for Daylight UI's (XPBar.lua).
    xp = { enabled = true },
    -- The action button border: on means Daylight UI's action bar look is held at a flat
    -- edge (ActionBars.lua). border is "ink", "graphite", "class" or "custom" (borderCustom),
    -- borderSize whole px. style is the bars' own look (Study 071): "lean" (Leaning keys), "page" (Comic page), "cut" (Cut corners)
    -- or "plain", that border with a paper tag. lineColor and lineSize (px) are the white line round a key or a page, inkSize the ink inside
    -- a key's line, litColor the line of a spell that lights up, tagText the key on its tag; tagColor, unset, is gold, and paper on a plain button.
    -- pageColor and pageAlpha are the comic page's ground; the color, unset, is the blue of a raised strip in PenUltimate UI's windows.
    -- cdm draws the Cooldown Manager's icons in the same shape (CooldownKeys.lua): buffColor the line while a buff runs, tabColor, tabText
    -- and tabSize (a share of the icon) the tab with its time, buffSweep the sweep under it, raySize (times the drawn size), rayAlpha and
    -- rayTime (ms) a lit spell's rays, flashColor, flashAlpha and flashTime (ms) the light of one that is ready, leftColor and leftSize
    -- (px) the line that runs out with a strike's time.
    -- panelColor ({ r, g, b }) and panelAlpha (0-1) hold the bar panel's fill once set; unset,
    -- the player's own Daylight UI fill stands. panelBorder draws PenUltimate UI's border round each
    -- panel: panelBorderColor "ink", "graphite", "class" or "custom" (panelBorderCustom), its opacity
    -- (0-1) and size (px).
    actionbars = { enabled = true, style = "lean", lineColor = copy(Style.COMIC.white), lineSize = 2, inkSize = 2, pageAlpha = 1,
        litColor = copy(Style.COMIC.gold), tagText = copy(Style.COMIC.ink), border = "ink", borderCustom = copy(Style.COMIC.ink), borderSize = Style.COMIC.slot,
        panelBorder = false, panelBorderColor = "ink", panelBorderCustom = copy(Style.COMIC.ink),
        panelBorderAlpha = 1, panelBorderSize = BORDER,
        cdm = true, buffColor = copy(Style.COMIC.gold), tabColor = copy(Style.COMIC.paper), tabText = copy(Style.COMIC.ink), tabSize = 0.36,
        buffSweep = false, raySize = 1, rayAlpha = 1, rayTime = 500, flashColor = copy(Style.COMIC.white), flashAlpha = 0.6, flashTime = 300,
        leftColor = copy(Style.COMIC.gold), leftSize = 4 },
    -- The player frame: on means PenUltimate UI's frame stands in for Daylight UI's (Player.lua). It
    -- has no row here; its switch is in the Player frame page's header in PenUltimate UI's settings (D15 Q4).
    player = { enabled = true },
    -- The target frame: on means PenUltimate UI's target frame stands in for Daylight UI's (Player.lua,
    -- docs/tasks/p1-target.yaml). Its switch is in the Target frame page's header.
    target = { enabled = true },
    -- The target of target: on means PenUltimate UI's stands in for Daylight UI's (TargetTarget.lua,
    -- docs/tasks/p1-tot.yaml). Its page owns the switch.
    targettarget = { enabled = true },
    -- The focus: on means PenUltimate UI's stands in for Daylight UI's (Focus.lua,
    -- docs/tasks/p2-secondary.yaml). Its page owns the switch.
    focus = { enabled = true },
    -- The focus's target: on means PenUltimate UI's stands in for Daylight UI's Focus Target (FocusTarget.lua,
    -- docs/tasks/lane-look-focustarget.yaml). On by default (owner, 2026-12-31), at its existing
    -- default spot (32 px right of the focus frame, FocusTarget.lua's GAP). A profile that never
    -- set focustarget.enabled picks this up; an explicit earlier off stays off. Its page owns the
    -- switch.
    focustarget = { enabled = true },
    -- Healer Mana: on means PenUltimate UI's rows stand in for Daylight UI's healer mana list
    -- (HealerMana.lua). Its page owns the switch, and its other settings are in instances.healermana (Layout.Store).
    -- On where Daylight UI has its list on, retail alone. A profile from before keeps it off with its group frames off (Former.Bring).
    healerMana = { enabled = ns.Daylight.Retail() },
    -- The pet: on means PenUltimate UI's stands in for Daylight UI's (Pet.lua,
    -- docs/tasks/p2-secondary.yaml). Its page owns the switch.
    pet = { enabled = true },
    -- The flag and orb carriers: on means PenUltimate UI's stand in for Daylight UI's PvP frames (Carriers.lua,
    -- docs/tasks/lane-look-pvp.yaml). Their page owns the switch.
    arena = { enabled = true },
    -- The boss frames (Study 078, retail only): on means PenUltimate UI's five stand in for Daylight UI's
    -- (Boss.lua). On by default (owner, 2026-12-31): a profile that never set boss.enabled picks
    -- this up through the ordinary defaults merge; an explicit off from before stays off. Its
    -- page owns the switch.
    boss = { enabled = true },
    -- The Party page owns this switch. The secure header is built on first use.
    party = { enabled = true },
    -- The Raid page owns this switch. The secure headers are built on first use. size is the
    -- raid size the page edits and /dui test shows: 10, 20 or 40.
    raid = { enabled = true, size = 20 },
    -- Enemy nameplates (Plates.lua, docs/tasks/p2-plates.yaml). Their page owns the
    -- switch. body "D" (Quiet Current) or "C" (Chromatic Tile); colors { r, g, b }, alphas 0-1,
    -- sizes reference px on the study's 16 px body.
    plates = {
        enabled = true, body = "C", bodyCut = PL.comic.cut, threatLook = "off", targetOutline = false,
        wellColor = PL.well.color, wellAlpha = PL.well.alpha, faceAlpha = PL.face.alpha, faceTexture = "Flat",
        threatAlpha = PL.face.alpha, track = PL.face.track,
        hatch = false, hatchColor = PL.hatch.color, hatchAlpha = PL.hatch.alpha,
        toneSource = "auto", toneCustom = Style.COMIC.tone.dark, toneAlpha = 0, tonePitch = PL.comic["tone.pitch"],
        shineColor = Style.COMIC.shine.color, shineAlpha = Style.COMIC.shine.alpha, shineSize = PL.comic["shine.size"],
        shineY = PL.comic["shine.y"], slantColor = Style.COMIC.ink, slantAlpha = 1, slantSize = PL.comic["slant.size"],
        fadeAlpha = Style.COMIC.fade.alpha, fadeWidth = PL.fade.width,
        keylineColor = Style.COMIC.keyline.color, keylineAlpha = 0, keylineSize = PL.comic["keyline.size"],
        edgeSource = "custom", edgeCustom = PL.edge.color, edgeSize = PL.edge.size, edgeAlpha = PL.edge.alpha,
        bloomAlpha = PL.bloom.alpha, bloomSize = PL.bloom.size,
        shadowColor = PL.shadow.color, shadowAlpha = PL.shadow.alpha, shadowSize = PL.shadow.size,
        rail = true, railHeight = PL.rail.height, railCut = PL.rail.cut,
        railWellColor = PL.rail.well.color, railWellAlpha = PL.rail.well.alpha,
        railEdgeSize = PL.rail.edge.size, railEdgeAlpha = PL.rail.edge.alpha,
        levelWidth = PL.level.width, levelWellColor = PL.level.well.color, levelWellAlpha = PL.level.well.alpha,
        levelOn = "box", levelInk = PL.level.text, levelSource = "daylight", levelColor = PL.level.ink, levelAlpha = PL.level.alpha, levelSize = PL.level.size,
        nameColor = PL.name.ink, nameAlpha = PL.name.alpha, nameSize = PL.name.size,
        crest = true, crestSize = PL.crest.size, crestAlpha = PL.crest.alpha,
        crestWellColor = PL.crest.well.color, crestWellAlpha = PL.crest.well.alpha,
        bloomSource = "edge", bloomColor = PL.bloom.custom, bloomSpread = 0,
        railWidth = "fit", railLength = PL.rail.length, railOverhangLeft = 0, railOverhangRight = 0,
        railX = 0, railY = 0, showGuild = false,
        ghost = true, ghostColor = PL.ghost.color, ghostAlpha = PL.ghost.alpha, ghostDelay = PL.ghost.delay,
        questSource = "daylight", questColor = PL.quest, questAlpha = PL.face.alpha,
        ghostStyle = "drain", faceSource = "solid", faceLight = PL.face.light, faceDark = PL.face.dark,
        auraLook = "paper", auraInk = copy(PAPER.ink), auraLine = PAPER.line, auraRim = PAPER.rim, auraColor = copy(PAPER.color), ccBeside = true, auraNone = copy(PAPER.none),
        auraAlpha = PAPER.alpha, auraTag = PAPER.tag, auraText = copy(PAPER.text), auraCountColor = copy(PAPER.countColor),
        auraCount = PAPER.count, auraDrain = copy(PAPER.drain), auraDrainAlpha = PAPER.drainAlpha, auraEase = PAPER.ease,
        castLook = "comic", castDotsColor = Style.CAST.dots.color, castDots = Style.CAST.dots.alpha,
        castBurstColor = Style.CAST.burst.color, castBurst = Style.CAST.burst.alpha, castBurstSize = PL.cast.burst,
    },
    -- The minimap (Study 035, Minimap.lua): on means PenUltimate UI holds Daylight UI's map size,
    -- square shape and built-in data strip off, and draws the map's border and its own strip.
    -- questList holds Daylight UI's quest list as wide as the drawn map while the minimap is on. size is in
    -- Daylight UI's units. Look defaults come from Style.MINIMAP. Colors are { r, g, b }, alphas 0-1, sizes, gap and height physical px. A
    -- border's color is "class" or "custom" (its Custom color).
    -- joined: the quest list is one window with the map, columnHeight UI units tall in all (0: three quarters of the screen), and the
    -- damage meter lies in it (meterPlace: "anchor" at the bottom, "drawer" sliding down from it, "own" not at all) meterHeight units tall
    -- (Column.lua). drawer: whether it is out. columnLines: the lines that size it. strip: the data texts under the map.
    minimap = { enabled = true, size = ns.Geometry.ScreenUnits(326), questList = true, strip = true,
        joined = false, columnHeight = 0, meterPlace = "anchor", meterHeight = 268, drawer = false, columnShadow = 0, columnLines = true,
        mapBorderColor = "custom", mapBorderCustom = copy(Style.COMIC.ink), mapBorderAlpha = 1, mapBorderSize = BORDER,
        stripBorderColor = "custom", stripBorderCustom = copy(Style.COMIC.ink), stripBorderAlpha = 1,
        stripBorderSize = BORDER,
        wellColor = copy(MINIMAP.well), wellAlpha = 1,
        shadowColor = copy(MINIMAP.shadow), shadowAlpha = Style.COMIC.drop.alpha, shadowSize = 0,
        dividerColor = copy(MINIMAP.divider), dividerAlpha = 0.8, dividerSize = 1, dividerInset = 5,
        textColor = copy(MINIMAP.text), textAlpha = 1, textSize = 16, textFont = MINIMAP.font,
        stripShadowColor = copy(MINIMAP.shadow), stripShadowAlpha = Style.COMIC.drop.alpha, stripShadowSize = 0,
        gap = 10, height = 24, buttonColor = copy(MINIMAP.text), mailSize = 30, mailColor = copy(MINIMAP.mail), mailAlpha = 1 },
    -- The standalone buff and debuff bars (Study 041-A B; Buffs.lua): on means PenUltimate UI paints
    -- Daylight UI's bars through me.Paint("aura"). Look defaults come from
    -- Style.BUFFS. Colors are { r, g, b }, alphas 0-1. timeSize and stacksSize are logical units
    -- in the buttons' scale; shadowSpread and shadowDrop are physical px. edgeSource is "category"
    -- (Daylight UI's own color) or "custom" (edgeColor over it, buffs only); neither claims. look "paper" (Study 071 B, as the
    -- unit frames' auras) draws the paper values, sizes in shares of the icon, and "daylight" the rest.
    buffs = { enabled = true, look = "paper", paperInk = copy(PAPER.ink), paperLine = PAPER.line, paperRim = PAPER.rim,
        paperColor = copy(PAPER.color), paperAlpha = PAPER.alpha, paperTag = PAPER.tag, paperText = copy(PAPER.text),
        paperCountColor = copy(PAPER.countColor), paperCount = PAPER.count, paperDrain = copy(PAPER.drain),
        paperDrainAlpha = PAPER.drainAlpha, edgeSource = "custom", edgeColor = copy(Style.COMIC.ink), edgeAlpha = 1,
        shadowColor = copy(BUFFS.shadow), shadowAlpha = BUFFS.shadowAlpha, shadowSpread = BUFFS.shadowSpread,
        shadowDrop = BUFFS.shadowDrop,
        swipe = true, swipeColor = copy(BUFFS.swipe), swipeAlpha = BUFFS.swipeAlpha, shadeAlpha = BUFFS.shade,
        font = BUFFS.font, outline = BUFFS.outline, timeSize = BUFFS.timeSize,
        stacksSize = BUFFS.stacksSize, stacksColor = copy(BUFFS.stacks), stacksAlpha = 1 },
    -- The totem timers (Totems.lua): on means PenUltimate UI draws them on layers of its own. look "paper"
    -- (Study 082 A, as the buffs' tags) draws the paper values, sizes in shares of the icon, and
    -- "graphite" (Study 042-B B) the rest, a housing round Daylight UI's timers. Its defaults come from
    -- Style.TOTEMS. Colors are { r, g, b }, alphas 0-1, sizes physical px. Each element's
    -- color <element> is the tag's and the rim's under paper; the housing's pigment is a pair, <element> to
    -- <element>End, and its glow <element>Glow. The elements' colors are filled in below.
    totems = { enabled = true, look = "paper", paperInk = copy(PAPER.ink), paperLine = PAPER.line, paperRim = PAPER.rim,
        paperColor = copy(PAPER.color), paperAlpha = PAPER.alpha, paperTag = PAPER.tag, paperText = copy(PAPER.text),
        paperDrain = copy(PAPER.drain), paperDrainAlpha = PAPER.drainAlpha, paperEase = PAPER.ease,
        edgeColor = copy(TOTEMS.edge), edgeAlpha = 1, edgeSize = TOTEMS.edgeSize,
        pigment = true, pigmentAlpha = 1, pigmentSize = TOTEMS.pigmentSize,
        glowAlpha = TOTEMS.glowAlpha, glowSize = TOTEMS.glowSize,
        shadowColor = copy(TOTEMS.shadow), shadowAlpha = TOTEMS.shadowAlpha, shadowSpread = TOTEMS.shadowSpread,
        shadowDrop = TOTEMS.shadowDrop },
    -- Daylight UI's druid form bars (Study 042-B A; DruidBars.lua): on means PenUltimate UI dresses
    -- each row after Daylight UI lays it out. On by default (owner, 2026-12-31): it repaints
    -- Daylight UI's own rows in place, so there is no position of its own to collide with
    -- anything. A profile that never set druidBars.enabled picks this up; an explicit earlier
    -- off stays off. Look defaults come from Style.DRUID.
    -- Colors are { r, g, b }, alphas 0-1, sizes physical px. edgeSource is "resource" (each row's
    -- start color) or "custom" (edgeColor). <resource>Start and <resource>End are each fill's pair.
    druidBars = { enabled = true, wellColor = copy(DRUID.well), wellAlpha = DRUID.wellAlpha,
        edgeSource = "custom", edgeColor = copy(DRUID.edge), edgeAlpha = DRUID.edgeAlpha,
        edgeSize = DRUID.edgeSize, lean = DRUID.lean,
        lineColor = copy(DRUID.line), lineAlpha = DRUID.lineAlpha, lineSize = DRUID.lineSize,
        toneColor = copy(DRUID.tone), toneAlpha = DRUID.toneAlpha, tonePitch = DRUID.tonePitch,
        glowAlpha = DRUID.glowAlpha, glowSpread = DRUID.glowSpread, glowSoft = DRUID.glowSoft,
        shadowColor = copy(DRUID.shadow), shadowAlpha = DRUID.shadowAlpha, shadowSpread = DRUID.shadowSpread,
        shadowDrop = DRUID.shadowDrop, shadowSoft = DRUID.shadowSoft,
        hatchColor = copy(DRUID.hatch), hatchAlpha = DRUID.hatchAlpha, fillAlpha = DRUID.fillAlpha, fillTexture = "Flat",
        manaStart = copy(DRUID.pairs.mana[1]), manaEnd = copy(DRUID.pairs.mana[2]),
        rageStart = copy(DRUID.pairs.rage[1]), rageEnd = copy(DRUID.pairs.rage[2]),
        energyStart = copy(DRUID.pairs.energy[1]), energyEnd = copy(DRUID.pairs.energy[2]) },
    -- Daylight UI's personal display (Study 102; Personal.lua): on means PenUltimate UI draws it. Its place, sizes, texts and which bars show stay
    -- Daylight UI's settings. Look defaults come from Style.PERSONAL.
    personal = { enabled = true, wellColor = copy(PERSONAL.well), wellAlpha = PERSONAL.wellAlpha,
        edgeColor = copy(PERSONAL.edge), edgeAlpha = PERSONAL.edgeAlpha, edgeSize = PERSONAL.edgeSize,
        lineColor = copy(PERSONAL.line), lineAlpha = PERSONAL.lineAlpha, lineSize = PERSONAL.lineSize,
        toneColor = copy(PERSONAL.tone), toneAlpha = PERSONAL.toneAlpha, tonePitch = PERSONAL.tonePitch,
        shineColor = copy(PERSONAL.shine), shineAlpha = PERSONAL.shineAlpha, shineSize = PERSONAL.shineSize,
        slashColor = copy(PERSONAL.slash), slashAlpha = PERSONAL.slashAlpha, slashSize = PERSONAL.slashSize,
        fadeAlpha = PERSONAL.fadeAlpha, fadeWidth = PERSONAL.fadeWidth },
    -- Combo points on PenUltimate UI's Target (Study 042-B C; Combo.lua): Daylight UI's own row laid out
    -- on the Target and dressed in C's look. It ships on (D28), with the Target; the Target page's
    -- Combo points tab owns the switch. Look defaults come from Style.COMBO. Colors are { r, g, b }, alphas 0-1; edge,
    -- glow and drop sizes and the hatch's spacing (hatchPitch) physical px; track a part of the
    -- pip's inside. glowSource is "pigment" (Daylight UI's combo color) or "custom" (glowColor).
    -- Daylight UI's nameplate row wears the look on every plate PenUltimate UI draws. It has values of its
    -- own, the plate* keys from Style.COMBO_PLATE: plateWidth is its share of the width of the bar's
    -- bottom border, and plateX and plateY move it from its seat under it, in physical px. No number is
    -- drawn (owner, 2026-12-18): saved label, labelColor, labelAlpha, labelSize, font and outline
    -- keys are read by nothing.
    combo = { enabled = true,
        plateHousingColor = copy(COMBO_PLATE.housing), plateHousingAlpha = COMBO_PLATE.housingAlpha,
        plateEdgeColor = copy(COMBO_PLATE.edge), plateEdgeAlpha = COMBO_PLATE.edgeAlpha, plateEdgeSize = COMBO_PLATE.edgeSize,
        plateShadowColor = copy(COMBO_PLATE.shadow), plateShadowAlpha = COMBO_PLATE.shadowAlpha,
        plateShadowSpread = COMBO_PLATE.shadowSpread, plateShadowDrop = COMBO_PLATE.shadowDrop,
        plateTrack = COMBO_PLATE.track, plateTrackAlpha = COMBO_PLATE.trackAlpha,
        plateHatch = true, plateHatchColor = copy(COMBO_PLATE.hatch), plateHatchAlpha = COMBO_PLATE.hatchAlpha,
        plateHatchPitch = COMBO_PLATE.hatchPitch,
        plateGlowSource = "pigment", plateGlowColor = copy(COMBO_PLATE.pigment), plateGlowAlpha = COMBO_PLATE.glowAlpha,
        plateGlowSize = COMBO_PLATE.glowSize,
        plateWidth = COMBO_PLATE.width, plateX = COMBO_PLATE.x, plateY = COMBO_PLATE.y,
        housingColor = copy(COMBO.housing), housingAlpha = COMBO.housingAlpha,
        edgeColor = copy(COMBO.edge), edgeAlpha = COMBO.edgeAlpha, edgeSize = COMBO.edgeSize,
        shadowColor = copy(COMBO.shadow), shadowAlpha = COMBO.shadowAlpha, shadowSpread = COMBO.shadowSpread,
        shadowDrop = COMBO.shadowDrop,
        track = COMBO.track, trackAlpha = COMBO.trackAlpha,
        hatch = true, hatchColor = copy(COMBO.hatch), hatchAlpha = COMBO.hatchAlpha, hatchPitch = COMBO.hatchPitch,
        glowSource = "pigment", glowColor = copy(COMBO.pigment), glowAlpha = COMBO.glowAlpha, glowSize = COMBO.glowSize },
    -- Class portraits beside the Player, Target, Party and PvP frames (Portrait.lua): Party and PvP
    -- frames wear them from the start, the Player and the Target have the eye panel instead. Look defaults come from Style.PORTRAIT and
    -- the owner's selection. Sizes, gaps and offsets are reference px. edgeSource is "ink", "class"
    -- (the unit's class or reaction color), "graphite", "ivory" or "custom" (edgeColor).
    -- fallback is what a unit with no class art shows: "face" (the game's portrait), "empty"
    -- (the housing alone) or "hide". Each unit has a switch, side, alignment, size, gap,
    -- artwork opacity and tint (white leaves the art as drawn) and offsets.
    portraits = { enabled = true, collection = PORTRAIT.collection, shape = PORTRAIT.shape, cut = PORTRAIT.cut,
        mirror = true, fallback = "face",
        housingColor = copy(PORTRAIT.housing.color), housingAlpha = PORTRAIT.housing.alpha,
        edgeSource = "ink", edgeColor = copy(PORTRAIT.edge.graphite), edgeAlpha = PORTRAIT.edge.alpha,
        edgeSize = PORTRAIT.edge.size,
        keylineColor = copy(PORTRAIT.keyline.color), keylineAlpha = PORTRAIT.keyline.alpha, keylineSize = PORTRAIT.keyline.size,
        player = false, playerSide = "right", playerAlign = "top", playerSize = PORTRAIT.size,
        playerGap = PORTRAIT.tagGap, playerAlpha = PORTRAIT.alpha, playerTint = copy(PORTRAIT.tint), playerX = 0, playerY = 0,
        playerLayer = ns.Layers.DEFAULT, targetLayer = ns.Layers.DEFAULT,
        target = false, targetSide = "left", targetAlign = "top", targetSize = PORTRAIT.size,
        targetGap = PORTRAIT.tagGap, targetAlpha = PORTRAIT.alpha, targetTint = copy(PORTRAIT.tint), targetX = 0, targetY = 0,
        party = true, partySide = "left", partyAlign = "center", partySize = PORTRAIT.party.size,
        partyGap = PORTRAIT.party.gap, partyAlpha = PORTRAIT.party.alpha, partyTint = copy(PORTRAIT.tint),
        partyX = 0, partyY = 0,
        arena = true, arenaSide = "right", arenaAlign = "center", arenaSize = PORTRAIT.size,
        arenaGap = PORTRAIT.gap, arenaAlpha = PORTRAIT.alpha, arenaTint = copy(PORTRAIT.tint), arenaX = 0, arenaY = 0 },
    -- The Chromatic window (Study 044-045 B; Windows.lua): on means PenUltimate UI dresses the Daylight UI
    -- windows Style.WINDOW.hosts names. One shared look (D18), which follows Global
    -- appearance but for its opacity (D42). Style.WindowSettings names the settings.
    windows = (function()
        local d = Style.WindowSettings(function(k) return ns.Links.Of("windows", k) ~= nil end)
        d.enabled = true
        return d
    end)(),
    -- The tooltips' border (Tooltips.lua): on means every tooltip Daylight UI draws takes the
    -- shared window border, while the windows are on too. The border's settings
    -- are the windows' border tokens under the same names (Style.WINDOW's "border" row).
    tooltips = (function()
        local w = Style.WindowDefaults()
        return { enabled = true, borderSource = w.borderSource, borderColor = w.borderColor,
            borderAlpha = w.borderAlpha, borderSize = w.borderSize }
    end)(),
    -- Daylight UI's text banners (Banners.lua, D21): on means they take PenUltimate UI's cards, font and colors. On, as the owner
    -- asked. Style.BannerDefaults names the settings.
    banners = Style.BannerDefaults(),
    -- The line of Daylight UI's data bar (DataBar.lua, D22). Style.DataBarDefaults names the settings.
    databar = Style.DataBarDefaults(),
    -- Daylight UI's AFK screen (AfkLook.lua): on means it is drawn as a comic page.
    afk = { enabled = true },
    -- The combat text (CombatText.lua): on means PenUltimate UI writes your hits, what you take and your healing. Style.CombatTextDefaults names
    -- the settings.
    combattext = Style.CombatTextDefaults(),
    -- The speech bubbles (Shells.lua, Bubble.lua), drawn with the windows' other boxes. Style.BubbleDefaults names the settings.
    bubbles = Style.BubbleDefaults(),
}
for _, e in ipairs(TOTEMS.elements) do
    DEFAULTS.totems[e.key], DEFAULTS.totems[e.key .. "End"] = copy(e.lo), copy(e.hi)
    DEFAULTS.totems[e.key .. "Glow"] = copy(e.lo)
end

-- The defaults share no table with Style, whose colors change with the color preset (Look/Palette.lua).

local function own(t)
    local out = {}
    for k, v in pairs(t) do out[k] = type(v) == "table" and own(v) or v end
    return out
end
DEFAULTS = own(DEFAULTS)
ns.DEFAULTS = DEFAULTS

local groups = {
    { label = "PenUltimate UI", items = {
        { type = "toggle", key = "enabled", label = "Enabled",
          desc = "Draws PenUltimate UI's look. Off gives you Daylight UI's own look back at once." },
        { type = "toggle", key = "meter.enabled", label = "PenUltimate UI meter",
          desc = "PenUltimate UI's damage meter in place of Daylight UI's. Off brings Daylight UI's meter back as it was." },
        { type = "toggle", key = "threat.enabled", label = "PenUltimate UI threat",
          desc = "PenUltimate UI's threat window in place of Daylight UI's. Off brings Daylight UI's threat window back as it was." },
        { type = "toggle", key = "chat.enabled", label = "PenUltimate UI chat",
          desc = "PenUltimate UI's panel and text on Daylight UI's chat. Off gives Daylight UI's chat look back as it was." },
        { type = "toggle", key = "xp.enabled", label = "PenUltimate UI experience bar",
          desc = "PenUltimate UI's experience bar in place of Daylight UI's. Off brings Daylight UI's back as it was." },
        { type = "toggle", key = "actionbars.enabled", label = "PenUltimate UI action bar border",
          desc = "A flat black ink border on Daylight UI's action buttons. Off, or changing the border in Daylight UI, gives your own values back." },
        { type = "toggle", key = "minimap.enabled", label = "PenUltimate UI minimap",
          desc = "Daylight UI's minimap as a square with a thick black ink border, and its data texts on a strip below it. Off gives Daylight UI's map back as it was." },
        { type = "button", label = "Open PenUltimate UI settings",
          desc = "PenUltimate UI's own settings window: meters, their layout, rows, look and visibility.",
          func = function() ns.Workspace.Open() end },
    } },
}

local pages = { { id = "main", label = "PenUltimate UI",
    desc = "PenUltimate UI on Daylight UI's frames.", groups = groups } }

local function holdClassIcons()
    ns.Daylight.HoldClassIcons(Frames.On() and ns.Portrait.Get("collection") or nil)
end

-- Brings the saved settings up to date and the colors to them. A player new to PenUltimate UI is greeted first: Bring marks the settings as seen.
local function settle()
    if ns.mod then ns.Answers.Greet(ns.mod.db) end
    ns.Former.Bring(ns.mod and ns.mod.db)
    if ns.Palette.Sync() then ns.Links.Recolored() end
end

-- Runs work() on the player's settings, also before Daylight UI brings the module up: its other modules may come first.
local early
function ns.Early(work)
    if ns.mod then return work() end
    if not early then early = { db = ns.Daylight.Settings() } end
    ns.mod = early
    ns.Daylight.Run(function()
        if not early.settled then
            early.settled = true
            settle()
        end
        work()
    end)
    ns.mod = nil
end

-- Every module takes its pieces or gives them back, as the switches say now, step by step. The portraits take PenUltimate UI's
-- switch into their snapshot out of combat, with the frames' layout.
local STEPS = {
    function()
        settle()
        holdClassIcons()
        ns.HeldRows.Install()
        if ns.Portrait then ns.Portrait.Apply() end
        ns.Daylight.HoldAccent(Frames.On())
        ns.Media.ApplyGeneral()
        Frames.Refresh()
        ns.Meter.Apply()
        ns.Threat.Apply()
        ns.ChatPanel.Request()
        ns.XPBar.Apply()
    end,
    function()
        ns.Player.Apply()
        ns.Player.Target.Apply()
        ns.Combo.Apply()
        ns.Player.TargetTarget.Apply()
        ns.Player.Focus.Apply()
        ns.Player.FocusTarget.Apply()
        ns.Player.Pet.Apply()
        ns.Player.Arena.Apply()
        if ns.Player.Boss then ns.Player.Boss.Apply() end
    end,
    function() ns.Party.Apply() end,
    function()
        ns.Raid.Apply()
        ns.HealerMana.Apply()
    end,
    function()
        ns.ActionBars.Apply()
        ns.Plates.Apply()
        ns.PlateAuras.Apply()
        ns.Minimap.Apply()
        ns.Buffs.Apply()
        ns.Totems.Apply()
        ns.Druid.Apply()
        ns.Personal.Apply()
        ns.Resources.Apply()
    end,
    function()
        ns.Windows.Apply()
        ns.Shells.Apply()
        ns.WindowButtons.Apply()
        ns.WindowControls.Apply()
        ns.WindowInsides.Apply()
        ns.RollCards.Apply()
        ns.Tooltips.Apply()
        ns.Banners.Apply()
        ns.DataBar.Apply()
        ns.Minimap.FitQuests()                      -- the windows' look decides the tracker's border
    end,
}

function ns.ApplyAll()
    ns.Daylight.Together(function() for _, step in ipairs(STEPS) do step() end end)
end

-- Daylight UI picks its font at login, before any module is up, so General's old names are there from now. Its areas'
-- picks can be read once its modules are up; Daylight UI paints again when a name it uses arrives.

ns.Media.KeepOldNames()
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", ns.Media.KeepOldNames)

-- At login each step runs in a handler of its own, after Daylight UI's: the client stops a script that runs too long, and
-- counts each handler by itself. They all run in the login event, so nothing is seen half done and a reload in a fight
-- still builds the secure frames.

local due, passed = false, false       -- the module came up in this event; it comes up too late for a handler of its own
for i, step in ipairs(STEPS) do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        if due then ns.Daylight.Together(function() ns.Daylight.Run(step) end) end
        passed = passed or not due or i == #STEPS
    end)
end

DUI:RegisterModule("PenUltimateUI", {
    plugin = "PenUltimateUI",
    label = "PenUltimate UI",
    defaults = ns.Links.Registered(DEFAULTS),
    options = { pages = pages },
    OnEnable = function(mod)
        ns.mod = mod
        ns.Answers.Greet(mod.db)
        ns.Former.Bring(mod.db)
        ns.Daylight.WatchImports()
        if ns.Portrait then ns.Portrait.Take() end
        ns.Shortcuts.Start()
        if passed then ns.ApplyAll() else due = true end
        ns.Setup.Start()
    end,
    -- Turning PenUltimate UI on or off needs a full refresh. A component switch affects only
    -- that component.
    OnSettingChanged = function(_, path)
        -- A switch decides which pages Settings lists; an open window takes the new list now.
        -- Its drawing is guarded, so a failure there never stops the frames below from following
        -- the switch.
        if ns.Workspace and type(path) == "string" and (path == "enabled" or path:find("%.enabled$")) then
            ns.Daylight.Run(ns.Workspace.Relist)
        end
        if path == "enabled" then
            ns.ApplyAll()
            -- An open settings window says again whether each part is up.
            if ns.Workspace then ns.Workspace.Refresh() end
        elseif path == "party.enabled" then
            ns.Party.Apply()
        elseif path == "plates.enabled" then
            ns.Plates.Apply()
            ns.PlateAuras.Apply()
            ns.Combo.PlateApply()
        elseif path:find("^plates%.aura") or path == "plates.ccBeside" then
            ns.PlateAuras.Apply()
        elseif path:find("^plates%.") then
            ns.Plates.Repaint()
        elseif path == "raid.enabled" then
            ns.Raid.Apply()
        elseif path == "raid.size" then
            ns.Raid.Picked()
        elseif path:find("^minimap%.") then
            ns.Minimap.Apply()
        elseif path:find("^buffs%.") then
            ns.Buffs.Apply()
        elseif path:find("^totems%.") then
            ns.Totems.Apply()
        elseif path:find("^druidBars%.") then
            ns.Druid.Apply()
        elseif path:find("^personal%.") then
            ns.Personal.Apply()
        elseif path == "portraits" or path:find("^portraits%.") then
            ns.Portrait.Apply(path)
            if path == "portraits" or path == "portraits.collection" then                    -- the class icons elsewhere
                holdClassIcons()
            end
        elseif path:find("^windows%.") then
            ns.Windows.Apply(path)
            ns.Shells.Apply(path)
            ns.WindowButtons.Apply(path)
            ns.WindowControls.Apply(path)
            ns.WindowInsides.Apply(path)
            ns.RollCards.Apply()
            ns.Tooltips.Reconcile()
            ns.Minimap.FitQuests()
        elseif path:find("^tooltips%.") then
            ns.Tooltips.Apply()
        elseif path:find("^bubbles%.") then
            ns.Shells.Bubbles()
        elseif path:find("^banners%.") or path:find("^databar%.") or path:find("^afk%.") or path:find("^combattext%.") then
            return                                  -- Banners.lua, DataBar.lua, AfkLook.lua and CombatText.lua hear their own settings, in a fight too
        elseif ns.ActionBars.ICON_KEYS[path] then
            ns.ActionBars.ApplyIcons()
        elseif path:find("^actionbars%.") then
            ns.ActionBars.Apply()
        elseif path == "xp.enabled" then
            ns.XPBar.Apply()
        elseif path == "player.enabled" then
            ns.Player.Apply()
        elseif path == "target.enabled" then
            ns.Player.Target.Apply()
            ns.Combo.Apply()
        elseif path == "combo.enabled" then
            ns.Combo.Apply()
        elseif path:find("^combo%.") then
            ns.Combo.Repaint()
        elseif path == "targettarget.enabled" then
            ns.Player.TargetTarget.Apply()
        elseif path == "focus.enabled" then
            ns.Player.Focus.Apply()
        elseif path == "focustarget.enabled" then
            ns.Player.FocusTarget.Apply()
        elseif path == "pet.enabled" then
            ns.Player.Pet.Apply()
        elseif path == "arena.enabled" then
            ns.Player.Arena.Apply()
        elseif path == "boss.enabled" then
            if ns.Player.Boss then ns.Player.Boss.Apply() end
        elseif path == "healerMana.enabled" then
            ns.HealerMana.Apply()
        elseif path == "meter.enabled" then
            ns.Meter.Apply()
        elseif path == "threat.enabled" then
            ns.Threat.Apply()
        elseif path == "chat.enabled" then
            ns.ChatPanel.Request()
        else
            Frames.Repaint()
        end
        ns.Shells.Stale(type(path) == "string" and path:match("^(.+)%.enabled$"))
    end,
})
