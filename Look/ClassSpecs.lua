-- The talent spec of a player, for the class icons: friendly nameplates, the meters' rows and Daylight UI's lists show the spec's
-- symbol once it is known and the class's until then (docs/tasks/lane-look-classicons.yaml). Forever has no call for it, so Daylight UI
-- reads it from an inspect: the tree with the most points. On retail Daylight UI has it from the game.

local _, ns = ...
if not ns.ready then return end

local Daylight, Media, Render = ns.Daylight, ns.Media, ns.Render

local Specs = {}
ns.ClassSpecs = Specs

local function secret(v) return issecretvalue and issecretvalue(v) == true end

local own                                           -- the player's tree, kept until their talents change
local listening = false

local function isOwn(who)
    if who == "player" then return true end
    local guid = UnitGUID("player")
    return not secret(guid) and who == guid
end

-- The game's id of the spec a player of class has, or nil while it is not known. who: a unit, a GUID or the id itself.
function Specs.Of(class, who)
    if secret(class) or secret(who) or not who then return nil end
    local list = Media.SPECS[class]
    if not list then return nil end
    who = Daylight.GameSpec(class, who) or who
    if type(who) == "number" then
        for _, id in ipairs(list) do if id == who then return id end end
        return nil
    end
    if not isOwn(who) then return list[Daylight.TopTree(who)] end
    own = own or Daylight.TopTree("player")
    return list[own]
end

-- == Meter rows in a fight, when the game hides whose they are ==

local mates                                         -- class -> GUIDs of the others in the group, nil while any of them can't be read

local function readGroup()
    mates = nil
    local me, raid, found = UnitGUID("player"), IsInRaid(), {}
    if secret(me) then return end
    for i = 1, raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
        local unit = (raid and "raid" or "party") .. i
        local guid, _, class = UnitGUID(unit), UnitClass(unit)
        if secret(guid) or secret(class) or not guid or not class then return end
        if guid ~= me then
            found[class] = found[class] or {}
            table.insert(found[class], guid)
        end
    end
    mates = found
end

-- Read as the group changes, since a raid can hide its players later.
local roster = CreateFrame("Frame")
roster:RegisterEvent("GROUP_ROSTER_UPDATE")
roster:RegisterEvent("PLAYER_ENTERING_WORLD")
roster:SetScript("OnEvent", readGroup)

-- The spec all others of class in the group have, or nil when one's is not known or differs.
local function shared(class)
    local spec
    for i, guid in ipairs(mates[class]) do
        local s = Specs.Of(class, guid)
        if not s or i > 1 and s ~= spec then return nil end
        spec = s
    end
    return spec
end

-- Whether the game hides whose row this is. Daylight UI's guid for it is then a guess from the class.
function Specs.IsHidden(row) return row.isMine ~= true and secret(row.name) end

-- Rows of these can be someone outside the group, or a pet with its owner's class.
local NOT_GROUP = { enemy = true, threat = true }

-- class -> the spec its hidden rows show, for a meter's rows in mode. A class has none with more rows than players in the group: one is
-- someone else. In deaths a player has a row for each.
function Specs.OfHidden(rows, mode)
    local out, count = {}, {}
    if NOT_GROUP[mode] then return out end
    for _, row in ipairs(rows) do
        local class = row.class
        if Specs.IsHidden(row) and not secret(class) and class then count[class] = (count[class] or 0) + 1 end
    end
    if not next(count) then return out end
    if not mates then readGroup() end
    for class, n in pairs(count) do
        local list = mates and mates[class]
        if list and (mode == "deaths" or n <= #list) then out[class] = shared(class) end
    end
    return out
end

-- A player's spec got known or changed.
local function known(guid)
    if not Daylight.ClassIconsHeld() then return end
    if not secret(guid) and guid and isOwn(guid) then own = nil end
    Daylight.RepaintPlateIcons(guid)
    ns.Meter.Refresh()
end

-- Has Daylight UI look up the specs of the players around while on. It asks out of combat only, one at a time.
function Specs.Watch(on)
    Daylight.UseSpecs(on)
    if on and not listening then
        listening = true
        Daylight.OnSpecKnown(known)
    end
end

-- == A symbol that turns into another ==

local pictures = setmetatable({}, { __mode = "k" }) -- texture -> what it shows, and the ghost of what it showed

-- Records that texture t now shows file at l, r, top, b for class and spec. The class's symbol eases into its spec's: a ghost of
-- the old one goes as the new one comes, up to alpha. visible: the old one was on screen.
function Specs.Turn(t, class, spec, visible, alpha, file, l, r, top, b)
    local o = pictures[t]
    if not o then
        o = {}
        pictures[t] = o
    end
    if visible and o.file and o.class == class and o.spec ~= spec and Daylight.MotionOn() then
        local g = o.ghost
        if not g then
            g = Render.Solid(t:GetParent(), t:GetDrawLayer())
            g:SetAllPoints(t)
            o.ghost = g
        end
        g:SetTexture(o.file)
        g:SetTexCoord(o.l, o.r, o.top, o.b)
        Daylight.FadeStop(g, alpha)
        Daylight.Fade(g, 0, "NORMAL")
        Daylight.FadeStop(t, 0)
        Daylight.Fade(t, alpha, "NORMAL")
    elseif o.ghost and o.class ~= class then
        Daylight.FadeStop(o.ghost, 0)
        Daylight.FadeStop(t, alpha)
    end
    o.class, o.spec, o.file, o.l, o.r, o.top, o.b = class, spec, file, l, r, top, b
end
