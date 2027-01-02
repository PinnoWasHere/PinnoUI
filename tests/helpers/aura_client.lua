local H = require("pu_harness")
local stub = require("stub")

-- The client's side of an aura container, which Daylight UI's fake game only records: it gives a
-- unit's auras to the groups' buttons, sorts and caps them, writes each button and flows the row.
-- From Blizzard's Forever code (Interface/AddOns, build 71542):
--   * membership: Blizzard_AuraContainerGroups.lua 446 (ShouldIncludeAuraInGroup), the filter string
--     and then the candidate filters (Blizzard_AuraContainerUtil.lua 106, DoesAuraPassCandidateFilters);
--   * order: Blizzard_FrameXMLUtil/AuraUtil.lua 221 (ExpirationOnlyAuraCompare); the count:
--     Blizzard_AuraContainerGroups.lua 243 (RefreshAuraGroup);
--   * a button: Blizzard_CustomAuraButton.lua (ApplyApplicationBar, ApplyApplicationCount, ApplyDispelTypeTexture,
--     ApplyDurationBar, ApplyDurationText, ApplyIcon, ApplyVisibility);
--   * the row: Blizzard_SharedXMLBase/AnchorUtil.lua 637 (ApplyFlowLayout) over the groups in
--     layoutIndex order (Blizzard_CustomAuraContainer.lua 720-757).
-- C.Install() also gives the fake game the color curves those need.

local C = {}

-- == Which auras a group takes ==

-- The client judges a filter string itself: every word holds, one with "!" does not. The words are
-- the ones PlayerAuras asks with (PA.GROUPS, PA.RULES).
local WORDS = {
    HARMFUL = function(a) return a.harmful end,
    HELPFUL = function(a) return not a.harmful end,
    PLAYER = function(a) return a.mine end,
    RAID = function(a) return a.iCanDispel end,
    CROWD_CONTROL = function(a) return a.control end,
    RAID_IN_COMBAT = function(a) if a.harmful then return a.boss end return a.heal end,   -- retail tags your heals and shields
    RAID_PLAYER_DISPELLABLE = function(a) return a.iCanDispel end,
}

local function passes(g, unit, a)
    for word in g.filter:gmatch("[^|]+") do
        local name = word:gsub("^!", "")
        local rule = WORDS[name] or error("aura_client: no rule for the filter word " .. name)
        if (rule(a) == true) == (name ~= word) then return false end
    end
    local cand = g.opts and g.opts.candidateFilters
    if not cand then return true end

    -- A spell list reads harmful auras on an enemy and helpful ones on a friend alone
    -- (CanApplyIdentityCandidateFilters). One the game never keeps secret (a.neverSecret, as Exhaustion is) passes on anybody.

    if a.neverSecret or a.harmful ~= (unit.canAssist == true) then
        if cand.excludeSpellIDs and cand.excludeSpellIDs[a.spellId] then return false end
        if cand.includeSpellIDs and not cand.includeSpellIDs[a.spellId] then return false end
    elseif cand.includeSpellIDs then
        return false
    end
    if cand.isBossAura ~= nil and (a.boss == true) ~= cand.isBossAura then return false end
    if cand.maxDuration and (a.dur > cand.maxDuration or a.dur == 0) then return false end
    return true
end

-- == The client's curves ==

-- A curve of numbers or colors (LuaCurveObjectBaseAPIDocumentation.lua): Linear between its points,
-- Step holding each point's value, the ends held.
local function curve(mix)
    local c = { points = {} }
    function c:SetType(t) self.kind = t end
    function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
    function c:ClearPoints() self.points = {} end
    function c:Evaluate(x)
        local p, n = self.points, #self.points
        if n == 0 then return nil end
        if x <= p[1][1] then return p[1][2] end
        for i = 2, n do
            if x < p[i][1] then
                local a, b = p[i - 1], p[i]
                if self.kind == Enum.LuaCurveType.Step then return a[2] end
                return mix(a[2], b[2], (x - a[1]) / (b[1] - a[1]))
            end
        end
        return p[n][2]
    end
    return c
end

