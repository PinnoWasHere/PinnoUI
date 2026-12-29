-- /dui test's samples of the Target, Focus, Pet, Target of target, Focus target and PvP frames (docs/tasks/test-samples.yaml), as Daylight UI's
-- TestMode.lua shows its own. While a frame is on and has no unit, a plain frame of the same factory stands exactly on it and
-- draws its page's preview fixture at the live settings, place and scale.
--
-- The secure button is only read: the sample hangs from it, so it follows its mover, and leaves as the button shows (a unit
-- came), as a fight starts and as the test ends. The test box's cast bar, aura and combo point checkboxes hold for it.

local _, ns = ...
if not ns.ready then return end

local Player, Layout, Daylight, WPv, UP = ns.Player, ns.Layout, ns.Daylight, ns.WorkspacePreview, ns.WorkspaceUnitParts

local US = {}
ns.UnitSamples = US

-- What a page's fixture shows in one section alone, always here: Daylight UI's samples show it.
local ALWAYS = {
    target = { icons = { marker = 8 }, signals = { dots = ns.WorkspaceSignals.SAMPLE.DOTS, kill = true },
        UnitDetailedThreatSituation = function() return true, 3, 100, 100, 5000 end },
    focus = { icons = { marker = 4, leader = true, pvp = true, faction = "Alliance" } },
    arena = { icons = { marker = 8, pvp = true, faction = "Horde" } },
    arena2 = { icons = { pvp = true, faction = "Horde" } },
}

