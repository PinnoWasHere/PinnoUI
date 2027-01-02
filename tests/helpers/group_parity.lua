local H = require("pu_harness")
local stub = require("stub")
local P = require("parity")
local Client = require("aura_client")
local U = require("unit_parity")
local Effects = require("effects")

-- The Party, Raid and Portraits pages under the parity comparer (parity.lua, D17). The live party and
-- raid run in the fake game on the previews' own fixtures, read from the fixture tables, and every
-- member's tile is compared with its preview, at its place in the group.
--
-- The clock stands still, and a cast that ended holds its look, so each cast stays where the
-- fixture has it. The sweep, the report and the clock are unit_parity's.

local G = {}
local T = rawget(_G, "T")

-- == The secure header ==
--
-- Blizzard_RestrictedAddOnEnvironment/SecureGroupHeaders.lua (build 71542): the roster it lists (GetGroupHeaderType 261,
-- GetGroupRosterInfo 289), its sorts (342-388, 394) and configureChildren (133), one column.

local REL = { TOP = { "BOTTOM", 0, -1 }, BOTTOM = { "TOP", 0, 1 }, LEFT = { "RIGHT", 1, 0 }, RIGHT = { "LEFT", -1, 0 } }

local function listed(h)
    local out = {}
    if IsInRaid() and h:GetAttribute("showRaid") then
        for i = 1, 40 do
            local u = stub.units["raid" .. i]
            if u and tostring(u.subgroup) == h:GetAttribute("groupFilter") then out[#out + 1] = "raid" .. i end
        end
    elseif IsInGroup() and h:GetAttribute("showParty") then
        for i = h:GetAttribute("showPlayer") and 0 or 1, 4 do
            local token = i == 0 and "player" or "party" .. i
            if stub.units[token] then out[#out + 1] = token end
        end
    end
    local place = {}
    for i, u in ipairs(out) do place[u] = i end
    local rank = {}
    for role in (h:GetAttribute("groupingOrder") or ""):gmatch("[^,]+") do
        rank[role], rank[#rank + 1] = #rank + 1, role
    end
    local by, method = h:GetAttribute("groupBy"), h:GetAttribute("sortMethod")
    table.sort(out, function(a, b)
        local x, y = stub.units[a], stub.units[b]
        if by == "ASSIGNEDROLE" and x.role ~= y.role then return rank[x.role] < rank[y.role] end
        if method == "NAME" then return x.name < y.name end
        return place[a] < place[b]
    end)
    return out
end

-- Gives button b its unit: the write is the game's, what an addon hooked on it is not.
local function assign(b, unit, depth)
    b:SetAttributeNoHandler("unit", unit)
    stub.inSecure = depth
    local changed = b:GetScript("OnAttributeChanged")
    if changed then changed(b, "unit", unit) end
    stub.inSecure = 1
end

local function update(h)
    if not h:IsVisible() then return end
    local units = listed(h)
    local point = h:GetAttribute("point") or "TOP"
    local to, mx, my = unpack(REL[point])
    local first = h:GetAttribute("startingIndex") or 1
    local most = h:GetAttribute("unitsPerColumn")
    local shown = math.min(#units - (first - 1), most or math.huge)
    local depth = stub.inSecure
    stub.inSecure = 1
    for i = 1, math.max(1, shown) do
        if not h:GetAttribute("child" .. i) then
            local b = CreateFrame("Button", h:GetName() .. "UnitButton" .. i, h, h:GetAttribute("template"))
            h:SetAttributeNoHandler("child" .. i, b)
        end
    end
    local anchor = h
    local n = 0
    for i = first, first + shown - 1 do
        n = n + 1
        local b = h:GetAttribute("child" .. n)
        if n == 1 then
            b:SetPoint(point, h, point, 0, 0)
        else
            b:SetPoint(point, anchor, to, math.abs(mx) * (h:GetAttribute("xOffset") or 0), math.abs(my) * (h:GetAttribute("yOffset") or 0))
        end
        assign(b, units[i], depth)
        b:Show()
        anchor = b
    end
    while true do
        n = n + 1
        local b = h:GetAttribute("child" .. n)
        if not b then break end
        b:Hide()
        b:ClearAllPoints()
        assign(b, nil, depth)
    end
    local b = h:GetAttribute("child1")
    local w, tall = b:GetWidth(), b:GetHeight()
    if shown > 0 then
        h:SetWidth(math.abs(mx) * (shown - 1) * w + (shown - 1) * (h:GetAttribute("xOffset") or 0) * mx + w)
        h:SetHeight(math.abs(my) * (shown - 1) * tall + (shown - 1) * (h:GetAttribute("yOffset") or 0) * my + tall)
    end
    stub.inSecure = depth
end

local function header(h)
    if not h:GetName():find("^PenUltimateUI") then return end
    h:Hide()
    h:SetScript("OnShow", update)
    h:SetScript("OnAttributeChanged", function(_, name)
        if name ~= "_ignore" and not h:GetAttribute("_ignore") then update(h) end
    end)
    h:RegisterEvent("GROUP_ROSTER_UPDATE")
    h:SetScript("OnEvent", function() update(h) end)
end
G.Header = header

-- == The members ==
--
-- What each member is comes from the fixture tables once, as the page is first made (members). Every
-- change after that is the test's own: W.now holds the page's lineup, the picked class, the health
-- and the colors last edited, and the live group gets its data from there, never from the preview.

local function value(v, unit)
    if type(v) == "function" then return v(unit) end
    return v
end

local function copy(t)
    local c = {}
    for k, v in next, t do c[k] = v end
    return c
end

local FIELDS = { "UnitName", "UnitLastName", "UnitLevel", "UnitHealth", "UnitPower", "UnitPowerMax", "UnitIsDead", "UnitIsGhost", "UnitIsConnected",
    "UnitThreatSituation", "cast", "castState", "private", "icons" }

local function members(g)
    local out = {}
    for i, fx in ipairs(g.fixtures) do
        local m = { fx = fx, index = fx.index, role = fx.role, unit = fx.unit, heals = fx.heals or {}, yours = fx.yours, takes = fx.takes,
            lineups = fx.lineups, buffs = copy(fx.Auras(false)), debuffs = copy(fx.Auras(true)) }
        for _, k in ipairs(FIELDS) do m[k] = fx.data[k] end
        if not fx.yours then m.class = select(2, fx.data.UnitClass()) end
        m.power = { value(fx.data.UnitPowerType) }
        out[i] = m
    end
    return out
end

-- The power a class has while it is picked or the player's own; every other has mana.
local POWER = { ROGUE = { 3, "ENERGY", 60 }, WARRIOR = { 1, "RAGE", 60 } }

-- == The world ==

local W = setmetatable({}, { __index = U.World })
W.__index = W

-- o.raid: the raid runs, else the party. o.class: the player's class.
function G.load(o)
    o = o or {}
    local class = o.class or "MAGE"
    local w = U.load({ class = class, alone = true, game = function()
        stub.secure = true
        stub.TEMPLATES.SecureGroupHeaderTemplate = header
        -- A value set on a bar ends its timer.

        local set = stub.Widget.SetValue
        stub.Widget.SetValue = function(self, ...)
            rawset(self, "__timer", nil)
            return set(self, ...)
        end
        table.insert(stub.onReset, function() stub.Widget.SetValue = set end)
        stub.inGroup, stub.inRaid, stub.groupSize = true, o.raid == true, o.raid and 10 or 5
        table.insert(stub.onReset, function() stub.inGroup, stub.inRaid, stub.groupSize = nil, nil, nil end)
    end })
    setmetatable(w, W)
    w.raid, w.casts, w.class, w.ends = o.raid, {}, class, {}
    w.now = { hp = 74, lineup = "all" }
    local after = C_Timer.After
    C_Timer.After = function(delay, fn)
        if delay <= 0.05 then return after(delay, fn) end
        if w.casting then w.ends[w.casting] = fn end
    end

    -- The page's tiles are the fixtures, made with the page; the live group joins with their data.

    local ns = w.ns
    w.DUI:GetModule("UnitFrames").ns.HealSpells.Ids = function() return { [G.HEAL] = true } end
    w.id = o.page or (o.raid and "raid" or "party")
    if o.before then o.before(w) end
    if w.id == "portraits" then ns.Daylight.SetOwn("portraits.enabled", true) end
    ns.Workspace.Open(w.id)
    if w.id == "portraits" then w:open("portraits", "Party") end
    w.members = members(w:group())
    w:edited()
    w:sync(true)
    ns.Daylight.SetOwn(o.raid and "raid.enabled" or "party.enabled", true)
    stub.RunDrivers()
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    w:icons()
    return w
end

function W:group() return self.ns.Workspace.PreviewOf().group end

-- Opens module id's page at tab.
local LINEUP = { States = "states", Cast = "cast", Icons = "icons" }
function W:open(id, tab)
    local WS = self.ns.Workspace
    WS.Open(id)
    if tab then
        for _, b in ipairs(T.sections(WS.Window())) do
            if b.text:GetText() == tab then b:GetScript("OnClick")(b) end
        end
    end
    stub.RunTimers()
    self.page = { id = id, tab = tab }
    self.now.lineup = id == self.id and LINEUP[tab] or "all"
    if self.raid and self.now.lineup == "cast" then self.now.lineup = "all" end
end

function W:tokenOf(m) return self.raid and "raid" .. m.index or m.unit end

function W:settings()
    local ns = self.ns
    if self.raid then return ns.Raid.Settings(ns.Raid.Editing()) end
    return ns.Party.Settings()
end

-- The members in the group now, and the one the page's inputs drive.
function W:present()
    local s, out = self:settings(), {}
    for i, m in ipairs(self.members) do
        if self.raid and m.index <= s.groups * 5 or not self.raid and (not m.yours or s.showPlayer) then out[#out + 1] = m end
    end
    return out, self.raid and self.members[1] or s.showPlayer and self.members[5] or self.members[3]
end

-- Member m's value of field k, its lineup's when the page's section gives it one.
function W:of(m, k)
    local l = m.lineups[self.now.lineup]
    if l and l[k] ~= nil then return l[k] end
    return m[k]
end

-- What a color edited last says the taking member shows: a color back at its default says it only
-- when no other changed with it.
function W:edited()
    local s, now, was = self:settings(), {}, self.colors
    local PT = self.ns.PlayerTiming
    for _, t in ipairs(self.ns.Style.PARTY.dispel.types) do now["dispel." .. t] = { "dispel", t } end
    if not self.raid then
        for _, state in ipairs(PT.STATES) do
            for i = 1, 3 do now[PT.STATE_GROUP[state] .. ".color" .. i] = { "castState", state } end
        end
    end
    self.colors, self.first = {}, self.first or {}
    local last = {}
    for k, on in pairs(now) do
        local v = table.concat(s[k], " ")
        self.colors[k], self.first[k] = v, self.first[k] or v
        if was and was[k] ~= v and (not last[on[1]] or v ~= self.first[k]) then last[on[1]] = on[2] end
    end
    for field, v in pairs(last) do self.now[field] = v end
end

-- The state of field the taking member m shows, unless another one in the group has it already.
function W:taken(m, field)
    local v = self.now[field]
    for _, other in ipairs((self:present())) do
        if other ~= m then
            local has
            if field == "dispel" then
                has = other.debuffs[1] and other.debuffs[1].cure and other.debuffs[1].dispel
            else
                has = other.lineups.cast and other.lineups.cast.castState
            end
            if has == v then v = nil end
        end
    end
    return v or m.takes[field]
end

-- What the game says of a member showing icons t.
local SUMMON = { "Pending", "Accepted", "Declined" }
local ICONS = { "raidTarget", "leader", "pvp", "faction", "ready", "summon" }
local function said(u, t)
    t = t or {}
    u.raidTarget, u.leader, u.pvp, u.faction = t.marker, t.leader == true, t.pvp == true, t.faction
    u.ready, u.summon, u.rez = t.ready, SUMMON[t.summon], t.rez == "cast"
    u.offered = t.rez == "offer"
    return u
end

function W:unit(m, subject, group)
    local class, power, amount, health = m.class or self.class, m.power, m.UnitPower, self:of(m, "UnitHealth")
    if m == subject then
        health = self:of(m, "UnitHealth") == m.UnitHealth and self.now.hp or health
        class = self.now.class or class
        local p = (self.now.class or m.yours) and (POWER[class] or { 0, "MANA", amount })
        if p then power, amount = p, p[3] end
    end
    return said({ name = m.UnitName, lastName = m.UnitLastName, className = class, class = class, isPlayer = true, party = true, raid = group ~= nil or nil,
        subgroup = group, guid = m.yours and "Player-1-0000TEST" or "Player-1-" .. m.UnitName, level = m.UnitLevel, role = m.role or "NONE",
        health = health, maxHealth = 100, pct = health, power = amount, maxPower = 100, mana = amount, maxMana = 100,
        powerType = power[1], powerToken = power[2], incoming = (m.heals.mine or 0) + (m.heals.others or 0), incomingMine = m.heals.mine or 0,
        absorbs = m.heals.shield or 0, healAbsorbs = m.heals.absorb or 0, dead = self:of(m, "UnitIsDead") == true,
        ghost = self:of(m, "UnitIsGhost") == true, offline = self:of(m, "UnitIsConnected") == false, threat = m.UnitThreatSituation,
        inRange = true, visible = true, friend = true }, self:of(m, "icons"))
end

-- Tells the live tiles what icons the members show. An offered rez follows its cast.
function W:icons()
    local offered = {}
    for _, u in pairs(stub.units) do
        if u.offered then
            u.rez = true
            offered[#offered + 1] = u
        end
    end
    for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "READY_CHECK", "INCOMING_SUMMON_CHANGED", "INCOMING_RESURRECT_CHANGED" }) do
        stub.FireEvent(e)
    end
    stub.RunTimers()
    for _, u in ipairs(offered) do u.rez = false end
    stub.FireEvent("INCOMING_RESURRECT_CHANGED")
    stub.RunTimers()
end

-- The members in the game, told to the live tiles when any of them changed.
function W:sync(quiet)
    local changed = false
    if self.raid and stub.groupSize ~= self.ns.Raid.Editing() then stub.groupSize, changed = self.ns.Raid.Editing(), true end
    local _, subject = self:present()
    local target
    for _, m in ipairs(self.members) do
        local token = self:tokenOf(m)
        local u, was = self:unit(m, subject, self.raid and math.floor((m.index - 1) / 5) + 1 or nil), stub.units[token] or {}
        for k, v in pairs(u) do changed = changed or was[k] ~= v end
        for _, k in ipairs(ICONS) do changed = changed or was[k] ~= u[k] end
        u.cast, u.channel = was.cast, was.channel
        stub.units[token] = u
        if m.yours then stub.units.player = u end
        if self:of(m, "targeted") then target = u end
    end
    changed = changed or stub.units.target ~= target
    stub.units.target = target
    if quiet or not changed then return end
    for _, m in ipairs(self.members) do
        local token = self:tokenOf(m)
        for _, e in ipairs({ "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_MAXHEALTH", "UNIT_HEALTH", "UNIT_DISPLAYPOWER", "UNIT_MAXPOWER",
            "UNIT_POWER_FREQUENT", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_HEAL_PREDICTION" }) do
            stub.FireEvent(e, token, stub.units[token].powerToken)
        end
    end
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.RunTimers()
    self:icons()
end

-- A heal of the player's class, which has one here whatever class it is.
G.HEAL = 139

-- The aura container's unit from member m.
function W:auras(m)
    local out, ns = {}, self.ns
    for _, list in ipairs({ m.buffs, m.debuffs }) do
        local harmful = list == m.debuffs
        for i, a in ipairs(list) do
            if i == 1 and harmful and m.takes then
                local kind = self:taken(m, "dispel")
                a = { icon = "frost", left = a.left, dur = a.dur, dispel = kind, cure = kind ~= nil }
            end
            out[#out + 1] = { id = (harmful and 10000 or 0) + i, icon = ns.Media.AURA_SAMPLE[a.icon], left = a.left, dur = a.dur,
                spellId = a.heal and G.HEAL or 900000 + i, control = a.control == true, count = a.count, harmful = harmful, dispel = a.dispel, mine = a.mine == true, heal = a.heal == true, boss = a.boss == true,
                iCanDispel = harmful and a.cure == true, purge = false, neverSecret = self.neverSecret }
        end
    end
    return { auras = out, canAssist = true }
end

-- Every member's live tile and its preview tile, in the group's order: { live, preview, m }.
function W:pairs_()
    local ns, g = self.ns, self:group()
    local out = {}
    for i = 1, self.raid and 40 or 5 do
        local tile = self.raid and ns.Raid.Tile(i) or not self.raid and ns.Party.Tile(i)
        if tile and tile.unit and tile.opts.button:IsVisible() then
            for _, m in ipairs(self.members) do
                if self:tokenOf(m) == tile.unit then out[#out + 1] = { live = tile, preview = g.tiles[m.fx], m = m } end
            end
        end
    end
    return out
end

-- Casts member m's cast on live tile, in the state it has, where the tile does not show it.
local CHANNEL, CAST = 10211, 116
function W:cast(tile, m)
    if not tile.cast then return end
    local unit, token = tile.unit, self.ns.PlayerTiming.SAMPLE_CAST
    local name = self:of(m, "cast")
    local on = self:settings()["cast.on"] and name
    local state = self:of(m, "castState")
    if self.now.lineup == "cast" and m.takes then state = self:taken(m, "castState") end
    state = state or "normal"
    local want = on and table.concat({ name, state, state == "completed" and self:settings()["castCompleted.hold"] or nil }, " ") or nil
    local st = tile.cast.state
    local gone = want == nil or state == "completed" and self:settings()["castCompleted.hold"] == 0
    if self.casts[unit] == want and (st.active or st.holding or false) == not gone then return end
    self.casts[unit] = want

    -- A hold of the old cast ends as its timer runs out.

    local done = self.ends[unit]
    self.ends[unit], self.casting = nil, unit
    if done then done() end
    local u = stub.units[unit]
    u.cast, u.channel = nil, nil
    self.guids = self.guids or {}
    stub.FireEvent(st.channel and "UNIT_SPELLCAST_CHANNEL_STOP" or "UNIT_SPELLCAST_STOP", unit, self.guids[unit])
    if not on then return end
    local d = C_DurationUtil.CreateDuration()
    d:SetTimeFromStart(GetTime() - (token.total - token.left), token.total)

    -- The game's duration tells its shares, which the stub leaves out.

    local passed = 1 - token.left / token.total
    d.GetElapsedPercent = function() return passed end
    d.GetRemainingPercent = function() return 1 - passed end
    local info = { name = name, texture = 1, spellID = state == "channel" and CHANNEL or CAST, duration = d,
        notInterruptible = state == "protected" }
    self.stamp = (self.stamp or 0) + 1
    local guid = "Cast-" .. self.stamp
    self.guids[unit] = guid
    if state == "channel" then
        u.channel = info
        return stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", unit, guid, info.spellID)
    end
    u.cast = info
    stub.FireEvent("UNIT_SPELLCAST_START", unit, guid, info.spellID)

    -- The bar is seen before its cast ends: a cast over in its first frame has no hold.

    local revealer = tile.cast.revealer
    if revealer:GetScript("OnUpdate") then stub.RunOnUpdate(revealer, 5) end
    if state == "interrupted" then
        u.cast = nil

        -- By the preview's sample interrupter, a unit the game can name.

        local by = self.ns.PlayerTiming.SAMPLE_KICKER
        stub.units.kicker = { name = by.name, class = by.token, isPlayer = true, guid = "Player-1-0000KICK" }
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, guid, info.spellID, stub.units.kicker.guid)
    elseif state == "completed" then
        u.cast = nil
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", unit, guid, info.spellID)
        stub.FireEvent("UNIT_SPELLCAST_STOP", unit, guid, info.spellID)
    end
end

-- The game's private auras: it paints the fixture's icon in each frame handed to it.
local painted = setmetatable({}, { __mode = "k" })
local function private(ns, units)
    for slot, t in pairs(painted) do t:Hide() end
    for _, a in pairs(stub.privateAnchors) do
        local m = units[a.unitToken]
        local icon = m and type(m.private) == "table" and m.private[a.auraIndex]
        if icon and a.parent and not a.isContainer then
            local t = painted[a.parent]
            if not t then
                t = a.parent:CreateTexture(nil, "ARTWORK")
                painted[a.parent] = t
                rawset(a.parent, "sample", t)
            end
            t:SetTexture(ns.Media.AURA_SAMPLE[icon])
            t:SetTexCoord(0, 1, 0, 1)
            t:ClearAllPoints()
            t:SetPoint("CENTER", a.parent, "CENTER", 0, 0)
            t:SetSize(a.iconInfo.iconWidth, a.iconInfo.iconHeight)
            t:Show()
        end
    end
end

-- == Sides ==

-- The parts of aura container c's buttons in the order it placed them. extra[btn]: what PenUltimate UI
-- added to one.
local function buttons(c, extra)
    if not c then return nil end
    local out = {}
    for i, btn in ipairs(c.placed or Client.Placed(c)) do
        local own = c.placed and { icon = btn.icon, time = btn.time, count = btn.count, cd = btn.cd }
            or { icon = btn.__icon, time = btn.__time, count = btn.__count, cd = btn.__cooldown }
        own.ours, own.kids = extra and extra[btn], { btn:GetRegions() }
        out[i] = own
    end
    return out
end

local function side(ns, list, which)
    local out = { frames = {}, names = {}, unit = P.Screen(which == "preview" and ns.Workspace.Window().specimen or nil) }
    for i, e in ipairs(list) do
        local tile = e[which]
        local f = tile.Frame()
        out.frames[i] = f.frame
        out.names["m" .. i] = f
        local S = ns.PlayerAuras.For(tile.key).Set()
        for _, kind in ipairs(ns.PlayerAuras.KINDS) do
            out.names[("m%d.%ss"):format(i, kind)] = S[kind] and buttons(S[kind].container, ns.GroupHeader.AuraIcons.Made(S[kind].container))
        end
        out.names[("m%d.private"):format(i)] = S.private and S.private.slots
        out.names[("m%d.cue"):format(i)] = S.dispel and buttons(S.dispel.container, S.dispel.buttons)
        out.names[("m%d.mark"):format(i)] = tile.mark.View()
        out.names[("m%d.cast"):format(i)] = tile.cast and tile.cast.bar
        for _, p in ipairs(tile.Parts() or {}) do
            if p.Box then out.names[("m%d.portrait"):format(i)] = p.Box() end
        end
    end
    return out
end

-- The live group's side.
function W:side(which) return side(self.ns, self:pairs_(), which) end

-- The preview's own side: every member's tile, or the subject's alone.
function W:drawn(alone)
    local list, _, subject = self:pairs_(), self:present()
    if alone then
        for _, e in ipairs(list) do
            if e.m == subject then return side(self.ns, { e }, "preview") end
        end
    end
    return side(self.ns, list, "preview")
end

-- Lets frames pass until no member waits for its turn (newTurns).
function W:frames()
    for _ = 1, 40 do
        local g = self:group()
        local step = g.host:GetScript("OnUpdate")
        if not step then break end
        step(g.host, 1 / 60)
    end
    stub.RunTimers()
end

-- == What a preview cannot draw ==

-- As U.KNOWN: excuse names the properties of one piece that may differ.
G.DEBUFFS = "Debuffs"
G.KNOWN = {
    { name = "a private aura's icon", said = "Private icons stand in",
        why = "the game draws it, with a border and a time of its own; the page's tint is the sample's alone",
        excuse = function(_, _, d)
            local a, b = d.a and d.a.color, d.b and d.b.color
            local white = a and a[1] == 1 and a[2] == 1 and a[3] == 1
            if d.name:find("^m%d+%.private%[%d+%]%.sample$") and white and b and math.abs(a[4] - b[4]) < 0.002 then return { color = true } end
        end },
    { name = "Daylight UI's border under a Paper tag", said = "out of combat",
        why = "the tag's ink covers it, so the live one is not drawn again for a new color (GroupHeader.lua, follow)",
        excuse = function(w, _, d)
            local x = d.a and d.a.region
            local paper = (w.raid and w.ns.Raid or w.ns.Party).Settings()["auraLook.style"] == "paper"
            if paper and x and d.name:find("%.debuffs%[%d+%]%.kids%[%d+%]$") and x:GetDrawLayer() == "BACKGROUND" then return { color = true } end
        end },
    { name = "a cast in a fight", said = "out of combat",
        why = "the client keeps a member's spell from addons in a fight, so the live channel has no ticks then" },
    { name = "a member out of range", said = "in range", why = "it is the same tile, dimmed; both sides are in range" },
    { name = "spell lists", said = "spell lists", why = "the fixture's auras are no real spells" },
}

function W:diff()
    local ns = self.ns
    self:edited()
    self:sync()
    self:tick(1)
    if self.DUI.Motion.Driver() then stub.RunOnUpdate(self.DUI.Motion.Driver(), 5) end     -- each icon's fade to its end
    local list = self:pairs_()
    local units, private_ = {}, {}
    for _, e in ipairs(list) do
        self:cast(e.live, e.m)
        self.casting = nil

        -- The live bar comes and goes over its reveal and plays an interrupt's shatter; a preview plays the shatter as one of
        -- its settings changes. Both are compared at rest.

        for _, tile in ipairs({ e.live, e.preview }) do
            local c = tile.cast
            local mat = c and c.bar and c.bar.mat
            for _, f in pairs({ c and c.revealer, mat and mat.print and mat.print.shatter }) do
                if f:GetScript("OnUpdate") then stub.RunOnUpdate(f, 5) end
            end
        end
        units[e.live.unit], private_[e.live.unit] = self:auras(e.m), e.m
    end
    self:tick(2)
    Client.Update(units)
    private(ns, private_)
    local out = {}
    self.sides = { live = {}, preview = {} }

    -- With raid frames used in a party the live party is not drawn (Party.Why), so there is nothing to compare.
    if not self.raid and #list == 0 and self.DUI:Get("UnitFrames", "raid.showInParty") == true then return out end
    local order, shown = {}, {}
    for i, e in ipairs(list) do order[i] = e.m.index end
    for _, fx in ipairs(self:group().order) do shown[#shown + 1] = fx.index end
    if table.concat(order, " ") ~= table.concat(shown, " ") then
        out[1] = { name = "the group", what = "order", words = { "order" }, live = table.concat(order, " "), preview = table.concat(shown, " ") }
        return out
    end

    -- The members seen in the preview, whatever the page planned: each stands for one the live group shows.

    local known = {}
    for _, e in ipairs(list) do known[e.preview] = true end
    for fx, tile in pairs(self:group().tiles) do
        local seen = tile.Frame().frame:IsVisible()
        if seen ~= (known[tile] == true) then
            out[#out + 1] = { name = "the group", what = seen and "extra" or "missing", words = { "extra" }, live = seen and "nothing" or fx.UnitName,
                preview = seen and fx.UnitName or "nothing" }
        end
    end
    local live = P.Pieces(side(ns, list, "live"))
    self.live = live
    local preview = P.Pieces(side(ns, list, "preview"))
    self.sides = { live = live, preview = preview }
    for _, d in ipairs(P.Match(live, preview)) do
        out[#out + 1] = U.excused(self, self.id, d, G.KNOWN)
    end
    return out
end

-- The open page's differences between live, P.Pieces of the group's live side taken before, and the preview now.
function W:since(live)
    local out = {}
    for _, d in ipairs(P.Match(live, P.Pieces(self:drawn()))) do out[#out + 1] = U.excused(self, self.id, d, G.KNOWN) end
    return out
end

-- == The sweeps ==
--
-- Every control of every tab, in parts, a test file each. setup and rested are unit_parity's.

-- Stores k of the group before its page opens.
function W:key(k, v)
    local ns = self.ns
    if self.raid then
        assert(ns.Raid.Set(k, v, ns.Raid.Editing()) ~= false, "parity: the raid refused " .. k)
    else
        assert(ns.Party.Set(k, v) ~= false, "parity: the party refused " .. k)
    end
end

-- Every color source on its custom color, so each custom color draws.
local function custom(w)
    for k, spec in pairs(w.raid and w.ns.Raid.SETTINGS or w.ns.Party.SETTINGS) do
        if k:find("%.source$") and type(spec) == "table" then
            for _, v in ipairs(spec) do
                if v == "custom" then w:key(k, v) end
            end
        end
    end
end

-- Daylight UI's rows that let your own heals and heal absorbs draw.
local function healRows(w)
    w.DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    w.DUI:Set("UnitFrames", "colors.healAbsorbs", true)
end

-- Yourself in the party, every custom color drawn, and your own heals.
local function own(w)
    w:key("showPlayer", true)
    custom(w)
    healRows(w)
end
local function all(w) custom(w); healRows(w) end

-- Both aura rows full of icons, for the looks their settings give them.
local function icons(w)
    w:key("buff.count", 3)
    w:key("debuff.count", 2)
end

-- Text in the class's color, darkened.
local function dark(w)
    for _, k in ipairs({ "percent.source", "name.source" }) do
        if (w.raid and w.ns.Raid.SETTINGS or w.ns.Party.SETTINGS)[k] then w:key(k, "classdark") end
    end
end

-- What a raid as it ships shows none of, with no buffs: swept with both rows shown.
local WITH_BUFFS = {}
for _, l in ipairs({ "Buff outline color", "Buff outline opacity (%)", "Buff outline size", "Time and stack text color", "Time and stack text opacity (%)",
    "Buff time size", "Aura font", "Aura font outline", "Stack size", "Tag color", "Tag opacity (%)", "Tag height (%)", "Tag text color", "Stack plate color",
    "Stack plate (%)" }) do
    WITH_BUFFS[l] = true
end

-- The sections of a raid's Auras page with a file of their own.
-- The cast bar's states, which take the longest.
local CASTS = { ["Cast bar"] = true, Cast = true, Channel = true, ["Non-interruptible"] = true, Interrupted = true, Completed = true }
local ONE_ICON = { ["Crowd control"] = true, ["Private auras"] = true }
local ICON_OR_ROWS = { ["Crowd control"] = true, ["Private auras"] = true, Buffs = true, Debuffs = true }

G.SWEEPS = {
    { part = "party1", tabs = { "General", "Health", "Edges" } },
    { part = "party8", tabs = { "States", "Rail", "Power" } },
    { part = "party2", tabs = { "Cast" } },
    { part = "party12", tabs = { "Prediction", "Dispel" }, setup = healRows, as = "your heals" },
    { part = "party3", tabs = { "Auras" }, without = ONE_ICON, as = "but the single icons" },
    { part = "party12", tabs = { "Auras" }, only = ONE_ICON, as = "the single icons" },
    { part = "party7", tabs = { "Health" }, setup = dark, as = "dark text" },
    { part = "party4", tabs = { "General", "Health", "Edges" }, setup = own, as = "yourself, custom colors" },
    { part = "party9", tabs = { "States", "Rail", "Power" }, setup = own, as = "yourself, custom colors" },
    { part = "party6", tabs = { "Icons" } },
    { part = "party5", tabs = { "Cast" }, setup = own, only = CASTS, as = "yourself, custom colors, the states" },
    { part = "party11", tabs = { "Cast" }, setup = own, without = CASTS, as = "yourself, custom colors, but the states" },
    { part = "party10", tabs = { "Prediction", "Dispel" }, setup = own, as = "yourself, custom colors" },
    { part = "party7", page = "portraits", tabs = { "Party" } },
    { part = "raid1", raid = true, tabs = { "General", "Health", "Edges", "Text", "States", "Power" } },
    { part = "raid2", raid = true, tabs = { "Auras" }, left = WITH_BUFFS, without = ONE_ICON, as = "but the single icons" },
    { part = "raid7", raid = true, tabs = { "Auras" }, left = WITH_BUFFS, only = ONE_ICON, as = "the single icons" },
    { part = "raid6", raid = true, tabs = { "Prediction", "Dispel" }, setup = healRows, as = "your heals" },
    { part = "raid3", raid = true, tabs = { "Health", "Edges", "Text", "Power", "Prediction" }, setup = all, as = "custom colors" },
    { part = "raid8", raid = true, tabs = { "Text" }, setup = dark, as = "dark text" },
    { part = "raid5", raid = true, tabs = { "Icons" } },
    { part = "raid4", raid = true, tabs = { "Auras" }, setup = icons, only = { Buffs = true }, as = "both rows shown, the buffs' own settings" },
    { part = "raid10", raid = true, tabs = { "Auras" }, setup = icons, only = { Debuffs = true }, as = "both rows shown, the debuffs' own settings" },
    { part = "raid9", raid = true, tabs = { "Auras" }, setup = icons, without = ICON_OR_ROWS, as = "both rows shown, how their icons look" },
    { part = "raid8", raid = true, tabs = { "Auras" }, setup = icons, only = ONE_ICON, as = "both rows shown, the single icons" },
}

-- Settings that only pick what the rows below them set.
local PICKERS = { ["Raid size"] = true }

-- Settings a test of their own holds to a change (test_parity_group_effects.lua): each shows only in a fight, as an
-- icon or a cast comes or ends, with a spell list, in a party, or once two
-- other settings are changed.
local LATER = {}
for _, l in ipairs({ "Show leader crown in combat", "Show role icon in combat", "Burst speed", "Slash color", "Shard color", "Shatter speed",
    "Drop in time (ms)", "Buff hide list", "Buff show-only list", "Debuff hide list", "Crowd control hide list", "Use raid frames in a party",
    "Buffs and debuffs", "Debuff time size" }) do
    LATER[l] = true
end
G.LATER = LATER
local EFFECTS = { scenes = {}, later = LATER }

-- Runs sweep p in a world of its own. Returns the world.
function G.sweep(p, effects)
    local w = G.load({ raid = p.raid, page = p.page })
    w.effects = effects
    w.missed = {}
    if p.setup then
        p.setup(w)
        w.ns.Workspace.Refresh()     -- stored past the open page
    end
    for _, tab in ipairs(p.tabs) do
        w:open(w.id, tab)
        local twice = {}
        for _, e in ipairs(w:controls()) do
            local at = e.section .. " / " .. e.label
            if not (e.c.o.hidden and e.c.o.hidden()) then
                if twice[at] then w.missed[#w.missed + 1] = tab .. " / " .. at .. " is there twice" end
                twice[at] = true
            end
        end

        -- PenUltimate UI's groups have no big defensives, so Daylight UI's lists for them show with its own frames alone.

        local function taken(e)
            return e.label ~= "Copy from" and e.section ~= "Big defensives" and (not p.only or p.only[e.section] == true)
                and not (p.without and p.without[e.section])
        end
        local done = w:sweep(w.id, { only = taken })
        for _, e in ipairs(w:controls()) do
            local at = e.section .. " / " .. e.label
            if taken(e) and not done[at] and not LATER[e.label] and not (p.left and p.left[e.label]) then w.missed[#w.missed + 1] = tab .. " / " .. at end
        end
    end
    return w
end

-- The Portraits page's General settings on the party: each value set there, then its Party section
-- compared. Returns the world.
function G.general()
    local w = G.load({ page = "portraits" })
    w.found, w.count = {}, 0
    w:open("portraits", "General")
    local list = {}
    for _, e in ipairs(w:controls()) do
        local was = e.c.o.get()
        if type(was) == "table" then was = { was[1], was[2], was[3] } end
        list[#list + 1] = { e = e, was = was, values = U.values(e.c) }
    end
    for _, x in ipairs(list) do
        local at = x.e.section .. " / " .. x.e.label
        if x.e.label == "Edge custom color" then w:put("portraits", "General", "Edge color", "custom") end
        for _, v in ipairs(x.values) do
            w:put("portraits", "General", x.e.label, v[1], x.e.section)
            w:open("portraits", "Party")
            w.count = w.count + 1
            local d = w:diff()
            if #d > 0 then w.found[#w.found + 1] = { at = at .. " = " .. v[2], d = d } end
        end
        w:put("portraits", "General", x.e.label, x.was, x.e.section)
        if x.e.label == "Edge custom color" then w:put("portraits", "General", "Edge color", "class") end
    end
    return w
end

-- Every slider of page tabs, held over a few values and let go. At each held step the subject is drawn as a
-- whole draw of that value draws it, before the others have had their turns; the release draws what the last
-- step did. The world's own refit is let
-- be: a member past its edge until the release fits it is no difference. Returns what differs.
function G.held(w, tabs)
    local Controls, real = w.ns.Controls, w.ns.Controls.Dragging
    local bad = {}
    for _, tab in ipairs(tabs) do
        w:open(w.id, tab)
        w.ns.Workspace.Window().world.frame:SetClipsChildren(false)
        for _, e in ipairs(w:controls()) do
            local o = e.c.o
            if type(o.min) == "number" and not U.off(e.c) then
                local was = o.get()
                local function compare(what, a, b)
                    local d = P.Match(a, b)
                    if #d > 0 then bad[#bad + 1] = ("%s / %s / %s, %s: %s"):format(tab, e.section, e.label, what, P.Text(d, 2)) end
                end
                Controls.Dragging = function() return true end
                local steps = {}
                for i, share in ipairs({ 0.2, 0.45, 0.7 }) do
                    o.set(o.min + (o.max - o.min) * share)
                    steps[i] = { v = o.get(), subject = P.Pieces(w:drawn(true)) }
                end
                stub.RunTimers()
                w:frames()
                local all = P.Pieces(w:drawn())
                Controls.Dragging = real
                o.set(o.get())
                w:frames()
                compare("let go", P.Pieces(w:drawn()), all)
                for i = #steps, 1, -1 do
                    o.set(steps[i].v)
                    w:frames()
                    compare("the subject at step " .. i, P.Pieces(w:drawn(true)), steps[i].subject)
                end
                o.set(was)

                -- A sample that plays as its setting changes (the interrupt's shatter) ends before the next slider.

                for _ = 1, 20 do
                    for _, d in ipairs(H.OnUpdateFrames()) do
                        if d.ours and d.frame.__scripts.OnUpdate == d.fn then d.fn(d.frame, 0.1) end
                    end
                end
            end
        end
    end
    return table.concat(bad, "\n")
end

-- == States two at a time (U.PAIRS' shape; ids are the pages) ==

local function control(tab, label, v, section)
    return { ("%s = %s"):format(label, tostring(v)), function(w) w:put(w.id, tab, label, v, section) end }
end
local function scale(v)
    return { ("scale %d%%"):format(v * 100), function(w)
        for _, key in ipairs(w.raid and w.ns.Raid.MOVERS or { "party" }) do
            w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(key), v)
        end
    end }
end
local function master(v)
    return { ("General scale %d%%"):format(v * 100), function(w)
        w.DUI:Set("general", "scale", v)
        stub.RunTimers()
    end }
end
local function general(k, v)
    return { ("general %s = %s"):format(k, tostring(v)), function(w)
        w.DUI:Set("general", k, v)
        for _ = 1, 3 do stub.RunTimers() end
    end }
end
local function health(v) return { v, function(w) w:health(v) end } end

-- The page's Full, Combat and Low, and its Class field: the live group hears of them from the test.
function W:health(v)
    self.now.hp = assert(U.HEALTH[v])
    self.ns.Workspace.Window().inputs.health.o.set(v)
end
function W:pick(class)
    self.now.class = class
    self.ns.Workspace.Window().inputs.class.o.set(class or "own")
end

local SCALES = { scale(0.5), scale(1), scale(2) }
G.PAIRS = {
    { name = "yourself by sort", ids = { "party" },
        { control("General", "Show yourself", true), control("General", "Show yourself", false) },
        { control("General", "Sort by", "role"), control("General", "Sort by", "index"), control("General", "Sort by", "name") } },
    { name = "scale by yourself", ids = { "party" }, SCALES,
        { control("General", "Show yourself", true), control("General", "Show yourself", false) } },
    { name = "scale by raid size", ids = { "raid" }, SCALES,
        { control("General", "Raid size", 10), control("General", "Raid size", 20), control("General", "Raid size", 40) } },
    { name = "scale by portrait size", ids = { "portraits" }, SCALES,
        { control("Party", "Size (px)", 12), control("Party", "Size (px)", 60) } },
    { name = "General scale by size", ids = { "party", "raid" }, { master(0.5), master(1.25) },
        { control("General", "Width", 90), control("General", "Width", 160), scale(1.05) } },
    { name = "row opacity by private icons", ids = { "party", "raid" }, tab = "Auras",
        { control("Auras", "Icon count", 2), control("Auras", "Icon count", 4) }, { { "every row at 50%", function(w)
            for _, e in ipairs(w:controls()) do if e.label == "Row opacity (%)" then e.c.o.set(50) end end
            stub.RunTimers()
        end } } },
    { name = "groups shown by growth", ids = { "raid" },
        { control("General", "Groups shown", 1), control("General", "Groups shown", 2), control("General", "Groups shown", 8) },
        { control("General", "Layout", "rows"), control("General", "Layout", "columns"), control("General", "Grow vertically", "up"),
            control("General", "Grow horizontally", "left"), control("General", "Layout", "rows") } },
    { name = "sort by growth", ids = { "raid" },
        { control("General", "Sort in group", "role"), control("General", "Sort in group", "index"), control("General", "Sort in group", "name") },
        { control("General", "Grow vertically", "up"), control("General", "Grow vertically", "down") } },
    { name = "portrait side by right end", ids = { "portraits" },
        { control("Party", "Side", "left"), control("Party", "Side", "right") },
        { { "top cut", function(w) w:live_("lean", "top") end }, { "bottom cut", function(w) w:live_("lean", "bottom") end } } },
    { name = "portrait side by aura side", ids = { "portraits" },
        { control("Party", "Side", "left"), control("Party", "Side", "right") },
        { { "buffs left", function(w) w:live_("buff.side", "left") end }, { "buffs right", function(w) w:live_("buff.side", "right") end },
            { "debuffs right", function(w) w:live_("debuff.side", "right") end } } },
    { name = "dispel by debuff row", ids = { "party", "raid" }, tab = "Dispel",
        { control("Auras", "Debuff count", 0, G.DEBUFFS), control("Auras", "Debuff count", 1, G.DEBUFFS),
            control("Auras", "Debuff count", 4, G.DEBUFFS) },
        { control("Dispel", "Magic", { 0.9, 0.1, 0.2 }), control("Dispel", "Bleed", { 0.9, 0.1, 0.2 }), control("Dispel", "Enrage", { 0.9, 0.1, 0.2 }),
            control("Dispel", "Other", { 0.9, 0.1, 0.2 }), control("Dispel", "Disease", { 0.9, 0.1, 0.2 }) } },
    { name = "dispel by groups shown", ids = { "raid" }, tab = "Dispel",
        { control("General", "Groups shown", 1), control("General", "Groups shown", 2) },
        { control("Dispel", "Bleed", { 0.9, 0.1, 0.2 }), control("Dispel", "Poison", { 0.9, 0.1, 0.2 }) } },
    { name = "yourself by the state a color shows", ids = { "party" }, tab = "Cast",
        { control("General", "Show yourself", true), control("General", "Show yourself", false) },
        { control("Cast", "Start", { 0.2, 0.4, 0.9 }, "Completed"), control("Cast", "Start", { 0.2, 0.4, 0.9 }, "Channel"),
            control("Cast", "Start", { 0.2, 0.4, 0.9 }, "Cast") } },
    { name = "yourself by a completed cast's hold", ids = { "party" }, tab = "Cast",
        { control("General", "Show yourself", true), control("General", "Show yourself", false) },
        { control("Cast", "Hold (seconds)", 0), control("Cast", "Hold (seconds)", 2) } },
    { name = "cast by right end", ids = { "party" }, tab = "Cast",
        { control("Cast", "Show casts", true), control("Cast", "Show casts", false) },
        { control("Health", "Right end", "top"), control("Health", "Right end", "bottom") } },
    { name = "health by its state", ids = { "party", "raid" }, tab = "States",
        { health("full"), health("combat"), health("low") },
        { control("Health", "Health fills from", "left"), control("Health", "Health fills from", "right") } },
    { name = "Daylight UI's icon borders by PenUltimate UI's icon look", ids = { "party", "raid" }, tab = "Auras",
        { { "without it", function(w)
            w:key("buff.count", 3)
            w:key("debuff.count", 2)
            w:put(w.id, "Auras", "PenUltimate UI icon look", false)
        end }, control("Auras", "PenUltimate UI icon look", true) },
        { general("glow", "neon"), general("glowColor", "accent"), general("glow", "soft"), general("glowLit", false), general("glow", "none") } },
    { name = "class by health", ids = { "party", "raid", "portraits" },
        { { "a mage", function(w) w:pick("MAGE") end }, { "a rogue", function(w) w:pick("ROGUE") end }, { "a warrior", function(w) w:pick("WARRIOR") end },
            { "a druid", function(w) w:pick("DRUID") end }, { "your class", function(w) w:pick() end } },
        { health("full"), health("low") } },
}

-- Stores k of the live party, as its own page would, while another page is open.
function W:live_(k, v)
    self:key(k, v)
    self.ns.Workspace.Refresh()
end

function G.pair(p, id)
    local w = G.load({ raid = id == "raid", page = id == "portraits" and id or nil, class = p.class })
    w.found, w.count = {}, 0
    for _, a in ipairs(p[1]) do
        a[2](w)
        for _, b in ipairs(p[2]) do
            b[2](w)
            if p.tab and w.page.tab ~= p.tab then w:open(w.id, p.tab) end
            stub.RunTimers()
            w.count = w.count + 1
            local d = w:diff()
            if #d > 0 then w.found[#w.found + 1] = { at = ("%s: %s: %s, %s"):format(id, p.name, a[1], b[1]), d = d } end
        end
    end
    return w
end

-- == Tests ==

function G.register(part)
    for i, p in ipairs(G.SWEEPS) do
        if p.part == part then
            local what = ("%s %s%s"):format(p.page or p.raid and "raid" or "party", table.concat(p.tabs, ", "), p.as and ", " .. p.as or "")
            T.test(("parity: every control of %s (%d)"):format(what, i), function()
                local effects = Effects.New(EFFECTS)
                local w = G.sweep(p, effects)
                T.truthy(w.count > 2, "it swept something")
                T.eq(table.concat(w.missed, "; "), "", "a control was never reached")
                U.clean(w, what)
                effects:save(p.setup and p.as)
                T.eq(effects:dead(setmetatable({}, { __index = function(_, l) return PICKERS[l] or p.left and p.left[l] end })), "", "a setting changes nothing on the frame")
            end)
        end
    end
end

function G.registerPairs(from, to)
    for i = from, math.min(to, #G.PAIRS) do
        local p = G.PAIRS[i]
        for _, id in ipairs(p.ids) do
            T.test(("parity: %s, %s (%d)"):format(p.name, id, i), function() U.clean(G.pair(p, id), p.name) end)
        end
    end
end

G.World = W
return G