local function mixNumber(a, b, t) return a + (b - a) * t end
local function mixColor(a, b, t)
    local ar, ag, ab, aa = a:GetRGBA()
    local br, bg, bb, ba = b:GetRGBA()
    return CreateColor(ar + (br - ar) * t, ag + (bg - ag) * t, ab + (bb - ab) * t, aa + (ba - aa) * t)
end

-- == Buttons ==

local function applyDispel(d, a)
    local tex, o = d.tex, d.opts
    local show = not (a.harmful and not o.showWhenHarmful) and not (not a.harmful and not o.showWhenHelpful)
        and not (a.dispel == nil and not o.showWithoutDispelType)
    if show and o.stealableFilter ~= nil then
        show = (o.stealableFilter == Enum.CustomAuraButtonDispelTypeStealableFilter.Stealable) == (a.purge == true)
    end
    if not show then return tex:Hide() end
    local key = a.dispel or "None"
    local asset = o.customDispelAssetMap and o.customDispelAssetMap[key]
    tex:SetTexture(asset and asset.asset or nil)
    tex:SetVertexColor(1, 1, 1, 1)
    local color = o.customDispelColorMap and o.customDispelColorMap[key]
    if color then tex:SetVertexColor(color:GetRGBA()) end
    tex:Show()
end

local function applyTime(btn, a)
    local fs, o = btn.__time, btn.__timeOpts or {}
    if not fs then return end
    local text = o.textFormatter and o.textFormatter:FormatNumber(a.left) or ("%d"):format(math.ceil(a.left))
    fs:SetText(text or "")
    local tc = o.textColor
    if tc and tc.curve then fs:SetTextColor(tc.curve:Evaluate(a.left):GetRGBA()) end
end

local function applyBars(btn, a)
    local stack, left, o = btn.__appBar, btn.__bar, btn.__appBarOpts
    if stack then
        stack:SetMinMaxValues(o.minApplications, math.max(o.maxApplications, 1))
        stack:SetValue(a.count or 0)
        rawset(stack, "__shown", (a.count or 0) >= o.minApplications)
    end
    if left then
        left:SetMinMaxValues(0, math.max(a.dur, 1))
        left:SetValue(a.dur - a.left)
    end
end

local function assign(btn, a)
    rawset(btn, "__aura", a)
    if btn.__icon then btn.__icon:SetTexture(a.icon) end
    if btn.__count then btn.__count:SetText((a.count or 0) > 1 and tostring(a.count) or "") end
    for _, d in ipairs(btn.__dispels or {}) do applyDispel(d, a) end
    if btn.__cooldown then btn.__cooldown.__cooldown = { GetTime() - (a.dur - a.left), a.dur } end
    applyTime(btn, a)
    applyBars(btn, a)
    rawset(btn, "__shown", true)
end

-- == A container's update ==

