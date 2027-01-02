-- The chat's tabs drawn by PenUltimate UI, on both panels: on the rail of PenUltimate UI's chat window with the
-- class underline (Study 037 D R2), or Chromatic Wash tabs in the tonal window's header (chat contract
-- 4.2, 4.3), while Daylight UI's own leave their strip (me.HideChatTabs, API 1.23). They do what
-- Daylight UI's own tabs do: a click picks the tab and points the edit box at its channel, a right
-- click opens the tab menu, a middle click removes the tab, a drag moves it along the row or onto the
-- other panel, "+" adds one. A drag on the rest of the row moves the unlocked chat. Daylight UI keeps
-- the tabs (its "tabs" setting, each tab's messages and filters); every change goes through its
-- public tab calls (API 1.26), which renumber that history. Without them, Daylight UI's tabs stay.

local _, ns = ...
if not ns.ready then return end

local Daylight, Panel, Layout, Style, Render, Geometry, Controls =
    ns.Daylight, ns.Panel, ns.Layout, ns.Style, ns.Render, ns.Geometry, ns.Controls

local ChatTabs = {}
ns.ChatTabs = ChatTabs

ChatTabs.PAD = 10          -- px each side of a label at scale 1 when no store names one (tabPad)
ChatTabs.PLUS = 22         -- px the "+" takes after the last tab
ChatTabs.MENU_W = 180      -- px, the tab menu's width
ChatTabs.DROP_PX = 2       -- px, the accent marking where a dragged tab lands
ChatTabs.SIZES = { 10, 12, 14, 16, 18, 20, 22, 24 }   -- text sizes offered, Daylight UI units

local strips = {}          -- [false] the corner panel, [true] the second: { strip, tabs, plus, key, mine }
local on = false
local handles = {}         -- ChatTabsChanged, ChatUnreadChanged
local syncing = false      -- picking to match Daylight UI: not a player's click
local yielded = false      -- the rail has no height: Daylight UI's own tabs are shown
local concealed = false    -- hidden by the chat's stand-down until the executor's next run
local refused = false      -- Daylight UI refused the last claim: another plugin holds the tabs
local moving               -- the panel a drag of its tab row moves now (false or true), or nil
local dropped              -- when the last drag ended: the client's click on that release is none of the player's

local function T(key) return Daylight.Text(key) end

-- Px per unit of frame f (whole px are what PenUltimate UI stores and draws).
local function pxOf(f, units) return math.floor(units / Geometry.Px(f, 1) + 0.5) end

-- == Menus ==

local function openMenu(b, choices, set, get)
    local strip = b:GetParent()
    local s = Layout.Scale(strip)
    local st = ns.ChatPanel.Instance() and ns.ChatPanel.Instance().store
    Controls.Menu(b, { hit = b, x = 0, y = pxOf(b, b:GetHeight()), w = Layout.Px(ChatTabs.MENU_W, s), s = s,
        font = st and ns.ChatPanel.Font(), choices = function() return choices end, set = set, get = get })
end

-- Text size and outline, as Daylight UI's tab menu offers them (DaylightUI_Chat/Tabs.lua:315-333):
-- Daylight UI's own settings, saved as the player's choice. "Chat text size" has no saved row,
-- so public me.SetSetting refuses it ("no row"); it goes through the registered internal setter,
-- as Daylight UI's own row and tab menu write it (Options.lua:351, Tabs.lua:326). The outline
-- has a row: public me.SetSetting.
local function sizeMenu(b)
    if not ns.ChatPanel.Instance() then return end
    local words = rawget(_G, "FONT_SIZE_TEMPLATE") or T("%d pt")
    local outline = Daylight.Chat.Setting("outline") == true
    local choices = {}
    for _, u in ipairs(ChatTabs.SIZES) do choices[#choices + 1] = { u, string.format(words, u) } end
    choices[#choices + 1] = { "outline", T("Outline") .. (outline and ": on" or ": off") }
    local now = ns.ChatPanel.TextSize()
    openMenu(b, choices, function(k)
        if k == "outline" then Daylight.SetSetting("Chat", "outline", not outline)
        else Daylight.Chat.Set("textSize", k) end
    end, function() return now end)
end

-- Whether the chat has its one combat log tab.
local function hasCombat(tabs)
    for _, t in ipairs(tabs or {}) do
        if t.combat then return true end
    end
    return false
end

local function newMenu(b, side)
    local choices = { { "new", T("New tab") } }
    if not hasCombat(Daylight.Chat.Tabs()) then choices[2] = { "combat", T("New combat log tab") } end
    openMenu(b, choices, function(k) Daylight.Chat.New(k == "combat", side) end)
end

-- Whether tab i is the corner panel's last (it always keeps one: that's where you type).
local function lastMain(tabs, i)
    if not tabs[i] or tabs[i].side then return false end
    for k, t in ipairs(tabs) do
        if k ~= i and not t.side then return false end
    end
    return true
end

local function askRemove(b, i)
    local tabs = Daylight.Chat.Tabs() or {}
    if #tabs <= 1 or not tabs[i] or lastMain(tabs, i) then return end
    openMenu(b, { { "yes", T("Remove tab") }, { "no", CANCEL or "Cancel" } }, function(k)
        if k == "yes" then Daylight.Chat.Remove(i) end
    end)
end

-- Right-click on tab i: Daylight UI's tab menu, item for item.
local function tabMenu(b, i)
    local tabs = Daylight.Chat.Tabs() or {}
    local tab = tabs[i]
    if not tab then return end
    local size = ns.ChatPanel.TextSize() or ns.ChatPanel.FIXTURE_TEXT
    local choices = {}
    local function add(k, words) choices[#choices + 1] = { k, words } end
    if not tab.combat then add("show", T("Channels")) end
    add("rename", T("Rename"))
    add("size", string.format(T("Text size: %s"), string.format(rawget(_G, "FONT_SIZE_TEMPLATE") or T("%d pt"), size)))
    add("new", T("New tab"))
    if not hasCombat(tabs) then add("combat", T("New combat log tab")) end
    local last = lastMain(tabs, i)
    if tab.side then add("panel", T("Move to main panel"))
    elseif not last then add("panel", T("Move to second panel")) end
    if #tabs > 1 and not last then add("remove", T("Remove tab")) end
    openMenu(b, choices, function(k)
        if k == "show" then Daylight.Chat.Channels(i)
        elseif k == "size" then sizeMenu(b)
        elseif k == "rename" then
            Daylight.Prompt(T("Tab name"), tab.name or "", function(name) Daylight.Chat.Rename(i, name) end)
        elseif k == "new" then Daylight.Chat.New(false, tab.side)
        elseif k == "combat" then Daylight.Chat.New(true, tab.side)
        elseif k == "panel" then Daylight.Chat.SetSide(i, not tab.side)
        elseif k == "remove" then askRemove(b, i) end
    end)
end

-- == Moving the chat by its tab row ==
--
-- The tabs fill the rail, so the chat is dragged by the "+", by the empty part of the row, by a tab with Shift
-- held, or by the corner panel's only tab, which has nowhere else to go. The tabs are not drawn again while it
-- moves: that would take away the frame under the pointer.

local mover = CreateFrame("Frame")
mover:Hide()
mover:SetScript("OnUpdate", function(self)
    if moving == nil or IsMouseButtonDown("LeftButton") then return end
    self:Hide()
    Daylight.Chat.MoveStop(moving)
    moving, dropped = nil, GetTime()
end)

local function moveChat(side)
    if moving ~= nil or not Daylight.Chat.MoveStart(side) then return end
    moving = side
    mover:Show()
end

local function justDragged() return moving ~= nil or dropped == GetTime() end

local grounds = {}         -- side -> the empty part of its row: a frame over the row, under the tabs

local function ground(side, strip, tabs)
    local f, row = grounds[side], strip:GetParent()
    if not f then
        f = CreateFrame("Frame", nil, row)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function() moveChat(side) end)
        f:SetScript("OnMouseUp", function(_, button)
            local d = strips[side]
            if button == "RightButton" and d then newMenu(d.plus, side) end
        end)
        grounds[side] = f
    end
    f:SetParent(row)
    f:SetFrameLevel(strip:GetFrameLevel() + 1)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", tabs, "TOPLEFT")
    f:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT")
    f:Show()
end

-- == Drawing ==

-- Takes a panel's tabs away whole, a tab drag under way included: its dim, its mark and its
-- per-frame watch end with the strip.
local function drop(side)
    local d = strips[side]
    if not d then return end
    if d.frame then d.frame:SetScript("OnUpdate", nil) end
    for _, b in ipairs(d.tabs.buttons) do b:SetAlpha(1) end
    d.dragFrom = nil
    Panel.DropTabs(d.tabs)
    if d.plus then d.plus:Hide() end
    if d.marks then Render.HideView(d.marks) end
    if d.frame then d.frame:Hide() end
    if grounds[side] then grounds[side]:Hide() end
    strips[side] = nil
end

-- A tab's unread count as shown, capped at 99+, or nil at zero.
local function count(t)
    local n = t.unread
    if type(n) == "number" and n > 0 then return n > 99 and "99+" or tostring(n) end
end
ChatTabs.Count = count

-- How far a raised count's bottom sits above the label's, px at local scale s. The contract has
-- no number for the superscript's raise (chat contract U-C2; QUESTIONS Q-018), so until
-- Construct.CHAT.unreadRaise holds one every count sits on the label's line, the approved
-- inline fallback.
function ChatTabs.Raise(placement, s)
    local k = ns.Construct.CHAT.unreadRaise
    if placement == "inline" or not k then return 0 end
    return Layout.Px(k, s)
end

-- Puts b's count gap px after its label, its bottom raise px above the label's.
local function placeCount(b, raise, gap)
    b.count:ClearAllPoints()
    b.count:SetPoint("BOTTOMLEFT", b.text, "BOTTOMRIGHT", Geometry.Px(b, gap), Geometry.Px(b, raise))
end

-- The unread count on tab button b: its own string gap px after the label, in spec's font and
-- size, its bottom raise px above the label's. inkCounts colors it.
local function unreadText(b, text, spec, raise, gap)
    if not b.count then
        b.count = Render.Text(b, "GameFontHighlightSmall")
        b.count:SetWordWrap(false)
    end
    local fs = b.count
    b.unreadWords = text
    Render.Font(fs, spec.font, spec.size)
    if text then fs:SetText(text) end               -- the words read last stay as they fade out
    ns.Passage.Frame(fs, text ~= nil, function() if not b.unreadWords then fs:SetText("") end end)
    placeCount(b, raise, gap)
end

-- The strip's counts in the unread count's color and opacity (ChatPanel.UnreadLook).
local function inkCounts(tabs, st)
    for _, b in ipairs(tabs.buttons) do
        if b.count then ns.ChatPanel.InkUnread(b.count, st, b.count:IsShown()) end
    end
end

-- The tab under the mouse, among the strip's.
local function under(d)
    for k, b in ipairs(d.tabs.buttons) do
        if b:IsShown() and b:IsMouseOver() then return k end
    end
end

-- While a tab is dragged: it dims, and a 2 px accent marks where it will land (the left edge
-- of the tab under the mouse when moving left, its right edge when moving right).
local function dragMark(d)
    local list = Style.PanelContext(nil, Style.Accent())
    local k = d.dragFrom and under(d)
    if k and k ~= d.dragFrom then
        local sp = d.tabs.o.spans[k]
        local x = k < d.dragFrom and sp[1] or sp[2] - ChatTabs.DROP_PX
        list[#list + 1] = { key = "drop", host = "marks", role = "accent", layer = "OVERLAY", sub = 2, x = x, y = 0,
            w = ChatTabs.DROP_PX, h = d.thick, alpha = 1, tint = { a = "accent" } }
    end
    Render.Execute(d.marks, list)
end

-- A tab's tooltip: its name, then the right-click hint, as Daylight UI's tab shows it (pinned
-- v2.8.3, DaylightUI_Chat/Box.lua, the tab button's OnEnter and OnLeave; it uses Daylight UI's
-- Tips builder, the game's tooltip here). Not shown while a tab is dragged.
local function tipOn(d, k, b)
    local tip, tab = rawget(_G, "GameTooltip"), d.mine[k]
    if not (tip and tab) or d.dragFrom then return end
    tip:SetOwner(b, "ANCHOR_TOP")
    tip:SetText(tab.name or "")

    -- A tab too narrow to draw its unread count names it here.

    local n = count(tab)
    if n and b.unreadHidden then
        local inst = ns.ChatPanel.Instance()
        local c = ns.ChatPanel.UnreadLook(inst and inst.store or ns.ChatPanel.DEFAULTS)
        tip:AddLine(string.format(T("%s unread"), n), c[1], c[2], c[3], true)
    end
    tip:AddLine(rawget(_G, "CHAT_TAB_RIGHT_CLICK") or T("Right-click for options"), 0.5, 0.5, 0.5, true)
    tip:Show()
end

local function tipOff(b)
    local tip = rawget(_G, "GameTooltip")
    if tip and tip:GetOwner() == b then tip:Hide() end
end

-- Adds the tooltip to a tab's own hover script (the wash's hover fill) without replacing it.
local function wireTip(d, k, b)
    local enter, leave = b:GetScript("OnEnter"), b:GetScript("OnLeave")
    b:SetScript("OnEnter", function(...)
        if enter then enter(...) end
        tipOn(d, k, b)
    end)
    b:SetScript("OnLeave", function(...)
        if leave then leave(...) end
        tipOff(b)
    end)
end

-- The "+" says what it does, as Daylight UI's own (Box.lua 1146-1155), and that it moves an unlocked chat.
local function tipPlus(b)
    local tip = rawget(_G, "GameTooltip")
    if not tip or moving ~= nil then return end
    tip:SetOwner(b, "ANCHOR_TOP")
    tip:SetText(T("New tab"))
    tip:AddLine(T("Adds a chat tab, or a combat log tab."), nil, nil, nil, true)
    if Daylight.Chat.Setting("locked") ~= true then tip:AddLine("Drag to move the chat", 0.5, 0.5, 0.5, true) end
    tip:Show()
end

local function wire(d, side, k, b)
    wireTip(d, k, b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    b:SetScript("OnClick", function(self, button)
        if justDragged() then return end
        if button == "RightButton" then tabMenu(self, self.tab)
        elseif button == "MiddleButton" then askRemove(self, self.tab)
        elseif k == d.tabs.active then Daylight.Chat.Pick(self.tab)
        else Panel.Select(d.tabs, k) end
    end)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() or lastMain(Daylight.Chat.Tabs() or {}, self.tab) then
            tipOff(self)
            return moveChat(side)
        end
        d.dragFrom = k
        self:SetAlpha(0.5)
        tipOff(self)
        d.frame:SetScript("OnUpdate", function() dragMark(d) end)
    end)
    b:SetScript("OnDragStop", function(self)
        if not d.dragFrom then return end
        local to = under(d)
        d.frame:SetScript("OnUpdate", nil)
        self:SetAlpha(1)
        local from = d.dragFrom
        d.dragFrom, dropped = nil, GetTime()
        dragMark(d)
        local tab, at = d.mine[from], to and d.mine[to]
        if not tab or to == from then return end
        local across = not at and Daylight.Chat.Over(not side)

        -- On the next frame: a frame hidden inside its own OnDragStop stops the client drawing nameplates until a
        -- reload (Box.lua 1093-1095), and a moved tab takes this button away.

        C_Timer.After(0, function()
            if at then Daylight.Chat.Move(tab.index, at.index)
            elseif across then Daylight.Chat.SetSide(tab.index, not side) end
        end)
    end)
end

-- Where a panel's tabs go, in px from host's top left: its window's tab row (the rail, or the tonal
-- header's row inside its padding), from the rail's own left end to the end of Daylight UI's strip
-- (ChatPanel.StripSpan), so its header icons stay clear.
-- The row ends before PenUltimate UI's header icons. Until the frames are laid out the row stays
-- whole; the chat's next follow fits it.
-- A window only planned (ChatPanel.Shown) has a rect and no frame, and its icons are planned too
-- (ChatIcons.Planned).
local function band(side, p)
    local wider, ends
    local g, rect, host = p.geo, p.rect, p.frame
    if rect and ns.ChatIcons then wider, ends = ns.ChatIcons.Planned(p) end
    local left, right = g.tabLeft or g.left, p.w - (g.tabRight or g.right)
    local cut = false
    local function out() return host, left, g.tabTop, math.max(1, right - left), math.max(1, g.tabRow), cut end

    -- PenUltimate UI's header icons take the row's right end (ChatIcons.Stop): the tabs and the
    -- "+" end before them. cut says the icons set the row's end.

    local function stop()
        local x = ends
        if not rect and ns.ChatIcons then x = ns.ChatIcons.Stop(side, host) end
        if x and x < right then right, cut = x, true end
        return out()
    end

    local cl, cr = ns.ChatPanel.StripSpan(side)
    if not cl then return stop() end
    cr = cr + (wider or 0)
    local hl = rect and rect[1] or Geometry.ScreenRect(host)
    if not hl then return stop() end
    if g.look == "rail" then cl = ns.ChatPanel.ClipRect(side) or hl end
    left = math.max(left, math.ceil(cl - hl - 0.01))
    right = math.min(right, math.floor(cr - hl + 0.01))
    return stop()
end

-- Equal spans over room px, as the rail's tabs share it (Study 037 D R2).
local function equalSpans(n, room)
    local spans = {}
    for k = 1, n do spans[k] = { math.floor((k - 1) * room / n + 0.5), math.floor(k * room / n + 0.5) } end
    return spans
end

-- Spans: each tab as wide as its label (and its unread count, so the wash covers it) plus pad
-- each side, shrunk together when short. A label is measured at its natural width.
local function spansFor(d, room, pad, gap)
    local x, spans = 0, {}
    for k, b in ipairs(d.tabs.buttons) do
        b.text:SetWidth(0)
        local w = pxOf(b, b.text:GetStringWidth() or 0) + 2 * pad
        if b.count and b.unreadWords then
            b.count:SetWidth(0)
            w = w + gap + pxOf(b, b.count:GetStringWidth() or 0)
        end
        spans[k] = { x, x + w }
        x = x + w
    end
    if x > room and x > 0 then
        local f = room / x
        for _, sp in ipairs(spans) do sp[1], sp[2] = math.floor(sp[1] * f + 0.5), math.floor(sp[2] * f + 0.5) end
    end
    return spans
end

-- The width of "..." in b's label font, px: the least room a cut label needs.
local function ellipsis(b)
    local words = b.text:GetText()
    b.text:SetText("...")
    local w = pxOf(b, b.text:GetStringWidth() or 0)
    b.text:SetText(words or "")
    return w
end

-- What tab b draws in inner px (its span less pad each side). The label gives way first: the
-- client cuts it with "...". The unread count draws whole or not at all, and only beside a label.
-- A span too narrow for "..." draws no text. The button keeps its span either way. Returns the
-- label's and the count's drawn widths, the gap between them, px, and whether the label is cut
-- and drawn.
local function fitText(b, inner, gap)
    b.text:SetWordWrap(false)
    b.text:SetWidth(0)
    local lw = pxOf(b, b.text:GetStringWidth() or 0)
    local least = math.min(lw, ellipsis(b))
    local cw = 0
    if b.count and b.unreadWords then
        b.count:SetWidth(0)
        cw = pxOf(b, b.count:GetStringWidth() or 0)
    end
    local label = inner >= least
    local shows = cw > 0 and inner >= least + gap + cw
    if not shows then cw = 0 end
    local g = shows and gap or 0
    local room = math.max(0, inner - g - cw)
    local cut = lw > room
    if cut then
        lw = room
        b.text:SetJustifyH("LEFT")
        b.text:SetWidth(Geometry.Px(b, math.max(1, lw)))
    end
    b.text:SetShown(label)
    if b.count then ns.Passage.Frame(b.count, shows) end
    b.unreadHidden = b.unreadWords ~= nil and not shows
    return label and lw or 0, g, cw, cut, label
end

-- Holds each label of the header band inside its span, from its padding, before its unread count.
local function fitLabels(d, pad, gap)
    for k, b in ipairs(d.tabs.buttons) do
        local sp = d.spans[k]
        fitText(b, math.max(0, sp[2] - sp[1] - 2 * pad), gap)
    end
end

-- The rail's labels: each label and its unread count make one group, centered in the tab's
-- span inside pad each side, as the study centers each tab's name. Nothing leaves the span.
local function railFit(d, pad, gap)
    for k, b in ipairs(d.tabs.buttons) do
        local sp = d.spans[k]
        local w = sp[2] - sp[1]
        local lw, g, cw = fitText(b, math.max(0, w - 2 * pad), gap)
        local left = math.max(0, math.floor((w - (lw + g + cw)) / 2))
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, left), 0)
    end
