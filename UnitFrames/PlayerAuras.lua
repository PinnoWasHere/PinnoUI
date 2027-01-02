-- The player frame's buffs and debuffs (ledger 1.9bc, 1.9bk): two of the game's aura containers
-- (CustomAuraContainerTemplate) on PenUltimate UI's player button, one group each, so a maximum is a
-- true total. Follows Daylight UI's player aura rows, reused under the Daylight UI author's
-- permission (DaylightUI_UnitFrames/Auras.lua v2.8.2: the selfdebuff and selfbuff
-- kinds, newContainer, AddGroup, InitButton, SetOwnSize, SetTextSizes, SetTimers, SetShortTimers,
-- SetSwipe, SetTips, SetFlow, setCount, capCounts, Height, Place and its paired line; AuraLists.lua
-- Filters, Use and FromRow; Core.lua DUI.AfterRestrictions). The icons keep Daylight UI's look
-- (Render.AuraParts, Render.AuraBorder; owner 2026-12-10).
--
-- Each frame instance has its own set of rows on its own unit (PA.For); the player frame's set is
-- the module's own, so PA.Apply and the rest act on it.
--
-- The client owns the buttons and locks them while auras are secret (combat and the client's
-- addon restrictions), so every change to a built button waits for restrictions to lift. The
-- containers sit on the protected button, so a layout waits for the fight's end. The rows above the frame stand on its eye
-- art and move with it (PA.Lift). In a fight the client may refuse a new anchor, so as one starts they go to where the art
-- opens to (PA.Brace) and stay there until it ends. The buffs over the debuffs hang off the debuffs' container, so they
-- stand on the art while there are none. Room is reserved from the configured maxima, never from aura data.
--
-- Never run a Translation on a container. Once an icon in it ends its own (AuraPaper.lua ease), the client adds the
-- container's to that icon again each frame, and it flies off the screen (seen in game, 2026-12-30).

local _, ns = ...
if not ns.ready then return end

local Player, Render, Style, Daylight, Media, AuraPaper = ns.Player, ns.Render, ns.Style, ns.Daylight, ns.Media, ns.AuraPaper
local Geometry = ns.Geometry

local PA = {}
ns.PlayerAuras = PA

-- The curated defaults (Study 071 "Above the frame"; logical units as Daylight UI stores them): both groups on and
-- above, debuffs 30 at most 8 next to the frame, buffs 22 at most 5 over them, both from the left growing right.
-- The rest are Daylight UI's own playerAuras and iconBorder defaults (Defaults.lua v2.8.2).
local CURATED = {
    debuffs = true, debuffSize = 30, maxDebuffs = 8, debuffPerRow = 0, debuffRows = 2, debuffSpacing = 7,
    debuffSpot = "above", debuffGrow = "right", debuffX = 0, debuffY = 0, debuffFilter = "all", debuffTimers = true,
    debuffShortTimers = false, debuffSwipe = false, debuffTips = true, debuffTimeSize = 12, debuffCountSize = 10,
    debuffLayer = ns.Layers.DEFAULT, debuffHide = "hidden", debuffBoss = false, debuffMaxTime = 0,
    buffs = true, buffSize = 22, maxBuffs = 5, buffPerRow = 0, buffRows = 1, buffSpacing = 6,
    buffSpot = "above", buffGrow = "right", buffX = 0, buffY = 0, buffFilter = "all", buffTimers = true,
    buffShortTimers = false, buffSwipe = false, buffTips = true, buffTimeSize = 9, buffCountSize = 10,
    buffLayer = ns.Layers.DEFAULT, buffHide = "hidden", buffOnly = "none", buffTimed = true,
    borderPx = 2, borderDebuff = "dispel", borderNoType = "wine", borderBuff = "plain", borderColor = false,

    -- The buff border glow (Daylight UI's iconBorder glowPart and its colors; ShellGlow.lua v2.8.2):
    -- "general" follows General's border glow, as Daylight UI's unset part does. The halo's size
    -- and strength have no key: the lean icon shell draws no halo.
    glowPart = "general", glowColor = "border", glowCustom = Style.AURA.glowCustom, glowCustom2 = Style.AURA.glowCustom2,

    -- The look: Study 071 B Paper tags (Style.AURA.paper; sizes are shares of the icon's width), Study 041-B R1 B Quiet
    -- Helpful (D11; Style.AURA.quiet; sizes are physical px), or "daylight", the look above (buff border, its color and
    -- glow apply only there).
    look = "paper",
    paperInk = Style.AURA.paper.ink, paperLine = Style.AURA.paper.line, paperRim = Style.AURA.paper.rim,
    paperColor = Style.AURA.paper.color, paperAlpha = Style.AURA.paper.alpha, paperTag = Style.AURA.paper.tag,
    paperText = Style.AURA.paper.text, paperCountColor = Style.AURA.paper.countColor, paperCount = Style.AURA.paper.count,
    paperDrain = Style.AURA.paper.drain, paperDrainAlpha = Style.AURA.paper.drainAlpha, paperEase = Style.AURA.paper.ease,
    paperPurge = false,
    quietEdge = Style.AURA.quiet.edge, quietEdgeAlpha = Style.AURA.quiet.edgeAlpha, quietRimAlpha = Style.AURA.quiet.rimAlpha,
    quietHalo = Style.AURA.quiet.halo, quietHaloAlpha = Style.AURA.quiet.haloAlpha, quietHaloPx = Style.AURA.quiet.haloPx,
    quietShadow = Style.AURA.quiet.shadow, quietShadowColor = Style.AURA.quiet.shadowColor,
    quietShadowAlpha = Style.AURA.quiet.shadowAlpha, quietShadowPx = Style.AURA.quiet.shadowPx,
    quietInk = Style.AURA.quiet.ink, quietInkAlpha = Style.AURA.quiet.inkAlpha, quietOutline = Style.AURA.quiet.outline,
    quietExpire = Style.AURA.quiet.expire, quietWarn = Style.AURA.quiet.warn, quietWarnAt = Style.AURA.quiet.warnAt,
}

local SIZE, COUNT, OFF = { lo = 6, hi = 80 }, { lo = 0, hi = 40 }, { lo = -600, hi = 600 }
local TEXT = { lo = 4, hi = 40 }
local SHARE = { lo = 0, hi = 1 }
local LIST = "list"
local LAYER = ns.Layers.LEVELS
local SPECS = {
    debuffs = "switch", debuffSize = SIZE, maxDebuffs = COUNT, debuffPerRow = { lo = 0, hi = 40 },
    debuffRows = { lo = 1, hi = 10 }, debuffSpacing = { lo = 0, hi = 30 }, debuffSpot = { "above", "below", "beside" },
    debuffGrow = { "left", "right" }, debuffX = OFF, debuffY = OFF, debuffFilter = { "all", "dispel" },
    debuffTimers = "switch", debuffShortTimers = "switch", debuffSwipe = "switch", debuffTips = "switch",
    debuffTimeSize = TEXT, debuffCountSize = TEXT, debuffHide = LIST, debuffBoss = "switch",
    debuffMaxTime = { lo = 0, hi = 3600 }, debuffLayer = LAYER, buffLayer = LAYER,
    buffs = "switch", buffSize = SIZE, maxBuffs = COUNT, buffPerRow = { lo = 0, hi = 40 }, buffRows = { lo = 1, hi = 10 },
    buffSpacing = { lo = 0, hi = 30 }, buffSpot = { "above", "below", "beside" }, buffGrow = { "left", "right" }, buffX = OFF,
    buffY = OFF, buffFilter = { "all", "mine" }, buffTimers = "switch", buffShortTimers = "switch", buffSwipe = "switch",
    buffTips = "switch", buffTimeSize = TEXT, buffCountSize = TEXT, buffHide = LIST, buffOnly = LIST, buffTimed = "switch",
    borderPx = { lo = 0, hi = 4 }, borderDebuff = { "dispel", "wine", "plain" }, borderNoType = { "wine", "plain" },
    borderBuff = { "plain", "accent", "class", "custom" }, borderColor = "color",
    glowPart = { "off", "soft", "neon", "general" }, glowColor = { "border", "accent", "class", "custom", "custom2" },
    glowCustom = "color", glowCustom2 = "color",
    look = { "paper", "quiet", "daylight" }, paperInk = "color", paperLine = { lo = 0, hi = 0.15 }, paperRim = { lo = 0, hi = 0.2 },
    paperColor = "color", paperAlpha = SHARE, paperTag = { lo = 0.2, hi = 1 }, paperText = "color", paperCountColor = "color",
    paperCount = SHARE, paperDrain = "color", paperDrainAlpha = SHARE, paperEase = { lo = 0, hi = 600 }, paperPurge = "switch",
    quietEdge = "color", quietEdgeAlpha = SHARE, quietRimAlpha = SHARE,
    quietHalo = "switch", quietHaloAlpha = SHARE, quietHaloPx = { lo = 0, hi = 6 },
    quietShadow = "switch", quietShadowColor = "color", quietShadowAlpha = SHARE, quietShadowPx = { lo = 0, hi = 8 },
    quietInk = "color", quietInkAlpha = SHARE, quietOutline = { "", "OUTLINE", "THICKOUTLINE" },
    quietExpire = "switch", quietWarn = "color", quietWarnAt = { lo = 1, hi = 30 },
}

-- The keys are "auras.<name>" in the player frame's store, followed: curated until set. The
-- border and glow keys are appearance (Reset to Preset puts them back); the rest are the rows'
-- content and layout, kept by Reset to Preset (docs/product.md 7.4; P4 pre-review 6 advisory 4).
PA.DEFAULTS, PA.SETTINGS, PA.KEYS = {}, {}, {}
for k, v in pairs(CURATED) do
    local key = "auras." .. k
    PA.DEFAULTS[key], PA.SETTINGS[key], PA.KEYS[key] = v, SPECS[k], true
    Player.DEFAULTS[key] = v
    Player.SETTINGS[key] = SPECS[k]
    Player.FOLLOW.keys[#Player.FOLLOW.keys + 1] = key
    local look = k:find("^border") ~= nil or k:find("^glow") ~= nil or k:find("^quiet") ~= nil or k:find("^paper") ~= nil or k == "look"
    Player.KIND[key] = look and "appearance" or "auras"
    Player.GROUP[key] = look and "auraLook" or "auras"
end

-- Each row's groups (Daylight UI's selfdebuff and selfbuff kinds as behavior): one picked by its
-- filter, the other added the first time it is picked.
PA.DISPEL_FILTER = "HARMFUL|RAID_PLAYER_DISPELLABLE"
PA.GROUPS = {
    debuff = { { key = "all", filter = "HARMFUL" }, { key = "dispel", filter = PA.DISPEL_FILTER } },
    buff = { { key = "all", filter = "HELPFUL" }, { key = "mine", filter = "HELPFUL|PLAYER" } },
}
PA.NAMES = { debuff = "PenUltimateUIPlayerDebuffs", buff = "PenUltimateUIPlayerBuffs" }

-- Another unit's rows by its description's rules (D.auraRules). "target": Daylight UI's target
-- rows (Auras.KINDS and the count split in Auras.lua, as behavior): your debuffs first, then
-- the others' you can dispel and the rest, each of those two up to maxOtherDebuffs while the
-- debuff filter is "all"; a client that refuses the split keeps "others" in one group. The buff
-- filter picks one group: every buff, the ones you can purge, or yours. index orders the groups
-- in the row.
PA.RULES = {
    target = {
        debuff = { { key = "mine", filter = "HARMFUL|PLAYER", index = 1 },
            { key = "rest", filter = "HARMFUL|!PLAYER|!RAID_PLAYER_DISPELLABLE", index = 3 },
            { key = "cure", filter = "HARMFUL|!PLAYER|RAID_PLAYER_DISPELLABLE", index = 2, halo = true },
            { key = "others", filter = "HARMFUL|!PLAYER", index = 3, fallback = true } },
        buff = { { key = "all", filter = "HELPFUL", index = 1 },
            { key = "purge", filter = "HELPFUL|RAID_PLAYER_DISPELLABLE", index = 1 },
            { key = "mine", filter = "HELPFUL|PLAYER", index = 1 } },
        split = true,
        halo = true,
    },
}
PA.TOOLTIP = "ANCHOR_TOP"

-- Whether a unit with aura rules rules (a PA.RULES key, nil for the player) has a group that
-- wears the halo (haloOf).
function PA.Halo(rules)
    local R = rules and PA.RULES[rules]
    if not R then return false end
    if R.halo then return true end
    for _, g in ipairs(R.debuff or {}) do
        if g.halo then return true end
    end
    return false
end
PA.FONT = Media.DAYLIGHT

-- Filters the client refused (an older build without the token).
PA.REFUSED = {}

-- An aura set: the rows of one frame instance. { debuff = container, buff = container, frame, st,
-- place = { debuff = box, buff = box }, counts, unit, names, tag, settings }. The player frame's
-- (Player.KEY) is the module's own set, so PA.Apply and the rest act on it; every other instance
-- gets one of its own (PA.For).
--
-- sample: a Settings Preview's { make(frame) -> a container of its own, classOf(unit) -> class token }.
-- No part of it is the game's, so nothing on it waits for a fight or a restriction, and no unit is asked.
local function newSet(o)
    return { place = {}, counts = {}, unit = o.unit or "player", names = o.names or {}, tag = o.tag or "",
        settings = o.settings, rules = o.rules, sample = o.sample }
end

-- The groups of set S's rows of kind: its rules', else the player frame's.
local function groupsOf(S, kind)
    local R = S.rules
    return (R and R[kind]) or PA.GROUPS[kind]
end
local set = newSet({ names = PA.NAMES, settings = function() return Player.Settings() end })
local sets = { set }

local function secret(v)
    local t = rawget(_G, "issecretvalue")
    return t ~= nil and t(v) == true
end

local function plain(v) return type(v) == "number" and not secret(v) end

local function opt(st, kind, name) return st["auras." .. kind .. name] end

-- == Restrictions (Core.lua DUI.AfterRestrictions as behavior) ==
--
-- Combat and every client addon restriction but chat lockdown lock the buttons. A change waits,
-- keyed so the latest of a kind wins, and runs when every restriction has lifted.

local active, held, order = {}, {}, {}

function PA.Restricted()
    if InCombatLockdown() then return true end
    return next(active) ~= nil
end

local function release()
    if PA.Restricted() or #order == 0 then return end
    local run = order
    order, held = {}, {}
    for _, item in ipairs(run) do Daylight.Guarded(item) end
end

-- Runs fn now, or once restrictions lift (the latest fn for key). True when it ran now.
function PA.After(key, fn)
    if not PA.Restricted() then
        fn()
        return true
    end
    if held[key] then
        order[held[key]] = fn
    else
        order[#order + 1] = fn
        held[key] = #order
    end
    return false
end

function PA.Waiting() return #order end

-- PA.After for set S: a sample's change runs now.
local function later(S, key, fn)
    if S.sample then return fn() end
    return PA.After(S.tag .. key, fn)
end

local function chat()
    local E = rawget(_G, "Enum")
    return E and E.AddOnRestrictionType and E.AddOnRestrictionType.Chat
end

local function readRestrictions()
    local E, RA = rawget(_G, "Enum"), rawget(_G, "C_RestrictedActions")
    if not (E and E.AddOnRestrictionType and RA and RA.IsAddOnRestrictionActive) then return end
    for _, t in pairs(E.AddOnRestrictionType) do
        if t ~= chat() then active[t] = RA.IsAddOnRestrictionActive(t) == true or nil end
    end
end

-- A saved Party switch can start the header before this frame gets PLAYER_LOGIN.
readRestrictions()
local unbrace
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, e, t, state)
    if e == "ADDON_RESTRICTION_STATE_CHANGED" then
        local S = Enum and Enum.AddOnRestrictionState
        if t ~= chat() and S then active[t] = (state ~= S.Inactive) or nil end
    elseif e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_LOGIN" then
        readRestrictions()
    end
    release()
    if e ~= "PLAYER_REGEN_ENABLED" then return end
    for _, S in ipairs(sets) do
        if S.waiting then
            S.waiting = nil
            local apply = S == set and PA.Apply or S.api.Apply
            apply(S.frame, S.settings and S.settings() or S.st)
        end
        if S.braced then unbrace(S) end
    end
end)
for _, e in ipairs({ "ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED" }) do
    Daylight.Guarded(watcher.RegisterEvent, watcher, e)
end

-- == Looks ==

-- A row's icon size { w, h } (Daylight UI's dims: the height Style.AURA.aspect of the width).
local function dims(w) return { w, math.floor(w * Style.AURA.aspect + 0.5) } end

