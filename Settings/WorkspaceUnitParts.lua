-- The Player and Target Settings Previews' aura rows and combo points
-- (docs/tasks/p3-preview-unit-parts.yaml; exact by D17). The aura rows are the live rows' own set
-- (PlayerAuras.Sample): its plan, counts, looks and filters, on a container of plain frames that does
-- the client's part with the fixture's auras. The combo points are a private row placed on
-- Combo.Layout's logic and dressed by Combo.Dress, with the live row's clearance and room. Neither
-- reads a unit, hears a unit event or stores anything. classOf(unit) gives them each class token, form()
-- the player's druid's form.
--
-- Both stand beside the preview's frame, as the game's containers pass no alpha on and the live row
-- is the Target's: a frame's opacity reaches them only where it does live.

local _, ns = ...
if not ns.ready then return end

local Player, PA, Media, Render, Daylight, Layout, Style =
    ns.Player, ns.PlayerAuras, ns.Media, ns.Render, ns.Daylight, ns.Layout, ns.Style

local WPv = ns.WorkspacePreview
local UP = {}
local NONE = {}
ns.WorkspaceUnitParts = UP

-- == The unit's picture ==

local PICTURES = { { "eyes", "Eyes" }, { "breakout", "Figure in a fight" }, { "splash", "Figure always" },
    { "round", "Round portrait" }, { "none", "None" } }

-- The choice of unit's picture ("player" or "target"), M its frame's module, on its page and on the Portraits page.
function UP.Picture(unit, M)
    local Portrait, Workspace = ns.Portrait, ns.Workspace
    local function get() return Portrait.Picture(unit, M) end
    local function missing() return Workspace.CannotStore(M.KEY) end
    local function set(id)
        if missing() then return end
        Portrait.Pick(unit, M, id)
        Workspace.Refresh()
    end
    local own = M.DEFAULTS["eyes.art"]
    return function(parent)
        return ns.Controls.Dropdown(parent, { label = "Portrait", desc = "What stands with the frame, one at a time. Each keeps its "
            .. "settings for when you pick it again. A creature has no figure and shows its eyes.",
            get = get, set = set, choices = function() return PICTURES end, disabled = missing,
            reset = { isDefault = function() return get() == own end, run = function() set(own) end } })
    end
end

-- == Aura fixtures ==
--
-- What the fixture unit carries, as the client would tell it: icon (Media.AURA_SAMPLE), left and dur
-- in seconds, count, dispel type. mine: cast by you. cure: one you can dispel. purge: a buff you can
-- purge or steal. boss: a boss's. The first aura of each filter differs, so each filter shows a row
-- of its own at any maximum. The unit carries each of them CARRIED times, a later one later to
-- expire, so a row shows as many as its settings let it.

UP.BUFFS = {
    { icon = "renew", left = 4, dur = 15 },
    { icon = "shield", left = 22, dur = 30, mine = true, dispel = "Magic", count = 2 },
    { icon = "fortitude", left = 2460, dur = 3600, purge = true, dispel = "Magic" },
    step = 3000,
}
UP.DEBUFFS = {
    { icon = "sunder", left = 4, dur = 12, boss = true },
    { icon = "shadowBolt", left = 7, dur = 9, dispel = "Curse", mine = true },
    { icon = "frost", left = 22, dur = 30, dispel = "Magic", cure = true },
    { icon = "sunder", left = 45, dur = 60, count = 3, mine = true, boss = true },
    { icon = "shadowBolt", left = 75, dur = 120, dispel = "Curse", cure = true, boss = true },
    { icon = "frost", left = 130, dur = 300, dispel = "Magic" },
    step = 150,
}
UP.CARRIED = 40

local carried = {}

