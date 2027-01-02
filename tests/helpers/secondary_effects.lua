local stub, P, H, U = require("stub"), require("parity"), require("pu_harness"), require("unit_parity")
local Effects = require("effects")

-- What each setting changes on the pages of the target of target, the focus and its target, the pet, the bosses and the
-- PvP frames (effects.lua): the live frame, drawn on a unit that shows every part, before and after each value.

local S = {}
local T = rawget(_G, "T")

local W = setmetatable({}, { __index = U.World })
W.__index = W

local function mage(o)
    local u = { name = "Frostweaver", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300, maxMana = 500,
        power = 300, maxPower = 500, powerType = 0, powerToken = "MANA", level = 60, reaction = 5, guid = "Player-1-0000MAGE",
        incoming = 150, incomingMine = 70, absorbs = 120, healAbsorbs = 60, raidTarget = 4, leader = true, pvp = true, faction = "Alliance" }
    for k, v in pairs(o or {}) do u[k] = v end
    return u
end

-- { the unit, its table, the frame's instance(ns), its world's game }.
S.PAGES = {
    targettarget = { "targettarget", mage(), function(ns) return ns.Player.TargetTarget end },
    focus = { "focus", mage({ reaction = 2, attackable = true, threatList = { player = { status = 3, scaled = 100, raw = 100, value = 1 } } }), function(ns) return ns.Player.Focus end },
    focustarget = { "focustarget", mage(), function(ns) return ns.Player.FocusTarget end },
    pet = { "pet", mage({ name = "Duskfang", isPlayer = false, class = nil, power = 45, maxPower = 100, powerType = 2, powerToken = "FOCUS", happiness = 3 }),
        function(ns) return ns.Player.Pet end },
    boss = { "boss1", mage({ isPlayer = false, class = nil, classification = "worldboss", level = -1, reaction = 2, attackable = true }), function(ns)
        local one
        ns.Boss.Each(function(x, i) if i == 1 then one = x end end)
        return one
    end },
    arena = { "arena1", mage({ enemy = true, reaction = 2 }), function(ns)
        local one
        ns.Carriers.Each(function(x, i) if i == 1 then one = x end end)
        return one
    end },
}

-- The next of a stack, drawn with the first where the stack is set.
S.SECOND = { boss = "boss2", arena = "arena2" }

function S.load(id)
    local page = S.PAGES[id]
    local w = U.load({ alone = true, class = id == "pet" and "HUNTER" or nil, game = function()
        local u = {}
        for k, v in pairs(page[2]) do u[k] = v end
        stub.units[page[1]] = u
        if id == "focustarget" then stub.units.focus = mage() end
        if S.SECOND[id] then stub.units[S.SECOND[id]] = mage(page[2]) end
        if id == "pet" then
            _G.HasPetUI = function() return true, true end
            _G.C_PetInfo = setmetatable({ GetPetHappiness = function() return S.mood or 3, 125, 0 end }, { __index = _G.C_PetInfo })
        end
        if id ~= "targettarget" then stub.units.target = mage({ reaction = 2, attackable = true }) end
        Effects.Game()
    end })
    setmetatable(w, W)
    w.id = id
    w.token = page[1]
    w.ns.Daylight.SetOwn(id .. ".enabled", true)
    stub.RunTimers()
    stub.UnitWatch()
    if id == "arena" then for i = 1, 2 do stub.FireEvent("ARENA_OPPONENT_UPDATE", "arena" .. i, "seen") end end
    stub.RunTimers()
    w.one = assert(page[3](w.ns), id .. ": no frame")
    if w.one.cast then w.one.Set("castBurst.rate", 0) end     -- its drawing follows the clock
    w.DUI.Threat.Shared = function() return true end
    w.DUI.Interrupt.Ready = function() return false end     -- on cooldown, so that Interrupt colors shows
    w:sync()
    w:cast()
    return w
end

function W:inst() return self.one end
function W:live() return self:seen() end
function W:tick(n) self:frames(n or 1) end

-- The unit as the world has it, told to the frame.
function W:sync()
    local u = {}
    for k, v in pairs(S.PAGES[self.id][2]) do u[k] = v end
    stub.units[self.token] = u
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED",
        "UNIT_DISPLAYPOWER", "UNIT_POWER_FREQUENT", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_THREAT_LIST_UPDATE" }) do
        stub.FireEvent(e, self.token, u.powerToken)
    end
    self:frames(2)
end
function W:start() self:cast() end
-- The bar stands unfolded before a scene begins.
function W:settle()
    self:cast()
    self:frames(2)
end

-- A cast the unit holds from now on, where its frame has a bar.
function W:cast()
    if not self.one.cast then return end
    stub.FireEvent("UNIT_SPELLCAST_STOP", self.token, "Cast-" .. self.token)
    local d = C_DurationUtil.CreateDuration()
    d:SetTimeFromStart(GetTime() - 1, 3)
    stub.units[self.token].cast = { name = "Frostbolt", texture = 135846, spellID = 116, duration = d }
    stub.FireEvent("UNIT_SPELLCAST_START", self.token, "Cast-" .. self.token, 116)
