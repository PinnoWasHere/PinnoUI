-- The pinned fake game has no ordinary group-header template. Model just its contract here:
-- FrameXML supplies slots from startingIndex, then assigns their units and visibility. A test
-- names the tokens in display order. The pin's real stand-in, click-cast and event code runs.
local stub = require("stub")

local W = {}

function W.Member(name, class, pct)
    return { name = name, class = class, guid = "Player-1-" .. name, isPlayer = true, party = true, level = 60,
        health = pct * 10, maxHealth = 1000, pct = pct, mana = 320, maxMana = 500, powerType = 0, powerToken = "MANA",
        inRange = true }
end

-- No permission to touch protected widgets leaks into an addon callback.
function W.Assign(b, unit)
    local depth = stub.inSecure
    stub.inSecure = 1
    b:SetAttributeNoHandler("unit", unit)
    stub.inSecure = 0
    local change = b:GetScript("OnAttributeChanged")
    if change then change(b, "unit", unit) end
    stub.inSecure = 1
    b:SetShown(type(unit) ~= "nil")
    stub.inSecure = depth
end

function W.Header(h)
    if not h:GetName():find("^PenUltimateUI") then return end
    h:Hide()
    local function update()
        if not h:IsVisible() then return end
        local first = h:GetAttribute("startingIndex") or 1
        local units = {}
        for _, u in ipairs(stub.partyOrder or {}) do
            if u ~= "player" or h:GetAttribute("showPlayer") then units[#units + 1] = u end
        end
        for i = 1, h:GetAttribute("unitsPerColumn") or 5 do
            local key = "child" .. i
            local b = h:GetAttribute(key)
            if not b and i + first - 1 <= #units then
                assert(not InCombatLockdown(), "header needed a new slot in combat")
                b = CreateFrame("Button", h:GetName() .. "Unit" .. i, h, assert(h:GetAttribute("template")))
                b:Hide()
                h:SetAttributeNoHandler(key, b)
            end
            if b then W.Assign(b, units[i + first - 1]) end
        end
    end
    h:SetScript("OnShow", update)
    h:SetScript("OnAttributeChanged", function(_, name)
        if name ~= "_ignore" and not h:GetAttribute("_ignore") then update() end
    end)
end

-- o.buffs: Daylight UI's buff filter for the party. "all" when left out, as the class here has no heal or shield to show.
function W.Load(o)
    o = o or {}
    local DUI, ns, UF = stub.LoadPlugin({ module = true, chat = o.chat, before = function()
        stub.SetScreen(5120, 1440, 0.64)
        stub.SetUnits({ player = W.Member("Pinno", "MAGE", 95) })
        stub.partyOrder = {}
        if not o.solo then
            stub.units.party1 = W.Member("Briscol", "SHAMAN", 86)
            stub.units.party2 = W.Member("Dawnguard", "PALADIN", 53)
            stub.partyOrder = { "party1", "party2", "player" }
        end
        stub.secure = true
        stub.TEMPLATES.SecureGroupHeaderTemplate = W.Header
        if o.restriction then stub.SetRestriction(o.restriction, true) end
        if o.chat then require("chat_art_world").Frames() end
        if o.saved then _G.DaylightUIDB = o.saved end
    end })
    if o.chat then
        stub.RunTimers()
        require("chat_art_world").Size(ns, 400, 180)
    end
    if not o.saved then DUI:Set("UnitFrames", "party.auras.buffs.which", o.buffs or "all") end
    if o.on ~= false then ns.Daylight.SetOwn("party.enabled", true) end
    return DUI, ns, UF
end

function W.Clean() T.eq(table.concat(stub.errors, "\n"), "") end

-- Include hidden registrations and their IDs. The pin can also have its own
-- private anchors on the same token, outside this button or header.
function W.Private(root)
    local found = {}
    for id, args in pairs(stub.privateAnchors) do
        local f = args.parent
        while f and f ~= root do f = f:GetParent() end
        if f then found[id] = args end
    end
    return found
end

-- A test unit's name as the game has it: retail has no family names.
function W.Named(name)
    return DaylightUI.IS_RETAIL and name:match("^%S+") or name
end

return W
