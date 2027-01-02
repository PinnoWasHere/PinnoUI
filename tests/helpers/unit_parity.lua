local stub = require("stub")
local H = require("pu_harness")
local P = require("parity")
local Client = require("aura_client")
local Effects = require("effects")

-- The Player and Target pages under the parity comparer (parity.lua, D17). The live frames run in
-- the fake game on units this file describes (U.UNITS and the world's state: health, class, form), never
-- on what a preview answers, so a preview that has a state wrong shows. Each check changes something the
-- way a player or the game does and compares. Nothing here asks a preview to draw.
--
-- The window and the live frames keep the scales they have, and the window fits each preview as it does
-- in the client: a region's edges are solved from its anchors (parity.lua) while it measures.
--
-- The clock stands still between checks (U.tick runs every OnUpdate at the same time), so a cast, a
-- swing and an aura stay where the fixture has them.

local U = {}
local T = rawget(_G, "T")

-- == The game's units ==

-- The units the previews stand for, as the game would tell of them.
U.UNITS = {
    player = { isPlayer = true, maxHealth = 10000, incoming = 800, absorbs = 600, leader = true, pvp = true, combat = true,
        attackable = false, guid = "Player-1-0000TEST" },
    target = { name = "Dark Iron Sapper", class = "MAGE", isPlayer = false, level = 58, classification = "elite", reaction = 2,
        creatureType = "Humanoid", creatureTypeID = 7, tapped = false, maxHealth = 10000, incoming = 800, absorbs = 600, leader = true, pvp = true, combat = true, attackable = true,
        guid = "Creature-0-1-1-1-1-0000SAPPER" },
}

-- The same target as another unit the Target type picker stands for (W:unit): u is { type, reaction, rank or class }.
U.REACTION = { hostile = 2, neutral = 4, friendly = 5, tapped = 2 }
function U.targetAs(u, own)
    local t = {}
    for k, v in pairs(U.UNITS.target) do t[k] = v end
    if u.type == "player" then
        t.name, t.level, t.isPlayer, t.reaction, t.attackable, t.classification = "Brightward", 60, true, 5, false, "normal"
        t.lastName = "Ashford"
        t.class, t.guid = u.class or own, "Player-1-0000BRIGHT"
        return t
    end
    t.reaction, t.classification = U.REACTION[u.reaction], u.rank
    t.tapped, t.attackable = u.reaction == "tapped", u.reaction ~= "friendly"
    if u.rank == "worldboss" then t.level = -1 end
    return t
end

-- The class whose sample spell the target casts, its own.
U.TARGET_CASTS = "MAGE"

-- What each class, and a druid's form, runs on: power type, token, amount, most.
U.POWER = { ROGUE = { 3, "ENERGY", 60, 100 }, WARRIOR = { 1, "RAGE", 60, 100 }, cat = { 3, "ENERGY", 60, 100 },
    bear = { 1, "RAGE", 60, 100 }, mana = { 0, "MANA", 6000, 10000 }, target = { 1, "RAGE", 30, 100 } }

-- What the sample cast costs, a share of the resource.
U.CAST_COST = 0.1

-- The next-swing attacks: a class's first, and Cleave.
U.QUEUES = { WARRIOR = 78, DRUID = 6807 }
U.CLEAVE = 845

-- The health each of the preview's buttons stands for, in percent.
U.HEALTH = { full = 100, combat = 74, low = 25 }

local function power(u, p)
    u.powerType, u.powerToken, u.power, u.maxPower, u.mana, u.maxMana = p[1], p[2], p[3], p[4], p[3], p[4]
end

-- The auras the fixture's unit carries, as the client's data. foe: the unit is one whose buffs you can
-- purge.
local function aurasOf(ns, foe)
    local UP, out = ns.WorkspaceUnitParts, {}
    for _, harmful in ipairs({ false, true }) do
        for i, a in ipairs(UP.Carried(harmful and UP.DEBUFFS or UP.BUFFS)) do
            out[#out + 1] = { id = (harmful and 10000 or 0) + i, icon = ns.Media.AURA_SAMPLE[a.icon], left = a.left, dur = a.dur,
                spellId = 900000 + i, count = a.count, harmful = harmful, dispel = a.dispel, mine = a.mine == true, boss = a.boss == true,
                iCanDispel = (harmful and a.cure == true) or (not harmful and foe and a.purge == true), purge = foe and a.purge == true }
        end
    end
    return out
end

-- The fixture's cast as the client's: the class's sample spell, at the sample's share.
local function castOf(ns, class)
    local PT = ns.PlayerTiming
    local id = PT.SAMPLES[class] or PT.SAMPLES.MAGE
    local still = PT.SAMPLE_CAST
    local d = C_DurationUtil.CreateDuration()
    d:SetTimeFromStart(GetTime() - (still.total - still.left), still.total)
    return { name = C_Spell.GetSpellName(id) or "Frostbolt", texture = C_Spell.GetSpellTexture(id), spellID = id, duration = d }
end

-- == The client's frames ==

-- A frame given a new parent or level takes its children with it, as in the client; the fake game
-- leaves them where they were.
function U.client()
    local Widget = stub.Widget
    local set, level = Widget.SetParent, Widget.SetFrameLevel
    local function carry(f, by)
        for _, c in ipairs({ f:GetChildren() }) do
            if type(rawget(c, "__level")) == "number" then c.__level = c.__level + by end
            carry(c, by)
        end
    end
    function Widget:SetParent(p)
        local was = rawget(self, "__level")
        set(self, p)
        local now = rawget(self, "__level")
        if was and now and now ~= was then carry(self, now - was) end
    end
    function Widget:SetFrameLevel(l)
        local was = rawget(self, "__level")
        level(self, l)
        if type(was) == "number" and type(l) == "number" and l ~= was then carry(self, l - was) end
    end
    table.insert(stub.onReset, function() Widget.SetParent, Widget.SetFrameLevel = set, level end)
end

-- While the window measures a preview, a region's edges are where its anchors put them.
function U.measured(ns)
    local WPv, Widget = ns.WorkspacePreview, stub.Widget
    local measure = WPv.FitMeasure
    function WPv.FitMeasure(...)
        local names = { GetLeft = 1, GetRight = 2, GetTop = 3, GetBottom = 4 }
        local keep, rect = {}, P.Solver()

        -- What is anchored anew while it measures is solved anew.

        local point, unpoint = Widget.SetPoint, Widget.ClearAllPoints
        function Widget.SetPoint(...) rect = P.Solver(); return point(...) end
        function Widget.ClearAllPoints(...) rect = P.Solver(); return unpoint(...) end
        for name, i in pairs(names) do
            keep[name] = Widget[name]
            Widget[name] = function(self)
                local at = rect(self)
                return at and at[i] / self:GetEffectiveScale() or nil
            end
        end
        local ok, sound = pcall(measure, ...)
        for name in pairs(names) do Widget[name] = keep[name] end
        Widget.SetPoint, Widget.ClearAllPoints = point, unpoint
        if not ok then error(sound, 0) end
        return sound
    end
end

-- == The world ==

local W = {}
W.__index = W

-- o.class: the player's class. o.form: a druid's as the game starts ("caster", "cat" or "bear"). o.combo:
-- PenUltimate UI's combo points on. o.before(w): runs before the frames are made. o.game(): fits the fake game
-- further before the addon loads. o.alone: a world for other frames, the Player and Target off.
function U.load(o)
    o = o or {}
    local undo
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        undo = Client.Install()
        stub.onReset = stub.onReset or {}
        table.insert(stub.onReset, undo)
        -- The stub keeps a text's shadow and does not tell it. The client tells it, and AuraPaper puts it back.

        function stub.Widget:GetShadowOffset() return unpack(rawget(self, "__shadowOffset") or { 0, 0 }) end
        table.insert(stub.onReset, function() stub.Widget.GetShadowOffset = nil end)
        stub.AlphaRule = true
        table.insert(stub.onReset, function() stub.AlphaRule = nil end)
        local own = { name = "Pinno", class = o.class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
            mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", level = 60, guid = "Player-1-0000TEST" }
        stub.SetUnits({ player = own, target = { name = "Dark Iron Sapper", class = "WARRIOR", isPlayer = false, health = 64,
            maxHealth = 100, pct = 64, level = 58, reaction = 2, creatureType = "Humanoid", creatureTypeID = 7,
            guid = "Creature-0-1-1-1-1-0000SAPPER" } })
        stub.SetScreen(5120, 1440, 0.64)
        stub.comboPoints = 3
        for class, c in pairs({ WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, ROGUE = { 1, 0.96, 0.41 },
            SHAMAN = { 0, 0.44, 0.87 }, WARLOCK = { 0.53, 0.53, 0.93 }, DRUID = { 1, 0.49, 0.04 } }) do
            local was = RAID_CLASS_COLORS[class]
            RAID_CLASS_COLORS[class] = { r = c[1], g = c[2], b = c[3] }
            table.insert(stub.onReset, function() RAID_CLASS_COLORS[class] = was end)
        end
        Enum.PowerType = Enum.PowerType or { Mana = 0, Rage = 1, Focus = 2, Energy = 3, ComboPoints = 4 }
        local names = { [1752] = "Sinister Strike", [2136] = "Fire Blast", [589] = "Shadow Word: Pain", [8921] = "Moonfire",
            [3044] = "Arcane Shot", [1715] = "Hamstring", [20271] = "Judgement", [172] = "Corruption", [8042] = "Earth Shock",
            [78] = "Heroic Strike", [845] = "Cleave", [6807] = "Maul" }
        for id, name in pairs(names) do stub.spells[id] = { name = name } end
        C_Spell.GetSpellTexture = function(id) return 130000 + id end

        -- UnitHealthPercent and UnitPowerPercent answer a curve (UnitDocumentation.lua): its value at
        -- the unit's share.

        local function percent(share, curve)
            if type(curve) == "table" and curve.Evaluate then return curve:Evaluate(share) end
            return share * 100
        end
        _G.UnitHealthPercent = function(u, _, curve)
            local x = stub.units[u]
            return percent(x and x.health / x.maxHealth or 0, curve)
        end
        _G.UnitPowerPercent = function(u, _, _, curve)
            local x = stub.units[u]
            return percent(x and x.power / x.maxPower or 0, curve)
        end
        _G.IsPVPTimerRunning = nil

        -- A class has its name beside its token.

        local class = _G.UnitClass
        _G.UnitClass = function(u)
            local _, token, id = class(u)
            return token and token:sub(1, 1) .. token:sub(2):lower(), token, id
        end
        table.insert(stub.onReset, function() _G.UnitClass = class end)

        -- The target stands at the swing sample's range.

        local yards = {}
        U.yards = yards
        C_Item = C_Item or {}
        C_Item.IsItemInRange = function(item) return U.yards[item] and U.yards[item] >= 30 or false end

        -- The client's heal calculator, no latency known yet, and the swing sample's weapons.

        stub.HealCalc()
        local net, icon = _G.GetNetStats, _G.GetInventoryItemTexture
        _G.GetNetStats = function() return 0, 0, 0, 0 end
        _G.GetInventoryItemTexture = function(_, slot) return U.icons[slot] end
        table.insert(stub.onReset, function() _G.GetNetStats, _G.GetInventoryItemTexture = net, icon end)

        -- Daylight UI's motion templates, read from its own folder.

        local lines, open = io.lines, io.open
        local function there(path)
            local fh = open(path, "rb")
            if fh then fh:close() end
            return fh ~= nil
        end
        local function at(path)
            if type(path) == "string" and not there(path) and there(H.DUI_ROOT .. path) then return H.DUI_ROOT .. path end
            return path
        end
        io.lines = function(path, ...) return lines(at(path), ...) end
        io.open = function(path, ...) return open(at(path), ...) end
        table.insert(stub.onReset, function() io.lines, io.open = lines, open end)
        U.client()
        if o.form then power(stub.units.player, U.POWER[o.form] or U.POWER.mana) end
        if o.game then o.game() end
    end })

    -- A test's change of a Daylight UI setting is noted as one of a control is.

    local w
    local told = setmetatable({ Set = function(_, ...)
        w.touched = nil
        return DUI:Set(...)
    end }, { __index = DUI, __newindex = DUI })
    w = setmetatable({ DUI = told, ns = ns, own = { name = "Pinno", class = o.class or "MAGE", level = 60 },
        state = { hp = U.HEALTH.combat, form = o.form or "caster" } }, W)
    U.measured(ns)

    -- Retail's class resources rest: their page says the preview does not show them.

    for _, kind in ipairs(ns.Daylight.Resources.Kinds()) do DUI:Set("UnitFrames", "resources." .. kind.id .. ".enabled", false) end
    U.icons = {}
    for _, h in ipairs(ns.PlayerSwing.HANDS) do U.icons[h.slot] = ns.Media.WEAPON_SAMPLE[h.key] end
    for _, rung in ipairs(ns.PlayerSwing.RANGE_ITEMS) do
        for _, item in ipairs(rung.items) do U.yards[item] = rung.yd end
    end

    -- Daylight UI's fade held at what each area shows while it shows (its "show everything" key): a
    -- preview draws the frame while it is shown.

    DUI.Fade.showAll = true
    w.areas = H.need(DUI.Fade.Register, "entries", "Fade.Register")

    stub.resting = true
    assert(stub.comboPoints == ns.WorkspaceUnitParts.POINTS, "parity: the points lit")

    -- Previews are drawn as their pages open, none ahead.

    ns.Workspace.StepAhead = function() return false end
    if o.alone then return w end
    ns.mod.db.player.enabled, ns.mod.db.target.enabled = true, true
    if o.combo then ns.mod.db.combo.enabled = true end


    -- The burst's drawing follows the clock, and the two sides draw it moments apart.

    for _, id in ipairs({ "player", "target" }) do w:key(id, "castBurst.rate", 0) end
    if o.before then o.before(w) end
    w:sync(true)
    ns.Player.Apply()
    ns.Player.Target.Apply()
    ns.Combo.Apply()
    stub.RunTimers()

    -- The preview's cast is colored as while the player's interrupt is on cooldown, so that Interrupt colors shows.

    DUI.Interrupt.Ready = function() return false end

    DUI.Threat.Shared = function() return w:signaled() end
    DUI.Dots.Left = function(unit) return unit == "target" and w:signaled() and 3000 or nil end

    local current = C_Spell.IsCurrentSpell
    C_Spell.IsCurrentSpell = function(spell)
        if w.queued and spell == C_Spell.GetSpellName(w.queued) then return true end
        return current and current(spell) or false
    end
    w:queue()

    -- The fixture is in combat; the fake game is not, so that settings reach the live frame at once.

    ns.Player.Fighting(true)
    w:start()
    return w
