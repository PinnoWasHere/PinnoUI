local stub = require("stub")
local R = require("reach")

-- Every shell Daylight UI makes in the fake game with all its modules, walked with each of PenUltimate UI's modules on and off and each stand-in
-- taken and given back (docs/tasks/global-shell.yaml, fix1). Each box wears the shared look once, or is left out by a row with its reason:
-- never both, never neither. A box of a maker MAKERS does not name fails the walk, so a new kind of box is looked at before it ships.

local WORLDS = { "charworld", "questworld", "bagworld", "npcworld", "craftworld", "bookworld", "guildworld", "socialworld", "inspectworld",
    "mailworld", "lfgworld", "legacyworld", "panelworld" }

-- A box's maker (Daylight UI's file and the function that calls Style.Shell) -> the answers it can have: "dressed", or a row of
-- Shells.LEFT_OUT.
local MAKERS = {
    ["a plugin (API.Skin)"] = "dressed",
    ["Book/Spells.lua makeCell"] = "window",
    ["Character/Sets.lua Build"] = "dressed",
    ["Character/Slots.lua Edge"] = "window dressed",
    ["Character/Window.lua Build"] = "window",
    ["DaylightUI_ActionBars/Bars.lua PaintBack"] = "panels dressed",
    ["DaylightUI_ActionBars/Menus.lua SkinMicro"] = "dressed",
    ["DaylightUI_ActionBars/Skin.lua applyLook"] = "actions",
    ["DaylightUI_Bags/Items.lua Frame"] = "slots",
    ["DaylightUI_Bags/Slots.lua NewStrip"] = "window",
    ["DaylightUI_Bags/Window.lua Create"] = "window",
    ["DaylightUI_Buffs/Bar.lua Create"] = "buffs dressed",
    ["DaylightUI_Chat/Box.lua BuildSide"] = "chat dressed",
    ["DaylightUI_Chat/Chat.lua buildPanel"] = "chat dressed",
    ["DaylightUI_InfoPanel/DataBar.lua Build"] = "dressed",
    ["DaylightUI_InfoPanel/Drawer.lua build"] = "dressed",
    ["DaylightUI_InfoPanel/Minimap.lua DressButton"] = "dressed",
    ["DaylightUI_InfoPanel/Panel.lua Build"] = "minimap meter dressed",
    ["DaylightUI_InfoPanel/ThreatMeter.lua Build"] = "threat dressed",
    ["DaylightUI_InfoPanel/XPBar.lua Build"] = "dressed",
    ["DaylightUI_QoL/Flight.lua build"] = "dressed",
    ["DaylightUI_QoL/LootFeed.lua makeRow"] = "loot",
    ["DaylightUI_Quests/Tracker.lua FitBox"] = "window",
    ["DaylightUI_Skins/Kit.lua Shell"] = "dressed",
    ["DaylightUI_Skins/Packs/Addons/PrettyTooltip.lua Dress"] = "pretty",
    ["DaylightUI_Skins/Packs/Addons/PrettyTooltip.lua Tag"] = "pretty",
    ["DaylightUI_Skins/Rolls/Card.lua New"] = "dressed",
    ["DaylightUI_UnitFrames/ArenaParts.lua icon"] = "arena dressed",
    ["DaylightUI_UnitFrames/CastBar.lua Create"] = "units arena dressed",
    ["DaylightUI_UnitFrames/DruidBars.lua makeRow"] = "units",
    ["DaylightUI_UnitFrames/Happiness.lua Create"] = "units",
    ["DaylightUI_UnitFrames/Leader.lua build"] = "dressed",
    ["DaylightUI_UnitFrames/Leader.lua markButton"] = "dressed",
    ["DaylightUI_UnitFrames/Personal.lua makeBody"] = "personal dressed",
    ["DaylightUI_UnitFrames/PowerBar.lua Create"] = "units",
    ["DaylightUI_UnitFrames/PowerBar.lua CreateLine"] = "units arena dressed",
    ["DaylightUI_UnitFrames/Resources.lua makePip"] = "units own dressed",
    ["DaylightUI_UnitFrames/Swing.lua createRow"] = "units",
    ["DaylightUI_UnitFrames/UnitFrames.lua Create"] = "units arena focustarget dressed",
    ["DaylightUI_UnitFrames/UnitFrames.lua CreateThreatTag"] = "units",
    ["InstallerChrome.lua Plaque"] = "options",
    ["InstallerUI.lua build"] = "dressed",
    ["Npc/Shop.lua lastStrip"] = "window",
    ["Options/Widgets.lua HeroButton"] = "options",
    ["Options/Widgets.lua Tag"] = "options",
    ["Tour.lua buildCard"] = "dressed",
    ["Tour.lua buildToast"] = "dressed",
    ["Windows/Frame.lua New"] = "window dressed",
    ["Windows/Side.lua Side"] = "dressed",
}

