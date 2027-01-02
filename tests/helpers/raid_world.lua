-- The raid's fake header. Like party_world's, it models only the group header's contract:
-- FrameXML supplies slots from startingIndex, then assigns units and visibility. In a raid
-- a header lists stub.raidOrder's members of its groupFilter; in a party, with showParty,
-- stub.partyOrder. A shown header lists again on GROUP_ROSTER_UPDATE. Party headers keep
-- party_world's model.
local stub = require("stub")
local P = require("party_world")

local W = setmetatable({}, { __index = P })

local function members(h)
    local units = {}
    if stub.units.raid1 then
        if not h:GetAttribute("showRaid") then return units end
        local filter = tostring(h:GetAttribute("groupFilter") or "")
        for _, m in ipairs(stub.raidOrder or {}) do
            if tostring(m.group) == filter then units[#units + 1] = m.unit end
        end
        if h:GetAttribute("sortMethod") == "NAME" then
            table.sort(units, function(a, b) return stub.units[a].name < stub.units[b].name end)
        end
        return units
    end
    -- Forever's INDEX order in a party: the player first, then party1 to party4.
    if not h:GetAttribute("showParty") then return units end
    if h:GetAttribute("showPlayer") then units[1] = "player" end
    for _, u in ipairs(stub.partyOrder or {}) do
        if u ~= "player" then units[#units + 1] = u end
    end
    return units
end

local function header(h)
    if not h:GetName():find("^PenUltimateUIRaid") then return P.Header(h) end
    h:Hide()
    local function update()
        if not h:IsVisible() then return end
        local first = h:GetAttribute("startingIndex") or 1
        local units = members(h)
        for i = 1, h:GetAttribute("unitsPerColumn") or 5 do
            local key = "child" .. i
            local b = h:GetAttribute(key)
            if not b and (i + first - 1 <= #units or first < 1) then
                assert(not InCombatLockdown(), "header needed a new slot in combat")
                b = CreateFrame("Button", h:GetName() .. "Unit" .. i, h, assert(h:GetAttribute("template")))
                b:Hide()
                h:SetAttributeNoHandler(key, b)
            end
            if b then P.Assign(b, units[i + first - 1]) end
        end
    end
    h:SetScript("OnShow", update)
    h:SetScript("OnAttributeChanged", function(_, name)
        if name ~= "_ignore" and not h:GetAttribute("_ignore") then update() end
    end)
    -- SecureGroupHeader_OnEvent: a shown header lists its members again on each roster update,
    -- assigning every child its unit even when it is unchanged.
    h:RegisterEvent("GROUP_ROSTER_UPDATE")
    h:SetScript("OnEvent", update)
end

W.Template = header

-- Moves raid member a to b's group and b to a's, then sends the roster update.
function W.SwapGroups(a, b)
    local ma, mb = stub.raidOrder[a], stub.raidOrder[b]
    ma.group, mb.group = mb.group, ma.group
    stub.FireEvent("GROUP_ROSTER_UPDATE")
end

-- n raid members, five to a group, the player first in group one.
function W.Raid(n)
    local classes = { "WARRIOR", "PRIEST", "MAGE", "ROGUE", "PALADIN", "HUNTER", "WARLOCK", "DRUID", "SHAMAN" }
    stub.raidOrder = {}
    for i = 1, n do
        local u = "raid" .. i
        local m = i == 1 and stub.units.player or P.Member("Raider" .. i, classes[(i - 1) % #classes + 1], 100 - i)
        stub.units[u] = m
        stub.raidOrder[i] = { unit = u, group = math.floor((i - 1) / 5) + 1 }
    end
    stub.RunDrivers()
end

function W.LeaveRaid()
    for _, m in ipairs(stub.raidOrder or {}) do stub.units[m.unit] = nil end
    stub.raidOrder = {}
    stub.RunDrivers()
end

-- o as party_world's Load; o.raid members (default none), o.party (party on too).
function W.Load(o)
    o = o or {}
    local DUI, ns, UF = P.Load({ on = o.party == true, solo = o.solo, chat = o.chat, saved = o.saved,
        restriction = o.restriction })
    stub.TEMPLATES.SecureGroupHeaderTemplate = header
    stub.raidOrder = {}
    if o.raid then W.Raid(o.raid) end
    if o.on ~= false then ns.Daylight.SetOwn("raid.enabled", true) end
    return DUI, ns, UF
end

-- A test unit's name as the game has it: retail has no family names.
function W.Named(name)
    return DaylightUI.IS_RETAIL and name:match("^%S+") or name
end

return W