-- Every aura of list, soonest to expire first (the order PlayerAuras asks the client for).
function UP.Carried(list)
    local out = carried[list]
    if out then return out end
    out = {}
    for n = 0, UP.CARRIED - 1 do
        for _, a in ipairs(list) do
            local left = a.left + n * list.step
            out[#out + 1] = setmetatable({ left = left, dur = math.max(a.dur, left) }, { __index = a })
        end
    end
    carried[list] = out
    return out
end

-- == A container of plain frames ==
--
-- The calls PlayerAuras makes on the game's CustomAuraContainerTemplate and its buttons, answered as
-- the client does (Blizzard_AuraContainer): a group takes the auras its filter string and candidate
-- filters let through, up to its count; its buttons show them; the groups flow in layoutIndex order.
-- A time and a sweep stand still where the fixture has them.

-- Whether aura a passes filter, a filter string. foe: the unit is one whose buffs you can purge.
local function passes(filter, a, harmful, foe)
    for word in filter:gmatch("[^|]+") do
        local no = word:sub(1, 1) == "!"
        local name, yes = no and word:sub(2) or word, nil
        if name == "HARMFUL" then
            yes = harmful
        elseif name == "HELPFUL" then
            yes = not harmful
        elseif name == "PLAYER" then
            yes = a.mine == true
        elseif name == "RAID" then
            yes = a.cure == true
        elseif name == "CROWD_CONTROL" then
            yes = a.control == true
        elseif name == "RAID_IN_COMBAT" then
            yes = harmful and a.boss == true or not harmful and a.heal == true   -- retail's heals and shields
        elseif name == "RAID_PLAYER_DISPELLABLE" then
            yes = harmful and a.cure == true or not harmful and foe and a.purge == true
        end
        if yes == no then return false end
    end
    return true
end

-- The auras group g of container c shows. The spell lists are left out: the fixtures are no real spells. Of your class's heals and
-- shields (g.heals) a fixture says itself whether it is one (heal).
local function assigned(c, g)
    local out, most = {}, g.max or 0
    if most <= 0 then return out end
    local harmful = g.filter:find("HARMFUL", 1, true) ~= nil
    local cand = g.cand or NONE
    for _, a in ipairs(c.auras(harmful)) do
        if passes(g.filter, a, harmful, c.foe) and (not g.heals or a.heal) and (cand.isBossAura == nil or (a.boss == true) == cand.isBossAura)
            and not (cand.maxDuration and (a.dur > cand.maxDuration or a.dur == 0)) then
            out[#out + 1] = a
            if #out == most then break end
        end
    end
    return out
end

-- The client's tint of a texture handed to AddDispelTypeTexture (ApplyDispelTypeTexture).
local function tint(tex, o, a, harmful, foe)
    local show = (harmful and o.showWhenHarmful or not harmful and o.showWhenHelpful)
        and (a.dispel ~= nil or o.showWithoutDispelType)
        and (o.stealableFilter == nil or (not harmful and foe and a.purge == true))
    tex:SetShown(show == true)
    if not show then return end
    local key = a.dispel or "None"
    local asset, color = o.customDispelAssetMap[key], o.customDispelColorMap[key]
    tex:SetTexture(asset and asset.asset)
    if color then Render.Paint(tex, { color.r, color.g, color.b }, 1) end
end

local function writeTime(btn)
    local a, o = btn.aura, btn.timeLook or NONE
    if not (a and btn.time) then return end
    btn.time:SetText(o.textFormatter and o.textFormatter:FormatNumber(a.left) or "")
    if not o.textColor then return end
    local r, g, b, alpha = o.textColor.curve:Evaluate(a.left):GetRGBA()
    Render.TextColor(btn.time, { r, g, b }, alpha)
end

-- The client's fill of a stack bar and a time bar (ApplyApplicationBar, ApplyDurationBar).
local function writeBars(btn)
    local a, stack, left = btn.aura, btn.stackBar, btn.leftBar
    if stack and a then
        stack[1]:SetMinMaxValues(stack[2].minApplications, math.max(stack[2].maxApplications, 1))
        stack[1]:SetValue(a.count or 0)
        stack[1]:SetShown((a.count or 0) >= stack[2].minApplications)
    end
    if left and a then
        left:SetMinMaxValues(0, math.max(a.dur, 1))
        left:SetValue(a.dur - a.left)
    end
end

local function write(btn)
    local a = btn.aura
    if btn.icon then btn.icon:SetTexture(Media.AURA_SAMPLE[a.icon] or a.icon) end
    if btn.count then btn.count:SetText((a.count or 0) > 1 and tostring(a.count) or "") end
    if btn.cd then
        btn.cd:SetCooldown(GetTime() - (a.dur - a.left), a.dur)
        if btn.cd.Pause then btn.cd:Pause() end
    end
    for _, d in ipairs(btn.tints) do tint(d[1], d[2], a, btn.harmful, btn.foe) end
    writeBars(btn)
    writeTime(btn)
end

local Button = {
    SetIcon = function(self, t) self.icon = t end,
    SetDurationCooldown = function(self, cd) self.cd = cd end,
    SetApplicationCount = function(self, fs) self.count = fs end,
    SetDurationText = function(self, fs, o)
        self.time, self.timeLook = fs, o
        writeTime(self)
    end,
    AddDispelTypeTexture = function(self, tex, o)
        self.tints[#self.tints + 1] = { tex, o }
        if self.aura then tint(tex, o, self.aura, self.harmful, self.foe) end
    end,
    RemoveDispelTypeTexture = function(self, tex)
        for i = #self.tints, 1, -1 do
            if self.tints[i][1] == tex then table.remove(self.tints, i) end
        end
    end,
    ClearDispelTypeTextures = function(self) self.tints = {} end,
    SetApplicationBar = function(self, bar, o)
        self.stackBar = { bar, o }
        writeBars(self)
    end,
    ClearApplicationBar = function(self) self.stackBar = nil end,
    SetDurationBar = function(self, bar)
        self.leftBar = bar
        writeBars(self)
    end,
    ClearDurationBar = function(self) self.leftBar = nil end,
    SetTooltipAnchorPoint = function() end,
    EnableMouse = function() end,
}

-- The same button, its writing and the filter words for another preview's container.
function UP.NewButton(parent, harmful, foe)
    local btn = CreateFrame("Frame", nil, parent)
    btn.tints, btn.harmful, btn.foe = {}, harmful, foe
    for name, fn in pairs(Button) do btn[name] = fn end
    return btn
end
UP.Passes = passes

-- Shows aura a on btn.
function UP.Write(btn, a)
    btn.aura = a
    write(btn)
end

local fill

-- Shows c its auras again, for a unit named or an aura changed, once it has a unit.
local function reread(c)
    for _, g in ipairs(c.list) do g.shown = nil end
    if c.eager and c.unit then fill(c) end
end

local Container = {
    SetUnit = function(self, unit) self.unit = unit; reread(self) end,
    GetUnit = function(self) return self.unit end,
    UpdateAllAuras = reread,
    AddAuraGroup = function(self, key, filter, o)
        local g = { filter = filter, max = o.maxFrameCount, cand = o.candidateFilters, layout = o.layout, heals = o.heals,
            init = o.initializeFrame, buttons = {}, index = #self.list + 1 }
        self.byKey[key], self.list[g.index] = g, g
        table.sort(self.list, function(a, b)
            if a.layout.layoutIndex ~= b.layout.layoutIndex then return a.layout.layoutIndex < b.layout.layoutIndex end
            return a.index < b.index
        end)
    end,
    SetAuraGroupMaxFrameCount = function(self, key, n)
        local g = self.byKey[key]
        if g.max == n then return end
        g.max, g.shown = n, nil
        if self.eager and self.unit then fill(self) end
    end,
    SetAuraGroupCandidateFilters = function(self, key, cand)
        local g, was = self.byKey[key], self.byKey[key].cand or NONE
        cand = cand or NONE
        g.cand = cand
        if was.isBossAura ~= cand.isBossAura or was.maxDuration ~= cand.maxDuration then g.shown = nil end
    end,
    SetAuraGroupLayout = function(self, key, layout)
        self.byKey[key].layout = layout
        if self.eager and self.unit then fill(self) end
    end,
    SetFlowLayoutAnchorPoint = function(self, point) self.point = point end,
    SetFlowLayoutGrowthDirection = function(self, h, v)
        local D = AnchorUtil.FlowDirection
        self.right, self.up = h ~= D.Left, v == D.Up
    end,
    SetFlowLayoutMaximumLineSize = function(self, n) self.line = n end,
}

-- eager: nothing asks the row for a fill, so it fills itself when its unit, a count or the auras change.
-- auras(harmful) lists the fixture's, soonest to expire first. foe: as in passes.
local function container(parent, o)
    local c = CreateFrame("Frame", nil, parent)
    c.list, c.byKey, c.line, c.point, c.right = {}, {}, math.huge, "TOPLEFT", true
    c.auras, c.foe, c.eager = o.auras, o.foe, o.eager
    for name, fn in pairs(Container) do c[name] = fn end
    return c
end

local function button(c, g)
    local btn = UP.NewButton(c, g.filter:find("HARMFUL", 1, true) ~= nil, c.foe)
    g.init(btn)
    return btn
end

-- Gives every button of container c its aura and its place in the row.
function fill(c)
    local placed = {}
    local x, y, used, tall, wide = 0, 0, 0, 0, 0
    for _, g in ipairs(c.list) do
        g.shown = g.shown or assigned(c, g)
        local L = g.layout
        local w, h = L.elementWidth, L.elementHeight
        for i, a in ipairs(g.shown) do
            local btn = g.buttons[i] or button(c, g)
            g.buttons[i] = btn
            if btn.aura ~= a then
                btn.aura = a
                write(btn)
            end
            if used > 0 and used + w > c.line then x, y, used, tall = 0, y + tall + L.lineSpacing, 0, 0 end
            btn:ClearAllPoints()
            btn:SetPoint(c.point, c, c.point, c.right and x or -x, c.up and y or -y)
            btn:Show()
            wide = math.max(wide, used + w)
            x, used, tall = x + w + L.elementSpacing, used + w + L.elementSpacing, math.max(tall, h)
            placed[#placed + 1] = btn
        end
        for i = #g.shown + 1, #g.buttons do g.buttons[i]:Hide() end
    end
    c.placed = placed

    -- The client's own size of a row, 1 with no icons.

    if c.dluiGroups then c:SetWidth(math.max(wide, 1)) end
end

-- Container c's unit became one whose buffs you can purge (foe), or is no more: the next fill gives every button its
-- aura anew.
local function side(c, foe)
    if c.foe == foe then return end
    c.foe = foe
    for _, g in ipairs(c.list) do
        g.shown = nil
        for _, btn in ipairs(g.buttons) do btn.foe, btn.aura = foe, nil end
    end
end

-- A group member's row for its fixture's auras, in place of the live tile's me.AuraRow: the same groups, icons and
-- borders (Daylight.GroupAuras.Plan) on buttons of the preview's own, in the same holder. opts are
-- Daylight.AuraRow's. list: takes the container, for UP.Reread. class(): the token the player is shown as, nil for
-- the player's own. It shows nothing before its SetUnit. Nil when Daylight UI has no such row.
function UP.MemberRow(parent, opts, auras, list, class)
    local GA = Daylight.GroupAuras
    local plan = GA.Plan(opts.kind, opts.size, opts.which) or opts.kind ~= "cc" and GA.Plan(opts.kind, opts.size)
    if not plan then return nil end
    local holder = CreateFrame("Frame", nil, parent)
    local c = container(holder, { auras = auras, eager = true })
    local made = {}

    -- A button's border in the style of now, for the class it is shown as: the icon's inset, a debuff's edge and
    -- light, and the shell. look: that class's, nil for the player's own.

    local function classLook()
        local token = class()
        return token and GA.ClassLook(token) or nil
    end
    local function border(btn, parts, look)
        local px = GA.Inset(btn)
        parts.icon:ClearAllPoints()
        parts.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", px, -px)
        parts.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -px, px)
        btn:ClearDispelTypeTextures()
        if parts.edge then parts.halo = GA.Dispel(btn, parts.edge, parts.cure, plan.w, parts.halo) end
        if parts.shell then GA.LayShell(parts.shell, look) end
    end
    local function build(btn, cure)
        btn:SetSize(plan.w, plan.h)
        local parts = Render.AuraParts(btn, { w = plan.w, h = plan.h, timeSize = plan.time, countSize = plan.count, buff = plan.buff,
            font = PA.FONT, over = true, swipe = opts.swipe })

        -- The texts stand two levels over the sweep, as Style.OverSweep has them.

        parts.over:SetFrameLevel(parts.cd:GetFrameLevel() + 2)
        parts.shell, parts.cure = GA.NewShell(btn, plan.buff), cure
        made[btn] = parts
        GA.Font(parts.time, plan.time)
        GA.Font(parts.count, plan.count)
        btn:SetIcon(parts.icon)
        btn:SetDurationCooldown(parts.cd)
        btn:SetDurationText(parts.time, { textFormatter = GA.TimeFormat(opts.timer) })
        btn:SetApplicationCount(parts.count)
        border(btn, parts, classLook())
        parts.api = { icon = parts.icon, shade = parts.shade, cooldown = parts.cd, duration = parts.time, count = parts.count,
            border = parts.shell, edge = parts.edge, halo = parts.halo, over = parts.over }
        ns.GroupHeader.AuraIcons.Take(c, btn, parts.api)
    end

    -- Another scale, style or class (AuraIcons.Refresh).

    function c.Reborder()
        local look = classLook()
        for btn, parts in pairs(made) do
            border(btn, parts, look)
            parts.api.halo = parts.halo
        end
    end

    local D = AnchorUtil.FlowDirection
    local corner = (opts.down and "TOP" or "BOTTOM") .. (opts.grow == "left" and "RIGHT" or "LEFT")
    c:SetFlowLayoutAnchorPoint(corner)
    c:SetFlowLayoutGrowthDirection(opts.grow == "left" and D.Left or D.Right, opts.down and D.Down or D.Up)
    local gap = opts.which and opts.gap or plan.gap
    c.dluiKind, c.dluiGroups = plan.kind, {}
    for _, g in ipairs(plan.groups) do
        c.dluiGroups[g.key] = true
        c:AddAuraGroup(g.key, g.filter, { maxFrameCount = opts.count, heals = g.heals, layout = { layoutIndex = g.index, elementWidth = plan.w,
            elementHeight = plan.h, elementSpacing = gap, lineSpacing = plan.line }, initializeFrame = function(btn) build(btn, g.cure) end })
    end
    local w, h = opts.count * plan.w + (opts.count - 1) * gap, plan.h
    holder:SetSize(w, h)
    c:SetPoint(corner, holder, corner, 0, 0)
    c:SetSize(w, h)
    holder.container, list[#list + 1] = c, c
    function holder.SetUnit(u) c:SetUnit(u) end
    return holder
end

-- A container of plain frames for one of a member's auras (GroupHeader's dispel cue).
function UP.MemberBox(parent, auras, list)
    local c = container(parent, { auras = auras, eager = true })
    list[#list + 1] = c
    return c
end

-- The fixture's auras changed: every container in list shows them.
function UP.Reread(list)
    for _, c in ipairs(list) do reread(c) end
end

-- == Aura rows ==

-- A preview's own aura set for Player.New's auras, for the unit description D: the live rows' set and calls on plain
-- frames, its looks those of the class classOf gives. beside: the list the preview's window measures with its frame
-- (Player.New's beside). friend(): whether the unit is one you cannot attack.
function UP.Auras(D, classOf, beside, friend)
    local function auras(harmful) return UP.Carried(harmful and UP.DEBUFFS or UP.BUFFS) end
    local function foe() return D.auraRules ~= nil and not friend() end
    local api = PA.Sample(D.unit, D.auraRules, {
        classOf = classOf,
        friend = friend,
        make = function(frame)
            local c = container(frame:GetParent(), { auras = auras, foe = foe() })
            beside[#beside + 1] = c
            return c
        end,
    })
    local apply, head, stamp = api.Apply, api.Head, WPv.ClassStamp()

    -- Placed again at every layout, since a setting of the rows' own may be what changed.

    function api.Head(h)
        head(h)
        return true
    end
    function api.Apply(frame, st)
        apply(frame, st)
        if stamp ~= WPv.ClassStamp() then
            stamp = WPv.ClassStamp()
            api.Repaint()
        end
        for _, kind in ipairs({ "debuff", "buff" }) do
            local c = api.Set()[kind]
            if c then
                ns.Layers.Set(c, frame, st["auras." .. kind .. "Layer"], frame:GetFrameLevel() + 1 + Player.BODY_RISE, kind, true)
                side(c, foe())
                fill(c)
            end
        end
    end
    return api
end

-- == Combo points ==

UP.POINTS = 3

-- The live player frame's scale over the live row's: the row is the Target's, at the Target's scale.
local function ratio()
    local PieceScale, Key = Daylight.Mover.PieceScale, Layout.MoverKey
    return (PieceScale(Key(Player.KEY)) or 1) / (PieceScale(Key(Player.Target.key)) or 1)
end

-- The row beside preview instance I of the frame at ("target" or "player"), as its guest (Player
-- I.SetGuest). always: it shows with combo points off, attached elsewhere or on a class without them too,
-- dimmed while they are off. beside, friend: as in UP.Auras.
function UP.Combo(I, at, classOf, form, beside, friend, always)
    local G = { made = {} }
    local DC = Daylight.Combo
    I.points = G

    -- Three facts of the live row: whether combo points are on, whether the row is laid on this frame, where
    -- it keeps its room, and whether it shows there. The player frame takes it only while PenUltimate UI's
    -- Target is on (Combo.Wanted). A druid's is laid in every form and shows in cat form. None shows on a target you
    -- cannot attack.

    local function live()
        local class = classOf("player")
        local on = ns.IsOn("combo.enabled") and DC.Enabled()
        local laid = on and (class == "ROGUE" or class == "DRUID") and (at == "target" or ns.ModuleOn("target")) and DC.Place() == at
        return on, laid, laid and (class ~= "DRUID" or form() == "cat") and not friend()
    end

    local function lay(head, foot)
        local f = I.Frame()
        if not f then return end
        local on, laid, up = live()
        local shown = up or always == true
        G.laid = false
        if (laid or shown) and not G.row then
            G.row = DC.SampleRow(f.frame, UP.POINTS)
            beside[#beside + 1] = G.row
        end
        if not G.row then return end
        if laid or shown then
            local k = at == "player" and ratio() or 1
            G.row:SetScale(f.frame:GetScale() / k)
            G.seen = { math.max(head, I.RailTop()), foot, k }
            G.up, G.down = DC.SampleLayout(G.row, f.frame, at, G.seen[1] * k, foot * k, classOf("player"))
            G.laid, shown = laid and G.up ~= nil, shown and G.up ~= nil
        end
        G.row:SetShown(shown)
        if not shown then return end

        -- With the whole frame off, the preview's world is dimmed already.

        local dim = (on or not ns.ModuleOn(at)) and 1 or ns.Workspace.OFF.alpha
        G.row:SetAlpha(dim * Player.Target.Opacity("fade"))
        ns.Combo.Raise(G.row, I)
        ns.Combo.Dress(G.row, G.made, true)
    end

    I.SetGuest({
        moved = lay,
        room = function(head, foot)
            if not G.laid then return 0, 0 end
            return ns.Combo.Past(G.up, G.down, G.seen, head, foot)
        end,
        kids = function() return NONE end,
    })
    return G
end