local function update(c, unit)
    local list, order = {}, {}
    for i, key in ipairs(c.__groupOrder) do
        local g = c.__groups[key]
        order[i] = { g = g, key = key, at = g.layout and g.layout.layoutIndex or i, i = i }
    end
    table.sort(order, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.i < b.i
    end)
    for _, o in ipairs(order) do
        local g, mine = o.g, {}
        local most = g.max or math.huge
        if most > 0 then
            for _, a in ipairs(unit.auras) do
                if passes(g, unit, a) then mine[#mine + 1] = a end
            end
        end
        local back = g.sort and g.sort[2] == AuraContainerSortDirection.Reverse
        table.sort(mine, function(a, b)
            if back then a, b = b, a end
            if a.left ~= b.left then return a.left < b.left end
            return a.id < b.id
        end)
        local n = math.min(#mine, most)
        while n > #g.buttons do g.buttons[#g.buttons + 1] = c.__newButton(c, g.opts.initializeFrame) end
        for i, btn in ipairs(g.buttons) do
            if i <= n then
                assign(btn, mine[i])
                local L = g.layout
                list[#list + 1] = { btn = btn, w = L.elementWidth, h = L.elementHeight, gap = L.elementSpacing or 0,
                    line = L.lineSpacing or 0, first = i == 1, before = L.groupSpacing or 0,
                    beforeLine = L.groupLineSpacing or L.lineSpacing or 0, own = L.forceNewLine }
            else
                rawset(btn, "__shown", false)
            end
        end
    end

    -- AnchorUtil.ApplyFlowLayout, horizontal, with no padding (no row has any), and the container's size after it.

    local D = AnchorUtil.FlowDirection
    local h, v = c.__growth and c.__growth[1], c.__growth and c.__growth[2]
    local gx = (h == D.Left or h == -1) and -1 or 1   -- the client's own values (AnchorUtil.lua 471)
    local gy = (v == D.Up or v == 1) and 1 or -1
    local point, most = c.__anchorPoint or "TOPLEFT", c.__lineSize or math.huge
    local x, y, size, cross = 0, 0, 0, 0
    local wide, tall = 1, 1
    for i, e in ipairs(list) do
        local w, h = e.w or e.btn:GetWidth(), e.h or e.btn:GetHeight()
        if e.first and i > 1 then
            if e.own or e.before > 0 and size > 0 and size + e.before > most then
                x, y, size, cross = 0, y + (cross + e.beforeLine) * gy, 0, 0
            else
                x, size = x + e.before * gx, size + e.before
            end
        end
        if size > 0 and size + w > most then
            x, y, size, cross = 0, y + (cross + e.line) * gy, 0, 0
        end
        e.btn.__points = { { point, c, point, x, y } }
        x, size, cross = x + (w + e.gap) * gx, size + w + e.gap, math.max(cross, h)
        wide, tall = math.max(wide, size - e.gap), math.max(tall, math.abs(y) + cross)
    end
    c.__w, c.__h = wide, tall
    c.__placed = list
end

local made = {}

-- Gives every container on a unit in units its auras: units[token] = { auras, canAssist }; an aura is { id, icon, left, dur, count, harmful, dispel, mine,
-- iCanDispel, purge, boss, spellId }. The client does this on its next frame after any change.
function C.Update(units)
    for _, c in ipairs(made) do
        local u = units[c.__unit]
        if u then update(c, u) end
    end
end

-- The buttons container c shows, in the row's order.
function C.Placed(c)
    local out = {}
    for i, e in ipairs(c.__placed or {}) do out[i] = e.btn end
    return out
end

-- The client's curves of numbers and colors.
function C.Curves()
    Enum.LuaCurveType = Enum.LuaCurveType or { Linear = 0, Step = 1 }
    _G.C_CurveUtil = { CreateCurve = function() return curve(mixNumber) end,
        CreateColorCurve = function() return curve(mixColor) end }
end

-- What a button lets go of (CustomAuraButtonSharedMixin), which the fake game's has not.
local LETS_GO = {
    RemoveDispelTypeTexture = function(btn, tex)
        for i = #(btn.__dispels or {}), 1, -1 do
            if btn.__dispels[i].tex == tex then table.remove(btn.__dispels, i) end
        end
    end,
    ClearApplicationBar = function(btn) btn.__appBar = nil end,
    ClearDurationBar = function(btn) btn.__bar = nil end,
}

-- Fits the fake game; call it before the addon loads. Returns the function that puts it back.
function C.Install()
    made = {}
    Enum.DurationTextBindingProperty = Enum.DurationTextBindingProperty or { RemainingDuration = 0 }
    C.Curves()
    for name, fn in pairs(LETS_GO) do stub.Widget[name] = fn end

    -- A texture handed over takes the aura on the button at once (AddDispelTypeTexture calls UpdateAuraDisplay).

    local add = stub.Widget.AddDispelTypeTexture
    function stub.Widget.AddDispelTypeTexture(btn, ...)
        add(btn, ...)
        local a = rawget(btn, "__aura")
        if a then applyDispel(btn.__dispels[#btn.__dispels], a) end
    end
    local create = _G.CreateFrame
    _G.CreateFrame = function(kind, ...)
        local f = create(kind, ...)
        if kind == "AuraContainer" then
            f.__newButton = H.need(f.AddAuraGroup, "newAuraButton", "AddAuraGroup")
            made[#made + 1] = f
        end
        return f
    end
    return function()
        _G.CreateFrame, _G.C_CurveUtil = create, nil
        for name in pairs(LETS_GO) do stub.Widget[name] = nil end
        stub.Widget.AddDispelTypeTexture = add
    end
end

return C