end

function W:queue() end

-- The frame's side for the comparer: all it draws, by name. The General tab also sets where the frame stands, so there it is
-- measured from the screen, with the next of its stack.
function W:seen()
    local I = self.one
    local f = I.Frame()
    local side = { root = f.frame, frames = { f.frame }, from = {}, skip = {}, unit = P.Screen(), names = { frame = f, cast = I.cast and I.cast.bar,
        castHolder = I.cast and I.cast.holder } }
    if I.cast and I.cast.holder then side.frames[2] = I.cast.holder end
    if self.page and self.page.tab == "General" then
        side.root = UIParent
        local all = self.id == "boss" and self.ns.Boss or self.id == "arena" and self.ns.Carriers
        if all then all.Each(function(x, i) if i == 2 and x.Frame() then side.frames[#side.frames + 1] = x.Frame().frame end end) end
    end
    return side
end

function W:frames(n)
    for _ = 1, n do
        stub.RunTimers()
        for _, d in ipairs(H.OnUpdateFrames()) do
            if d.ours and d.frame:GetScript("OnUpdate") then stub.RunOnUpdate(d.frame, 0.5) end
        end
    end
    stub.RunTimers()
end

-- As U.World's, the live frame alone: nothing is said to differ.
function W:diff()
    self:cast()
    self:frames(2)
    local live = P.Pieces(self:seen())
    self.sides = { live = live, preview = live }
    return {}
end

-- == The scenes ==

-- Those of effects.lua that happen to these frames, and the player closing in on the unit's threat.
local WANTED = {}
for _, name in ipairs({ "a hit, then a heal", "full and empty", "heals and shields", "a cast interrupted", "a cast interrupted by nobody known",
    "a cast nobody can interrupt", "a channel", "a cast finished", "a cast from its start", "an instant cast", "out of a fight, and back in one" }) do
    WANTED[name] = true
end
S.SCENES = {}
for _, scene in ipairs(Effects.SCENES) do if WANTED[scene[1]] then S.SCENES[#S.SCENES + 1] = scene end end
S.SCENES[#S.SCENES + 1] = { "close to pulling", function(w, id, snap)
    local u = stub.units[id]
    local was = u.threatList
    for _, t in ipairs({ { status = 1, scaled = 90, raw = 90, value = 1 }, { status = 3, scaled = 100, raw = 100, value = 1 } }) do
        u.threatList = { player = t }
        stub.FireEvent("UNIT_THREAT_LIST_UPDATE", id)
        stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
        w:frames(2)
        snap()
    end
    u.threatList = was
end }
S.SCENES[#S.SCENES + 1] = { "an unhappy pet, and a content one", function(w, id, snap)
    for mood = 1, 2 do
        S.mood = mood
        stub.FireEvent("UNIT_HAPPINESS", id)
        w:frames(2)
        snap()
    end
    S.mood = nil
    stub.FireEvent("UNIT_HAPPINESS", id)
end }
S.SCENES[#S.SCENES + 1] = { "the boss is the target", function(w, id, snap)
    local was = stub.units.target
    stub.units.target = stub.units[id]
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    w:frames(2)
    snap()
    stub.units.target = was
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    w:frames(2)
end }

-- == The tests ==

-- One test a page: every setting of the tabs named (all when nil) changes what the frame draws. part: { n, of }, a share of each
-- tab's controls.
function S.register(id, tabs, part)
    if not S.HAS(id) then
        return T.test("effects: this game has no " .. id .. " frame of ours", function()
            local _, ns = stub.LoadPlugin({ module = true })
            T.truthy(id == "boss" and ns.Player.Boss == nil or id == "arena" and ns.Carriers.STAYS)
        end)
    end
    local words = (tabs and ", " .. table.concat(tabs, ", ") or "") .. (part and (" (%d of %d)"):format(part[1], part[2]) or "")
    T.test("effects: every setting of " .. id .. words .. " changes the frame", function()
        local w = S.load(id)
        local effects = Effects.New({ scenes = S.SCENES })
        w.effects, effects.situated = effects, true
        T.truthy(w.one.Frame().frame:IsVisible(), "the frame is shown")
        w.ns.Workspace.Open(id)
        local want = {}
        for _, name in ipairs(tabs or {}) do want[name] = true end
        for _, b in ipairs(T.sections(w.ns.Workspace.Window())) do
            local tab = b.text:GetText()
            if not tabs or want[tab] then
                want[tab] = nil
                w:open(id, tab)
                w:sweep(id, { part = part })
            end
        end
        T.eq(next(want), nil, "every tab named is on the page")
        T.truthy(#effects.order > 0, "it tried something")
        effects:save()
        T.eq(effects:dead(), "", "a setting changes nothing on the frame")
    end)
end

-- Whether the game tested has the page: only retail has bosses, only Forever PvP frames of ours.
function S.HAS(id)
    local retail = os.getenv("PENULTIMATEUI_GAME") == "retail"
    return id == "boss" and retail or id == "arena" and not retail or id ~= "boss" and id ~= "arena"
end

return S