end

function W:inst(id) return id == "player" and self.ns.Player.Production or self.ns.Player.Target end

-- Whether the Threat and damage section is open, whose sample is one a group fights and the player's spells burn.
function W:signaled() return self.page ~= nil and self.page.tab == "Threat and damage" end

-- Gives the fake game's units this world's state and tells the live frames. quiet: they are not told.
function W:sync(quiet)
    for _, id in ipairs({ "player", "target" }) do
        local u = {}
        for k, v in pairs(id == "target" and self.who and U.targetAs(self.who, self.own.class) or U.UNITS[id]) do u[k] = v end
        u.pct, u.health = self.state.hp, math.floor(u.maxHealth * self.state.hp / 100 + 0.5)
        if id == "player" then
            for k, v in pairs(self.own) do u[k] = v end
            power(u, U.POWER[self.own.class == "DRUID" and self.state.form or self.own.class] or U.POWER.mana)
            stub.spellCosts = stub.spellCosts or {}
            for _, spell in pairs(self.ns.PlayerTiming.SAMPLES) do
                stub.spellCosts[spell] = { { type = u.powerType, cost = u.maxPower * U.CAST_COST } }
            end
        else
            power(u, u.isPlayer and (U.POWER[u.class] or U.POWER.mana) or U.POWER.target)
            u.raidTarget = self.page and self.page.tab == "Icons" and 8 or nil
            local near = self.state.hp >= 90
            u.threatList = self:signaled() and { player = { status = near and 1 or 3, scaled = near and 86 or 100, raw = 50, value = 1 } } or nil
        end
        u.cast = self.casting ~= false and castOf(self.ns, u.isPlayer and u.class or U.TARGET_CASTS) or nil
        stub.units[id] = u
    end
    if quiet then return end
    for _, id in ipairs({ "player", "target" }) do
        for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_DISPLAYPOWER", "UNIT_POWER_FREQUENT", "UNIT_POWER_UPDATE",
            "UNIT_MAXPOWER" }) do stub.FireEvent(e, id, stub.units[id].powerToken) end
    end
    stub.FireEvent("RAID_TARGET_UPDATE")
    stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "target")
    self.DUI.Fire("DotsChanged")
    stub.RunTimers()
    if self.DUI.Motion.Driver() then stub.RunOnUpdate(self.DUI.Motion.Driver(), 5) end
end

-- The player's druid takes form ("caster", "cat" or "bear"), as the game tells of it.
function W:shape(form)
    self.state.form = form
    self:sync(true)
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    stub.RunTimers()
    local row = self.ns.Daylight.Combo.Row()
    if row and self.own.class == "DRUID" then
        assert(row:IsShown() == (row.enabled == true and form == "cat"), "parity: the live points did not follow the form")
    end
end

