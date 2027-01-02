-- The Totems page's Settings Preview (docs/tasks/totems-preview.yaml): a totem of each element on timers of the preview's own,
-- dressed as Daylight UI dresses the game's (Daylight.Totems.DrawSample), in PenUltimate UI's look by its live code
-- (Totems.PaintSample). No totem is read. Exact by D17: tests/Parity/test_parity_totems.lua.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Media, Render, Style = ns.Daylight, ns.Geometry, ns.Media, ns.Render, ns.Style

local TP = {}
ns.WorkspaceTotemsPreview = TP

-- The game's slots in the order it shows a shaman's (Constants.lua SHAMAN_TOTEM_PRIORITIES), with the seconds left of all.
TP.SLOTS = { { slot = 2, left = 95, dur = 120 }, { slot = 1, left = 41, dur = 55 }, { slot = 3, left = 27, dur = 60 }, { slot = 4, left = 72, dur = 120 } }

-- TotemButtonTemplate's sizes and TotemFrame's spacing (TotemFrame.xml).
local BUTTON, ICON, SPACING = 37, 22, -6

-- The timers' scale is their size alone: Daylight UI places them on no scale of General's.
local stage = ns.WorkspacePreview.NewStage({}, true)
local row               -- { holder, timers, pieces (Daylight UI's), houses (PenUltimate UI's) }

function TP.Row() return row end

local function timer(holder, t)
    local b = CreateFrame("Frame", nil, holder)
    b:SetSize(BUTTON, BUTTON)
    b:SetFrameLevel(holder:GetFrameLevel() + 2)
    b.slot, b.left = t.slot, t.left
    local icon = CreateFrame("Frame", nil, b)
    icon:SetSize(ICON, ICON)
    icon:SetPoint("CENTER")
    icon:SetFrameLevel(b:GetFrameLevel())
    icon.Texture = Render.Solid(icon, "BACKGROUND", 2)
    icon.Texture:SetAllPoints(icon)
    icon.Texture:SetTexture(Media.TOTEM_SAMPLE[Style.TOTEMS.elements[t.slot].key])
    local cd = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cd:SetFrameLevel(icon:GetFrameLevel())
    cd:SetHideCountdownNumbers(true)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    Render.AuraSwipe(cd, true, Style.GAME.black, 0.65)
    b.Icon, icon.Cooldown = icon, cd
    return b
end

local function lay()
    if not row then
        row = { holder = CreateFrame("Frame", nil, stage.frame), timers = {}, houses = {} }
        row.holder.spacing = SPACING
        row.holder:SetPoint("TOPLEFT", stage.frame, "TOPLEFT")
        for i, t in ipairs(TP.SLOTS) do row.timers[i] = timer(row.holder, t) end
    end
    if not Daylight.Totems.DrawSample(row, ns.WorkspacePreview.OwnClass(), ns.Totems.Apart) then return false end
    local facts = {}
    for i, t in ipairs(TP.SLOTS) do
        local p = row.pieces[i]
        facts[i] = { ring = p.ring, top = p.top, text = p.time:GetText(), left = t.left, dur = t.dur }
    end
    ns.Totems.PaintSample(row.timers, row.houses, facts)
    for i, t in ipairs(TP.SLOTS) do
        local cd = row.timers[i].Icon.Cooldown
        cd:SetCooldown(GetTime() - (t.dur - t.left), t.dur)
        if cd.Pause then cd:Pause() end
    end
    local w, h = Geometry.SizePx(row.holder)
    return math.floor(w + 0.5), math.floor(h + 0.5)
end

-- Plays how a totem goes and how a new one comes, on the first timer. Asked for again meanwhile, it plays once more after.
local PLAYS, REST = 1, 0.35         -- REST: how long its place stays empty, in s
local busy, again, ease = false, false, nil
function TP.Play()
    if not (row and row.holder:IsVisible()) then return end
    if busy then
        again = true
        return
    end
    local lasts = ns.Totems.PlaySample(row.timers[PLAYS], row.pieces[PLAYS].time:GetText(), REST)
    if lasts <= 0 then return end
    busy = true
    C_Timer.After(lasts, function()
        busy = false
        if again then
            again = false
            TP.Play()
        end
    end)
end

function TP.Draw(frame)
    if not Daylight.Totems.Available() then return end
    stage.Draw(frame, lay)
    local now = ns.Get("totems.paperEase")
    if ease and now ~= ease then TP.Play() end
    ease = now
end

-- == What a click on each part opens (WorkspaceReveal.lua) ==

local function each(region)
    return function(add)
        for i, btn in ipairs(row and row.timers or {}) do region(add, row.houses[btn], row.pieces[i], btn) end
    end
end

local function part(section, card, region) return { to = { page = "totems", section = section, row = card }, at = each(region) } end

TP.PARTS = {
    part("timers", "Size and place", function(add, _, _, btn) add(btn.Icon) end),
    part("timers", "Time left", function(add, _, p) add(p.time) end),
    part("look", "Paper tags", function(add, h) add(h.host) end),
    part("look", "Paper tags", function(add, h) add(h.paper and h.paper.tag) end),
    part("look", "Housing edge", function(add, h) add(h.frame) end),
    part("look", "Element strip", function(add, h) add(h.pigment) end),
    part("look", "Element glow", function(add, h)
        for _, side in ipairs({ "top", "bottom", "left", "right" }) do add(h.glow and h.glow[side]) end
    end),
}
