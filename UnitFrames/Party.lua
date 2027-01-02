-- The party stand-in. The secure header owns membership and clicks. Each slot has
-- one plain unit-factory tile for the life of its button (Study 031 A R2).
local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Layout, Player, Style = ns.Daylight, ns.Geometry, ns.Layout, ns.Player, ns.Style
local Construct, Render = ns.Construct, ns.Render
local PA, REF = Style.PARTY, Player.REF
local Party = { DEFAULTS = {}, SETTINGS = {} }
ns.Party = Party

-- Only Party properties belong in instances.party. A retired preset can remain in
-- the profile. No value in it is a setting to apply to Daylight UI.
local follow = { keys = {}, inherits = {}, computed = {} }
local function prop(key, default, spec)
    Party.DEFAULTS[key], Party.SETTINGS[key] = default, spec
    follow.keys[#follow.keys + 1] = key
end

prop("showPlayer", false, "switch")
prop("sortBy", "role", { "role", "index", "name" })
for _, p in ipairs(Style.PARTY_PROPS) do prop(p[1], p[3], p[4]) end
Style.MemberTextFollow(follow.computed, "percent")
ns.GroupHeader.MemberProps(prop, Party.DEFAULTS, Party.SETTINGS, follow)

-- Global appearance (Links.lua): the settings read through a view, so the links read there.
local Links = ns.Links
Party.FOLLOW = follow
follow.link, follow.linked = Links.Stage("party")
ns.GroupHeader.Sections({ "party" }, Style.PARTY_PROPS, { "percent" })

-- Reuse Ivory Pulse's schema and state palette. Only the Party store supplies
-- values. No adoption of a player's personal bar, mover or native settings.
local function castProp(key, default, spec)
    if default == nil then default = Player.DEFAULTS[key] end
    prop(key, default, spec or Player.SETTINGS[key])
end

local PT, C = ns.PlayerTiming, PA.cast
for _, key in ipairs({ "cast.on", "cast.reverse", "castFace.stop", "castFace.alpha", "castFace.texture", "castWell.color",
        "castWell.alpha", "castProtected.rim", "castInterrupted.rim", "castCompleted.hold", "castShadow.color",
        "castShadow.alpha", "castShadow.spread", "castShadow.x", "castBloom.spread" }) do
    castProp(key)
end
castProp("castShape.cut", C.cut)
castProp("castShape.tail", C.tail)
castProp("castShadow.softness", C.softness)
castProp("castShadow.y", 0)
castProp("castBloom.softness", C.softness)
for _, state in ipairs(PT.STATES) do
    for i = 1, 3 do castProp(PT.STATE_GROUP[state] .. ".color" .. i) end
end
for _, layer in ipairs({ "castRim", "castBloom", "castGlow", "castEdge" }) do
    for _, key in ipairs({ ".source", ".custom", ".alpha" }) do castProp(layer .. key) end
    if layer ~= "castBloom" then castProp(layer .. ".size", layer == "castGlow" and C.glow or C.line) end
end
for _, layer in ipairs({ "castTicks", "castHatch", "castFault" }) do
    castProp(layer .. ".color")
    castProp(layer .. ".alpha")
    castProp(layer .. ".size", layer ~= "castHatch" and C.line or nil)
end
for _, layer in ipairs({ "castDots", "castBurst" }) do
    for _, key in ipairs({ ".color", ".alpha" }) do castProp(layer .. key) end
    castProp(layer .. ".size", layer == "castBurst" and C.burst or nil)
end
castProp("castBurst.rate")
for _, key in ipairs({ "color", "slash", "alpha", "speed" }) do castProp("castShatter." .. key) end
castProp("castShatter.size", C.burst)
for _, text in ipairs({ "castSpell", "castTime" }) do
    castProp(text .. ".show")
    castProp(text .. ".alpha")
    castProp(text .. ".custom", Style.CAST.text.ink)
    castProp(text .. ".size", C.text, { lo = 6, hi = 48 })
end

-- The Cast tab's section: every setting it shows.
do
    local keys = {}
    for _, key in ipairs(follow.keys) do
        if key:find("^cast") then keys[#keys + 1] = key end
    end
    Links.Section("party", "cast", keys)
end

local function secret(v) return issecretvalue and issecretvalue(v) end

local function allowed(key, value)
    if not Party.SETTINGS[key] or secret(value) then return nil end
    local v = Player.Allowed(Party.SETTINGS[key], value)
    if v and (key == "buff.count" or key == "debuff.count" or key == "cc.count" or key == "private.count") then return math.floor(v) end
    -- The factory has already rejected secret and out-of-range color channels.
    -- A NaN can pass both range comparisons in an old appearance store.
    if type(v) == "table" then
        for _, channel in ipairs(v) do if channel ~= channel then return nil end end
    end
    return v
end

-- Reading the page and drawing with defaults create no profile data. Keep a view
-- of old stores too, so opening one cannot migrate or overwrite a retired key.
local saved, view, profile
function Party.Settings()
    local s, db = Layout.Peek("party"), ns.mod and ns.mod.db
    if view and saved == s and profile == db then return view end
    -- A view is built fresh from the saved values; it has nothing to migrate.
    saved, view, profile = s, { schema = Layout.SCHEMA }, db
    if s then
        for _, key in ipairs(follow.keys) do view[key] = allowed(key, rawget(s, key)) end
        view[Links.FOLLOW_KEY] = rawget(s, Links.FOLLOW_KEY)
    end
    return Layout.Fill(view, Party.DEFAULTS, follow)
end

function Party.Set(key, value)
    if secret(key) or type(key) ~= "string" or not Party.SETTINGS[key] or secret(value) then return false end
    if type(value) ~= "nil" then
        value = allowed(key, value)
        if type(value) == "nil" then return false end
    end
    local s = Layout.Store("party")
    if not s then return false end
    s[key] = value
    Party.Redraw()
    return true
end

-- Reads the saved settings again and draws them.
function Party.Redraw()
    view = nil
    if ns.IsOn("party.enabled") then Party.Apply() end
end

-- The saved table Use global, Follow global and Reset section edit, made when there is none.
function Party.Own() return (Layout.Store("party")) end

-- A global edit draws the party as a local edit does: at once, or after a fight.
Links.REDRAW.party = function(k)
    if not Links.Follows("party", Party.Settings(), k) then return end
    Party.Redraw()
    return true
end

-- Translate reference px to the factory's UI units only where its contract calls
-- for units. This snapshot is shared by the five instances and replaced together
-- with the button geometry. A fight can therefore never mix two sizes.
local active
local function unitStore() return active end

local function appearance(s)
    local rail, level = PA.rail, s["rail.level.on"]
    local dh = (s.railHeight - rail.h) / 2
    -- The type draws at its set size. Reserve the level's two digits without measuring the
    -- member's level.
    local function textSize(part)
        return s["rail." .. part .. ".size"]
    end
    local function baseline(face, size)
        local a = Style.UNIT.ascent
        local drop = face.base + dh - (size - face.size) * (a - 0.5)
        -- A face taller than the tab overhangs both ends, centered on it.
        if size > s.railHeight then return s.railHeight / 2 - (a - 0.5) * size end
        return math.max((1 - a) * size, math.min(drop, s.railHeight - a * size))
    end
    local lp, np = textSize("level"), textSize("name")
    local extra = math.max(0, lp / rail.level.size - 1) * (rail.divider.x - rail.level.x)
    local cut = math.min(s.bevel, s.height / 2)
    local percentRight = s.fillFrom == "left"
    local u = {
        architecture = "v2", w = s.width / REF, h = s.height / REF, arrangement = "under",
        powerHeight = s.stripHeight / REF, gap = s.stripGap / REF, rowSplit = 0, ["swing.width"] = 1,
        powerWidth = math.max(1, s.width - PA.strip.lane) / REF, showPower = true, showPowerText = false,
        showName = false, showClassLabel = false, showAmount = false, showLevel = false, nameLimitLen = 0,
        showLeader = false, showPvP = false, showPercent = s["percent.on"], bigNumber = true, percentSign = true,
        ["health.source"] = s["fill.source"], ["health.mode"] = s["fill.source"] == "custom" and "chromatic" or "solid",
        ["health.custom"] = s["fill.from"], ["health.custom2"] = s["fill.to"], ["health.alpha"] = s["fill.alpha"],
        ["health.cut"] = cut, ["health.saturation"] = 1, ["health.brightness"] = 1,
        ["missing.color"] = s["well.color"], ["missing.alpha"] = s["well.alpha"],
        ["border.size"] = s["rim.size"], ["border.alpha"] = s["rim.alpha"], ["border.damageFlash"] = false,
        ["border.healFlash"] = false,
        ["ghost.on"] = false, ["glow.strength"] = 0, ["identity.kind"] = "none", ["texture.kind"] = "smooth",
        ["bloom.saturation"] = 1, ["shadow.spread"] = 0, ["shadow.y"] = -s["shadow.y"],
        underline = { size = s["underline.size"], alpha = s["underline.alpha"], color = s["underline.color"],
            bottom = PA.underline.bottom },
        ["rail.on"] = true, ["rail.flip"] = false, ["rail.height"] = s.railHeight, ["rail.cut"] = rail.cut,
        ["rail.maxWidth"] = s.width, ["rail.glow.on"] = false,
        ["rail.border.source"] = s["rail.rim.source"], ["rail.border.color"] = s["rail.rim.color"],
        ["rail.border.alpha"] = s["rail.rim.alpha"], ["rail.border.size"] = s["rail.rim.size"],
        ["rail.level.size"] = lp, ["rail.name.size"] = np,
        ["rail.divider.size"] = level and s["rail.divider.size"] or 0,
        railLayout = { minW = rail.minW, inset = rail.inset, ink = rail.ink,
            level = { x = rail.level.x, base = baseline(rail.level, lp) },
            divider = { x = rail.divider.x + extra, top = rail.divider.top + dh, bottom = rail.divider.bottom + dh },
            name = { x = level and rail.name.x + extra or rail.level.x, base = baseline(rail.name, np), pad = rail.name.pad } },
        ["percent.align"] = percentRight and "RIGHT" or "LEFT", ["percent.font"] = ns.Media.DISPLAY,
        ["percent.outline"] = "THICKOUTLINE", ["percent.shadow"] = s["percent.shadow"],
        ["percent.source"] = s["percent.source"] == "classdark" and "classdark" or "custom",
        ["percent.custom"] = s["percent.color"], ["percent.alpha"] = s["percent.alpha"],
        ["percent.size"] = s["percent.size"] / REF,
        ["percent.x"] = (percentRight and -1 or 1) * (cut + s["percent.x"]) / REF,
        ["percent.y"] = s["percent.y"] / REF,
        ["power.look"] = "C", ["power.cut"] = 2, ["power.tail"] = 2, ["power.tone.alpha"] = 0, ["power.shine.alpha"] = 0,
        ["power.source"] = s["strip.fill.source"] == "custom" and "custom" or "power",
        ["power.mode"] = s["strip.fill.source"] == "custom" and "chromatic" or "solid",
        ["power.custom"] = s["strip.fill.from"], ["power.custom2"] = s["strip.fill.to"],
        ["power.fill.texture"] = s["strip.fill.texture"], ["power.alpha"] = s["strip.fill.alpha"], ["power.saturation"] = 1, ["power.brightness"] = 1,
        ["power.missing.color"] = s["strip.well.color"], ["power.missing.alpha"] = s["strip.well.alpha"],
        ["power.border.source"] = s["strip.source"],
        ["power.border.color"] = s["strip.color"], ["power.border.alpha"] = s["strip.alpha"],
        ["power.border.size"] = s["strip.size"], ["power.bloom.alpha"] = 0, ["power.shadow.alpha"] = 0,
        ["predict.source"] = "custom", ["predict.look"] = s["predict.look"],
        ["cast.look"] = "ivory", ["cast.at"] = "below", ["castText.place"] = "inside",
        ["cast.width"] = math.max(1, s.width - PA.strip.lane) / REF, ["cast.height"] = s["cast.height"] / REF, ["cast.gap"] = (s.stripGap + s.stripHeight + s["cast.gap"]) / REF,
        ["cast.reveal"] = false, ["cast.instant"] = false, ["castTime.stateInk"] = false,
    }
    for _, t in ipairs({ "castSpell.", "castTime." }) do
        u[t .. "show"] = s[t .. "show"]
        u[t .. "source"], u[t .. "font"] = "custom", PA.font
        u[t .. "size"] = s[t .. "size"] / REF
    end
    for _, t in ipairs({ "rail.level.", "rail.name." }) do
        u[t .. "source"], u[t .. "custom"] = "custom", s[t .. "color"]
        u[t .. "font"], u[t .. "outline"], u[t .. "shadow"] = PA.font, "", false
    end
    for _, key in ipairs(follow.keys) do
        if type(u[key]) == "nil" then u[key] = s[key] end
    end
    ns.GroupHeader.Rows(u, s, "party")
    -- A portrait beside the tile, and Daylight UI's pet and target past it, move the rows on their side out past them
    -- (Portrait.lua, GroupPets.lua). The private row starts past them or past the rows it follows (PlayerAuras.MemberPlan).
    local past = { left = 0, right = 0 }
    if ns.Portrait then
        local reach, side = ns.Portrait.Reach("party")
        if side then past[side] = reach end
    end
    u.portraitPast = { left = past.left, right = past.right }
    u.beside = Daylight.GroupPets.Rooms()
    for _, r in ipairs(u.beside) do
        if past[r.side] then past[r.side] = past[r.side] + (r.gap + r.w) * REF end
    end
    for _, kind in ipairs({ "buff", "debuff" }) do
        if u[kind .. ".anchor"] == "tile" then u[kind .. ".gap"] = u[kind .. ".gap"] + past[u[kind .. ".side"]] end
    end
    u.past = past
    -- The tab can expand to its widest box for a restricted name. Keep the
    -- regular right-side rows clear without ever measuring a live icon.
    u.rows = ns.PlayerAuras.MemberPlan(u)
    if u.rows.railRoom then
        u.railLayout.inset = math.max(rail.inset, u.rows.railRoom)
    end
    u.cue = ns.GroupHeader.CueLook(s)
    u.auraLook = ns.GroupHeader.MemberLook(s, u)
    return u
end

-- Body, bloom and rail can follow the class even on a custom health gradient.
local material = ns.GroupHeader.Material

-- Study 031 uses a second, parallel stroke around the health body alone.
local function aggro(f, st) ns.GroupHeader.Aggro(f, st) end

-- The target outline runs round the health body alone, which GroupHeader.Stroke takes when it is given no box.
local function memberBox() end

local function memberUnit(unit)
    if secret(unit) or type(unit) ~= "string" then return nil end
    if unit == "player" or unit:match("^party[1-4]$") then return unit end
end

-- Study 031, x=2 y=3 from the health body. A bottom lean moves the square down the square end.
local group
local cues = ns.GroupHeader.Auras({
    unit = memberUnit, cue = { x = PA.dispel.x, y = PA.dispel.y, follow = true },
    live = function() return group.running and ns.IsOn("enabled") and ns.IsOn("party.enabled") end,
    pending = function() return group.Pending() end,
})
Party.Dispel, Party.SyncPrivate = cues.Dispel, cues.SyncPrivate

local T = Player.TEXT_V2
Player.UNITS.party = Player.Describe({
    name = "party", key = "party", member = true, passes = true, player = false, mirror = true, ownAmount = true, range = true,
    piece = "party", enabled = "party.enabled", swap = "GROUP_ROSTER_UPDATE", material = material, aggro = aggro,
    auraRules = "party", markBox = memberBox,
    textV2 = { name = T.name, amount = T.amount, powerText = T.powerText, percent = { fraction = PA.percent.base, inset = 0 } },
    draws = { swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
        pvpTimer = false },
    events = { "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED",
        "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FLAGS", "UNIT_CONNECTION" },
})
Player.UNITS.party.groupAuras = cues

-- One column, top down. Let the secure driver do the entire party/raid transition
-- even if it occurs during a fight. Only self has a fixed unit, set out of combat.
local COMPANIONS, COUNT = 4, 5
local VISIBILITY = "[@raid1,exists] hide; [@party1,exists][group:party] show; hide"
local holder, header, ownButton, layout, room
local attribute = ns.GroupHeader.Attribute

local tiles, buttons, liveArt

function Party.Header() return header end
-- The factory instances keep their buttons. Report them in display order.
function Party.Tile(i)
    if layout and layout.n == COUNT and i >= 1 and i <= COUNT then i = i == 1 and COUNT or i - 1 end
    return tiles[i]
end
function Party.StoodIn() return group.StoodIn() end
function Party.Pending() return group.Pending() end
function Party.Why() return group.Why() end

local function build(i, b, art, unit)
    local tile = Player.New({ key = "party" .. i, description = Player.UNITS.party,
        unit = unit, button = b, store = unitStore, auras = true })
    tile.Build(art)
    cues.Watch(tile, b, function() return group.running and buttons[i] == b end)
    return tile
end

local function create()
    holder = CreateFrame("Frame", "PenUltimateUIPartyHolder", UIParent)
    local w = Geometry.SizePx(UIParent)
    local home = { x = w and -Geometry.Px(UIParent, w * 0.35) or -460, y = 80 }
    holder:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
    holder:SetSize(active.w, (PA.rail.h + PA.body.h + PA.strip.h + PA.strip.gap) * 4 / REF)
    Layout.Mover(holder, "party", "PenUltimate UI party", home)
    header = CreateFrame("Frame", "PenUltimateUIPartyHeader", holder, "SecureGroupHeaderTemplate")
    header:Hide()
    header:SetAttribute("template", "SecureUnitButtonTemplate, PingableUnitFrameTemplate")
    header:SetAttribute("showParty", true)
    header:SetAttribute("showPlayer", false)
    header:SetAttribute("showRaid", false)
    header:SetAttribute("showSolo", false)
    header:SetAttribute("maxColumns", 1)
    header:SetAttribute("unitsPerColumn", COMPANIONS)
    header:SetAttribute("point", "TOP")
    header:SetAttribute("columnAnchorPoint", "LEFT")
    header:SetAttribute("xOffset", 0)
    -- The header applies its sort to *every* included unit. Give self one
    -- fixed button outside the sorted slots, under the same visibility driver.
    ownButton = CreateFrame("Button", "PenUltimateUIPartySelf", header, attribute(header, "template"))
    ownButton:Hide()
    group.Adopt(header)
end

-- FrameXML can set a child attribute without firing OnAttributeChanged.
local function sameButtons()
    for i = 1, COMPANIONS do
        if buttons[i] ~= attribute(header, "child" .. i) then return false end
    end
    return true
end

local function prepare(s)
    active = appearance(s)
    if not header then create() end
    Layout.Active("party", true)
    local k = Layout.PxPerUnit() * Layout.Scale(holder)
    local g = Player.Geometry(active, k, true)
    local width = Geometry.Px(header, g.W)
    local rail = Player.TagRoom(Layout.Px(s.railHeight, k / REF))
    local height = Geometry.Px(header, g.bodyH + rail)
    -- The holder reserves the last member's cast strip before combat, never when a spell starts.
    local depth = g.frameH - g.bodyH
    -- The set spacing is the gap drawn. Cast strips and portraits overlap the next member.
    local gap = Geometry.Px(header, Layout.Px(s.spacing, k / REF))
    local foot = Geometry.Px(header, depth)
    local n = s.showPlayer and COUNT or COMPANIONS
    -- What the tile takes in and round its button, in px, for the pets and targets beside it (GroupPets.lua). A rail row
    -- taller than the rail overhangs it.
    local over = 0
    for _, kind in ipairs({ "buff", "debuff" }) do
        local r = active.rows[kind]
        if r.name and r.count > 0 then over = math.max(over, math.ceil((r.height * k - Layout.Px(s.railHeight, k / REF)) / 2)) end
    end
    room = { beside = active.beside, rail = rail, body = g.bodyH, cut = Layout.Px(active["health.cut"], k / REF), below = depth, above = over,
        left = Layout.Px(active.portraitPast.left, k / REF), right = Layout.Px(active.portraitPast.right, k / REF) }
    -- Repainting ink and materials must not hide the members or reset their
    -- secure anchors. Compare the snapped button dimensions at the live scale.
    if group.driving and layout.w == width and layout.h == height and layout.gap == gap
            and layout.foot == foot and layout.n == n and layout.sort == s.sortBy and sameButtons() then return true end
    group.Pause()
    layout = { w = width, h = height, gap = gap, foot = foot, n = n, sort = s.sortBy }
    holder:SetSize(width, n * height + (n - 1) * gap + foot)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, s.showPlayer and -(height + gap) or 0)
    header:SetAttribute("yOffset", -gap)
    header:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
    header:SetAttribute("groupBy", s.sortBy == "role" and "ASSIGNEDROLE" or nil)
    header:SetAttribute("sortMethod", s.sortBy == "name" and "NAME" or "INDEX")

    -- FrameXML may skip initial configuration for children created in combat.
    -- Request all slots once, even solo, and dress them here out of combat.
    group.Fill(header, COMPANIONS)
    for i = 1, COUNT do
        local b = i == COUNT and ownButton or attribute(header, "child" .. i)
        if not b then return false end
        b:ClearAllPoints()
        b:SetSize(width, height)
        if buttons[i] ~= b then group.Slot(i, b, build) end
    end
    ownButton:SetPoint("BOTTOMLEFT", header, "TOPLEFT", 0, gap)
    ownButton:SetAttribute("unit", s.showPlayer and "player" or nil)
    ownButton:SetShown(s.showPlayer)
    return true
end

-- Follow the two raid switches and just the native list selections we use.
-- The public holders already follow changes to the spells in those lists.
local function preference(scope, path)
    if scope ~= "UnitFrames" then return false end
    return path == "raid.enabled" or path == "raid.showInParty" or ns.GroupHeader.RowSetting("party", path)
        or ns.GroupPets.RowSetting(path)
end

-- Daylight UI's raid frames in a party take it from us while that raid is on.
-- A stand-in turns Daylight UI's raid off, so PenUltimate UI's running raid counts too.
local function visibility()
    local prefer = Daylight.Setting("UnitFrames", "raid.showInParty")
    local enabled = Daylight.Setting("UnitFrames", "raid.enabled")
    local ours = ns.Raid and ns.Raid.Running()
    local raid = not secret(prefer) and prefer == true and (ours or secret(enabled) or enabled ~= false)
    if raid then return "hide", "Daylight UI is using raid frames in a party." end
    return VISIBILITY, nil
end

-- /dui test. Only the four fictional companions participate in a Lua sort.
local function specimen(index, role, name, class, level, health, power, kind, token, state)
    return {
        index = index, role = role, unit = index == 0 and "player" or "party" .. index,
        UnitIsPlayer = true, UnitName = name, UnitLevel = level,
        UnitClass = type(class) == "function" and class or function() return class, class end,
        UnitHealth = health, UnitHealthMax = 100, UnitHealthPercent = health,
        UnitPower = power, UnitPowerMax = 100, UnitPowerType = function() return kind, token end,
        UnitIsConnected = state ~= "offline", UnitIsDead = state == "dead",
        UnitThreatSituation = state == "aggro" and 3 or 0, inRange = state ~= "far",
        -- The portrait's class is the fixture's own: self is the study's player, a Shaman
        -- (058-C-R2 pPlayer), never the live class.
        portraitClass = type(class) == "string" and class or "SHAMAN",
    }
end

local specimens = {
    specimen(1, "DAMAGER", "Briscol", "SHAMAN", 60, 86, 68, 0, "MANA", "offline"),
    specimen(2, "HEALER", "Dawnguard", "PALADIN", 60, 53, 42, 0, "MANA", "dead"),
    specimen(3, "TANK", "Ironfell", "WARRIOR", 59, 31, 72, 1, "RAGE", "aggro"),
    specimen(4, "DAMAGER", "Quickblade", "ROGUE", 60, 96, 83, 3, "ENERGY", "far"),
    -- Use the factory's normal name, level and class safeguards for self.
    specimen(0, nil, function() return Daylight.UnitName("player", "party") end, UnitClass, UnitLevel, 67, 48, 0, "MANA"),
}
for i, last in ipairs({ "Ashford", "Hale", "Stonehand", "Vane" }) do specimens[i].UnitLastName = last end
specimens[5].UnitGetIncomingHeals, specimens[5].UnitGetTotalAbsorbs = 12, 8
-- Plain fixtures only. The square belongs to Dawnguard regardless of sort
-- order, even while the same specimen demonstrates the state word.
local fortitude = { icon = "fortitude", time = "9m", long = true }
local renew = { icon = "renew", time = "8s" }
local shield = { icon = "shield", time = "12s" }
specimens[1].icons, specimens[3].icons = { marker = 3 }, { marker = 8, leader = true }
specimens[2].buff = { shield, fortitude }
specimens[2].debuff = { { icon = "frost", time = "6s", dispel = "Magic" } }
specimens[3].buff = { renew, shield, fortitude }
specimens[3].debuff = { { icon = "sunder", time = "14s", count = "2" } }
specimens[3].private = "shadowBolt"
specimens[4].cc = { { icon = "polymorph", time = "4s" } }
specimens[1].targeted = true
specimens[3].cast = "Slam"
specimens[4].buff = { renew }
specimens[5].buff = { shield, renew }
local roleOrder = { TANK = 1, HEALER = 2, DAMAGER = 3 }

-- Sorts a list of fixtures by the page's sort.
function Party.Order(list, sort)
    table.sort(list, function(a, b)
        if sort == "name" then return a.UnitName < b.UnitName end
        if sort == "role" and a.role ~= b.role then return roleOrder[a.role] < roleOrder[b.role] end
        return a.index < b.index
    end)
    return list
end

-- Copies of the test fixtures, the four companions and then self, for the Settings Preview.
function Party.Specimens()
    local out = {}
    for i, fx in ipairs(specimens) do
        out[i] = {}
        for k, v in pairs(fx) do
            if k ~= "tile" then out[i][k] = v end
        end
    end
    return out
end

-- Settings s as the snapshot a tile draws from (unitStore).
Party.Look = appearance

local sampleHost, samples
function Party.Sample(i) return samples and samples[i] end

local function hideSamples()
    if not samples then return end
    sampleHost:Hide()
    for _, art in ipairs(liveArt) do art:Show() end
    samples = nil
    for _, fx in ipairs(specimens) do
        if fx.tile then fx.tile.SetUnit(nil) end
    end
end

local function showSamples()
    if not sampleHost then
        sampleHost = CreateFrame("Frame", nil, holder)
        sampleHost:Hide()
        sampleHost:SetAllPoints(holder)
        -- A button with hidden art still accepts clicks. Cover the full
        -- column, including the tabs and gaps, without touching any bindings.
        sampleHost:EnableMouse(true)
    end
    local level = header:GetFrameLevel()
    for _, b in ipairs(buttons) do level = math.max(level, b:GetFrameLevel()) end
    sampleHost:SetFrameLevel(level + 1)
    local order = {}
    samples = {}
    for i = 1, COMPANIONS do order[i] = specimens[i] end
    Party.Order(order, layout.sort)
    local own = specimens[COUNT]
    if layout.n == COUNT then table.insert(order, 1, own) elseif own.tile then own.tile.SetUnit(nil) end
    for i, fx in ipairs(order) do
        local tile = fx.tile
        if not tile then
            tile = Player.New({ key = "party.sample" .. fx.index, description = Player.UNITS.party,
                fixture = fx, store = unitStore, events = false, auras = true, sample = fx.cast ~= nil })
            tile.Build(sampleHost)
            fx.tile = tile
        end
        samples[i] = tile
        local frame = tile.Frame().frame
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", sampleHost, "TOPLEFT", 0, -(i - 1) * (layout.h + layout.gap) - Geometry.Px(sampleHost, room.rail))
        tile.SetUnit(fx.unit, true)
    end
    for _, art in ipairs(liveArt) do art:Hide() end
    sampleHost:Show()
end

-- Every slot's portrait button, a slot with no member included, so one who joins in a fight has it.
local function placePortraits()
    if not group.running then return end
    local g = Player.Geometry(active, Layout.PxPerUnit() * Layout.Scale(holder), true)
    for i, tile in ipairs(tiles) do
        for _, part in ipairs(tile.Parts()) do
            local b = part.Clicks and part.Clicks(buttons[i], g, room.rail)
            if b then group.Bind(b) end
        end
    end
end

group = ns.GroupHeader.New({
    key = "party", piece = "party", switch = "party.enabled", label = "PenUltimate UI party", portraits = true,
    reasons = {
        master = "PenUltimate UI is turned off (Enabled, on PenUltimate UI's page in Daylight UI's options).",
        off = "The party is off.",
        refused = "Daylight UI's party is off or another owner controls it.",
        slots = "The party header could not prepare all five buttons.",
        cast = "Click-casting is unavailable.",
        preferences = "Daylight UI's party preferences are unavailable.",
        start = "The party could not start.",
    },
    unit = memberUnit, settings = Party.Settings, prepare = prepare, visibility = visibility,
    preference = preference, holder = function() return holder end,
    changed = function()
        ns.GroupPets.Party(group, layout and layout.n, room)
        placePortraits()
    end,
    release = function(tile) cues.SyncPrivate(cues.Set(tile)) end,
    sample = { show = showSamples, hide = hideSamples, shown = function() return samples ~= nil end },
})
tiles, buttons, liveArt = group.tiles, group.buttons, group.art
Party.Apply = group.Apply
