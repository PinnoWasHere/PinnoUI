-- The Buffs page's Settings Preview (docs/tasks/p3-preview-surfaces.yaml): a buff bar and a debuff bar Daylight
-- UI's own bar code builds and styles (Daylight.Buffs.NewSample), dressed by PenUltimate UI's live paint
-- (Buffs.PaintSample), on fixture auras. Only the client's part is played here, as the client does it:
-- which auras a group takes, their order, their times and stacks, and the flow of the row. Exact by D17:
-- tests/Parity/test_parity_buffs.lua compares it with the live bars. No unit or aura is read.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Media, UP = ns.Daylight, ns.Geometry, ns.Media, ns.WorkspaceUnitParts

local BP = {}
ns.WorkspaceBuffsPreview = BP

local floor, max = math.floor, math.max

-- == The auras ==
--
-- As WorkspaceUnitParts' fixtures, with id: a real spell, whose name picks the buff's category. name: the
-- English one, for a client that does not know the spell.

local I, U = Media.BUFF_SAMPLE, Media.AURA_SAMPLE
BP.BUFFS = {
    { id = 5242, name = "Battle Shout", icon = I.shout, left = 48, dur = 120 },
    { id = 19740, name = "Blessing of Might", icon = I.might, left = 220, dur = 300, count = 3 },
    { id = 1243, name = "Power Word: Fortitude", icon = U.fortitude, left = 1500, dur = 1800 },
    { id = 17, name = "Power Word: Shield", icon = U.shield, left = 22, dur = 30 },
    { id = 1459, name = "Arcane Intellect", icon = I.intellect, left = 1260, dur = 1800 },
    { id = 1126, name = "Mark of the Wild", icon = I.wild, left = 900, dur = 1800 },
    { id = 11328, name = "Agility", icon = I.potion, left = 3300, dur = 3600 },
}
BP.DEBUFFS = {
    { id = 122, name = "Frost Nova", icon = U.frost, left = 5, dur = 8, dispel = "Magic", cure = true },
    { id = 980, name = "Curse of Agony", icon = I.curse, left = 16, dur = 24, dispel = "Curse" },
    { id = 2818, name = "Deadly Poison", icon = I.poison, left = 9, dur = 12, dispel = "Poison", count = 3 },
    { id = 7386, name = "Sunder Armor", icon = U.sunder, left = 21, dur = 30, count = 5, boss = true },
    { id = 16143, name = "Cadaver Worms", icon = I.disease, left = 420, dur = 600, dispel = "Disease", boss = true },
}

local named = false
local function name()
    if named then return end
    named = true
    local get = C_Spell and C_Spell.GetSpellName
    for _, list in ipairs({ BP.BUFFS, BP.DEBUFFS }) do
        for _, a in ipairs(list) do
            local n = get and get(a.id)
            if type(n) == "string" and n ~= "" then a.name = n end
        end
    end
end

-- == The container (Blizzard_AuraContainer) ==

