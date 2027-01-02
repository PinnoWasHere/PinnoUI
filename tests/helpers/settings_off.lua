local stub = require("stub")
local BW = require("bagworld")

-- The walk of the Settings pages with their module off (DECISIONS D15 Q4, D28): every row takes an edit, but
-- the ones that rest with the module on too. RESTS lists every other row that waits, with why. A row that rests
-- off and not on, and is not listed, fails; so does a listed one that no longer waits.

local M = {}

local ALL = { "module", "actionbars", "buffs", "nameplates", "tooltip", "qol", "chat", "infopanel", "quests", "procs", "bags", "auctionhouse" }

M.RESTS = {
    target = { ["Visibility / Friendly range spell"] = "the test's character has one spell to pick" },
    profiles = { ["Profiles / ?"] = "the list of setups has the test's one", ["Daylight UI profiles / Profile"] = "the test has one profile",
        ["Daylight UI profiles / Controller mode"] = "each character's own switch, which names no default" },
    general = { ["Scale and motion / Daylight UI's language"] = "a list with no default to go back to",
        ["Scale and motion / UI scale"] = "the game's own setting", ["Fading / Settings for"] = "it picks which rows show",
        ["Fading / Settings for #2"] = "it picks which rows show", ["Fading / Settings for #4"] = "it picks which rows show",
        ["Fading / Settings for #6"] = "it picks which rows show" },
    questtracker = { ["Behavior / Track new quests automatically"] = "the game keeps it, and the test has no such setting" },
    minimap = { ["Buttons and tracking / Minimap icon size"] = "Edit Mode keeps it, and the test has none",
        ["Buttons and tracking / Rotate as you turn"] = "the game keeps it, and the test has no such setting" },
    tooltips = { ["What cards show / Settings for"] = "it picks which rows show", ["What cards show / Settings for #2"] = "it picks which rows show" },
    xp = { ["Appearance / Settings for"] = "it picks which bar's rows show" },
    chat = { ["Second panel / Second chat panel"] = "Daylight UI's own switch, which names no default" },
    plates = { ["Special mobs / Settings for"] = "it picks which rows show" },
    party = { ["Targets / Settings for"] = "it picks which rows show" },
    allunits = { ["Range and leader tools / Range spell"] = "the test's character has one spell to pick", ["Range and leader tools / Settings for"] = "it picks which rows show" },
    cooldowns = { ["Layout / Talent set 1 cooldown layout"] = "the test's character has no layouts to pick",
        ["Layout / Talent set 2 cooldown layout"] = "the test's character has no layouts to pick",
        ["Icons / Use my layout on this character"] = "each character's own switch, which names no default",
        ["Icons / Copy look from"] = "a pick runs the copy and shows no value of its own" },
    personal = { ["Bars and text / Settings for"] = "it picks which rows show" },
    procs = { ["Alerts / Alert"] = "it picks which alert the rows are for" },
    raid = { ["General / Copy from"] = "a pick runs the copy and shows no value of its own" },
}

-- Retail's cooldown layouts and profiles go by specialization: a shaman's three.
if os.getenv("PENULTIMATEUI_GAME") == "retail" then
    for i = 1, 3 do M.RESTS.cooldowns["Layout / Spec " .. i .. " cooldown layout"] = "the test's character has no layouts to pick" end
    M.RESTS.cooldowns["Layout / Talent set 1 cooldown layout"], M.RESTS.cooldowns["Layout / Talent set 2 cooldown layout"] = nil, nil
    for name, color in pairs({ Elemental = "|cfffa9452", Enhancement = "|cff7aadff", Restoration = "|cff5cd6b3" }) do
        M.RESTS.profiles["Daylight UI profiles / " .. color .. name .. "|r"] = "a specialization's own profile, which names no default"
    end
end

local function mob(name, class, player)
    return { name = name, class = class, isPlayer = player, health = 640, maxHealth = 1000, pct = 64, mana = 300,
        maxMana = 500, power = 30, maxPower = 100, powerType = 0, powerToken = "MANA", level = 60, reaction = player and 5 or 2,
        guid = (player and "Player-1-0000" or "Creature-0-1-1-1-1-0000") .. name:upper() }
end

-- The game's chat colors, kept as it keeps them.
local function chatColors()
    ChatTypeInfo = setmetatable({}, { __index = function(t, kind)
        t[kind] = { r = 1, g = 1, b = 1 }
        return t[kind]
    end })
    ChangeChatColor = function(kind, r, g, b) ChatTypeInfo[kind] = { r = r, g = g, b = b } end
