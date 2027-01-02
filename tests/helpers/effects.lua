local stub, P, H, Client = require("stub"), require("parity"), require("pu_harness"), require("aura_client")

-- What each setting changes on the screen. A sweep (unit_parity.lua W:sweep) sets every control of a page to every value
-- and tells this file, which compares all that is drawn before and after, on the live frames and in the preview. A saved
-- value that changed counts for nothing. A control that changes nothing at rest is tried in each scene below, with each
-- of its values standing, until one shows a change.
--
-- E.New() -> { at = { [page / tab / section / label] = { live = where seen, preview = true } }, order }

local E = {}
E.__index = E

-- o: { scenes: the scenes in place of these, later: labels another test holds to a change }, or nil.
function E.New(o)
    return setmetatable({ at = {}, order = {}, scenes = o and o.scenes, later = o and o.later or {} }, E)
end

-- Whether a situation has the setting of a key of at.
local tried
local function situated(key)
    if not tried then
        tried = {}
        for _, s in ipairs(E.SITUATIONS) do for _, l in ipairs(s[4]) do tried[s[2] .. " / " .. s[3] .. " / " .. l] = true end end
    end
    local page, label = key:match("^(.- / .-) / .* / (.-)$")
    return tried[page .. " / " .. label] == true
end

-- The settings noted that changed nothing, one a line, "" for none. Left out: one that only picks what the rows below it set
-- (pickers, by label), one whose value brings a working row, and one a situation below tries.
function E:dead(pickers)
    local out = {}
    for _, key in ipairs(self.order) do
        local s = self.at[key]
        local label = key:match(" / ([^/]-)$")
        if not (s.live or s.opens or pickers and pickers[label] or self.later[label] or not self.situated and situated(key)) then
            out[#out + 1] = key .. (s.error and " (" .. s.error .. ")" or s.noise and " (not the same twice: " .. s.noise .. ")" or "")
        end
    end
    return table.concat(out, "\n")
end

-- Saves what was noted in the folder SETTINGS_EFFECTS names (tools/settings_effects.py): where it shows, the setting, the
-- situation and the scene.
function E:save(words)
    local path = os.getenv("SETTINGS_EFFECTS")
    if not path then return end
    local lines = {}
    for _, key in ipairs(self.order) do
        local s = self.at[key]
        lines[#lines + 1] = table.concat({ s.live and (s.preview and "both" or "frame") or s.preview and "preview" or s.opens and "opens"
            or self.later[key:match(" / ([^/]-)$")] and "apart" or "none", key, words or "",
            s.live or s.opens or "" }, "\t") .. "\n"
    end

    -- Several processes save at once, so each page has a file of its own.
    local f = assert(io.open(("%s/%s-%d.tsv"):format(path, tostring(lines):match("%x+$"), os.clock() * 1e6), "wb"))
    f:write(table.concat(lines))
    f:close()
end

local function text(w, side) return P.Signature(P.Pieces(side)) end

-- The seconds of each animation played since the scene began: how a setting of time shows.
local played = {}

