local stub = require("stub")
local W = require("profiles_world")

-- PenUltimate UI's saved profiles inside a Daylight UI profile that Daylight UI copies, shares, imports or resets, by
-- its own functions (DaylightUI/Profiles.lua Create, Snapshot, Encode, Decode, ImportInto, ResetPreset), and shared by
-- two characters.

local PLAYER = "plugin.PenUltimateUI.player"

local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

local function on(gap)
    local DUI, ns = W.fresh()
    W.codec()
    ns.Daylight.SetOwn("minimap.textSize", gap)
    return DUI, ns
end

-- A session with a full setup, Raid, beside the one in use: another text size, another spot, the minimap off.
local function two()
    local DUI, ns = on(11)
    ns.Daylight.SetOwn("minimap.enabled", false)
    ns.Daylight.Mover.SetSpot(PLAYER, 40, 50)
    ns.Profiles.Copy(W.id(ns, "Default"), "Raid")
    ns.Profiles.SetKind(W.id(ns, "Raid"), "full")
    ns.Daylight.SetOwn("minimap.textSize", 30)
    ns.Daylight.SetOwn("minimap.enabled", true)
    ns.Daylight.Mover.SetSpot(PLAYER, -100, -20)
    return DUI, ns
end

local function parts(shared, DUI, without)
    local take = {}
    for _, p in ipairs(DUI.Profiles.Parts(shared)) do take[p.key] = p.key ~= without end
    return take
end

local function export(DUI) return W.deep(DUI.Profiles.Decode(DUI.Profiles.Encode(DUI.Profiles.Snapshot()))) end

T.test("profiles carried: an export between a switch and its reload is the new setup, whole, and moves no other character", function()
    local DUI, ns = two()
    T.eq(ns.Profiles.Use(W.id(ns, "Raid")), true)
    local shared = export(DUI)
    T.eq(shared.modules.PenUltimateUI.minimap.textSize, 11)
    T.eq(shared.positions[PLAYER][1], 40)

    -- Imported over it by another character, with the places kept, before the first one's next load.
    local rec = W.mine(DUI).pinlineProfile
    DUI, ns = W.reload(DUI)
    ns.Daylight.Mover.SetSpot(PLAYER, 77, 7)
    DUI.Profiles.ImportInto(shared, parts(shared, DUI, DUI.Profiles.POSITIONS))
    W.mine(DUI).pinlineProfile = rec
    DUI, ns = W.reload(DUI)
    T.near((ns.Daylight.Mover.Saved(PLAYER)), 77, 0.5, "the places kept at the import")
    T.eq(ns.Profiles.Active(), "Raid")
    errors()
end)

-- Daylight UI gives a character that shares a first name the other's record (DB.AdoptOldKeys).
T.test("profiles carried: a way back copied to another character's record is not theirs", function()
    local DUI, ns = two()
    DUI, ns = W.use(DUI, ns, "Raid")
    T.eq(ns.Profiles.HasBack(), true, "fixture")
    local saved = W.logout(DUI)
    saved.characters[DUI.DB.CharKey()].pinlineProfile.guid = "Player-9-9"
    local _, other = W.load(saved)
    T.eq(other.Profiles.HasBack(), false)
    errors()
end)

T.test("profiles carried: the way back is not offered in a Daylight UI profile that took the name of a renamed one", function()
    local DUI, ns = two()
    DUI, ns = W.use(DUI, ns, "Raid")
    local name = DUI.DB.ActiveName()
    T.eq(ns.Profiles.HasBack(), true, "fixture")
    local saved = W.logout(DUI)
    local other = W.logout((on(5)))
    saved.profileData[name] = other.profileData[name]
    DUI, ns = W.load(saved)
    T.eq(ns.mod.db.minimap.textSize, 5, "fixture: another profile of that name")
    T.eq(ns.Profiles.HasBack(), false)
    errors()
end)

