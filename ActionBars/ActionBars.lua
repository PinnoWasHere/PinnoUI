-- PenUltimate UI's action button border (Study 033): Daylight UI's own action bar look settings held
-- at a flat edge, black ink by default, while the switch is on. PenUltimate UI paints nothing on the buttons, so
-- proc, pressed, hover, form, cooldown, range and charge effects stay Daylight UI's. The hold
-- lives in the adapter (Daylight.ActionBars); this file picks the values and the lifecycle.
-- While held, the bar panel's fill can be held too, and a PenUltimate UI border drawn round each
-- panel Daylight UI shows.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Workspace, Controls, Render, Layout = ns.Daylight, ns.Style, ns.Workspace, ns.Controls, ns.Render, ns.Layout

local ActionBars = {}
ns.ActionBars = ActionBars

-- The named border colors: the comic look's black ink (Study 068), and flat graphite (Study 033).
ActionBars.COLORS = { ink = Style.COMIC.ink, graphite = Style.GRAPHITE }

-- The color a border choice names: ink, graphite or the player's own pick (custom). nil for "class".
local function named(choice, custom)
    if choice == "custom" then
        local v = ns.Get(custom)
        return type(v) == "table" and v or ActionBars.COLORS.ink
    end
    return ActionBars.COLORS[choice]
end

-- One reading of the switch: "off", "held", "unavailable" (no hold call) or "refused".
local state = "off"

local function near(a, b)
    for i = 1, 3 do
        if math.abs(a[i] - b[i]) > 0.5 / 255 then return false end
    end
    return true
end

-- The pigment choice for the player's class: the first color of pUI's class pair (Style.M028),
-- and whether Daylight UI's own class color is that same color, so "class" would draw it.
local function classPigment(class)
    local token = class
    if not class then _, token = UnitClass("player") end
    local pair = Style.R1Class(token)
    if not pair then return nil end
    local theirs = Daylight.ClassColor(token)
    return pair[1], theirs ~= nil and near(theirs, pair[1])
end

-- Daylight UI's panel fill, { r, g, b, a } (Bars.lua PaintBack).
ActionBars.FILL = "look.backColor"

-- The player's own panel fill as Daylight UI holds it now, or nil when unreadable.
function ActionBars.TheirFill()
    local c = Daylight.Setting("ActionBars", ActionBars.FILL)
    return type(c) == "table" and c or nil
end

-- The panel fill to hold ({ r, g, b, a }), or nil while the player has set neither its color
-- nor its opacity here. The part left unset is the player's own Daylight UI value, so this is
-- read with nothing held; while that is unreadable, a half-set fill is not held.
function ActionBars.PanelFill()
    local rgb, a = ns.Get("actionbars.panelColor"), ns.Get("actionbars.panelAlpha")
    if type(rgb) ~= "table" and type(a) ~= "number" then return nil end
    local theirs = ActionBars.TheirFill()
    if type(rgb) ~= "table" then rgb = theirs end
    if type(a) ~= "number" then a = theirs and (theirs[4] or 1) end
    if not (rgb and a) then return nil end
    return { rgb[1], rgb[2], rgb[3], a }
end

-- The color of a button's ink border, and how Daylight UI is told of it. class: the player's, asked when left out.
local function borderInk(class)
    local choice = ns.Get("actionbars.border")
    local color, mode = named(choice, "actionbars.borderCustom") or ActionBars.COLORS.ink, "custom"
    if choice == "class" then
        local pigment, same = classPigment(class)
        if pigment then
            color = pigment
            if same then mode = "class" end
        end
    end
    return color, mode
end

local function borderPx() return tonumber(ns.Get("actionbars.borderSize")) or ns.DEFAULTS.actionbars.borderSize end

