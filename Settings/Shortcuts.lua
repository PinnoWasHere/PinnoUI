-- Daylight UI's ways to a piece's settings from the game open PenUltimate UI's window at them: the Options button in unlock mode, and
-- the options icon in the chat's and a meter's header (Daylight.Shortcuts). A piece with no settings here keeps Daylight UI's own.

local _, ns = ...
if not ns.ready then return end

local Daylight = ns.Daylight

local Shortcuts = {}
ns.Shortcuts = Shortcuts

-- Mover key -> its place, "page/section".
Shortcuts.PLACES = {
    chat = "chat/layout", ["chat.side"] = "chat/second", tooltip = "tooltips/style", welcome = "general/fading",
    infopanel = "datatexts/panel", ["infopanel.xp"] = "xp/layout", ["infopanel.rep"] = "xp/reputation",
    ["infopanel.meter"] = "meters/more", ["infopanel.threat"] = "meters/more", ["infopanel.databar"] = "databar/bar",
    ["infopanel.tracker"] = "questtracker/layout", ["quests.tracker"] = "questtracker/layout",
    ["quests.arrow"] = "questjournal/marker", ["quests.progress"] = "banners/quest",
    ["buffs.buff"] = "buffs/buffbar", ["buffs.debuff"] = "buffs/debuffbar", ["buffs.reminders"] = "buffs/missing",
    ["bags.bag"] = "bags/bags", ["bags.bank"] = "bags/bank", ["bags.viewer"] = "bags/alts",
    ["qol.loot"] = "loot/feed", ["qol.flight"] = "flight/timer", ["qol.welcome"] = "flight/timer", ["qol.afk"] = "afk/screen",
    ["qol.levelup"] = "banners/level", ["qol.zone"] = "banners/zone", ["qol.rep"] = "banners/rep", ["qol.lastlight"] = "banners/death",
    ["qol.bg"] = "life/battlegrounds", ["qol.bgcount"] = "life/battlegrounds", ["procs.anchor"] = "procs/every",
    ["combattext.hits"] = "combattext/messages", ["combattext.heals"] = "combattext/messages", ["combattext.notes"] = "combattext/messages",
    ["actionbars.bagBar"] = "actionbars/menus", ["actionbars.microMenu"] = "actionbars/menus", ["actionbars.totemtimers"] = "totems/timers",
    ["unitframes.druidBars"] = "druidbars/layout", ["unitframes.personal"] = "personal/shows", ["unitframes.leader"] = "allunits/leader",
    ["unitframes.raidPets"] = "raid/pets", ["unitframes.combo"] = "target/combo", ["unitframes.pull"] = "banners/pull",

    ["plugin.PenUltimateUI.combattext.hurt"] = "combattext/text", ["plugin.PenUltimateUI.combattext.heal"] = "combattext/text",
    ["plugin.PenUltimateUI.combattext.hit"] = "combattext/text", ["plugin.PenUltimateUI.bossdown"] = "banners/boss",
    ["plugin.PenUltimateUI.xp"] = "xp/layout", ["plugin.PenUltimateUI.threat"] = "threat/layout", ["plugin.PenUltimateUI.meterDetails"] = "meters/details",
    ["plugin.PenUltimateUI.party"] = "party/general", ["plugin.PenUltimateUI.raid10"] = "raid/general", ["plugin.PenUltimateUI.raid20"] = "raid/general",
    ["plugin.PenUltimateUI.raid40"] = "raid/general",
    ["plugin.PenUltimateUI.player"] = "player/layout", ["plugin.PenUltimateUI.player.power"] = "player/layout", ["plugin.PenUltimateUI.player.cast"] = "player/cast",
    ["plugin.PenUltimateUI.player.swing"] = "player/swing", ["plugin.PenUltimateUI.player.swingMain"] = "player/swing",
    ["plugin.PenUltimateUI.player.swingOff"] = "player/swing", ["plugin.PenUltimateUI.player.swingRanged"] = "player/swing",
    ["plugin.PenUltimateUI.target"] = "target/layout", ["plugin.PenUltimateUI.target.power"] = "target/layout", ["plugin.PenUltimateUI.target.cast"] = "target/cast",
    ["plugin.PenUltimateUI.target.threat"] = "target/signals", ["plugin.PenUltimateUI.targettarget"] = "targettarget/general",
    ["plugin.PenUltimateUI.targettarget.power"] = "targettarget/power",
    ["plugin.PenUltimateUI.focus"] = "focus/general", ["plugin.PenUltimateUI.focus.power"] = "focus/power", ["plugin.PenUltimateUI.focus.cast"] = "focus/cast",
    ["plugin.PenUltimateUI.focustarget"] = "focustarget/general", ["plugin.PenUltimateUI.focustarget.power"] = "focustarget/power",
    ["plugin.PenUltimateUI.pet"] = "pet/general", ["plugin.PenUltimateUI.pet.power"] = "pet/power",
    ["plugin.PenUltimateUI.arena"] = "arena/general", ["plugin.PenUltimateUI.arena.power"] = "arena/power",
    ["plugin.PenUltimateUI.boss"] = "boss/general", ["plugin.PenUltimateUI.boss.power"] = "boss/power", ["plugin.PenUltimateUI.boss.cast"] = "boss/cast",
    ["plugin.PenUltimateUI.healermana"] = "healermana/general",
}

-- The bars whose rows go by the bar picked on the Bars section, by the end of their mover key.
local BARS = { main = "main", bar2 = "bar2", left = "left", right = "right", bar5 = "bar5", bar6 = "bar6", bar7 = "bar7", bar8 = "bar8",
    stance = "stance", pet = "pet", possess = "possess", totembar = "totem" }

-- Mover key's place, and what picks the piece there where several share the section, or nil.
local function find(key)
    if type(key) ~= "string" then return nil end
    local bar = BARS[key:match("^actionbars%.(%w+)$")]
    if bar then return "actionbars/bars", function() Daylight.Rows.PickFor("ActionBars.barlayout", "bars." .. bar .. ".visible") end end
    local mine = key:match("^plugin%.PenUltimateUI%.meter%.(.+)$")
    if mine then return "meters/layout", function() ns.WorkspaceMeter.selected = mine end end
    local id = key == "infopanel.meter" and "main" or key == "infopanel.threat" and "threat" or key:match("^infopanel%.meter%.(.+)$")
    if id then return "meters/more", function() Daylight.Meter.Pick(id) end end
    return Shortcuts.PLACES[key]
end

-- Opens PenUltimate UI's window at place, "page/section".
function Shortcuts.Open(place)
    local page, section = place:match("^(%w+)/(%w+)$")
    ns.Workspace.Open(page)
    ns.Workspace.Reveal({ page = page, section = section })
end

-- What Daylight.Shortcuts asks: whether PenUltimate UI has mover key's settings, and to open them.
function Shortcuts.Has(key) return ns.IsOn("enabled") and find(key) ~= nil end

function Shortcuts.OpenMover(key)
    local place, pick = find(key)
    if pick then pick() end
    Shortcuts.Open(place)
end

-- The place an options icon opens, by its header's name (public API.IconRows). A meter's icon has picked its window by then.
Shortcuts.ICONS = { chat = "chat/layout", chatside = "chat/second", meter = "meters/more" }

function Shortcuts.Start() Daylight.Shortcuts(Shortcuts) end
