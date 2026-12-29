local stub = require("stub")
local W = require("party_world")

local function ink(ns, fs)
    local r, g, b = fs:GetTextColor()
    return ns.Style.ToHex({ stub.Plain(r), stub.Plain(g), stub.Plain(b) })
end

T.test("party S2: death drains the fill, ghost ignores reported health, offline wins, revival restores the tile", function()
    local _, ns = W.Load()
    local tile, u = ns.Party.Tile(1), stub.units.party1
    local f = tile.Frame()
    local function check(key, empty)
        local state, lifeless = tile.State()
        T.eq(state, key)
        T.eq(lifeless, empty)
        T.eq(stub.Text(f.text.percent), ns.Daylight.Text(key:upper()))
        T.truthy(f.text.percent:IsShown())
        T.falsy(f.text.amount:IsShown())
        T.eq(stub.Plain(f.health:GetValue()), empty and 0 or 860)
        T.falsy(f.health.material.fill:IsShown(), key .. " health fill")
        T.falsy(f.health.material.accents.frame:IsShown(), key .. " stripes")
        T.eq(f.material.alpha, 0)
        T.near(f.powerMat.alpha, ns.Party.Settings()["strip.fill.alpha"] * 0.22)
        T.eq(stub.Text(f.rail.name), "Briscol")
    end
    stub.EnterCombat()
    u.classHidden = true
    u.health, u.maxHealth, u.pct = stub.Secret(860), stub.Secret(1000), stub.Secret(86)
    u.dead = true
    stub.FireEvent("UNIT_HEALTH", "party1")
    check("dead", true)
    u.ghost = true
    stub.FireEvent("UNIT_FLAGS", "party1")
    check("ghost", true)
    u.offline = true
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    check("offline", true)
    u.dead, u.ghost = false, false
    stub.FireEvent("UNIT_FLAGS", "party1")
    check("offline", false)
    u.offline = false
    stub.FireEvent("UNIT_CONNECTION", "party1", true)
    T.eq(stub.Text(f.text.percent), "86%")
    T.eq(f.material.alpha, 1)
    T.near(f.powerMat.alpha, ns.Party.Settings()["strip.fill.alpha"])
    T.truthy(f.health.material.fill:IsShown())
    stub.LeaveCombat()
    W.Clean()
end)

T.test("party S2: only readable flags establish state and only a known player gets a connection check", function()
    local _, ns = W.Load()
    local fx = {
        UnitIsPlayer = true, UnitIsConnected = stub.Secret(false), UnitIsGhost = stub.Secret(true),
        UnitIsDead = stub.Secret(true), UnitIsFeignDeath = stub.Secret(true),
    }
    local tile = ns.Player.New({ key = "state", description = ns.Player.UNITS.party, unit = "party1",
        store = ns.Party.Tile(1).opts.store, fixture = fx, events = false })
    T.isnil(tile.State())
    fx.UnitIsDead = true
    local state, lifeless = tile.State()
    T.eq(state, "dead")
    T.truthy(lifeless)
    fx.UnitIsGhost = true
    T.eq(tile.State(), "ghost")
    fx.UnitIsConnected = false
    T.eq(tile.State(), "offline")
    fx.UnitIsPlayer = stub.Secret(true)
    fx.UnitIsConnected = function() error("connection read without a readable player flag") end
    T.eq(tile.State(), "ghost")
    fx.UnitIsDead, fx.UnitIsGhost = false, false
    T.isnil(tile.State())
    W.Clean()
end)

