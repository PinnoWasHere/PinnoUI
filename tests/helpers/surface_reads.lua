local stub = require("stub")
local Like = require("parity_reads").Like

-- What parity_reads.lua sweeps for each surface page: its live code's files, the few settings that cannot be swept
-- (each by its own name, with the part that is absent and why), the game facts that are none of the picture, setters
-- Daylight UI keeps outside its options rows, and the states of the game.

local R = {}

-- == Common ==

-- Facts of who plays and of loading, asked by any of Daylight UI's modules.
local function facts(t)
    local all = {
        UnitClass = "the player's class never changes; each parity file has a test for other classes",
        UnitClassBase = "the player's class never changes; each parity file has a test for other classes",
        UnitName = "the character's name, for his saved settings", UnitFullName = "the character's name, for his saved settings",
        InCombatLockdown = "in a fight Daylight UI holds a change back, and both sides take it after",
        GetRealmName = "the realm's ruleset, asked on retail for the alts to list",
    }
    for k, v in pairs(t) do all[k] = v end
    return all
end

-- Where the player stands, as the game tells it.
local INSTANCE = { "true party", "false none" }
local function dungeon(on)
    return function(w)
        w:answer("IsInInstance", function() return on, on and "party" or "none" end)
        w:answer("GetInstanceInfo", function() return on and "The Deadmines" or "Elwynn Forest", on and "party" or "none", on and 1 or 0, "", 5, 0, false, on and 36 or 0 end)
        stub.FireEvent("ZONE_CHANGED_NEW_AREA")
        stub.FireEvent("PLAYER_ENTERING_WORLD", false, false)
        stub.RunTimers()
        if w.renew then w:renew() end
    end
end

