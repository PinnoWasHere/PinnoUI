local stub, H = require("stub"), require("pu_harness")

-- What the game does while a setting of a page is tried (page_effects.lua): { words, play(w, snap) }. Each ends as it began.

local S = {}

-- The game answers with the experience, level and reputation that the scenes change.
function S.game()
    S.xp, S.level, S.rep = 400, 42, 1200
    _G.UnitXP, _G.UnitXPMax, _G.GetXPExhaustion = function() return S.xp end, function() return 1000 end, function() return 300 end
    _G.C_Reputation = setmetatable({ GetWatchedFactionData = function()
        return { factionID = 69, name = "Darnassus", reaction = 5, currentReactionThreshold = 0, nextReactionThreshold = 6000, currentStanding = S.rep }
    end }, { __index = _G.C_Reputation })
    _G.UnitLevel = function(u) return u == "player" and S.level or stub.units[u] and stub.units[u].level or 0 end
end

local function frames(n, dt)
    for _ = 1, n do
        stub.Advance(dt)
        for _, d in ipairs(H.OnUpdateFrames()) do stub.RunOnUpdate(d.frame, dt) end
        stub.RunTimers()
    end
end
S.frames = frames

local function lasting(seconds)
    local d = C_DurationUtil.CreateDuration()
    d:SetTimeFromStart(GetTime(), seconds)
    return d
end

