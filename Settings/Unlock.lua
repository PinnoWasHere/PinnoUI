-- Unlock and test mode, one piece once (D33, docs/tasks/lane-look-unlock.yaml). /pui unlock shows the handles of PinnoUI's pieces and of
-- Daylight UI's pieces PinnoUI draws. /dui unlock shows those and the rest. /pui test shows PinnoUI's samples alone, and /dui test all.
--
-- The modes are Daylight UI's: its movers, grid, snapping, bar and editor. Only which handles and samples show is decided here, from the two
-- tables below. A Daylight UI mover neither names keeps its handle in /dui unlock, another plugin's too. With PinnoUI off every handle shows.

local _, ns = ...
if not ns.ready then return end

local Daylight, Layout, Style = ns.Daylight, ns.Layout, ns.Style

local Unlock = {}
ns.Unlock = Unlock

-- == Which piece is whose ==

-- What PinnoUI stands in for (Daylight.Holds) -> Daylight UI's movers that move nothing on the screen meanwhile. Daylight UI's focus cast bar
-- is not here: on a place of its own it stays on the screen beside PinnoUI's focus (Focus.lua). A meter window's mover is told by its key.
local STOOD = {
    player = { "unitframes.player", "unitframes.playerPower", "unitframes.playerPortrait" },
    playerCastbar = { "unitframes.playerCastbar" },
    swing = { "unitframes.swing", "unitframes.swingMain", "unitframes.swingOff", "unitframes.swingRanged" },
    target = { "unitframes.target", "unitframes.targetPower", "unitframes.targetPortrait", "unitframes.targetThreat" },
    targetCastbar = { "unitframes.targetCastbar" },
    targettarget = { "unitframes.targettarget" },
    focus = { "unitframes.focus", "unitframes.focusPower", "unitframes.focusPortrait" },
    focustarget = { "unitframes.focustarget" },
    pet = { "unitframes.pet" },
    party = { "unitframes.party" },
    raid = { "unitframes.raid", "unitframes.raid20", "unitframes.raid40" },
    arena = { "unitframes.arena" },
    boss = { "unitframes.boss" },
    healermana = { "unitframes.healermana" },
    xpbar = { "infopanel.xp" },
    threat = { "infopanel.threat" },
}

local function banner(id) return function() return ns.Banners.State(id) == "on" end end
local function always() return true end

-- Daylight UI's pieces PinnoUI draws while on(): their movers, and their parts of test mode. A piece with the shared border or button look
-- alone (Pet Target, the bars, a window) is not replaced and is not here: its handle stays in /dui unlock.
local WORN = {
    { on = function() return ns.ChatPanel.State() == "taken" end, movers = { "chat", "chat.side" } },
    { on = function() return ns.Minimap.State() == "on" end, movers = { "infopanel" }, tests = { "datatexts" } },
    { on = always, movers = { "infopanel.databar" } },
    { on = function() return ns.Windows.State() == "on" and ns.Switch("windows." .. Style.WindowSwitch("tracker"), true) end,
        movers = { "infopanel.tracker", "quests.tracker" } },
    { on = function() return ns.Shells.State() == "on" end, movers = { "qol.loot" }, tests = { "loot" } },
    { on = function() return ns.Totems.State() == "on" end, movers = { "actionbars.totemtimers" } },
    { on = function() return ns.Druid.State() == "on" end, movers = { "unitframes.druidBars" } },
    { on = function() return ns.Combo.State() == "on" end, movers = { "unitframes.combo" }, tests = { "combo" } },
    { on = function() return ns.AfkLook.On() end, movers = { "qol.afk" } },
    { on = banner("level"), movers = { "qol.levelup" } },
    { on = banner("zone"), movers = { "qol.zone" }, tests = { "zone" } },
    { on = banner("rep"), movers = { "qol.rep" } },
    { on = banner("death"), movers = { "qol.lastlight" }, tests = { "lastlight" } },
    { on = banner("flight"), movers = { "qol.welcome" } },
    { on = banner("quest"), movers = { "quests.progress" }, tests = { "questprogress" } },
    { on = banner("pull"), movers = { "unitframes.pull" } },
    { on = function() return ns.ShortMessages.On() end, movers = { "combattext.hits", "combattext.heals", "combattext.notes" } },

    -- The rows of the samples PinnoUI draws of its own frames follow this checkbox of Daylight UI's (UnitSamples.lua).

    { on = always, tests = { "auras" } },
}

local pieceOf, wornBy, testBy = {}, {}, {}
for piece, keys in pairs(STOOD) do for _, key in ipairs(keys) do pieceOf[key] = piece end end
for _, row in ipairs(WORN) do
    for _, key in ipairs(row.movers or {}) do wornBy[key] = row end
    for _, id in ipairs(row.tests or {}) do testBy[id] = row end
end

local MINE = "^plugin%.PinnoUI%."