-- Queues the attack whose settings the test changed last (W.touched, the control's label), as a player who sets its
-- color would have it: Cleave after one of Cleave's, the class's first after another of the queue's, none once the test
-- changes anything else or closes Settings.
U.QUEUE = { ["Queued attack color"] = "first", ["Queued attack"] = "first", Cleave = "cleave", ["Cleave in its own color"] = "cleave" }
function W:queue()
    local which, first = U.QUEUE[self.touched], U.QUEUES[self.own.class]
    local id = which and (which == "cleave" and self.own.class == "WARRIOR" and U.CLEAVE or first) or nil
    if self.queued == id then return end
    self.queued = id
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
end

-- One of the preview's health buttons ("full", "combat" or "low"), and the units at that health.
function W:health(v)
    self.state.hp = U.HEALTH[v]
    self.ns.Workspace.Window().inputs.health.o.set(v)
    self:sync()
end

-- The preview's Hit or Heal button, and the same blow on the units.
function W:strike(what)
    local hit = what == "Hit"
    self.state.hp = math.max(0, math.min(100, self.state.hp + (hit and -20 or 20)))
    self.ns.Workspace.Window().inputs[hit and "hit" or "heal"].o.run()
    self:sync()
    stub.FireEvent("UNIT_COMBAT", self.page.id, hit and "WOUND" or "HEAL", "", 0, 1)
end

-- The Player page's Class field.
function W:pick(class)
    self.ns.Workspace.Window().inputs.class.o.set(class)
    stub.RunTimers()
end

-- The Target type picker's inputs at u ({ type = "npc", reaction, rank } or { type = "player", class }, the player's own
-- without one), and another target like it.
function W:unit(u)
    local c = self.ns.Workspace.Window().inputs
    c.type.o.set(u.type)
    if u.type == "player" then
        c.class.o.set(u.class or self.ns.WorkspacePreview.OWN)
    else
        c.reaction.o.set(u.reaction)
        c.rank.o.set(u.rank)
    end
    self.who = u
    self:sync(true)
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    self:sync()
end

-- Starts the fixture's casts and swings, and leaves the clock where the sample has them.
function W:start()
    self:swings()
    self:cast(self.casting ~= false)
end

