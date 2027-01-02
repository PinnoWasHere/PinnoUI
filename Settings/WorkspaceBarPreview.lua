-- The Action bars tab's Settings Preview (docs/tasks/p3-preview-surfaces.yaml): Daylight UI's first bar at the
-- player's settings (Daylight.ActionBars.DrawSample), in the look PenUltimate UI holds, with PenUltimate UI's panel border
-- (ActionBars.PaintSample). Its buttons are plain ones with the
-- parts of the game's action button, and stand for no action. Exact by D17: tests/Parity/test_parity_actionbars.lua.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Media, Render, ActionBars = ns.Daylight, ns.Geometry, ns.Media, ns.Render, ns.ActionBars
local WPv = ns.WorkspacePreview

local BP = {}
ns.WorkspaceBarPreview = BP

-- What each slot shows besides its icon (Media.BAR_SAMPLE): the key, a count, a macro's name, and a cooldown
-- as { seconds passed, whole }.
BP.SLOTS = {
    { key = "1" }, { key = "2" }, { key = "3", cooldown = { 5, 15 } }, { key = "4" }, { key = "5" }, { key = "6", cooldown = { 20, 25 } },
    { key = "7" }, { key = "8", name = "Pull" }, { key = "9" }, { key = "0" }, { key = "-", count = "5" }, { key = "=", count = "20" },
}

-- The Cooldown Manager's icons under the bar, each showing one of its settings: ready, cooling down, lit up, its buff on you, a weapon's
-- poison, a keybind with a count, and a strike's time running out. icon is its place in Media.BAR_SAMPLE.
BP.ICONS = {
    { icon = 8, ready = true }, { icon = 2, cooldown = { 9, 15 } }, { icon = 3, lit = true }, { icon = 9, buff = true, cooldown = { 6, 15 } },
    { icon = 6, hand = "MH" }, { icon = 5, key = "C-A", count = "8" }, { icon = 4, left = 0.6 },
}
BP.ICON = { size = 36, gap = 12 }     -- units: Daylight UI's own size, and room for the rays

-- == A button ==
--
-- The parts of ActionButtonTemplate.xml (Blizzard_ActionBar/Mainline) that show on a button at rest, in their
-- layers. Its level leaves room under it for its shell and the bar's panel.

function BP.Button(holder, s, icon)
    local b = CreateFrame("CheckButton", nil, holder)
    b:SetSize(45, 45)
    b:EnableMouse(false)
    b:SetFrameLevel(holder:GetFrameLevel() + 4)
    b.icon = Render.Solid(b, "BACKGROUND", 0)
    b.icon:SetAllPoints(b)
    b.Name = Render.Text(b, "GameFontHighlightSmallOutline")
    b.Name:SetSize(36, 10)
    b.Name:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
    local over = CreateFrame("Frame", nil, b)
    over:SetAllPoints(b)
    over:SetFrameLevel(b:GetFrameLevel() + 20)
    b.TextOverlayContainer = over
    b.Count = Render.Text(over, "NumberFontNormal")
    b.Count:SetJustifyH("RIGHT")
    b.Count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -5, 5)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetFrameLevel(b:GetFrameLevel())
    b.cooldown:SetDrawBling(false)
    b.cooldown:SetDrawEdge(false)

    -- What the game would write.

    b.icon:SetTexture(Media.BAR_SAMPLE[icon])
    b.Count:SetText(s.count or "")
    b.Name:SetText(s.name or "")
    return b
end

-- == Drawing ==

-- The bar's scale is its mover's with General's in it (core Movers.lua:231-250), and DrawSample gives it.
local stage, bar, icons = WPv.NewStage({ "actionbars.main" }, true), nil, nil
function BP.Bar() return bar end
function BP.Icons() return icons end

-- The bar and its buttons, for a click on them (WorkspaceReveal.lua).
function BP.Panel(add) if ActionBars.Panelled() then add(bar and bar.holder) end end
function BP.Buttons(add)
    for _, b in ipairs(bar and bar.buttons or {}) do add(b) end
end

function BP.IconButtons(add)
    for _, b in ipairs(icons and icons.holder:IsShown() and icons.buttons or {}) do add(b) end
end

local function texts(key)
    return function(add)
        for _, b in ipairs(bar and bar.buttons or {}) do add(b[key]) end
    end
end