end
ChatTabs.RailFit = railFit

-- The corner panel's tabs and their row as draw reads them, or would while PenUltimate UI's chat is off:
-- { s, w, x, room, tabs }, px at the chat's scale s, x from the window's left and w the window's
-- width. nil with no row to read.
function ChatTabs.Row()
    local p = ns.ChatPanel.Shown()
    local strip, all = Daylight.Chat.Strip(false), Daylight.Chat.Tabs()
    if not (p and p.geo and strip and type(all) == "table") then return nil end
    local tabs = {}
    for _, t in ipairs(all) do
        if not t.side then tabs[#tabs + 1] = { name = t.name or "", unread = t.unread, picked = t.picked } end
    end
    if #tabs == 0 then return nil end
    local _, x, _, bw, _, cut = band(false, p)
    local s = Layout.Scale(strip)
    local plus = Layout.Px(ChatTabs.PLUS, s)
    return { s = s, w = p.w, x = x, room = (cut and bw <= plus) and 0 or math.max(1, bw - plus), tabs = tabs }
end

-- How tabs' buttons fit at the chat's scale: { spans, [k] = what tab k keeps }. Measured again
-- only when something it is measured from differs, so a slider that leaves them be costs nothing.
local function sampleFit(tabs, rail, room, pad, gap, tab, spec, words)
    local of = { room, pad, gap, ns.Media.FontFile(tab.font), tab.size, ns.Media.FontFile(spec.font), spec.size }
    for i, label in ipairs(tabs.o.labels) do of[#of + 1] = label .. "," .. (words[i] or "") end
    local key = table.concat(of, "|")
    if tabs.fit and tabs.fit.key == key then return tabs.fit end
    for i, b in ipairs(tabs.buttons) do
        Render.Font(b.text, tab.font, tab.size)
        unreadText(b, words[i], spec, 0, gap)
    end
    local spans = rail and equalSpans(#tabs.buttons, room) or spansFor({ tabs = tabs }, room, pad, gap)
    local fit = { key = key, spans = spans }
    for i, b in ipairs(tabs.buttons) do
        local w = spans[i][2] - spans[i][1]
        b.text:SetWidth(0)
        local whole = pxOf(b, b.text:GetStringWidth() or 0)
        local lw, g, cw, cut, label = fitText(b, math.max(0, w - 2 * pad), gap)
        fit[i] = { kept = cut and math.max(1, lw) / whole, label = label, count = cw > 0,
            left = math.max(0, math.floor((w - (lw + g + cw)) / 2)) }
    end
    tabs.fit = fit
    return fit
end

-- The Settings Preview's tabs at local scale s with settings st, words[k] as tab k's unread
-- count. They are fitted at the chat's own scale over row (ChatTabs.Row), as draw fits the live
-- ones, so they cut and hide alike, and then drawn at s. With no row they keep their own width.
function ChatTabs.Sample(tabs, st, s, row, words)
    local live = row and row.s or s
    local function at(n) return math.floor(n * s / live + 0.5) end
    local o = tabs.o
    local rail = o.style == "rail"
    local x, room = row and row.x or o.x or 0, row and row.room or o.w
    local tab, spec = ns.ChatPanel.TabText(st, live)
    local gap = Layout.Px(ns.Construct.CHAT.unreadGap, live)
    local raise = ChatTabs.Raise(st.unread == "inline" and "inline" or "super", live)
    local pad = rail and math.floor(ns.ChatPanel.RailValues(st).underline.inset * live + 0.5)
        or Layout.Px(st.tabPad or ChatTabs.PAD, live)
    local fit = sampleFit(tabs, rail, room, pad, gap, tab, spec, words)

    -- Drawn at the preview's scale.

    local drawnTab, drawnSpec = ns.ChatPanel.TabText(st, s)
    local spans = {}
    for i, sp in ipairs(fit.spans) do spans[i] = { at(sp[1]), at(sp[2]) } end
    o.spans, o.x, o.w, o.textPx = spans, at(x), at(room), drawnTab.size
    if not rail then o.labelPad, o.architecture = at(pad), st.architecture * st.overall end
    Panel.LayoutTabs(tabs)
    for i, b in ipairs(tabs.buttons) do
        local f = fit[i]

        -- A cut label keeps the live one's share of its text, so it is cut here too.

        b.text:SetWidth(0)
        if f.kept then b.text:SetWidth((b.text:GetStringWidth() or 0) * f.kept) end
        b.text:SetShown(room > 0 and f.label)
        if rail then
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, at(f.left)), 0)
        end
        if b.count then
            Render.Font(b.count, drawnSpec.font, drawnSpec.size)
            b.count:SetShown(room > 0 and f.count)
            placeCount(b, at(raise), at(gap))
        end
    end
    inkCounts(tabs, st)
end

-- Draws one panel's tabs: rebuilt when the set of tabs, the band or the text change; an unread
-- count changes its label in place; a pick made in Daylight UI is followed.
local function draw(side, all, store, p)
    local strip = Daylight.Chat.Strip(side)
    local mine = {}
    for i, t in ipairs(all) do
        if (t.side == true) == side then mine[#mine + 1] = { index = i, name = t.name or "", unread = t.unread, picked = t.picked } end
    end
    if not (strip and p and p.geo) or #mine == 0 then return drop(side) end
    local host, bx, by, bw, bh, cut = band(side, p)
    local s = Layout.Scale(strip)
    local cp = ns.ChatPanel
    local tab, unread = cp.TabText(store, s)
    local textPx = tab.size
    local gap = Layout.Px(ns.Construct.CHAT.unreadGap, s)
    local placement = store.unread == "inline" and "inline" or "super"
    local pad, plus = Layout.Px(store.tabPad or ChatTabs.PAD, s), Layout.Px(ChatTabs.PLUS, s)

    -- A row the header icons leave no room past the "+" draws no tabs, so nothing lies under
    -- the icons.

    if cut and bw <= plus then return drop(side) end
    local rail = p.geo.look == "rail" and p.values ~= nil
    local under
    if rail then
        local v, k = p.values, p.scale or 1
        local u = v.underline
        under = { size = u.size * k, inset = u.inset * k, clear = u.clear * k,
            border = v.border.alpha > 0 and v.border.size * k or 0, alpha = u.alpha, color = u.color }

        -- A rail label keeps inside the underline's ends: the rail's own inset, never the
        -- header band's tab spacing.

        pad = math.max(0, math.floor(under.inset + 0.5))
    end
    local parts = { bx, by, bw, bh, textPx, rail and "" or pad, ns.Media.FontFile(tab.font), tostring(host), ns.Media.FontFile(unread.font), unread.size,
        ChatTabs.Raise(placement, s), rail and "rail" or "" }
    for _, t in ipairs(mine) do parts[#parts + 1] = t.name end
    local key = table.concat(parts, "|")
    local d = strips[side]
    local active = 1
    for k, t in ipairs(mine) do if t.picked then active = k end end
    if not d or d.key ~= key or d.strip ~= strip then
        drop(side)
        d = { strip = strip, key = key, mine = mine, thick = bh }

        -- The tabs' own frame lies over the band, a child of the row Daylight UI's strip is in:
        -- above the chat and its panel, hidden with the chat, and past the strip's clip.
        d.frame = CreateFrame("Frame", nil, strip:GetParent())
        d.frame:SetFrameLevel(strip:GetFrameLevel() + 4)
        Geometry.At(d.frame, host, bx, by, bw, bh)
        d.marks = Render.NewView(d.frame, { id = "marks", level = d.frame:GetFrameLevel() + 6 })
        local labels = {}
        for k, t in ipairs(mine) do labels[k] = t.name end
        local o = { labels = labels, active = active, x = 0, y = 0, w = math.max(1, bw - plus), thick = bh,
            textPx = textPx, font = tab.font, track = false, onSelect = function(k)
                if syncing then return end
                local i = d.mine[k] and d.mine[k].index
                if i then Daylight.Chat.Pick(i) end
            end }
        if rail then

            -- The rail's tabs (Panel.Tabs style "rail"): the class underline only, moved by
            -- Panel.Select and Construct.Elastic as they are.

            o.corner, o.style, o.underline, o.colors = true, "rail", under, { underline = under.color }
        else
            local C = Style.CHAT
            o.style, o.wash, o.indicator, o.hoverTint, o.hoverAlpha = "wash", C.wash, C.indicator, "chatHover", C.hoverAlpha
            o.colors, o.labelPad = { chatHover = C.hover }, pad
            o.architecture = store.architecture * store.overall
        end
        d.tabs = Panel.Tabs(d.frame, o)
        for k, b in ipairs(d.tabs.buttons) do wire(d, side, k, b) end

        d.plus = CreateFrame("Button", nil, d.frame)
        d.plus:SetFrameLevel(d.frame:GetFrameLevel() + 2)
        d.plus.text = Render.Text(d.plus, "GameFontHighlightSmall", Style.PANEL.dim)
        d.plus.text:SetPoint("CENTER")
        d.plus.text:SetText("+")
        Render.Font(d.plus.text, tab.font, textPx)
        d.plus:SetScript("OnClick", function(self) if not justDragged() then newMenu(self, side) end end)
        d.plus:RegisterForDrag("LeftButton")
        d.plus:SetScript("OnDragStart", function(self)
            tipOff(self)
            moveChat(side)
        end)
        d.plus:SetScript("OnEnter", tipPlus)
        d.plus:SetScript("OnLeave", tipOff)
        ground(side, strip, d.frame)
        strips[side] = d
    end

    -- Labels (unread counts) and spans, then the "+" after the last tab.
    local changed = false
    for k, t in ipairs(mine) do
        local b = d.tabs.buttons[k]
        b.tab = t.index
        if not d.mine[k] or d.mine[k].unread ~= t.unread or not d.spans then
            b.text:SetText(t.name)
            unreadText(b, count(t), unread, ChatTabs.Raise(placement, s), gap)
            changed = true
        end
    end
    d.mine = mine
    inkCounts(d.tabs, store)

    -- The rail's label inset moves the labels in place.

    if rail and d.pad ~= pad then
        d.pad = pad
        if not changed and d.spans then railFit(d, pad, gap) end
    end
    if changed then
        local was = d.spans and d.spans[d.tabs.active]
        if rail then
            d.spans = equalSpans(#d.tabs.buttons, math.max(1, bw - plus))
        else
            d.spans = spansFor(d, math.max(1, bw - plus), pad, gap)
        end
        d.tabs.o.spans = d.spans

        -- A move under way keeps the span it has drawn and runs on, as Panel.RailPaint keeps
        -- it, while its target stays put. A target that moved ends the move at rest.

        local now = d.spans[d.tabs.active]
        local line = d.tabs.line and { d.tabs.line[1], d.tabs.line[2] }
        local moving = d.tabs.driver:GetScript("OnUpdate") ~= nil
        if moving and not (was and now and was[1] == now[1] and was[2] == now[2]) then
            d.tabs.driver:SetScript("OnUpdate", nil)
            moving = false
        end
        Panel.LayoutTabs(d.tabs)
        if moving and line then Panel.DrawTabs(d.tabs, line[1], line[2]) end
        if rail then railFit(d, pad, gap) else fitLabels(d, pad, gap) end
        if not side and ns.WorkspaceChat then ns.WorkspaceChat.RowChanged() end
        local last = d.spans[#d.spans]
        d.plus:ClearAllPoints()
        Geometry.At(d.plus, d.frame, last and last[2] or 0, 0, plus, bh)
    end

    -- The rail's underline values change in place: a move under way runs on and draws them.

    if rail then
        local uKey = table.concat({ under.size, under.inset, under.clear, under.border, under.alpha, under.color[1],
            under.color[2], under.color[3] }, ",")
        if d.uKey ~= uKey then
            d.uKey = uKey
            d.tabs.o.underline, d.tabs.o.colors = under, { underline = under.color }
            if not d.tabs.driver:GetScript("OnUpdate") then Panel.DrawTabs(d.tabs) end
        end
    else
        Panel.RecolorTabs(d.tabs)
    end
    if d.tabs.active ~= active then
        syncing = true
        Panel.Select(d.tabs, active)
        syncing = false
    end
end

-- Takes Daylight UI's tabs out of their strip (public me.HideChatTabs). Daylight UI prints a
-- conflict line each time it refuses, so after a refusal no claim is made until the tabs come
-- back to the strip (Daylight.Chat.WatchTabsBack, which asks the chat for a run), PenUltimate UI's
-- chat is switched off and on, or the UI reloads. Never on a timer.
local function claim()
    if refused then return false end
    if Daylight.Chat.HideTabs(true) then return true end
    refused = true
    Daylight.Chat.WatchTabsBack(function()
        if not refused then return end
        refused = false
        ns.ChatPanel.Request()
    end)
    return false
end

-- Draws both panels' tabs from Daylight UI's list (the chat panel's follow, and the frame
-- after ChatTabsChanged: never inside a click, whose pick fires that event). Drawing only:
-- nothing is claimed or given back here.
function ChatTabs.Refresh()
    if not on or yielded or concealed or moving ~= nil then return end
    local inst = ns.ChatPanel.Instance()
    local all = Daylight.Chat.Tabs()
    if not (inst and type(all) == "table") then return end
    draw(false, all, inst.store, inst.win)
    draw(true, all, inst.store, inst.side)
end

local pending = false
local function refreshSoon()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        ChatTabs.Refresh()
    end)
end

-- == The chat's executor calls these, and nothing else does ==

-- PenUltimate UI's tabs on: Daylight UI's leave their strip. False when a tab call or the public
-- hide is missing, or another plugin holds the tabs (Daylight UI's stay). Labels refresh on
-- ChatTabsChanged and on ChatUnreadChanged. The second never fires while the player has
-- Daylight UI's tab dots off, when every count reads 0.
function ChatTabs.Start()
    if on then return true end
    if not (Daylight.Chat.CanDrawTabs() and claim()) then return false end
    on, yielded, concealed = true, false, false
    if not next(handles) and ns.me and ns.me.On then
        handles[1] = ns.me.On("ChatTabsChanged", refreshSoon)
        handles[2] = ns.me.On("ChatUnreadChanged", refreshSoon)
    end
    return true
end

-- With no rail, PenUltimate UI's tabs step aside and Daylight UI's come back, as when PenUltimate UI's
-- tabs are off; a rail again takes them back. False while Daylight UI's tabs are shown.
function ChatTabs.Yield(bare)
    if not on then return false end
    if bare and not yielded then
        drop(false)
        drop(true)
        Controls.ClosePopup()
        Daylight.Chat.HideTabs(false)
        yielded = true
    elseif not bare and yielded then
        if not claim() then return false end
        yielded = false
    end
    return not yielded
end

-- PenUltimate UI's tabs off: Daylight UI's come back. Switching PenUltimate UI's chat off is the player's
-- own step, so the next Start claims again after a refusal.
function ChatTabs.Stop()
    refused = false
    concealed = false
    if not on then return end
    on = false
    for _, h in pairs(handles) do
        if ns.API.Off then ns.API.Off(h) end
    end
    handles = {}
    drop(false)
    drop(true)
    Controls.ClosePopup()
    if not yielded then Daylight.Chat.HideTabs(false) end
    yielded = false
end

-- == PenUltimate UI's own frames only ==

-- Takes PenUltimate UI's tab frames away at once, with no Daylight UI call, until Reveal.
function ChatTabs.Conceal()
    concealed = true
    if not on then return end
    drop(false)
    drop(true)
    Controls.ClosePopup()
end

function ChatTabs.Reveal() concealed = false end

function ChatTabs.On() return on end
function ChatTabs.Yielded() return on and yielded end
function ChatTabs.Strip(side) return strips[side == true] end
