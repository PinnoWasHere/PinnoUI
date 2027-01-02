-- Daylight UI's party pets, party targets and raid pets beside PenUltimate UI's Party and Raid, and the first spots of its
-- Focus target and Pet target (docs/tasks/group-pets.yaml). Every one is Daylight UI's own frame with its own look and
-- settings (Daylight.GroupPets). PenUltimate UI says where it stands.
--
-- A party pet or target is a secure child of its member's button and takes its unit from it, so the header's sorting
-- carries it in a fight. Each party slot gets its own before a fight, so a member who joins in one has it at once.
local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Player = ns.Daylight, ns.Geometry, ns.Player
local GroupPets = {}
ns.GroupPets = GroupPets

local Pets = Daylight.GroupPets
local attribute = ns.GroupHeader.Attribute

-- == Beside the party ==

-- A button of PenUltimate UI's -> its tile.
local tiles = setmetatable({}, { __mode = "k" })
local party, count, room
local made = false

-- Daylight UI reads the member's unit from the button's unitToken.
local function follow(b, tile)
    b.unitToken = party.Unit(attribute(b, "unit"))
    if tiles[b] then return end
    b:HookScript("OnAttributeChanged", function(_, key, unit)
        if not (issecretvalue and issecretvalue(key)) and key == "unit" then b.unitToken = party.Unit(unit) end
    end)
    tiles[b] = tile
end

-- The pet fades with its member, out of range too. A target fades by its own range.
local function fade(p)
    local tile = tiles[p.owner]
    if tile then tile.GuestPaint() end
end

local function join(b, tile, p)
    if b.petFades then return end
    b.petFades = true
    local kids = { p }
    tile.SetGuest({ room = function() return 0, 0 end, moved = function() end, kids = function() return kids end }, "pets")
    p:HookScript("OnShow", fade)
end

-- Stands each of b's buttons on its side of the tile, past what the tile draws there and past the one before it, on
-- whole px. Beside the tile they center on its body, under the rail.
local function place(b)
    local out = { left = room.left, right = room.right, above = room.above, below = room.below }
    for _, r in ipairs(room.beside) do
        local p = Pets.Of(b, r.kind)
        if p then
            local w, h = Geometry.SizePx(p)
            local one = Geometry.Px(p, 1)
            local function px(n) return math.floor(n / one + 0.5) end
            local x, y, off = px(r.x), px(r.y), out[r.side] + px(r.gap)
            local middle = -room.rail - math.floor((room.body - h) / 2 + 0.5)
            p:ClearAllPoints()
            if r.side == "left" then
                p:SetPoint("TOPRIGHT", b, "TOPLEFT", (x - off) * one, (middle + y) * one)
            elseif r.side == "below" then
                p:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", (x - room.cut) * one, (y - off) * one)
            elseif r.side == "above" then
                p:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", (x - room.cut) * one, (y + off) * one)
            else
                p:SetPoint("TOPLEFT", b, "TOPRIGHT", (x + off) * one, (middle + y) * one)
            end
            out[r.side] = off + ((r.side == "left" or r.side == "right") and w or h)
        end
    end
end

-- Dresses what is on beside every member and places it. again dresses what stands there already.
local function lay(again)
    local on = {}
    for _, r in ipairs(room.beside) do on[r.kind] = true end
    for i = 1, count do
        local b = party.buttons[i]
        follow(b, party.tiles[i])
        for _, kind in ipairs(Pets.KINDS) do
            local p = Pets.Of(b, kind)

            -- Your own pet has its frame, and the game has no unit "playerpet".

            if on[kind] and not (kind == "pet" and b.unitToken == "player") then
                if again or not (p and p.watched) then p = Pets.Dress(b, kind) end
                if p then party.Bind(p) end
                if p and kind == "pet" then join(b, party.tiles[i], p) end
            else
                Pets.Rest(b, kind)
            end
        end
        place(b)
    end
end

-- After each apply or stop of PenUltimate UI's party: its group, how many of its buttons are in use and the px its tiles
-- take round them, with what stands beside them (Party.lua, room).
function GroupPets.Party(group, n, taken)
    party, count, room = group, n, taken
    if not (made or group.running and room.beside[1]) then return end
    made = true
    if group.running then
        Pets.Watch(function()
            if not party.running or InCombatLockdown() then return end
            room.beside = Pets.Rooms()
            lay(true)
        end, fade)
        return lay(false)
    end
    for _, b in ipairs(group.buttons) do
        for _, kind in ipairs(Pets.KINDS) do Pets.Rest(b, kind) end
    end
end

-- Whether a Daylight UI setting moves the party's aura rows: they start past a pet or a target on their side.
function GroupPets.RowSetting(path)
    local key = path:match("^partyPet%.(%a+)$") or path:match("^partyTarget%.(%a+)$")
    return key == "enabled" or key == "spot" or key == "width"
end

-- Someone new can take a unit without the header saying so, and a raid can fill a group past the last.
local due = false
local function redraw()
    due = false
    Daylight.AfterCombat(ns.Raid.FitEdge, "raidEdge")
    if not (party and party.running) then return end
    for i = 1, count do
        for _, kind in ipairs(Pets.KINDS) do Pets.Again(party.buttons[i], kind) end
    end
end

local roster = CreateFrame("Frame")
roster:RegisterEvent("GROUP_ROSTER_UPDATE")
roster:RegisterEvent("PLAYER_ENTERING_WORLD")
roster:SetScript("OnEvent", function()
    if due then return end
    due = true
    C_Timer.After(0, redraw)
end)

-- == Beside the raid ==

-- The raid the block was last laid out for, as one string; nil for Daylight UI's own, or with raid pets off.
local laid

-- Whether Daylight UI's raid pets are on for the raid's size.
local function shown()
    local on = Daylight.Setting("UnitFrames", ns.Raid.SetupKey() .. ".pets.show")
    return not (issecretvalue and issecretvalue(on)) and on == true
end

-- After each apply or stop of PenUltimate UI's raid. Daylight UI lays the block out itself for a setting of its own.
function GroupPets.Raid()
    ns.Raid.FitEdge()
    local r = shown() and ns.Raid.Beside()
    local now
    if r then
        local g = r.grid
        now = table.concat({ g.w, g.h, g.gap, g.across, g.groups, tostring(g.rows), tostring(g.up), tostring(g.left),
            tostring(g.party), r.holder:GetScale(), r.visibility }, " ")
    end
    if now == laid then return end
    laid = now
    Pets.Raid(ns.Raid.Beside)
end

-- == First spots of Focus target and Pet target ==

-- Daylight UI's mover -> the frame its first spot hangs on, by its stand-in.
local SPOTS = { focus = "unitframes.focustarget", pet = "unitframes.pettarget" }

local function start(what)
    Daylight.Mover.StartAt(SPOTS[what], function(d)
        local f = Daylight.Holds(what) and rawget(_G, Player.UNITS[what].frameName)
        if not (f and f:GetNumPoints() > 0) then return nil end
        return { d[1], f, d[3], d[4], d[5] }
    end)
end

-- A stand-in is taken before its frame is placed, so the first spot waits a frame.
Daylight.OnHeld(function(what)
    if SPOTS[what] then C_Timer.After(0, function() start(what) end) end
end)