-- Whose mover key is: "pinno" (moved in either unlock), "daylight" (in /dui unlock) or "none" (nothing of it is on the screen).
function Unlock.Of(key)
    if key:find(MINE) then return "pinno" end
    local id = key:match("^infopanel%.meter%.(.+)$") or key == "infopanel.meter" and "main"
    local piece = id and "meter:" .. id or pieceOf[key]
    if piece and Daylight.Holds(piece) then return "none" end

    -- A place of Daylight UI's combat text where nothing shows while PinnoUI draws the numbers.

    local at = key:match("^combattext%.(%a+)$")
    if at and ns.ModuleOn("combattext") and not Daylight.CombatText.Says(at) then return "none" end
    local row = wornBy[key]
    return row and row.on() and "pinno" or "daylight"
end

-- == Unlock mode ==

local ONLY, ALL = "PinnoUI only", "All frames"    -- the bar's button: what a click shows

local alone = false                                 -- PinnoUI's handles alone, as /pui unlock has them
local asked = false                                 -- /pui is turning unlock mode on
local answers = {}                                  -- mover key -> what Unlock.Of answered, while unlocked

local function shows(key)
    if not ns.IsOn("enabled") then return true end
    local whose = Unlock.Of(key)
    return whose == "pinno" or whose == "daylight" and not alone
end
local filtered = Daylight.Mover.Filter(shows, function(key) return Unlock.Of(key) ~= "none" end)

local function snapshot()
    local out = { on = ns.IsOn("enabled") }
    for _, key in ipairs(Daylight.Mover.Keys()) do out[key] = Unlock.Of(key) end
    return out
end

local face = function() end
local telling = false                               -- RecheckAll tells everyone unlock mode is on, this file too

local function redraw()
    answers = snapshot()
    face(alone and ALL or ONLY)
    telling = true
    Daylight.Mover.RecheckAll()
    telling = false
end

local function show(only)
    alone = only
    redraw()
end

if filtered then
    face = Daylight.Mover.BarButton(ONLY, function() return ns.IsOn("enabled") end, function()
        if ns.IsOn("enabled") then show(not alone) end
    end)
end

-- A piece taken, given back or switched while unlocked changes hands on the next frame.
local due = false
local function later()
    if due or not (filtered and Daylight.Unlocked()) then return end
    due = true
    C_Timer.After(0, function()
        due = false
        if Daylight.Unlocked() and not Layout.Same(answers, snapshot()) then redraw() end
    end)
end

ns.me.On("UnlockChanged", function(on)
    if telling or not filtered then return end
    if on ~= true then
        alone = false
        return
    end

    -- /dui unlock typed in /pui unlock shows both.

    if not asked and alone then return show(false) end
    answers = snapshot()
    face(alone and ALL or ONLY)
end)
ns.me.On("SettingChanged", later)
Daylight.OnHeld(later)

local function unlock()
    if filtered and Daylight.Unlocked() then
        if not alone then show(true) end
        return
    end
    alone, asked = true, true
    if not Daylight.Mover.Unlock() then alone = false end
    asked = false
end

-- Shows PinnoUI's handles, or is done moving.
function Unlock.Toggle()
    if Daylight.Unlocked() then return Daylight.Mover.Lock() end
    unlock()
end

-- == Test mode ==

local testing = "all"                               -- whose samples show

-- Whether test part id is one of PinnoUI's pieces.
function Unlock.Tests(id)
    if type(id) ~= "string" then return false end
    return id:find(MINE) ~= nil or testBy[id] ~= nil and testBy[id].on()
end

local tests = Daylight.FilterTests(function(id) return testing == "all" or Unlock.Tests(id) end)

ns.me.On("TestModeChanged", function(on) if on ~= true then testing = "all" end end)

local function test(raid)
    local on, big = Daylight.Testing()
    local same = on and testing == "pinno" and big == raid
    if on then Daylight.SetTesting(false) end
    if same then return end
    testing = tests and ns.IsOn("enabled") and "pinno" or "all"
    if not Daylight.SetTesting(true, raid) then testing = "all" end
end

-- == /pui <words> ==

local HELP = {
    "`/pui` - the settings",
    "`/pui unlock` - move PinnoUI's frames alone (`/dui unlock`: every frame)",
    "`/pui lock` - finish moving",
    "`/pui test` - samples of PinnoUI's frames (`/pui test raid`: with a raid of forty)",
    "`/pui back` - undo the last profile switch",
}

local COMMANDS = {
    unlock = unlock,
    lock = Daylight.Mover.Lock,
    test = function() test(false) end,
    ["test raid"] = function() test(true) end,
    help = function() for _, line in ipairs(HELP) do ns.Say(line) end end,
}

-- Runs the command words name. Any other words list the commands. With PinnoUI off, unlock and test are Daylight UI's own.
function Unlock.Command(words) (COMMANDS[words] or COMMANDS.help)() end
