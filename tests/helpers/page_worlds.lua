local stub, H = require("stub"), require("pu_harness")

-- What stands on the screen while a page's settings are tried (page_effects.lua): the fake worlds it needs, by their names in Daylight UI's
-- tests, and what the player opens there.

local M = {}

local function settle(n)
    for _ = 1, n or 20 do
        stub.Advance(0.05)
        for _, d in ipairs(H.OnUpdateFrames()) do stub.RunOnUpdate(d.frame, 0.05) end
        stub.RunTimers()
    end
end
M.settle = settle

local function samples(w)
    w.DUI.SetTestMode(true)
    settle(6)
end

-- A quest of each kind the tracker tells apart.
local function quests()
    local quest, list = require("questworld").quest, { unpack(require("quests_world").QUESTS) }
    for i, tag in ipairs({ 81, 62, 41 }) do list[#list + 1] = quest(10 + i, "Tagged " .. tag, { level = 12, zone = "Westfall", tagID = tag, objs = { { text = "Ore: 0/2", have = 0, need = 2 } } }) end
    list[#list + 1] = quest(19, "All Found", { level = 12, zone = "Westfall", objs = { { text = "Ore: 2/2", have = 2, need = 2, done = true }, { text = "Gem: 0/2", have = 0, need = 2 } } })
    list[#list + 1] = quest(20, "Too Late", { level = 12, zone = "Westfall", failed = true, objs = { { text = "Run: 0/1", have = 0, need = 1 } } })
    list[#list + 1] = quest(21, "In Time", { level = 12, zone = "Westfall", timer = 500, objs = { { text = "Run: 0/1", have = 0, need = 1 } } })
    list[#list + 1] = quest(22, "Hurry", { level = 12, zone = "Westfall", timer = 40, objs = { { text = "Run: 0/1", have = 0, need = 1 } } })
    list[#list + 1] = quest(23, "Hold the Line", { level = 12, zone = "Westfall", pct = 40, objs = { { text = "Line held", have = 0, need = 100, type = "progressbar" } },
        item = { link = "|Hitem:1|h[Horn]|h", icon = 1, charges = 1 }, onParty = { "party1" } })
    return { quests = list, zone = "Elwynn Forest", map = true, partySize = 2, focus = 3 }
end

-- The player's meter windows hold a fight of five.
local function meters(w)
    local N = w.DUI:GetModule("InfoPanel").ns
    local rows = {}
    for i, v in ipairs({ { "Kaladin", "WARRIOR" }, { "Shallan", "MAGE" }, { "Lift", "PRIEST" }, { "Rock", "DRUID" }, { "Pinno", "SHAMAN" } }) do
        rows[i] = { rank = i, name = v[1], class = v[2], amount = 1500000 - 200000 * i, perSecond = 2400 - 300 * i, isMine = i == 5, guid = "Player-1-000" .. i }
    end
    N.Meter.Read = function() return rows end
    local M = w.ns.Daylight.Meter
    M.Seconds, M.HoverReadable = function() return 95 end, function() return true end
    M.Who = function(_, rank) return { src = {}, guid = rows[rank].guid } end
    M.SourceInfo = function(_, rank) return { name = rows[rank].name, class = rows[rank].class, total = rows[rank].amount, mode = "damage", fight = "Ragnaros" } end
    w.ns.Meter.Apply()
    settle(10)
    w.ns.MeterDetails.Open(w.ns.Meter.Instance("main"), 1, w.ns.Meter.Panel("main").rows[1].bar)
    settle(20)
end

-- Three healers of a party, at 82%, 41% and 12% mana. A curve answers by straight lines between its points.
local function healers()
    local was = { C_CurveUtil = _G.C_CurveUtil, UnitPowerPercent = _G.UnitPowerPercent, PowerType = _G.Enum and _G.Enum.PowerType }
    _G.Enum = _G.Enum or {}
    _G.Enum.PowerType = _G.Enum.PowerType or { Mana = 0 }
    _G.C_CurveUtil = { CreateCurve = function()
        local c = { points = {}, SetType = function() end }
        function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
        function c:At(x)
            local p = self.points
            if x <= p[1][1] then return p[1][2] end
            for i = 2, #p do
                if x <= p[i][1] then return p[i - 1][2] + (p[i][2] - p[i - 1][2]) * (x - p[i - 1][1]) / (p[i][1] - p[i - 1][1]) end
            end
            return p[#p][2]
        end
        return c
    end }
    _G.UnitPowerPercent = function(u, _, _, c)
        local x = stub.units[u]
        local v = x and (x.maxMana or 0) > 0 and x.mana / x.maxMana or 0
        return type(c) == "table" and c.At and c:At(v) or v
    end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function()
        _G.C_CurveUtil, _G.UnitPowerPercent = was.C_CurveUtil, was.UnitPowerPercent
        if _G.Enum then _G.Enum.PowerType = was.PowerType end
    end)
    for i, v in ipairs({ { "Kaladin", "WARRIOR", "TANK", 0 }, { "Lift", "PRIEST", "HEALER", 820 }, { "Rock", "DRUID", "HEALER", 410 }, { "Peet", "SHAMAN", "HEALER", 120 } }) do
        stub.units["party" .. i] = { name = v[1], class = v[2], role = v[3], mana = v[4], maxMana = 1000, powerType = 0, powerToken = "MANA",
            health = 10, maxHealth = 10, isPlayer = true, reaction = 5 }
    end
    stub.SetGroup(true, false, 5)
end

-- A party of four with three enemy players of a PvP fight, and the round portrait on each frame that has one.
local function company()
    for i, v in ipairs({ { "Kaladin", "WARRIOR" }, { "Lift", "PRIEST" }, { "Rock", "DRUID" }, { "Peet", "SHAMAN" } }) do
        stub.units["party" .. i] = { name = v[1], class = v[2], guid = "Player-1-000" .. i, isPlayer = true, party = true, level = 60, health = 740,
            maxHealth = 1000, pct = 74, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", inRange = true, reaction = 5 }
    end
    for i = 1, 3 do stub.units["arena" .. i] = require("carriers_world").carrier(i) end
    stub.inGroup, stub.groupSize = true, 5
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function() stub.inGroup, stub.groupSize = nil, nil end)
end

local function portraits(w)
    local ns = w.ns
    for _, unit in ipairs({ "player", "target" }) do ns.Portrait.Pick(unit, unit == "player" and ns.Player or ns.Player.Target, "round") end
    for _, key in ipairs({ "party", "arena" }) do ns.Daylight.SetOwn("portraits." .. key, true) end
    stub.UnitWatch()
    stub.RunDrivers()
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle(6)
end

-- Every window of the game that PenUltimate UI dresses, open.
local WINDOWS = { worlds = { "charworld", "questworld", "bagworld", "npcworld", "craftworld", "bookworld", "guildworld", "socialworld", "inspectworld",
    "mailworld", "lfgworld", "legacyworld" }, open = function()
    ToggleCharacter("PaperDollFrame")
    require("bookworld").Open(require("bookworld").SPELLBOOK)
    require("craftworld").Open(197)
    require("guildworld").Toggle()
    require("socialworld").Toggle()
    require("inspectworld").Inspect("target")
    require("mailworld").Open()
    require("lfgworld").Toggle()
    require("legacyworld").Toggle()
    require("questworld").ShowLog(true)
end }

-- The game's chat window with its typing box, and a color for each kind of message.
local function chatWindow()
    local was = { _G.CHAT_FRAMES, _G.ChatFrame1, _G.ChatFrame1EditBox, _G.DEFAULT_CHAT_FRAME, _G.ChatTypeInfo, _G.ChangeChatColor, _G.Ambiguate }
    _G.Ambiguate = function(who) return who end
    _G.CHAT_FRAMES = { "ChatFrame1" }
    local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
    cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
    cf.isDocked, _G.DEFAULT_CHAT_FRAME = true, cf
    _G.ChatTypeInfo = {}
    for i, kind in ipairs({ "SAY", "YELL", "EMOTE", "WHISPER", "BN_WHISPER", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
        "INSTANCE_CHAT", "GUILD", "OFFICER", "CHANNEL1", "CHANNEL2", "CHANNEL3", "CHANNEL4", "CHANNEL5", "SKILL", "TRADESKILLS", "LOOT", "MONEY",
        "COMBAT_XP_GAIN", "COMBAT_FACTION_CHANGE", "SYSTEM", "ACHIEVEMENT" }) do
        _G.ChatTypeInfo[kind] = { id = i, r = 1, g = i / 30, b = 0.5 }
    end
    _G.ChangeChatColor = function(kind, r, g, b)
        local info = _G.ChatTypeInfo[kind]
        if not info then return end
        info.r, info.g, info.b = r, g, b
        stub.FireEvent("UPDATE_CHAT_COLOR", kind, r, g, b)
    end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function()
        _G.CHAT_FRAMES, _G.ChatFrame1, _G.ChatFrame1EditBox, _G.DEFAULT_CHAT_FRAME, _G.ChatTypeInfo, _G.ChangeChatColor,
            _G.Ambiguate = unpack(was, 1, 7)
    end)
end

local function chat(w)
    local ns, Clip = w.ns, require("chat_clip")
    w.DUI:Set("PenUltimateUI", "chat.enabled", true)
    ns.API.AddChatTab(false, true)
    ns.API.SelectChatTab(1)
    settle(4)
    for _, f in ipairs({ ns.Daylight.Chat.Lines(), ns.ChatPanel.Instance().area }) do f:SetSize(400, 180) end
    Clip.Lay(ns)
    Clip.Measure(ns.ChatPanel.Panel().frame)
    Clip.LaySide(ns)
    ns.ChatPanel.Layout()
    require("page_scenes").Talk()
end

-- page id -> { worlds = the fake worlds, open(w) = what the player opens }.
M.PAGES = {
    chat = { worlds = {}, before = chatWindow, open = chat },
    character = { worlds = { "charworld" }, spec = function()
        local CW = require("charworld")
        return { items = { Head = CW.item("Crown of Tyranny", { quality = 3 }), Chest = CW.item("Tunic", { quality = 2 }) } }
    end, open = function() ToggleCharacter("PaperDollFrame") end },
    bags = { worlds = { "bagworld" }, open = function()
        local BW = require("bagworld")
        BW.OpenBags()
        BW.OpenBank()
        stub.bags.Viewer.Open()
    end },
    npc = { worlds = { "npcworld" }, open = function()
        local NW = require("npcworld")
        NW.Quest("COMPLETE", NW.Candles())
    end },
    auction = { worlds = { "ahworld" }, spec = function()
        return { auctions = { { itemID = 2589, count = 20, buyout = 400, name = "Linen Cloth", quality = 2 } } }
    end, open = function()
        local AHW = require("ahworld")
        AHW.Open()
        AHW.Settle()
        AHW.Advance(1)
        stub.auctionhouse.Window.frame:Show()
    end },
    questjournal = { worlds = { "questworld" }, open = function() require("questworld").ShowLog(true) end },
    questtracker = { worlds = { "questworld" }, open = function() end },
    life = { worlds = {}, open = samples },
    loot = { worlds = {}, open = samples },
    flight = { worlds = {}, open = samples },
    procs = { worlds = {}, open = samples },
    threat = { worlds = {}, open = function(w)
        local TM = w.DUI:GetModule("InfoPanel").ns.ThreatMeter
        function TM.WindowWanted(cfg) return cfg.enabled == true end
        function TM.Mob() return "target" end
        function TM.Collect(most)
            local out = {}
            for i, v in ipairs({ { "Kaladin", "WARRIOR", 12400, 100, tank = true }, { "Pinno", "SHAMAN", 11458, 84, me = true }, { "Shallan", "MAGE", 11284, 70 } }) do
                if i <= most then out[i] = { name = v[1], class = v[2], value = v[3], scaled = v[4], tank = v.tank, me = v.me } end
            end
            return out, false, 13640, 13640 * 1.3
        end
        w.ns.Threat.Apply()
        settle(10)
    end },
    meters = { worlds = {}, open = meters },
    personal = { worlds = {}, open = samples },
    portraits = { worlds = {}, before = company, open = portraits },
    healermana = { worlds = {}, before = healers, open = function(w)
        w.ns.HealerMana.Apply()
        stub.FireEvent("GROUP_ROSTER_UPDATE")
    end },
    cooldowns = { worlds = {}, open = samples },
    windows = WINDOWS,

    -- What all parts share shows on the windows too.
    general = WINDOWS,
}

-- What the plates' world leaves out: a plate for the focus and the pointer, an attack that reaches or not, damage over time still to come, and
-- what a quest wants of a mob.
local function sharper(w)
    local get, known = C_NamePlate.GetNamePlateForUnit, { stub.knownSpells[1752], C_Spell.IsSpellInRange }
    C_NamePlate.GetNamePlateForUnit = function(unit, ...)
        if stub.units[unit] and not unit:find("%d") then
            for id, u in pairs(stub.units) do if u == stub.units[unit] and id:find("^nameplate%d+$") then return get(id, ...) end end
            return nil
        end
        return get(unit, ...)
    end
    C_Spell.IsSpellInRange = function(_, unit) local u = stub.units[unit] return u and u.spellRange ~= false end
    w.DUI.Dots.Left = function(unit) return unit == "nameplate2" and 20 or unit == "nameplate13" and 5000 or nil end
    w.DUI.QuestKindForUnit = function() return "kill", 1, 0.5, 0 end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function()
        C_NamePlate.GetNamePlateForUnit, stub.knownSpells[1752], C_Spell.IsSpellInRange = get, known[1], known[2]
    end)
end

-- The worlds of the preview tests, with more on the screen: { load = what their load is given, open(w) }.
M.MORE = {
    -- The first bar holds the sample's actions, with a cost each.
    actionbars = { open = function(w)
        C_Spell.GetSpellPowerCost = function() return { { type = 0, name = "MANA", cost = 120 } } end
        _G.GameTooltip = _G.GameTooltip or CreateFrame("Frame", "GameTooltip", UIParent)
        w:actions()
        w.AB.Buttons.PaintAll()
        for _, btn in ipairs(w.AB.Bars.buttons.main) do w.AB.Skin.UpdateKey(btn) end
        settle(4)
    end },
    tooltips = { load = "rich", open = function() end },
    -- A rogue with points on its target, a friend and a stranger, a trainer, totems of both sides, a player of the other side, a focus, and
    -- a mob too far off.
    plates = { load = { class = "ROGUE", module = true }, open = function(w)
        local PW = require("plates_world")
        w.DUI:Set("Nameplates", "friendly.enabled", true)
        w.DUI:Set("Nameplates", "threat", true)
        w.DUI:Set("Nameplates", "execute", "on")
        sharper(w)
        stub.units.party1 = PW.friendPlayer("Shallan", "MAGE")
        local friend, trainer = PW.friendPlayer("Navani", "PRIEST"), PW.friendNpc("Briscol")
        friend.guild, trainer.title = "Bridge Four", "Rogue Trainer"
        PW.show("nameplate5", friend)
        PW.show("nameplate6", trainer)
        PW.show("nameplate7", PW.hostilePlayer("Quickblade", "ROGUE"))
        PW.show("nameplate8", PW.minion("Searing Totem"))
        local totem = PW.friendNpc("Healing Stream Totem")
        totem.minion = true
        PW.show("nameplate9", totem)
        local far = PW.mob("Far Scout", { spellRange = false })
        PW.show("nameplate10", far)
        for i, m in ipairs({
            PW.mob("Ragnaros", { classification = "worldboss", boss = true, level = -1, raidTarget = 8 }),
            PW.mob("Old Scar", { classification = "rare", raidTarget = 1 }),
            PW.mob("Nearly Dead", { health = 4, pct = 4, threatList = { player = { status = 1, scaled = 90, raw = 90, value = 900 } } }),
            PW.mob("On the Healer", { threatList = { player = { status = 0, scaled = 20, raw = 20, value = 200 }, party1 = { status = 3, scaled = 100, raw = 100, value = 1000 } } }),
        }) do
            m.faction, m.pvp = "Horde", i == 2
            PW.show("nameplate" .. (10 + i), m)
            stub.FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate" .. (10 + i))
        end
        for _, i in ipairs({ 1, 2, 11 }) do
            stub.units["nameplate" .. i .. "target"] = i == 2 and stub.units.player or friend
            stub.FireEvent("UNIT_TARGET", "nameplate" .. i)
        end
        for i, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
            PW.show("nameplate" .. (20 + i), PW.hostilePlayer("Foe" .. i, class))
        end
        PW.show("nameplate29", PW.mob("Passing Deer", { reaction = 4 }))
        PW.show("nameplate30", PW.mob("Spoken For", { tapped = true }))
        stub.units.nameplate7.faction, stub.units.nameplate7.pvp, stub.units.nameplate7.guild = "Horde", true, "Steel Hand"
        stub.units.player.faction = "Alliance"
        for id, u in pairs(stub.units) do if id:find("^nameplate%d+$") then u.guid = u.guid or "Creature-0-1-1-1-1-" .. id end end
        for _, e in ipairs({ "nameplate7", "nameplate12" }) do stub.FireEvent("UNIT_FACTION", e) end
        stub.FireEvent("QUEST_LOG_UPDATE")
        stub.FireEvent("RAID_TARGET_UPDATE")
        stub.units.focus = stub.units.nameplate2
        stub.FireEvent("PLAYER_FOCUS_CHANGED")
        PW.target("nameplate1")
        settle(20)
    end },
}

-- The pages nothing of which waits for a fight, a cast or a gain.
local STILL = { character = true, bags = true, npc = true, auction = true, windows = true, life = true, questjournal = true }
function M.Still(id) return STILL[id] == true end

-- What the auction house's world does before Daylight UI loads: its own load is asked for it, and loads nothing.
local function loading(world, spec)
    local load, before = stub.Load, nil
    stub.Load = function(o) before = o.before end
    world.Load(spec)
    stub.Load = load
    return before
end

-- The worlds of page id, before the addons load.
function M.before(id)
    local p = M.PAGES[id]
    if p and p.before then p.before() end
    for _, name in ipairs(p and p.worlds or {}) do
        local world = require(name)
        local made = name == "ahworld" and loading(world, p.spec()) or world.world(name == "questworld" and quests() or p.spec and p.spec() or {})
        if made then made() end
    end
end

function M.open(w, id)
    local p = M.PAGES[id]
    if not p then return end
    p.open(w)
    settle()
end

return M