local Container = {
    AddAuraGroup = function(self, key, filter, o)
        self.list[#self.list + 1] = { key = key, filter = filter, max = o.maxFrameCount, cand = o.candidateFilters,
            layout = o.layout, init = o.initializeFrame, dir = o.sortDirection, buttons = {}, at = #self.list + 1 }
        self.byKey[key] = self.list[#self.list]
    end,
    SetAuraGroupMaxFrameCount = function(self, key, n) self.byKey[key].max = n end,
    SetAuraGroupCandidateFilters = function(self, key, cand) self.byKey[key].cand = cand end,
    SetAuraGroupLayout = function(self, key, layout) self.byKey[key].layout = layout end,
    SetAuraGroupSortMethod = function(self, key, _, dir) self.byKey[key].dir = dir end,
    SetFlowLayoutAnchorPoint = function(self, point) self.point = point end,
    SetFlowLayoutGrowthDirection = function() end,
    SetFlowLayoutMaximumLineSize = function() end,
}

-- The auras of list group g shows, in its order. The client matches a buff on you by spell, and a debuff only
-- by the few spells it never hides, none of them here (CanApplyIdentityCandidateFilters).
local function assigned(g, list, harmful)
    local out, cand = {}, g.cand or {}
    for _, a in ipairs(list) do
        local ok = UP.Passes(g.filter, a, harmful, false)
        if not harmful then
            ok = ok and not (cand.excludeSpellIDs and cand.excludeSpellIDs[a.id])
                and not (cand.includeSpellIDs and not cand.includeSpellIDs[a.id])
        end
        ok = ok and (cand.isBossAura == nil or (a.boss == true) == cand.isBossAura)
            and not (cand.maxDuration and a.dur > cand.maxDuration)
        if ok then out[#out + 1] = a end
    end
    local E = rawget(_G, "AuraContainerSortDirection")
    local back = type(E) == "table" and g.dir == E.Reverse
    table.sort(out, function(a, b)
        if back then a, b = b, a end
        return a.left < b.left
    end)
    for i = #out, (g.max or 0) + 1, -1 do out[i] = nil end
    return out
end

-- Gives view v's buttons their auras and places. PenUltimate UI's paint comes between, as Daylight UI's does,
-- so the times and stacks are written into the texts it leaves the client.
local function fill(v)
    local c, harmful = v.frame, v.scope == "debuff"
    local groups, shown = {}, {}
    table.sort(c.list, function(a, b)
        if a.layout.layoutIndex ~= b.layout.layoutIndex then return a.layout.layoutIndex < b.layout.layoutIndex end
        return a.at < b.at
    end)
    for i, g in ipairs(c.list) do
        shown[g.key] = assigned(g, v.auras, harmful)
        groups[i] = setmetatable({ key = g.key, count = #shown[g.key] }, { __index = g.layout })
        for n = 1, max(#shown[g.key], #g.buttons) do
            if not g.buttons[n] then
                g.buttons[n] = UP.NewButton(c, harmful, false)
                g.buttons[n].SetCancelAuraButtons = function() end
                g.init(g.buttons[n])
            end
            g.buttons[n]:SetShown(n <= #shown[g.key])
        end
    end
    local flow = Daylight.Buffs.Flow(v.bar, groups)
    if not flow then return end
    v.placed = {}
    for i, e in ipairs(flow.elements) do
        local btn, a = c.byKey[e.key].buttons[e.index], shown[e.key][e.index]
        btn:ClearAllPoints()
        btn:SetPoint(c.point, c, c.point, e.x, e.y)
        ns.Buffs.PaintSample(btn, Daylight.Buffs.SampleParts(v.bar, btn, e.key))
        UP.Write(btn, a)
        v.placed[i] = btn
    end
    c:SetSize(max(flow.width, 1), max(flow.height, 1))
end

-- == Drawing ==

BP.GAP = 28   -- the least px between the two bars at scale 1

local views = {}
function BP.Views() return views end

local function viewOf(host, scope, auras)
    local c = CreateFrame("Frame", nil, host)
    c.list, c.byKey = {}, {}
    for k, f in pairs(Container) do c[k] = f end
    local bar = Daylight.Buffs.NewSample(scope, c, ns.WorkspacePreview.OwnClass())
    if not bar then return nil end
    return { scope = scope, frame = c, bar = bar, auras = auras, placed = {} }
end

-- Each bar's scale is its mover's with General's in it (Buffs Bar.lua:247-255), and Daylight UI's own code gives it.
local stage = ns.WorkspacePreview.NewStage({ "buffs.buff", "buffs.debuff" }, true)
local open = false
local function look() if open then ns.WorkspacePreview.LookChanged(stage) end end

-- The group the player is in, which decides whether a category shows as one icon (Daylight UI's "only in a
-- group" and "only in a raid"). Read as Settings opens and as the game tells of a change while it shows, never as a
-- draw goes.
local group = {}

local function readGroup()
    local party, raid = IsInGroup() == true, IsInRaid() == true
    if party == group.inGroup and raid == group.inRaid then return end
    group.inGroup, group.inRaid = party, raid
    look()
end

local roster = CreateFrame("Frame")
roster:SetScript("OnEvent", readGroup)
ns.WorkspacePreview.WhileOpen(function()
    open = true
    roster:RegisterEvent("GROUP_ROSTER_UPDATE")
    roster:RegisterEvent("PLAYER_ENTERING_WORLD")
    readGroup()
    Daylight.Buffs.OnCategories(look)
end, function()
    open = false
    roster:UnregisterAllEvents()
end)

local function lay()
    local host = stage.frame
    if not views.buff then
        name()
        views.buff, views.debuff = viewOf(host, "buff", BP.BUFFS), viewOf(host, "debuff", BP.DEBUFFS)
    end
    local parts = {}
    for _, scope in ipairs({ "buff", "debuff" }) do
        local v = views[scope]
        if v and Daylight.Buffs.DrawSample(v.bar, v.auras, group, function() fill(v) end) then
            local w, h = Geometry.SizePx(v.frame)
            v.frame:Show()
            parts[#parts + 1] = { frame = v.frame, w = w, h = h, point = v.frame.point }
        end
    end
    return stage.Stack(parts, BP.GAP)
end

function BP.Draw(frame) stage.Draw(frame, lay) end

-- == What a click on each part opens (WorkspaceReveal.lua) ==

local function part(scope, section, row, region)
    return ns.WorkspaceReveal.Part("buffs", section, row, function(add)
        for _, btn in ipairs(views[scope] and views[scope].placed or {}) do region(add, btn, ns.Buffs.SamplePaper(btn) or {}) end
    end)
end

BP.PARTS = {}
for scope, section in pairs({ buff = "buffbar", debuff = "debuffbar" }) do
    for _, p in ipairs({ part(scope, section, "Bar", function(add, btn) add(btn) end), part(scope, section, "Text", function(add, btn) add(btn.Duration) end),
        part(scope, "general", "Paper tags", function(add, _, paper)
            add(paper.tag)
            add(paper.plate)
        end) }) do BP.PARTS[#BP.PARTS + 1] = p end
end
