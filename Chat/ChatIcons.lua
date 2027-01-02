-- The chat's header icons on the rail look (DECISIONS D10; chat contract 4.2): Daylight UI's
-- icons leave its rows "chat" and "chatside" through public me.HideIcon (API 1.28), and PenUltimate UI
-- draws a Precision Line icon (Controls.Icon) for each one Daylight UI would show, at the right
-- end of the row, doing what Daylight UI's did through public API.ChatAction and
-- me.ChatMenuButton. The icons sit on PenUltimate UI's own frames above Daylight UI's tab strip, so
-- nothing clips them and the strip takes none of their clicks. The tabs end before them
-- (ChatIcons.Stop). An icon with no approved glyph or no public route stays Daylight UI's, and
-- so does one another plugin already hides.

local _, ns = ...
if not ns.ready then return end

local function secret(v)
    local isSecret = rawget(_G, "issecretvalue")
    return type(isSecret) == "function" and isSecret(v) == true
end

local Daylight, Controls, Layout, Geometry, Style, Render =
    ns.Daylight, ns.Controls, ns.Layout, ns.Geometry, ns.Style, ns.Render

local ChatIcons = {}
ns.ChatIcons = ChatIcons

ChatIcons.ROW = { [false] = "chat", [true] = "chatside" }

-- Daylight UI's order on each row (API.md, "Icon rows (1.28)"), used while API.Icons lists none.
ChatIcons.ORDER = {
    chat = { "whispers", "voice", "menu", "copy", "lock", "options" },
    chatside = { "copy", "lock", "options" },
}

-- The icons PenUltimate UI draws on each row. The headset (voice) has no approved glyph.
ChatIcons.OURS = {
    chat = { whispers = true, menu = true, copy = true, lock = true, options = true },
    chatside = { copy = true, lock = true, options = true },
}

local function T(key) return Daylight.Text(key) end
local function locked() return Daylight.Chat.Setting("locked") == true end

-- The chat menu's name, with the language spoken when the player knows more than one, as
-- Daylight UI names its own (DaylightUI_Chat/ChatMenu.lua:93-101).
local function menuName()
    local cf = rawget(_G, "DEFAULT_CHAT_FRAME")
    local eb = type(cf) == "table" and cf.editBox
    local count = rawget(_G, "GetNumLanguages")
    local n = 0
    if type(count) == "function" then n = count() end
    if type(eb) == "table" and type(eb.language) == "string" and not secret(n) and type(n) == "number" and n > 1 then
        return string.format(T("Chat menu (speaking %s)"), eb.language)
    end
    return T("Chat menu")
end

-- Each icon's glyph (Construct.ICON_INK), its public action and its words, Daylight UI's own
-- (DaylightUI_Chat/Box.lua:1377-1390). The menu has no action: the game's own button lies over
-- it and takes the click.
ChatIcons.ICONS = {
    whispers = { glyph = "chat", action = "whispers", tip = function()
        return T("Whispers"), T("Your whisper conversations. The number is how many have unread messages.")
    end },
    menu = { glyph = "lines", tip = function()
        return menuName(), T("Say, yell, language and emotes, from the game's own chat menu.")
    end },
    copy = { glyph = "copy", action = "copy", tip = function()
        return T("Copy chat"), T("Opens the chat's text so you can select it and copy it with Ctrl+C.")
    end },
    lock = { glyph = function() return locked() and "lock" or "unlock" end, action = "lock", tip = function()
        if locked() then
            return T("Unlock the chat"), "Drag the + or an empty part of the tab row to move it, or any tab with Shift held. "
                .. "Drag a corner to resize it."
        end
        return T("Lock the chat"), T("Keeps its spot and size so a stray drag can't move it.")
    end },
    options = { glyph = "sliders", tip = function()
        return T("Chat options"), T("Tabs, look, filters and the rest of the chat's settings.")
    end },
}

-- Whether the player's switches show icon key, as Daylight UI decides for its own
-- (DaylightUI_Chat/Box.lua:1363-1370), read through public API.GetSetting.
function ChatIcons.Wanted(key)
    local S = Daylight.Chat.Setting
    if key == "copy" then return S("copyButton") ~= false end
    if key == "whispers" then return S("whispersIn") ~= "chat" and S("whispersButton") ~= false end
    if key == "menu" then return S("menuButton") ~= false end
    if key == "voice" then return S("voiceButton") == true end
    return true