-- The values to hold, one entry per Daylight UI setting path. class: as for borderInk.
function ActionBars.Values(class)
    local color, mode = borderInk(class)
    return {
        ["look.borderStyle"] = "flat",
        ["look.border"] = borderPx(),
        ["look.borderColor"] = mode,
        ["look.borderCustom"] = { color[1], color[2], color[3] },
        ["look.corners"] = "square",

        -- The bar's background panel loses its outline and shadow. Its fill is held only
        -- when the player set it here.
        ["look.backBorder"] = false,
        [ActionBars.FILL] = ActionBars.PanelFill(),
    }
end

function ActionBars.State() return state end

-- == The bars' own look (Study 071) ==

ActionBars.STYLES = { { "lean", "Leaning keys" }, { "page", "Comic page" }, { "cut", "Cut corners" }, { "plain", "Plain" } }

local function rgb(key, d)
    local v = ns.Get("actionbars." .. key)
    return type(v) == "table" and { v[1], v[2], v[3] } or d
end
local function px(key)
    return math.max(0, math.floor((tonumber(ns.Get("actionbars." .. key)) or ns.DEFAULTS.actionbars[key]) + 0.5))
end

-- Each look's shape (ActionKeys). A comic page's panels and plain buttons are square.
local SHAPE = { lean = "lean", cut = "cut", page = "box", plain = "box" }

local function tagOf(style) return style == "plain" and Style.COMIC.paper or Style.COMIC.gold end

local function styleOf() return ns.Get("actionbars.style") or ns.DEFAULTS.actionbars.style end

-- What the bars alone wear over the held look (Daylight.ActionBars.SetKeys): Daylight UI's look fields, and the look ActionKeys
-- dresses a button in. Daylight UI draws only shapes it knows, so a key names one of those and takes its art from ActionKeys. A
-- pressed key darkens and does not sink, since the client would shrink its picture as a hard box.
-- style: another than the player's, for a sample.
function ActionBars.Keys(style)
    local C = Style.COMIC
    style = style or styleOf()
    local lit = rgb("litColor", C.gold)
    local K = { shape = SHAPE[style], line = px("lineSize"), ink = px("inkSize"), lineColor = rgb("lineColor", C.white),
        inkColor = named(ns.Get("actionbars.border"), "actionbars.borderCustom") or C.ink,
        lit = lit, tag = rgb("tagColor", tagOf(style)), tagText = rgb("tagText", C.ink) }
    local over = { proc = "custom", procColor = lit, checkedBorder = true, checkedBorderMode = "custom", checkedBorderColor = lit }
    if style == "page" then
        local c = rgb("pageColor", Style.SHEET.raised)
        over.back, over.backBorder, over.backPad, over.shadow = true, false, Style.KEYS.pagePad, false
        over.backColor = { c[1], c[2], c[3], tonumber(ns.Get("actionbars.pageAlpha")) or 1 }
    elseif style == "plain" then

        -- The ink border is the line, so it lights up as the other looks' lines do. The tag starts at the button's own corner.

        local ink = borderInk()
        K.line, K.ink, K.corner = borderPx(), 0, 0
        K.lineColor, K.inkColor = { ink[1], ink[2], ink[3] }, ink
    end
    over.shape, over.border, over.borderStyle = "octagon", K.line + K.ink, "flat"
    over.borderColor, over.borderCustom = "custom", K.lineColor
    over.glowPart, over.dip = "off", false
    return over, K
end

-- The settings that change the Cooldown Manager's icons and nothing of the bars.
ActionBars.ICON_KEYS = {}
for _, key in ipairs({ "cdm", "buffColor", "tabColor", "tabText", "tabSize", "buffSweep", "raySize", "rayAlpha", "rayTime", "flashColor", "flashAlpha",
    "flashTime", "leftColor", "leftSize" }) do ActionBars.ICON_KEYS["actionbars." .. key] = true end

