-- What Party and Raid show by default (docs/tasks/group-auras-default.yaml): Daylight UI's debuffs, crowd control icon, buff
-- filter and target outline.
local stub = require("stub")
local P = require("party_world")
local R = require("raid_world")

local function set(ns, tile) return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set() end

-- The groups of row that can show an icon: "key filter max".
local function groups(row)
    local out = {}
    for key, g in pairs(row and row.container.__groups or {}) do
        if g.max > 0 then out[#out + 1] = ("%s %s %d"):format(key, g.filter, g.max) end
    end
    table.sort(out)
    return table.concat(out, "; ")
end

-- The box of row's first n icons on its tile, in reference px from the tile's top left.
local function box(ns, tile, row, n)
    local f = tile.Frame()
    local px = ns.Geometry.Px(f.frame, 1)
    local w, h = f.frame:GetWidth() / px, f.frame:GetHeight() / px
    local point, rel, to, x, y = row:GetPoint(1)
    T.eq(rel, f.frame)
    local g = select(2, next(row.container.__groups))
    local iw, ih, gap = g.layout.elementWidth / px, g.layout.elementHeight / px, g.layout.elementSpacing / px
    local left = (to:find("RIGHT") and w or to:find("LEFT") and 0 or w / 2) + x / px
    local top = (to:find("BOTTOM") and h or to:find("TOP") and 0 or h / 2) - y / px
    T.eq(point, "TOPLEFT")
    return left, top, left + n * iw + (n - 1) * gap, top + ih, w, h
end

T.test("group auras: a raid tile shows two debuffs and one crowd control icon, at every raid size", function()
    for _, n in ipairs({ 10, 20, 40 }) do
        local _, ns = R.Load({ raid = n })
        local S = set(ns, ns.Raid.Tile(2))
        T.eq(groups(S.debuff), "notcc HARMFUL|!CROWD_CONTROL 2")
        T.eq(groups(S.cc), "cc HARMFUL|CROWD_CONTROL 1")
        T.isnil(S.buff, "the buff row is off")
        T.eq(S.debuff.container:GetUnit(), "raid2")
        T.near(S.debuff.container.__groups.notcc.layout.elementWidth, 12, 0.01, "Daylight UI's debuff size")
        T.near(S.cc.container.__groups.cc.layout.elementWidth, 16, 0.01, "and its crowd control size")
        for _, row in ipairs({ S.debuff, S.cc }) do
            local b = select(2, next(row.container.__groups)).button
            T.eq(b.__timeOpts.textFormatter:FormatNumber(5), "", "no time")
            T.falsy(b:IsMouseClickEnabled(), "a click goes through to the member")
        end
        R.Clean()
    end
end)

T.test("group auras: the raid's debuffs keep clear of the name, the percent and the dispel square at every size", function()
    for _, n in ipairs({ 10, 20, 40 }) do
        local _, ns = R.Load({ raid = n })
        local tile = ns.Raid.Tile(2)
        local f, st = tile.Frame(), tile.Settings()
        local k = f.px.k / ns.Player.REF
        local left, top, right, bottom, w, h = box(ns, tile, set(ns, tile).debuff, 2)
        T.truthy(top >= st.nameFoot * k - 0.01, ("under the name: %s, %s"):format(top, st.nameFoot * k))
        T.near(bottom, h, 0.6, "on the tile's foot")

        -- The widest percent is 20.3 px at its 10 px, centered, with a 1 px outline.

        T.truthy(left >= w / 2 + 20.3 * k / 2 + 0.9 * k, "past the percent: " .. left)
        T.truthy(right <= w + (ns.Raid.Settings(n).groupSpacing + ns.Style.RAID.rim.size + 0.5) * k, "short of the next group's icons: " .. right)
        local d = set(ns, tile).dispel.square
        local px = ns.Geometry.Px(f.frame, 1)
        T.truthy((select(4, d:GetPoint(1)) + d:GetWidth()) / px < left, "clear of the dispel square")
        R.Clean()
    end
end)

T.test("group auras: the crowd control icon stands in the tile's middle and takes the page's settings", function()
    local _, ns = R.Load({ raid = 10 })
    local tile = ns.Raid.Tile(2)
    local S = set(ns, tile)
    local left, top, right, bottom, w, h = box(ns, tile, S.cc, 1)
    T.near((left + right) / 2, w / 2, 0.6)
    T.near((top + bottom) / 2, h / 2, 0.6)
    local function button() return S.cc.container.__groups.cc.button end
    T.falsy(button().__cooldown:GetDrawSwipe())
    ns.Raid.Set("cc.swipe", true)
    T.truthy(button().__cooldown:GetDrawSwipe(), "the clock sweep")
    ns.Raid.Set("cc.timer", true)
    T.eq(button().__timeOpts.textFormatter:FormatNumber(5), "5s", "the time")
    ns.Raid.Set("cc.x", 10)
    T.near((box(ns, tile, S.cc, 1)), left + 10, 0.01, "its place")
    ns.Raid.Set("cc.count", 0)
    T.falsy(S.cc and S.cc:IsShown(), "none")
    T.eq(groups(S.debuff), "all HARMFUL 2", "with no icon for it, crowd control is among the debuffs")
    R.Clean()
end)

T.test("group auras: a private aura keeps its place, over the crowd control icon", function()
    local _, ns = R.Load({ raid = 10 })
    local tile = ns.Raid.Tile(3)
    T.eq(T.count(R.Private(tile.Frame().frame)), 1)
    for _, a in pairs(R.Private(tile.Frame().frame)) do
        T.eq(a.parent:GetPoint(1), "CENTER")
        local b = set(ns, tile).cc.container.__groups.cc.button
        T.truthy(b:GetFrameLevel() > tile.Frame().text.layer:GetFrameLevel(), "the icon is over the name and the percent")
        T.truthy(a.parent:GetFrameLevel() > b:GetFrameLevel(), "over the icon")
        T.truthy(a.parent:GetFrameLevel() > b.__cooldown:GetFrameLevel(), "and its sweep")
    end
    R.Clean()
end)

T.test("group auras: a raid debuff row set before D28 keeps its groups, place and time; one set now takes the new place", function()
    local _, ns = R.Load({ raid = 10, on = false })
    ns.mod.db.raidSizes = 1
    ns.mod.db.instances = { raid10 = { ["debuff.count"] = 3 } }
    ns.Daylight.SetOwn("raid.enabled", true)
    local s = ns.Raid.Settings(10)
    T.eq(s["debuff.filter"], "groups")
    T.eq(s["debuff.anchor"], "tile")
    T.eq(s["debuff.x"], 0)
    T.eq(s["debuff.size"], 12)
    T.eq(s["debuff.timer"], true)
    T.eq(groups(set(ns, ns.Raid.Tile(2)).debuff), "cure HARMFUL|!PLAYER|RAID_PLAYER_DISPELLABLE 3; mine HARMFUL|PLAYER 3; "
        .. "rest HARMFUL|!PLAYER|!RAID_PLAYER_DISPELLABLE 3")
    ns.Raid.Set("debuff.count", 2, 10)
    T.eq(ns.Raid.Settings(10)["debuff.anchor"], "tile", "a new count moves nothing")

    ns.Raid.Set("debuff.count", 3, 20)
    s = ns.Raid.Settings(20)
    T.eq(s["debuff.count"], 3)
    T.eq(s["debuff.anchor"], "corner", "a count set now stays in the corner")
    T.eq(s["debuff.filter"], "daylight")
    ns.Raid.Set("debuff.filter", nil, 20)
    T.eq(ns.Raid.Settings(20)["debuff.anchor"], "corner", "with its filter reset too")
    ns.Raid.Set("debuff.count", nil, 20)
    T.isnil(rawget(ns.mod.db.instances.raid20, "debuff.filter"), "the count's reset leaves nothing")
    ns.Raid.Reset(10)
    T.eq(ns.Raid.Settings(10)["debuff.anchor"], "corner", "a reset size takes the defaults")
    R.Clean()
end)

T.test("group auras: party buffs are your heals and shields, as Daylight UI's own setting says", function()
    local DUI, ns = P.Load({ on = false, buffs = "heals" })
    stub.units.player.class = "PRIEST"
    ns.Daylight.SetOwn("party.enabled", true)
    local S = set(ns, ns.Party.Tile(1))
    T.eq(groups(S.buff), DUI.IS_RETAIL and "heals HELPFUL|PLAYER|RAID_IN_COMBAT 4" or "heals HELPFUL|PLAYER 4")
    local cand = S.buff.container.__groups.heals.opts.candidateFilters
    if DUI.IS_RETAIL then       -- the game says which spells there, for every class
        T.isnil(cand.includeSpellIDs, "no list of ours")
        T.truthy(cand.excludeSpellIDs[1229451], "the player's Hidden list")
        P.Clean()
        return
    end
    T.truthy(cand.includeSpellIDs[139] and cand.includeSpellIDs[17], "Renew and Power Word: Shield")
    T.falsy(cand.includeSpellIDs[1243], "no Fortitude")
    T.truthy(cand.excludeSpellIDs[1229451], "the player's Hidden list")
    T.eq(groups(S.debuff):match("^%a+"), "cure", "the party's debuffs are as they were")
    T.isnil(S.cc, "Daylight UI's party has no crowd control icon either")

    DUI:Set("UnitFrames", "auraLists.watch.spells", "139 1243")
    DUI:Set("UnitFrames", "party.auras.buffs.only", "watch")
    cand = S.buff.container.__groups.heals.opts.candidateFilters
    T.truthy(cand.includeSpellIDs[139], "a show-only list narrows it")
    T.falsy(cand.includeSpellIDs[17])
    DUI:Set("UnitFrames", "party.auras.buffs.only", "none")

    DUI:Set("UnitFrames", "party.auras.buffs.which", "mine")
    T.eq(groups(S.buff), "mine HELPFUL|PLAYER 4", "Daylight UI's setting is followed")
    ns.Party.Set("buff.filter", "all")
    T.eq(groups(S.buff), "buffs HELPFUL 4", "the page's own choice wins")
    ns.Party.Set("buff.filter", nil)
    T.eq(groups(S.buff), "mine HELPFUL|PLAYER 4")
    P.Clean()
end)

T.test("group auras: a class with no heal or shield shows no party buff, as in Daylight UI", function()
    local DUI, ns = P.Load({ buffs = "heals" })
    T.eq(groups(set(ns, ns.Party.Tile(1)).buff), DUI.IS_RETAIL and "heals HELPFUL|PLAYER|RAID_IN_COMBAT 4" or "")
    P.Clean()
end)

T.test("group auras: /dui test shows a party's heals and shields, and its long buffs once every buff is picked", function()
    local DUI, ns = P.Load({ solo = true, buffs = "heals" })
    DUI.SetTestMode(true)
    local function shown()
        local n = 0
        for _, p in ipairs(set(ns, ns.Party.Sample(2)).buff.icons) do if p.frame:IsShown() then n = n + 1 end end
        return n
    end
    T.eq(shown(), 1)
    ns.Party.Set("buff.filter", "all")
    T.eq(shown(), 2)
    ns.Party.Set("buff.filter", nil)
    T.eq(shown(), 1)
    P.Clean()
end)

T.test("group auras: beyond sight no row the client cannot filter shows", function()
    local _, ns = P.Load({ on = false, buffs = "heals" })
    stub.units.player.class = "PRIEST"
    ns.Daylight.SetOwn("party.enabled", true)
    ns.Party.Set("cc.count", 1)
    local tile = ns.Party.Tile(1)
    local S = set(ns, tile)
    T.truthy(S.buff:IsShown() and S.cc:IsShown() and S.debuff:IsShown())
    stub.units.party1.visible = false
    ns.PlayerAuras.For(tile.key).Sight()
    T.falsy(S.buff:IsShown() or S.cc:IsShown() or S.debuff:IsShown())
    ns.Party.Set("buff.filter", "all")
    ns.PlayerAuras.For(tile.key).Sight()
    T.truthy(S.buff:IsShown(), "every buff needs no such word")
    P.Clean()
end)

-- == The target outline ==

local function outlined(world, ns, n)
    local out = {}
    for i = 1, n do
        local tile = world == P and ns.Party.Tile(i) or ns.Raid.Tile(i)
        local v = tile and tile.unit and tile.mark.View()
        if v and v.layer:IsShown() and stub.Plain(v.layer:GetAlpha()) > 0 then out[#out + 1] = tile.unit end
    end
    return table.concat(out, " ")
end

local function target(unit)
    stub.units.target = unit and stub.units[unit] or nil
    stub.FireEvent("PLAYER_TARGET_CHANGED")
end

T.test("target outline: the member you target has it, in a fight and out of it, and through a roster change", function()
    for _, world in ipairs({ P, R }) do
        local _, ns = world.Load({ raid = world == R and 10 or nil })
        local a, b = world == P and "party1" or "raid2", world == P and "party2" or "raid3"
        T.eq(outlined(world, ns, 5), "")
        target(a)
        T.eq(outlined(world, ns, 5), a)
        stub.EnterCombat()
        target(b)
        T.eq(outlined(world, ns, 5), b)
        stub.units[a], stub.units[b] = stub.units[b], stub.units[a]
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        T.eq(outlined(world, ns, 5), a, "it stays with the player who moved to another token")
        target(nil)
        T.eq(outlined(world, ns, 5), "")
        stub.LeaveCombat()
        T.eq(stub.lockErrors, 0)
        world.Clean()
    end
end)

T.test("target outline: an answer the client hides sets the opacity and is never read", function()
    local _, ns = P.Load()
    local real = UnitIsUnit
    _G.UnitIsUnit = function(a, b) return stub.Secret(a == "party1" and b == "target") end
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    local first, second = ns.Party.Tile(1).mark.View().layer, ns.Party.Tile(2).mark.View().layer
    local ok, err = pcall(function()
        T.eq(stub.Plain(first:GetAlpha()), 1)
        T.eq(stub.Plain(second:GetAlpha()), 0)
    end)
    _G.UnitIsUnit = real
    assert(ok, err)
    target("party2")
    T.eq(outlined(P, ns, 2), "party2", "and a plain answer after it draws in full")
    P.Clean()
end)

T.test("target outline: Daylight UI's switch and color, the page's opacity, thickness and distance", function()
    local DUI, ns = P.Load()
    target("party1")
    local tile = ns.Party.Tile(1)
    local function stroke() return tile.mark.View().strokes end
    local function hex() return ns.Style.ToHex(stroke().colors.matBorder) end
    T.eq(hex(), ns.Style.ToHex(ns.Style.Accent()), "Daylight UI's Accent is the class color")
    DUI:Set("UnitFrames", "party.targetMarkCustom", { 0.2, 0.4, 0.6 })
    DUI:Set("UnitFrames", "party.targetMarkColor", "custom")
    T.eq(hex(), ns.Style.ToHex({ 0.2, 0.4, 0.6 }))
    DUI:Set("UnitFrames", "party.targetMark", false)
    T.eq(outlined(P, ns, 2), "")
    DUI:Set("UnitFrames", "party.targetMark", true)
    T.eq(outlined(P, ns, 2), "party1")

    local function left()
        local x = 0
        for _, it in ipairs(stroke()) do if it.x then x = math.min(x, it.x) end end
        return x
    end
    local f, layer = tile.Frame(), tile.mark.View().layer
    T.truthy(layer:GetFrameLevel() < f.rail.frame:GetFrameLevel(), "behind the rail, clear of the name")
    ns.Party.Set("mark.offset", -2)
    T.truthy(layer:GetFrameLevel() > f.health:GetFrameLevel(), "over the body once moved in")
    T.truthy(layer:GetFrameLevel() < f.aggro.layer:GetFrameLevel(), "and under the aggro stroke")
    ns.Party.Set("mark.offset", nil)

    local was = left()
    ns.Party.Set("mark.offset", 10)
    -- The stroke's tip on a slanted end moves out further than its sides.
    local PA = ns.Style.PARTY
    local lean = PA.body.bevel / PA.body.h
    T.near(left(), was - (10 - PA.mark.offset) * (lean + math.sqrt(1 + lean * lean)), 1.01, "further out")
    ns.Party.Set("mark.size", 0)
    T.eq(#stroke(), 0, "no thickness, no stroke")
    P.Clean()
end)

T.test("target outline: clear of the aggro stroke on both frames, and inside the room between members", function()
    local _, ns = P.Load()
    local PA, RA = ns.Party.DEFAULTS, ns.Raid.DEFAULTS
    local function span(d, key) return d[key .. ".offset"] - d[key .. ".size"] / 2, d[key .. ".offset"] + d[key .. ".size"] / 2 end
    T.truthy(select(2, span(PA, "mark")) < span(PA, "aggro"), "Party: on the body's outer line, inside the aggro stroke")
    T.truthy(span(RA, "mark") > select(2, span(RA, "aggro")), "Raid: past the aggro stroke, which runs inside the tile")
    for _, d in ipairs({ PA, RA }) do
        for _, key in ipairs({ "mark", "aggro" }) do T.truthy(select(2, span(d, key)) < d.spacing, key .. ": short of the next member") end
    end
end)