T.test("profiles carried: a copy of a renamed Daylight UI profile under its old name has no way back of the old one", function()
    local DUI, ns = two()
    local name = "A"
    DUI.Profiles.Create(name)
    DUI.Profiles.Choose("character", name)
    DUI, ns = W.reload(DUI)
    DUI, ns = W.use(DUI, ns, "Raid")
    T.eq(ns.Profiles.HasBack(), true, "fixture")
    T.truthy(DUI.Profiles.Rename(name, "B"), "fixture: renamed")
    T.eq(DUI.Profiles.Create(name, nil, "B"), name, "fixture: copied")
    DUI.Profiles.Choose("character", name)
    DUI, ns = W.reload(DUI)
    T.eq(DUI.DB.ActiveName(), name, "fixture: the copy is in use")
    T.eq(#ns.Profiles.List(), 2, "with the list")
    T.eq(ns.Profiles.HasBack(), false)
    errors()
end)

T.test("profiles carried: two profiles of one name in a list are two in the page, each deleted and used as itself", function()
    local DUI, ns = two()
    ns.Profiles.Create("Twin")
    select(2, W.id(ns, "Twin")).name = "Raid"
    local list = ns.Profiles.List()
    T.eq(#list, 3)
    T.eq(list[2].name .. ", " .. list[3].name, "Raid, Raid (2)")
    local full
    for _, p in ipairs(list) do if p.kind == "full" then full = p end end
    local other = list[2] == full and list[3] or list[2]
    T.eq(ns.Profiles.Delete(other.id or other.name), true)
    list = ns.Profiles.List()
    T.eq(#list, 2)
    T.eq(list[2].kind, "full", "the full setup is there")
    T.eq(ns.Profiles.Use(list[2].id or list[2].name), true)
    DUI, ns = W.reload(DUI)
    T.eq(ns.mod.db.minimap.textSize, 11)
    errors()
end)

T.test("profiles carried: what an earlier build has to give back to Daylight UI is in no profile", function()
    local DUI, ns = two()
    local settings = select(2, W.id(ns, "Raid")).settings
    settings.instances.threat.meterPrior, settings.instances.meter_main.meterPrior = true, true
    settings.meter.meterPrior = true
    DUI:Set("InfoPanel", "threat.enabled", false)
    DUI, ns = W.reload(DUI)
    DUI, ns = W.use(DUI, ns, "Raid")
    T.eq(DUI:Get("InfoPanel", "threat.enabled"), false, "Daylight UI's threat window stays off")
    T.isnil(ns.mod.db.meter.meterPrior)

    -- The one of the settings in use stays with them, in no copy.
    local threat = ns.mod.db.instances.threat
    threat.meterPrior, threat.priorReport = false, { reason = "ambiguous" }
    ns.Profiles.Copy(W.id(ns, "Raid"), "Copy")
    T.isnil(select(2, W.id(ns, "Copy")).settings.instances.threat.meterPrior)
    T.eq(ns.Profiles.Use(W.id(ns, "Default")), true)
    T.eq(W.db(ns).instances.threat.meterPrior, false)
    errors()
end)

T.test("profiles carried: Daylight UI's export takes PenUltimate UI's settings, places and list whole", function()
    local DUI, ns = two()
    ns.Daylight.Mover.SetPieceScale(PLAYER, 1.5)
    local want, list = W.state(DUI, ns), W.text(ns.mod.db.profiles.saved)
    local shared = W.deep(DUI.Profiles.Decode(DUI.Profiles.Encode(DUI.Profiles.Snapshot())))
    DUI, ns = W.load()
    W.codec()
    DUI.Profiles.ImportInto(shared, parts(shared, DUI))
    DUI, ns = W.reload(DUI)
    T.eq(table.concat(W.changes(want, W.state(DUI, ns)), "\n"), "")
    T.eq(W.text(ns.mod.db.profiles.saved), list)
    errors()
end)

T.test("profiles carried: a stranger's list places PenUltimate UI's own frames alone", function()
    local DUI, ns = two()
    local shared = W.deep(DUI.Profiles.Decode(DUI.Profiles.Encode(DUI.Profiles.Snapshot())))
    local places
    for _, e in pairs(shared.modules.PenUltimateUI.profiles.saved) do if e.name == "Raid" then places = e.places end end
    places.gradients = { [PLAYER] = { 1, 0, 0 } }
    places.positions["unitframes.player"] = { 1, 1 }
    places.positions[5] = { 1, 1 }
    places.frameScales = { ["unitframes.player"] = 2, [PLAYER] = 1.5 }
    places.frameLocks = { ["unitframes.player"] = true, [PLAYER] = true }
    places.scale = { [PLAYER] = 1 }
    places.localFont = { [PLAYER] = 1 }
    places.odd = 5
    DUI, ns = on(5)
    DUI.DB.Positions()["unitframes.player"] = { 300, 200 }
    DUI.DB.General().gradients = DUI.DB.General().gradients or {}
    DUI.Profiles.ImportInto(shared, parts(shared, DUI, DUI.Profiles.POSITIONS))
    DUI, ns = W.reload(DUI)
    local theirs = W.daylight(DUI)
    DUI, ns = W.use(DUI, ns, "Raid")
    T.eq((ns.Daylight.Mover.Saved(PLAYER)), 40, "fixture: it is used")
    T.eq(DUI.DB.General().frameScales[PLAYER], 1.5)
    T.eq(DUI.DB.General().frameLocks[PLAYER], true)
    local now = W.daylight(DUI)
    for _, saved in ipairs({ theirs, now }) do for _, c in pairs(saved.characters) do c.pinlineProfile = nil end end
    T.eq(table.concat(W.changes(theirs, now), "\n"), "", "nothing of Daylight UI's")
    errors()
end)