-- What the Cooldown Manager's icons wear (Daylight.Cooldowns.SetKeys): the shape, line, ink and tag of the keys. nil with a look of
-- square buttons, or with the switch off.
function ActionBars.CooldownKeys()
    local over, K = ActionBars.Keys()
    if K.shape == "box" or not ns.IsOn("actionbars.cdm") then return nil end
    local C, D = Style.COMIC, ns.DEFAULTS.actionbars
    local function num(key) return math.max(0, tonumber(ns.Get("actionbars." .. key)) or D[key]) end
    K.buff, K.tab, K.tabText, K.tabSize = rgb("buffColor", C.gold), rgb("tabColor", C.paper), rgb("tabText", C.ink), num("tabSize")
    K.buffSweep = ns.IsOn("actionbars.buffSweep")
    K.raySize, K.rayAlpha, K.rayTime = num("raySize"), num("rayAlpha"), num("rayTime")
    K.flash, K.flashAlpha, K.flashTime = rgb("flashColor", C.white), num("flashAlpha"), num("flashTime")
    K.left, K.leftSize = rgb("leftColor", C.gold), num("leftSize")
    return { shape = over.shape, border = over.border, borderStyle = over.borderStyle, borderColor = over.borderColor,
        borderCustom = over.borderCustom, glowPart = over.glowPart }, K
end

-- A comic page's frame is its own, whatever the panel border's switch says.
local function paged(style) return (style or styleOf()) == "page" end

-- == The panel border ==

-- One PenUltimate UI border per Daylight UI bar panel: a plain frame of ours, the panel's child,
-- on all its points. The client carries it through the panel's show, hide, move, resize and
-- fade, and Daylight UI's grouping hides the panels it folds into another. It is painted
-- again after each Daylight UI paint of its panel and on its own size change.
local borders = {}
local paintPanel

-- "off", "on", or "unavailable" (no panels or no hook to follow them).
local borderState = "off"

function ActionBars.BorderState() return borderState end
function ActionBars.Borders() return borders end

local function borderOn(style) return paged(style) or ns.IsOn("actionbars.panelBorder") end
local function borderWanted() return state == "held" and borderOn() end

-- The border's values: color { r, g, b }, alpha 0-1 and size in px, and a page's line outside it and flat shadow.
-- class: as for Values, style: as for Keys.
function ActionBars.PanelBorder(class, style)
    if paged(style) then
        local C = Style.COMIC
        return { color = named(ns.Get("actionbars.border"), "actionbars.borderCustom") or C.ink, alpha = 1, size = px("inkSize") + Style.KEYS.pageInk,
            keyline = { color = rgb("lineColor", C.white), alpha = 1, size = px("lineSize") },
            shadow = { color = C.drop.color, alpha = C.drop.alpha, sigma = 0, x = C.drop.x, y = -C.drop.y } }
    end
    local choice = ns.Get("actionbars.panelBorderColor")
    local c = named(choice, "actionbars.panelBorderCustom") or ActionBars.COLORS.ink
    if choice == "class" then
        local token = class
        if not class then _, token = UnitClass("player") end
        local pair = Style.MaterialPair("class", token)
        if pair then c = pair[1] end
    end
    return {
        color = { c[1], c[2], c[3] },
        alpha = tonumber(ns.Get("actionbars.panelBorderAlpha")) or 0,
        size = tonumber(ns.Get("actionbars.panelBorderSize")) or 0,
    }
end

local function newBorder(panel)
    local f = CreateFrame("Frame", nil, panel)
    f:SetAllPoints(panel)
    f:EnableMouse(false)
    Render.Housing(f, { id = "actionbars.panel" })
    return f
end

local function makeBorder(panel)
    local f = newBorder(panel)
    f:SetScript("OnSizeChanged", function(self) paintPanel(self:GetParent()) end)
    borders[panel] = f
    return f
end

-- Border f drawn, or put away.
local function drawBorder(f, on, token, style)
    f:SetShown(on)
    if not on then return Render.HousingAway(f.housing) end
    local v = ActionBars.PanelBorder(token, style)
    Render.HousingPaint(f.housing, { cut = 0, border = { color = v.color, alpha = v.alpha, size = v.size, keyline = v.keyline }, shadow = v.shadow })