function W:swings()
    local E = Enum.PlayerSwingType
    local sample = self.ns.PlayerSwing.SAMPLE
    local hands = {}
    for key, t in pairs({ main = E.MainHand, off = E.OffHand, ranged = E.Ranged }) do
        local share, left = sample[key][1], tonumber(sample[key][2])
        local total = left / (1 - share)
        hands[#hands + 1] = { t = t, total = total, ago = total * share }
    end
    stub.swing.speeds = { 2.6, 2.6, 2.6 }
    _G.UnitRangedDamage = function() return 2.6 end
    stub.FireEvent("WEAPON_SLOT_CHANGED")
    table.sort(hands, function(a, b) return a.ago > b.ago end)
    for i, h in ipairs(hands) do
        stub.FireEvent("PLAYER_SWING", h.total, h.t)
        stub.Advance(h.ago - (hands[i + 1] and hands[i + 1].ago or 0))
    end
end

-- The fixture's cast on both units, or none.
function W:cast(on)
    self.casting = on
    self:sync(true)
    for _, id in ipairs({ "player", "target" }) do
        if on then
            local c = stub.units[id].cast
            stub.FireEvent("UNIT_SPELLCAST_START", id, "Cast-" .. id, c.spellID)
        else
            stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Cast-" .. id)
        end
    end
    self:tick(3)
end

-- Runs every OnUpdate of the addon n times with the clock standing still, as frames pass; timers
-- run between them.
function W:tick(n)
    local TICK = 0.5
    for _ = 1, n or 1 do
        stub.RunTimers()

        -- Daylight UI reads an area's settings again within a second; here at once, the clock standing.

        for _, e in pairs(self.areas) do e.readKept = nil end
        self.DUI.Fade.Step()
        for _ = 1, 40 do
            if not self.DUI.Fade.Animate(TICK) then break end
        end
        for _, d in ipairs(H.OnUpdateFrames()) do
            if d.ours and d.frame:GetScript("OnUpdate") then stub.RunOnUpdate(d.frame, TICK) end
        end
    end
    stub.RunTimers()
end

-- Opens module id's page at tab, and returns its preview instance, if it has one.
function W:open(id, tab)
    local WS = self.ns.Workspace
    WS.Open(id)
    stub.RunTimers()
    if tab then
        for _, b in ipairs(T.sections(WS.Window())) do
            if b.text:GetText() == tab then b:GetScript("OnClick")(b) end
        end
        stub.RunTimers()
    end
    local extra = { Icons = true, ["Threat and damage"] = true }
    local told = self.page and extra[self.page.tab] or extra[tab]
    self.page = { id = id, tab = tab }
    if told then self:sync() end

    -- A preview made by the opening read whether the game is in a fight.

    self.ns.Player.Fighting(true)
    local pv = WS.PreviewOf()
    return pv and pv.instance and pv.instance()
end

-- == Sides ==

-- What stands beside instance I's frame, and what each is measured from: a part on its own mover
-- from itself, a part under the detached power strip from that strip.
local function beside(w, I, frames, from)
    local f = I.Frame()
    if f.powerHolder and f.px and f.px.free then
        frames[#frames + 1] = f.powerHolder
        from[f.powerHolder] = f.powerHolder
    end
    local tag = I.signals and I.signals.Tag()
    if tag and w.ns.Daylight.Setting("UnitFrames", "target.threatTagAt") == "free" then
        table.insert(frames, 1, tag)
        from[tag] = tag
    end
    local cast, swing = I.cast, I.swing
    if cast and cast.holder then
        frames[#frames + 1] = cast.holder
        local at = cast.state.at
        if at then from[cast.holder] = at.free and cast.bar.frame or at.host ~= f.frame and at.host or nil end
    end
    if swing and swing.holder then
        frames[#frames + 1] = swing.holder
        local st = I.Store()
        if st["swing.attach"] == false then
            from[swing.holder] = swing.holder
        elseif cast and cast.state.at and cast.state.at.onPower then
            from[swing.holder] = f.powerHolder
        end
        for _, lane in pairs(swing.lanes) do
            if lane.pod then
                frames[#frames + 1] = lane.pod
                from[lane.pod] = lane.pod
            end
        end
    end
end

-- The names of aura row container c's buttons in the row's order.
local function buttons(c)
    local out = {}
    for i, btn in ipairs(Client.Placed(c)) do out[i] = c.buttons[btn] or btn end
    return out
end

-- The layers of instance I's eye panel, by name.
local function eyes(I)
    for _, p in ipairs(I.Parts()) do if p.Panel then return { p.Panel() } end end
end

function W:live(id)
    local I = self:inst(id)
    local f = I.Frame()
    local side = { root = f.frame, frames = { f.frame }, from = {}, skip = {}, unit = P.Screen(), names = { frame = f, cast = I.cast and I.cast.bar,
        swing = I.swing and I.swing.lanes, castHolder = I.cast and I.cast.holder,
        eyes = eyes(I), signals = I.signals and { tag = I.signals.Tag(), veil = I.signals.Veil(), skull = I.signals.Skull() } } }
    beside(self, I, side.frames, side.from)
    local S = I.opts.auras == true and (id == "player" and self.ns.PlayerAuras.Set() or self.ns.PlayerAuras.For(I.key, id, I.description.auraRules).Set())
    for _, kind in ipairs({ "buff", "debuff" }) do
        if S and S[kind] then side.names[kind .. "s"] = buttons(S[kind]) end
    end
    local row = self.ns.Daylight.Combo.Row()
    if row then
        if row.at == id and self.ns.Combo.State() == "on" then
            side.frames[#side.frames + 1] = row
            side.alpha = { [row] = row:GetParent():GetEffectiveAlpha() }
            side.names.combo = { row = row, pips = row.pips }
        else
            side.skip[row] = true
        end
    end
    return side
end

function W:preview(I)
    local f = I.Frame()
    local side = { root = f.frame, frames = { f.frame }, from = {}, skip = {}, unit = P.Screen(self.ns.Workspace.Window().specimen),
        names = { frame = f, cast = I.cast and I.cast.bar, swing = I.swing and I.swing.lanes, castHolder = I.cast and I.cast.holder,
        eyes = eyes(I), signals = I.signals and { tag = I.signals.Tag(), veil = I.signals.Veil(), skull = I.signals.Skull() } } }
    beside(self, I, side.frames, side.from)
    local S = I.opts.auras.Set()
    for _, kind in ipairs({ "buff", "debuff" }) do
        local c = S[kind]
        if c then
            local list = {}
            for i, btn in ipairs(c.placed) do list[i] = c.buttons[btn] end
            side.names[kind .. "s"] = list
        end
    end
    for _, frame in ipairs(I.opts.beside) do
        side.frames[#side.frames + 1] = frame
        if frame.pips then side.names.combo = { row = frame, pips = frame.pips } end
    end
    return side
end

-- == What a preview cannot draw ==
--
-- Each is told to the player under the preview: said is a part of that line. excuse(w, id, d) gives the
-- properties of difference d it excuses (as d.words has them), nil for none; everything else about that
-- piece still counts. One without excuse is kept out of the comparison by how the world is set up.

U.KNOWN = {
    { name = "a creature's portrait", said = "portrait is a stand-in",
        why = "the game draws the creature's own picture, and a fixture is no creature the game knows",
        excuse = function(_, id, d)
            if id == "target" and d.name:find("housing%.art$") and d.live:find(P.PORTRAIT .. "target", 1, true) then
                return { art = true, crop = true }
            end
        end },
    { name = "combo points in their own section", said = "always show here",
        why = "they are styled there on any class, form or attach setting, on or off (their look: test_parity_inputs)",
        excuse = function(w, _, d)
            local row = w.ns.Daylight.Combo.Row()
            local live = row and w.ns.Combo.State() == "on" and row.at == "target" and row:IsShown() and row:GetAlpha() > 0
            if w.page.tab == "Combo points" and not live and d.name:find("^combo%.") then return { extra = true } end
        end },
    { name = "a faded frame", said = "never faded",
        why = "a frame faded to nothing leaves nothing to set; both sides are compared as they show" },
    { name = "where a part on its own stands", said = "moved parts",
        why = "a mover's spot is on the screen, not by the frame; such a part is compared by itself" },
    { name = "weapon icons", said = "Weapon icons stand in",
        why = "a preview reads nothing the player wears; the fake game's weapons have the sample's icons" },
    { name = "spell lists", said = "spell lists", why = "the fixture's auras are no real spells" },
}

-- Difference d without what known excuses, or nil when nothing is left of it.
function U.excused(w, id, d, known)
    local left = {}
    for _, word in ipairs(d.words) do
        local told
        for _, k in ipairs(known) do
            local e = k.excuse and k.excuse(w, id, d)
            told = told or e and e[word]
        end
        if not told then left[#left + 1] = word end
    end
    if #left == 0 then return nil end
    d.words, d.what = left, table.concat(left, ", ")
    return d
end

-- What the open preview's inputs say of it.
function W:told() return tostring(self.ns.Workspace.Window().inputs.note:GetText()) end

-- == Checks ==

-- Brings the live frames to the state both sides are compared in, unless no frame is to pass (still).
function W:settle(still)
    self:queue()
    if not still then

        -- A shot takes the stop cue as it starts.

        local cue = self.own.class == "HUNTER" and self.ns.Player.Settings()["swing.stopCue"]
        if self.cue ~= cue then
            self.cue = cue
            self:swings()
        end

        -- A cast takes some settings (its icon) as it starts, so the units cast again.

        if self.casting ~= false then self:cast(true) else self:tick(3) end
    end
    local units = {}
    for _, u in ipairs({ "player", "target" }) do
        units[u] = { auras = aurasOf(self.ns, u == "target" and stub.units.target.attackable), canAssist = u == "player" }
    end
    Client.Update(units)
end

-- The differences between id's live frame and preview instance I (the open page's when nil), now, or
-- before any frame passes (still).
function W:diff(id, I, still)
    I = I or self.ns.Workspace.PreviewOf().instance()
    self:settle(still)
    local out = {}
    local live, preview = P.Pieces(self:live(id)), P.Pieces(self:preview(I))
    self.sides = { live = live, preview = preview }
    for _, d in ipairs(P.Match(live, preview)) do out[#out + 1] = U.excused(self, id, d, U.KNOWN) end
    return out
end

-- == The sweep ==

-- The page's controls in order: { c, label, section }.
function W:controls()
    local out, section = {}, ""
    for _, row in ipairs(self.ns.Workspace.Window().page.rows or {}) do
        if row.section then
            local t = row.section.o and row.section.o.title
            section = type(t) == "function" and t() or t or ""
        end
        for _, c in ipairs(row.controls or {}) do
            if c and c.o and c.o.set and c.o.get then
                local label = c.o.label
                if type(label) == "function" then label = label() end
                out[#out + 1] = { c = c, label = label or "?", section = section }
            end
        end
    end
    return out
end

-- Whether a player cannot set control c now: it is gray or hidden.
local function off(c)
    local d, h = c.o.disabled, c.o.hidden
    return d ~= nil and d() == true or h ~= nil and h() == true
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

-- The values to try on control c, each { value, words }: its lowest and highest, each choice, both
-- ways of a switch, a color. Its value when the sweep reaches it is its default.
local function values(c)
    local o = c.o
    local list = type(o.choices) == "function" and o.choices() or o.choices
    local out = {}
    if list then
        for _, x in ipairs(list) do out[#out + 1] = { x[1], tostring(x[2] or x[1]) } end
    elseif type(o.min) == "number" and type(o.max) == "number" then
        out = { { o.min, tostring(o.min) }, { o.max, tostring(o.max) } }
    else
        local v = o.get()
        if type(v) == "table" then
            out = { { { 0.9, 0.15, 0.3 }, "red" } }
        elseif type(v) == "boolean" or v == nil then
            out = { { true, "on" }, { false, "off" } }
        end
    end
    return out
end
U.values, U.off = values, off

-- Puts c back as it was: its own reset mark when it stood at its default, else the value.
local function keep(c)
    local was, r = copy(c.o.get()), c.o.reset
    local default = r and r.isDefault() == true
    return function()
        if default then return r.run() end
        c.o.set(was)
    end
end
U.keep = keep

-- Controls that pick what the rest of their section edits: the section is swept for each choice.
U.PICKERS = { Text = true, Hand = true, ["Extra text"] = true }

-- Compares after every value of every control of the open page that o.only(entry) lets through (all
-- when nil), noting each difference in self.found. A control that rests until another one's value
-- turns it on is swept while that value stands. o.picks: the picker choices to sweep under. o.part
-- { i, n }: only the i-th of n even runs of the controls that rest on no other. o.units: the targets (W:unit) the
-- checks take in turn, two each. Returns
-- the swept controls, { ["section / label"] = true }.
function W:sweep(id, o)
    o = o or {}
    local done = {}
    self.found = self.found or {}
    self.count = self.count or 0
    local function check(at)
        self.count = self.count + 1
        if self.noted then self.noted[#self.noted + 1] = at end
        if o.units then
            local u = o.units[math.floor(self.count / 2) % #o.units + 1]
            if u ~= self.who then self:unit(u) end
            at = at .. " (" .. U.says(u) .. ")"
        end
        local d = self:diff(id)
        if #d > 0 then self.found[#self.found + 1] = { at = at, d = d } end
    end
    local where = self.page.id .. " / " .. (self.page.tab or "General") .. " / "
    local function visit(e, prefix, depth)
        local key = e.section .. " / " .. e.label
        if done[key] or (o.only and not o.only(e)) then return end
        done[key] = true
        local reset = keep(e.c)
        local list, effect, scenes = values(e.c), nil, nil
        if self.effects and not o.units then effect, scenes = self.effects:watch(self, where, e, list) end
        local function back()
            reset()
            self.touched = e.label
        end
        for _, v in ipairs(list) do
            local resting = {}
            if depth < 4 then
                for _, x in ipairs(self:controls()) do
                    if off(x.c) then resting[x.section .. " / " .. x.label] = true end
                end
            end
            e.c.o.set(copy(v[1]))
            self.touched = e.label
            local at = prefix .. e.label .. " = " .. v[2]
            check(at)
            if effect then effect(v) end
            if U.PICKERS[e.label] and not (o.picks and not o.picks[v[2]]) then
                for _, x in ipairs(self:controls()) do
                    if x.section == e.section and x.label ~= e.label then done[x.section .. " / " .. x.label] = nil end
                end
                for _, x in ipairs(self:controls()) do
                    if x.section == e.section and x.label ~= e.label and not off(x.c) then
                        visit(x, at .. ", ", depth + 1)
                        if effect then self.effects:opens(where, e, x) end
                    end
                end
            elseif depth < 4 then
                for _, x in ipairs(self:controls()) do
                    if resting[x.section .. " / " .. x.label] and not off(x.c) then
                        visit(x, at .. ", ", depth + 1)
                        if effect then self.effects:opens(where, e, x) end
                    end
                end
            end
        end
        if scenes then
            scenes(function(v)
                e.c.o.set(copy(v[1]))
                self.touched = e.label
                stub.RunTimers()
            end, back)
        end
        back()
        self:queue()
    end
    check(where .. "as it opens")
    local all = self:controls()
    local part = o.part or { 1, 1 }
    for i, e in ipairs(all) do
        if not off(e.c) and math.ceil(i * part[2] / #all) == part[1] then visit(e, where, 1) end
    end
    check(where .. "everything back")
    return done
end

-- Sets the control labeled label of id's page tab to v, as a player does: the page opens when another
-- is. section: needed when two share a label.
function W:put(id, tab, label, v, section)
    if not (self.page and self.page.id == id and self.page.tab == tab) then self:open(id, tab) end
    for _, e in ipairs(self:controls()) do
        if e.label == label and (not section or e.section == section) then
            assert(not off(e.c), "parity: " .. label .. " rests")
            e.c.o.set(copy(v))
            self.touched = label
            stub.RunTimers()
            self:queue()
            return
        end
    end
    error(("parity: no control %q on %s / %s"):format(label, id, tab), 2)
end

-- Closes Settings.
function W:close()
    self.ns.Workspace.Close()
    self.page, self.touched = nil, nil
    stub.RunTimers()
end

-- The noted differences as text: each distinct one once, with how many checks it showed in and the first.
function W:report(n)
    local seen, order = {}, {}
    for _, f in ipairs(self.found or {}) do
        for _, x in ipairs(f.d) do
            local key = x.name:gsub("%[%d+%]", "[]"):gsub("%d+$", "") .. ": " .. x.what
            if not seen[key] then
                seen[key] = { n = 0, at = f.at, x = x }
                order[#order + 1] = key
            end
            seen[key].n = seen[key].n + 1
        end
    end
    table.sort(order, function(a, b) return seen[a].n > seen[b].n end)
    local out = { ("%d of %d checks differ, %d kinds"):format(#(self.found or {}), self.count or 0, #order) }
    for i, key in ipairs(order) do
        if n and i > n then break end
        local s = seen[key]
        out[#out + 1] = ("%s (%d times; first at %s: live %s; preview %s)"):format(key, s.n, s.at, s.x.live, s.x.preview)
    end
    return table.concat(out, "\n"), #order
end

-- == The sweeps ==
--
-- Every control of every tab, in parts, a test file each (part). setup, run while Settings is closed, puts
-- the page where its controls work: a control that rests on the page as it ships is reached from there, and
-- only then swept (rested, its name in U.LEFT). take(section): which sections. picks: the choices of a picker swept in
-- this part (all when nil).

local function set(list)
    local t = {}
    for _, k in ipairs(list) do t[k] = true end
    return t
end
local function fonts(section) return section == "Fonts" end
local function body(section) return section:find("^Health ") ~= nil end
local function states(section) return section == "States" or section == "Texts" or section == "Fade" end
local function strip(section) return not states(section) end
local function heals(section) return section == "Predictions" end
-- The Appearance rows of the power bar, which take the longest.
local function powerRows(section) return section:find("^Power ") ~= nil end
local function rest(section) return not fonts(section) and not body(section) and not heals(section) and not powerRows(section) end
local function early(section) return set({ "Swing timer", "Joined box", "Cues", "Each hand on its own", "Fill", "Moving line and tip" })[section] == true end
local function late(section) return not early(section) end
local function casts(section) return section == "States" end
local function castRest(section) return states(section) and not casts(section) end

local BAR_TEXTS = set({ "Name", "Health amount", "Health percent", "Class label" })
local OTHER_TEXTS = set({ "Power value", "Level", "Extra text 1" })
local EXTRA_TEXTS = set({ "Extra text 2", "Extra text 3", "Extra text 4" })

-- Every text of the frame shown.
local function texts(w, id)
    w:key(id, "showPowerText", true)
    for _, slot in ipairs(w.ns.Player.TEXT_SLOTS) do w:key(id, slot .. ".show", true) end
    if id == "target" then w:key(id, "showAmount", true) end
end
local function railOff(w, id)
    texts(w, id)
    w:key(id, "rail.on", false)
    w:key(id, "showClassLabel", true)
end
local function alone(w, id)
    w:key(id, "powerAt", "free")
    w:key(id, "powerOwnFade", true)
end
local function castAlone(w, id) w:key(id, "cast.at", "free") end
local function castFrom(w, id) w:key(id, "powerAt", "free") end
local function lanes(w, id)
    w:key(id, "swing.look", "lanes")
    w:key(id, "swing.attach", false)
end
local function hands(w, id)
    w:key(id, "swing.look", "lanes")
    for _, h in ipairs(w.ns.PlayerSwing.HANDS) do w:key(id, h.prefix .. ".detach", true) end
end

-- Daylight UI's rows that let your own heals and heal absorbs draw.
local function healRows(w)
    w.DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    w.DUI:Set("UnitFrames", "colors.healAbsorbs", true)
end

-- An end color works only on a Gradient fill with colors of its own, which the look does not ship.
local function twoColors(w, id)
    for _, k in ipairs({ "health", "power" }) do
        w:key(id, k .. ".source", "custom")
        w:key(id, k .. ".mode", "chromatic")
    end
end

U.SWEEPS = {
    { part = "player1", id = "player", tabs = { "Layout", "Visibility" } },
    { part = "player1", id = "player", tabs = { "Content" }, setup = texts },
    { part = "player1", id = "player", tabs = { "Content" }, setup = railOff, rested = "rail off" },
    { part = "player1", id = "player", tabs = { "Visibility" }, setup = alone, rested = "power on its own" },
    { part = "player2", id = "player", tabs = { "Cast bar" }, take = casts },
    { part = "player11", id = "player", tabs = { "Cast bar" }, take = castRest },
    { part = "player9", id = "player", tabs = { "Cast bar" }, take = strip },
    { part = "player8", id = "player", tabs = { "Cast bar" }, setup = castAlone, rested = "cast on its own" },
    { part = "player8", id = "player", tabs = { "Cast bar" }, setup = castFrom, rested = "cast under the power" },
    { part = "player3", id = "player", tabs = { "Swing timer" }, take = early },
    { part = "player12", id = "player", tabs = { "Swing timer" }, take = late, setup = lanes },
    { part = "player10", id = "player", tabs = { "Swing timer" }, setup = lanes, rested = "lanes on their own" },
    { part = "player8", id = "player", tabs = { "Swing timer" }, setup = hands, rested = "hands on their own" },
    { part = "player4", id = "player", tabs = { "Appearance" }, take = body },
    { part = "player4", id = "player", tabs = { "Appearance" }, setup = twoColors, rested = "two colors" },
    { part = "player5", id = "player", tabs = { "Appearance" }, take = rest },
    { part = "player11", id = "player", tabs = { "Appearance" }, take = powerRows },
    { part = "player5", id = "player", tabs = { "Appearance" }, take = heals, setup = healRows },
    { part = "player6", id = "player", tabs = { "Appearance" }, take = fonts, setup = railOff, picks = BAR_TEXTS },
    { part = "player10", id = "player", tabs = { "Appearance" }, take = fonts, setup = texts, picks = OTHER_TEXTS },
    { part = "player7", id = "player", tabs = { "Appearance" }, take = fonts, setup = texts, picks = EXTRA_TEXTS },
    { part = "target1", id = "target", tabs = { "Layout", "Visibility" } },
    { part = "target1", id = "target", tabs = { "Content" }, setup = texts },
    { part = "target1", id = "target", tabs = { "Content" }, setup = railOff, rested = "rail off" },
    { part = "target1", id = "target", tabs = { "Visibility" }, setup = alone, rested = "power on its own" },
    { part = "target2", id = "target", tabs = { "Cast bar" }, take = casts },
    { part = "target12", id = "target", tabs = { "Cast bar" }, take = castRest },
    { part = "target9", id = "target", tabs = { "Cast bar" }, take = strip },
    { part = "target8", id = "target", tabs = { "Cast bar" }, setup = castAlone, rested = "cast on its own" },
    { part = "target8", id = "target", tabs = { "Cast bar" }, setup = castFrom, rested = "cast under the power" },
    { part = "target3", id = "target", tabs = { "Combo points" }, class = "ROGUE", combo = true },
    { part = "target4", id = "target", tabs = { "Appearance" }, take = body },
    { part = "target4", id = "target", tabs = { "Appearance" }, setup = twoColors, rested = "two colors" },
    { part = "target5", id = "target", tabs = { "Appearance" }, take = rest },
    { part = "target11", id = "target", tabs = { "Appearance" }, take = powerRows },
    { part = "target11", id = "target", tabs = { "Appearance" }, take = heals, setup = healRows },
    { part = "target6", id = "target", tabs = { "Appearance" }, take = fonts, setup = railOff, picks = BAR_TEXTS },
    { part = "target10", id = "target", tabs = { "Appearance" }, take = fonts, setup = texts, picks = OTHER_TEXTS },
    { part = "target7", id = "target", tabs = { "Icons" } },
    { part = "target7", id = "target", tabs = { "Threat and damage" } },
    { part = "target7", id = "target", tabs = { "Appearance" }, take = fonts, setup = texts, picks = EXTRA_TEXTS },
}

-- The controls that rest on a page as its sweep has it, by "tab / section / label": the rested sweep
-- that reaches each, or false for one that never works there, with the reason.
U.LEFT = {
    { "^Content / Name / Show ", "rail off" },
    { "^Content / Level / Show level", "rail off" },
    { "^Visibility / Power bar fade / ", "power on its own" },
    { "^Cast bar / Cast bar / Hangs", "cast under the power" },
    { "^Swing timer / Each hand on its own / Height", "hands on their own" },
    { "^Swing timer / Class line on its own / ", "lanes on their own" },
    { "^Swing timer / Swing timer / Weapon icons", "lanes on their own" },
    { "^Appearance / Health fill / Gradient end color", "two colors" },
    { "^Appearance / Power fill / Power gradient end color", "two colors" },
    { "^Appearance / Colors / Custom power color", false, "reached from Power color" },
    { "^Appearance / Fonts / Gradient end", false, "only a text on the bar takes one; swept with those" },
    { "^Appearance / Fonts / Darkness", false, "only a text on the bar takes one; swept with those" },
    { "^Content / Signals / ", false, "the Target's frame draws no such part (Player.DRAWS)" },
    { "^Cast bar / Cues / .*[Ii]nstant cast", false, "only the player's own casts show instants" },
    { "^Appearance / Name rail / Flip the rail", false, "the Target's rails never flip" },
    { "^Combo points / Combo points / Combo point .* end$", false, "PenUltimate UI draws it, so the row is not on the page (HeldRows.lua)" },
    { "^Combo points / Combo points / Combo point background texture", false, "the same" },
    { "^Combo points / Combo points / Empty point brightness", false, "the same" },
}

local function left(at)
    for _, l in ipairs(U.LEFT) do
        if at:find(l[1]) then return l end
    end
end

-- The targets the Target's controls are swept on in turn: a player, and each reaction and rank but the elite's own sweep.
U.OTHERS = { { type = "player" }, { type = "npc", reaction = "neutral", rank = "rare" },
    { type = "npc", reaction = "friendly", rank = "rareelite" }, { type = "npc", reaction = "tapped", rank = "worldboss" },
    { type = "npc", reaction = "hostile", rank = "normal" } }

function U.says(u) return u.type == "player" and "a " .. (u.class or "player") or u.reaction .. " " .. u.rank end

-- Runs sweep p in a world of its own, on units in turn where given. Returns the world. effects: what notes each control's
-- effect (effects.lua).
function U.sweep(p, units, effects)
    local w = U.load({ class = p.class, combo = p.combo, game = effects and effects.Game })
    w.effects = effects
    w.missed = {}
    for _, tab in ipairs(p.tabs) do
        w:open(p.id, tab)
        local resting
        if p.rested then
            resting = {}
            for _, e in ipairs(w:controls()) do resting[e.section .. e.label] = off(e.c) or nil end
        end
        if p.setup then
            w:close()
            p.setup(w, p.id)
            w:open(p.id, tab)
        end
        local function taken(e)
            return (not p.take or p.take(e.section)) and (not resting or resting[e.section .. e.label])
        end
        local done = w:sweep(p.id, { picks = p.picks, only = taken, units = units })
        for _, e in ipairs(w:controls()) do
            local key = e.section .. " / " .. e.label
            local l = left(tab .. " / " .. key)
            local missed
            if p.rested then missed = l and l[2] == p.rested and taken(e) else missed = taken(e) and not l end
            if missed and not done[key] then table.insert(w.missed, tab .. " / " .. key) end
        end
    end
    return w
end

-- The choices of the numbered pickers no sweep reaches: a picker is swept for the choices picks names, for
-- all of them without it. "" when every slot has its turn.
function U.unswept(w, id, tab)
    local out = {}
    w:open(id, tab)
    for _, e in ipairs(w:controls()) do
        if U.PICKERS[e.label] then
            for _, v in ipairs(values(e.c)) do
                local reached = false
                for _, p in ipairs(U.SWEEPS) do
                    local here = false
                    for _, t in ipairs(p.tabs) do here = here or t == tab end
                    if p.id == id and here and (not p.take or p.take(e.section)) and (not p.picks or p.picks[v[2]]) then
                        reached = reached or not p.rested
                    end
                end
                if not reached then out[#out + 1] = tab .. " / " .. e.section .. " / " .. v[2] end
            end
        end
    end
    return table.concat(out, "; ")
end

-- == States two at a time ==

-- Each pair names two lists of states; every state of one is drawn with every state of the other. A
-- state is { words, function(w, id) }: a page's control set, a Daylight UI setting written, or something
-- the game does. A page adds its own rows. ids: the frames it is checked on; class: the player's, form: a
-- druid's as the game starts; combo: PenUltimate UI's combo points on; setup: run while Settings is closed; tab:
-- the page's tab, opened again after each state; distinct: under that many of the first list's states, the
-- second list's must each draw a preview of their own.

-- The control of each setting the pairs change: its tab and label.
local CONTROL = {
    ["auras.maxBuffs"] = { "Layout", "Most buffs" }, ["auras.maxDebuffs"] = { "Layout", "Most debuffs" },
    ["auras.buffSize"] = { "Layout", "Buff size" }, ["auras.buffY"] = { "Layout", "Buffs Y" },
    ["auras.buffFilter"] = { "Content", "Buffs shown" }, ["auras.debuffFilter"] = { "Content", "Debuffs shown" },
    ["auras.maxOtherDebuffs"] = { "Content", "Most others' debuffs" }, arrangement = { "Layout", "Arrangement" },
    ["cast.on"] = { "Cast bar", "Show cast bar" }, ["cast.at"] = { "Cast bar", "Cast bar position" },
    ["cast.icon"] = { "Cast bar", "Spell icon" }, ["rail.flip"] = { "Appearance", "Flip the rail" },
    healthText = { "Content", "Health text" }, powerFormat = { "Content", "Power text" },
    hideFullHealth = { "Content", "Hide at full health" }, powerAt = { "Layout", "Power bar position" },
    w = { "Layout", "Width" }, scale = { "Layout", "Scale %" }, opacity = { "Visibility", "Opacity" },
}

local function key(k, v, words)
    local at = CONTROL[k]
    return { words or (k .. " = " .. tostring(v)), function(w, id) w:put(id, at[1], at[2], v) end }
end
local function general(path, v)
    return { "general " .. path .. " = " .. tostring(v), function(w)
        w.DUI:Set("general", path, v)
        stub.RunTimers()
    end }
end
local function daylight(path, v) return { path .. " = " .. tostring(v), function(w) w.DUI:Set("UnitFrames", path, v) end } end

-- A frame scaled by its mover, as unlock mode does.
local function scale(id, v)
    return { ("%s at %d%%"):format(id, v * 100), function(w)
        w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(w:inst(id).key), v)
    end }
end
-- One part on a mover of its own scaled by it: "power", "cast", "swing" or a hand ("swingMain").
local function part(name, v)
    return { ("%s at %d%%"):format(name, v * 100), function(w, id)
        local key = id .. "." .. name
        assert(w.ns.Daylight.Mover.SetPieceScale(w.ns.Layout.MoverKey(key), v), "parity: no mover " .. key)
    end }
end

-- Daylight UI's General scale, which multiplies every mover's own.
local function master(v)
    return { ("General scale %d%%"):format(v * 100), function(w)
        w.DUI:Set("general", "scale", v)
        stub.RunTimers()
    end }
end
local function health(v) return { v, function(w) w:health(v) end } end
local function form(v) return { "in " .. v .. " form", function(w) w:shape(v) end } end
local FORMS = { form("cat"), form("caster"), form("bear"), form("cat") }

local function portrait(tab, label, v)
    return { label .. " = " .. v, function(w, id)
        w:put("portraits", tab or id == "player" and "Player" or "Target", label, v)
    end }
end
local function portraits(on)
    return { "portraits " .. (on and "on" or "off"), function(w)
        w:open("portraits")
        w.ns.Workspace.Window().switch.o.set(on)
    end }
end
local function anchor(at) return daylight("combo.anchor", at) end
local function below(w, id)
    w:key(id, "auras.buffSpot", "below")
    w:key(id, "auras.debuffSpot", "below")
end

U.PAIRS = {
    { name = "aura filter by most", ids = { "player" }, distinct = 2,
        { key("auras.maxBuffs", 1), key("auras.maxBuffs", 2), key("auras.maxBuffs", 40) },
        { key("auras.buffFilter", "all"), key("auras.buffFilter", "mine") } },
    { name = "aura filter by most", ids = { "player" }, distinct = 2,
        { key("auras.maxDebuffs", 1), key("auras.maxDebuffs", 2), key("auras.maxDebuffs", 40) },
        { key("auras.debuffFilter", "all"), key("auras.debuffFilter", "dispel") } },
    { name = "aura filter by most", ids = { "target" }, distinct = 2,
        { key("auras.maxBuffs", 1), key("auras.maxBuffs", 2), key("auras.maxBuffs", 40) },
        { key("auras.buffFilter", "all"), key("auras.buffFilter", "purge"), key("auras.buffFilter", "mine") } },
    { name = "aura filter by most", ids = { "target" }, distinct = 2,
        { key("auras.maxDebuffs", 1), key("auras.maxDebuffs", 2), key("auras.maxDebuffs", 40) },
        { key("auras.debuffFilter", "all"), key("auras.debuffFilter", "mine") } },
    { name = "others' debuffs by most", ids = { "target" },
        { key("auras.maxDebuffs", 0), key("auras.maxDebuffs", 2), key("auras.maxDebuffs", 40) },
        { key("auras.maxOtherDebuffs", 0), key("auras.maxOtherDebuffs", 1), key("auras.maxOtherDebuffs", 40) } },
    { name = "points by form", ids = { "player", "target" }, class = "DRUID", combo = true,
        { anchor("target"), anchor("player"), anchor("free") }, FORMS },
    { name = "points by form, above the frame", ids = { "player", "target" }, class = "DRUID", combo = true,
        setup = function(w) w.DUI:Set("UnitFrames", "combo.side", "above") end, { anchor("target"), anchor("player") }, FORMS },
    { name = "Player scale by Target scale", ids = { "player", "target" }, class = "ROGUE", combo = true,
        setup = function(w)
            w.DUI:Set("UnitFrames", "combo.anchor", "player")
            for _, id in ipairs({ "player", "target" }) do w:key(id, "auras.buffSpot", "below") end
        end,
        { scale("player", 0.5), scale("player", 1), scale("player", 2) },
        { scale("target", 0.5), scale("target", 1), scale("target", 2) } },
    { name = "points' side by align", ids = { "player", "target" }, class = "ROGUE", combo = true,
        setup = function(w, id) w.DUI:Set("UnitFrames", "combo.anchor", id) end,
        { daylight("combo.side", "above"), daylight("combo.side", "below") },
        { daylight("combo.align", "center"), daylight("combo.align", "outer"), daylight("combo.stretch", true) } },
    { name = "points by opacity", ids = { "player", "target" }, class = "ROGUE", combo = true,
        setup = function(w) w.DUI:Set("UnitFrames", "combo.anchor", "player") end,
        { { "player at 40%", function(w) w:put("player", "Visibility", "Opacity", 40) end },
            { "player at 100%", function(w) w:put("player", "Visibility", "Opacity", 100) end } },
        { { "target at 50%", function(w) w:put("target", "Visibility", "Opacity", 50) end },
            { "target at 100%", function(w) w:put("target", "Visibility", "Opacity", 100) end } } },
    { name = "points in their own section", ids = { "target" }, class = "DRUID", combo = true, tab = "Combo points",
        setup = below, { anchor("target"), anchor("player"), anchor("free") }, FORMS },
    { name = "arrangement by cast", ids = { "player", "target" },
        { key("arrangement", "row"), key("arrangement", "stack") }, { key("cast.on", true), key("cast.on", false) } },
    { name = "arrangement by rail side", ids = { "player" },
        { key("arrangement", "row"), key("arrangement", "stack") }, { key("rail.flip", true), key("rail.flip", false) } },
    { name = "auras below by cast", ids = { "player", "target" }, setup = below,
        { key("arrangement", "row"), key("arrangement", "stack") }, { key("cast.on", true), key("cast.on", false) } },
    { name = "portrait by side", ids = { "player", "target" },
        setup = function(w, id) w.ns.Portrait.Pick(id, nil, "round") end,
        { portrait(nil, "Side", "left"), portrait(nil, "Side", "right") },
        { portraits(false), portraits(true), portrait(nil, "Portrait", "eyes"), portrait(nil, "Portrait", "round") } },
    { name = "portrait by fallback", ids = { "player", "target" }, setup = function(w) w.ns.Daylight.SetOwn("portraits.enabled", true) end,
        { portrait("General", "Without class art", "face"), portrait("General", "Without class art", "empty"),
            portrait("General", "Without class art", "hide") },
        { portrait("General", "Edge color", "class"), portrait("General", "Edge color", "ivory") } },
    { name = "amount by missing health", ids = { "player", "target" },
        setup = function(w, id) if id == "target" then w:key(id, "showAmount", true) end end,
        { key("healthText", "missing"), key("healthText", "fullmax"), key("healthText", "both"), key("healthText", "percentboth") },
        { health("full"), health("combat"), health("low") } },
    { name = "power text by health", ids = { "player", "target" }, setup = function(w, id) w:key(id, "showPowerText", true) end,
        { key("powerFormat", "percent"), key("powerFormat", "valuemax"), key("powerFormat", "both"), key("powerFormat", "percentboth") },
        { health("full"), health("low") } },
    { name = "Hide at full by health", ids = { "player", "target" },
        { key("hideFullHealth", true), key("hideFullHealth", false) }, { health("full"), health("low") } },

    -- Settings opened while the druid is a cat already.

    { name = "opened as a cat", ids = { "player", "target" }, class = "DRUID", combo = true, form = "cat",
        { anchor("target") }, { form("caster"), form("cat") } },
    { name = "opened as a cat, points on the player", ids = { "player", "target" }, class = "DRUID", combo = true, form = "cat",
        setup = function(w) w.DUI:Set("UnitFrames", "combo.anchor", "player") end, { form("caster") }, { form("bear"), form("cat") } },
    { name = "opened as a bear", ids = { "player" }, class = "DRUID", form = "bear", { form("bear") }, { form("bear"), form("caster") } },

    -- The class picked on the Player page is that page's alone.

    { name = "a class picked on the Player page", ids = { "target" }, class = "DRUID", combo = true, form = "cat", setup = below,
        { { "Mage picked", function(w) w:open("player") w:pick("MAGE") end },
            { "Druid picked", function(w) w:open("player") w:pick("DRUID") end } }, FORMS },
    { name = "Daylight UI's points by form", ids = { "player", "target" }, class = "DRUID", combo = true, form = "cat",
        { daylight("combo.enabled", false), daylight("combo.enabled", true) }, FORMS },
    { name = "Daylight UI's points by place, a rogue", ids = { "player", "target" }, class = "ROGUE", combo = true, setup = below,
        { daylight("combo.enabled", false), daylight("combo.enabled", true) }, { anchor("player"), anchor("target") } },
    { name = "points a class has not", ids = { "target" }, class = "MAGE", combo = true, tab = "Combo points", setup = below,
        { anchor("target"), anchor("player") }, { key("cast.on", true), key("cast.on", false) } },

    -- Layout at the frame's own scale, whatever the window's.

    { name = "width by scale", ids = { "player", "target" }, { key("scale", 50), key("scale", 70), key("scale", 100), key("scale", 130) },
        { key("w", 109), key("w", 187), key("w", 400) } },

    -- A part taken off its frame while the page is open.

    { name = "cast on its own by icon", ids = { "player", "target" }, { key("cast.at", "free") },
        { key("cast.icon", true), key("cast.icon", false), key("cast.icon", true) } },
    { name = "power by cast on their own", ids = { "player", "target" }, { key("powerAt", "free"), key("powerAt", "inside") },
        { key("cast.at", "free"), key("cast.at", "below") } },

    -- Parts on their own, each at its own mover's scale.

    { name = "parts' scales by the frame's", ids = { "player", "target" },
        setup = function(w, id)
            w:key(id, "powerAt", "free")
            w:key(id, "cast.at", "free")
            if id == "player" then w:key(id, "swing.attach", false) end
        end,
        { scale("player", 0.7), scale("target", 1.3) },
        { part("power", 0.5), part("cast", 1.6), part("power", 1.6), part("cast", 0.5), scale("target", 0.7), scale("player", 1) } },
    { name = "the swing timer's scale by the frame's", ids = { "player" }, setup = function(w, id) w:key(id, "swing.attach", false) end,
        { scale("player", 0.7), scale("player", 1) }, { part("swing", 0.5), part("swing", 1.6) } },
    { name = "each hand's scale", ids = { "player" }, setup = hands, { scale("player", 0.7), scale("player", 1) },
        { part("swingMain", 0.5), part("swingOff", 1.6), part("swingRanged", 0.5) } },

    -- Daylight UI's General scale is a part of every live scale.

    { name = "width by General scale", ids = { "player", "target" }, setup = function(w, id) w:key(id, "auras.max" .. (id == "player" and "Buffs" or "Debuffs"), 40) end,
        { master(0.5), master(1), master(1.25) }, { key("w", 109), key("w", 306), scale("player", 1.05), scale("target", 0.8) } },
    { name = "parts by General scale", ids = { "player", "target" },
        setup = function(w, id)
            w:key(id, "powerAt", "free")
            w:key(id, "cast.at", "free")
            if id == "player" then w:key(id, "swing.attach", false) end
        end,
        { master(0.5), master(1.25) }, { part("cast", 1.05), part("power", 0.8), key("cast.icon", true) } },
    { name = "hands by General scale", ids = { "player" }, setup = hands, { master(0.5), master(1.25) },
        { part("swingMain", 1.05), part("swingOff", 0.8) } },

    -- Settings of Daylight UI's own, changed in its window while the page is open and its preview shown smaller.

    { name = "Daylight UI's looks by scale", ids = { "player", "target" },
        setup = function(w, id) w:key(id, "powerAt", "free") end, { scale("player", 1.8), scale("target", 1.8) },
        { daylight("colors.healStyle", "glow"), daylight("colors.healStyle", "flow"), daylight("colors.healStyle", "flat"),
            general("accent", "gradient"), general("glow", "neon"), daylight("colors.absorbStyle", "shield") } },

    -- A clear body with its auras far from it.

    { name = "opacity 0 by far auras", ids = { "player", "target" }, { key("opacity", 0), key("opacity", 100) },
        { key("auras.buffY", 60), key("auras.buffY", -60) } },
}

-- Each preview input with each class: what the Player page's Class field and both pages' buttons do.
-- The live player is one of that class.
U.CLASSES = { "DRUID", "SHAMAN", "MAGE", "PALADIN", "ROGUE", "WARRIOR", "WARLOCK", "PRIEST", "HUNTER" }

function U.inputs(class)
    local w = U.load({ class = class, combo = true })
    local WPv = w.ns.WorkspacePreview
    w.found, w.count = {}, 0
    local function check(id, words, still)
        w.count = w.count + 1
        local d = w:diff(id, nil, still)
        if #d > 0 then w.found[#w.found + 1] = { at = ("%s, %s: %s"):format(class, id, words), d = d } end
    end
    for _, id in ipairs({ "player", "target" }) do
        w:open(id)
        for _, pick in ipairs(id == "player" and { WPv.OWN, class } or { WPv.OWN }) do
            if id == "player" then w:pick(pick) end
            for _, h in ipairs(WPv.STATES) do
                w:health(h[1])
                check(id, pick .. ", " .. h[2])
            end
            for _, input in ipairs({ "Hit", "Heal" }) do
                w:strike(input)
                check(id, pick .. ", " .. input .. " as it lands", true)
                check(id, pick .. ", " .. input .. " after it")
            end
        end
    end
    return w
end

-- A picked class on a mage's page against a live player of that class, each in a world of its own.
-- Returns { [class] = differences }. accent: the General accent, with the aura borders and glow in it.
function U.picked(accent)
    local opts = { class = "MAGE", combo = true, before = function(w)
        w.DUI:Set("UnitFrames", "combo.anchor", "player")
        if not accent then return end
        w.DUI:Set("general", "accent", accent)
        w.DUI:Set("general", "accentSoftness", 0.3)
        for k, v in pairs({ ["auras.look"] = "daylight", ["auras.borderBuff"] = "plain", ["auras.glowPart"] = "neon",
            ["auras.glowColor"] = "accent" }) do w:key("player", k, v) end
    end }
    local w = U.load(opts)
    local I, drawn, out = w:open("player"), {}, {}
    for _, class in ipairs(U.CLASSES) do
        w:pick(class)
        w:diff("player")
        drawn[class] = P.Pieces(w:preview(I))
    end
    for _, class in ipairs(U.CLASSES) do
        opts.class = class
        w = U.load(opts)
        w:open("player")
        w:diff("player")
        out[class] = P.Match(P.Pieces(w:live("player")), drawn[class])
    end
    return out
end

-- Settings of Daylight UI's own that the cast bar and the swing timer read, each { scope, path, value }. The
-- picked class's sample spell gets a color of its own.
local function borrowed(ns, class)
    local spell = C_Spell.GetSpellName(ns.PlayerTiming.SAMPLES[class])
    return {
        { "UnitFrames", "casts.spellColors", { { name = spell, color = { 0.9, 0.2, 0.7 } } } },
        { "UnitFrames", "casts.spellColors", { { name = spell, color = { 0.1, 0.8, 0.3 } } } },
        { "UnitFrames", "casts.spellColors", {} },
        { "UnitFrames", "casts.channelTicks", true },
        { "general", "softness", 0.6 }, { "general", "brightness", 0.6 }, { "general", "accent", "gradient" },
        { "general", "accent", "classGradient" }, { "general", "font", "game" }, { "general", "textOutline", "" },
        { "general", "scale", 0.8 }, { "general", "motion", false },
    }
end

-- The Player page's tab on a mage's page with class picked, against a live player of that class, each in a world of its
-- own: after every value of every control, and after each of Daylight UI's settings they read.
-- p: { class, tab, setup, rested (only the controls setup wakes), daylight (those settings too), part (W:sweep's) }. Returns a world that holds what differs (W:report).
function U.pickedSweep(p)
    local function run(class, side)
        local w = U.load({ class = class })
        local seen = {}
        function w:diff()
            self.ns.Player.Fighting(true) -- Daylight UI's repaint reads the fight, and the fake game is in none
            self:settle()
            seen[#seen + 1] = P.Pieces(side(self))
            return {}
        end
        w:open("player", p.tab)
        local resting
        if p.rested then
            resting = {}
            for _, e in ipairs(w:controls()) do resting[e.section .. e.label] = off(e.c) or nil end
        end
        if p.setup then
            w:close()
            p.setup(w, "player")
            w:open("player", p.tab)
        end
        if class ~= p.class then w:pick(p.class) end
        local words = {}
        w.noted = words
        w:sweep("player", { part = p.part, only = function(e) return not resting or resting[e.section .. e.label] end })
        for _, s in ipairs(p.daylight and borrowed(w.ns, p.class) or {}) do
            w.DUI:Set(s[1], s[2], s[3])
            stub.RunTimers()
            w:diff()
            words[#words + 1] = ("Daylight UI's %s %s = %s"):format(s[1], s[2], type(s[3]) == "table" and "a list" or tostring(s[3]))
        end
        return seen, words
    end
    local drawn, at = run(p.class == "MAGE" and "PRIEST" or "MAGE", function(w) return w:preview(w.ns.Workspace.PreviewOf().instance()) end)
    local live = run(p.class, function(w) return w:live("player") end)
    local out = setmetatable({ found = {}, count = #live }, W)
    T.eq(#drawn, #live, "both worlds were swept alike")
    for i, a in ipairs(live) do
        local d = P.Match(a, drawn[i])
        if #d > 0 then out.found[#out.found + 1] = { at = ("%s: %s"):format(p.class, at[i] or i), d = d } end
    end
    return out
end

-- The combo points' pieces on side, their opacity over dim, what dims the whole row.
function U.pips(side, dim)
    local list = {}
    for _, p in ipairs(P.Pieces(side)) do
        if p.name:find("^combo%.") then
            for _, c in ipairs({ p.color or false, p.color2 or false }) do if c then c[4] = c[4] / dim end end
            list[#list + 1] = p
        end
    end
    return list
end

-- What the Combo points section draws of the points while no live row stands at the Target, against the
-- live row there under the same settings: { [state] = differences }. The section dims points that are off;
-- that dimming, and nothing else, is taken off before their opacity is compared.
function U.points()
    local out = {}
    local points = U.pips
    local function world(class, before)
        local w = U.load({ class = class, form = "cat", combo = true, before = before })
        w.DUI:Set("UnitFrames", "combo.size", 23)
        return w, w:open("target", "Combo points")
    end
    local w, I = world("DRUID")
    w:diff("target")
    local live = points(w:live("target"), 1)
    T.truthy(#live > 10, "the live points are drawn")
    local function check(words, off)
        w:diff("target")
        out[words] = P.Match(live, points(w:preview(I), off and w.ns.Workspace.OFF.alpha or 1))
    end
    check("a cat's, on the Target")
    w:shape("caster")
    check("out of cat form")
    w.DUI:Set("UnitFrames", "combo.anchor", "player")
    check("on the player frame")
    w.DUI:Set("UnitFrames", "combo.anchor", "free")
    check("on their own")
    w.DUI:Set("UnitFrames", "combo.enabled", false)
    check("off in Daylight UI", true)
    w:put("target", "Combo points", "PenUltimate UI combo points", false)
    check("off in PenUltimate UI", true)
    w, I = world("MAGE")
    check("a mage's")
    return out
end

-- Stores key of id's frame while Settings is closed, so its page is drawn with it when it opens.
function W:key(id, k, v)
    assert(not self.page, "parity: Settings is open; its own controls change it")
    assert(self:inst(id).Set(k, v) ~= false, "parity: " .. id .. " refused " .. k)
end

-- What the preview draws, as one string.
local function drawing(w, id)
    local t = {}
    for _, p in ipairs(P.Pieces(w:preview(w.ns.Workspace.PreviewOf().instance()))) do
        t[#t + 1] = ("%s %s %.1f %.1f"):format(p.kind, p.art or "", p.at[1], p.at[2])
    end
    table.sort(t)
    return table.concat(t, "\n")
end

-- Draws every pair of p on frame id in a world of its own and notes what differs. Returns the world.
function U.pair(p, id)
    local w = U.load({ class = p.class, form = p.form, combo = p.combo })
    w.found, w.count = {}, 0
    if p.setup then p.setup(w, id) end
    local function open() if not w.page or w.page.id ~= id or p.tab and w.page.tab ~= p.tab then w:open(id, p.tab) end end
    open()
    for i, a in ipairs(p[1]) do
        a[2](w, id)
        open()
        local seen = {}
        for _, b in ipairs(p[2]) do
            b[2](w, id)
            open()
            stub.RunTimers()
            w.count = w.count + 1
            local at = ("%s: %s: %s, %s"):format(id, p.name, a[1], b[1])
            local d = w:diff(id)
            if i <= (p.distinct or 0) then
                local art = drawing(w, id)
                if seen[art] then
                    d[#d + 1] = { name = "the choice", what = "draws as another", live = b[1], preview = seen[art] }
                end
                seen[art] = b[1]
            end
            if #d > 0 then w.found[#w.found + 1] = { at = at, d = d } end
        end
    end
    return w
end

-- == Tests ==

local function clean(w, what)
    local text, n = w:report(12)
    T.eq(n, 0, what .. ": " .. text)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

-- The sweeps of part as tests, on units in turn where given.
function U.register(part, units)
    for i, p in ipairs(U.SWEEPS) do
        if p.part == part then
            local what = ("%s %s%s"):format(p.id, table.concat(p.tabs, ", "), p.rested and ", " .. p.rested or "")
            T.test(("parity: every control of %s (%d)"):format(what, i), function()
                local effects = not units and Effects.New() or nil
                local w = U.sweep(p, units, effects)
                T.truthy(w.count > 2, "it swept something")
                T.eq(table.concat(w.missed, "; "), "", "a control was never reached")
                clean(w, what)
                if effects then
                    effects:save(p.rested)
                    T.eq(effects:dead(U.PICKERS), "", "a setting changes nothing on the frame")
                end
            end)
        end
    end
end

-- Each part-th of parts of the situations (effects.lua) as tests: every setting of one changes the frame.
function U.registerSituations(part, parts)
    for i, s in ipairs(Effects.SITUATIONS) do
        if i % parts == part % parts then
            T.test(("effects: %s, %s, %s (%d)"):format(s[2], s[3], s[1], i), function()
                local e = Effects.New()
                e:situation(U, s)
                T.eq(e:unseen(s), "", "a setting named is not on the page")
                e:save(s[1])
                T.eq(e:dead(), "", "a setting changes nothing on the frame")
            end)
        end
    end
end

-- Pairs from to to as tests.
function U.registerPairs(from, to)
    for i = from, math.min(to, #U.PAIRS) do
        local p = U.PAIRS[i]
        for _, id in ipairs(p.ids) do
            T.test(("parity: %s, %s (%d)"):format(p.name, id, i), function() clean(U.pair(p, id), p.name) end)
        end
    end
end
U.clean = clean

-- The setups U.pickedSweep takes.
U.SETUPS = { lanes = lanes, hands = hands, castAlone = castAlone, cue = function(w, id) w:key(id, "swing.stopCue", true) end }

U.World = W
return U
