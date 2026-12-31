local stub = require("stub")
local R = require("reach")
local PW = require("craftworld")
local BW = require("bookworld")
local GW = require("guildworld")
local SW = require("socialworld")
require("former_look").Use()

-- The Chromatic window's shared look on Daylight UI's Professions, Spellbook and talents, Guild
-- and Social windows (docs/tasks/p3-window-reach.yaml): dressed, given back alone by each window's
-- switch, given back on a lost version, and each window's own function kept.

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

local function settle() frame(30) end

local function npcWindow() return DaylightUINpc end

-- == Professions ==

local function openCraft()
    PW.Open(197)
    frame(20)
    T.truthy(DaylightUICraft:IsShown(), "fixture: the profession window open")
    return DaylightUICraft
end

T.test("windows reach: Professions wears the shared look, gives itself back alone and on a lost version", function()
    local DUI, ns = R.load(PW.world({}))
    R.round(DUI, ns, "craft", openCraft, R.MAJOR, npcWindow, settle)
end)

T.test("windows reach: Professions keeps its function: a tab click opens that profession", function()
    local DUI, ns = R.load(PW.world({}))
    R.set(ns, "enabled", true)
    local f = openCraft()
    R.dressedAs(DUI, ns, f, R.MAJOR, "craft")
    T.truthy(f.tabs and #f.tabs >= 2, "fixture: two profession tabs")
    stub.Advance(1)
    local other
    for _, b in ipairs(f.tabs) do
        if not b.picked then other = other or b end
    end
    other:Click()
    T.eq(#PW.Calls("OpenTradeSkill"), 1, "the game was asked to open the other profession")
    settle()
    R.dressedAs(DUI, ns, f, R.MAJOR, "craft after the switch")
    R.noErrors()
end)

-- == Spellbook and talents ==

local function openBook()
    BW.Open(BW.SPELLBOOK)
    frame(20)
    T.truthy(DaylightUIBook:IsShown(), "fixture: the book open")
    return DaylightUIBook
end

T.test("windows reach: the Spellbook wears the shared look, gives itself back alone and on a lost version", function()
    local DUI, ns = R.load(BW.world({}))
    R.round(DUI, ns, "book", openBook, R.MAJOR, npcWindow, settle)
end)

T.test("windows reach: the Spellbook keeps its function: N switches to talents and back", function()
    local DUI, ns = R.load(BW.world({}))
    R.set(ns, "enabled", true)
    local f = openBook()
    T.eq(f.current, "spells")
    BW.Toggle(BW.TALENTS)
    settle()
    T.eq(f.current, "talents", "the talents page, as Daylight UI shows it")
    R.dressedAs(DUI, ns, f, R.MAJOR, "book on talents")
    R.noErrors()
end)

-- == Guild ==

-- The guild module's start and its clubs loaded, as Daylight UI's own test_guild.lua loads it.
local function loadGuild()
    local DUI, ns = R.load(GW.world({}))
    stub.guild.Data.Start()
    GW.ClubsLoad()
    return DUI, ns
end

local function openGuild()
    if not (DaylightUIGuild and DaylightUIGuild:IsShown()) then GW.Toggle() end
    frame(20)
    T.truthy(DaylightUIGuild:IsShown(), "fixture: the guild window open")
    return DaylightUIGuild
end

T.test("windows reach: the Guild window wears the shared look, gives itself back alone and on a lost version", function()
    local DUI, ns = loadGuild()
    R.round(DUI, ns, "guild", openGuild, R.MAJOR, npcWindow, settle)
end)

T.test("windows reach: the Guild window keeps its function: its tabs switch pages", function()
    local DUI, ns = loadGuild()
    R.set(ns, "enabled", true)
    local f = openGuild()
    T.truthy(f:IsShown(), "fixture: open")
    local W = stub.guild.Window
    local ids = {}
    for _, b in ipairs(f.tabs or {}) do ids[#ids + 1] = b.id end
    T.truthy(#ids >= 2, "fixture: tabs")
    stub.Key(function() W.ShowTab(ids[2], true) end)
    settle()
    T.eq(f.tab or f.current, ids[2], "the second tab's page")
    R.dressedAs(DUI, ns, f, R.MAJOR, "guild on its second tab")
    R.noErrors()
end)

-- == Social ==

local function openSocial()
    if not (DaylightUISocial and DaylightUISocial:IsShown()) then SW.Toggle() end
    frame(20)
    T.truthy(DaylightUISocial:IsShown(), "fixture: the social window open")
    return DaylightUISocial
end

T.test("windows reach: the Social window wears the shared look, gives itself back alone and on a lost version", function()
    local DUI, ns = R.load(SW.world({}))
    R.round(DUI, ns, "social", openSocial, R.MAJOR, npcWindow, settle)
end)

T.test("windows reach: the Social window keeps its function: its tabs switch pages", function()
    local DUI, ns = R.load(SW.world({}))
    R.set(ns, "enabled", true)
    local f = openSocial()
    local W = stub.social.Window
    local ids = {}
    for _, b in ipairs(f.tabs or {}) do ids[#ids + 1] = b.id end
    T.truthy(#ids >= 2, "fixture: tabs")
    stub.Key(function() W.ShowTab(ids[2], true) end)
    settle()
    T.eq(f.tab or f.current, ids[2], "the second tab's page")
    R.dressedAs(DUI, ns, f, R.MAJOR, "social on its second tab")
    R.noErrors()
end)

T.test("windows reach: a window off its switch costs no repaint while the others stay dressed", function()
    local DUI, ns = R.load(SW.world({}))
    R.set(ns, "enabled", true)
    openSocial()
    R.set(ns, "guildOn", false)
    local repaints = 0
    local repaint = DUI.Win.Repaint
    DUI.Win.Repaint = function(...)
        repaints = repaints + 1
        return repaint(...)
    end
    for _ = 1, 5 do R.set(ns, "bodyAlpha", 0.6) end
    DUI.Win.Repaint = repaint
    T.eq(repaints, 0, "a look change asks Daylight UI for nothing")
    T.eq(ns.Windows.Pending(), 0)
    R.native(DUI, ns, DaylightUISocial, "social stays off")
    T.near(R.dressedOnShow(DUI, ns, DaylightUINpc, "npc"), 0.6, 1e-6, "the NPC window follows the look")
    R.noErrors()
end)

T.test("windows reach: a closed window is not painted at a look change, and shows the new look as it opens", function()
    local DUI, ns = loadGuild()
    local f = openGuild()
    R.set(ns, "enabled", true)
    R.dressedAs(DUI, ns, f, R.MAJOR, "guild")
    local well = ns.Windows.Body(f).housing.well
    f:Hide()
    local paints = 0
    local paint = ns.Render.HousingPaint
    ns.Render.HousingPaint = function(...)
        paints = paints + 1
        return paint(...)
    end
    R.set(ns, "bodyAlpha", 0.3)
    T.eq(paints, 0, "no closed window painted")
    T.near(R.vc(well)[4], 0.75, 1e-6, "the closed guild keeps its last paint")
    f:Show()
    T.eq(paints, 1, "painted as it shows")
    T.near(R.vc(well)[4], 0.3, 1e-6, "the new look")
    f:Hide()
    R.set(ns, "bodyAlpha", 0.4)
    f:SetShown(true)
    T.near(R.vc(well)[4], 0.4, 1e-6, "SetShown shows the new look too")
    ns.Render.HousingPaint = paint
    f:Hide()
    R.set(ns, "enabled", false)
    f:Show()
    R.native(DUI, ns, f, "guild off, opened after")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)
