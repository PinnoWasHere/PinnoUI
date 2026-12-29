local stub = require("stub")
local W = require("party_world")
require("former_look").Use()

-- Party portraits (Study 058-C-R2; docs/tasks/p3-portraits.yaml): left of each member at 24 px,
-- 4 px out, centered on the body, the bevel mirrored; the aura rows on that side start past
-- them and the edge's outer half, a plain gap like Daylight UI's ring reach; test mode's fixtures
-- never read a live unit.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function partOf(tile)
    for _, p in ipairs(tile.Parts() or {}) do
        if p.Box then return p end
    end
end

local function load(o)
    local DUI, ns = W.Load(o)
    ns.Daylight.SetOwn("portraits.enabled", true)
    return DUI, ns
end

T.test("party portraits: left of each member, its set size and gap, centered, mirrored, the member's class art", function()
    local _, ns = load()
    local seen = {}
    for i = 1, 3 do
        local tile = ns.Party.Tile(i)
        if tile and tile.Present() then
            local f = tile.Frame()
            local box = partOf(tile).Box()
            T.truthy(box:IsShown(), "shown " .. i)
            local k = f.px.k / REF
            near(box:GetWidth() * f.px.k, math.floor(24 * k + 0.5), "24 px", 1e-6)
            local p1, rel, p2, x, y = box:GetPoint(1)
            T.eq(p1, "TOPRIGHT")
            T.eq(rel, f.health)
            T.eq(p2, "TOPLEFT")
            near(x * f.px.k, -math.floor(ns.Style.PORTRAIT.party.gap * k + 0.5), "its gap out", 1e-6)
            near(y * f.px.k, math.floor(-f.px.H / 2 + math.floor(24 * k + 0.5) / 2 + 0.5), "centered on the body", 1e-6)
            local h = box.housing
            T.eq(h.last.side, "right", "the bevel mirrored on the left")
            T.isnil(box:IsMouseEnabled() or nil, "clicks reach the member's button")
            seen[tile.ClassToken()] = h.art:GetTexture()
        end
    end
    T.eq(seen.SHAMAN, ns.Media.PortraitIcon("CelInk", "SHAMAN", 32))
    T.eq(seen.PALADIN, ns.Media.PortraitIcon("CelInk", "PALADIN", 32))
    W.Clean()
end)

T.test("party portraits: rows on the portrait's side step out past it; the other side stays", function()
    local _, ns = load()
    local tile = ns.Party.Tile(1)
    local st = tile.Store()
    T.eq(st["buff.side"], "right")
    T.eq(st["buff.gap"], 8, "the right side keeps its gap")
    ns.Party.Set("debuff.side", "left")
    st = tile.Store()
    T.eq(st["debuff.gap"], 8 + ns.Style.PORTRAIT.party.gap + 24 + 0.75, "past the gap, the portrait and its edge")
    ns.Daylight.SetOwn("portraits.party", false)
    st = tile.Store()
    T.eq(st["debuff.gap"], 8, "no portrait, no room")
    ns.Daylight.SetOwn("portraits.party", true)
    ns.Daylight.SetOwn("portraits.partySide", "right")
    st = tile.Store()
    T.eq(st["debuff.gap"], 8)
    T.eq(st["buff.gap"], 8 + ns.Style.PORTRAIT.party.gap + 24 + 0.75, "the buffs now share the portrait's side")
    W.Clean()
end)

T.test("party portraits: a new occupant repaints; an empty slot hides; a hidden class falls back", function()
    local _, ns = load()
    local tile = ns.Party.Tile(1)
    local box = partOf(tile).Box()
    local before = box.housing.art:GetTexture()
    T.truthy(before)
    stub.units[tile.unit].class = stub.Secret(stub.units[tile.unit].class)
    tile.Swap()
    T.isnil(box.housing.art:GetTexture(), "no class art from a hidden class")
    T.eq(box.housing.art.__portraitUnit, tile.unit, "the game's face of the member")
    tile.SetUnit(nil)
    T.falsy(box:IsShown(), "an empty slot hides")
    W.Clean()
end)

T.test("party portraits: test mode's samples use their fixture's class and never the live unit", function()
    local DUI, ns = load({ solo = true })
    T.truthy(DUI.SetTestMode(true))
    local faces = 0
    for i = 1, 4 do
        local tile = ns.Party.Sample(i)
        local box = partOf(tile).Box()
        T.truthy(box:IsShown(), "sample " .. i)
        local art = box.housing.art
        T.eq(art:GetTexture(), ns.Media.PortraitIcon("CelInk", tile.ClassToken(), 32), "the fixture's class")
        if art.__portraitUnit then faces = faces + 1 end
    end
    T.eq(faces, 0, "no live face")
    T.truthy(DUI.SetTestMode(false))
    T.isnil(ns.Layout.Peek("portraits"), "no profile data")
    W.Clean()
end)