end

function paintPanel(panel)
    local on = borderWanted()
    local f = borders[panel] or on and makeBorder(panel)
    if f then drawBorder(f, on) end
end

-- The border on a preview's panel, as on a live one while the look is held. It is never among the live ones.
local samples = setmetatable({}, { __mode = "k" })
function ActionBars.PaintSample(panel, token, style)
    samples[panel] = samples[panel] or newBorder(panel)
    drawBorder(samples[panel], borderOn(style), token, style)
end

-- Paints or puts away every border, and follows Daylight UI's panel paints while one is on.
function ActionBars.PaintBorders()
    for panel in pairs(borders) do paintPanel(panel) end
    if not borderWanted() then
        Daylight.ActionBars.OnPanel(nil)
        borderState = "off"
        return
    end
    local list = Daylight.ActionBars.Panels()
    if not (list and Daylight.ActionBars.OnPanel(paintPanel)) then
        borderState = "unavailable"
        return
    end
    for _, panel in pairs(list) do paintPanel(panel) end
    borderState = "on"
end

-- Daylight UI repaints a bar's panel when the bar takes a scale of its own, and leaves its buttons' borders and icons
-- rounded for the old one. While the look is held they are dressed again, that bar's alone, once a change.
local following
local function follow(on)
    if not on then
        Layout.Unwatch(following)
        following = nil
        return
    end
    if following then return end
    local last = Daylight.ActionBars.Scales()
    following = Layout.Watch(nil, function()
        local now = Daylight.ActionBars.Scales()
        for key, scale in pairs(now) do
            if last[key] ~= scale then
                C_Timer.After(0, function() Daylight.AfterCombat(function() Daylight.ActionBars.Restyle(key) end, "bars:" .. key) end)
            end
        end
        last = now
    end)
end

-- Holds the look while PenUltimate UI and the switch are on; gives the player's values back
-- otherwise. A missing or refused hold writes nothing and the switch reads off again.
local function hold()
    local on = ns.IsOn("enabled") and ns.IsOn("actionbars.enabled")
    if not on then
        Daylight.ActionBars.Release()
        state = Daylight.ActionBars.Available() and "off" or "unavailable"
        return
    end
    if not Daylight.ActionBars.Available() then
        state = "unavailable"
        return
    end

    -- Released first, so the fill reads the player's own value.

    if Daylight.ActionBars.Rehold(ActionBars.Values) then
        state = "held"
        return
    end
    Daylight.SetOwn("actionbars.enabled", false)
    state = "refused"
end

-- Whether two looks (Keys, CooldownKeys) are the same.
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

ActionBars.Same = same

-- The Cooldown Manager's look goes on and off with the hold, and its icons are laid out again only for a change. All that a change of
-- one of ICON_KEYS needs.
local icons = nil
function ActionBars.ApplyIcons()
    local over, K
    if state == "held" then over, K = ActionBars.CooldownKeys() end
    local now = over and { over, K } or nil
    if same(now, icons) then return end
    if Daylight.Cooldowns.SetKeys(over, K) then icons = now end
end

-- The bars' own look goes on and off with the hold, and the icons' with it.
local function wear()
    if state == "held" then Daylight.ActionBars.SetKeys(ActionBars.Keys()) else Daylight.ActionBars.SetKeys(nil) end
    ActionBars.ApplyIcons()
end

function ActionBars.Apply()
    hold()
    follow(state == "held")
    wear()
    ActionBars.PaintBorders()
end

-- The player changed a held row in Daylight UI, so the hold is already released and theirs
-- stands. The switch reads off until the player turns it on again.
Daylight.ActionBars.OnYield(function()
    Daylight.SetOwn("actionbars.enabled", false)
    state = "off"
    follow(false)
    wear()
    ActionBars.PaintBorders()
    if Workspace.Refresh then Workspace.Refresh() end
end)