-- The time formatter (Daylight UI's Style.DurationFormatter as behavior): "13m", "7s", "2h"; from
-- upTo seconds up nothing is written (0 writes nothing at all, timers off).
local formatters = {}
function PA.Formatter(upTo)
    local key = upTo or "all"
    if formatters[key] ~= nil then return formatters[key] or nil end
    formatters[key] = false
    local make = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    if type(make) ~= "function" then return nil end
    local E = rawget(_G, "Enum")
    local up = E and E.NumericRuleFormatRounding and E.NumericRuleFormatRounding.Up
    local cut = upTo and (upTo > 1 and upTo - 0.9999 or upTo)
    local steps = {}
    for _, s in ipairs(Style.AURA.steps) do
        if cut and s.threshold >= cut then break end
        local step = { threshold = s.threshold, format = s.format, step = 1, rounding = up }
        if s.div then step.components = { { div = s.div, step = 1 } } end
        steps[#steps + 1] = step
    end
    if cut then steps[#steps + 1] = { threshold = cut, format = "", step = 1 } end
    local ok, fm = Daylight.Guarded(make)
    if ok and fm and Daylight.Guarded(fm.SetBreakpoints, fm, steps) then formatters[key] = fm end
    return formatters[key] or nil
end

local function formatterOf(c)
    if not c.timers then return PA.Formatter(0) end
    return PA.Formatter(c.short and Style.AURA.short or nil)
end

-- color: the time's color curve (Render.AuraTimeColor), or nil.
local function setTime(btn, fs, fm, color)
    if color and Daylight.Guarded(btn.SetDurationText, btn, fs, { textFormatter = fm, textColor = color }) then return end
    if fm and Daylight.Guarded(btn.SetDurationText, btn, fs, { textFormatter = fm }) then return end
    Daylight.Guarded(btn.SetDurationText, btn, fs)
end

-- Daylight UI softens its border colors with the General softness and brightness; PenUltimate UI
-- softens by their defaults (docs/specs/player-parity.md 4.5).
local function softened(c) return Style.Softened(c) end

-- The dispel colors: Daylight UI's colors.dispel* rows first, Style.AURA's values otherwise.
local DISPEL_FIELDS = { Magic = "dispelMagic", Curse = "dispelCurse", Disease = "dispelDisease", Poison = "dispelPoison" }
function PA.DispelColors()
    local out = {}
    for key, c in pairs(Style.AURA.dispel) do
        local field = DISPEL_FIELDS[key]
        local v = field and Daylight.Setting("UnitFrames", "colors." .. field)
        out[key] = softened(type(v) == "table" and type(v[1]) == "number" and v or c)
    end
    return out
end

-- The buff border glow's two ends { lo, hi }, or nil (Daylight UI v2.8.2 ShellGlow.lua
-- Glow.OfPart, Glow.Of and Glow.Lit, reused under ledger 1.9bk): the row's own Soft or Neon in
-- its own colors, "general" General's border glow in General's colors, "off" none; none either
-- while General's Light the border is off. General's values come through public GetSetting. classOf:
-- as in Style.GlowEnds.
PA.GENERAL_GLOW = { "glow", "glowLit", "glowColor", "glowCustom", "glowCustom2", "borderColor", "borderCustom" }
function PA.GlowEnds(st, classOf)
    local part = st["auras.glowPart"]
    if part == "off" then return nil end
    local g = {}
    for _, key in ipairs(PA.GENERAL_GLOW) do g[key] = Daylight.Setting("general", key) end
    if g.glowLit == false then return nil end
    local mode, custom, custom2
    if part == "soft" or part == "neon" then
        mode, custom, custom2 = st["auras.glowColor"], st["auras.glowCustom"], st["auras.glowCustom2"]
    elseif g.glow == "soft" or g.glow == "neon" then
        mode, custom, custom2 = g.glowColor, g.glowCustom, g.glowCustom2
    else
        return nil
    end
    local lo, hi = Style.GlowEnds(mode, custom, custom2, g, classOf)
    return { lo, hi }
end

-- A debuff's colors under Paper tags: the player's own Daylight UI ones, or while those are its defaults the comic look's.
function PA.PaperColors()
    local out = {}
    for key, c in pairs(Style.AURA.dispel) do
        local field = DISPEL_FIELDS[key]
        local v = field and Daylight.Setting("UnitFrames", "colors." .. field)
        local own = type(v) == "table" and type(v[1]) == "number"
        for i = 1, 3 do own = own and v[i] end
        if own then
            own = false
            for i = 1, 3 do own = own or math.abs(v[i] - c[i]) > 0.002 end
        end
        out[key] = own and { v[1], v[2], v[3] } or Style.AURA.paper.dispel[key]
    end
    return out
end

-- The Paper tags look of a row from its settings: get(name, default) reads one (Style.AURA.paper's names). o: tagged (its time
-- stands on a tag; without one, last puts it over the icon's foot), edge (a debuff's color when it does not follow its type), buff
-- (a buff's, whose rim is the tag's paper), purge (a buff you can purge takes its type's color).
function PA.PaperLook(get, o)
    local S = Style.AURA.paper
    local P = { font = S.font, tagged = o.tagged == true, last = o.last == true, edge = o.edge, none = o.none or S.none,
        colors = not o.edge and PA.PaperColors() or nil }
    for _, key in ipairs({ "ink", "line", "rim", "color", "alpha", "tag", "text", "countColor", "count", "drain", "drainAlpha", "ease" }) do
        P[key] = get(key, S[key])
    end
    if o.buff then P.purge = o.purge == true end
    return P
end

-- The Player's and the Target's, or nil under another look.
local function paperOf(st, kind)
    if st["auras.look"] ~= "paper" then return nil end
    local function get(key, d)
        local v = st["auras.paper" .. key:sub(1, 1):upper() .. key:sub(2)]
        if type(d) == "table" then return type(v) == "table" and type(v[1]) == "number" and { v[1], v[2], v[3] } or d end
        return plain(v) and math.max(0, v) or d
    end
    local timers, short = opt(st, kind, "Timers") ~= false, opt(st, kind, "ShortTimers") == true
    local o = { tagged = timers and not short, last = timers and short, buff = kind == "buff", purge = st["auras.paperPurge"] }
    if kind == "debuff" then
        local mode = st["auras.borderDebuff"]
        if mode == "wine" then o.edge = Style.AURA.paper.none elseif mode == "plain" then o.edge = Style.AURA.paper.color end
        if st["auras.borderNoType"] == "plain" then o.none = Style.AURA.paper.color end
    end
    return PA.PaperLook(get, o)
end

-- The room a row's looks take over and under each of its icons, w wide: the time on the top edge, or a paper tag.
local function roomOf(st, kind, w)
    local P = paperOf(st, kind)
    if P then return 0, AuraPaper.Drop(P, w) end
    return opt(st, kind, "TimeSize") * Style.AURA.timeRise, 0
end

-- The Quiet Helpful look's values from st (Style.AURA.quiet where one is unset or not plain),
-- or nil under another look.
local function quietOf(st)
    if st["auras.look"] ~= "quiet" then return nil end
    local Q = Style.AURA.quiet
    local function num(key, d, lo, hi)
        local v = st["auras." .. key]
        if not plain(v) then return d end
        return math.max(lo, math.min(hi, v))
    end
    local function col(key, d)
        local v = st["auras." .. key]
        return type(v) == "table" and type(v[1]) == "number" and { v[1], v[2], v[3] } or d
    end
    local function on(key, d)
        local v = st["auras." .. key]
        if v == nil then return d end
        return v == true
    end
    local outline = st["auras.quietOutline"]
    return {
        edge = col("quietEdge", Q.edge), edgeAlpha = num("quietEdgeAlpha", Q.edgeAlpha, 0, 1),
        rimAlpha = num("quietRimAlpha", Q.rimAlpha, 0, 1),
        halo = on("quietHalo", Q.halo), haloAlpha = num("quietHaloAlpha", Q.haloAlpha, 0, 1),
        haloPx = math.floor(num("quietHaloPx", Q.haloPx, 0, 6) + 0.5), haloGap = Q.haloGap,
        shadow = on("quietShadow", Q.shadow), shadowColor = col("quietShadowColor", Q.shadowColor),
        shadowAlpha = num("quietShadowAlpha", Q.shadowAlpha, 0, 1),
        shadowPx = math.floor(num("quietShadowPx", Q.shadowPx, 0, 8) + 0.5), shadowSide = Q.shadowSide,
        ink = col("quietInk", Q.ink), inkAlpha = num("quietInkAlpha", Q.inkAlpha, 0, 1),
        outline = (outline == "" or outline == "OUTLINE" or outline == "THICKOUTLINE") and outline or Q.outline,
        expire = on("quietExpire", Q.expire), warn = col("quietWarn", Q.warn), warnAt = num("quietWarnAt", Q.warnAt, 1, 30),
    }
end

-- A container's border look (Daylight UI's Auras.BorderLook and dressBorder as behavior), and
-- under Quiet Helpful its quiet values and the dispel colors for the buff rim and halo.
-- classOf(unit): a preview's class tokens, from its fixture; without it the game is asked.
local function lookOf(st, kind, unit, classOf)
    local A = Style.AURA
    local paper = paperOf(st, kind)
    if paper then return { px = 0, edge = A.border, paper = paper } end
    local px = math.max(0, math.min(A.borderMax, math.floor((st["auras.borderPx"] or A.borderPx) + 0.5)))
    local quiet = quietOf(st)
    local dispel = quiet and PA.DispelColors() or nil
    if kind == "debuff" then
        local mode = st["auras.borderDebuff"]
        local wine = softened(A.debuffBorder)
        if mode == "dispel" then
            local none = st["auras.borderNoType"] == "plain" and A.border or wine
            return { px = px, edge = wine, colors = PA.DispelColors(), noType = none, quiet = quiet, dispel = dispel }
        end
        return { px = px, edge = mode == "plain" and A.border or wine, quiet = quiet, dispel = dispel }
    end
    if quiet then return { px = px, edge = quiet.edge, quiet = quiet, dispel = dispel } end
    local mode, c = st["auras.borderBuff"], A.border
    if mode == "accent" then
        c = Style.OwnerAccent(classOf)
    elseif mode == "class" then
        local token
        if classOf then token = classOf(unit or "player") else token = select(2, UnitClass(unit or "player")) end
        c = Style.ClassColor(not secret(token) and token or nil)
    elseif mode == "custom" then
        local own = st["auras.borderColor"]
        c = type(own) == "table" and own or Style.OwnerAccent(classOf)
    end
    return { px = px, edge = c, alpha = px == 0 and 0 or 1, lit = mode == "plain" and PA.GlowEnds(st, classOf) or nil }
end

-- == Containers ==

local function each(c, fn)
    for btn, parts in pairs(c.buttons) do Daylight.Guarded(fn, btn, parts) end
end

-- The halo a button of group g in container c takes (Render.AuraQuiet): the Target's buffs you
-- can purge and its group of debuffs you can dispel (Daylight UI's HALO_KINDS and cure group).
local function haloOf(c, g)
    local R = c.set.rules
    if c.kind == "buff" then return R and R.halo and "helpful" or nil end
    return g and g.halo and "harmful" or nil
end

-- The time, stack ink and border of a built button in container c's look. Paper tags draw their own border, so an icon in that
-- look puts the plain one away once.
local function dress(btn, parts, c)
    local P = c.look.paper
    if not (P and parts.bare) then
        parts.bare = nil
        Render.AuraBorder(btn, parts, c.look)
        parts.bare = P ~= nil
    end
    if P then
        setTime(btn, parts.time, formatterOf(c))
        AuraPaper.Dress(btn, parts, { icon = parts.icon, shade = parts.shade, cd = parts.cd, time = parts.time, count = parts.count,
            over = parts.over, buff = c.kind == "buff", w = c.dims[1], h = c.dims[2] }, P)
        return
    end
    AuraPaper.Away(btn, parts, parts)
    Render.AuraInk(parts, c.look, PA.FONT, c.timeSize, c.countSize)
    setTime(btn, parts.time, formatterOf(c), Render.AuraTimeColor(c.look))
end

-- Builds a button the client just made for group g (Daylight UI's InitButton as behavior).
local function initButton(btn, c, g)
    local s = c.dims
    btn:SetSize(s[1], s[2])
    if not c.tips then Daylight.Guarded(btn.EnableMouse, btn, false) end
    local parts = Render.AuraParts(btn, { w = s[1], h = s[2], timeSize = c.timeSize, countSize = c.countSize,
        buff = c.kind == "buff", swipe = c.swipe, font = PA.FONT, over = true })
    parts.halo = haloOf(c, g)
    btn:SetIcon(parts.icon)
    btn:SetDurationCooldown(parts.cd)
    btn:SetApplicationCount(parts.count)
    Daylight.Guarded(btn.SetTooltipAnchorPoint, btn, PA.TOOLTIP)
    dress(btn, parts, c)
    c.buttons[btn] = parts
end

-- The candidate filters of a row (Daylight UI's AuraLists.Filters as behavior): the show-only
-- list (buffs only: on yourself the client matches spell ids only for buffs), the hide list, only
-- buffs with a timer, and for debuffs boss only and the longest time shown. nil when there are none.
function PA.ListIds(id)
    if type(id) ~= "string" or id == "none" then return nil end
    local text = Daylight.Setting("UnitFrames", "auraLists." .. id .. ".spells")
    if type(text) ~= "string" or secret(text) then return nil end
    local ids, any = {}, false
    for n in text:gmatch("%d+") do
        ids[tonumber(n)] = true
        any = true
    end
    return any and ids or nil
end

local function listMode(id)
    if id == "none" then return nil end
    local m = type(id) == "string" and Daylight.Setting("UnitFrames", "auraLists." .. id .. ".mode")
    return m == "only" and "only" or (m ~= nil and m ~= false) and "hide" or nil
end

function PA.Filters(st, kind)
    local cand, any = {}, false
    if kind == "buff" then
        local only = opt(st, kind, "Only")
        local ids = listMode(only) == "only" and PA.ListIds(only) or nil
        if ids then cand.includeSpellIDs, any = ids, true end

        -- The client's duration limit drops every aura that never runs out (a mount, a stance), so a limit nothing reaches drops only those.

        if opt(st, kind, "Timed") then cand.maxDuration, any = math.huge, true end
    end
    local hide = opt(st, kind, "Hide")
    local ids = listMode(hide) == "hide" and PA.ListIds(hide) or nil
    if ids then cand.excludeSpellIDs, any = ids, true end
    if kind == "debuff" then
        if st["auras.debuffBoss"] then cand.isBossAura, any = true, true end
        local t = st["auras.debuffMaxTime"]
        if plain(t) and t > 0 then cand.maxDuration, any = t, true end
    end
    return any and cand or nil
end

local function groupLayout(c, g)
    local trail = c.trail or 0
    return { layoutIndex = g and g.index or 1, elementWidth = c.dims[1], elementHeight = c.dims[2] + trail, elementSpacing = c.gap,
        lineSpacing = c.gap + Style.AURA.lineExtra + (c.look.paper and AuraPaper.Drop(c.look.paper, c.dims[1]) or 0) - trail }
end

-- Keeps room units clear over the last line of a row's icons, and none in a row without icons: each line takes that much
-- more and the space before the next gives it back.
local function trail(c, room)
    if (c.trail or 0) == room then return end
    c.trail = room
    for _, g in ipairs(groupsOf(c.set, c.kind)) do
        if c.groups[g.key] then Daylight.Guarded(c.SetAuraGroupLayout, c, g.key, groupLayout(c, g)) end
    end
end

-- Adds group g once; the client builds its first buttons here, after the row's settings.
local function addGroup(c, g)
    if c.groups[g.key] then return true end
    if PA.REFUSED[g.filter] then return false end
    local ok = Daylight.Guarded(c.AddAuraGroup, c, g.key, g.filter, {
        sortMethod = AuraContainerSortMethod.ExpirationOnly, sortDirection = AuraContainerSortDirection.Normal,
        maxFrameCount = 0, candidateFilters = PA.Filters(c.set.st, c.kind), layout = groupLayout(c, g),
        initializeFrame = function(btn) initButton(btn, c, g) end })
    if ok then
        c.groups[g.key] = true
        return true
    end
    if not PA.Restricted() then PA.REFUSED[g.filter] = true end
    return false
end

-- The space between a row's icons, w wide, on a frame of set S.
local function gapOf(S, st, kind, w)
    local gap = opt(st, kind, "Spacing")
    return S and S.px and Geometry.EvenGap(w, gap, S.px) or gap
end

-- Reads a row's settings onto its container before any group is added (the client styles a
-- button only while it builds it, so the settings go first).
local function prep(c, st)
    local kind = c.kind
    c.dims = dims(opt(st, kind, "Size"))
    c.gap = gapOf(c.set, st, kind, c.dims[1])
    c.timeSize, c.countSize = opt(st, kind, "TimeSize"), opt(st, kind, "CountSize")
    c.timers, c.short = opt(st, kind, "Timers") ~= false, opt(st, kind, "ShortTimers") == true
    c.swipe, c.tips = opt(st, kind, "Swipe") == true, opt(st, kind, "Tips") ~= false
    c.look = lookOf(st, kind, c.set.unit, c.set.sample and c.set.sample.classOf)
end

local function newContainer(S, frame, kind, st)
    local ok, c
    if S.sample then
        ok, c = true, S.sample.make(frame)
    else
        ok, c = Daylight.Guarded(CreateFrame, "AuraContainer", S.names[kind], frame, "CustomAuraContainerTemplate")
    end
    if not ok or not c then return nil end

    -- The row stands Player.BODY_RISE over a child's own level, as the frame's bars do, so a row
    -- moved over the body keeps its place over them. Its buttons, made with its groups, follow.

    Daylight.Guarded(c.SetFrameLevel, c, c:GetFrameLevel() + Player.BODY_RISE)
    c:SetUnit(S.unit)
    c:EnableMouse(false)
    c.set, c.kind, c.groups, c.buttons = S, kind, {}, setmetatable({}, { __mode = "k" })
    prep(c, st)
    c.px, c.sig, c.own = S.px, {}, frame:GetFrameLevel() + 1 + Player.BODY_RISE
    if not S.sample then PA.StyleCount() end
    addGroup(c, groupsOf(S, kind)[1])
    return c
end

-- Applies a row's changed settings to its container: the group layouts at once, the buttons
-- already built once restrictions lift (Daylight UI's SetOwnSize, SetTextSizes, SetTimers,
-- SetShortTimers, SetSwipe, SetTips and SetBorder as behavior). again: Daylight UI's style changed, so every
-- icon is dressed again, in its font too.
local function restyle(c, st, again)
    local was = { dims = c.dims, gap = c.gap, time = c.timeSize, count = c.countSize, timers = c.timers, short = c.short,
        swipe = c.swipe, tips = c.tips }
    local wasLook = c.look
    prep(c, st)

    -- Paper tags draw every part from the icon's size, so another size, time or stack setting dresses the icons again.

    if c.look.paper and (c.dims[1] ~= was.dims[1] or c.timers ~= was.timers or c.short ~= was.short) then again = true end
    local function drop(look) return look.paper and AuraPaper.Drop(look.paper, 1) or 0 end

    -- A new size waits whole while the buttons are locked: buttons the client builds meanwhile
    -- read the layout at once, so the old one stays until every button can change.

    if c.dims[1] ~= was.dims[1] or c.gap ~= was.gap or drop(c.look) ~= drop(wasLook) then
        local s, gap = c.dims, c.gap
        c.dims, c.gap = was.dims, was.gap
        later(c.set, c.kind .. ":size", function()
            c.dims, c.gap = s, gap
            for _, g in ipairs(groupsOf(c.set, c.kind)) do
                if c.groups[g.key] then Daylight.Guarded(c.SetAuraGroupLayout, c, g.key, groupLayout(c, g)) end
            end
            each(c, function(btn, parts)
                btn:SetSize(s[1], s[2])
                parts.icon:SetTexCoord(Render.AuraCrop(s[1], s[2]))
            end)
        end)
    end
    if not c.look.paper and (c.timeSize ~= was.time or c.countSize ~= was.count) then
        later(c.set, c.kind .. ":text", function()
            each(c, function(_, parts) Render.AuraText(parts, PA.FONT, c.timeSize, c.countSize) end)
        end)
    end
    if not c.look.paper and (c.timers ~= was.timers or c.short ~= was.short) then
        later(c.set, c.kind .. ":timers", function()
            local fm, color = formatterOf(c), Render.AuraTimeColor(c.look)
            each(c, function(btn, parts) setTime(btn, parts.time, fm, color) end)
        end)
    end
    if c.swipe ~= was.swipe then
        later(c.set, c.kind .. ":swipe", function() each(c, function(_, parts) Render.AuraSwipe(parts.cd, c.swipe) end) end)
    end
    if c.tips ~= was.tips then
        later(c.set, c.kind .. ":tips", function() each(c, function(btn) btn:EnableMouse(c.tips) end) end)
    end
    if again or c.px ~= c.set.px or not PA.SameLook(wasLook, c.look) then
        c.px = c.set.px
        later(c.set, c.kind .. ":border", function() each(c, function(btn, parts) dress(btn, parts, c) end) end)
    end
end

local function sameColor(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do
        if a[i] ~= b[i] then return false end
    end
    return true
end

-- Two quiet looks (quietOf) or two dispel color sets: every field equal, colors by value.
local function sameFields(a, b)
    if (a == nil) ~= (b == nil) then return false end
    if not a then return true end
    for key, v in pairs(a) do
        local w = b[key]
        if type(v) == "table" then
            if not sameColor(v, w) then return false end
        elseif v ~= w then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

-- Two Paper tags looks (PA.PaperLook).
function PA.SamePaper(a, b)
    if not sameFields(a.colors, b.colors) then return false end
    local x, y = {}, {}
    for key, v in pairs(a) do x[key] = v end
    for key, v in pairs(b) do y[key] = v end
    x.colors, y.colors = nil, nil
    return sameFields(x, y)
end

function PA.SameLook(a, b)
    if not (a and b) then return a == b end
    if a.px ~= b.px or a.alpha ~= b.alpha or not sameColor(a.edge, b.edge) or not sameColor(a.noType, b.noType) then
        return false
    end
    if not (sameFields(a.quiet, b.quiet) and sameFields(a.dispel, b.dispel)) then return false end
    if (a.paper == nil) ~= (b.paper == nil) then return false end
    if a.paper and not PA.SamePaper(a.paper, b.paper) then return false end
    if (a.lit == nil) ~= (b.lit == nil) then return false end
    if a.lit and not (sameColor(a.lit[1], b.lit[1]) and sameColor(a.lit[2], b.lit[2])) then return false end
    if (a.colors == nil) ~= (b.colors == nil) then return false end
    for key, c in pairs(a.colors or {}) do
        if not sameColor(c, b.colors[key]) then return false end
    end
    return true
end

-- Puts every row's current filters on its groups (a list edit, a page change), after
-- restrictions (Daylight UI's AuraLists.Push as behavior).
local function pushFilters(S)
    for _, kind in ipairs({ "debuff", "buff" }) do
        local c = S[kind]
        if c then
            later(S, kind .. ":filters", function()
                local cand = PA.Filters(S.st, kind)
                for _, g in ipairs(groupsOf(S, kind)) do
                    if c.groups[g.key] then Daylight.Guarded(c.SetAuraGroupCandidateFilters, c, g.key, cand) end
                end
            end)
        end
    end
end

-- A list edit in Daylight UI (its SettingChanged on auraLists).
local function listsChanged(S)
    if S.st then
        if S.settings then S.st = S.settings() end
        pushFilters(S)
    end
end
function PA.ListsChanged() listsChanged(set) end

-- == Counts and places ==

-- The picked group's key: the filter's, or the first.
local function picked(st, kind, groups)
    groups = groups or PA.GROUPS[kind]
    local want = opt(st, kind, "Filter")
    for _, g in ipairs(groups) do
        if g.key == want then return g end
    end
    return groups[1]
end

local function on(st, kind) return st["auras." .. kind .. "s"] == true end
local function maxOf(st, kind)
    if not on(st, kind) then return 0 end
    return st["auras.max" .. kind:sub(1, 1):upper() .. kind:sub(2) .. "s"] or 0
end

-- The others' debuffs a split row shows in each of its two groups (Daylight UI's target rows).
local function othersOf(st)
    if not on(st, "debuff") or st["auras.debuffFilter"] ~= "all" then return 0 end
    local n = st["auras.maxOtherDebuffs"]
    return plain(n) and n > 0 and n or 0
end

-- A row's wanted count: the player's maximum, or on a split debuff row yours and the others':
-- twice their count while the client takes the split (each of the two other groups up to it),
-- once when it refused and one group holds them (Daylight UI's Auras.Apply, Auras.lua:944-953).
local function wantOf(S, st, kind)
    if kind == "debuff" and S and S.rules and S.rules.split then
        return maxOf(st, kind) + (S.splits == false and 1 or 2) * othersOf(st)
    end
    return maxOf(st, kind)
end

-- Whether set S's unit is one you cannot attack and that exists (a friend, yourself), or nil
-- when a read is secret (Daylight UI's helpable, Auras.lua:844-856). A sample tells of its own unit (friend).
local function helpable(S)
    if S.sample then return S.sample.friend() end
    local exists = UnitExists(S.unit)
    if secret(exists) then return nil end
    if exists ~= true then return false end
    local enemy = UnitCanAttack("player", S.unit)
    if secret(enemy) then return nil end
    return enemy ~= true
end

-- A row of n icons' width.
local function lineFor(w, gap, n) return math.max(1, n) * (w + gap) - gap end

-- A line made for n icons is exactly as wide as they are, so a rounding in the sum would send the last one to the next line.
local SLACK = 0.01

-- How many icons fit on a line of width line.
local function perLine(w, gap, line) return math.max(1, math.floor((line + SLACK + gap) / (w + gap))) end

-- The rows' lines, counts, heights and places from the settings alone, relative to the frame's
-- top left in its units (fw wide, fh tall): Daylight UI's paired line while both lines and two
-- gaps fit the frame's width, otherwise the rows stacked, debuffs nearest the frame. head is the
-- room the texts above the frame take (Player.HeadRoom, frame units; 0 or nil when none). S, the
-- set, counts a split debuff row (wantOf).
function PA.Plan(st, fw, fh, head, S)
    local G = Style.AURA.gap
    local plan = { paired = false }
    for _, kind in ipairs({ "buff", "debuff" }) do
        local s = dims(opt(st, kind, "Size"))
        local gap = gapOf(S, st, kind, s[1])
        local per = opt(st, kind, "PerRow")
        local rows = opt(st, kind, "Rows")
        local raw = opt(st, kind, "Spot")
        plan[kind] = { w = s[1], h = s[2], gap = gap, rows = rows, want = wantOf(S, st, kind),
            fixed = plain(per) and per > 0 and lineFor(s[1], gap, math.floor(per)) or nil,
            spot = (raw == "below" or raw == "beside") and raw or "above",
            grow = opt(st, kind, "Grow") == "left" and "left" or "right", x = opt(st, kind, "X"), y = opt(st, kind, "Y"),
            time = opt(st, kind, "TimeSize") }
        plan[kind].rise, plan[kind].drop = roomOf(st, kind, s[1])
    end
    local b, d = plan.buff, plan.debuff
    if b.want > 0 and d.want > 0 and b.spot == d.spot and b.spot ~= "beside" and b.grow ~= d.grow then
        local bl = b.fixed or math.min(math.floor(fw / 2) - G, lineFor(b.w, b.gap, math.ceil(b.want / math.max(1, b.rows))))
        local dl = d.fixed or (fw - bl - 2 * G)
        if bl + dl + 2 * G <= fw then
            plan.paired = true
            b.line, d.line = bl, dl
        end
    end
    for _, kind in ipairs({ "buff", "debuff" }) do
        local r = plan[kind]
        -- Beside has no frame-width line to fit against; its own line is just wide enough for the
        -- icons it wants, one row unless the player sets fewer per row than that.
        r.line = r.spot == "beside" and (r.fixed or lineFor(r.w, r.gap, r.want)) or math.max(r.w, r.line or r.fixed or fw)
        r.count = math.min(r.want, r.rows * perLine(r.w, r.gap, r.line))
        local n = math.ceil(r.count / perLine(r.w, r.gap, r.line))
        r.height = n == 0 and 0 or n * (r.h + r.drop) + (n - 1) * (r.gap + Style.AURA.lineExtra) + r.rise + 2
    end

    -- Places: above, a row's bottom sits G over the head room on the frame (past the rows nearer
    -- it), so no icon lies over the name, amount or class label; below, its top sits G under the
    -- frame and the time's rise. Debuffs come first, so they sit nearest. Beside sits to the
    -- frame's right, centered on its height, out of the above/below reach bookkeeping entirely.

    local reach = { above = head or 0, below = 0 }
    for _, kind in ipairs({ "debuff", "buff" }) do
        local r = plan[kind]
        if r.spot == "beside" then
            r.left = fw + G + r.x
            r.top = (fh - r.height) / 2 - r.y
        else
            local push = plan.paired and (r.spot == "above" and (head or 0) or 0) or reach[r.spot]
            local x = r.grow == "right" and r.x or fw - r.line + r.x
            if r.spot == "above" then
                r.top = -(G + push + r.h + r.drop) - r.y
            else
                r.top = fh + G + push + r.rise - r.y
            end
            r.left = x
            if r.count > 0 and not plan.paired then reach[r.spot] = reach[r.spot] + r.height + G end
        end
    end
    return plan
end

-- The reserved box of each row, relative to the frame's top left (left, top, width, height),
-- rows stacking away from the frame.
function PA.Boxes(plan)
    local out = {}
    for _, kind in ipairs({ "buff", "debuff" }) do
        local r = plan[kind]
        if r.count > 0 then
            local per = perLine(r.w, r.gap, r.line)
            local n = math.ceil(r.count / per)
            local tall = n * (r.h + r.drop) + (n - 1) * (r.gap + Style.AURA.lineExtra)
            local top = r.spot == "above" and (r.top + r.h + r.drop - tall) or r.top
            out[kind] = { x = r.left, y = top, w = r.line, h = tall }
        end
    end
    return out
end

-- How far eye art h over the frame's top lifts the rows above it: by what it stands over the texts.
local function rise(S, h) return math.max(0, (h or 0) - (S.head or 0)) end

-- How the buffs of plan hang off the debuffs' container, or nil where each row has a place of its own: the room the
-- debuffs keep over their icons, and the buffs' offset from there. The client sizes a container to its icons, and one
-- without any is EMPTY tall.
local EMPTY = 1
local function hangOf(S, plan)
    local b, d = plan.buff, plan.debuff
    if S.sample or plan.paired or b.spot ~= "above" or d.spot ~= "above" or b.grow ~= d.grow or b.count == 0 or d.count == 0 then
        return nil
    end
    return { room = d.rise + d.drop + 2 + Style.AURA.gap + EMPTY, x = b.x - d.x, y = b.drop + b.y - d.y - d.drop - EMPTY }
end

-- How far the rows above stand over the texts: on the art, or in a fight where it opens to (S.braced).
local function stands(S) return rise(S, S.braced or S.lift) end

-- Anchors a row's container: a row above stands over the eye art where that is higher than the texts.
local function point(c, r, frame)
    local up, S = r.spot == "above", c.set
    local edge = r.grow == "right" and "LEFT" or "RIGHT"
    local at = up and stands(S) or 0
    if c.hang then
        c:SetPoint("BOTTOM" .. edge, S.debuff, "TOP" .. edge, c.hang.x, c.hang.y)
    else
        c:SetPoint((up and "BOTTOM" or "TOP") .. edge, frame, "TOPLEFT", r.left + (edge == "RIGHT" and r.line or 0),
            at - (r.top + (up and r.h or 0)))
    end
end

-- Sets a row's flow and places its container (out of combat).
local function place(c, r, frame)
    local up = r.spot == "above"
    local flow = (up and "BOTTOM" or "TOP") .. (r.grow == "right" and "LEFT" or "RIGHT")
    Daylight.Guarded(c.SetFlowLayoutAnchorPoint, c, flow)
    local fd = AnchorUtil and AnchorUtil.FlowDirection
    if fd then
        Daylight.Guarded(c.SetFlowLayoutGrowthDirection, c, r.grow == "right" and fd.Right or fd.Left, up and fd.Up or fd.Down)
    end
    Daylight.Guarded(c.SetFlowLayoutMaximumLineSize, c, r.line + SLACK)
    c:ClearAllPoints()
    point(c, r, frame)

    -- The buffs stand on the size the client gives a debuff row they hang off.

    if (c.trail or 0) == 0 then c:SetSize(r.line, r.h) end
end

-- Each row's count on its groups: the picked one gets it, the others 0 (Daylight UI's pickedWant
-- and setCount as behavior). A picked group not made yet is added now. A split debuff row's
-- groups claim the room in turn (Daylight UI's Auras.Limit, capCounts and debuffOrder,
-- Auras.lua:826-886): yours up to their maximum first; then on a unit you can help the
-- dispellable others before the rest, on any other unit the rest first, each up to its count;
-- or "others" up to that count once when the client refused the split.
local function split(c, st, count)
    local S = c.set
    local groups = groupsOf(S, c.kind)
    local byKey = {}
    for _, g in ipairs(groups) do byKey[g.key] = g end
    local others = othersOf(st)
    local mine = math.min(count, maxOf(st, "debuff"))
    local left = count - mine
    local want = { mine = mine }
    if mine > 0 and not c.groups.mine then addGroup(c, byKey.mine) end
    if others > 0 and left > 0 then
        for _, key in ipairs({ "rest", "cure" }) do
            if not c.groups[key] and not addGroup(c, byKey[key]) then S.splits = false end
        end
        if S.splits ~= false then S.splits = true end
    end
    if S.splits ~= false then
        local h = helpable(S)
        if h ~= nil then S.helpable = h end
        local first, second = "rest", "cure"
        if S.helpable then first, second = "cure", "rest" end
        want[first] = math.min(others, left)
        want[second] = math.min(others, left - want[first])
    else
        if left > 0 and not c.groups.others then addGroup(c, byKey.others) end
        want.others = math.min(others, left)
    end
    S.debuffCount = count
    for _, g in ipairs(groups) do
        if c.groups[g.key] then Daylight.Guarded(c.SetAuraGroupMaxFrameCount, c, g.key, want[g.key] or 0) end
    end
end

local function limit(c, st, count)
    if c.kind == "debuff" and c.set.rules and c.set.rules.split then return split(c, st, count) end
    local groups = groupsOf(c.set, c.kind)
    local g = picked(st, c.kind, groups)
    if count > 0 and not c.groups[g.key] then addGroup(c, g) end
    for _, each_ in ipairs(groups) do
        if c.groups[each_.key] then
            Daylight.Guarded(c.SetAuraGroupMaxFrameCount, c, each_.key, each_.key == g.key and count or 0)
        end
    end
end

-- The frame's width and height in its own units.
local function frameSize(frame, st)
    local w, h = frame:GetWidth(), frame:GetHeight()
    if not (plain(w) and w > 0) then w = st.w end
    if not (plain(h) and h > 0) then h = st.h + st.gap + st.powerHeight end
    return w, h
end

-- Runs fn(c, r) on each row above the frame.
local function above(S, fn)
    for _, kind in ipairs({ "debuff", "buff" }) do
        local c, r = S[kind], S.plan and S.plan[kind]
        if c and r and r.spot == "above" then fn(c, r) end
    end
end

-- Puts a row on its layer. A preview's page does it for its own rows, which are not the frame's (WorkspaceUnitParts.lua).
local function layered(c, frame, st)
    local want = opt(st, c.kind, "Layer")
    if c.set.sample or want == (c.layer or ns.Layers.DEFAULT) then return end
    if Daylight.Guarded(ns.Layers.Set, c, frame, want, c.own, c.kind) then c.layer = want end
end

-- Makes, styles, counts and places both rows of set S from its frame's settings st. Placing
-- waits for the fight's end (the containers sit on the protected button); styling built buttons
-- waits for restrictions.
local function apply(S, frame, st)
    if not frame then return end
    S.frame, S.st = frame, st
    if InCombatLockdown() and not S.sample then
        S.waiting = true
        return
    end
    local fw, fh = frameSize(frame, st)
    local splits = S.splits
    local plan = PA.Plan(st, fw, fh + (S.below or 0), S.head, S)
    S.plan = plan
    local hang = hangOf(S, plan)
    for _, kind in ipairs({ "debuff", "buff" }) do
        local r = plan[kind]
        local c = S[kind]
        if not c and r.want > 0 then
            c = newContainer(S, frame, kind, st)
            S[kind] = c
        elseif c then
            restyle(c, st)
        end
        if c then
            limit(c, st, r.count)
            S.counts[kind] = r.count
            if kind == "debuff" then trail(c, hang and hang.room or 0) else c.hang = S.debuff and hang end
            place(c, r, frame)
            layered(c, frame, st)
            c:SetShown(r.want > 0)
        end
    end
    pushFilters(S)

    -- A split the client just refused holds the others once: the rows are planned again.

    if splits ~= false and S.splits == false then return apply(S, frame, st) end
end

-- == Daylight UI's style ==

-- now: what an aura icon draws from it (Daylight.GroupAuras.StyleNow), read as Daylight UI repaints. count: its changes
-- since the first icon made. heard: what runs after one.
local style = { count = 0, heard = {} }
local function styleMoved()
    local now = Daylight.GroupAuras.StyleNow()
    if style.read and now ~= nil and now == style.now then return false end
    style.read, style.now, style.count = true, now, style.count + 1
    return true
end
function PA.StyleCount()
    if not style.read then styleMoved() end
    return style.count
end
function PA.OnStyle(heard) style.heard[#style.heard + 1] = heard end

-- Set S's icons take Daylight UI's font, accent, border, glow and dispel colors of now.
local function repaint(S)
    for _, kind in ipairs({ "debuff", "buff" }) do
        if S[kind] then restyle(S[kind], S.st, true) end
    end
end
if ns.me and ns.me.On then
    ns.me.On("StyleChanged", function()
        if not styleMoved() then return end
        for _, S in ipairs(sets) do repaint(S) end
        for _, heard in ipairs(style.heard) do Daylight.Run(heard) end
    end)
end

-- The head room above the frame, in its units, for the rows above it (Player's layout). True
-- when it changed, so the rows are placed again.
local function head(S, h)
    h = plain(h) and h > 0 and h or 0
    if S.head == h then return false end
    S.head = h
    return true
end

-- The room under the frame, in its units, that the pieces hanging below it take (the cast bar,
-- the swing timer), the frame's width and height and one px (Player's layout). True when any of them
-- changed, so the rows are placed again, and their borders dressed at a new scale's px.
local function below(S, h, fw, fh, px)
    h = plain(h) and h > 0 and h or 0
    if S.below == h and S.fw == fw and S.fh == fh and S.px == px then return false end
    S.below, S.fw, S.fh, S.px = h, fw, fh, px
    return true
end

-- Places the rows above where they stand now. They fade in at a place more than a px from was, how far they stood over the texts.
local function fadeRow(c, share) c:SetAlpha(share) end
local function settle(S, was)
    local far = math.abs(stands(S) - was) > (S.px or 1)
    above(S, function(c, r)
        Daylight.Guarded(point, c, r, S.frame)
        if not far then return end
        c:SetAlpha(0)
        ns.Passage.Forget(c)
        ns.Passage.Light(c, true, fadeRow, false, "NORMAL")
    end)
end

-- The eye art over the frame reaches h over its top now, in its units: the rows above move with it, but in a fight.
-- turned: another picture stands there, so they fade in at their new place.
local function lift(S, h, turned)
    if S.lift == h then return end
    local was = stands(S)
    S.lift = h
    if InCombatLockdown() and not S.sample then
        S.waiting = true
    elseif S.sample or not S.braced then
        settle(S, turned and was or stands(S))
    end
end

-- Puts the rows above at h until the next call, or back on the art with nil.
local function put(S, h)
    local was = stands(S)
    S.braced = h
    settle(S, was)
end

-- A fight starts, the last moment a row can be placed: the rows above go to h, where the art opens to, until it ends.
local function brace(S, h)
    if S.sample or not S.plan then return end
    put(S, h)
end
function unbrace(S) put(S, nil) end

-- Hides both rows (the frame let go); out of combat only.
local function hide(S)
    if InCombatLockdown() and not S.sample then return end
    S.waiting = nil
    for _, kind in ipairs({ "debuff", "buff" }) do
        if S[kind] then S[kind]:Hide() end
    end
end

-- The unit behind set S is another one now (Daylight UI's Auras.Refresh, Auras.lua:977-988,
-- called on PLAYER_TARGET_CHANGED, Units.lua:620). A container reads its auras again only on an
-- aura change or when shown, so each reads them now. A friend become an enemy, or back, gives
-- the room to the dispellable others or the rest first; the total stays, so nothing moves.
local function refresh(S)
    local c = S.debuff
    if c and S.rules and S.rules.split and S.st and S.debuffCount then
        local h = helpable(S)
        if h ~= nil and h ~= S.helpable then split(c, S.st, S.debuffCount) end
    end
    for _, kind in ipairs({ "debuff", "buff" }) do
        local box = S[kind]
        if box then Daylight.Guarded(box.UpdateAllAuras, box) end
    end
end

-- The player frame's set, the module's own.
function PA.Apply(frame, st) return apply(set, frame, st) end
function PA.Head(h) return head(set, h) end
function PA.Lift(h, turned) return lift(set, h, turned) end
function PA.Brace(h) return brace(set, h) end
function PA.Below(...) return below(set, ...) end
function PA.Hide() return hide(set) end
function PA.Refresh() return refresh(set) end
function PA.Repaint() return repaint(set) end

-- For the probe and the tests: the containers, the last plan and counts.
function PA.Set() return set end

-- Party uses the same per-instance set, room, swap and release hooks. Only
-- the returned holders are ours to place. Daylight owns the live icons,
-- filters, list edits, timers and the containers inside those holders.
--
-- which: the row's filter (GroupHeader.Which), nil for the public row. A row with one is a single group
-- of Daylight UI's own party and raid frames, spaced as theirs. inside: the row stands on the member, at
-- its middle or in its bottom right corner, and its icons take no tooltip, so a cast over them reaches
-- the member.
local kinds = { "buff", "debuff", "cc" }
PA.KINDS = kinds
PA.ROWS = { buff = "buffs", debuff = "debuffs", cc = "cc" }   -- Daylight UI's names for them
local TILE_GAP = 2

-- A member row's Paper tags look from its settings, or nil. An icon inside the tile or on the tab has no room for a tag, so its
-- time stands over the icon's foot.
function PA.MemberPaper(st, kind)
    if not st["auraLook.on"] or st["auraLook.style"] ~= "paper" then return nil end
    local at, timer = st[kind .. ".anchor"] or "center", st[kind .. ".timer"] ~= false
    return PA.PaperLook(function(key, d)
        local v = st["auraPaper." .. key]
        if v == nil then return d end
        return v
    end, { tagged = timer and at == "tile", last = timer and at ~= "tile", buff = kind == "buff" })
end

-- px: one physical px on the member, for the gaps the icons really have (evenGap). Without it the row is as long as with the gap as set.
local function sidePlan(st, kind, px)
    local s = dims(st[kind .. ".size"] / Player.REF)
    local n = st[kind .. ".count"]
    local which, anchor = st[kind .. ".which"] or nil, st[kind .. ".anchor"] or "center"
    local timer = st[kind .. ".timer"] ~= false
    local time = kind == "buff" and CURATED.buffTimeSize or CURATED.debuffTimeSize
    -- AuraRow counts each part separately (API.md 1215). Leave room for
    -- all three debuff groups even with growth back toward the member.
    local count = kind == "debuff" and not which and 3 * n or n
    local paper = PA.MemberPaper(st, kind)
    local rise = timer and not paper and time * Style.AURA.timeRise or 0
    local drop = paper and AuraPaper.Drop(paper, s[1]) or 0
    local gap = which and kind ~= "buff" and TILE_GAP or Style.AURA.gap
    return { w = s[1], h = s[2], count = n, grow = st[kind .. ".grow"], side = st[kind .. ".side"],
        name = anchor == "name", center = anchor == "center", corner = anchor == "corner",
        inside = anchor == "center" or anchor == "corner", which = which, timer = timer, swipe = st[kind .. ".swipe"] == true,
        gap = gap, line = lineFor(s[1], px and Geometry.EvenGap(s[1], gap, px) or gap, count), time = time, rise = rise, drop = drop, height = s[2] + rise + drop }
end

-- On the tile edge keep the full capacity of intersecting rows clear. On
-- the rail only other rail rows take space. Neither uses a live aura count.
local function privatePlan(st, plan, used, belowRail)
    local ref, d = Player.REF, plan.debuff
    local count = st["private.count"]
    -- Centered on the tile, the first slot in the middle and the rest toward the growth.
    if st["private.anchor"] == "center" then
        local size = st["private.size"] / ref
        local step = size + st["private.spacing"] / ref
        return { count = count, size = size, x = 0, y = 0, step = st["private.grow"] == "left" and -step or step,
            name = false, side = "center", edge = "CENTER" }
    end
    local name = st["private.anchor"] == "name"
    local side = name and "right" or st["private.side"] == "debuff" and d.side or st["private.side"]
    local top, bottom = st.railHeight / ref, -(st.h + st.gap + st.powerHeight)
    if not name and belowRail and side == "right" then top = 0 end
    local size = st["private.size"] / ref
    local y, span = -top / 2, used
    if not name then
        y = not d.name and not d.corner and d.count > 0 and (d.y - d.h / 2) * d.scale or (top + bottom) / 2
        span = 0

        -- What stands beside the member on this side: the row starts past it, or past a row that already does.

        if st.past then span = st.past[side] / ref end
        for _, kind in ipairs({ "buff", "debuff" }) do
            local r = plan[kind]
            if not r.name and not r.inside and r.count > 0 and r.side == side and y + size / 2 > (r.y - r.h - r.drop) * r.scale
                    and y - size / 2 < (r.y + r.rise) * r.scale then
                span = math.max(span, st[(r.reach and "debuff" or kind) .. ".gap"] / ref + (r.reach or r.line) * r.scale)
            end
        end
    end
    local step = size + st["private.spacing"] / ref
    local x = span + st["private.gap"] / ref + size / 2
    if side ~= st["private.grow"] then x, step = x + (count - 1) * step, -step end
    if side == "left" then x, step = -x, -step end
    return { count = count, size = size, x = x, y = y, step = step, name = name, side = side,
        edge = side == "left" and "TOPLEFT" or "TOPRIGHT" }
end

-- Whether a member's settings put the buffs behind the debuffs on one line: both at the tile's edge, on one side, growing away
-- from it. A row in a well, which reserves its full length, leaves two lines. Buffs on that line have no gap of their own to the tile.
function PA.Joined(st)
    if st["auras.join"] ~= "line" or st["buff.side"] ~= st["debuff.side"] then return false end
    for _, kind in ipairs({ "buff", "debuff" }) do
        if st[kind .. ".count"] == 0 or st[kind .. ".anchor"] ~= "tile" or st[kind .. ".grow"] ~= st[kind .. ".side"]
            or st[kind .. ".wellAlpha"] > 0 then return false end
    end
    return true
end

-- Shared immutable layout, in UI units. The frame at the end of the tab
-- follows the factory's plain or full-width name box, even on a combat swap.
function PA.MemberPlan(st, px)
    local plan = { buff = sidePlan(st, "buff", px), debuff = sidePlan(st, "debuff", px), cc = sidePlan(st, "cc", px) }
    local ref, rail, gap = Player.REF, st.railHeight / Player.REF, Style.AURA.gap
    local body, used = st.h + st.gap + st.powerHeight, 0
    -- Short private rows fit beside the tab. For longer runs let the rail
    -- extend past the tile and keep any right-side rows below that band.
    local belowRail = plan.buff.name and plan.buff.count > 0 or plan.debuff.name and plan.debuff.count > 0
    local count = st["private.count"]
    if not belowRail and st["private.anchor"] == "name" and count > 0 then
        local span = st["private.gap"] + count * st["private.size"]
            + (count - 1) * st["private.spacing"] + 2
        belowRail = span + st.railLayout.inset > st.width - st.railLayout.minW
        if not belowRail then plan.railRoom = span end
    end
    local join = PA.Joined(st) and Style.PARTY.join / ref or nil
    for _, kind in ipairs(kinds) do
        local r = plan[kind]
        local other = kind == "buff" and plan.debuff or plan.buff
        local x, top = (st[kind .. ".gap"] or 0) / ref
        if r.center then
            -- Centered on the tile at the set size, growing either way from the middle. The first crowd
            -- control icon stands in the middle and the others past it.
            r.scale = 1
            local half = (kind == "cc" and r.w or r.line) / 2
            r.x, r.y = r.grow == "left" and half or -half, r.h / 2
            r.anchor, r.edge = r.grow == "left" and "TOPRIGHT" or "TOPLEFT", "CENTER"
        elseif r.corner then
            -- The first icon fills the corner and the others follow it, over the tile's side when they grow right.
            r.scale = 1
            r.x, r.y = r.grow == "left" and 0 or -r.w, r.h
            r.anchor, r.edge = r.grow == "left" and "TOPRIGHT" or "TOPLEFT", "BOTTOMRIGHT"
        elseif r.name then
            r.side, r.scale = "right", 1
            top, x = (rail - r.scale * r.height) / 2, x + used
            if r.count > 0 then used = x + r.line * r.scale end
        else
            local paired = not join and not other.name and not other.inside and r.side == other.side and other.count > 0
            local need = r.height + (paired and other.height + gap or 0)
            local head = belowRail and r.side == "right" and 0 or rail
            local room = head + body
            -- The set size is the size drawn. A pair taller than the member overhangs both ends.
            r.scale = 1
            top = (room - need) / 2 - head
            if paired and kind == "debuff" then top = top + (other.height + gap) * r.scale end
        end
        if not r.inside then
            x = x / r.scale
            if r.side ~= r.grow then x = x + r.line end
            r.x, r.y = r.side == "right" and x or -x, -top / r.scale - r.rise
            r.anchor = r.grow == "left" and "TOPRIGHT" or "TOPLEFT"
            r.edge = r.side == "right" and "TOPRIGHT" or "TOPLEFT"
        end
    end
    if join then
        local b, d = plan.buff, plan.debuff
        b.reach = d.line + join + b.line
        b.x = d.x + (b.side == "right" and 1 or -1) * (d.line + join)
    end
    plan.private = privatePlan(st, plan, used, belowRail)
    -- Apply user offsets last. Moving one row never drags its neighbors.
    for _, kind in ipairs({ "buff", "debuff", "cc", "private" }) do
        local r = plan[kind]
        local k = ref * (r.scale or 1)
        r.x, r.y = r.x + st[kind .. ".x"] / k, r.y + st[kind .. ".y"] / k
    end
    if join then plan.join = { gap = join, x = (st["buff.x"] - st["debuff.x"]) / ref, y = plan.buff.y - plan.debuff.y } end
    return plan
end

-- The plan of st on member frame. Every member drawn at one scale shares it.
local function planOn(st, frame)
    local px = Geometry.Px(frame, 1)
    st.plans = st.plans or {}
    st.plans[px] = st.plans[px] or PA.MemberPlan(st, px)
    return st.plans[px]
end

-- The space between the icons of member row row, laid out by r.
local function evenGap(row, r) return Geometry.EvenGap(r.w, r.gap, Geometry.Px(row, 1)) end

-- A plain test row (/dui test) never points at a real unit. Reuse the Player icon
-- parts, including the crop and timer, with text from the fixture only.
local function sampleRow(S, kind, r)
    local row = S[kind] or CreateFrame("Frame", nil, kind == "cc" and S.over or S.rows)
    row.icons = row.icons or {}
    row:SetSize(r.line, r.h)

    -- A row with a filter shows no long buff, as in Daylight UI's test mode.

    local list = {}
    for _, a in ipairs(S.fx[kind] or {}) do
        if not (r.which and a.long) then list[#list + 1] = a end
    end
    for i = #list + 1, #row.icons do row.icons[i].frame:Hide() end
    local gap = evenGap(row, r)
    for i, a in ipairs(list) do
        local p = row.icons[i]
        if not p then
            local btn = CreateFrame("Frame", nil, row)
            p = Render.AuraParts(btn, { w = r.w, h = r.h, timeSize = r.time, countSize = CURATED.debuffCountSize,
                buff = kind == "buff", font = PA.FONT, over = true })
            p.frame, row.icons[i] = btn, p
        end
        Render.AuraSample(p, a)
        local x = (i - 1) * (r.w + gap)
        p.time:SetShown(r.timer)
        p.frame:SetSize(r.w, r.h)
        p.frame:ClearAllPoints()
        p.frame:SetPoint(r.anchor, row, r.anchor, r.grow == "left" and -x or x, 0)
        p.icon:SetTexCoord(Render.AuraCrop(r.w, r.h))
        local edge = a.dispel and S.st.cue.square.colors[a.dispel] or p.edge and Style.AURA.debuffBorder or Style.AURA.border
        local look = S.st.auraLook
        local paper = look and look.paper and look.paper[kind]
        Render.AuraBorder(p.frame, p, { px = paper and 0 or Style.AURA.borderPx, edge = edge })
        -- The live rows' icon look (GroupHeader.AuraIcons) on the sample.
        local ink = look and look.ink
        Render.AuraText(p, PA.FONT, ink and (kind == "buff" and ink.buffTime or ink.debuffTime) or r.time,
            ink and ink.count or CURATED.debuffCountSize)
        -- parts.quiet is Render.AuraQuiet's; the group look keeps its own parts.
        p.groupLook = p.groupLook or {}
        local parts = { icon = p.icon, shade = p.shade, cd = p.cd, time = p.time, count = p.count, over = p.over, buff = kind == "buff",
            w = r.w, h = r.h,
            sample = { dispel = a.dispel, time = r.timer and a.time or nil, count = a.count } }
        if not paper then AuraPaper.Away(p.frame, p.groupLook, parts) end
        if paper then look = nil end
        Render.GroupAuraLook(p.frame, p.groupLook, { buff = kind == "buff", time = p.time, count = p.count,
            bare = look and look.bare and look.bare[kind],
            base = { file = Media.FontFile(PA.FONT), flags = "", ink = Style.InkOf("VALUE") or Style.AURA.time } }, look or nil)
        -- The Quiet outline replaces a buff's own; AuraBorder shows it again with the look off.
        if look and kind == "buff" then
            for _, t in ipairs(p.outline or {}) do t:Hide() end
        end
        if paper then AuraPaper.Dress(p.frame, p.groupLook, parts, paper) end
        p.frame:SetShown(i <= r.count)
    end
    return row
end

-- A public row's construction options are immutable. Reuse holders across
-- paints, unit changes and returns to a previous choice. Slots can be vacant
-- during setup, so prime those holders hidden before the first combat join.
-- A Settings Preview's fixture makes its own holder (fx.auraRow), Daylight's row on plain frames.
local function publicRow(S, kind, r, unit)
    local hideList, only = S.st[kind .. ".hide"], S.st[kind .. ".only"]
    local id = table.concat({ kind, r.w, r.count, r.grow, hideList, only, r.which or "", tostring(r.timer), tostring(r.swipe),
        tostring(r.inside) }, ":")
    local row = S.holders[id]
    if not row then
        local make = S.fx and S.fx.auraRow or Daylight.AuraRow
        row = make(kind == "cc" and S.over or S.rows, unit or "player", { kind = PA.ROWS[kind], size = r.w, count = r.count,
            grow = r.grow, down = true, hide = hideList, only = only, which = r.which, gap = r.gap, timer = r.timer, swipe = r.swipe,
            tips = not r.inside })
        if not (row and type(row.SetUnit) == "function") then
            if row then row:Hide() end
            return nil
        end
        S.holders[id] = row
    end
    return row
end

local function placeMember(S, kind, unit)
    local st, r = S.st, S.plan[kind]
    local row
    if S.sampled then
        row = sampleRow(S, kind, r)
    elseif r.count > 0 then
        row = publicRow(S, kind, r, unit)
        if row then ns.GroupHeader.AuraIcons.Track(S, kind, row) end
    end
    if S[kind] and row ~= S[kind] then S[kind]:Hide() end
    S[kind], S.counts[kind] = row, r.count
    local well = S.place[kind]
    if not row then
        if well then well:Hide() end
        return
    end
    row:SetScale(r.scale)
    row:ClearAllPoints()
    row:SetPoint(r.anchor, r.name and S.rail or S.frame, r.edge, r.x, r.y)
    if S.sampled then row:SetAlpha(st[kind .. ".alpha"]) end
    -- Color on an optional well, leaving the player's icon art intact. The crowd control icon has none.
    if (st[kind .. ".wellAlpha"] or 0) == 0 then
        if well then well:Hide() end
        return
    end
    well = well or Render.Solid(S.wells, "BACKGROUND")
    S.place[kind] = well
    well:ClearAllPoints()
    well:SetPoint(r.anchor, row, r.anchor, 0, 0)
    well:SetSize(r.line * r.scale, r.h * r.scale)
    Render.Paint(well, st[kind .. ".color"], st[kind .. ".wellAlpha"] * st[kind .. ".alpha"])
end

-- Puts the buffs past the last debuff shown (MemberPlan's join). The client sizes a container to its icons and lets one that
-- has groups hang off another, so the buffs close up as debuffs come and go, in a fight too, and nothing reads an aura. A
-- container without icons is EMPTY wide, and the buffs then stand where the first debuff would. Every live row's icons stand whole
-- px apart.
local EMPTY = 1
local function joinRows(S)
    local b, d, J = S.buff, S.debuff, S.plan.join
    local right = S.plan.debuff.side == "right"
    local box = d and d.container
    for _, kind in ipairs(kinds) do
        local row, r = S[kind], S.plan[kind]
        if row and row.container then
            Daylight.GroupAuras.Trail(row.container, r, evenGap(row, r), kind == "debuff" and J and J.gap + EMPTY or 0)
        end
    end
    if not b then return end
    local near = right and "TOPLEFT" or "TOPRIGHT"
    if S.sampled then
        if not (J and d) then return end
        local n, r = 0, S.plan.debuff
        for _, p in ipairs(d.icons) do n = n + (p.frame:IsShown() and 1 or 0) end
        local past = n > 0 and lineFor(r.w, evenGap(d, r), n) + J.gap or 0
        b:SetPoint(near, S.frame, S.plan.buff.edge, r.x + (right and past or -past) + J.x, S.plan.buff.y)
        return
    end
    local row = b.container
    if not (J and box or b.joined) then return end
    b.joined = J ~= nil and box ~= nil and Daylight.GroupAuras.Grouped(row) and Daylight.GroupAuras.Grouped(box)
    row:ClearAllPoints()
    if not (b.joined and Daylight.Guarded(row.SetPoint, row, near, box, right and "TOPRIGHT" or "TOPLEFT",
            J.x + (right and -EMPTY or EMPTY), J.y)) then
        local r = S.plan.buff
        row:SetPoint(r.anchor, b, r.anchor, 0, 0)
    end
end

-- A new container has a readable nil token. A refused or secret read
-- cannot tell us whether SetUnit would actually trigger a refresh.
local function containerUnit(box)
    if not box then return end
    local ok, unit = Daylight.Guarded(box.GetUnit, box)
    if ok and not secret(unit) then return unit, true end
end

local function refreshCue(box, unit)
    local current, readable = containerUnit(box)
    if not readable then return nil, false end
    local ok
    if current == unit then
        ok = Daylight.Guarded(box.UpdateAllAuras, box)
    else
        ok = Daylight.Guarded(box.SetUnit, box, unit)
    end
    -- Forever commits the token before refreshing. Even on failure,
    -- cache the actual token separately from the success of the read.
    local actual = containerUnit(box)
    return actual, ok and actual == unit
end

local function memberRows(S)
    local api = { Set = function() return S end }
    local bound = {}
    -- The group's cue and private anchors (GroupHeader.Auras), Party's when none was named.
    local function hooks() return S.hooks or ns.Party end
    -- A registered private slot on the tab moves if the name resizes it,
    -- even without a single SetPoint on the slot itself.
    function api.DeferRail(unit, refresh)
        local p = S.private
        if not (p and p.unit and p.unit == unit and p.plan.name and PA.Restricted()) then return false end
        PA.After(S, refresh)
        return true
    end
    local function show(kind, on)
        local row = S[kind]
        local draw = on and row ~= nil and (S.sampled or bound[kind] == row) and S.counts[kind] > 0
        if row then row:SetShown(draw) end
        if S.place[kind] then S.place[kind]:SetShown(draw and (S.st[kind .. ".wellAlpha"] or 0) > 0) end
    end
    function api.Hide()
        S.unit, S.seen = nil, nil
        hooks().SyncPrivate(S)
        for _, kind in ipairs(kinds) do show(kind, false) end
        if S.dispel and S.dispel.container then S.dispel.container:Hide() end
    end
    -- Live icons take alpha from their AuraContainer. Plain samples and
    -- wells already inherit the member's fade, and so does a preview's container of plain
    -- frames. Never read back a range alpha.
    function api.Fade(paint, base)
        if S.sampled then return end
        if S.fx then base = 1 end
        for _, kind in ipairs(kinds) do
            local row = S[kind]
            if row and row.container then paint(row.container, base * S.st[kind .. ".alpha"]) end
        end
        if S.dispel and S.dispel.container then paint(S.dispel.container, base) end
    end
    -- Beyond sight the game can lose who cast an aura and the flags of the debuff groups, crowd
    -- control and the dispel filter. Never interpret that as a positive dispel.
    function api.Sight(force)
        if not S.unit or S.sampled then return end
        local v = S.fx ~= nil or UnitIsVisible(S.unit)
        local seen = S.seen
        if not secret(v) then seen = v == true end
        if not force and S.seen == seen then return end
        S.seen = seen
        show("debuff", seen == true)
        show("cc", seen == true)
        if S.st["buff.which"] then show("buff", seen == true) end
        local d = S.dispel
        if d and d.container then d.container:SetShown(seen == true and d.ready == true) end
    end
    function api.Refresh(unit, layout)
        if not unit then return api.Hide() end
        if S.unit ~= unit then S.seen, layout = nil, false end
        S.unit = unit
        hooks().SyncPrivate(S)
        if S.sampled then
            for _, kind in ipairs(kinds) do show(kind, true) end
            return
        end
        for _, kind in ipairs(kinds) do
            local row = S[kind]
            if not row then
                bound[kind] = nil
            elseif not layout or bound[kind] ~= row then
                -- Daylight's Point catches a refused container SetUnit.
                local ok = Daylight.Guarded(row.SetUnit, unit)
                bound[kind] = ok and containerUnit(row.container) == unit and row or nil
            end
        end
        show("buff", true)
        local d = S.dispel
        if d and d.container and (not layout or not d.ready or d.unit ~= unit) then
            d.unit, d.ready = refreshCue(d.container, unit)
        end
        api.Sight(true)
    end
    function api.Member(f, st, unit, fx)
        -- A fixture's rows are plain frames, so they are laid out in a fight too.
        if InCombatLockdown() and not fx then return api.Refresh(unit) end
        if S.frame ~= f.frame then
            api.Hide()
            S.frame, S.holders, S.place, S.dispel = f.frame, {}, {}, nil
            S.rows, S.wells, S.over = CreateFrame("Frame", nil, f.frame), CreateFrame("Frame", nil, f.frame),
                CreateFrame("Frame", nil, f.frame)
            for _, host in ipairs({ S.rows, S.wells, S.over }) do
                host:SetAllPoints(f.frame)
                host:EnableMouse(false)
            end
        end
        -- Rows and wells stand over every health layer at any anchor. A live icon, three levels
        -- over its host, and its sweep stay under a private icon and the dispel cue. The crowd control
        -- icon stands over the member's own texts and the other rows' times too.
        local base = f.health:GetFrameLevel()
        if not secret(base) and type(base) == "number" then
            local top = base + Render.MATERIAL_LEVELS.flash
            S.rows:SetFrameLevel(top)
            S.wells:SetFrameLevel(top + 1)
            S.over:SetFrameLevel(top + 5)
        end
        S.st, S.fx, S.plan, S.rail = st, fx, planOn(st, f.frame), f.rail.frame
        S.sampled = fx ~= nil and fx.auraRow == nil
        for _, kind in ipairs(kinds) do placeMember(S, kind, unit) end
        joinRows(S)
        if not S.sampled then ns.GroupHeader.AuraIcons.Refresh(S) end
        S.dispel = hooks().Dispel(f, st, fx, S.dispel)
        api.Refresh(unit, true)
    end
    return api
end

-- Set S's calls, for Player.New's auras.
local function calls(S)
    S.api = {
        Apply = function(frame, st) return apply(S, frame, st) end,
        Head = function(h) return head(S, h) end,
        Lift = function(h, turned) return lift(S, h, turned) end,
        Brace = function(h) return brace(S, h) end,
        Below = function(...) return below(S, ...) end,
        Hide = function() return hide(S) end,
        Refresh = function() return refresh(S) end,
        Repaint = function() return repaint(S) end,
        ListsChanged = function() return listsChanged(S) end,
        Set = function() return S end,
    }
    return S.api
end

-- A Settings Preview's rows for a unit with aura rules rules: the live rows' own set and calls, on
-- sample's containers (newSet).
function PA.Sample(unit, rules, sample)
    return calls(newSet({ unit = unit, rules = PA.RULES[rules], sample = sample }))
end

-- Each instance has a set for its lifetime. The player uses the module's own
-- set. Party has a fixed footprint and passes its side rows to Member instead
-- of asking for head and foot room around a single unit.
local byKey = {}
function PA.For(key, unit, rules, hooks)
    if key == Player.KEY then return PA end
    local api = byKey[key]
    if api then return api end
    local S = newSet({ unit = unit, tag = key .. ":", rules = PA.RULES[rules] })
    if rules == "party" then
        S.hooks = hooks
        byKey[key] = memberRows(S)
        return byKey[key]
    end
    api = calls(S)
    sets[#sets + 1] = S
    byKey[key] = api
    return api
end
