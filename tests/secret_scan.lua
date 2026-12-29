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
        { "last%.name%f[^%w_]", "last.nameWas" }, { "rankRail%.name%f[^%w_]", "rankRail.nameFs" },
        { "rankRail%.level%f[^%w_]", "rankRail.levelFs" },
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

    { "specs", "ClassSpecs.lua", "local function readGroup()", { "me", "guid", "class" } },

    -- The Target's reads (test_target_scan, docs/tasks/p1-target.yaml).

    { "target", "Player.lua", "    local function bodyPair(token)", {} },
    { "target", "Player.lua", "    function I.Rank()", { "c" } },
    { "target", "Player.lua", "    local function railEdge(st, h, rankEdge)", {} },
    { "target", "Player.lua", "    local function twoRails(st, rf, g, name, token, rank, levelText, skull, start, stop)", { "name" } },
    { "target", "Player.lua", "    function I.LevelColor(st)", { "level" } },
    { "target", "Player.lua", "    local function layRails()", { "level", "name", "m" } },
    { "target", "Player.lua", "    local function inGroup()", { "party", "raid", "same" } },
    { "target", "Player.lua", "    local function knownRangeSpell(spells)", { "cls", "known" } },
    { "target", "Player.lua", "    function I.FriendSpell()", { "pick" } },
    { "target", "Player.lua", "    local function spellInRange(id)", {} },
    { "target", "Player.lua", "    function I.ReadRange()", { "v", "inRange", "checked", "attack" } },
    { "target", "Player.lua", "    function I.RangePaint(frame, m)", { "v" } },
    { "target", "Player.lua", "    function I.Range()", { "v" } },
    { "target", "Player.lua", "    local function waited(frame, m)", { "a" } },
    { "target", "Player.lua", "    local function faded(frame, m)", {} },
    { "target", "Player.lua", "    function I.State()", { "on" } },
    { "target", "PlayerAuras.lua", "local function helpable(S)", { "exists", "enemy" } },
    { "target", "Player.lua", "    function I.Health(hit)", { "max", "v" } },
    { "target", "Style.lua", "function Style.ReactionKey(reaction)", { "reaction" } },
    { "target", "PlayerTiming.lua", "function PT.New(I, o)", { "real", "name", "texture", "craft", "ni", "guid", "auto" } },

    -- The target of target's reads (test_tot, docs/tasks/p1-tot.yaml): the pair it draws, the
    -- poll, and the swap event's unit.

    { "tot", "Player.lua", "    function I.PairKey()", {} },
    { "tot", "Player.lua", "function Player.GroupToken(game, unit)", { "e", "r", "raid" } },
    { "tot", "Player.lua", "    function I.Poll(full)", {} },
    { "tot", "Player.lua", "    local function onEvent(_, e, a1, a2, a3)", { "a1", "a2" } },
    { "tot", "Daylight.lua", "local function positive(v)", { "v" } },

    -- The pet's happiness reads (docs/tasks/p2-secondary.yaml): HasPetUI's hunter answer and
    -- C_PetInfo.GetPetHappiness's mood and damage.

    { "pet", "Pet.lua", "function Happiness.Read(fx)", { "hunter", "mood", "damage" } },
    { "pet", "Pet.lua", "local function tooltip(self)", { "mood", "damage" } },

    -- The focus's threat reads (docs/tasks/p2-secondary.yaml fix pass 1, focus-aggro): the player's
    -- standing on the focus, and whether the threat is shared.

    { "focus", "Player.lua", "local function mobThreat(game, U, st, fx)", { "tanking", "status", "scaled" } },
    { "focus", "Daylight.lua", "function Daylight.Threat.Shared()", { "g", "p" } },
    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Says(", { "v" } },
    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Told(", { "v" } },
    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Marked(", { "index" } },

    -- Its side and role come from Told, which answers nothing for a hidden one.

    { "coverage", "Daylight.lua", "function Daylight.UnitIcons.Draw(", {} },
    { "coverage", "FrameIcons.lua", "local function flagged(", { "unit" } },
    { "coverage", "Carriers.lua", "local function about(", { "unit" } },
    { "coverage", "Carriers.lua", 'watch:SetScript("OnEvent", function(_, _, unit)', { "unit" } },
    { "coverage", "FrameIcons.lua", "    local function whose()", {} },
    { "coverage", "Daylight.lua", "function Daylight.Dots.Left(unit)", { "left" } },
    { "coverage", "Daylight.lua", "function Daylight.Dots.Is(unit, key)", { "key", "mine" } },
    { "coverage", "TargetSignals.lua", "    function P.Threat(level, pct)", { "pct" } },
    { "coverage", "TargetSignals.lua", "    function P.Health(swapped)", { "now", "most" } },
    { "coverage", "GroupTarget.lua", "    function P.Update()", { "is", "same" } },

    -- The unit factory's reads a target reaches (test_player_units_corrections,
    -- docs/tasks/p1-unit-factory.yaml). The curve's answer in healthColor is the client's color
    -- object, a plain table; its channels go whole to the setters.

    { "units", "Player.lua", "    local function UnitHealth(u)", {} },
    { "units", "Player.lua", "    local function UnitHealthMax(u)", {} },
    { "units", "Player.lua", "    local function UnitPower(u, kind)", {} },
    { "units", "Player.lua", "    local function UnitPowerMax(u, kind)", {} },
    { "units", "Player.lua", "    local function isPlayer()", { "v" } },
    { "units", "Player.lua", "    function I.State()", { "on" } },
    { "units", "Player.lua", "    function I.Threat()", { "status" } },
    { "units", "Player.lua", "    local function rangeAlpha()", { "own", "group" } },
    { "units", "Player.lua", "    local function classToken()", { "token" } },
    { "units", "Player.lua", "    function I.Resource()", { "kind", "token" } },
    { "units", "Player.lua", "    function I.HealthFormat(format, sign)", { "h", "pct", "m" } },
    { "units", "Player.lua", "    function I.PowerFormat(format, kind, sign)", { "v", "pct", "kind" } },
    { "units", "Player.lua", "    local function widestForm(format, sign)", { "m" } },
    { "units", "Player.lua", "    function I.PowerSpan(st, kind)", { "m" } },
    { "units", "Player.lua", "    local function healthColor(curve)", {} },
    { "units", "Player.lua", "    local function percentInk(p)", { "p" } },
    { "units", "Player.lua", "    local function hideAtFull(fs, power, kind, alpha)", { "a", "kind" } },
    { "units", "Player.lua", "    local function textWidth(name, st)", { "t", "w" } },
    { "units", "Player.lua", "    local function amount(name)", { "v" } },
    { "units", "Player.lua", "    local function heals(calc)", { "fits", "mine", "others", "all" } },
    { "units", "Player.lua", "    local function absorbs(calc)", { "fits", "over" } },
    { "units", "Player.lua", "    function I.Predict()", { "max", "h", "a", "over", "others", "ha", "whole", "v" } },
    { "units", "Player.lua", "    local function ghostTrack(bar, v)", { "v" } },
    { "units", "Player.lua", "    local function ghostHit(bar, v)", { "v", "was" } },
    { "units", "Player.lua", "    local function ghostToken(bar, token, v)", { "token", "v" } },
    { "units", "Player.lua", "    function I.ShowsMana()", { "token" } },
    { "units", "Player.lua", "    local function plainMana()", { "cur", "max" } },
    { "units", "Player.lua", "    local function onMana()", { "token" } },
    { "units", "Player.lua", "    function I.Level()", { "level" } },
    { "units", "Player.lua", "    function PART.name()", { "name" } },
    { "units", "Player.lua", "    function PART.class()", { "name", "token" } },
    { "units", "Player.lua", "    function PART.level()", { "level" } },
    { "units", "Player.lua", "    function PART.group()", { "index", "group" } },
    { "units", "Player.lua", "    function PART.guild()", { "guild" } },
    { "units", "Player.lua", "    local function paintMaterial()", { "raw", "token" } },
    { "units", "Player.lua", "    function I.Flash(action)", { "action" } },
    { "units", "Player.lua", "    local function percent()", { "p", "h", "m" } },
    { "units", "Player.lua", "    function I.Health(hit)", { "max", "v" } },
    { "units", "Player.lua", "    function I.Power(hit)", { "max", "v", "kind", "token" } },
    { "units", "Player.lua", "    function I.Name()", { "name" } },
    { "units", "Player.lua", "    local function layRails()", { "level", "name", "m" } },
    { "units", "Player.lua", "    function I.RailMax()", { "m" } },
    { "units", "Player.lua", "    local function tooltipShow(self)", {} },
    { "units", "Player.lua", "    local function showsMana()", { "kind" } },
    { "units", "Player.lua", "    local function fadeMana()", { "cur", "max" } },
    { "units", "Player.lua", "    local function fullHealthAlpha(a, hi)", { "v", "hp", "max" } },
    { "units", "Player.lua", "    local function fullManaAlpha(a, hi, health)", { "v", "cur", "max" } },
    { "units", "Player.lua", "    local function watchEnds(on)", { "kind", "token" } },
    { "units", "Player.lua", "    function I.PowerCap()", { "v", "max" } },
    { "units", "Player.lua", "    function I.PowerPaint(frame, m)", { "a" } },
    { "units", "PlayerAuras.lua", "local function lookOf(st, kind, unit, classOf)", { "token" } },
    { "units", "PlayerTiming.lua", "function PT.New(I, o)", { "real", "name", "texture", "craft", "ni", "guid", "auto" } },
    { "units", "PlayerTiming.lua", "    local function ticksOf(spell, channel)", { "spell" } },
    { "units", "PlayerTiming.lua", "    local function paintIvory(s)", { "ni", "spell" } },
    { "units", "PlayerTiming.lua", "    function Ca.Paint()", { "ni", "spell" } },
    { "units", "PlayerTiming.lua", "    function Ca.OnEvent(e, ...)", { "id", "guid" } },

    -- The player's own reads: spell costs, the cast's spell, queued attacks, flags, the PvP
    -- countdown, the timing bars' class and cooldown, the swing's range and speed, the
    -- experience bar's quest and level reads (docs/tasks/secret-reads-spell-cost.yaml). Values
    -- read through PlayerSwing's plain(), which hands back nil for a secret, and XPBar's state(),
    -- which hands back only plain values, are not tracked past those calls.

    { "units", "Player.lua", "function Player.Cut(name, n)", { "name", "n" } },
    { "units", "Player.lua", "function Player.SpellCost(spellID, kind)", { "spellID", "kind", "costs", "c", "aura", "has" } },
    { "units", "Player.lua", "local function plainFlag(name, ...)", { "v" } },
    { "units", "Player.lua", "    local function flag(name)", { "v" } },
    { "units", "Player.lua", "    local function queueList()", { "name" } },
    { "units", "Player.lua", "    function I.Queued()", { "on" } },
    { "units", "Player.lua", "    local function costSpell()", { "spell" } },
    { "units", "Player.lua", "    function I.Cost(spellID)", { "kind", "cost" } },
    { "units", "Player.lua", "    local function onCost(e, castGUID, spellID)", { "spell", "guid", "castGUID" } },
    { "units", "Player.lua", "    local function costsMana(spellID)", { "spellID", "cost" } },
    { "units", "Player.lua", "    local function onEvent(_, e, a1, a2, a3)", { "a1", "a2", "spell" } },
    { "units", "Player.lua", "    local function redraw(key)", { "spell" } },
    { "units", "Player.lua", "    function I.PvPTimer()", { "v" } },
    { "units", "PlayerTiming.lua", "function PT.ClassToken()", { "token" } },
    { "units", "PlayerTiming.lua", "local function gcdRunning()", { "isActive" } },
    { "units", "PlayerTiming.lua", "local function recastsLeft()", { "v" } },
    { "units", "PlayerTiming.lua", "local function spellColor(id)", { "id", "name" } },
    { "units", "PlayerSwing.lua", "local function speedOf(h)", { "raw" } },
    { "units", "PlayerSwing.lua", "local function weaponInSlot(slot)", { "link" } },
    { "units", "PlayerSwing.lua", "    local function weaponIcon(h)", {} },
    { "units", "PlayerSwing.lua", "local function hasWeapon(h)", { "raw" } },
    { "units", "PlayerSwing.lua", "local function itemInRange(id)", {} },
    { "units", "PlayerSwing.lua", "local function swingReach(t)", {} },
    { "units", "PlayerSwing.lua", "function PS.RangeBand()", {} },
    { "units", "PlayerSwing.lua", "function PS.Queued()", { "name" } },
    { "units", "PlayerSwing.lua", "    local function checkRange()", {} },
    { "units", "PlayerSwing.lua", "    local function updateQueue()", {} },
    { "units", "PlayerSwing.lua", "    local function castStarted(spellID)", {} },
    { "units", "PlayerSwing.lua", "    local function swung(dur, t)", { "dur" } },
    { "units", "PlayerSwing.lua", "    function S.OnEvent(e, ...)", { "inRange", "checks" } },
    { "units", "XPBar.lua", "local function atCap()", { "max", "level" } },
    { "units", "XPBar.lua", "local function questId(info)", { "info", "header", "id" } },
    { "units", "XPBar.lua", "local function state(f, id)", { "v" } },
    { "units", "XPBar.lua", "local function counts(QL, id)", {} },
    { "units", "XPBar.lua", "local function same(a, b)", { "label" } },
    { "units", "XPBar.lua", "local function classToken()", { "token" } },

    -- The rail's name, class label and level paths (test_player_rail_secret).

    { "rail", "Player.lua", "    function I.Name()", { "name", "level", "cls" } },
    { "rail", "Player.lua", "    local function layRails()", { "name", "level", "cls" } },
    { "rail", "Player.lua", "    function I.ClassLabel()", { "name", "level", "cls" } },
    { "rail", "Player.lua", "    function I.Level()", { "name", "level", "cls" } },

    -- The cast path (test_player_cast_corrections).

    { "cast", "PlayerTiming.lua", "function PT.New(I, o)", { "ni", "name", "texture", "real", "guid" } },
    { "cast", "Render.lua", "function Render.SetIcon(t, icon)", { "icon" } },

    -- The experience bar's quest counts and faction record (test_xpbar_secret_reads).

    { "xpbar", "XPBar.lua", "function XPBar.Banked()", { "shown", "quests" } },
    { "xpbar", "XPBar.lua", "function XPBar.Read()", { "level", "xp", "max", "rested" } },
    { "xpbar", "XPBar.lua", "function XPBar.ReadRep(level)", { "rep", "rep.*", "name", "lo", "hi" } },

    -- The threat window's title, rows and the mob's name (test_threat_secret). The row's font
    -- strings are named name and value too, and renamed.

    { "threat", "Panel.lua", "local function given(", { "v" } },
    { "threat", "Panel.lua", "function Panel.SetTitle(", { "text" } },
    { "threat", "Panel.lua", "function Panel.Layout(", { "titleRaw" } },
    { "threat", "Panel.lua", "function Panel.SetRow(", { "amount", "top", "name", "value" } },
    { "threat", "Threat.lua", "function Threat.Draw(", { "name" } },
    { "units", "Daylight.lua", "function Daylight.UnitName(unit, element)", { "call()" } },
    { "units", "Player.lua", "    function I.UnitName()", { "name" } },

    -- The rest of the product's game reads, found by test_secret_coverage. Values read through
    -- PlayerSwing's plain() and Player's gameFlag() come back plain and are not tracked.

    { "coverage", "Daylight.lua", "function Daylight.Meter.Seconds(id)", { "length" } },
    { "coverage", "Style.lua", "        local function plainToken(u)", { "token" } },
    { "coverage", "Style.lua", "function Style.GlowEnds(mode, custom, custom2, general, classOf)", { "token" } },
    { "coverage", "Panel.lua", "local function playerClass()", { "token" } },
    { "coverage", "Combo.lua", "local function friendly()", { "there", "attack" } },
    { "coverage", "Threat.lua", "local function paintTab(st, s)", { "class" } },
    { "coverage", "ChatPanel.lua", "local function classToken()", { "token" } },
    { "coverage", "ChatIcons.lua", "local function menuName()", { "n" } },
    { "coverage", "ActionBars.lua", "local function classPigment(class)", { "token" } },
    { "coverage", "Minimap.lua", "local function pigment(prefix, class)", { "token" } },
    { "coverage", "Warm.lua", "local function portraits(out)", { "own", "token" } },
    { "coverage", "Windows.lua", "local function playerClass()", { "token" } },
    { "coverage", "Tooltips.lua", "local function playerClass()", { "token" } },
    { "coverage", "TipLook.lua", "local function levelTag(unit)", { "is" } },
    { "coverage", "Style.lua", "function Style.WindowPigment()", { "class" } },
    { "coverage", "WorkspaceWindowPreview.lua", "function WP.Values()", { "class" } },
    { "coverage", "WindowLine.lua", "local function drawn(f, s)", { "name", "token" } },
    { "coverage", "ActionBars.lua", "function ActionBars.PanelBorder(class)", { "token" } },
    { "coverage", "Player.lua", "function Player.OwnClass()", { "token" } },
    { "coverage", "Player.lua", "local function readForm()", { "token" } },
    { "coverage", "Player.lua", "function Player.Attackable(unit)", {} },
    { "coverage", "Player.lua", "function Player.SpellName(id)", { "name" } },
    { "coverage", "Player.lua", "function Player.SpellKnown(id)", { "known" } },
    { "coverage", "Player.lua", "    function I.Present()", {} },
    { "coverage", "Player.lua", "    local function unitClass()", {} },
    { "coverage", "Player.lua", "    local function healthPercent() return scaled(\"UnitHealthPercent\", U, true) end", {} },
    { "coverage", "Player.lua", "    local function fitOf()", {} },
    { "coverage", "Player.lua", "    local function calculator()", {} },
    { "coverage", "Player.lua", "    function I.Status()", {} },
    { "coverage", "Player.lua", "    function PART.status()", {} },
    { "coverage", "Player.lua", '        combat:SetScript("OnEvent", function(_, _, _, action) I.Flash(action) end)', { "action" } },
    { "coverage", "GroupHeader.lua", "function GroupHeader.List(", { "Setting()" } },
    { "coverage", "Party.lua", "local function visibility()", { "Setting()" } },
    { "coverage", "Raid.lua", "local function inParty()", { "Setting()" } },
    { "coverage", "Raid.lua", "local function lastGroup()", { "GetNumGroupMembers()", "GetRaidRosterInfo()" } },
    { "coverage", "Raid.lua", "function Raid.SetupKey(", { "Setting()" } },
    { "coverage", "Raid.lua", "function Raid.LiveSize(", { "GetNumGroupMembers()" } },
    { "coverage", "Raid.lua", "local function unitStore()", { "GetNumGroupMembers()" } },
    { "coverage", "Raid.lua", "function Raid.SizeFor(", { "n" } },
    { "coverage", "Player.lua", "    local function isSelf()", { "same" } },
    { "coverage", "GroupHeader.lua", "    function A.Dispel(", { "GetFrameLevel()", "IsForbidden()" } },
    { "coverage", "GroupHeader.lua", "    local function clearPrivate(", {} },
    { "coverage", "GroupHeader.lua", "    local function addPrivate(", { "id" } },
    { "coverage", "GroupHeader.lua", "    function A.SyncPrivate(", { "IsVisible()" } },
    { "coverage", "Render.lua", "local function cueLayer(", { "GetFrameLevel()" } },
    { "coverage", "PlayerAuras.lua", "    function api.Sight(", { "v" } },
    { "coverage", "PlayerSwing.lua", "local function shootsAutoShot()", { "class" } },
    { "coverage", "PlayerSwing.lua", "local function readBowSpeed()", {} },
    { "coverage", "PlayerSwing.lua", "local function readMoving()", {} },
    { "coverage", "PlayerSwing.lua", "    local function fighting()", {} },
    { "coverage", "PlayerSwing.lua", "    local function readAttack()", {} },
    { "coverage", "PlayerSwing.lua", "    local function layLane(lane, W, H, k, attached, signature, own)", {} },
    { "coverage", "PlayerSwing.lua", "    local function layHouse(o, lanes, W, k, x0, y0, attached, split, own)", {} },
    { "coverage", "PlayerSwing.lua", '        ev:SetScript("OnEvent", function(_, e, ...) S.OnEvent(e, ...) end)', {} },
    { "coverage", "Portrait.lua", '            e:SetScript("OnEvent", function(_, event, u)', { "u" } },
    { "coverage", "Portrait.lua", "    local function mine(u)", { "u", "own" } },
    { "coverage", "Warm.lua", "local function eyes(out)", { "own" } },
    { "coverage", "CombatEdge.lua", "    local function fighting()", { "on" } },
    { "coverage", "Eyes.lua", "function Eyes.Key(I)", { "token", "rank", "id" } },
    { "coverage", "Eyes.lua", "    local function struck(by)", { "by", "own", "pet" } },
    { "coverage", "Eyes.lua", '            events:SetScript("OnEvent", function(_, e, _, _, _, by)', { "by" } },

    -- The Raid's size paths take a size from any caller, a secret one included
    -- (test_raid_r3_round2, docs/tasks/raid-r3.yaml corrections.round2).

    { "raidsize", "Raid.lua", "local function size(", { "n" } },
    { "raidsize", "Raid.lua", "local function pick(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.StoreKey(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.SizeFor(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.SetEditing(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.Settings(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.Own(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.Set(", { "key", "value", "n" } },
    { "raidsize", "Raid.lua", "function Raid.Copy(", { "from", "to" } },
    { "raidsize", "Raid.lua", "function Raid.Reset(", { "n" } },
    { "raidsize", "Raid.lua", "function Raid.SetupKey(", { "n", "Setting()" } },

    -- Enemy nameplates' reads (test_plates, docs/tasks/p2-plates.yaml): the unit's answers, the
    -- plate's anchors and sizes, Daylight UI's name and level text.

    { "plates", "Plates.lua", "local function ask(f, ...)", { "v" } },
    { "plates", "Plates.lua", "local function pairOf(s)", { "unit", "token" } },
    { "plates", "Plates.lua", "local function rankOf(s)", { "unit" } },
    { "plates", "Plates.lua", "local function levelInk(s)", { "unit" } },
    { "plates", "Plates.lua", "local function hostile(unit)", { "unit", "player" } },
    { "plates", "Plates.lua", "local function number(v)", { "v" } },
    { "plates", "Plates.lua", "local function unitOf(s)", { "v" } },
    { "plates", "Plates.lua", "local function textHeight(fs)", { "size" } },
    { "plates", "Plates.lua", "local function railRoom(s, T, lift, show)", { "Setting()" } },
    { "plates", "Plates.lua", "layoutRail = function(s)", { "text", "lv", "GetText()" } },
    { "plates", "Plates.lua", "local function draw(s)", { "unit", "flag" } },
    { "plates", "Plates.lua", "local function hold(s, r)", { "GetAlpha()" } },
    { "plates", "Plates.lua", "local function onAlpha(r, a)", { "a" } },
    { "plates", "Plates.lua", "local function paint(frame, parts)", {} },
    { "plates", "Plates.lua", "local function settle(frame)", { "unit" } },
    { "plates", "Plates.lua", "local function health(s)", { "v", "max" } },
    { "plates", "Plates.lua", "local function onHealth(p, instant)", { "v", "max", "was" } },
    -- The renderer's side: a secret tapped answer reaches only the ...FromBoolean setters.
    { "plates", "Render.lua", "function Render.PlatePaint(t, o)", { "flag", "tapFlag" } },

    -- The totem timers' reads (test_totems, docs/tasks/p2-totems.yaml fix1): a timer's slot or
    -- ID, and the sizes that give the room between timers.

    { "totems", "Totems.lua", "local function slotOf(btn)", { "slot", "GetID()" } },
    { "totems", "Totems.lua", "local function element(btn)", { "slot", "GetID()" } },
    { "totems", "Totems.lua", "local function room(btn, icon)", { "spacing", "bw", "iw", "GetWidth()", "unit" } },
}

-- == Source ==

-- The product's Lua files, in the TOC's order.
function M.productFiles()
    local out = {}
    for line in io.lines(H.ROOT .. "PinnoUI.toc") do
        line = line:gsub("\r$", "")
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