-- The settings that cannot be swept on any page, under a page's own.
local COMMON = {
    ["general:accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
    ["general:shellStyle"] = { "a second shell style", "another plugin brings one; there is one to pick" },
    ["PenUltimateUI:enabled"] = { "the live surface", "off, nothing of PenUltimate UI's is drawn, and the page says so" },
    ["PenUltimateUI:instances"] = { "a setting", "the table of PenUltimate UI's frames, each of whose settings is read by its own name" },
    ["PenUltimateUI:instances.general"] = { "a setting", "the table of the general look, each of whose settings is read by its own name" },
    ["PenUltimateUI:instances.general.text.name"] = { "a setting", "Global appearance's; the state with names that follow tries it" },
    ["PenUltimateUI:instances.general.font"] = { "a setting", "Global appearance's, whose own page sets it" },
    ["PenUltimateUI:instances.general.unit.healthWell"] = { "a setting", "Global appearance's, whose own page sets it" },
    ["PenUltimateUI:instances.general.text.color"] = { "a setting", "Global appearance's; the state with names that follow tries it" },
    ["PenUltimateUI:instances.general.schema"] = { "a setting", "the version its store was saved with, which nobody picks" },
}

-- What retail's code reads besides.
COMMON["InfoPanel:data.hearthClick"] = { "a setting", "what a click on the hearthstone's text does, which Daylight UI asks in a box" }
for _, name in ipairs({ "Agility", "Arcane Intellect", "Battle Shout", "Blessing of Might", "Power Word: Fortitude", "Power Word: Shield" }) do
    COMMON["Buffs:learned." .. name] = { "a setting", "Daylight UI's note of who casts the buff, which nobody picks" }
end
local function excused(t) return setmetatable(t, { __index = COMMON }) end

-- An old profile's key, carried over and dropped as the profile loads.
local OLD = { "the setting", "an old profile's, carried over and dropped as it loads" }

-- The movers' own setters.
local MOVERS = {
    { "^general:frameScales%.", { 0.5, 1.4 }, function(w, path, v) w.DUI.Movers.SetPieceScale(path:match("^frameScales%.(.+)$"), v or 1) end },
    { "^general:frameLocks%.", { true, false }, function(w, path, v) w.DUI.Movers.SetLocked(path:match("^frameLocks%.(.+)$"), v == true) end },
    { "^general:frameAnchors%.", { "TOPLEFT", "CENTER" } },
}
local function setters(list)
    local out = { unpack(list) }
    for _, m in ipairs(MOVERS) do out[#out + 1] = m end
    return out
end

-- == Buffs ==

local function category(field, values, set)
    return { "^Buffs:categories%.%w+%." .. field .. "$", values, function(w, path, v)
        set(w.BL.Categories, path:match("^categories%.(%w+)%."), v)
    end }
end

local function grouped(party, raid)
    return function(w)
        w:answer("IsInGroup", function() return party end)
        w:answer("IsInRaid", function() return raid end)
        stub.FireEvent("GROUP_ROSTER_UPDATE")
    end
end

-- A list of auras as its page saves it, every row told.
local function lists(w, path, v)
    w.DUI:Set("UnitFrames", path, v)
    w.DUI.AuraLists.Changed()
end

R.buffs = {
    name = "buffs", files_as = "buffs", shares = 1,
    load = function() return require("buffs_parity").load({ module = true }) end, id = "buffs", tab = "General", tabs = { "General" },
    files = { "DaylightUI_Buffs", "PenUltimateUI[/\\]Buffs[/\\]Buffs%.lua" }, apart = { "^Buffs:%a+%.([%w ]+)" },
    alone = { { "^Buffs:settings%.reminder%.", "the reminder icons are a row of their own" }, { "^Buffs:settings%.%a*%.?attach", "where a bar stands" },
        { "^UnitFrames:", "an aura list, swept with the setting that picks it" }, { "^Buffs:settings%.hideBlizzardFrames$", "whether the game's own bars go" },
        { "^Buffs:settings%.newGlow$", "motion" }, { "^Buffs:settings%.expiring$", "motion" } },
    excused = excused({
        ["Buffs:categories"] = { "a setting", "the table of the categories, each of whose settings is swept" },
        ["Buffs:settings.reminder.items.flask"] = { "a setting", "retail's reminder: it has no row and no flask on Forever" },
        ["Buffs:settings.reminder.items.rune"] = { "a setting", "retail's reminder: it has no row and no rune on Forever" },
        ["PenUltimateUI:buffs.enabled"] = { "PenUltimate UI's paint", "the page's own switch: off, the preview is dimmed and draws what on would" },
    }),
    setters = setters({
        category("color", { { 0.1, 0.9, 0.9 } }, function(C, id, v) C.SetColor(id, v) end),
        category("style", { "gradient", "solid" }, function(C, id, v) C.SetStyle(id, v or "solid") end),
        category("hidden", { true, false }, function(C, id, v) C.SetHidden(id, v) end),
        category("consolidate", { true, false }, function(C, id, v) C.SetConsolidate(id, v) end),
        { "^Buffs:categories%.%w+%.gradient", { { 0.9, 0.15, 0.3 } }, function(w, path, v)
            local id, side = path:match("^categories%.(%w+)%.gradient%.?(%a*)$")
            local lo, hi = w.BL.Categories.Pair(id)
            w.BL.Categories.SetGradient(id, side ~= "hi" and v or lo, side == "hi" and v or hi)
        end },
        { "^Buffs:overrides%.", { "world", "mage" }, function(w, path, v)
            local name = path:match("^overrides%.(.*)$")
            if v then return w.BL.Classify.Assign(name, v) end
            w.BL.DB.overrides[name] = nil
            w.BL.Fire("OVERRIDES_CHANGED")
        end },
        { "^Buffs:categoryOrder", { "up" }, function(w, _, v) w.BL.Categories.Move("druid", v and -1 or 1) end, of = "Buffs:categoryOrder" },
        { "^UnitFrames:auraLists%.%w+%.mode$", { "only", "hide" }, function(w, path, v) lists(w, path, v) end },
        { "^UnitFrames:auraLists%.%w+%.spells$", { "1243,17,2818", "19740" }, function(w, path, v) lists(w, path, v) end },
        { "^UnitFrames:colors%.dispel", { { 0.9, 0.15, 0.3 } } },
        { "^Buffs:settings%.reminder%.%w+%.where%.", { true, false } }, { "^Buffs:settings%.reminder%.self%.picks%.", { true, false } },
        { "^Buffs:settings%.reminder%.hands%.", { { main = "deadly" } } }, { "^Buffs:settings%.reminder%.items%.stats%.%u+$", { { intellect = true } } },
        { "^Buffs:settings%.reminder%.items%.stats%.%u+%.", { true, false } }, { "^Buffs:settings%.reminder%.items%.statPick%.", { "spirit" } },
    }),
    facts = facts({
        IsInGroup = { "true", "false" }, IsInRaid = { "true", "false" },
        ["C_Spell.GetSpellName"] = "a name both sides are given",
        ["C_UnitAuras.AddPrivateAuraAnchor"] = "a private aura is the client's alone",
        ["C_UnitAuras.RemovePrivateAuraAnchor"] = "a private aura is the client's alone",
        ["C_UnitAuras.GetAuraDataByIndex"] = "how Daylight UI learns a buff's name", ["C_UnitAuras.GetAuraDataBySpellName"] = "asked for the reminders",
        IsMounted = "asked for the reminders", IsResting = "asked for the reminders", UnitInVehicle = "asked for the reminders",
        GetInstanceInfo = "asked for the reminders", IsInInstance = "where an area fades; both sides are compared as they show",
        UnitIsDeadOrGhost = "asked for the reminders", UnitOnTaxi = "asked for the reminders", UnitLevel = "asked for the reminders",
    }),
    states = {
        { "one icon for a class, only in a group", function(w)
            w.BL.Categories.SetConsolidate("priest", true)
            w.DUI:Set("Buffs", "settings.consolidateOnlyGroup", true)
        end },
        { "in a party", grouped(true, false) },
        { "only in a raid, in a party", function(w) w.DUI:Set("Buffs", "settings.consolidateOnlyRaid", true) end },
        { "in a raid", grouped(true, true) },
        { "alone again", grouped(false, false) },
    },
    -- A bar has a scale of its own once it stands free of the info panel.

    setup = function(w)
        w.DUI:Set("Buffs", "settings.attach", false)
        w.DUI:Set("Buffs", "settings.debuff.attach", false)
    end,
    hover = function(w)
        for _, btn in ipairs(require("aura_client").Placed(w.BL.Bar.frame)) do
            for _, e in ipairs({ "OnEnter", "OnLeave" }) do
                local f = btn:GetScript(e)
                if f then f(btn) end
            end
        end
    end,
}

-- == Action bars ==

R.bars = {
    name = "action bars", files_as = "bars", shares = 3,
    load = function() return require("bars_parity").load() end, id = "actionbars", tab = "Look", tabs = { "Look" },
    files = { "DaylightUI_ActionBars", "PenUltimateUI[/\\]ActionBars[/\\]ActionBars%.lua" },
    sometimes = { ["PenUltimateUI:instances.workspace.w"] = true, ["PenUltimateUI:instances.workspace.h"] = true },
    alone = { { "^ActionBars:bars%.[^m]", "another bar" }, { "^ActionBars:barLooks%.", "a bar's own look, swept with the shared one under it" },
        { "^ActionBars:bars%.main%.paging", "which actions the bar holds" }, { "^ActionBars:bars%.main%.autoPage$", "which actions the bar holds" },
        { "^ActionBars:bars%.main%.prowlBar$", "which actions the bar holds" }, { "^ActionBars:bars%.main%.fade", "how the bar fades in play" },
        { "^ActionBars:bars%.main%.visible$", "when the bar is there at all" }, { "^ActionBars:cooldowns$", "the Cooldown Manager's own bars" },
        { "^ActionBars:hideEmpty$", "the slots all hold something" }, { "^ActionBars:look%.tooltips$", "the tooltip under the pointer" },
        { "^ActionBars:look%.press", "the button is at rest" }, { "^ActionBars:look%.hover", "the button is at rest" },
        { "^ActionBars:look%.checked", "the button is at rest" }, { "^ActionBars:look%.proc", "the button is at rest" },
        { "^ActionBars:look%.range", "the button is at rest" }, { "^ActionBars:look%.cost", "the spells cost nothing" } },
    excused = excused({
        ["ActionBars:checkEmptyBars"] = { "an old profile's empty bars", "a note of bars 5 to 8, dropped as soon as the game sends their actions" },
        ["ActionBars:hideBags"] = OLD, ["ActionBars:hideMicro"] = OLD, ["ActionBars:cdmLayout"] = OLD,
        ["PenUltimateUI:instances.workspace.w"] = { "a setting", "the settings window's own width" },
        ["PenUltimateUI:instances.workspace.h"] = { "a setting", "the settings window's own height" },
        ["PenUltimateUI:actionbars.enabled"] = { "the held look", "the page's own switch: off, the preview is dimmed and draws what on would" },
        ["PenUltimateUI:meter.enabled"] = { "PenUltimate UI's meter", "a window of its own, on its own page" },
    }),
    setters = setters({
        { "^ActionBars:bars%.%w+%.corner$", { "topleft", "topright", "bottomleft", "bottomright" } },
        { "^ActionBars:bars%.main%.paging%.", { 2, 6 } }, { "^ActionBars:look%.proc$", { "custom" } },
        { "^ActionBars:barLooks%.%w+$", { { keybindSize = 20, countPos = "topleft", shape = "circle" } } },
        { "^ActionBars:barLooks%.%w+%.countPos$", { "bottom", "bottomright" } }, { "^ActionBars:barLooks%.%w+%.shape$", { "hexagon", "square" } },
    }),
    setup = function(w) w.DUI:Set("ActionBars", "look.back", true) end,
    facts = (function()
        local out = facts({
            GetBindingKey = "the key's name, which both sides are given", GetBindingText = "the key's name, which both sides are given",
            UnitExists = "asked for the pet's and the fade's bars", IsInInstance = "asked for the Cooldown Manager's rows",
            GetCursorInfo = "a spell on the pointer, which shows the empty slots; the sample's all hold something",
            ["C_Spell.GetSpellPowerCost"] = "said under the preview: no spell costs; the live bar's sample spells have none",
        })
        for _, name in ipairs({ "GetActionCharges", "GetActionCooldown", "GetActionDisplayCount", "GetActionTexture", "HasAction",
            "IsAutoRepeatAction", "IsCurrentAction", "EnableActionRangeCheck" }) do
            out["C_ActionBar." .. name] = "an action both sides are given, at rest as the preview says"
        end
        for _, name in ipairs({ "GetActionInfo", "GetActionText", "GetActionTexture", "HasAction", "IsActionInRange", "IsAttackAction",
            "IsAutoRepeatAction", "IsCurrentAction", "IsEquippedAction", "IsUsableAction", "C_Spell.GetSpellCooldown" }) do
            out[name] = "an action both sides are given, at rest as the preview says"
        end
        for _, name in ipairs({ "GetNumShapeshiftForms", "GetOverrideBarIndex", "GetTempShapeshiftBarIndex", "GetVehicleBarIndex" }) do
            out[name] = "which actions the bar holds"
        end
        return out
    end)(),
}

-- == Minimap ==

local THREAT = { "PenUltimate UI's threat window", "a window of its own, on its own page" }

-- A choice of data text name's own menu, which draws the text again.
local function picked(key, name, values)
    return { "^InfoPanel:data%." .. key .. "$", values, function(w, path, v)
        w.DUI:Set("InfoPanel", path, v)
        stub.infopanel.DataTexts.Redraw(name)
    end }
end

-- The strip and the data bar are drawn by one module of Daylight UI's.
local DATABAR = { "the data bar", "its own page sweeps it (test_parity_databar.lua)" }
local XPBAR = { "the experience bar", "the data bar asks whether it stands on it; its own page sweeps it" }

R.minimap = {
    name = "minimap", files_as = "minimap", shares = 2,
    load = function() return require("minimap_parity").load() end, id = "minimap", tab = "General", tabs = { "General", { "datatexts", "Texts" } },
    files = { "DaylightUI_InfoPanel", "PenUltimateUI[/\\]Minimap[/\\]Minimap%.lua" },
    alone = { { "^InfoPanel:meters?%d?%.windows", "another meter window" }, { "^InfoPanel:xp%.", "the XP bar" }, { "^InfoPanel:rep%.", "the reputation bar" },
        { "^InfoPanel:threat%.", "the threat meter" }, { "^InfoPanel:databar%.", "the bar along the screen's edge" }, { "^InfoPanel:report%.", "the meter's report" },
        { "^InfoPanel:data%.panels%.", "the texts picked for a strip" }, { "^InfoPanel:orbs%.", "the experience orbs" }, { "^InfoPanel:breakdownWin%.", "another window" },
        { "^InfoPanel:tracker%.", "the quest list" }, { "^InfoPanel:frameStyle", "the box round the map, swept over the meter too" },
        { "^InfoPanel:map%.frameStyle", "the box round the map, swept over the meter too" } },

    -- Read only while the meter is on, which one share alone sweeps.

    sometimes = { ["PenUltimateUI:threat.enabled"] = true, ["PenUltimateUI:instances.threat.dock"] = true, ["PenUltimateUI:instances.threat.dockTo"] = true,
        ["PenUltimateUI:instances.threat.dockW"] = true, ["PenUltimateUI:instances.threat.shown"] = true, ["PenUltimateUI:instances.threat.w"] = true },
    excused = excused({
        ["InfoPanel:map.enabled"] = { "the live map", "without Daylight UI's map there is none to dress, and the page says so" },
        ["InfoPanel:data.panels"] = { "a setting", "the table of the plugins' strips, each of whose slots is swept" },
        ["InfoPanel:data.panels.PenUltimateUI:minimap"] = { "a setting", "the table of the strip's slots, each of which is swept" },
        ["InfoPanel:meter2"] = OLD, ["InfoPanel:xp.customLo"] = OLD, ["InfoPanel:xp.customHi"] = OLD,
        ["InfoPanel:xp.shell.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
        ["InfoPanel:rep.shell.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
        ["general:frameLocks"] = { "a setting", "the table of the locked movers, each of which is swept" },
        ["PenUltimateUI:minimap.globalFollow"] = { "the marks of settings that follow Global appearance", "the source tags write them (test_global_links_panels.lua)" },
        ["PenUltimateUI:databar.dropAlpha"] = DATABAR, ["PenUltimateUI:databar.dropColor"] = DATABAR, ["PenUltimateUI:databar.dropSize"] = DATABAR,
        ["PenUltimateUI:databar.iconSource"] = DATABAR, ["PenUltimateUI:databar.inkColor"] = DATABAR, ["PenUltimateUI:databar.inkSize"] = DATABAR,
        ["PenUltimateUI:databar.lean"] = DATABAR, ["PenUltimateUI:databar.look"] = DATABAR, ["PenUltimateUI:databar.rimColor"] = DATABAR,
        ["PenUltimateUI:databar.rimSize"] = DATABAR, ["PenUltimateUI:databar.stripAlpha"] = DATABAR, ["PenUltimateUI:databar.stripColor"] = DATABAR,
        ["PenUltimateUI:databar.textColor"] = DATABAR, ["PenUltimateUI:databar.textFace"] = DATABAR, ["PenUltimateUI:databar.textSource"] = DATABAR,
        ["PenUltimateUI:instances.xp.adopted"] = XPBAR, ["PenUltimateUI:instances.xp.h"] = XPBAR, ["PenUltimateUI:instances.xp.look"] = XPBAR,
        ["PenUltimateUI:instances.xp.schema"] = XPBAR, ["PenUltimateUI:instances.xp.w"] = XPBAR,
        ["PenUltimateUI:minimap.schema"] = { "the mark of the settings' build", "read at a load alone" },
        ["PenUltimateUI:minimap.enabled"] = { "PenUltimate UI's border and strip", "the page's own switch: off, the preview is dimmed and draws what on would" },
        ["PenUltimateUI:threat.enabled"] = THREAT, ["PenUltimateUI:instances.threat.dock"] = THREAT, ["PenUltimateUI:instances.threat.dockTo"] = THREAT,
        ["PenUltimateUI:instances.threat.dockW"] = THREAT, ["PenUltimateUI:instances.threat.rowStyle"] = THREAT,
        ["PenUltimateUI:instances.threat.shown"] = THREAT, ["PenUltimateUI:instances.threat.w"] = THREAT,
        ["InfoPanel:map.frameStyle.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
        ["InfoPanel:threat.frameStyle.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
        ["InfoPanel:frameStyle.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
    }),
    setters = setters({
        { "^InfoPanel:data%.panels%.PenUltimateUI:minimap%.slot2$", function() return stub.infopanel.DataTexts.ORDER end, function(w, _, v)
            w:pick(2, v or w.ns.Minimap.SPEC.slots[2])
        end },
        { "^InfoPanel:data%.panels%.PenUltimateUI:minimap%.slot%d$", { "gold", "professions" }, function(w, path, v)
            local i = tonumber(path:match("%d$"))
            w:pick(i, v or w.ns.Minimap.SPEC.slots[i])
        end },
        { "^InfoPanel:data%.icons$", { true, false } }, { "^InfoPanel:%w+%.name$", { "Sample" } },
        picked("volumeChannel", "volume", { "music", "sfx", "master" }), picked("critKind", "crit", { "ranged", "spell", "attack" }),
        picked("apKind", "ap", { "ranged", "attack" }),
    }),
    facts = facts({
        ["GetCVarBool:rotateMinimap"] = { "true", "false" }, IsInInstance = INSTANCE,
        GetInstanceInfo = "the name of a fight, in the meter; a still stands for it",
        ["C_Minimap.GetNumTrackingTypes"] = "the map's tracking button", ["GetCVar:damageMeterEnabled"] = "the game's own meter",
        GetXPExhaustion = "the XP bar", IsInGroup = "the threat meter", IsPlayerAtEffectiveMaxLevel = "the XP bar", IsResting = "the XP bar",
        UnitExists = "the threat meter", UnitLevel = "the XP bar", UnitXP = "the XP bar", UnitXPMax = "the XP bar",
    }),
    states = {
        { "the map turns with you", function(w) w:rotate(true) end },
        { "turning, frameless, over the meter", function(w)
            w.DUI:Set("InfoPanel", "meter.enabled", true)
            w.DUI:Set("InfoPanel", "map.noBox", true)
            w.DUI:Set("InfoPanel", "map.meterSide", "below")
        end },
        { "still, frameless, over the meter", function(w) w:rotate(false) end },
        { "in a frame of the map's own, over the meter", function(w)
            w.DUI:Set("InfoPanel", "map.noBox", false)
            w.DUI:Set("InfoPanel", "frameStyle.global", false)
            w.DUI:Set("InfoPanel", "map.frameStyle.global", false)
            stub.RunTimers()
            stub.infopanel.Panel.Layout(stub.infopanel.module.db)
        end, function(w)
            w.DUI:Set("InfoPanel", "frameStyle.global", true)
            w.DUI:Set("InfoPanel", "map.frameStyle.global", true)
        end, again = "^InfoPanel:[fm]%a+%." },
        { "a meter for dungeons, out of one", function(w) w.DUI:Set("InfoPanel", "meter.inInstance", true) end },
        { "a meter for dungeons, in one", dungeon(true) },
        { "a meter for dungeons, out of it again", dungeon(false), function(w) w.DUI:Set("InfoPanel", "meter.inInstance", false) end },
        { "in its frame again", function(w)
            w.DUI:Set("InfoPanel", "map.noBox", false)
            w.DUI:Set("InfoPanel", "map.meterSide", "left")
        end },
        { "the volume of one channel, short of room", function(w)
            w:pick(1, "volume")
            w.DUI:Set("InfoPanel", "data.volumeChannel", "music")
            stub.infopanel.DataTexts.Redraw("volume")
            w:put("minimap", "General", "Map size", 120)
        end },
        { "the largest map at the largest scales", function(w)
            w:put("minimap", "General", "Map size", 2800)
            w:put("minimap", "General", "Scale %", 200)
            w.DUI:Set("general", "scale", 2)
        end },
        { "in the smallest window", function(w) w:windowAt(0.6) end },
    },
}

-- == Tooltips ==

local SHARED = { "the border's own values", "tooltips follow Global appearance and have no control of their own (D42)" }

for _, style in ipairs({ "rich", "simple", "verysimple" }) do
    R[style] = {
        name = "tooltips, " .. style, files_as = "tips_" .. style, shares = 1,
        load = function() return require("tooltips_parity").load(style) end, id = "tooltips", tab = "General", tabs = { "General" },
        files = { "DaylightUI_Tooltip", "PenUltimateUI[/\\]Tooltips[/\\]Tooltips%.lua" },
        alone = { { "^Tooltip:anchor", "where a tooltip stands" }, { "^Tooltip:padCorner$", "where a tooltip stands" }, { "^Tooltip:hideInCombat$", "when a tooltip shows" },
            { "^Tooltip:healthBar$", "a unit's bar; this is an item" }, { "^Tooltip:barHeight$", "a unit's bar; this is an item" },
            { "^Tooltip:layout%.[^i]", "another thing's card" }, { "^Tooltip:pieces%.[^i]", "another thing's card" } },
        excused = excused({
            ["Tooltip:mobBar"] = OLD, ["Tooltip:addonLines"] = OLD,
            ["Tooltip:frameStyle.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
            ["PenUltimateUI:tooltips.borderSource"] = SHARED, ["PenUltimateUI:tooltips.borderColor"] = SHARED, ["PenUltimateUI:tooltips.borderAlpha"] = SHARED,
            ["PenUltimateUI:tooltips.borderSize"] = SHARED,
            ["PenUltimateUI:tooltips.schema"] = { "a setting", "the number of the saved settings' own form" },
            ["PenUltimateUI:tooltips.enabled"] = { "PenUltimate UI's border", "the page's own switch: off, the preview is dimmed and draws what on would" },
            ["PenUltimateUI:windows.enabled"] = { "PenUltimate UI's border", "the switch of all its windows: off, the page says so" },
        }),
        setters = setters({ { "^Tooltip:layout%.item$", { "stats|numbers,effects|foot", "foot,quote|numbers|stats,effects" } },
            { "^Tooltip:layout%.%l+$", { "effects|foot" } } }),
        facts = facts({
            IsShiftKeyDown = "asked of a stack's price; the sample is no stack",
            ["C_Item.GetItemQualityColor"] = "the sample's, which both sides are given", ["C_Item.GetItemQualityByID"] = "the sample's, which both sides are given",
            ["C_Item.GetItemInfo"] = "the sample's, which both sides are given", ["C_Item.GetDetailedItemLevelInfo"] = "the sample's, which both sides are given",
            ["C_Item.GetItemInfoInstant"] = "the sample's, which both sides are given",
        }),
    }
end

-- == Nameplates ==

-- The page's set: the keys in marks follow the shared name size and text color; nil marks: nothing follows and none is stored.
local function follow(w, marks, size, color)
    local ns = w.ns
    local set = ns.Plates.Editing()
    ns.mod.db.plates[set] = ns.mod.db.plates[set] or {}
    rawset(ns.mod.db.plates[set], ns.Links.FOLLOW_KEY, marks)
    for key, v in pairs({ ["text.name"] = size or false, ["text.color"] = color or false }) do
        ns.Links.SetGlobal(key, v or nil)
        ns.Links.Changed(key)
    end
    ns.Plates.Repaint()
    ns.Workspace.Refresh()
end

-- The settings of the paper round a debuff and of where crowd control stands (WorkspacePlates.lua, the Auras tab).
local AURAS = { "auraAlpha", "auraColor", "auraCount", "auraCountColor", "auraDrain", "auraDrainAlpha", "auraEase", "auraInk", "auraLine",
    "auraLook", "auraNone", "auraRim", "auraTag", "auraText", "ccBeside" }

local plates = {
    id = "plates", files = { "DaylightUI_Nameplates", "PenUltimateUI[/\\]Nameplates[/\\]Plates%.lua", "PenUltimateUI[/\\]UnitFrames[/\\]Combo%.lua" },
    tabs = { "General", "Body", "Rail", "Combo points" },
    apart = { "^Nameplates:media%.(%w+)" },
    alone = {
        { "^Nameplates:barFx%.", "a bar's animation is one style's own drawing, by the same code on both sides" },
        { "^UnitFrames:%a+%.barFx", "a unit frame's own bar" }, { "^UnitFrames:%a+%.media", "a unit frame's own bar" },
        { "^UnitFrames:colors%.dispel", "an aura's edge; the mobs carry none" },
        { "^Nameplates:friendly%.", "a friendly plate" }, { "^Nameplates:party", "a friendly plate" },
        { "^Nameplates:cast[^eH]", "a cast bar; the mobs cast nothing" }, { "^Nameplates:kick", "a cast bar; the mobs cast nothing" },
        { "^Nameplates:cc", "an aura; the mobs carry none" }, { "^Nameplates:debuff", "an aura; the mobs carry none" },
        { "^Nameplates:buff", "an aura; the mobs carry none" }, { "^Nameplates:defensive", "an aura; the mobs carry none" },
        { "^Nameplates:max", "an aura; the mobs carry none" }, { "^Nameplates:dot", "an aura; the mobs carry none" },
        { "^Nameplates:marker", "a raid mark; the mobs have none" }, { "^Nameplates:mobTarget", "the mobs are after nobody" },
        { "^Nameplates:groupFocus$", "nobody is on the mobs" }, { "^Nameplates:minions$", "no mob is a minion" },
        { "^Nameplates:range", "how far a plate shows" }, { "^Nameplates:clickPad$", "where a click counts" },
        { "^Nameplates:stack", "how the game parts plates" }, { "^Nameplates:offsetY$", "where a plate stands over its mob" },
        { "^Nameplates:hoverLight$", "the light under the pointer" }, { "^Nameplates:media%.font$", "each text has a font of its own" },
    },
    same = function(path)
        local key = path:match("^PenUltimateUI:plates%.(%w+)$")
        return { path, key and "PenUltimateUI:plates.target." .. key, key and "PenUltimateUI:plates.other." .. key }
    end,
    sometimes = { ["UnitFrames:combo.pair"] = true, ["Nameplates:frameStyle.accentPair"] = true },    -- Daylight UI 3.1 asks these in some states alone
    excused = excused({
        ["PenUltimateUI:plates.enabled"] = { "PenUltimate UI's look", "the page's own switch: off, the preview is dimmed and draws what on would" },
        ["PenUltimateUI:combo.enabled"] = { "the points on the target's frame", "their own page's switch" },
        ["PenUltimateUI:plates.target"] = { "a setting", "the table of the target's set, each of whose settings is swept" },
        ["PenUltimateUI:plates.other"] = { "a setting", "the table of the others' set, each of whose settings is swept" },
        ["Nameplates:frameStyle.accentPair"] = { "an accent pair of its own", "nothing sets one: the installer's sample cards alone carry it, in a look of theirs" },
        ["UnitFrames:combo.pair"] = { "a setting", "no setting of the points: Daylight UI's painter asks it of retail's other rows" },
    }), setters = setters({
        { "^Nameplates:media%.font$", Like("Nameplates:media.nameFont") }, { "^Nameplates:partyName$", { true, false } },
        { "^Nameplates:partyMark$", { "before", "around" } }, { "^UnitFrames:colors%.dispel", { { 0.9, 0.15, 0.3 } } },
        { "^general:gradients%.colors%.%u+$", { { lo = { 0.1, 0.5, 0.2 }, hi = { 0.3, 0.9, 0.4 } } } },
        { "^general:lastNames%.nameplates$", { "first", "initials" } },
    }),
    early = { "Nameplates:barFx.health.style", "comet", "^UnitFrames:[%w]+%.[%w.]*" }, facts = facts((function()
        local out = {
            UnitThreatSituation = { "3", "nil" }, IsInInstance = INSTANCE,
            UnitGroupRolesAssigned = { "DAMAGER", "TANK" },
            ["C_NamePlate.GetNamePlateForUnit"] = "the game's plate a mob has",
            GetComboPoints = "three points on both sides", GetRaidTargetIndex = "said under the preview: no marks",
            IsInGroup = "threat is held in a group alone; the preview's mobs are fought by one", IsInRaid = "as for a group",
            UnitCastingInfo = "said under the preview: no cast", UnitChannelInfo = "said under the preview: no cast",
            UnitAffectingCombat = "asked for the range fade", UnitIsUnit = "which plate is the target's, by which set is edited",
            UnitIsBossMob = "of the mob, and both sides have the same three", UnitDetailedThreatSituation = "the share of threat of the mob both sides have",
            UnitExists = "asked for the pet and the group", UnitGUID = "asked for who the group is on",
        }
        for _, name in ipairs({ "GetDifficultyColor", "UnitCanAttack", "UnitClassification", "UnitGetIncomingHeals", "UnitGetTotalAbsorbs",
            "UnitHealth", "UnitHealthMax", "UnitHealthMissing", "UnitHealthPercent", "UnitIsDead", "UnitIsMinion", "UnitIsPlayer", "UnitIsTapDenied",
            "UnitLevel", "UnitNameplateShowsWidgetsOnly", "UnitPower", "UnitPowerMax", "UnitPowerPercent", "UnitPowerType", "UnitReaction" }) do
            out[name] = "of the mob, and both sides have the same three"
        end
        return out
    end)()),
    states = {
        { "threat, the player a tank", function(w)
            w.DUI:Set("Nameplates", "threat", true)
            w:role("TANK")
        end },
        { "threat, the player a tank, with the pulse", function(w) w.DUI:Set("Nameplates", "threatPulse", true) end },
        { "the player a fighter again", function(w) w:role("DAMAGER") end },
        { "a tall bar and a tall rail", function(w)
            w.DUI:Set("Nameplates", "height", 24)
            w:put("plates", "Rail", "Rail height (px)", 40)
        end },
        { "titles in a dungeon", dungeon(true) },
        { "the rail off, titles in a dungeon", function(w) w:put("plates", "Rail", "Name rail", false) end },
        { "the rail off, out of it", dungeon(false) },
        { "names and levels that follow Global appearance", function(w)
            w:put("plates", "Rail", "Name rail", true)
            follow(w, { nameSize = true, nameColor = true, levelSize = true }, 19, { 0.1, 0.2, 0.9 })
        end, function(w) follow(w) end },
    },
}

local function platePage(o)
    local p = setmetatable(o, { __index = plates })
    local why = {}
    for path, e in pairs(plates.excused) do why[path] = e end
    for _, key in ipairs(AURAS) do
        local paper = { "a debuff's paper", "an aura; the mobs carry none" }
        why["PenUltimateUI:plates." .. key] = paper
        if o.set then why["PenUltimateUI:plates." .. o.set .. "." .. key] = paper end
    end
    why["PenUltimateUI:plates." .. (o.set or "target") .. ".globalFollow"] = { "a setting", "the marks of Use global; the state with names that follow is them" }
    p.excused = excused(why)
    p.load = function() return require("plates_parity").load({ class = "ROGUE", module = true, points = true }) end
    return p
end

-- The other plates and the target's, each with every setting on the three mobs; and the target's tab of points with
-- its own.

R.other = platePage({ name = "nameplates, other plates", files_as = "plates_other", shares = 10, tab = "Body", set = "other", setup = function(w) w:edit("other") end })
R.target = platePage({ name = "nameplates, target plates", files_as = "plates_target", shares = 12, tab = "Body", setup = function(w) w:edit("target") end })
R.points = platePage({ name = "nameplates, the target's points", files_as = "plates_points", shares = 1, tab = "Combo points", elsewhere = R.target,
    only = function(path) return path:lower():find("combo") ~= nil end })

-- The points' pairs are every setting's, on one mob.

R.pointsPairs = platePage({ tab = "Combo points" })

-- The other plates' pairs that the target's do not try: what sizes, dims and colors one that is no target.

R.otherPairs = platePage({ tab = "Body", set = "other", setup = function(w) w:edit("other") end, only = function(path)
    return path:find("[tT]hreat") or path:find("[qQ]uest") or path:find("others") or path:find("dim") or path:find("targetScale")
        or path:find("Bar$") or path:find("^Nameplates:scale$") or path:find("^Nameplates:width$") or path:find("^Nameplates:height$")
end })

return R
