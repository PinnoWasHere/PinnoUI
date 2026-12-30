local stub = require("stub")
local W = require("profiles_world")

-- Renamed.lua: what a player saved while the addon was called PinlineUI is theirs under its new name.

local PLAYER, OLD_PLAYER = "plugin.PinnoUI.player", "plugin.PinlineUI.player"

local function errors() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- v as the addon saved it under its old name.
local function old(v)
    if type(v) == "string" then return (v:gsub("PinnoUI", "PinlineUI")) end
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[old(k)] = old(x) end
    return t
end

-- A session with settings, places, a scaled frame and a second profile of its own: what it shows, what it saves,
-- its list of profiles and what Daylight UI shares of it.
local function played()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("minimap.textSize", 11)
    ns.Daylight.Mover.SetSpot(PLAYER, 40, 50)
    ns.Daylight.Mover.SetPieceScale(PLAYER, 1.5)
    ns.Profiles.Copy(W.id(ns, "Default"), "Raid")
    ns.Profiles.SetKind(W.id(ns, "Raid"), "full")
    ns.Daylight.SetOwn("minimap.textSize", 30)
    ns.Daylight.Mover.SetSpot(PLAYER, -100, -20)
    DUI, ns = W.use(DUI, ns, "Raid")
    local want, list, shared = W.state(DUI, ns), W.text(ns.mod.db.profiles), W.deep(DUI.Profiles.Snapshot())
    return want, W.logout(DUI), list, old(shared)
end

T.test("renamed: settings, places, sizes, profiles and the way back are as they were", function()
    local want, saved, list = played()
    local DUI, ns = W.load(old(saved))
    T.eq(table.concat(W.changes(want, W.state(DUI, ns)), "\n"), "")
    T.eq(W.text(ns.mod.db.profiles), list)
    T.eq((ns.Daylight.Mover.Saved(PLAYER)), 40)
    T.eq(ns.Profiles.HasBack(), true)
    T.eq(ns.Profiles.GoBack(), true)
    DUI, ns = W.reload(DUI)
    T.near((ns.Daylight.Mover.Saved(PLAYER)), -100, 0.5, "the way back holds the places too")
    errors()
end)

T.test("renamed: every Daylight UI profile comes along, and the old name's settings stay as they were", function()
    local _, saved = played()
    local file = old(saved)
    local name = next(file.profileData)
    file.profileData.Other = W.deep(file.profileData[name])
    file.profileData.Other.modules.PinlineUI.minimap.textSize = 17
    local was = W.deep(file.profileData.Other)
    local DUI = W.load(file)
    local p = DUI.DB.Root().profileData.Other
    T.eq(p.modules.PinnoUI.minimap.textSize, 17)
    T.eq(p.positions[PLAYER][1], 40)
    p.modules.PinlineUI.movedTo = nil
    T.eq(W.text(p.modules.PinlineUI), W.text(was.modules.PinlineUI))
    T.eq(W.text(p.positions[OLD_PLAYER]), W.text(was.positions[OLD_PLAYER]))
    errors()
end)

T.test("renamed: it wins over an earlier addon's settings of the new name, and those are kept", function()
    local _, saved = played()
    local file = old(saved)
    for _, p in pairs(file.profileData) do
        p.modules.PinnoUI = { minimap = { textSize = 5 } }
        p.positions[PLAYER] = { 1, 2 }
    end
    local DUI, ns = W.load(file)
    T.eq(ns.Get("minimap.textSize"), 11)
    T.eq((ns.Daylight.Mover.Saved(PLAYER)), 40)
    T.eq(DUI.DB.Active().modules.PinlineUI.replaced.minimap.textSize, 5)
    errors()
end)

T.test("renamed: it comes along once, so a later change and a reset place hold", function()
    local _, saved = played()
    local DUI, ns = W.load(old(saved))
    ns.Daylight.SetOwn("minimap.textSize", 23)
    DUI.DB.Positions()[PLAYER] = nil
    DUI, ns = W.reload(DUI)
    T.eq(ns.Get("minimap.textSize"), 23)
    T.eq(DUI.DB.Positions()[PLAYER], nil)
    errors()
end)

T.test("renamed: a pick of ours in Daylight UI's settings follows, and so does the damage font", function()
    local _, saved = played()
    local file = old(saved)
    for _, p in pairs(file.profileData) do
        p.modules.UnitFrames = { party = { style = "PinlineUI:party", sizes = { ["PinlineUI:party"] = { 120, 40 } } } }
    end
    local font = "Interface\\AddOns\\PinlineUI\\Media\\Fonts\\AsapCondensed-600.ttf"
    local ns = { }
    file.damageFont = font
    local was = _G.DAMAGE_TEXT_FONT
    _G.DaylightUIDB, _G.DAMAGE_TEXT_FONT = file, font
    assert(loadfile(stub.PLUGIN_DIR .. "Renamed.lua"))("PinnoUI", ns)
    local party = select(2, next(file.profileData)).modules.UnitFrames.party
    local now = _G.DAMAGE_TEXT_FONT
    _G.DAMAGE_TEXT_FONT = was
    T.eq(party.style, "PinnoUI:party")
    T.eq(party.sizes["PinnoUI:party"][1], 120)
    T.eq(file.damageFont, "Interface\\AddOns\\PinnoUI\\Media\\Fonts\\AsapCondensed-600.ttf")
    T.eq(now, file.damageFont)
end)

local function all(shared, DUI, without)
    local take = {}
    for _, p in ipairs(DUI.Profiles.Parts(shared)) do take[p.key] = p.key ~= without end
    return take
end

T.test("renamed: a profile shared under the old name imports whole", function()
    local want, _, _, shared = played()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("minimap.textSize", 9)
    T.truthy(DUI.Profiles.Check(shared))
    DUI.Profiles.ImportInto(shared, all(shared, DUI))
    DUI, ns = W.reload(DUI)
    T.eq(table.concat(W.changes(want, W.state(DUI, ns)), "\n"), "")
    errors()
end)

T.test("renamed: an old import without its places leaves the player's own, not the ones from before the new name", function()
    local _, saved, _, shared = played()
    local DUI, ns = W.load(old(saved))
    ns.Daylight.Mover.SetSpot(PLAYER, 77, 7)
    T.truthy(DUI.Profiles.Check(shared))
    DUI.Profiles.ImportInto(shared, all(shared, DUI, DUI.Profiles.POSITIONS))
    DUI, ns = W.reload(DUI)
    T.near((ns.Daylight.Mover.Saved(PLAYER)), 77, 0.5)
    errors()
end)

T.test("renamed: a font picked by its old menu name keeps its file", function()
    local _, ns = W.fresh()
    T.eq(ns.Media.Listed("lsm:Pinline 450"), "Pinline450")
    T.eq(ns.Media.Listed("lsm:Pinno 450"), "Pinline450")
    T.eq(ns.Media.Listed("lsm:Comic Page"), "Pinline450")
end)