-- quests: what the fake game's quest log holds (questworld).
local function load(quests)
    local made = {}
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, buffs = true, skins = true, bags = true, nameplates = true,
        tooltip = true, procs = true, qol = true, chat = true, infopanel = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        for _, name in ipairs(WORLDS) do
            local w = require(name)
            if name == "panelworld" then w.world() else w.world(name == "questworld" and quests or {})() end
        end
    end, after = function(DUI)
        local shell = DUI.Style.Shell
        DUI.Style.Shell = function(f, opts)
            local fresh = f ~= nil and DUI.Style.GetShell(f) == nil
            local s = shell(f, opts)
            if fresh and s then
                local i = debug.getinfo(2, "Sn")     -- the fake game calls a hooked function, here Kit.Shell, by the name orig
                made[s] = i.source:find("test_shells_walk", 1, true) and "a plugin (API.Skin)" or i.source:gsub("\\", "/"):gsub("^.*/DaylightUI/", "") .. " " .. (i.name == "orig" and "Shell" or i.name or "main")
            end
            return s
        end
    end })
    stub.RunTimers()
    return DUI, ns, made
end

-- More boxes: a plugin's, an action bar's background, the loot rows, a roll card, the equipment sets, the tour's card, a side of a tooltip
-- addon with its Equipped tab.
local function more(DUI)
    local f = CreateFrame("Frame", "SomePlugin", UIParent)
    f:SetSize(200, 80)
    DUI.API.Skin(f)
    DUI:Set("ActionBars", "look.back", true)
    stub.RunTimers()
    DUI:GetModule("QoL").ns.LootFeed.Preview()
    stub.skins.RollCard.New(UIParent)
    DUI:GetModule("Character").ns.Sets.Build()
    DUI.Tour.Build()
    local PW = require("prettyworld")
    local panel = PW.NewPanel()
    PW.Render(panel, { 1, 0.4, 0.1 }, { 0.2, 0.4, 1 }, { tag = true })
    stub.skins.PrettySkin.Dress(panel, { key = "prettytooltip" })
    stub.RunTimers()
end

local SETS = { "border", "fillet", "slantFill", "lineSlant", "band", "bandCap", "bandSlant", "shadow" }

-- How many of Daylight UI's own pieces show on shell s.
local function theirs(s)
    local n = 0
    for _, t in pairs({ s.bg or false, s.lit or false, s.bevelTop or false, s.bevelBottom or false }) do if t and t:IsShown() then n = n + 1 end end
    for _, set in ipairs(SETS) do
        for _, t in pairs(s[set] or {}) do if t:IsShown() then n = n + 1 end end
    end
    return n
end

-- How many of PenUltimate UI's pieces show on shell s.
local function ours(ns, s)
    local b, n = ns.Shells.Box(s), 0
    if not b then return 0 end
    for _, k in ipairs({ "back", "top", "bottom", "left", "right" }) do if b[k]:IsShown() then n = n + 1 end end
    for _, set in ipairs({ b.ends, { b.shade.top, b.shade.bottom } }) do
        for _, t in pairs(set) do if t:IsShown() then n = n + 1 end end
    end
    return n