-- == Settings workspace ==

local function noHold() return not Daylight.ActionBars.Available() end

local function checkDesc()
    if state == "refused" then
        return "Daylight UI refused: another plugin already holds an action bar border setting."
    end
    return "The comic look on Daylight UI's action buttons. "
        .. "Changing the border in Daylight UI's own settings, or turning this off, gives your values back."
end

local BORDER_COLORS = function()
    return { { "ink", "Black ink" }, { "graphite", "Graphite" }, { "class", "Class color" }, { "custom", "Custom" } }
end

local B = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = function() Workspace.Refresh() end, set = function() end, defaults = {} })

-- One of PenUltimate UI's own action bar settings: get, set, and its reset mark back to the
-- shipped default (nil for the fill: the player's own Daylight UI value).
local function own(key)
    local path = "actionbars." .. key
    local function set(v)
        Daylight.SetOwn(path, v)
        Workspace.Changed(path, Workspace.Refresh)
    end
    local function get() return ns.Get(path) end
    return get, set, Workspace.OwnReset(ns.DEFAULTS.actionbars[key], get, set), Workspace.OwnKeep(path, function() Workspace.Refresh() end)
end

local function noPanels() return noHold() or not Daylight.ActionBars.PanelsAvailable() end
local function borderOff() return noPanels() or not ns.IsOn("actionbars.panelBorder") end

local function noPanelsReason()
    if noHold() then return "Daylight UI does not offer the hold this needs." end
    return "Daylight UI's bar panels cannot be found, so PenUltimate UI cannot draw round them."
end

-- Unset here, the fill controls show the player's own Daylight UI fill.
local function fillColor(parent)
    local get, set, reset, keep = own("panelColor")
    return Controls.Swatch(parent, { label = "Panel fill color",
        get = function() local c = get() or ActionBars.TheirFill() or Style.SWATCH_FALLBACK; return { c[1], c[2], c[3] } end,
        set = function(v) set({ v[1], v[2], v[3] }) end,
        disabled = noHold, reason = noPanelsReason, keep = keep, reset = reset })
end

local function fillOpacity(parent)
    local get, set, reset, keep = own("panelAlpha")
    return Controls.Slider(parent, { label = "Panel fill opacity", min = 0, max = 100, step = 5, unit = "%",
        get = function()
            local theirs = ActionBars.TheirFill()
            return (get() or theirs and theirs[4] or 1) * 100
        end,
        set = function(v) set(v / 100) end,
        disabled = noHold, reason = noPanelsReason, keep = keep, reset = reset })
end

local function borderCheck(parent)
    local get, set, reset = own("panelBorder")
    return Controls.Check(parent, { label = "PenUltimate UI panel border",
        desc = "A border round each bar panel Daylight UI draws (its Bar background). It shows while the action bar border is on.",
        get = function() return get() == true end, set = function(v) set(v == true) end,
        disabled = noPanels, reason = noPanelsReason, reset = reset })
end

local function borderColor(parent)
    local get, set, reset = own("panelBorderColor")
    return Controls.Dropdown(parent, { label = "Panel border color", choices = BORDER_COLORS, get = get, set = set,
        disabled = borderOff, reason = noPanelsReason, reset = reset })
end

local function borderCustom(parent)
    local get, set, reset, keep = own("panelBorderCustom")
    return Controls.Swatch(parent, { label = "Custom panel border color",
        get = function() local c = get() or ActionBars.COLORS.ink; return { c[1], c[2], c[3] } end,
        set = function(v) set({ v[1], v[2], v[3] }) end,
        disabled = function() return borderOff() or ns.Get("actionbars.panelBorderColor") ~= "custom" end,
        keep = keep, reset = reset })
end

local function borderOpacity(parent)
    local get, set, reset, keep = own("panelBorderAlpha")
    return Controls.Slider(parent, { label = "Panel border opacity", min = 0, max = 100, step = 5, unit = "%",
        get = function() return (get() or 0) * 100 end, set = function(v) set(v / 100) end,
        disabled = borderOff, reason = noPanelsReason, keep = keep, reset = reset })
end

local function borderSize(parent)
    local get, set, reset, keep = own("panelBorderSize")
    return Controls.Slider(parent, { label = "Panel border thickness (px)", min = 0, max = 10, step = 0.25,
        get = function() return get() or 0 end, set = set,
        disabled = borderOff, reason = noPanelsReason, keep = keep, reset = reset })
end

local function noHoldReason() return "Daylight UI does not offer the hold this needs." end

local function buttonColor(parent)
    local get, set, reset = own("border")
    return Controls.Dropdown(parent, { label = "Border color", choices = BORDER_COLORS, get = get, set = set,
        disabled = noHold, reason = noHoldReason, reset = reset })
end

local function buttonCustom(parent)
    local get, set, reset, keep = own("borderCustom")
    return Controls.Swatch(parent, { label = "Custom border color",
        get = function() local c = get() or ActionBars.COLORS.ink; return { c[1], c[2], c[3] } end,
        set = function(v) set({ v[1], v[2], v[3] }) end,
        disabled = function() return noHold() or ns.Get("actionbars.border") ~= "custom" end,
        keep = keep, reset = reset })
end

-- A plain button wears this border, and so do Cooldown Manager icons that do not match the buttons (Daylight UI's own range: whole px, 1 to 6).
local function bordered() return styleOf() == "plain" or ActionBars.CooldownKeys() == nil end

-- The panel rows change a panel Daylight UI draws (its Bar background). A comic page has settings of its own.
function ActionBars.Panelled() return not paged() and Daylight.ActionBars.Backed() end

local function buttonSize(parent)
    local get, set, reset, keep = own("borderSize")
    return Controls.Slider(parent, { label = "Border thickness (px)", min = 1, max = 6, step = 1, get = get, set = set,
        disabled = noHold, reason = noHoldReason, keep = keep, reset = reset })
end

-- == The bars' own look ==

local function keyed(...)
    local on = {}
    for _, s in ipairs({ ... }) do on[s] = true end
    return function() return noHold() or not on[styleOf()] end
end
local function keyedReason() return noHold() and noHoldReason() or "The button look picked above does not draw this." end

local function styleRow(parent)
    local get, set, reset = own("style")
    return Controls.Dropdown(parent, { label = "Button look", choices = function() return ActionBars.STYLES end, get = get, set = set,
        disabled = noHold, reason = noHoldReason, reset = reset })
end

local function keyColor(label, key, off, fallback)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = label,
            get = function() local c = get() or fallback(); return { c[1], c[2], c[3] } end,
            set = function(v) set({ v[1], v[2], v[3] }) end, disabled = off, reason = keyedReason, keep = keep, reset = reset })
    end