T.test("party S2: feigning preserves health, and the self slot follows release and resurrection", function()
    local _, ns = W.Load()
    local P = ns.Party
    local u = W.Member("Lynx", "HUNTER", 73)
    u.dead, u.feign = true, true
    stub.units.party1 = u
    P.Set("showPlayer", true)
    local f, own = P.Tile(2).Frame(), P.Tile(1)
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text("DEAD"))
    T.eq(stub.Plain(f.health:GetValue()), 730)
    T.falsy(f.health.material.fill:IsShown(), "feigning keeps the value behind the Dead well")
    T.eq(own.unit, "player")
    for _, step in ipairs({ { true, false, "PLAYER_DEAD", "DEAD" }, { false, true, "PLAYER_ALIVE", "GHOST" },
            { false, false, "PLAYER_UNGHOST" } }) do
        stub.units.player.dead, stub.units.player.ghost = step[1], step[2]
        stub.FireEvent(step[3])
        T.eq(stub.Text(own.Frame().text.percent), step[4] and ns.Daylight.Text(step[4]) or "95%")
    end
    T.isnil(P.Tile(5).State(), "an unassigned slot must not ask the game about a nil unit")
    W.Clean()
end)

T.test("party S2: a status word draws at its set size, even without percent, and has independent ink, opacity and size", function()
    local _, ns = W.Load()
    local P, u = ns.Party, stub.units.party1
    local f = P.Tile(1).Frame()
    for key, value in pairs({ ["percent.on"] = false, ["percent.color"] = ns.Style.Hex("789abc"),
            ["percent.alpha"] = 0.57, ["state.color"] = ns.Style.Hex("15aacc"), ["state.alpha"] = 0.7,
            ["state.size"] = 30, ["state.fillAlpha"] = 0.19, ["fill.alpha"] = 0.8,
            width = 120, height = 20, ["percent.x"] = 60, ["percent.y"] = 20 }) do
        T.truthy(P.Set(key, value), key)
    end
    u.offline = true
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    stub.FireEvent("UNIT_DISPLAYPOWER", "party1")
    local fs, box = f.text.percent, f.boxes.percent
    T.truthy(fs:IsShown())
    T.eq(ink(ns, fs), "#15AACC")
    T.near(stub.Plain(fs:GetAlpha()), 0.7)
    T.near(f.powerMat.alpha, 0.19)
    T.falsy(f.health.material.accents.frame:IsShown(), "offline stripes")
    T.near(f.material.wellAlpha, 1)
    T.near(box.px, 30, 1e-6, "the set size on a 20 px member (D14)")
    T.truthy(box.top + box.px > f.px.H or box.top < 0, "the word overhangs the short member")
    T.eq(P.Settings()["state.size"], 30)
    P.Set("state.size", 10)
    T.near(f.boxes.percent.px, 10)
    u.offline = false
    stub.FireEvent("UNIT_CONNECTION", "party1", true)
    T.falsy(fs:IsShown(), "the percent switch takes effect again")
    T.near(f.material.alpha, 0.8)
    T.near(f.material.accents.hatch.alpha, ns.Style.PARTY.grain)
    T.truthy(f.health.material.accents.frame:IsShown(), "its stripes' layer back")
    P.Set("percent.on", true)
    T.near(f.boxes.percent.px, ns.Style.PARTY.percent.size)
    T.eq(ink(ns, fs), "#789ABC")
    T.near(stub.Plain(fs:GetAlpha()), 0.57)
    W.Clean()
end)

T.test("party S2: state and dimming follow even an immediate reassignment at the same token", function()
    local _, ns = W.Load()
    local P, f = ns.Party, ns.Party.Tile(1).Frame()
    local b = P.Header():GetAttribute("child1")
    stub.units.party1.offline = true
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text("OFFLINE"))
    stub.EnterCombat()
    stub.units.party1 = W.Member("New", "PALADIN", 64)
    W.Assign(b, "party1")
    T.eq(stub.Text(f.text.percent), "64%")
    T.eq(f.material.alpha, 1)
    W.Assign(b, nil)
    T.falsy(f.events:IsEventRegistered("UNIT_CONNECTION"))
    T.falsy(f.events:IsEventRegistered("UNIT_FLAGS"))
    W.Assign(b, "party2")
    T.eq(stub.Text(f.text.percent), "53%")
    stub.LeaveCombat()
    W.Clean()
end)
