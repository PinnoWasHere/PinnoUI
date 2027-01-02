-- The product's secret scans: which functions are scanned, for which names, and how
-- (docs/tasks/secret-scanner-model.yaml). The scan tests run their group of SCANS;
-- test_secret_coverage checks that every product function reading game values is in SCANS or
-- in its own list of functions that read nothing secret.

local H = require("pu_harness")
local A = require("lua_ast")
local secretUses = require("secret_uses")
local allow = require("secret_allow")

local M = {}

-- Calls whose result is a game value, by the callee's last name (secret_uses "name()").
M.SOURCES = { "game()", "Unit*()", "SpellCost()", "Cut()", "GetSpellName()", "GetInventoryItemTexture()",
    "GetSpellTexture()", "GetItemIcon()" }

-- A frame's own fields renamed, so only the game's values carry the tracked names. The scanner
-- tracks a field by its name and cannot tell which table holds it. Each pattern matches a whole
-- path: it starts where no identifier character or dot comes before it (M.raw adds that
-- frontier) and ends where no identifier character follows.
local RENAMES = {
    units = {
        { "f%.text%.name%f[^%w_]", "f.text.nameFs" }, { "rail%.name%f[^%w_]", "rail.nameFs" },
        { "IR%.name%f[^%w_]", "IR.nameBox" }, { "f%.level%f[^%w_]", "f.levelFs" },
        { "rail%.level%f[^%w_]", "rail.levelFs" }, { "p%.over%f[^%w_]", "p.overBar" },
        { "g%.token%f[^%w_]", "g.tokenWas" }, { "e%.name%f[^%w_]", "e.label" }, { "f%.cost%f[^%w_]", "f.costParts" },
        { "draws%.cost%f[^%w_]", "draws.costPart" }, { "lane%.dur%f[^%w_]", "lane.length" },
    },
    target = {
        { "f%.text%.name%f[^%w_]", "f.text.nameFs" }, { "rail%.name%f[^%w_]", "rail.nameFs" },
        { "IR%.name%f[^%w_]", "IR.nameBox" }, { "rail%.level%f[^%w_]", "rail.levelFs" }, { "r%.v%f[^%w_]", "v" },
        { "last%.rank%f[^%w_]", "last.rankWas" }, { "last%.level%f[^%w_]", "last.levelWas" },
        { "last%.name%f[^%w_]", "last.nameWas" },
    },
    threat = {
        { "r%.name%f[^%w_]", "r.nameFs" }, { "r%.value%f[^%w_]", "r.valueFs" },
        { "p%.rows%[i%]%.name%f[^%w_]", "p.rows[i].nameFs" },
        { "p%.rows%[i%]%.value%f[^%w_]", "p.rows[i].valueFs" },
    },
    rail = {
        { "f%.text%.name%f[^%w_]", "f.text.nameFs" }, { "rail%.name%f[^%w_]", "rail.nameFs" },
        { "IR%.name%f[^%w_]", "IR.nameBox" }, { "f%.boxes%.name%f[^%w_]", "f.boxes.nameBox" },
        { "f%.level%f[^%w_]", "f.levelFs" }, { "rail%.level%f[^%w_]", "rail.levelFs" },
        { "IR%.level%f[^%w_]", "IR.levelBox" },
    },
}