end

local function keySize(label, key, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = 0, max = 6, step = 1, get = get, set = set,
            disabled = off, reason = keyedReason, keep = keep, reset = reset })
    end
end

local SHAPED, FRAMED, PAGED = keyed("lean", "cut"), keyed("lean", "cut", "page"), keyed("page")
local function white() return Style.COMIC.white end
local function gold() return Style.COMIC.gold end

local function pageOpacity(parent)
    local get, set, reset, keep = own("pageAlpha")
    return Controls.Slider(parent, { label = "Page opacity", min = 0, max = 100, step = 5, unit = "%",
        get = function() return get() * 100 end, set = function(v) set(v / 100) end,
        disabled = PAGED, reason = keyedReason, keep = keep, reset = reset })
end

-- == The Cooldown Manager's icons ==

local function noIcons() return SHAPED() or not Daylight.Cooldowns.Available() end
local function iconsOff() return noIcons() or not ns.IsOn("actionbars.cdm") end
local function iconsReason()
    if SHAPED() then return keyedReason() end
    if noIcons() then return "Daylight UI's Cooldown Manager icons cannot be found." end
    return "The Cooldown Manager's icons are not in this look. Its switch is above."
end

local function iconCheck(label, desc, key, off)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc, get = function() return get() == true end, set = function(v) set(v == true) end,
            disabled = off, reason = iconsReason, reset = reset })
    end