local function fight(on)
    stub.combat = on
    stub.FireEvent(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

S.ALL = {
    { "experience gained", function(w, snap)
        local was = S.xp
        S.xp = was + 200
        stub.FireEvent("PLAYER_XP_UPDATE", "player")
        for _ = 1, 8 do frames(3, 0.06) snap() end
        frames(20, 0.2)
        snap()
        S.xp = was
        stub.FireEvent("PLAYER_XP_UPDATE", "player")
        frames(20, 0.2)
    end },
    { "a new level", function(w, snap)
        S.level = 43
        stub.FireEvent("PLAYER_LEVEL_UP", 43, 20, 20, 0, 0, 1, 1, 1, 1, 1)
        stub.FireEvent("PLAYER_XP_UPDATE", "player")
        for _ = 1, 10 do frames(3, 0.08) snap() end
        frames(40, 0.2)
        S.level = 42
        stub.FireEvent("PLAYER_XP_UPDATE", "player")
        frames(5, 0.2)
    end },
    { "reputation gained", function(w, snap)
        local was = S.rep
        for _, v in ipairs({ was + 300, was }) do
            S.rep = v
            stub.FireEvent("UPDATE_FACTION")
            for _ = 1, 8 do frames(3, 0.08) snap() end
            frames(30, 0.2)
            snap()
        end
    end },
    { "in and out of a fight, with the mouse and a target", function(w, snap)
        local F = w.DUI.Fade
        local all, over, target = F.showAll, F.Over, stub.units.target
        local areas = H.need(F.Register, "entries", "Fade.Register")
        F.showAll = nil
        for _, on in ipairs({ false, true }) do
            fight(on)
            for _, mouse in ipairs({ false, true }) do
                for _, with in ipairs({ "none", "friend", "foe" }) do
                    F.Over = function() return mouse end
                    stub.units.target = with ~= "none" and (target or { name = "Sapper", health = 60, maxHealth = 100, pct = 60 }) or nil
                    if stub.units.target then stub.units.target.attackable = with == "foe" end
                    stub.FireEvent("PLAYER_TARGET_CHANGED")
                    for _, late in ipairs({ 2, 60 }) do
                        for key, e in pairs(areas) do
                            e.readKept, e.lastNear, e.fought, e.peace = nil, GetTime() - late, nil, nil
                            local ok, goal = pcall(F.Goal, e, GetTime())
                            snap(("%s, %s, mouse %s, target %s, after %d s: %s"):format(tostring(key), on and "fight" or "peace", tostring(mouse), with, late, tostring(ok and goal)))
                        end
                    end
                end
            end
        end
        if stub.units.target then stub.units.target.attackable = nil end
        F.showAll, F.Over, stub.units.target = all, over, target
        fight(false)
        stub.FireEvent("PLAYER_TARGET_CHANGED")
        frames(4, 1)
    end },
    { "casts of every kind", function(w, snap)
        for _, id in ipairs({ "player", "target" }) do
            local u = stub.units[id]
            if u then
                for _, how in ipairs({ "cast", "locked", "channel", "broken" }) do
                    local c = { name = "Frostbolt", texture = 135846, spellID = 116, duration = lasting(1.5), notInterruptible = how == "locked" }
                    local kind = how == "channel" and "channel" or "cast"
                    u[kind] = c
                    stub.FireEvent(kind == "channel" and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", id, "Scene", 116)
                    frames(4, 0.1)
                    snap()
                    u[kind] = nil
                    if how == "broken" then stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", id, "Scene", 116, "Player-1-0000TEST") end
                    stub.FireEvent(kind == "channel" and "UNIT_SPELLCAST_CHANNEL_STOP" or "UNIT_SPELLCAST_STOP", id, "Scene", 116)
                    for _ = 1, 4 do frames(2, 0.1) snap() end
                    frames(10, 0.2)
                end
            end
        end
    end },
    { "a hit, then a heal", function(w, snap)
        for _, id in ipairs({ "player", "target" }) do
            local u = stub.units[id]
            if u then
                local was = { u.health, u.pct }
                for _, v in ipairs({ 30, 80 }) do
                    u.pct, u.health = v, math.floor((u.maxHealth or 100) * v / 100)
                    stub.FireEvent("UNIT_HEALTH", id)
                    stub.FireEvent("UNIT_COMBAT", id, v == 30 and "WOUND" or "HEAL", v == 30 and "CRITICAL" or "", 4000, 1)
                    for _ = 1, 5 do frames(1, 0.07) snap() end
                    frames(10, 0.1)
                end
                u.health, u.pct = was[1], was[2]
                stub.FireEvent("UNIT_HEALTH", id)
                frames(5, 0.2)
            end
        end
    end },
}

-- What an addon looks at every so often.
local clock = { "the clock ticks", function(_, snap)
    stub.RunTickers()
    for _ = 1, 3 do frames(3, 0.1) snap() end
end }
S.ALL[#S.ALL + 1] = clock

-- == The scenes of one page ==

local function buttons(w, snap)
    local AB, list = w.AB, w.AB.Bars.buttons.main
    local btn, slot = list[1], list[1]:GetAttribute("action")
    local state = btn.GetButtonState
    local function act(fn)
        fn()
        for _ = 1, 4 do AB.Skin.Tick(0.3) frames(2, 0.05) snap() end
    end
    act(function() btn:GetScript("OnEnter")(btn) end)
    act(function() function btn:GetButtonState() return "PUSHED" end end)
    act(function() btn.GetButtonState = state end)
    act(function() btn:GetScript("OnLeave")(btn) end)
    for _, on in ipairs({ true, false }) do act(function() AB.Skin.SetKeyDown(btn, on) end) end
    for _, on in ipairs({ true, false }) do act(function() AB.Skin.SetActive(btn, on) end) end
    for _, near in ipairs({ false, true }) do act(function() stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", slot, near, true) end) end
end

-- What the game writes on a tooltip, and the unit, item or spell it is of.
local WHITE, GREEN, GOLD, GRAY = { 1, 1, 1 }, { 0.1, 1, 0.1 }, { 1, 0.82, 0 }, { 0.5, 0.5, 0.5 }
local function write(tip, lines)
    for _, l in ipairs(lines) do
        local c, d = l[3] or WHITE, l[4] or WHITE
        tip:AddDoubleLine(l[1], l[2], c[1], c[2], c[3], d[1], d[2], d[3])
    end
end
local TIPS = {
    { "a player", "Unit", function()
        stub.units.mouseover = { name = "Shallan", class = "MAGE", isPlayer = true, level = 60, race = "Human", guild = "Bridge Four", guildRank = "Officer",
            health = 80, maxHealth = 100, pct = 80, power = 72, maxPower = 100, powerToken = "MANA", friend = true }
        stub.units.mouseovertarget = { name = "Gorvak", isPlayer = false, reaction = 2 }
        stub.SetAuras("mouseover", "HELPFUL", { { icon = 135932 }, { icon = 135987 } })
        return { { "Shallan" }, { "Level 60" } }, { lines = { {}, {} } }
    end },
    { "a creature", "Unit", function()
        stub.units.mouseover = { name = "Old Boar", isPlayer = false, reaction = 2, level = 23, health = 78, pct = 78, maxHealth = 100, creatureType = "Beast",
            creatureTypeID = 1 }
        stub.units.mouseovertarget = stub.units.player
        return { { "Old Boar" }, { "Level 23 Beast" }, { "Skinnable", nil, GOLD }, { "Hides for the Farmer" }, { " - 6/10 Boar hide" } },
            { lines = { {}, {}, {}, { type = 17, id = 77 }, { type = 8 } } }
    end },
    { "a spell", "Spell", function()
        C_Spell.GetSpellTexture = function() return 135846 end
        C_Spell.GetSpellName = function() return "Frostbolt" end
        C_Spell.GetSpellInfo = function() return { name = "Frostbolt", castTime = 2500, spellID = 116 } end
        C_Spell.GetSpellPowerCost = function() return { { type = 0, name = "MANA", cost = 120 } } end
        _G.MANA, _G.DAMAGE, _G.STRING_SCHOOL_FROST = "Mana", "Damage", "Frost"
        return { { "Frostbolt", "Rank 4", WHITE, GRAY }, { "120 Mana", "30 yd range" }, { "2.5 sec cast" },
            { "Throws frost at the enemy for 412 to 448 Frost damage.", nil, GOLD }, { "Requires Mage" } }, { id = 116, lines = { {}, {}, {}, {}, {} } }
    end },
    { "a set item", "Item", function()
        _G.ARMOR_TEMPLATE, _G.DURABILITY_TEMPLATE, _G.ITEM_LEVEL = "%s Armor", "Durability %d / %d", "Item Level %d"
        _G.ITEM_SET_NAME, _G.ITEM_SET_BONUS, _G.ITEM_SET_BONUS_GRAY = "%s (%d/%d)", "Set: %s", "(%d) Set: %s"
        _G.ITEM_SPELL_TRIGGER_ONEQUIP = "Equip:"
        return { { "Robe of the Evening Star", nil, { 0.64, 0.21, 0.93 } }, { "Binds when equipped" }, { "Chest", "Cloth" }, { "89 Armor" }, { "+22 Intellect" },
            { "Durability 98 / 100" }, { "Requires Level 58" }, { "Equip: Increases healing by up to 23.", nil, GREEN }, { "" },
            { "Evening Star (2/5)", nil, GOLD }, { "  Evening Hood", nil, GRAY }, { "" }, { "Set: Increases healing by 40.", nil, GREEN },
            { "<Made by Lift>", nil, GREEN }, { "\"Woven under a star.\"", nil, GOLD } },
            { id = 99001, hyperlink = "|cffa335ee|Hitem:99001::::::::60:::::|h[Robe of the Evening Star]|h|r",
                lines = { {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {} } }
    end },
}

local function tooltips(w, snap)
    local W, Rich, units = require("tooltip_world"), w.Tip.Rich, stub.units
    for _, t in ipairs(TIPS) do
        local lines, data = t[3]()
        data.type = Enum.TooltipDataType[t[2]]
        local tip = W.fill(data.type, {}, function(tip)
            tip.__unit = t[2] == "Unit" and "mouseover" or nil
            tip.__link = data.hyperlink
            write(tip, lines)
            tip:AddLine(" ")
            tip:AddDoubleLine("Auction x3", "4g 12s")
        end, data)
        GameTooltipStatusBar:SetShown(t[2] == "Unit")
        if Rich then
            Rich.Refresh(tip)
            Rich.Step(tip)
        end
        for _ = 1, 3 do
            W.update(tip)
            frames(2, 0.1)
            snap()
        end
        tip:Hide()
        frames(4, 0.1)
    end
    units.mouseover, units.mouseovertarget = nil, nil
end

-- Each enemy plate casts in turn: one cast that can be kicked, one that cannot, a channel, and one that is kicked. Then the pointer stands on a
-- plate, and the player is a tank, a damage dealer and alone.
local function plates(w, snap)
    local UNITS = { "nameplate1", "nameplate2", "nameplate11" }
    local important, whose = C_Spell.IsSpellImportant, _G.UnitSpellTargetName
    C_Spell.IsSpellImportant = function() return true end
    _G.UnitSpellTargetName = function() return "Pinno" end
    for _, how in ipairs({ "cast", "locked", "channel", "broken" }) do
        local kind = how == "channel" and "channel" or "cast"
        for _, id in ipairs(UNITS) do
            stub.units[id][kind] = { name = "Frostbolt", texture = 135846, spellID = 116, duration = lasting(3), notInterruptible = how == "locked" }
            stub.FireEvent(kind == "channel" and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", id, "Scene", 116)
        end
        for _ = 1, 3 do frames(2, 0.1) snap() end
        for _, id in ipairs(UNITS) do
            stub.units[id][kind] = nil
            if how == "broken" then stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", id, "Scene", 116, "Player-1-0000TEST") end
            stub.FireEvent(kind == "channel" and "UNIT_SPELLCAST_CHANNEL_STOP" or "UNIT_SPELLCAST_STOP", id, "Scene", 116)
        end
        for _ = 1, 3 do frames(2, 0.1) snap() end
        frames(8, 0.2)
    end
    C_Spell.IsSpellImportant, _G.UnitSpellTargetName = important, whose
    for _, id in ipairs(UNITS) do
        local u = stub.units[id]
        local was = { u.health, u.pct }
        u.pct, u.health = 20, math.floor(u.maxHealth * 0.2)
        stub.FireEvent("UNIT_HEALTH", id)
        for _ = 1, 8 do frames(1, 0.12) snap() end
        u.health, u.pct = was[1], was[2]
        stub.FireEvent("UNIT_HEALTH", id)
        frames(8, 0.2)
    end
    for _, u in ipairs({ "nameplate1", "nameplate11", "none" }) do
        stub.units.mouseover = stub.units[u]
        stub.FireEvent("UPDATE_MOUSEOVER_UNIT")
        frames(4, 0.1)
        snap()
    end

    -- The group is on the player's target.
    local role, group, theirs = _G.UnitGroupRolesAssigned, stub.inGroup, stub.units.party1target
    stub.units.party1target = stub.units.target
    for _, as in ipairs({ "TANK", "alone", "DAMAGER" }) do
        _G.UnitGroupRolesAssigned = function(u) return u == "party1" and "TANK" or as == "alone" and "NONE" or as end
        stub.inGroup = as ~= "alone"
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        stub.FireEvent("PLAYER_ROLES_ASSIGNED")
        stub.FireEvent("UNIT_TARGET", "party1")
        for i = 1, 14 do stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate" .. i) end
        frames(4, 0.3)
        snap()
    end
    _G.UnitGroupRolesAssigned, stub.inGroup, stub.units.party1target = role, group, theirs
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.FireEvent("PLAYER_ROLES_ASSIGNED")
    frames(4, 0.3)
end

-- What is said in the chat: a line of each kind, one with the player's name and a link, and one said twice.
local SAID = { { "SAY", "says: See https://example.com" }, { "YELL", "yells: To me" }, { "EMOTE", "waves" }, { "WHISPER", "whispers: hello" },
    { "BN_WHISPER", "whispers: hey" }, { "PARTY", "[Party] ready" }, { "PARTY_LEADER", "[Party Leader] pull" }, { "RAID", "[Raid] ready" },
    { "RAID_LEADER", "[Raid Leader] pull" }, { "RAID_WARNING", "[Raid Warning] move" }, { "INSTANCE_CHAT", "[Instance] hi" }, { "GUILD", "[Guild] hi" },
    { "OFFICER", "[Officer] hi" }, { "CHANNEL1", "[1. General - Elwynn Forest] hi" }, { "CHANNEL2", "[2. Trade - City] WTS cheap gold www.goldshop.com" },
    { "CHANNEL3", "[3. LocalDefense] help" }, { "CHANNEL4", "[4. LookingForGroup] LFM tank" }, { "CHANNEL5", "[5. Ours] hi" }, { "SKILL", "Your skill in Mining has increased to 5." },
    { "TRADESKILLS", "You create Bolt of Linen." }, { "LOOT", "You receive loot: |cffffffff|Hitem:2589|h[Linen Cloth]|h|r." }, { "MONEY", "You loot 4 Silver." },
    { "COMBAT_XP_GAIN", "You gain 45 experience." }, { "COMBAT_FACTION_CHANGE", "Your reputation has increased." }, { "SYSTEM", "Welcome." },
    { "ACHIEVEMENT", "has earned an achievement" }, { "GUILD", "[Guild] Scene, come here" }, { "GUILD", "[Guild] Scene, come here" } }

function S.Talk(snap)
    for _, x in ipairs(SAID) do
        local kind, text = x[1], x[2]
        local info, channel = ChatTypeInfo[kind], kind:match("^CHANNEL(%d)$")
        local event = "CHAT_MSG_" .. (channel and "CHANNEL" or kind)
        local args = { text, "Kaladin", "", "", "", "", 0, tonumber(channel) or 0, channel and text:match("%d%. (.-)%]") or "", 0, 0, "Player-1-0001" }
        ChatFrame1:AddMessage("|Hplayer:Kaladin|h[Kaladin]|h " .. text, info.r, info.g, info.b, info.id, nil, nil, event, args)
        stub.FireEvent(event, unpack(args, 1, 12))
        frames(1, 0.05)
        if snap then snap() end
    end
    frames(4, 0.1)
    if snap then snap() end
end

local function talk(_, snap)
    S.Talk(snap)
    for _ = 1, 6 do frames(2, 5) snap() end
    frames(4, 40)
    snap()
end

S.PAGES = {
    chat = { { "somebody talks in every channel", talk }, S.ALL[4], clock },
    plates = { { "casts, the pointer, and threat as a tank, a damage dealer and alone", plates }, S.ALL[4], S.ALL[6], clock },
    actionbars = { { "a button pointed at, pressed, active and out of range", buttons } },
    tooltips = { { "a tooltip on a player, a creature, a spell and an item", tooltips } },
}

-- The banner of the page's section, which shows and goes.
S.BANNER = { { "the banner shows", function(w, snap)
    local id
    for k, tab in pairs(require("banners_parity").TAB) do if tab == S.tab then id = k end end
    if not id then return end
    w.world:show(id)
    snap()
    for _ = 1, 30 do
        frames(4, 0.1)
        snap()
    end
    frames(60, 0.2)
end } }

return S