-- Workspace.lua's pages show this preview too, and load first: their list is filled here.
local part = ns.WorkspaceReveal.Part
BP.PARTS = ns.Workspace.BAR_PARTS
for _, p in ipairs({
    part("actionbars", "look", "Bar panel", BP.Panel), part("actionbars", "look", "Action button border", BP.Buttons),
    part("actionbars", "look", "Cooldown Manager icons", BP.IconButtons),
    part("actionbars", "text", "Text", texts("Count")), part("actionbars", "text", "Text", texts("Name")),
}) do BP.PARTS[#BP.PARTS + 1] = p end

-- A row of slots' buttons, each made as it is first asked for.
local function row(slots) return { holder = CreateFrame("Frame", nil, stage.frame), buttons = {}, slots = slots } end
local function fill(d, upTo)
    for i = #d.buttons + 1, upTo or #d.slots do d.buttons[i] = BP.Button(d.holder, d.slots[i], d.slots[i].icon or i) end
    return d
end
local function barRow()
    bar = bar or row(BP.SLOTS)
    return bar
end
local function iconRow()
    if not icons then
        icons = row(BP.ICONS)
        icons.size, icons.gap = BP.ICON.size, BP.ICON.gap
    end
    return icons
end

local function still(d)
    for i, b in ipairs(d.buttons) do
        local cd = d.slots[i].cooldown
        if cd then
            b.cooldown:SetCooldown(GetTime() - cd[1], cd[2])
            if b.cooldown.Pause then b.cooldown:Pause() end
        end
    end
end

local function part(d)
    local w, h = Geometry.SizePx(d.holder)
    return { frame = d.holder, w = w, h = h }
end

-- The icons, in the looks that have them. A change of the ready flash plays it once. held: a slider is held, which draws them only for
-- a change of theirs.
local function drawIcons(values, token, held)
    local over, K = ActionBars.CooldownKeys()
    if not over then
        if icons then icons.holder:Hide() end
        return nil
    end
    fill(iconRow())
    if held and icons.holder:IsShown() and ActionBars.Same(icons.look, { over, K }) then return part(icons) end
    icons.holder:Show()
    icons.look = { over, K }
    if not Daylight.Cooldowns.DrawSample(icons, values, token, over, K) then
        icons.holder:Hide()
        return nil
    end
    still(icons)
    local flash = table.concat({ K.flash[1], K.flash[2], K.flash[3], K.flashAlpha, K.flashTime }, " ")
    if icons.flash and icons.flash ~= flash then
        for i, s in ipairs(BP.ICONS) do if s.ready then ns.CooldownKeys.Flash(icons.buttons[i]) end end
    end
    icons.flash = flash
    return part(icons)
end

-- While the look is held it is Daylight UI's own already; off, the values the switch would hold.
local function looks()
    local token = WPv.OwnClass()
    return ActionBars.State() ~= "held" and ActionBars.Values(token) or nil, token
end

local function lay()
    local held = ns.Workspace.HeldKey()
    local drawnBar = bar ~= nil and ActionBars.ICON_KEYS[held] == true
    fill(barRow())
    local values, token = looks()
    if not drawnBar then
        local panel, drawn = Daylight.ActionBars.DrawSample(bar, values, token, ActionBars.Keys())
        if not drawn then return false end
        if panel then ActionBars.PaintSample(panel, token) end
        still(bar)
    end
    return stage.Stack({ part(bar), drawIcons(values, token, held ~= nil) }, WPv.APART)
end

-- Makes and dresses the next button, before the first draw (Workspace.lua, tab.build). False with none left. The draw keeps what
-- was dressed since the last change.
local dressedAt
local function undress()
    if bar then bar.dressed = nil end
    if icons then icons.dressed = nil end
end
local function dressNext(d, draw)
    d.dressed = d.dressed or {}
    local i = #d.dressed + 1
    if not d.slots[i] then return false end
    fill(d, i)
    d.only = i
    local ok = draw(d)
    d.only, d.dressed[i] = nil, ok and true or nil
    return ok == true
end

function BP.Build(world)
    if not Daylight.ActionBars.SampleAvailable() then return false end
    stage.Show(world)
    return stage.At(function()
        local values, token = looks()
        local over, K = ActionBars.CooldownKeys()
        if dressedAt ~= ns.Workspace.NewsAt() then
            dressedAt = ns.Workspace.NewsAt()
            undress()
        end
        if dressNext(barRow(), function(d)
            local _, drawn = Daylight.ActionBars.DrawSample(d, values, token, ActionBars.Keys())
            return drawn
        end) then return true end
        return over ~= nil and dressNext(iconRow(), function(d) return Daylight.Cooldowns.DrawSample(d, values, token, over, K) end)
    end)
end

function BP.Draw(frame)
    if not Daylight.ActionBars.SampleAvailable() then return end
    if dressedAt ~= ns.Workspace.NewsAt() then undress() end
    stage.Draw(frame, lay)
    undress()
end