-- By store id: inst (the live instance), shown() (its checkbox), movers (its own and its parts'), and once first shown host
-- (the plain frame that holds the sample), sample (its instance) and on (showing now). failed: it raised in this test.
local units = {}
local testing, ticker, watch, queued, ticked = false, nil, nil, false, nil

-- The sample of frame key, or nil while it does not show.
function US.Sample(key)
    local u = units[key]
    return u and u.on and u.sample or nil
end

-- == The sample ==

-- Puts frame where mover key is, which has no handle while its frame has no unit: its saved spot, else home.
local function stand(key, frame, home)
    local x, y = Daylight.Mover.Saved(Layout.MoverKey(key))
    if not x then x, y = home.x, home.y end
    local s = Layout.Scale(frame)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
end

local function make(u)
    local inst, D, bound = u.inst, u.inst.description, u.bound
    local fixture = WPv.Bind(WPv.Copy(u.fixture), { class = bound.class, type = bound.type, other = bound.other, hp = bound.hp, fixed = true })
    for k, v in pairs(ALWAYS[inst.key] or {}) do fixture[k] = v end
    local host, beside = CreateFrame("Frame", nil, UIParent), {}
    host:SetSize(1, 1)

    -- The target is an NPC, whose class is its art's.

    local function classOf(unit) return unit == D.unit and fixture.portraitClass or WPv.OwnClass() end
    local function friend() return false end
    u.host = host
    u.sample = Player.New({ key = inst.key .. ".test", unit = D.unit, description = D, store = function() return (inst.Settings()) end,
        fixture = fixture, sample = true, events = false, sealed = true, shows = inst.key, stand = stand,
        partScale = function(key) return Layout.MoverScale(key) / host:GetScale() end,
        scales = function()
            local out = ""
            for _, key in ipairs(u.movers) do out = out .. Layout.MoverScale(key) .. ":" end
            return out
        end,
        auras = inst.opts.auras and UP.Auras(D, classOf, beside, friend) or nil })
    if inst == Player.Target then UP.Combo(u.sample, D.unit, classOf, function() return "cat" end, beside, friend) end
end

-- Hides what of the sample the test box has unticked: the cast bar, the aura rows and the combo points.
local function trim(u)
    local S = u.sample
    if S.cast and S.cast.holder then
        if ticked.cast[u.inst.key] then S.Shown() else S.cast.holder:Hide() end
    end
    local rows = not ticked.auras and S.AuraSet() or {}
    for _, kind in ipairs({ "debuff", "buff" }) do
        if rows[kind] then rows[kind]:SetAlpha(0) end
    end
    if S.points and S.points.row and not ticked.combo then S.points.row:Hide() end
    if u.inst == Player.Target then ns.Combo.Sampled(ticked.combo) end
end

local function draw(u)
    local live = u.inst.Frame().frame
    if not u.sample then make(u) end
    local host, S = u.host, u.sample
    host:SetScale(Layout.Scale(live))
    host:SetFrameStrata(live:GetFrameStrata())
    host:SetFrameLevel(math.max(0, live:GetFrameLevel() - 1))
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", live, "TOPLEFT", 0, 0)
    host:Show()
    if S.Running() then
        if u.stamp ~= WPv.ClassStamp() then S.Colors() end
        S.Layout()
    else
        local frame = S.Build(host).frame
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
        S.Start(host)
    end
    u.stamp = WPv.ClassStamp()
    trim(u)
end

-- == When ==

local function wanted(u)
    if not testing or u.failed or InCombatLockdown() or not (u.inst.StoodIn() and u.inst.Running()) then return false end
    return u.shown() and not u.inst.Frame().frame:IsShown()
end

local function away(u)
    if not u.on then return end
    u.on = false
    u.host:Hide()
    if u.sample then Daylight.Run(u.sample.Stop) end
    if u.inst == Player.Target then ns.Combo.Sampled(u.inst.Frame().frame:IsShown()) end
end

local function readTicks()
    local t = { auras = Daylight.TestPartShown("auras"), combo = Daylight.TestPartShown("combo"), cast = {} }
    for key, u in pairs(units) do
        if u.castMover then t.cast[key] = Daylight.TestPartShown(Layout.MoverKey(u.castMover)) end
    end
    return t
end

local later, sync

local function hook(u)
    if u.hooked then return end
    u.hooked = true
    local frame = u.inst.Frame().frame
    frame:HookScript("OnShow", function() away(u) end)
    frame:HookScript("OnHide", function() if testing then sync(true) end end)
end

-- Shows, draws again or takes away each sample, as things are now. keep: one already up is not drawn again, unless a checkbox
-- of its parts changed.
function sync(keep)
    if testing then
        local now = readTicks()
        if not Layout.Same(now, ticked) then ticked, keep = now, false end
    end
    local any = false
    for _, u in pairs(units) do
        if not wanted(u) then
            away(u)
        elseif not (u.on and keep) then
            hook(u)
            u.on = true
            if not Daylight.Run(draw, u) then
                u.failed = true
                away(u)
            end
        end
        any = any or u.on == true
    end
    if any and not watch then
        local keys = {}
        for _, u in pairs(units) do
            for _, key in ipairs(u.movers) do keys[#keys + 1] = key end
        end
        watch = Layout.Watch(keys, later)
    elseif watch and not any then
        Layout.Unwatch(watch)
        watch = nil
    end
end

-- Draws the samples again on the next frame, once however much changed till then.
function later()
    if queued or not watch then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        sync()
    end)
end

ns.me.On("TestModeChanged", function(on)
    testing = not (issecretvalue and issecretvalue(on)) and on == true
    for _, u in pairs(units) do u.failed = nil end
    if ticker then
        ticker:Cancel()
        ticker = nil
    end

    -- Daylight UI tells its plugins of the mode alone, so the checkboxes and a frame switched on are asked for.

    if testing then ticker = C_Timer.NewTicker(0.2, function() sync(true) end) end
    sync()
end)
ns.me.On("SettingChanged", function() later() end)
ns.me.On("StyleChanged", function()
    if watch then WPv.Reclass() end
    later()
end)
WPv.OnEdited(later)

-- Live instance inst's preview fixture, as its page makes it, and what the page bound it with (WorkspacePreview.Bind). lead: the
-- instance whose checkbox and movers it shares, given before it.
function US.Fixture(inst, fixture, bound, lead)
    if lead then
        local with = units[lead.key]
        if with then units[inst.key] = { inst = inst, fixture = fixture, bound = bound, movers = with.movers, shown = with.shown } end
        return
    end
    local D, key = inst.description, inst.key
    local u = { inst = inst, fixture = fixture, bound = bound, movers = { key, D.powerMover } }
    if D.draws.cast ~= false then
        u.castMover = D.castMover
        u.movers[#u.movers + 1] = D.castMover
    end
    if inst == Player.Target then u.movers[#u.movers + 1] = ns.TargetSignals.MOVER end
    u.shown = Daylight.RegisterTestPart(key, D.label, function() return inst.StoodIn() and inst.Running() end)
    if u.shown then units[key] = u end
end