end

-- Per panel: holds (key -> hide handle), refused (key -> true: another plugin hides it, or the
-- menu button is taken), icons (key -> Controls.Icon), frame, parent, keys (drawn, in order),
-- stop (px from parent's left where the tabs end), key (the last layout).
local panes = {
    [false] = { holds = {}, refused = {}, icons = {} },
    [true] = { holds = {}, refused = {}, icons = {} },
}
local menu              -- the game's chat menu button over PenUltimate UI's menu icon
local whispers          -- ChatWhispersChanged

local function store()
    local inst = ns.ChatPanel.Instance()
    return inst and inst.store or ns.ChatPanel.DEFAULTS
end

local function colors()
    local st = store()
    local hover = st["icons.hover"] == "custom" and st["icons.hoverColor"] or Style.Accent()
    return st["icons.color"], hover
end

local function size() return store()["icons.size"] end

-- == Daylight UI's icons ==

local function refreshSoon() ns.ChatPanel.Request() end

-- Another plugin let go of an icon PenUltimate UI was refused: one more hide, at the chat's next run.
local function back(row, key)
    for side, name in pairs(ChatIcons.ROW) do
        if name == row and panes[side].refused[key] then
            panes[side].refused[key] = nil
            refreshSoon()
        end
    end
end

-- Hides each of Daylight UI's icons PenUltimate UI draws on a panel's row, once. Daylight UI prints a
-- conflict line each time it refuses, so a refused icon is asked again only when its holder
-- lets go, PenUltimate UI's chat is switched off and on, or the UI reloads. Never on a timer.
local function hold(side)
    local pane, row = panes[side], ChatIcons.ROW[side]
    for _, key in ipairs(ChatIcons.ORDER[row]) do
        local lost = side and key == "copy" and not Daylight.Chat.SideCopy()
        if ChatIcons.OURS[row][key] and not lost and not pane.holds[key] and not pane.refused[key] then
            local h = Daylight.Chat.HideIcon(row, key)
            if h then
                pane.holds[key] = h
            else
                pane.refused[key] = true
                Daylight.Chat.WatchIconsBack(back)
            end
        end
    end
end

local function releaseSide()
    local pane = panes[true]
    for key, h in pairs(pane.holds) do
        Daylight.Release(h)
        pane.holds[key] = nil
    end
end

local function unlisten()
    if whispers and ns.API.Off then ns.API.Off(whispers) end
    whispers = nil
end

local function release()
    if menu then
        Daylight.Release(menu)
        menu = nil
    end
    for _, pane in pairs(panes) do
        for key, h in pairs(pane.holds) do
            Daylight.Release(h)
            pane.holds[key] = nil
        end
        if pane.frame then pane.frame:Hide() end
        pane.keys, pane.stop, pane.key = nil, nil, nil
    end
    unlisten()
end

-- == Drawing ==

-- The unread whisper count on the whispers icon, in PenUltimate UI's unread count font, size, color
-- and opacity, at its top right as Daylight UI places its own (DaylightUI_Chat/Box.lua:1414-1418).
local function count(c, st, s)
    if not c.count then
        c.count = Render.Text(c.frame, "GameFontHighlightSmall")
        c.count:SetWordWrap(false)
    end
    local _, spec = ns.ChatPanel.TabText(st, s)
    local a = c.rect and c.rect.w or 0
    Render.Font(c.count, spec.font, spec.size)
    c.count:ClearAllPoints()
    c.count:SetPoint("BOTTOMLEFT", c.frame, "TOPRIGHT", -Geometry.Px(c.frame, math.floor(a * 0.3 + 0.5)),
        -Geometry.Px(c.frame, math.floor(a * 0.5 + 0.5)))
    local n = Daylight.Chat.WhispersUnread()
    c.count:SetText(n > 0 and tostring(n) or "")
    ns.ChatPanel.InkUnread(c.count, st, n > 0)
end

local function copySide()
    local copy = Daylight.Chat.SideCopy()
    if copy then copy() end
end

local function icon(pane, key)
    local c = pane.icons[key]
    if c then return c end
    local spec = ChatIcons.ICONS[key]
    local run = spec.action and function() Daylight.Chat.Action(spec.action) end
    if key == "copy" and pane == panes[true] then run = copySide end
    if key == "options" then run = function() ns.Shortcuts.Open(ns.Shortcuts.ICONS[pane == panes[true] and "chatside" or "chat"]) end end
    c = Controls.Icon(pane.frame, { glyph = spec.glyph, tip = spec.tip, size = size, colors = colors, run = run })

    -- Daylight UI's chat menu gives a press's bump to the icon's .icon (ChatMenu.lua:48-51).

    if key == "menu" then c.frame.icon = c.frame end
    pane.icons[key] = c
    return c
end

-- The game's chat menu button over the menu icon (public me.ChatMenuButton). Refused, the
-- menu icon goes back to Daylight UI, which keeps the button's place.
local function claimMenu(pane)
    if menu then return true end
    if pane.refused.menu or not pane.holds.menu then return false end
    menu = Daylight.Chat.MenuButton(icon(pane, "menu").frame)
    if menu then return true end
    Daylight.Release(pane.holds.menu)
    pane.holds.menu, pane.refused.menu = nil, true
    return false
end

-- The keys PenUltimate UI draws on a panel now, in Daylight UI's order, and whether Daylight UI
-- still shows any icon on that row.
local function drawnKeys(side)
    local pane, row = panes[side], ChatIcons.ROW[side]
    local listed, order, keeps = Daylight.Chat.Icons(row), {}, false
    for _, it in ipairs(listed) do
        if type(it) == "table" and type(it.key) == "string" then
            order[#order + 1] = it.key
            if it.shown == true then keeps = true end
        end
    end
    if #order == 0 then order = ChatIcons.ORDER[row] end
    local out = {}
    for _, key in ipairs(order) do
        if pane.holds[key] and ChatIcons.Wanted(key) then out[#out + 1] = key end
    end
    return out, keeps
end

-- The frame a panel's icons sit on and the band they fill, px: its rail window's rail, the icons'
-- right end pad px in from the window's right, as the tabs start pad px in from its left.
local function band(side)
    local win = ns.ChatPanel.Panel(side)
    local g = win and win.geo
    if not g then return nil end
    return win.frame, Daylight.Chat.Strip(side), win.w - g.pad, g.tab
end

-- The px between two icons at local scale s, from the spacing setting.
local function iconGap(spacing, s)
    return math.max(0, Geometry.Snap(spacing * Controls.ICON.ink / Controls.ICON.glyph * Layout.PxPerUnit() * s))
end

local function hideAll(pane)
    for _, c in pairs(pane.icons) do c.frame:Hide() end
    pane.keys, pane.stop, pane.key = {}, nil, nil
end

-- Lays out a panel's icons. may: the game's menu button may be taken or given back here (the
-- chat's executor); without it a change it needs is only reported. True when one is needed.
local function lay(side, st, may)
    local pane = panes[side]
    local need = false
    local parent, strip, right, h = band(side)
    if not parent then
        if pane.frame then pane.frame:Hide() end
        pane.keys, pane.stop = nil, nil
        return false
    end
    if not pane.frame then pane.frame = CreateFrame("Frame", nil, parent) end
    local f = pane.frame
    if f:GetParent() ~= parent then f:SetParent(parent) end
    f:ClearAllPoints()
    f:SetAllPoints(parent)

    -- Above Daylight UI's tab strip, which takes the mouse over the whole row.

    if strip then
        f:SetFrameStrata(strip:GetFrameStrata())
        f:SetFrameLevel(strip:GetFrameLevel() + 6)
    else
        f:SetFrameLevel(parent:GetFrameLevel() + 10)
    end
    f:Show()
    local keys, keeps = drawnKeys(side)
    local sizeRef, alpha, spacing = st["icons.size"] or 0, st["icons.alpha"] or 0, st["icons.spacing"] or 0
    if sizeRef <= 0 or alpha <= 0 then keys = {} end

    -- The game's chat menu button lies over PenUltimate UI's menu icon only while that icon shows;
    -- otherwise Daylight UI places it, as with its own icon switched off.

    if side == false then
        local shows = false
        for i, k in ipairs(keys) do
            if k == "menu" then
                if may then shows = claimMenu(pane) else shows, need = menu ~= nil, menu == nil end
                if not shows then table.remove(keys, i) end
                break
            end
        end
        if not shows and menu then
            if may then
                Daylight.Release(menu)
                menu = nil
            else
                need = true
            end
        end
    end

    -- An icon Daylight UI still shows stays at the row's right end: PenUltimate UI's end at the
    -- strip's clip, which stops short of it (DaylightUI_Chat/Box.lua:841).

    if keeps then
        local _, cr = ns.ChatPanel.StripSpan(side)
        local pl = Geometry.ScreenRect(parent)
        if cr and pl then right = math.min(right, math.floor(cr - pl + 0.01)) end
    end
    if #keys == 0 then
        hideAll(pane)
        return need
    end
    local s = Layout.Scale(f)
    local r, g, b = Style.Color("accent")
    local rest, hover = colors()
    local key = table.concat({ s, sizeRef, alpha, spacing, right, h, tostring(locked()), table.concat(keys, ","),
        r, g, b, rest[1], rest[2], rest[3], hover[1], hover[2], hover[3], Layout.PxPerUnit() }, "|")
    local wanted = {}
    for _, k in ipairs(keys) do wanted[k] = true end
    for k, c in pairs(pane.icons) do
        if not wanted[k] then c.frame:Hide() end
    end
    if key ~= pane.key then
        pane.key = key
        local a
        for _, k in ipairs(keys) do a = icon(pane, k):Layout(s) end
        local sp = iconGap(spacing, s)
        local x = right - (#keys * a + (#keys - 1) * sp)
        local top = math.floor((h - a) / 2 + 0.5)
        pane.stop = x - sp
        for _, k in ipairs(keys) do
            local c = pane.icons[k]
            c.frame:ClearAllPoints()
            c.frame:SetPoint("TOPLEFT", f, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, top))
            c.frame:SetAlpha(alpha)
            c.at = { x = x, y = top, w = a, h = a }
            x = x + a + sp
        end
    end
    for _, k in ipairs(keys) do pane.icons[k].frame:Show() end
    pane.keys = keys
    if pane.icons.whispers and wanted.whispers then count(pane.icons.whispers, st, s) end
    return need
end

local function listen()
    if whispers or not (ns.me and ns.me.On) then return end
    whispers = ns.me.On("ChatWhispersChanged", function()
        local c = panes[false].icons.whispers
        if c and c.frame:IsShown() then count(c, store(), Layout.Scale(c.frame)) end
    end)
end

-- == Lifecycle ==

-- Whether PenUltimate UI draws the header icons: its chat is on, on the rail look with a rail, and
-- the public icon calls are there.
function ChatIcons.Wants()
    local cp = ns.ChatPanel
    local inst = cp.Instance()
    return inst ~= nil and inst.win ~= nil and cp.Wants() and cp.Look(inst.store) == "rail" and not cp.RailBare()
        and Daylight.Chat.CanDrawIcons()
end

-- == The chat's executor calls these, and nothing else does ==

-- On (want): holds Daylight UI's icons and lays out PenUltimate UI's. Off: gives Daylight UI's back.
function ChatIcons.Sync(want)
    if not want then return release() end
    hold(false)

    -- The second panel's icons are taken only once its window is laid out, so Daylight UI's stay
    -- until PenUltimate UI's can stand in.

    if band(true) then hold(true) else releaseSide() end
    listen()
    local st = store()
    lay(false, st, true)
    lay(true, st, true)
end

-- Gives every icon back to Daylight UI. Switching PenUltimate UI's chat off is the player's own step,
-- so the next on asks again for any icon refused before.
function ChatIcons.Off()
    release()
    for _, pane in pairs(panes) do wipe(pane.refused) end
end

-- == Drawing only ==

-- Lays out the icons PenUltimate UI holds, from the chat window's follow. True when the game's menu
-- button must be taken or given back, which only the executor does.
function ChatIcons.Draw()
    if not (next(panes[false].holds) or next(panes[true].holds) or menu) then return false end
    local cp = ns.ChatPanel
    local inst = cp.Instance()
    if not (inst and cp.Look(inst.store) == "rail" and not cp.RailBare()) then
        ChatIcons.Conceal()
        return true
    end
    local st = store()
    local a = lay(false, st, false)
    local b = lay(true, st, false)

    -- The second panel's window laid out since: its icons are the executor's to take.

    local side = panes[true]
    local ready = not next(side.holds) and not next(side.refused) and band(true) ~= nil
    return a or b or ready
end

-- Hides PenUltimate UI's icons at once, with no Daylight UI call; the next layout shows them.
function ChatIcons.Conceal()
    for _, pane in pairs(panes) do
        if pane.frame then pane.frame:Hide() end
        pane.key = nil
    end
end

-- Where a panel's tabs end, px from host's left: spacing px before PenUltimate UI's first icon, or
-- nil while it draws none there.
function ChatIcons.Stop(side, host)
    local pane = panes[side == true]
    if not (pane.stop and pane.keys and #pane.keys > 0 and pane.frame and pane.frame:IsShown()) then return nil end
    local parent = pane.frame:GetParent()
    if host == parent then return pane.stop end
    local pl = Geometry.ScreenRect(parent)
    local hl = host and Geometry.ScreenRect(host)
    if not (pl and hl) then return nil end
    return math.floor(pl + pane.stop - hl + 0.01)
end

-- For window p, which PenUltimate UI only plans (ChatPanel.Shown): how many px further right Daylight UI's
-- tab strip would reach once PenUltimate UI hides its icons there, and where the tabs would end, px from the
-- window's left, before the icons PenUltimate UI would draw as lay does (nil with none). The strip ends two
-- gaps before Daylight UI's icons, which are one size, a gap apart (DaylightUI_Chat/Box.lua:841, 1401).
function ChatIcons.Planned(p)
    local cp, row, strip = ns.ChatPanel, ChatIcons.ROW[false], Daylight.Chat.Strip(false)
    local st, g, n, theirs, wider = cp.Settings(), p.geo, 0, 0, 0
    if g.look ~= "rail" or g.tab <= 0 or not Daylight.Chat.CanDrawIcons() then return 0 end
    for _, it in ipairs(Daylight.Chat.Icons(row)) do
        if type(it) == "table" and it.shown == true then
            theirs = theirs + 1
            if ChatIcons.OURS[row][it.key] then n = n + 1 end
        end
    end
    for i = 1, strip and strip:GetNumPoints() or 0 do
        local at, icons, _, x = strip:GetPoint(i)
        if at == "RIGHT" and n > 0 and type(icons) == "table" and icons.GetWidth then
            local wide, gap = icons:GetWidth(), -x / 2
            local rest = theirs > n and (theirs - n) * (wide + gap) / theirs - gap or 0
            wider = (wide - rest) / Geometry.Px(strip, 1)
        end
    end
    if n == 0 or (st["icons.size"] or 0) <= 0 or (st["icons.alpha"] or 0) <= 0 then return wider end
    local right = p.w - g.pad
    if theirs > n then
        local _, cr = cp.StripSpan(false)
        if cr then right = math.min(right, math.floor(cr + wider - p.rect[1] + 0.01)) end
    end
    local a, sp = Controls.IconArea(st["icons.size"] / Controls.ICON.glyph, p.scale), iconGap(st["icons.spacing"] or 0, p.scale)
    return wider, right - n * (a + sp)
end

-- A panel's state for tests and the developer probe: { keys, icons, holds, refused, frame }.
function ChatIcons.Pane(side) return panes[side == true] end

-- Whether PenUltimate UI holds any of Daylight UI's icons or its menu button; with refused, or was
-- refused one.
function ChatIcons.Holding(refused)
    for _, pane in pairs(panes) do
        if next(pane.holds) or (refused and next(pane.refused)) then return true end
    end
    return menu ~= nil
end
function ChatIcons.MenuHeld() return menu ~= nil end
