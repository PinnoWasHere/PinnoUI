local stub = require("stub")
local TW = require("target_world")
local PW = require("party_world")
local drawn = require("drawn")
require("former_look").Use()

-- A portrait is part of its unit's button (docs/tasks/lane-final-units.yaml): a secure button on the portrait's place
-- targets, opens the menu, casts and tells the tooltip, for the Player, the Target and each party slot.

local function part(tile)
    for _, p in ipairs(tile.Parts()) do
        if p.Clicks then return p end
    end
end

-- The secure button of host's children that is not host's own art.
local function button(host)
    for _, c in ipairs({ host:GetChildren() }) do
        if c:GetObjectType() == "Button" and c:GetAttribute("*type2") == "togglemenu" then return c end
    end
end

local function near(a, b, what) T.truthy(math.abs(a - b) < 0.6, what .. ": " .. tostring(a) .. " vs " .. tostring(b)) end

local function covers(b, box, what)
    local x, y = drawn.own(b), drawn.own(box)
    T.truthy(x and y, what .. " placed")
    for _, k in ipairs({ "l", "r", "t", "b" }) do near(x[k], y[k], what .. " " .. k) end
end

local function load()
    local DUI, ns = TW.load({ target = TW.ally() })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Daylight.SetOwn("portraits.enabled", true)
    return DUI, ns
end

T.test("portrait clicks: the Player's and the Target's cover the portrait on either side, at any size", function()
    local _, ns = load()
    for unit, inst in pairs({ player = ns.Player, target = ns.Player.Target }) do
        local b = button(inst.Frame().frame)
        T.truthy(b, unit)
        T.eq(b:GetAttribute("unit"), unit)
        T.eq(b:GetAttribute("*type1"), "target")
        T.truthy(b:IsProtected())
        for _, side in ipairs({ "left", "right" }) do
            for _, align in ipairs({ "top", "center" }) do
                for _, size in ipairs({ 8, 32, 96 }) do
                    ns.Daylight.SetOwn("portraits." .. unit .. "Side", side)
                    ns.Daylight.SetOwn("portraits." .. unit .. "Align", align)
                    ns.Daylight.SetOwn("portraits." .. unit .. "Size", size)
                    covers(b, part(inst).Box(), unit .. " " .. side .. " " .. align .. " " .. size)
                end
            end
        end
        for i = 1, b:GetNumPoints() do T.eq(select(2, b:GetPoint(i)), inst.Frame().frame, "it hangs from the unit button") end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait clicks: off with the portrait, never in a fight", function()
    local _, ns = load()
    local b = button(ns.Player.Target.Frame().frame)
    T.truthy(b:IsShown())
    stub.combat = true
    ns.Daylight.SetOwn("portraits.target", false)
    T.truthy(b:IsShown(), "waits for the fight's end")
    TW.retarget(TW.mob())
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.falsy(b:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait clicks: click-casting covers it, and is let go with the frame", function()
    local _, ns = load()
    local held = {}
    local cast, release = ns.Daylight.ClickCast, ns.Daylight.Release
    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    ns.Daylight.ClickCast = function(f) local h = { f }; held[h] = f; return h end
    ns.Daylight.Release = function(h) held[h] = nil; if not (type(h) == "table" and h[1]) then return release(h) end end
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    local b, found = button(ns.Player.Target.Frame().frame), false
    for _, f in pairs(held) do found = found or f == b end
    T.truthy(found, "bound")
    ns.mod.db.target.enabled = false
    ns.Player.Target.Apply()
    for _, f in pairs(held) do T.falsy(f == b, "let go") end
    ns.Daylight.ClickCast, ns.Daylight.Release = cast, release
end)

T.test("portrait clicks: every party slot has one, on its own unit, one who joins in a fight included", function()
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    local n = 0
    for i = 1, 5 do
        local tile = ns.Party.Tile(i)
        local host = tile.opts.button
        local b = button(host)
        T.truthy(b, "slot " .. i)
        T.eq(b:GetAttribute("unit"), host:GetAttribute("unit"))
        if tile.Present() then
            n = n + 1
            host:ClearAllPoints()
            host:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            covers(b, part(tile).Box(), "slot " .. i)
        end
    end
    T.truthy(n >= 2)
    local host
    for i = 1, 5 do
        local t = ns.Party.Tile(i)
        if not t.unit then host = t.opts.button end
    end
    T.truthy(host, "a free slot")
    stub.combat = true
    stub.inSecure = (stub.inSecure or 0) + 1
    host:SetAttribute("unit", "party3")
    T.eq(button(host):GetAttribute("unit"), "party3")
    host:SetAttribute("unit", nil)
    T.isnil(button(host):GetAttribute("unit"))
    stub.inSecure = stub.inSecure - 1
    stub.combat = false
    PW.Clean()
end)

T.test("portrait clicks: a party slot follows its unit even where a wrap loses the hooks made before it", function()
    local real = SecureHandlerWrapScript
    _G.SecureHandlerWrapScript = function(frame, script, ...)
        frame.__scripts[script] = nil
        return real(frame, script, ...)
    end
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    _G.SecureHandlerWrapScript = real
    local tile
    for i = 1, 5 do
        if not ns.Party.Tile(i).unit then tile = ns.Party.Tile(i) end
    end
    stub.inSecure = (stub.inSecure or 0) + 1
    tile.opts.button:SetAttribute("unit", "party3")
    stub.inSecure = stub.inSecure - 1
    T.eq(tile.unit, "party3")
    PW.Clean()
end)