-- { group, file, function header, names }. A group is the test that owns the scan.
M.SCANS = {

    -- The group's classes and GUIDs for the meter's icons in a fight (test_meter_icons).

    { "specs", "Look/ClassSpecs.lua", "local function readGroup()", { "me", "guid", "class" } },

    -- The Target's reads (test_target_scan, docs/tasks/p1-target.yaml).

    { "target", "UnitFrames/Player.lua", "    local function bodyPair(token)", {} },
    { "target", "UnitFrames/Player.lua", "    function I.Rank()", {} },
    { "target", "UnitFrames/Player.lua", "    local function railEdge(st, h)", {} },
    { "target", "UnitFrames/Player.lua", "    local function rankedRail(st, rf, name, token, rank, levelText, skull, start)", { "name" } },
    { "target", "UnitFrames/Player.lua", "    function I.LevelColor(st)", { "level" } },
    { "target", "UnitFrames/Player.lua", "    local function layRails()", { "level", "name", "m" } },
    { "target", "UnitFrames/Player.lua", "    local function inGroup()", { "party", "raid", "same" } },
    { "target", "UnitFrames/Player.lua", "    local function knownRangeSpell(spells)", { "cls", "known" } },
    { "target", "UnitFrames/Player.lua", "    function I.FriendSpell()", { "pick" } },
    { "target", "UnitFrames/Player.lua", "    local function spellInRange(id)", {} },
    { "target", "UnitFrames/Player.lua", "    function I.ReadRange()", { "v", "inRange", "checked", "attack" } },
    { "target", "UnitFrames/Player.lua", "    function I.RangePaint(frame, m)", { "v" } },
    { "target", "UnitFrames/Player.lua", "    function I.Range()", { "v" } },
    { "target", "UnitFrames/Player.lua", "    local function waited(frame, m)", { "a" } },
    { "target", "UnitFrames/Player.lua", "    local function faded(frame, m)", {} },
    { "target", "UnitFrames/Player.lua", "    function I.State()", { "on" } },
    { "target", "UnitFrames/PlayerAuras.lua", "local function helpable(S)", { "exists", "enemy" } },
    { "target", "UnitFrames/Player.lua", "    function I.Health(hit)", { "max", "v" } },
    { "target", "Look/Style.lua", "function Style.ReactionKey(reaction)", { "reaction" } },
    { "target", "UnitFrames/PlayerTiming.lua", "function PT.New(I, o)", { "real", "name", "texture", "craft", "ni", "guid", "auto" } },

    -- The target of target's reads (test_tot, docs/tasks/p1-tot.yaml): the pair it draws, the
    -- poll, and the swap event's unit.

    { "tot", "UnitFrames/Player.lua", "    function I.PairKey()", {} },
    { "tot", "UnitFrames/Player.lua", "function Player.GroupToken(game, unit)", { "e", "r", "raid" } },
    { "tot", "UnitFrames/Player.lua", "    function I.Poll(full)", {} },
    { "tot", "UnitFrames/Player.lua", "    local function onEvent(_, e, a1, a2, a3)", { "a1", "a2" } },
    { "tot", "Daylight.lua", "local function positive(v)", { "v" } },

    -- The pet's happiness reads (docs/tasks/p2-secondary.yaml): HasPetUI's hunter answer and
    -- C_PetInfo.GetPetHappiness's mood and damage.

    { "pet", "UnitFrames/Pet.lua", "function Happiness.Read(fx)", { "hunter", "mood", "damage" } },
    { "pet", "UnitFrames/Pet.lua", "local function tooltip(self)", { "mood", "damage" } },

    -- The focus's threat reads (docs/tasks/p2-secondary.yaml fix pass 1, focus-aggro): the player's
    -- standing on the focus, and whether the threat is shared.

    { "focus", "UnitFrames/Player.lua", "local function mobThreat(game, U, st, fx)", { "tanking", "status", "scaled" } },
    { "focus", "Daylight.lua", "function Daylight.Threat.Shared()", { "g", "p" } },
    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Says(", { "v" } },
    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Told(", { "v" } },
    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Marked(", { "index" } },

    -- Its side and role come from Told, which answers nothing for a hidden one.

    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Draw(", {} },
    { "coverage", "UnitFrames/HealerMana.lua", "local function healer(", { "there", "role", "me" } },
    { "coverage", "UnitFrames/HealerMana.lua", "function HM.Healers(", {} },
    { "coverage", "UnitFrames/HealerMana.lua", "local function paint(", { "cur", "max", "pct", "name" } },
    { "coverage", "UnitFrames/FrameIcons.lua", "local function flagged(", { "unit" } },
    { "coverage", "UnitFrames/Carriers.lua", "local function about(", { "unit" } },
    { "coverage", "UnitFrames/Carriers.lua", 'watch:SetScript("OnEvent", function(_, _, unit)', { "unit" } },
    { "coverage", "UnitFrames/Boss.lua", 'watch:SetScript("OnEvent", function(_, event, unit)', { "unit" } },
    { "coverage", "Popups/BossDown.lua", '    watcher:SetScript("OnEvent", function(_, _, _, name)', { "name" } },
    { "coverage", "UnitFrames/FrameIcons.lua", "    local function whose()", {} },
    { "coverage", "Daylight.lua", "function Daylight.Dots.Left(unit)", { "left" } },
    { "coverage", "UnitFrames/Player.lua", "    local function powerPercent(kind)", {} },
    { "coverage", "UnitFrames/Resources.lua", "local function drawn(row)", { "a" } },
    { "coverage", "UnitFrames/Resources.lua", "local function cap(h)", { "v", "max" } },
    { "coverage", "UnitFrames/Resources.lua", "local function paint(h, a)", { "picked" } },
    { "coverage", "Daylight.lua", "function Daylight.Dots.Is(unit, key)", { "key", "mine" } },
    { "coverage", "UnitFrames/TargetSignals.lua", "    function P.Threat(level, pct)", { "pct" } },
    { "coverage", "UnitFrames/TargetSignals.lua", "    function P.Health(swapped)", { "now", "most" } },
    { "coverage", "UnitFrames/GroupTarget.lua", "    function P.Update()", { "is", "same" } },

    -- The unit factory's reads a target reaches (test_player_units_corrections,
    -- docs/tasks/p1-unit-factory.yaml). The curve's answer in healthColor is the client's color
    -- object, a plain table; its channels go whole to the setters.

    { "units", "UnitFrames/Player.lua", "    local function UnitHealth(u)", {} },
    { "units", "UnitFrames/Player.lua", "    local function UnitHealthMax(u)", {} },
    { "units", "UnitFrames/Player.lua", "    local function UnitPower(u, kind)", {} },
    { "units", "UnitFrames/Player.lua", "    local function UnitPowerMax(u, kind)", {} },
    { "units", "UnitFrames/Player.lua", "    local function isPlayer()", { "v" } },
    { "units", "UnitFrames/Player.lua", "    function I.State()", { "on" } },
    { "units", "UnitFrames/Player.lua", "    function I.Threat()", { "status" } },
    { "units", "UnitFrames/Player.lua", "    local function rangeAlpha()", { "own", "group" } },
    { "units", "UnitFrames/Player.lua", "    local function classToken()", { "token" } },
    { "units", "UnitFrames/Player.lua", "    function I.Resource()", { "kind", "token" } },
    { "units", "UnitFrames/Player.lua", "    function I.HealthFormat(format, sign)", { "h", "pct", "m" } },
    { "units", "UnitFrames/Player.lua", "    function I.PowerFormat(format, kind, sign)", { "v", "pct", "kind" } },
    { "units", "UnitFrames/Player.lua", "    local function widestForm(format, sign)", { "m" } },
    { "units", "UnitFrames/Player.lua", "    function I.PowerSpan(st, kind)", { "m" } },
    { "units", "UnitFrames/Player.lua", "    local function healthColor(curve)", {} },
    { "units", "UnitFrames/Player.lua", "    local function percentInk(p)", { "p" } },
    { "units", "UnitFrames/Player.lua", "    local function hideAtFull(fs, power, kind, alpha)", { "a", "kind" } },
    { "units", "UnitFrames/Player.lua", "    local function textWidth(name, st)", { "t", "w" } },
    { "units", "UnitFrames/Player.lua", "    local function amount(name)", { "v" } },
    { "units", "UnitFrames/Player.lua", "    local function heals(calc)", { "fits", "mine", "others", "all" } },
    { "units", "UnitFrames/Player.lua", "    local function absorbs(calc)", { "fits", "over" } },
    { "units", "UnitFrames/Player.lua", "    function I.Predict()", { "max", "h", "a", "over", "others", "ha", "whole", "v" } },
    { "units", "UnitFrames/Player.lua", "    local function ghostTrack(bar, v)", { "v" } },
    { "units", "UnitFrames/Player.lua", "    local function ghostHit(bar, v)", { "v", "was" } },
    { "units", "UnitFrames/Player.lua", "    local function ghostToken(bar, token, v)", { "token", "v" } },
    { "units", "UnitFrames/Player.lua", "    function I.ShowsMana()", { "token" } },
    { "units", "UnitFrames/Player.lua", "    local function plainMana()", { "cur", "max" } },
    { "units", "UnitFrames/Player.lua", "    local function onMana()", { "token" } },
    { "units", "UnitFrames/Player.lua", "    function I.Level()", { "level" } },
    { "units", "UnitFrames/Player.lua", "    function PART.name()", { "name" } },
    { "units", "UnitFrames/Player.lua", "    function PART.class()", { "name", "token" } },
    { "units", "UnitFrames/Player.lua", "    function PART.level()", { "level" } },
    { "units", "UnitFrames/Player.lua", "    function PART.group()", { "index", "group" } },
    { "units", "UnitFrames/Player.lua", "    function PART.guild()", { "guild" } },
    { "units", "UnitFrames/Player.lua", "    local function paintMaterial()", { "raw", "token" } },
    { "units", "UnitFrames/Player.lua", "    function I.Flash(action)", { "action" } },
    { "units", "UnitFrames/Player.lua", "    local function percent()", { "p", "h", "m" } },
    { "units", "UnitFrames/Player.lua", "    function I.Health(hit)", { "max", "v" } },
    { "units", "UnitFrames/Player.lua", "    function I.Power(hit)", { "max", "v", "kind", "token" } },
    { "units", "UnitFrames/Player.lua", "    function I.Name()", { "name" } },
    { "units", "UnitFrames/Player.lua", "    local function layRails()", { "level", "name", "m" } },
    { "units", "UnitFrames/Player.lua", "    function I.RailMax()", { "m" } },
    { "units", "UnitFrames/Player.lua", "    local function tooltipShow(self)", {} },
    { "units", "UnitFrames/Player.lua", "    local function showsMana()", { "kind" } },
    { "units", "UnitFrames/Player.lua", "    local function fadeMana()", { "cur", "max" } },
    { "units", "UnitFrames/Player.lua", "    local function fullHealthAlpha(a, hi)", { "v", "hp", "max" } },
    { "units", "UnitFrames/Player.lua", "    local function fullManaAlpha(a, hi, health)", { "v", "cur", "max" } },
    { "units", "UnitFrames/Player.lua", "    local function watchEnds(on)", { "kind", "token" } },
    { "units", "UnitFrames/Player.lua", "    function I.PowerCap()", { "v", "max" } },
    { "units", "UnitFrames/Player.lua", "    function I.PowerPaint(frame, m)", { "a" } },
    { "units", "UnitFrames/PlayerAuras.lua", "local function lookOf(st, kind, unit, classOf)", { "token" } },
    { "units", "UnitFrames/PlayerTiming.lua", "function PT.New(I, o)", { "real", "name", "texture", "craft", "ni", "guid", "auto" } },
    { "units", "UnitFrames/PlayerTiming.lua", "    local function ticksOf(spell, channel)", { "spell" } },
    { "units", "UnitFrames/PlayerTiming.lua", "    local function paintIvory(s)", { "ni", "spell" } },
    { "units", "UnitFrames/PlayerTiming.lua", "    function Ca.Paint()", { "ni", "spell" } },
    { "units", "UnitFrames/PlayerTiming.lua", "    function Ca.OnEvent(e, ...)", { "id", "guid" } },

    -- The player's own reads: spell costs, the cast's spell, queued attacks, flags, the PvP
    -- countdown, the timing bars' class and cooldown, the swing's range and speed, the
    -- experience bar's quest and level reads (docs/tasks/secret-reads-spell-cost.yaml). Values
    -- read through PlayerSwing's plain(), which hands back nil for a secret, and XPBar's state(),
    -- which hands back only plain values, are not tracked past those calls.

    { "units", "UnitFrames/Player.lua", "function Player.Cut(name, n)", { "name", "n" } },
    { "units", "UnitFrames/Player.lua", "function Player.SpellCost(spellID, kind)", { "spellID", "kind", "costs", "c", "aura", "has" } },
    { "units", "UnitFrames/Player.lua", "local function plainFlag(name, ...)", { "v" } },
    { "units", "UnitFrames/Player.lua", "    local function flag(name)", { "v" } },
    { "units", "UnitFrames/Player.lua", "    local function queueList()", { "name" } },
    { "units", "UnitFrames/Player.lua", "    function I.Queued()", { "on" } },
    { "units", "UnitFrames/Player.lua", "    local function costSpell()", { "spell" } },
    { "units", "UnitFrames/Player.lua", "    function I.Cost(spellID)", { "kind", "cost" } },
    { "units", "UnitFrames/Player.lua", "    local function onCost(e, castGUID, spellID)", { "spell", "guid", "castGUID" } },
    { "units", "UnitFrames/Player.lua", "    local function costsMana(spellID)", { "spellID", "cost" } },
    { "units", "UnitFrames/Player.lua", "    local function onEvent(_, e, a1, a2, a3)", { "a1", "a2", "spell" } },
    { "units", "UnitFrames/Player.lua", "    local function redraw(key)", { "spell" } },
    { "units", "UnitFrames/Player.lua", "    function I.PvPTimer()", { "v" } },
    { "units", "UnitFrames/PlayerTiming.lua", "function PT.ClassToken()", { "token" } },
    { "units", "UnitFrames/PlayerTiming.lua", "local function gcdRunning()", { "isActive" } },
    { "units", "UnitFrames/PlayerTiming.lua", "local function recastsLeft()", { "v" } },
    { "units", "UnitFrames/PlayerTiming.lua", "local function spellColor(id)", { "id", "name" } },
    { "units", "UnitFrames/PlayerSwing.lua", "local function speedOf(h)", { "raw" } },
    { "units", "UnitFrames/PlayerSwing.lua", "local function weaponInSlot(slot)", { "link" } },
    { "units", "UnitFrames/PlayerSwing.lua", "    local function weaponIcon(h)", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "local function hasWeapon(h)", { "raw" } },
    { "units", "UnitFrames/PlayerSwing.lua", "local function itemInRange(id)", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "local function swingReach(t)", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "function PS.RangeBand()", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "function PS.Queued()", { "name" } },
    { "units", "UnitFrames/PlayerSwing.lua", "    local function checkRange()", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "    local function updateQueue()", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "    local function castStarted(spellID)", {} },
    { "units", "UnitFrames/PlayerSwing.lua", "    local function swung(dur, t)", { "dur" } },
    { "units", "UnitFrames/PlayerSwing.lua", "    function S.OnEvent(e, ...)", { "inRange", "checks" } },
    { "units", "InfoBars/XPBar.lua", "local function atCap()", { "max", "level" } },
    { "units", "InfoBars/XPBar.lua", "local function questId(info)", { "info", "header", "id" } },
    { "units", "InfoBars/XPBar.lua", "local function state(f, id)", { "v" } },
    { "units", "InfoBars/XPBar.lua", "local function counts(QL, id)", {} },
    { "units", "InfoBars/XPBar.lua", "local function same(a, b)", { "label" } },
    { "units", "InfoBars/XPBar.lua", "local function classToken()", { "token" } },

    -- The rail's name, class label and level paths (test_player_rail_secret).

    { "rail", "UnitFrames/Player.lua", "    function I.Name()", { "name", "level", "cls" } },
    { "rail", "UnitFrames/Player.lua", "    local function layRails()", { "name", "level", "cls" } },
    { "rail", "UnitFrames/Player.lua", "    function I.ClassLabel()", { "name", "level", "cls" } },
    { "rail", "UnitFrames/Player.lua", "    function I.Level()", { "name", "level", "cls" } },

    -- The cast path (test_player_cast_corrections).

    { "cast", "UnitFrames/PlayerTiming.lua", "function PT.New(I, o)", { "ni", "name", "texture", "real", "guid" } },
    { "cast", "Look/Render.lua", "function Render.SetIcon(t, icon)", { "icon" } },

    -- The experience bar's quest counts and faction record (test_xpbar_secret_reads).

    { "xpbar", "InfoBars/XPBar.lua", "function XPBar.Banked()", { "shown", "quests" } },
    { "xpbar", "InfoBars/XPBar.lua", "function XPBar.Read()", { "level", "xp", "max", "rested" } },
    { "xpbar", "InfoBars/XPBar.lua", "function XPBar.ReadRep(level)", { "rep", "rep.*", "name", "lo", "hi" } },

    -- The threat window's title, rows and the mob's name (test_threat_secret). The row's font
    -- strings are named name and value too, and renamed.

    { "threat", "Look/Panel.lua", "local function given(", { "v" } },
    { "threat", "Look/Panel.lua", "function Panel.SetTitle(", { "text" } },
    { "threat", "Look/Panel.lua", "function Panel.Layout(", { "titleRaw" } },
    { "threat", "Look/Panel.lua", "function Panel.SetRow(", { "amount", "top", "name", "value" } },
    { "threat", "Meter/Threat.lua", "function Threat.Draw(", { "name" } },
    { "units", "Daylight.lua", "function Daylight.UnitName(unit, element)", { "call()" } },
    { "units", "UnitFrames/Player.lua", "    function I.UnitName()", { "name" } },

    -- The rest of the product's game reads, found by test_secret_coverage. Values read through
    -- PlayerSwing's plain() and Player's gameFlag() come back plain and are not tracked.

    { "coverage", "Daylight.lua", "function Daylight.Meter.Seconds(id)", { "length" } },
    { "coverage", "Look/Style.lua", "        local function plainToken(u)", { "token" } },
    { "coverage", "Look/Style.lua", "function Style.GlowEnds(mode, custom, custom2, general, classOf)", { "token" } },
    { "coverage", "Look/Panel.lua", "local function playerClass()", { "token" } },
    { "coverage", "UnitFrames/Combo.lua", "local function friendly()", { "there", "attack" } },
    { "coverage", "Meter/Threat.lua", "function Threat.PaintTab(t, view, side, st, s)", { "class" } },
    { "coverage", "Chat/ChatPanel.lua", "local function classToken()", { "token" } },
    { "coverage", "Chat/ChatIcons.lua", "local function menuName()", { "n" } },
    { "coverage", "ActionBars/ActionBars.lua", "local function classPigment(class)", { "token" } },
    { "coverage", "Minimap/Minimap.lua", "local function pigment(prefix, class)", { "token" } },
    { "coverage", "Warm.lua", "local function portraits(out)", { "own", "token" } },
    { "coverage", "Windows/Windows.lua", "local function playerClass()", { "token" } },
    { "coverage", "Tooltips/Tooltips.lua", "local function playerClass()", { "token" } },
    { "coverage", "Tooltips/TipLook.lua", "local function levelTag(unit)", { "is" } },
    { "coverage", "Tooltips/TipLook.lua", "local function boss(unit)", { "player" } },
    { "coverage", "Look/Style.lua", "function Style.WindowPigment()", { "class" } },
    { "coverage", "Look/Style.lua", "function Style.RankOf(unit, read, of)", { "player", "level", "boss", "class" } },
    { "coverage", "Settings/WorkspaceWindowPreview.lua", "function WP.Values()", { "class" } },
    { "coverage", "Windows/WindowLine.lua", "local function drawn(f, s)", { "name", "token" } },
    { "coverage", "ActionBars/ActionBars.lua", "function ActionBars.PanelBorder(class, style)", { "token" } },
    { "coverage", "UnitFrames/Player.lua", "function Player.OwnClass()", { "token" } },
    { "coverage", "UnitFrames/Player.lua", "local function readForm()", { "token" } },
    { "coverage", "UnitFrames/Player.lua", "function Player.Attackable(unit)", {} },
    { "coverage", "UnitFrames/Player.lua", "function Player.SpellName(id)", { "name" } },
    { "coverage", "UnitFrames/Player.lua", "function Player.SpellKnown(id)", { "known" } },
    { "coverage", "UnitFrames/Player.lua", "    function I.Present()", {} },
    { "coverage", "UnitFrames/Player.lua", "    local function unitClass()", {} },
    { "coverage", "UnitFrames/Player.lua", "    local function healthPercent() return scaled(\"UnitHealthPercent\", U, true) end", {} },
    { "coverage", "UnitFrames/Player.lua", "    local function fitOf()", {} },
    { "coverage", "UnitFrames/Player.lua", "    local function calculator()", {} },
    { "coverage", "UnitFrames/Player.lua", "    function I.Status()", {} },
    { "coverage", "UnitFrames/Player.lua", "    function PART.status()", {} },
    { "coverage", "UnitFrames/Player.lua", '        combat:SetScript("OnEvent", function(_, _, _, action) I.Flash(action) end)', { "action" } },
    { "coverage", "UnitFrames/GroupHeader.lua", "function GroupHeader.List(", { "Setting()" } },
    { "coverage", "UnitFrames/Party.lua", "local function visibility()", { "Setting()" } },
    { "coverage", "UnitFrames/Raid.lua", "local function inParty()", { "Setting()" } },
    { "coverage", "UnitFrames/Raid.lua", "local function lastGroup()", { "GetNumGroupMembers()", "GetRaidRosterInfo()" } },
    { "coverage", "UnitFrames/Raid.lua", "function Raid.SetupKey(", { "Setting()" } },
    { "coverage", "UnitFrames/Raid.lua", "function Raid.LiveSize(", { "GetNumGroupMembers()" } },
    { "coverage", "UnitFrames/Raid.lua", "local function unitStore()", { "GetNumGroupMembers()" } },
    { "coverage", "UnitFrames/Raid.lua", "function Raid.SizeFor(", { "n" } },
    { "coverage", "UnitFrames/Player.lua", "    local function isSelf()", { "same" } },
    { "coverage", "UnitFrames/GroupHeader.lua", "    function A.Dispel(", { "GetFrameLevel()", "IsForbidden()" } },
    { "coverage", "UnitFrames/GroupHeader.lua", "    local function clearPrivate(", {} },
    { "coverage", "UnitFrames/GroupHeader.lua", "    local function addPrivate(", { "id" } },
    { "coverage", "UnitFrames/GroupHeader.lua", "    function A.SyncPrivate(", { "IsVisible()" } },
    { "coverage", "Look/Render.lua", "local function cueLayer(", { "GetFrameLevel()" } },
    { "coverage", "UnitFrames/PlayerAuras.lua", "    function api.Sight(", { "v" } },
    { "coverage", "UnitFrames/PlayerSwing.lua", "local function shootsAutoShot()", { "class" } },
    { "coverage", "UnitFrames/PlayerSwing.lua", "local function readBowSpeed()", {} },
    { "coverage", "UnitFrames/PlayerSwing.lua", "local function readMoving()", {} },
    { "coverage", "UnitFrames/PlayerSwing.lua", "    local function fighting()", {} },
    { "coverage", "UnitFrames/PlayerSwing.lua", "    local function readAttack()", {} },
    { "coverage", "UnitFrames/PlayerSwing.lua", "    local function layLane(lane, W, H, k, attached, signature, own)", {} },
    { "coverage", "UnitFrames/PlayerSwing.lua", "    local function layHouse(o, lanes, W, k, x0, y0, attached, split, own)", {} },
    { "coverage", "UnitFrames/PlayerSwing.lua", '        ev:SetScript("OnEvent", function(_, e, ...) S.OnEvent(e, ...) end)', {} },
    { "coverage", "UnitFrames/Portrait.lua", '            e:SetScript("OnEvent", function(_, event, u)', { "u" } },
    { "coverage", "UnitFrames/Portrait.lua", "    local function mine(u)", { "u", "own" } },
    { "coverage", "Warm.lua", "local function eyes(out)", { "own" } },
    { "coverage", "Popups/CombatText.lua", "local function heard(", { "unit", "action", "can" } },
    { "coverage", "Popups/CombatText.lua", "local function gone(", { "unit" } },
    { "coverage", "Popups/CombatText.lua", "local function plateOf(", { "unit" } },
    { "coverage", "Popups/CombatText.lua", "local function report(", { "action", "flag", "amount" } },
    { "coverage", "Popups/CombatText.lua", "local function onEvent(", { "..." } },
    { "coverage", "UnitFrames/CombatEdge.lua", "    local function fighting()", { "on" } },
    { "coverage", "UnitFrames/Eyes.lua", "function Eyes.Key(I)", { "token", "rank", "id" } },
    { "coverage", "UnitFrames/Eyes.lua", "    local function struck(by)", { "by", "own", "pet" } },
    { "coverage", "UnitFrames/Eyes.lua", '            events:SetScript("OnEvent", function(_, e, _, _, _, by)', { "by" } },

    -- The personal display's resource: its token goes whole to Style.MaterialPair, which tests it as a secret first.

    { "coverage", "UnitFrames/Personal.lua", "local function resource()", { "token" } },

    -- The Raid's size paths take a size from any caller, a secret one included
    -- (test_raid_r3_round2, docs/tasks/raid-r3.yaml corrections.round2).

    { "raidsize", "UnitFrames/Raid.lua", "local function size(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "local function pick(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.StoreKey(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.SizeFor(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.SetEditing(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.Settings(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.Own(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.Set(", { "key", "value", "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.Copy(", { "from", "to" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.Reset(", { "n" } },
    { "raidsize", "UnitFrames/Raid.lua", "function Raid.SetupKey(", { "n", "Setting()" } },

    -- Enemy nameplates' reads (test_plates, docs/tasks/p2-plates.yaml): the unit's answers, the
    -- plate's anchors and sizes, Daylight UI's name and level text.

    { "plates", "Nameplates/Plates.lua", "local function ask(f, ...)", { "v" } },
    { "plates", "Nameplates/Plates.lua", "local function pairOf(s)", { "unit", "token" } },
    { "plates", "Nameplates/Plates.lua", "local function rankOf(s)", { "unit" } },
    { "plates", "Nameplates/Plates.lua", "local function answer(name, unit, s)", {} },
    { "plates", "Nameplates/Plates.lua", "local function placeRail(s)", { "text", "lv", "GetText()" } },
    { "plates", "Nameplates/Plates.lua", "local function levelInk(s)", { "unit" } },
    { "plates", "Nameplates/Plates.lua", "local function hostile(unit)", { "unit", "player" } },
    { "plates", "Nameplates/Plates.lua", "local function number(v)", { "v" } },
    { "plates", "Nameplates/Plates.lua", "local function unitOf(s)", { "v" } },
    { "plates", "Nameplates/Plates.lua", "local function textHeight(fs)", { "size" } },
    { "plates", "Nameplates/Plates.lua", "local function railRoom(s, T, lift, show)", { "Setting()" } },
    { "plates", "Nameplates/Plates.lua", "layoutRail = function(s)", { "text", "lv", "GetText()" } },
    { "plates", "Nameplates/Plates.lua", "local function draw(s)", { "unit", "flag" } },
    { "plates", "Nameplates/Plates.lua", "local function hold(s, r)", { "GetAlpha()" } },
    { "plates", "Nameplates/Plates.lua", "local function onAlpha(r, a)", { "a" } },
    { "plates", "Nameplates/Plates.lua", "local function paint(frame, parts)", {} },
    { "plates", "Nameplates/Plates.lua", "local function settle(frame)", { "unit" } },
    { "plates", "Nameplates/Plates.lua", "local function health(s)", { "v", "max" } },
    { "plates", "Nameplates/Plates.lua", "local function onHealth(p, instant)", { "v", "max", "was" } },
    -- The renderer's side: a secret tapped answer reaches only the ...FromBoolean setters.
    { "plates", "Look/Render.lua", "function Render.PlatePaint(t, o)", { "flag", "tapFlag" } },

    -- The totem timers' reads (test_totems, docs/tasks/p2-totems.yaml fix1): a timer's slot or
    -- ID, and the sizes that give the room between timers.

    { "totems", "Buffs/Totems.lua", "local function slotOf(btn)", { "slot", "GetID()" } },
    { "totems", "Buffs/Totems.lua", "local function element(btn)", { "slot", "GetID()" } },
    { "totems", "Buffs/Totems.lua", "local function room(btn, icon)", { "spacing", "bw", "iw", "GetWidth()", "unit" } },
    { "totems", "Buffs/Totems.lua", "local function seen(btn, slot, words)", { "x", "y", "k", "own", "level", "start", "duration" } },
    { "totems", "Daylight.lua", "function Daylight.Totems.TimeText(btn, slot)", { "start", "duration", "GetText()" } },
}

-- == Source ==

-- The product's Lua files, in the TOC's order.
function M.productFiles()
    local out = {}
    for line in io.lines(H.ROOT .. "PenUltimateUI.toc") do
        line = line:gsub("%s*%[.*$", ""):gsub("\r$", "")
        if not line:match("^#") and line:match("%.lua$") then out[#out + 1] = (line:gsub("\\", "/")) end
    end
    return out
end

local parsed = {}

-- A product file's source, lines and parsed chunk, read once.
function M.file(file)
    local p = parsed[file]
    if p then return p end
    local fh = assert(io.open(H.ROOT .. file, "rb"))
    local src = fh:read("*a")
    fh:close()
    local lines = {}
    for l in (src .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = (l:gsub("\r$", "")) end
    local chunk, err = A.parse(src)
    p = { src = src, lines = lines, chunk = chunk, err = err, fns = {} }
    if chunk then
        local function visit(n)
            if type(n) ~= "table" then return end
            if n.k == "Function" and n ~= chunk then p.fns[#p.fns + 1] = n end
            for key, child in pairs(n) do
                if key ~= "decl" and key ~= "parent" and key ~= "within" and key ~= "params" and key ~= "decls"
                    and key ~= "vars" and key ~= "var" and type(child) == "table" then
                    visit(child)
                end
            end
        end
        visit(chunk)
        table.sort(p.fns, function(a, b)
            if a.line ~= b.line then return a.line < b.line end
            return a.last > b.last
        end)
    end
    parsed[file] = p
    return p
end

-- The outermost function on the first line of file that starts with header, or nil.
function M.find(file, header)
    local p = M.file(file)
    for i, l in ipairs(p.lines) do
        if l:sub(1, #header) == header then
            for _, fn in ipairs(p.fns) do
                if fn.line == i then return fn end
            end
            return nil
        end
    end
end

-- The source lines of the function header starts, from its first line to the line of its end.
function M.body(file, header)
    local fn = M.find(file, header)
    if not fn then return "" end
    return table.concat(M.file(file).lines, "\n", fn.line, fn.last)
end

-- One scan's reports, before the allow table. src, when given, stands in for the function's
-- source.
function M.raw(group, file, header, names, src)
    src = src or M.body(file, header)
    if #src == 0 then return { "function not found" } end
    for _, r in ipairs(RENAMES[group] or {}) do src = src:gsub("%f[%w_.]" .. r[1], r[2]) end
    local all = {}
    for _, n in ipairs(names) do all[#all + 1] = n end
    for _, s in ipairs(M.SOURCES) do all[#all + 1] = s end
    return secretUses(src, all)
end

-- One scan's reports that the allow table does not allow.
function M.scan(group, file, header, names, src)
    return allow.filter(file, header, M.raw(group, file, header, names, src))
end

-- Every report of a group's scans, each "file header: report".
function M.run(group)
    local bad = {}
    for _, s in ipairs(M.SCANS) do
        if s[1] == group then
            for _, p in ipairs(M.scan(s[1], s[2], s[3], s[4])) do
                bad[#bad + 1] = s[2] .. " " .. s[3]:gsub("^%s+", "") .. ": " .. p
            end
        end
    end
    return bad
end

return M