local function seconds(g)
    local out = {}
    for _, a in ipairs(g.__anims or {}) do out[#out + 1] = ("%.3f+%.3f"):format(a:GetStartDelay(), a:GetDuration()) end
    return table.concat(out, ",")
end

-- == The scenes ==
--
-- Each plays one thing the game does to frame id and notes what is drawn on the way with snap(). back() is run after each.

-- Passes n frames of dt seconds.
local function frames(w, n, dt)
    for _ = 1, n do
        stub.Advance(dt)
        stub.RunTimers()
        for _, d in ipairs(H.OnUpdateFrames()) do
            if d.ours and d.frame:GetScript("OnUpdate") then stub.RunOnUpdate(d.frame, dt) end
        end
        local driver = w.DUI.Motion.Driver()
        if driver and driver:GetScript("OnUpdate") then stub.RunOnUpdate(driver, dt) end
    end
end

local function cast(w, id) return stub.units[id].cast end

local function lasting(seconds)
    local d = C_DurationUtil.CreateDuration()
    d:SetTimeFromStart(GetTime(), seconds)
    return d
end

local function start(w, id, o)
    local d = lasting(1.5)
    local was = cast(w, id) or {}
    stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Cast-" .. id)
    local c = { name = was.name or "Frostbolt", texture = was.texture or 135846, spellID = was.spellID or 116, duration = d,
        notInterruptible = o and o.ni }
    stub.units[id].cast = c
    stub.FireEvent("UNIT_SPELLCAST_START", id, "Scene-" .. id, c.spellID)
    return c
end

local function heals(u)
    u.incoming, u.incomingMine, u.absorbs, u.healAbsorbs = 1500, 700, 6000, 1000
end
local function told(id)
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER" }) do
        stub.FireEvent(e, id, stub.units[id].powerToken)
    end
    stub.RunTimers()
end

local function health(w, id, v, more)
    local u = stub.units[id]
    u.pct, u.health = v, math.floor(u.maxHealth * v / 100 + 0.5)
    for k, x in pairs(more or {}) do u[k] = x end
    told(id)
end

E.SCENES = {
    { "heals and shields", function(w, id, snap)
        heals(stub.units[id])
        told(id)
        w:tick(3)
        snap()
        stub.units[id].incoming, stub.units[id].incomingMine = 0, 0
        told(id)
        w:tick(3)
        snap()
    end },
    { "a hit, then a heal", function(w, id, snap)
        for _, v in ipairs({ 30, 80 }) do
            health(w, id, v)
            stub.FireEvent("UNIT_COMBAT", id, v == 30 and "WOUND" or "HEAL", v == 30 and "CRITICAL" or "", 4000, 1)
            for _ = 1, 6 do
                frames(w, 1, 0.06)
                snap()
            end
            frames(w, 10, 0.1)
            snap()
        end
    end },
    { "full and empty", function(w, id, snap)
        local u = stub.units[id]
        for _, v in ipairs({ 100, 1 }) do
            health(w, id, v, { power = v == 100 and u.maxPower or 0, mana = v == 100 and u.maxMana or 0 })
            w:tick(3)
            snap()
        end
    end },
    { "a cast from its start", function(w, id, snap)
        start(w, id)
        for _ = 1, 4 do frames(w, 1, 0.05) snap() end
        frames(w, 6, 0.1)
        snap()
    end },
    { "a cast nobody can interrupt", function(w, id, snap)
        start(w, id, { ni = true })
        frames(w, 4, 0.1)
        snap()
    end },
    { "a channel", function(w, id, snap)
        stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Cast-" .. id)
        stub.units[id].cast = nil
        if w.touched ~= "Channel ticks" then w.DUI:Set("UnitFrames", "casts.channelTicks", true) end
        stub.units[id].channel = { name = "Arcane Missiles", texture = 136096, duration = lasting(3), spellID = 5143 }
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", id, "Scene-c", 5143)
        frames(w, 4, 0.1)
        snap()
        stub.units[id].channel = nil
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", id, "Scene-c", 5143)
        if w.touched ~= "Channel ticks" then w.DUI:Set("UnitFrames", "casts.channelTicks", false) end
    end },
    { "a cast interrupted", function(w, id, snap)
        local c = start(w, id)
        frames(w, 4, 0.1)
        stub.units[id].cast = nil
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", id, "Scene-" .. id, c.spellID, "Player-1-0000TEST")
        stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Scene-" .. id, c.spellID)
        for _ = 1, 8 do frames(w, 1, 0.08) snap() end
    end },
    { "a cast interrupted by nobody known", function(w, id, snap)
        local c = start(w, id)
        frames(w, 4, 0.1)
        stub.units[id].cast = nil
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", id, "Scene-" .. id, c.spellID)
        stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Scene-" .. id, c.spellID)
        for _ = 1, 8 do frames(w, 1, 0.08) snap() end
    end },
    { "an aura comes up", function(w, id, snap)
        local I = w:inst(id)
        local S = id == "player" and w.ns.PlayerAuras.Set() or w.ns.PlayerAuras.For(I.key, id, I.description.auraRules).Set()
        for _, kind in ipairs({ "buff", "debuff" }) do
            for btn in pairs(S and S[kind] and S[kind].buttons or {}) do
                if rawget(btn, "__shown") then
                    stub.AuraVisible(btn, false)
                    stub.AuraVisible(btn, true)
                end
            end
        end
        snap()
    end },
    { "no combo points, and all of them", function(w, id, snap)
        local was = stub.comboPoints
        for _, n in ipairs({ 0, 1, 5 }) do
            stub.comboPoints = n
            stub.FireEvent("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
            stub.FireEvent("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
            w:tick(2)
            snap()
        end
        stub.comboPoints = was
        stub.FireEvent("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
        stub.FireEvent("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
    end },
    { "close to pulling", function(w, id, snap)
        local was = w.state.hp
        for _, hp in ipairs({ 100, 40 }) do
            w.state.hp = hp
            w:sync()
            w:tick(2)
            snap()
        end
        w.state.hp = was
    end },
    { "the power at its ends, out of a fight", function(w, id, snap)
        local F, u = w.DUI.Fade, stub.units[id]
        local all, target = F.showAll, stub.units.target
        F.showAll, stub.combat = nil, false
        if id ~= "target" then stub.units.target = nil end
        for _, v in ipairs({ 0, u.maxPower }) do
            health(w, id, 60, { power = v })
            for _ = 1, 3 do
                w:tick(1)
                stub.Advance(10)
            end
            w:tick(2)
            snap()
        end
        F.showAll, stub.units.target = all, target
    end },
    { "a cast finished", function(w, id, snap)
        local c = start(w, id)
        frames(w, 15, 0.1)
        stub.units[id].cast = nil
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", id, "Scene-" .. id, c.spellID)
        stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Scene-" .. id, c.spellID)
        for _ = 1, 8 do frames(w, 1, 0.08) snap() end
    end },
    { "an instant cast", function(w, id, snap)
        stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Cast-" .. id)
        stub.units[id].cast = nil
        local read, left = C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration
        C_Spell.GetSpellCooldown = function() return { isActive = true, isOnGCD = true, isEnabled = true } end
        C_Spell.GetSpellCooldownDuration = function() return lasting(1.5) end
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", id, "Scene-i", 1953)
        stub.FireEvent("SPELL_UPDATE_COOLDOWN")
        for _ = 1, 4 do frames(w, 1, 0.1) snap() end
        C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration = read, left
    end },
    { "out of a fight, and back in one", function(w, id, snap)
        local F = w.DUI.Fade
        local all, over = F.showAll, F.Over
        local target = stub.units.target
        F.showAll = nil
        for _, fight in ipairs({ false, true }) do
            for _, mouse in ipairs({ false, true }) do
                for _, with in ipairs({ "none", "friend", "foe" }) do
                    stub.combat = fight
                    F.Over = function() return mouse end
                    stub.units.target = with ~= "none" and target or nil
                    if stub.units.target then target.attackable = with == "foe" end
                    for _, hp in ipairs({ 50, 100 }) do
                        if stub.units[id] then health(w, id, hp, { power = hp == 100 and stub.units[id].maxPower or 0 }) end
                        for _, late in ipairs({ 2, 60 }) do
                            local goals = {}
                            for key, e in pairs(w.areas) do
                                if tostring(key):find(w.id or id) then
                                    e.readKept, e.lastNear, e.fought, e.peace = nil, GetTime() - late, nil, nil
                                    local ok, g = pcall(F.Goal, e, GetTime())
                                    goals[#goals + 1] = key .. "=" .. tostring(ok and g)
                                end
                            end
                            table.sort(goals)
                            snap(table.concat(goals, " "))
                        end
                    end
                end
            end
        end
        stub.combat, F.showAll, F.Over, stub.units.target = false, all, over, target
    end },
    { "into a fight and out of it", function(w, id, snap)
        local was = _G.UnitAffectingCombat
        for _, fight in ipairs({ false, true, false }) do
            _G.UnitAffectingCombat = function() return fight end
            stub.combat = fight
            w.ns.Player.Fighting(fight)
            stub.FireEvent("UNIT_FLAGS", id)
            snap()
            for _ = 1, 5 do frames(w, 1, 0.04) snap() end
            frames(w, 40, 0.1)
            snap()
        end
        _G.UnitAffectingCombat = was
    end },
    { "a spell that costs mana, and the wait after it", function(w, id, snap)
        local u = stub.units[id]
        stub.FireEvent("UNIT_SPELLCAST_STOP", id, "Cast-" .. id)
        u.cast = nil
        local spell = w.ns.PlayerTiming.SAMPLES.MAGE
        u.power, u.mana = math.max(0, u.power - 50), math.max(0, (u.mana or 0) - 50)
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", id, "Scene-m", spell)
        told(id)
        for i = 1, 24 do
            frames(w, 1, 0.5)
            if i > 10 and i % 4 == 0 then
                u.power, u.mana = u.power + 30, u.mana + 30
                told(id)
            end
            snap()
        end
    end },
    { "a flight path", function(w, id, snap)
        local F = w.DUI.Fade
        local all = F.showAll
        F.showAll, stub.taxi, stub.combat = nil, true, false
        F.CheckFlight()
        w:tick(3)
        snap()
        F.showAll, stub.taxi = all, nil
        F.CheckFlight()
    end },
    { "the target far off", function(w, id, snap)
        local unit, spell = _G.UnitInRange, C_Spell.IsSpellInRange
        for _, foe in ipairs({ true, false }) do
            stub.units.target.attackable, stub.units.target.reaction = foe, foe and 2 or 6
            for _, near in ipairs({ true, false }) do
                local asked = {}
                _G.UnitInRange = function() return near, true end
                C_Spell.IsSpellInRange = function(s) asked[tostring(s)] = true return near end
                w:tick(3)
                frames(w, 4, 0.3)
                local names = {}
                for k in pairs(asked) do names[#names + 1] = k end
                table.sort(names)
                snap(table.concat(names, " ") .. text(w, w:live(id)))
            end
        end
        _G.UnitInRange, C_Spell.IsSpellInRange = unit, spell
    end },
    { "a long name", function(w, id, snap)
        stub.units[id].name = "Archmage Thalorien Dawnseeker the Everburning"
        stub.FireEvent("UNIT_NAME_UPDATE", id)
        w:tick(2)
        snap()
    end },
    { "many auras", function(w, id, snap)
        local list = {}
        for i = 1, 60 do
            local bad = i > 30
            list[i] = { id = i, icon = 135932 + i, left = i % 4 ~= 0 and 20 or 0, dur = i % 4 ~= 0 and 60 or 0, spellId = 1000 + i,
                count = i % 3, harmful = bad, mine = i % 2 == 0, dispel = bad and "Magic" or nil }
        end
        Client.Update({ [id] = { auras = list, canAssist = id == "player" } })
        w:tick(2)
        snap()
    end },
    { "the mouse on an aura", function(w, id, snap)
        local I = w:inst(id)
        local S = id == "player" and w.ns.PlayerAuras.Set() or w.ns.PlayerAuras.For(I.key, id, I.description.auraRules).Set()
        local out = {}
        for _, kind in ipairs({ "buff", "debuff" }) do
            for btn in pairs(S and S[kind] and S[kind].buttons or {}) do
                out[#out + 1] = kind .. tostring(btn.IsMouseEnabled and btn:IsMouseEnabled()) .. tostring(btn.__tooltip)
            end
        end
        snap(table.concat(out, " "))
    end },
}

-- Everything as the sweep has it.
local function back(w)
    stub.combat = false
    for _, id in ipairs({ "player", "target" }) do stub.units[id].channel = nil end
    w:sync()
    w.ns.Player.Fighting(true)
    for _, id in ipairs({ "player", "target" }) do stub.FireEvent("UNIT_NAME_UPDATE", id) end
    frames(w, 30, 0.2)
    w:start()
    w:settle()
end

E.Back = back

local function play(w, id, scene)
    local out = {}
    stub.timeTimers, stub.timeAnimations, played = true, true, {}
    local ok, err = pcall(scene[2], w, id, function(x) out[#out + 1] = x or text(w, w:live(id)) end)
    stub.timeTimers, stub.timeAnimations = nil, nil
    table.sort(played)
    out[#out + 1] = table.concat(played, " ")
    back(w)
    if not ok then return nil, err end
    return table.concat(out, "\n==\n")
end

-- The scenes in the order they are tried for the setting of key: its page's likely ones first.
local FIRST = {
    Visibility = { "out of a fight, and back in one", "the power at its ends, out of a fight", "a flight path", "the target far off" },
    Layout = { "many auras" },
    Content = { "a long name", "full and empty", "many auras", "the mouse on an aura" },
    ["Cast bar"] = { "a cast interrupted", "a channel", "a cast nobody can interrupt", "a cast finished", "an instant cast" },
    ["Combo points"] = { "no combo points, and all of them" },
    Appearance = { "a hit, then a heal", "heals and shields", "full and empty", "into a fight and out of it", "an aura comes up", "a cast interrupted" },
}
local orders = {}
local function scenes(key)
    local tab = key:match("^.- / (.-) / ")
    if not orders[tab] then
        local out, at = {}, {}
        for i, name in ipairs(FIRST[tab] or {}) do at[name] = i end
        for i, s in ipairs(E.SCENES) do out[i] = { s, at[s[1]] or 100 + i } end
        table.sort(out, function(a, b) return a[2] < b[2] end)
        for i, x in ipairs(out) do out[i] = x[1] end
        orders[tab] = out
    end
    return orders[tab]
end

-- == The watch ==

-- The client tells that a font was taken; the stub does not, and the addon then falls back to the game's own.
function E.Game()
    local set = stub.Widget.SetFont
    function stub.Widget.SetFont(...)
        set(...)
        return true
    end
    table.insert(stub.onReset, function() stub.Widget.SetFont = set end)
    local make = stub.Widget.CreateAnimationGroup
    function stub.Widget.CreateAnimationGroup(...)
        local g = make(...)
        local go = g.Play
        function g:Play(...)
            if stub.timeAnimations then played[#played + 1] = seconds(self) end
            return go(self, ...)
        end
        return g
    end
    table.insert(stub.onReset, function() stub.Widget.CreateAnimationGroup = make end)
end

-- Control x came on the page, or to life, with a value of e. That alone draws nothing, so it is noted apart.
function E:opens(where, e, x)
    local s, by = self.at[where .. e.section .. " / " .. e.label], self.at[where .. x.section .. " / " .. x.label]
    if s and by and by.live and not s.live then s.opens = x.label end
end

-- The control e of the open page is about to be swept. Returns what to call once each value is drawn, and what to call
-- once all are, before e goes back.
function E:watch(w, where, e, values)
    local o = e.c.o
    if not o.choices and type(o.min) == "number" and type(o.max) == "number" then
        local step = o.step or 1
        local v = o.min + math.max(1, math.floor((o.max - o.min) * 0.1 / step + 0.5)) * step
        values[#values + 1] = { v, tostring(v) }
    end
    local key = where .. e.section .. " / " .. e.label
    local s = self.at[key]
    if not s then
        s = { tries = 0 }
        self.at[key] = s
        self.order[#self.order + 1] = key
    end
    local id = w.page.id
    w:diff(id)
    local live, preview = P.Signature(w.sides.live), P.Signature(w.sides.preview)
    return function(v)
        s.tries = s.tries + 1
        if P.Signature(w.sides.live) ~= live then s.live = "at rest" end
        if P.Signature(w.sides.preview) ~= preview then s.preview = true end
    end, function(set, reset)
        if s.live or not self.situated and situated(key) then return end
        local unit = w.token or id
        for _, scene in ipairs(self.scenes or scenes(key)) do
            reset()
            local first, err = play(w, unit, scene)
            local again = first and play(w, unit, scene)
            if not first then
                s.error = scene[1] .. ": " .. tostring(err)
            elseif first ~= again then
                s.noise = (s.noise and s.noise .. ", " or "") .. scene[1]
            else
                for i = 1, #values do
                    set(values[i])
                    if play(w, unit, scene) ~= first then s.live = scene[1] break end
                end
            end
            if s.live then return end
        end
    end
end

-- == The situations ==
--
-- What the Player's and the Target's pages do not show as they ship: { words, page, tab, labels, setup(w, id), world,
-- after(w) }. Those of the swing timer are Forever's: retail has none. Each of the labels is tried with the situation standing.

local function store(list)
    return function(w, id) for k, v in pairs(list) do w:key(id, k, v) end end
end
local MANY = store({ ["auras.maxBuffs"] = 40, ["auras.maxDebuffs"] = 40, ["auras.buffPerRow"] = 3, ["auras.debuffPerRow"] = 3 })
local PIECES = store({ ["t1.show"] = true, ["t1.kind"] = "health", ["t1.kind2"] = "power", showPowerText = true, powerFormat = "percent" })
local function theirs(list)
    return function(w) for k, v in pairs(list) do w.DUI:Set("UnitFrames", k, v) end end
end
local function wait(mode, ends)
    return function(w, id)
        w:key(id, "powerAt", "free")
        w:key(id, "powerOwnFade", true)
        local P = id == "player" and w.ns.Player or w.ns.Player.Target
        P.SetFade("powerFade", "mode", mode)
        P.SetFade("powerFade", "target", false)
        if ends then for _, at in ipairs({ "empty", "full" }) do P.SetFade("powerFade", at, true) end end
    end
end
local function calm(w, id)
    local P = id == "player" and w.ns.Player or w.ns.Player.Target
    P.SetFade("fade", "mode", "combat")
    P.SetFade("fade", "target", false)
end
local function ranked(rank) return function(w) w:unit({ type = "npc", reaction = "hostile", rank = rank }) end end
local function person(w) w:unit({ type = "player" }) end

local function oneWeapon(w)
    local both = w.swings
    function w:swings()
        both(self)
        stub.swing.speeds = { 2.6, 0, 0 }
        _G.UnitRangedDamage = function() return 0 end
        stub.FireEvent("WEAPON_SLOT_CHANGED")
    end
end
local function healer(w)
    local P = w.ns.Player
    local known, name = P.SpellKnown, P.SpellName
    P.SpellKnown = function() return true end
    P.SpellName = function(id) return "Spell " .. id end
    w.DUI:Set("UnitFrames", "range.enabled", true)
    if C_SpellBook then C_SpellBook.IsSpellKnown = function() return true end end
end
local function drawn(id, art)
    return function(w) w.ns.Portrait.Pick(id, id == "player" and w.ns.Player or w.ns.Player.Target, art) end
end

local FIGURE = { "Figure opacity", "Figure tint", "Figure size (%)", "Figure X", "Figure Y" }
local GHOST = { "Power ghost color", "Power ghost opacity" }
local HEALS = { "Your heals", "Your heals opacity", "Heal absorbs", "Heal absorbs opacity" }
local HEALED = theirs({ ["colors.ownHealPaint"] = "custom", ["colors.healAbsorbs"] = true })
local AURA_ROWS = { "Buffs per row", "Buff rows", "Debuffs per row", "Debuff rows" }
local TEXTS = { "Power percent sign", "Between", "Health format", "Power format" }
local POWER_FADE = { "Fade power bar when empty", "Fade power bar when full" }
local DIVIDER = { "Rail divider", "Rail divider color", "Rail divider opacity" }
-- A source's Custom color starts as the color already drawn, so picking it shows once the custom color is another.
local PICKED = { 0.1, 0.9, 0.3 }
local OWN_COLORS = store({ ["identity.kind"] = "underline", ["identity.custom"] = PICKED, ["tone.alpha"] = 0.5, ["tone.custom"] = PICKED, ["power.tone.custom"] = PICKED, ["rail.border.color"] = PICKED })
local SOURCES = { "Class line color", "Dots color", "Power dots color", "Rail border color" }

E.SITUATIONS = {
    { "many auras", "player", "Layout", AURA_ROWS, MANY },
    { "many auras", "target", "Layout", AURA_ROWS, MANY },
    { "texts of health and power", "player", "Content", TEXTS, PIECES },
    { "texts of health and power", "target", "Content", TEXTS, PIECES },
    { "a druid in cat form", "player", "Content", { "Druid mana in forms" }, nil, { class = "DRUID", form = "cat" } },
    { "mana regeneration on", "player", "Content", { "Keep ticking" }, store({ regenSweep = "on" }) },
    { "the power bar fades", "player", "Visibility", POWER_FADE, wait("combat") },
    { "the power bar fades", "target", "Visibility", POWER_FADE, wait("combat") },
    { "the power bar fades at its ends", "player", "Visibility", { "Power bar has its own fade" }, wait("never", true) },
    { "the power bar fades at its ends", "target", "Visibility", { "Power bar has its own fade" }, wait("never", true) },
    { "the frame fades out of a fight", "target", "Visibility", { "Only at full health", "Only at full mana" }, calm },
    { "instant casts on", "player", "Cast bar", { "Show instant casts", "Instant cast direction" }, store({ ["cast.instant"] = true }) },
    { "a warrior's swings", "player", "Swing timer", { "Queued attack color", "Queued attack", "Cleave", "Cleave in its own color" }, nil,
        { class = "WARRIOR" } },
    { "a hunter's shots", "player", "Swing timer", { "Auto Shot stop cue" }, nil, { class = "HUNTER" } },
    { "your heals and heal absorbs on", "player", "Appearance", HEALS, HEALED },
    { "your heals and heal absorbs on", "target", "Appearance", HEALS, HEALED },
    { "a rail divider", "player", "Appearance", DIVIDER, store({ ["rail.divider.size"] = 3 }) },
    { "a rail divider", "target", "Appearance", DIVIDER, store({ ["rail.divider.size"] = 3 }) },
    { "a rare", "target", "Appearance", { "Rare color" }, nil, nil, ranked("rare") },
    { "a rare elite", "target", "Appearance", { "Rare elite color" }, nil, nil, ranked("rareelite") },
    { "a boss", "target", "Appearance", { "Boss color" }, nil, nil, ranked("worldboss") },
    { "a player drawn as a figure", "target", "Appearance", FIGURE, drawn("target", "breakout"), nil, person },
    { "drawn as a figure", "player", "Appearance", FIGURE, drawn("player", "breakout") },
    { "power ghosts on", "player", "Appearance", GHOST, theirs({ ["colors.ghost"] = "both" }) },
    { "power ghosts on", "target", "Appearance", GHOST, theirs({ ["colors.ghost"] = "both" }) },
    { "one weapon", "player", "Swing timer", { "One weapon" }, oneWeapon },
    { "a healer with a friend", "target", "Visibility", { "Friendly range spell" }, healer, { class = "PRIEST" } },
    { "custom colors of their own", "player", "Appearance", SOURCES, OWN_COLORS },
    { "custom colors of their own", "target", "Appearance", SOURCES, OWN_COLORS },
    { "a player, the rail off", "target", "Content", { "Show class label" }, store({ ["rail.on"] = false }), nil, person },
}

if os.getenv("PENULTIMATEUI_GAME") == "retail" then
    for i = #E.SITUATIONS, 1, -1 do if E.SITUATIONS[i][3] == "Swing timer" then table.remove(E.SITUATIONS, i) end end
end

-- The settings of situation s the page did not show, one a line, "" for none.
function E:unseen(s)
    local seen, out = {}, {}
    for _, key in ipairs(self.order) do seen[key:match(".* / (.-)$")] = true end
    for _, l in ipairs(s[4]) do if not seen[l] then out[#out + 1] = l end end
    return table.concat(out, "\n")
end

-- Tries situation s and notes what its labels do.
function E:situation(U, s)
    local id, tab, setup, world, after = s[2], s[3], s[5], s[6] or {}, s[7]
    local want = {}
    for _, l in ipairs(s[4]) do want[l] = true end
    local w = U.load({ class = world.class, form = world.form, combo = world.combo, game = E.Game })
    w.effects, self.situated = self, true
    if setup then setup(w, id) end
    w:open(id, tab)
    if after then after(w) end
    w:sweep(id, { only = function(e) return want[e.label] == true end })
end

return E