-- docs/tasks/p3-portraits-review1.md finding 9, lower item 2 and the combat roster case.

T.test("party portraits: a private row after left debuffs clears the portrait once", function()
    local _, ns = load()
    ns.Party.Set("debuff.side", "left")
    ns.Party.Set("private.anchor", "tile")
    ns.Party.Set("private.side", "debuff")
    local tile = ns.Party.Tile(1)
    local REFP = ns.Player.REF
    local on = tile.Store().rows.private
    T.eq(on.side, "left")
    ns.Daylight.SetOwn("portraits.party", false)
    local off = tile.Store().rows.private
    near(math.abs(on.x) - math.abs(off.x), (ns.Style.PORTRAIT.party.gap + 24 + 0.75) / REFP, "the portrait's reach, counted once", 1e-6)
    -- With no debuff row the private row starts past the portrait alone.
    ns.Daylight.SetOwn("portraits.party", true)
    ns.Party.Set("debuff.count", 0)
    on = tile.Store().rows.private
    ns.Daylight.SetOwn("portraits.party", false)
    off = tile.Store().rows.private
    near(math.abs(on.x) - math.abs(off.x), (ns.Style.PORTRAIT.party.gap + 24 + 0.75) / REFP, "past the portrait", 1e-6)
    W.Clean()
end)

T.test("party portraits: at the largest size the portrait overlaps the next member and the pitch keeps the set spacing (D14)", function()
    local _, ns = load()
    local header = ns.Party.Header()
    local tile = ns.Party.Tile(1)
    local f = tile.Frame()
    local px = f.px.k
    local function pitch()
        local b = header:GetAttribute("child1")
        return (b:GetHeight() - header:GetAttribute("yOffset")) * px
    end
    local base = pitch()
    T.truthy(math.floor(24 * f.px.k / REF + 0.5) <= base, "the default size fits the default pitch")
    ns.Daylight.SetOwn("portraits.partySize", 96)
    local size = partOf(tile).Box():GetHeight() * px
    near(size, math.floor(96 * f.px.k / REF + 0.5), "96 px", 1e-6)
    near(pitch(), base, "the pitch is unchanged", 1e-6)
    T.truthy(pitch() < size, "the " .. size .. " px portrait overhangs the " .. pitch() .. " px pitch")
    ns.Daylight.SetOwn("portraits.partySize", 24)
    near(pitch(), base, "still the default pitch", 1e-6)
    W.Clean()
end)

T.test("party portraits: a side change in a fight waits; a roster change in it keeps the old side and rows", function()
    local _, ns = load()
    local tile = ns.Party.Tile(1)
    local part = partOf(tile)
    ns.Party.Set("debuff.side", "left")
    local gap = tile.Store()["debuff.gap"]
    stub.EnterCombat()
    ns.Daylight.SetOwn("portraits.partySide", "right")
    stub.units.party1 = W.Member("Ironfell", "WARRIOR", 40)
    tile.Swap()
    stub.FireEvent("PORTRAITS_UPDATED")
    T.eq(select(1, part.Box():GetPoint(1)), "TOPRIGHT", "still left of the member")
    T.eq(part.Box().housing.last.side, "right", "still mirrored")
    T.eq(tile.Store()["debuff.gap"], gap, "the rows keep their room")
    T.eq(part.Box().housing.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "WARRIOR", 32), "the new member's class")
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(select(1, part.Box():GetPoint(1)), "TOPLEFT", "right of the member after the fight")
    T.eq(tile.Store()["debuff.gap"], 8, "the left rows give the room back")
    W.Clean()
end)

T.test("party portraits: test mode's own sample shows its fixture class and reads no live class", function()
    local DUI, ns = load({ solo = true })
    ns.Party.Set("showPlayer", true)
    T.truthy(DUI.SetTestMode(true))
    local own
    for i = 1, 5 do
        local tile = ns.Party.Sample(i)
        if tile and tile.key == "party.sample0" then own = tile end
    end
    T.truthy(own, "the player's own sample")
    own.ClassToken = function() error("read the live class") end
    own.IsPlayer = function() error("read the live unit") end
    partOf(own).Refresh()
    T.eq(partOf(own).Box().housing.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "SHAMAN", 32), "the study's player")
    T.truthy(DUI.SetTestMode(false))
    W.Clean()
end)