end

local function iconColor(label, key)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = label, get = function() local c = get(); return { c[1], c[2], c[3] } end,
            set = function(v) set({ v[1], v[2], v[3] }) end, disabled = iconsOff, reason = iconsReason, keep = keep, reset = reset })
    end
end

-- by: how many of the slider's units one of the setting's is.
local function iconSlider(label, key, max, step, unit, by)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = 0, max = max, step = step, unit = unit,
            get = function() return get() * (by or 1) end, set = function(v) set(v / (by or 1)) end,
            disabled = iconsOff, reason = iconsReason, keep = keep, reset = reset })
    end
end

-- The page's switch, in its header.
function ActionBars.Switch(parent)
    return Controls.Check(parent, { label = "PenUltimate UI action bar border", desc = checkDesc,
        get = function() return ns.IsOn("actionbars.enabled") end,
        set = function(v) Daylight.SetOwn("actionbars.enabled", v == true); Workspace.Refresh() end,
        disabled = noHold,
        reason = function() return "Daylight UI does not offer the hold this needs." end,
        reset = Workspace.DaylightReset("PenUltimateUI", "actionbars.enabled") })
end

-- The Action bars page (Workspace.lua).
ActionBars.Rows = B.rows({
    "Buttons",
    { styleRow, keyColor("Line color", "lineColor", FRAMED, white), keySize("Line thickness (px)", "lineSize", FRAMED) },
    { keySize("Dark edge inside the line (px)", "inkSize", FRAMED), keyColor("Lit line color", "litColor", noHold, gold) },
    { keyColor("Key tag color", "tagColor", noHold, function() return tagOf(styleOf()) end), keyColor("Key text color", "tagText", noHold, function() return Style.COMIC.ink end) },
    { keyColor("Page color", "pageColor", PAGED, function() return Style.SHEET.raised end), pageOpacity },
    "Cooldown Manager icons",
    { iconCheck("Match the buttons", "Daylight UI's Cooldown Manager icons take the shape, line, ink and key tag picked above.", "cdm", noIcons),
        iconColor("Line color while a buff runs", "buffColor") },
    { iconColor("Time tab color", "tabColor"), iconColor("Time tab text color", "tabText"), iconSlider("Time tab height", "tabSize", 100, 1, "%", 100) },
    { iconCheck("Sweep over a running buff", "The dark sweep also shows while a buff runs. Its time is on the tab.", "buffSweep", iconsOff) },
    { iconSlider("Ray size", "raySize", 200, 5, "%", 100), iconSlider("Ray opacity", "rayAlpha", 100, 5, "%", 100),
        iconSlider("Ray pulse (ms)", "rayTime", 2000, 50) },
    { iconColor("Ready flash color", "flashColor"), iconSlider("Ready flash opacity", "flashAlpha", 100, 5, "%", 100),
        iconSlider("Ready flash time (ms)", "flashTime", 1000, 25) },
    { iconColor("Time left line color", "leftColor"), iconSlider("Time left line thickness (px)", "leftSize", 10, 1) },
    "Action button border",
    { buttonColor, buttonCustom, Workspace.ShownWhen(bordered, buttonSize) },
    "Bar panel",
    unpack(Workspace.ShownRows(ActionBars.Panelled, {
        { fillColor, fillOpacity },
        { borderCheck, borderColor, borderCustom },
        { borderOpacity, borderSize },
    })),
})