end

-- PenUltimate UI after a login. path: the page's switch, saved on or off before it. master false: PenUltimate UI's own
-- is saved off.
function M.world(path, on, master)
    local spec = { login = false, before = function()
        BW.world()()
        stub.SetScreen(2560, 1440, 0.64)
        chatColors()
        stub.units.player = mob("Pinno", "SHAMAN", true)
        stub.units.target = mob("Sapper", "WARRIOR", false)
        stub.units.targettarget = mob("Briscol", "SHAMAN", true)
        stub.units.focus = mob("Frost", "MAGE", true)
        stub.units.focustarget = mob("Briscol", "SHAMAN", true)
        stub.units.pet = mob("Dusk", "WARRIOR", false)
        stub.units.arena1 = mob("Dalinar", "WARRIOR", true)
    end }
    for _, name in ipairs(ALL) do spec[name] = true end
    local DUI, ns = stub.LoadPlugin(spec)
    local modules = DUI.DB.Active().modules
    modules.PenUltimateUI = modules.PenUltimateUI or {}
    if path then DUI.DB.SetPath(modules.PenUltimateUI, path, on) end
    if master == false then modules.PenUltimateUI.enabled = false end
    stub.FireEvent("PLAYER_LOGIN")
    DUI:Set("InfoPanel", "meter.enabled", true)
    DUI:Set("InfoPanel", "threat.enabled", true)
    for _ = 1, 3 do stub.RunTimers() end
    ns.Workspace.StepAhead = function() return false end
    return ns, DUI
end

function M.label(c)
    return c.label and T.label(c) or c.text and c.text.GetText and c.text:GetText() or "?"
end

local function rests(c)
    local d = c.o.disabled
    if type(d) == "function" then return d() == true end
    return d == true
end
M.Rests = rests

local function hides(c) return c.o.hidden ~= nil and c.o.hidden() == true end
M.Hides = hides

-- Whether control c holds a setting of PenUltimate UI's own: setting it again to what it shows writes through no
-- setting call of Daylight UI's.
function M.Mine(ns, c)
    if not (c.o.get and c.o.set) or c.kind == "field" then return false end
    local D, DUI, theirs = ns.Daylight, ns.DUI, false
    local set, put, row = D.SetSetting, DUI.Set, D.Rows.Set
    D.SetSetting = function() theirs = true return false end
    D.Rows.Set = D.SetSetting
    DUI.Set = function() theirs = true return false end
    c.o.set(c.o.get())
    D.SetSetting, DUI.Set, D.Rows.Set = set, put, row
    return not theirs
end

