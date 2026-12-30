local stub = require("stub")
local W = require("party_world")

T.test("party S2: Quickblade follows the range switch before and during a test", function()
    local DUI, ns = W.Load({ solo = true })
    DUI:Set("UnitFrames", "range.enabled", false)
    DUI.SetTestMode(true)
    local f = ns.Party.Sample(4).Frame()
    T.eq(stub.Text(f.rail.name), W.Named("Quickblade Vane"))
    T.eq(stub.Plain(f.frame:GetAlpha()), 1, "Quickblade with range fade off")
    T.falsy(f.frame.fadeWhole)
    DUI:Set("UnitFrames", "range.enabled", true)
    T.near(stub.Plain(f.frame:GetAlpha()), 0.45)
    T.truthy(f.frame.fadeWhole)
    DUI:Set("UnitFrames", "range.enabled", false)
    T.eq(stub.Plain(f.frame:GetAlpha()), 1)
    T.falsy(f.frame.fadeWhole)
    DUI.SetTestMode(false)
    W.Clean()
end)

T.test("party S2: an unreadable separate group opacity falls back to the global one", function()
    local DUI, ns = W.Load()
    local tile = ns.Party.Tile(1)
    stub.units.party1.inRange = false
    DUI:Set("UnitFrames", "range.groupOwn", true)
    DUI:Set("UnitFrames", "range.alphaGroup", 0.25)
    tile.Range()
    local before = stub.Plain(tile.Frame().frame:GetAlpha())
    local read = ns.Daylight.Setting
    ns.Daylight.Setting = function(scope, path)
        if scope == "UnitFrames" and path == "range.alphaGroup" then return stub.Secret(0.25) end
        return read(scope, path)
    end
    tile.Range()
    ns.Daylight.Setting = read
    T.near(before, 0.25)
    T.near(stub.Plain(tile.Frame().frame:GetAlpha()), 0.45)
    W.Clean()
end)

T.test("party S2: the class's friendly spell beats an invalid group distance and a hostile range pick", function()
    local DUI, ns = W.Load()
    local f, member = ns.Party.Tile(1).Frame(), stub.units.party1
    DUI:Set("UnitFrames", "range.spell", "8053")
    stub.knownSpells[8053] = true
    member.inRange = true
    stub.EnterCombat()
    for _, pair in ipairs({ { "MAGE", 1459 }, { "SHAMAN", 331 }, { "PALADIN", 635 }, { "DRUID", 5185 },
            { "PRIEST", 2050 } }) do
        local class, id = pair[1], pair[2]
        stub.units.player.class, stub.knownSpells[id] = class, true
        member.spellRange = { [id] = stub.Secret(false), [8053] = true }
        stub.RunOnUpdate(f.rangeDriver, 0.25)
        T.near(stub.Plain(f.frame:GetAlpha()), 0.45, 1e-6, class)
        member.spellRange[id] = true
        member.inRange = false
        stub.RunOnUpdate(f.rangeDriver, 0.25)
        T.near(stub.Plain(f.frame:GetAlpha()), 1, 1e-6, class)
        stub.knownSpells[id], member.inRange = nil, true
    end
    stub.LeaveCombat()
    W.Clean()
end)

T.test("party S2: whole-frame fade follows separate party opacity, releases its buffer and never dims self", function()
    local DUI, ns = W.Load()
    ns.Party.Set("showPlayer", true)
    local tile, own = ns.Party.Tile(2), ns.Party.Tile(1)
    local f, member = tile.Frame(), stub.units.party1
    stub.units.player.inRange, member.inRange = false, stub.Secret(false)
    DUI:Set("UnitFrames", "range.alpha", 0.4)
    DUI:Set("UnitFrames", "range.alphaGroup", 0.25)
    DUI:Set("UnitFrames", "range.groupOwn", true)
    tile.Range()
    own.Range()
    T.near(stub.Plain(f.frame:GetAlpha()), 0.25)
    T.eq(f.frame.fadeWhole, true, "whole art, including the tab and power strip")
    T.near(stub.Plain(own.Frame().frame:GetAlpha()), 1)
    T.falsy(own.Frame().frame.fadeWhole)
    T.near(stub.Plain(ns.Party.Tile(3).Frame().frame:GetAlpha()), 1)
    tile.FadePaint(f.frame, 0.8)
    T.near(stub.Plain(f.frame:GetAlpha()), 0.2, 1e-6, "range multiplies the frame fade")
    DUI:Set("UnitFrames", "range.groupOwn", false)
    T.near(stub.Plain(f.frame:GetAlpha()), 0.32)
    DUI:Set("UnitFrames", "range.enabled", false)
    T.near(stub.Plain(f.frame:GetAlpha()), 0.8)
    T.falsy(f.frame.fadeWhole)
    DUI:Set("UnitFrames", "range.enabled", true)
    T.truthy(f.frame.fadeWhole)
    stub.EnterCombat()
    W.Assign(ns.Party.Header():GetAttribute("child1"), nil)
    T.falsy(f.frame:IsShown())
    stub.LeaveCombat()
    T.falsy(f.frame.fadeWhole, "the departed member leaves no buffer request")
    ns.Daylight.SetOwn("party.enabled", false)
    T.falsy(ns.Party.Tile(2).Frame().frame.fadeWhole)
    W.Clean()
end)

T.test("party S2: an invalid spell falls back to the game, an unchecked or absent member stays readable", function()
    local _, ns = W.Load()
    local tile, member = ns.Party.Tile(1), stub.units.party1
    local f = tile.Frame()
    stub.knownSpells[1459] = true
    member.spellRange, member.inRange = nil, stub.Secret(false)
    tile.Range()
    T.near(stub.Plain(f.frame:GetAlpha()), 0.45)
    member.offline = true
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    T.near(stub.Plain(f.frame:GetAlpha()), 1, 1e-6, "offline should not double dim")
    member.offline = false
    stub.FireEvent("UNIT_CONNECTION", "party1", true)
    T.near(stub.Plain(f.frame:GetAlpha()), 0.45)
    member.inRange = nil
    -- The pin normally marks both UnitInRange results secret. Only a
    -- readable false for the second return identifies an unchecked unit.
    stub.plainSecrets = true
    tile.Range()
    stub.plainSecrets = nil
    T.eq(f.range.read, "unchecked")
    T.near(stub.Plain(f.frame:GetAlpha()), 1)
    T.falsy(f.frame.fadeWhole)
    W.Clean()
end)