end

-- Every box is dressed once or left out by its row, or, hidden, waits to be dressed as it shows. Returns answer -> how many.
local function walk(DUI, ns, made, when)
    local count, wrong = {}, {}
    local function bad(s, what) wrong[#wrong + 1] = when .. ": " .. tostring(made[s]) .. " " .. what end
    for s in DUI.Style.Shells() do
        local row, on = ns.Shells.Why(s), ns.Shells.On(s)
        local answer = row and row.id or "dressed"
        count[answer] = (count[answer] or 0) + 1
        local may = MAKERS[made[s]]
        if not may then
            bad(s, "is a kind of box no rule knows: look at it, then name it in MAKERS")
        elseif not (" " .. may .. " "):find(" " .. answer .. " ", 1, true) then
            bad(s, "is " .. answer .. ", not " .. may)
        end
        if row then
            if #row.why < 20 then bad(s, "has no reason") end
            if on or ours(ns, s) > 0 then bad(s, "is left out (" .. row.id .. ") and dressed") end
        elseif on then
            if theirs(s) > 0 then bad(s, "is dressed and shows Daylight UI's pieces") end
        elseif s:IsVisible() or not s.dirty then
            bad(s, "is neither dressed nor left out")
        end
    end
    T.eq(table.concat(wrong, "\n"), "", when)
    return count
end

T.test("walk: every box is dressed once or left out with a reason, through every module and every stand-in", function()
    local DUI, ns, made = load()
    local before = #stub.errors
    R.set(ns, "enabled", true)
    more(DUI)
    walk(DUI, ns, made, "the windows on")

    local names = {}
    for key, d in pairs(ns.DEFAULTS) do if type(d) == "table" and d.enabled ~= nil and key ~= "windows" then names[#names + 1] = key end end
    table.sort(names)
    T.truthy(#names >= 18, "PenUltimate UI's modules")
    local function switch(key, v)
        ns.Daylight.SetOwn(key .. ".enabled", v)
        stub.RunTimers()
        stub.RunTimers()
    end
    local seen = {}
    for _, key in ipairs(names) do
        local was = ns.Get(key .. ".enabled")
        for _, v in ipairs({ not was, was }) do
            switch(key, v)
            for answer in pairs(walk(DUI, ns, made, key .. (v and " on" or " off"))) do seen[answer] = true end
        end
    end

    -- Each stand-in: the player switches Daylight UI's own back on, then PenUltimate UI takes it again.
    local stood = 0
    for what, path in pairs({ threat = "threat.enabled", ["meter:main"] = "meter.enabled", xpbar = "xp.enabled" }) do
        T.truthy(ns.Daylight.Holds(what), "PenUltimate UI holds " .. what)
        DUI:Set("InfoPanel", path, true)
        stub.RunTimers()
        T.falsy(ns.Daylight.Holds(what), what .. " given back")
        walk(DUI, ns, made, what .. " given back")
        local module = what == "threat" and "threat" or what == "xpbar" and "xp" or "meter"
        switch(module, false)
        switch(module, true)
        T.truthy(ns.Daylight.Holds(what), what .. " taken again")
        walk(DUI, ns, made, what .. " taken again")
        stood = stood + 1
    end
    T.eq(stood, 3, "the stand-ins walked")

    for _, path in ipairs({ "xp.detached", "meter.detached" }) do
        for _, v in ipairs({ true, false }) do
            DUI:Set("InfoPanel", path, v)
            stub.RunTimers()
            walk(DUI, ns, made, path .. " " .. tostring(v))
        end
    end
    R.set(ns, "otherOn", false)
    for s in DUI.Style.Shells() do T.eq(ours(ns, s), 0, "off: nothing of PenUltimate UI's on " .. tostring(made[s])) end
    for _, id in ipairs({ "slots", "window", "pretty", "options", "units", "panels", "actions", "buffs", "chat", "threat", "meter", "minimap" }) do
        T.truthy(seen[id], "a box left out by " .. id .. " was walked")
    end
    for i = before + 1, #stub.errors do error(tostring(stub.errors[i]), 0) end
end)

-- Whether the box button b sits in wears PenUltimate UI's look as it is drawn now, by the nearest frame with one: a window's body (Windows.lua) or a
-- shell (Shells.lua), and that frame's name. A piece inside a window goes by the window. nil: another part of PenUltimate UI holds the box, or it is
-- Daylight UI's settings or setup, whose window wears the look and whose controls do not, or b is on the page the journal does not show (the
-- journal has one body, the shown page's).
local function boxWorn(DUI, ns, b, page)
    local seen = b:IsVisible()
    while b do
        local name, body, s = b:GetName(), ns.Windows.Body(b), DUI.Style.GetShell(b)
        if b == page then return ns.Get("windows.otherOn") == true, "the quest page" end
        if name == "DaylightUIOptions" or name == "DaylightUIInstaller" then return nil, name end
        if body and (seen or name ~= "DaylightUIQuestJournal") then return body:IsShown() == true, name end
        local row = s and ns.Shells.Why(s)
        if s and not row then return true, name end
        if row and row.id ~= "window" or body then return nil, name end
        b = b:GetParent()
    end
    return true, "no box"
end

T.test("walk: every button wears the look of the box it sits in, with each window's switch off in turn", function()
    local Q = require("quests_world")
    local DUI, ns = load({ quests = Q.QUESTS, zone = "Elwynn Forest", map = true })
    R.set(ns, "enabled", true)
    more(DUI)
    local J = DUI:GetModule("Quests").ns.Journal
    Q.open(DUI:GetModule("Quests").ns)
    J.ShowQuest(1)
    for name in pairs(ns.Style.WINDOW.hosts) do if _G[name] then _G[name]:Show() end end
    Q.settle()

    -- One button more in every window there is: a page not filled in this fake game has few of its own.

    local page = J.frame.quest
    for name in pairs(ns.Style.WINDOW.hosts) do
        if ns.Windows.Body(_G[name] or {}) then DUI.Widgets.Button(_G[name], name) end
    end
    DUI.Widgets.Button(page, "page")
    DUI.Widgets.Button(J.frame.list, "list")
    Q.settle()
    local function check(when)
        local wrong, seen, f = {}, {}, EnumerateFrames()
        while f do
            if (ns.WindowButtons.Why(f) or ns.WindowButtons.On(f)) and not ns.Windows.Kit.HasButton(f) then
                local worn, name = boxWorn(DUI, ns, f, page)
                seen[name or "none"] = (seen[name or "none"] or 0) + 1
                if worn ~= nil and ns.WindowButtons.On(f) ~= worn then
                    wrong[#wrong + 1] = ("%s: a button in %s is %s"):format(when, tostring(name), worn and "Daylight UI's" or "PenUltimate UI's")
                end
            end
            f = EnumerateFrames(f)
        end
        T.eq(table.concat(wrong, "\n"), "", when)
        return seen
    end
    local seen = check("all on")
    for _, name in ipairs({ "the quest page", "DaylightUIQuestTracker", "DaylightUICharacter", "DaylightUICharacterSets", "DaylightUIBag",
        "DaylightUINpc", "DaylightUISocial", "WorldMapFrame", "DaylightUILfg" }) do T.truthy(seen[name], "a button in " .. name) end
    for _, w in ipairs(ns.Style.WINDOW.switches) do
        if w[1] == "map" then J.ShowList() Q.settle() end
        if w[1] == "tracker" then J.ShowQuest(1) Q.settle() end
        if w[1] ~= "other" then
            for _, v in ipairs({ false, true }) do
                R.set(ns, w[1] .. "On", v)
                for _ = 1, 5 do stub.RunTimers() end
                check(w[1] .. (v and " on again" or " off"))
            end
        end
    end
end)