-- Calls f(name, control) for each control of page id, tab by tab, in order. name tells the tab, the label and
-- which one of that label.
function M.each(ns, id, f)
    local W = ns.Workspace
    W.Open(id)
    for i, tab in ipairs(W.TabLabels(id)) do
        W.SelectTab(i)
        local seen = {}
        for _, row in ipairs(W.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.o and c.kind ~= "note" then
                    local name = tab .. " / " .. M.label(c)
                    seen[name] = (seen[name] or 0) + 1
                    if seen[name] > 1 then name = name .. " #" .. seen[name] end
                    f(name, c)
                end
            end
        end
    end
end

function M.text(v)
    if type(v) ~= "table" then return type(v) == "number" and ("%.4f"):format(v) or tostring(v) end
    local out = {}
    for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. M.text(x) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

-- Another value than the control's own, or nil when it has none to give.
local function another(c)
    local o, v = c.o, c.o.get()
    if c.kind == "slider" or c.kind == "stepper" then
        local lo, hi, step = o.min or 0, o.max or 100, o.step or 1
        local to = (tonumber(v) or lo) + 2 * step
        if to > hi then to = (tonumber(v) or hi) - 2 * step end
        if to < lo then to = v == lo and hi or lo end
        return to
    elseif c.kind == "check" or c.kind == "switch" then
        return v ~= true
    elseif c.kind == "swatch" then
        return type(v) == "table" and math.abs(v[1] - 0.13) < 0.01 and { 0.71, 0.22, 0.4 } or { 0.13, 0.57, 0.91 }
    elseif c.kind == "field" then
        return "Another"
    elseif o.choices then
        for _, ch in ipairs(o.choices()) do if M.text(ch[1]) ~= M.text(v) then return ch[1] end end
    end
end
M.Another = another

-- Gives control c another value through its own path, says what is wrong or nil, and puts the value back.
function M.edit(ns, c)
    if not (c.o.get and c.o.set) then return nil end
    local was, to = c.o.get(), another(c)
    if to == nil then return "no other value to pick" end
    was = type(was) == "table" and { was[1], was[2], was[3] } or was
    local reset = c.o.reset
    local plain = reset ~= nil and reset.isDefault() == true
    local change, theGames = ChangeChatColor, false
    ChangeChatColor = function(...) theGames = true return change(...) end
    ns.Controls.Set(c, to)
    ChangeChatColor = change
    local now = c.o.get()
    if M.text(now) == M.text(was) then return "an edit to " .. M.text(to) .. " left " .. M.text(was) end
    if not plain then
        local stuck
        if reset and not theGames then
            reset.run()
            stuck = reset.isDefault() ~= true
        end
        c.o.set(was)
        return stuck and "a click on its reset mark leaves the mark lit" or nil
    end

    -- The game keeps a message color itself and tells no default of it.

    if theGames then c.o.set(was) return end
    if reset.isDefault() then
        c.o.set(was)
        return "no reset mark after the edit"
    end
    reset.run()
    if M.text(c.o.get()) ~= M.text(was) then return "its reset gave " .. M.text(c.o.get()) .. ", not " .. M.text(was) end
end

-- Every page and its module's switch. false: it has none, and is walked with PenUltimate UI off.
M.PAGES = { general = false, life = false, questtracker = false, questjournal = false, character = false, bags = false, npc = false, auction = false,
    profiles = false, databar = false, datatexts = false, loot = false, flight = false, allunits = false, cooldowns = false, personal = false, procs = false, player = "player.enabled", target = "target.enabled",
    targettarget = "targettarget.enabled", focus = "focus.enabled", focustarget = "focustarget.enabled", pet = "pet.enabled", arena = "arena.enabled", boss = "boss.enabled", party = "party.enabled", raid = "raid.enabled", healermana = "healerMana.enabled",
    portraits = "portraits.enabled", totems = "totems.enabled", druidbars = "druidBars.enabled", plates = "plates.enabled",
    actionbars = "actionbars.enabled", buffs = "buffs.enabled", minimap = "minimap.enabled", xp = "xp.enabled", meters = "meter.enabled", threat = "threat.enabled",
    chat = "chat.enabled", tooltips = "tooltips.enabled", banners = "banners.enabled", windows = "windows.enabled",
    afk = "afk.enabled", combattext = "combattext.enabled" }

-- The walk of page id: its rows with the module on, then off from the login. least: the fewest rows it must meet.
-- look and setup(ns): a state chosen first, for rows that act only in it.
function M.walk(id, least, look, setup)
    local path = M.PAGES[id]
    setup = setup or function() end
    T.test("settings while off: every row of " .. id .. (look and " in " .. look or "") .. " takes an edit", function()
        local ns = M.world(path, true)
        setup(ns)
        local resting = {}
        -- A row that rules the plates PenUltimate UI leaves alone is named for them only while the module is on.
        M.each(ns, id, function(name, c) resting[name:gsub(" %(other plates%)", "")] = rests(c) or hides(c) end)
        ns.Workspace.Close()

        ns = M.world(path, false, path and true)
        local switch = path or "enabled"
        T.eq(ns.IsOn(switch), false, "the module is off")
        ns.Daylight.Meter.AddWindow(ns.Daylight.Meter.Presets()[1][1])
        setup(ns)
        local seen, bad, listed = 0, {}, {}
        for name in pairs(M.RESTS[id] or {}) do listed[name] = true end
        M.each(ns, id, function(name, c)
            seen = seen + 1
            local why = (M.RESTS[id] or {})[name]
            if hides(c) then return end
            if rests(c) then
                if why then listed[name] = nil
                elseif not resting[name] then bad[#bad + 1] = name .. ": rests while the module is off" end
                return
            end
            local wrong = M.edit(ns, c)
            if wrong then
                if why then listed[name] = nil else bad[#bad + 1] = name .. ": " .. wrong end
            end
        end)
        for name in pairs(listed) do bad[#bad + 1] = name .. ": listed as waiting, and takes an edit" end
        T.eq(ns.IsOn(switch), false, "the module is still off")
        ns.Workspace.Close()
        T.truthy(seen >= least, seen .. " rows")
        T.eq(#bad .. "\n  " .. table.concat(bad, "\n  "), "0\n  ")
    end)
end

return M
