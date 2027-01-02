-- The production chat window on the hybrid route (chat contract 6.1): Daylight UI's chat box
-- keeps the lines, the tabs' data and the game's typing box. Every chat setting Daylight UI has
-- stays its own and is presented in PenUltimate UI Settings, never copied or held: size, font, text
-- size, outline, tab text size, line spacing, alignment (ledger 1.9ah item 4; owner, 2026-12-08).
-- PenUltimate UI hides Daylight UI's own chat art by drawing only, through the public "chat" paint,
-- and draws its window round the lines frame, API.ChatLines("main"), which it never moves: the
-- rail window (Study 037 D R2, Panel.RailWindow) by default, the Architectural Tonal window
-- (C3-R2) by choice. Two plain settings are held: "Chat background" on, and while the field is
-- on, "Chat input position" at "below" (Under the panel). Daylight UI then raises no footer and
-- lifts no lines under PenUltimate UI's field (ledger 1.9aj item 4), and its holder keeps a strip
-- under the panel (Chat.lua 688-690) that holds the field's strip, so the window stays inside
-- the holder at a screen edge (docs/tasks/chat-edge.yaml). The game's chat frames are never
-- touched.

local _, ns = ...
if not ns.ready then return end

local Daylight, Panel, Style, Layout, Construct, Geometry, Render =
    ns.Daylight, ns.Panel, ns.Style, ns.Layout, ns.Construct, ns.Geometry, ns.Render

local ChatPanel = {}
ns.ChatPanel = ChatPanel

ChatPanel.KEY = "chat"
ChatPanel.TICK = 0.1        -- seconds between follows of Daylight UI's chat (place, fade)
ChatPanel.INPUT_AT = "boxInputAt"
ChatPanel.INPUT_VALUE = "below"

-- PenUltimate UI's own settings (px at local scale 1). The copies earlier builds stored of Daylight
-- UI's settings (w, h, matchInfo, font, textSize, outline, tabSize, lineSpacing, align) stay in
-- the store, unread: Daylight UI's own are presented on the chat page. pad is
-- the header's padding above and below the tab row and tabRow the row's configured height (it
-- grows to hold its contents);
-- padX the side padding of the header and messages; tabPad each tab label's padding; primaryV
-- and secondaryV are the corner legs, reach and secondaryReach the corner runs, cornerWeight and
-- cornerWeight2 the corner weights in physical px (chat contract 7, 8). The retired field keys
-- fieldMotion, fieldOpen and fieldClose (ledger 1.9aj) stay in a store that has them, unread.
ChatPanel.DEFAULTS = {
    pad = 6, tabRow = 24, padX = 7, tabPad = 10, primaryV = 10, secondaryV = 9,
    cornerWeight = 2, cornerWeight2 = 2,
    overall = 1, background = 0.8, support = 0.8, architecture = 1, reach = 0.4, secondaryReach = 0.24,
    unreadSize = 11, unread = "super", unreadSource = "class", unreadAlpha = 1, borderOn = false, borderOpacity = 1,
    look = "rail",
}

ChatPanel.DEFAULTS.unreadColor = { Style.PANEL.accent[1], Style.PANEL.accent[2], Style.PANEL.accent[3] }

-- The window's look: "rail" (Study 037 D R2, the curated default) or "tonal" (the Architectural
-- Tonal window, C3-R2). Each keeps its own settings, so switching loses nothing.
ChatPanel.LOOKS = { "rail", "tonal" }

-- The rail window's settings (Style.WINDOW_RAIL_PROPS), stored under "window." in the store.
ChatPanel.RAIL_PREFIX = "window."
ChatPanel.RAIL_KEYS = {}
for _, p in ipairs(Style.WINDOW_RAIL_PROPS) do
    local key = ChatPanel.RAIL_PREFIX .. p[1]
    ChatPanel.RAIL_KEYS[#ChatPanel.RAIL_KEYS + 1] = key
    ChatPanel.DEFAULTS[key] = p[3]
end

-- The header icons on the rail look (ChatIcons): rest color, hover color (the accent, or the
-- custom color), opacity, and the glyph's size and the space between icons in reference px
-- (1.2 px per UI unit, so they follow the UI scale as Controls.Icon does). The 7 px spacing is
-- Daylight UI's 6-unit gap between its header icons (DaylightUI_Chat/Box.lua:45).
ChatPanel.ICON_KEYS = { "icons.color", "icons.hover", "icons.hoverColor", "icons.alpha", "icons.size", "icons.spacing" }
ChatPanel.DEFAULTS["icons.color"] = { Style.ICON.rest[1], Style.ICON.rest[2], Style.ICON.rest[3] }
ChatPanel.DEFAULTS["icons.hover"] = "accent"
ChatPanel.DEFAULTS["icons.hoverColor"] = { Style.ICON.rest[1], Style.ICON.rest[2], Style.ICON.rest[3] }
ChatPanel.DEFAULTS["icons.alpha"] = 1
ChatPanel.DEFAULTS["icons.size"] = 16
ChatPanel.DEFAULTS["icons.spacing"] = 7

-- The typing field: its highlight (the line, and its dark shade at field.wash in the ground), the class color or a custom one,
-- their strengths and the line's size; its ground (field.typing), the ground's and the ink edge's opacity; and the opacity of the channel's tag.
-- field.rest is the ground of the whispers' Reply box, which matches the field, while nobody types in it.
ChatPanel.FIELD_KEYS = { "field.source", "field.color", "field.wash", "field.line", "field.lineSize", "field.rest", "field.typing",
    "field.alpha", "field.edge", "field.tag" }
ChatPanel.DEFAULTS["field.source"] = "class"
ChatPanel.DEFAULTS["field.color"] = { Style.PANEL.accent[1], Style.PANEL.accent[2], Style.PANEL.accent[3] }
ChatPanel.DEFAULTS["field.wash"] = Style.CHAT.fieldWash
ChatPanel.DEFAULTS["field.line"] = Style.CHAT.fieldLineActive
ChatPanel.DEFAULTS["field.lineSize"] = Style.CHAT.fieldLineSize
ChatPanel.DEFAULTS["field.rest"] = { Style.CHAT.field[1], Style.CHAT.field[2], Style.CHAT.field[3] }
ChatPanel.DEFAULTS["field.typing"] = { Style.CHAT.fieldOn[1], Style.CHAT.fieldOn[2], Style.CHAT.fieldOn[3] }
ChatPanel.DEFAULTS["field.alpha"] = 1
ChatPanel.DEFAULTS["field.edge"] = 1
ChatPanel.DEFAULTS["field.tag"] = 1

-- Whether the player's name in what others say stands on a tag (ChatName).
ChatPanel.DEFAULTS["name.tag"] = true

-- Keys stored only when the player sets them. Construction keys follow from schema step 7: a
-- store still holding a value earlier builds filled in (the 009 chat's 15 and 10 legs, 0.192
-- secondary run) follows the contract's default; a value the player set stays.
local followed = { "overall", "background", "support", "architecture", "pad", "primaryV", "secondaryV", "reach",
    "secondaryReach", "unreadSize", "unread", "unreadSource",
    "unreadColor", "unreadAlpha", "tabRow", "padX", "tabPad", "cornerWeight",
    "cornerWeight2", "borderOn", "borderOpacity", "look", "name.tag" }
for _, list in ipairs({ ChatPanel.RAIL_KEYS, ChatPanel.ICON_KEYS, ChatPanel.FIELD_KEYS }) do
    for _, key in ipairs(list) do followed[#followed + 1] = key end
end
ChatPanel.FOLLOW = {
    keys = followed,
    filled = { overall = 1, background = 0.8, support = 0.8, architecture = 1, pad = 6, primaryV = 15, secondaryV = 10,
        reach = 0.4, secondaryReach = 0.192 },
    since = { pad = 7, primaryV = 7, secondaryV = 7, reach = 7, secondaryReach = 7, unreadSize = 7, unread = 7 },
    retired = { "illumination" },
}
ChatPanel.FOLLOW.link, ChatPanel.FOLLOW.linked = ns.Links.Stage(ChatPanel.KEY)
Panel.LinkSections(ChatPanel.KEY, ChatPanel.RAIL_KEYS, ChatPanel.RAIL_PREFIX)
ChatPanel.TEXT_KEYS = { "unreadFont", "unreadSize", "unreadSource", "unreadColor", "unreadAlpha" }
ns.Links.Section(ChatPanel.KEY, "text", ChatPanel.TEXT_KEYS)
ChatPanel.WINDOW_KEYS = { "look", unpack(ChatPanel.RAIL_KEYS) }

local function px(u) return math.floor(u * Layout.PxPerUnit() + 0.5) end

-- The look settings st name: "tonal" only when chosen.
function ChatPanel.Look(st) return st and st.look == "tonal" and "tonal" or "rail" end

-- The player's class token for the class pigment; nil when unreadable (Graphite then).
local function classToken()
    local get = rawget(_G, "UnitClass")
    if not get then return nil end
    local _, token = get("player")
    return token
end

-- The rail window's values (Style.WindowRailValues) from settings st, in reference px.
function ChatPanel.RailValues(st, class)
    local flat = {}
    for _, p in ipairs(Style.WINDOW_RAIL_PROPS) do flat[p[1]] = st[ChatPanel.RAIL_PREFIX .. p[1]] end
    return Style.WindowRailValues(flat, class or classToken(), { tab = Style.WINDOW_RAIL.tab.chat })
end

-- Rail values v as one string, for the window's redraw key.
function ChatPanel.RailKey(v)
    local out = { v.tab, v.gap, v.pad }
    for _, layer in ipairs({ "rail", "body", "border", "shadow", "underline" }) do
        local t = v[layer]
        local c = t.color or {}
        out[#out + 1] = table.concat({ c[1] or "", c[2] or "", c[3] or "", t.alpha or "", t.size or "", t.sigma or "",
            t.spread or "", t.x or "", t.y or "", t.inset or "", t.clear or "" }, ",")
    end
    return table.concat(out, ";")
end

-- Daylight UI's chat font as a PenUltimate UI font key: its "general" is Daylight UI's General font
-- as drawn now, PenUltimate UI's General font while PenUltimate UI holds it (Media.ApplyGeneral).
function ChatPanel.Font()
    local key = Daylight.Chat.Setting("media.font")
    if key == nil or key == "general" then
        return ns.Daylight.Font.Held() and ns.Media.GENERAL or ns.Media.DAYLIGHT
    end
    return key
end

-- The Settings Preview's chat text size when Daylight UI's effective size cannot be read: a
-- representative fixture (the game's default chat size), never the player's size.
ChatPanel.FIXTURE_TEXT = 14

-- Daylight UI's chat text size in its units, the one its own rows and tab menu show
-- (DaylightUI_Chat/Chat.lua:136-141): the saved "Chat text size" when above 0 (public
-- API.GetSetting), else the size its message frame draws at now (public API.ChatLines("main"),
-- read only), which is the game's own size Daylight UI follows while the setting is 0. nil when
-- neither reads.
function ChatPanel.TextSize()
    local size = Daylight.Chat.Setting("textSize")
    if type(size) == "number" and size > 0 then return size end
    local lines = Daylight.Chat.Lines()
    size = lines and lines.GetFont and select(2, lines:GetFont()) or nil
    if type(size) == "number" and size > 0 then return math.floor(size + 0.5) end
    return nil
end

-- Daylight UI's chat text: { font, size (px at local scale 1), outline, fixture }. The size is
-- ChatPanel.TextSize; fixture is true when it reads nil and FIXTURE_TEXT stands in.
function ChatPanel.LineText()
    local size = ChatPanel.TextSize()
    local fixture = size == nil
    if fixture then size = ChatPanel.FIXTURE_TEXT end
    return { font = ChatPanel.Font(), size = px(size), outline = Daylight.Chat.Setting("outline") == true and "OUTLINE" or "",
        fixture = fixture }
end

-- The tab labels' and unread counts' text at local scale s: the labels in Daylight UI's chat
-- font at its tab text size; the counts in unreadFont (PenUltimate UI's General numbers font, chat
-- contract 4.3) at unreadSize, PenUltimate UI's own (Daylight UI has no unread count text).
function ChatPanel.TabText(st, s)
    local tabSize = Daylight.Chat.Setting("tabSize")
    tabSize = type(tabSize) == "number" and tabSize or 13
    return { font = ChatPanel.Font(), size = math.max(4, Layout.Px(px(tabSize), s)) },
        { font = st.unreadFont or Style.TYPE.numbers.font, size = math.max(4, Layout.Px(st.unreadSize, s)) }
end

-- The unread count's color and opacity (D22): the class color unless the player chose Daylight
-- UI's accent or a custom color. Those two are lightened until they read on the header; the
-- player's own color stays as picked.
function ChatPanel.UnreadLook(st)
    local own = st.unreadSource == "custom" and st.unreadColor
    if type(own) ~= "table" then
        own = st.unreadSource == "accent" and { Style.Color("accent") } or Style.Accent()
        own = Style.Readable(own, Style.HeaderGrounds(st[ChatPanel.RAIL_PREFIX .. "rail.color"]))
    end
    return own, st.unreadAlpha or 1
end

-- Colors unread count fs with st's look. It writes only when the color, the opacity or the
-- count's showing changed since its last write, so an idle pass writes nothing.
local inked = setmetatable({}, { __mode = "k" })
function ChatPanel.InkUnread(fs, st, showing)
    if not showing then
        inked[fs] = nil
        return
    end
    local c, a = ChatPanel.UnreadLook(st)
    local was = inked[fs]
    if was and was[1] == c[1] and was[2] == c[2] and was[3] == c[3] and was[4] == a then return end
    inked[fs] = { c[1], c[2], c[3], a }
    Render.TextColor(fs, c, a)
end

-- The px Daylight UI's typing box draws its text at, at local scale s: Daylight.Chat.InputSize, else the lines'.
function ChatPanel.InputText(s)
    local size = Daylight.Chat.InputSize()
    return Layout.Px(size and px(size) or ChatPanel.LineText().size, s)
end

-- The typing field's height in px at local scale s: its own, or more where the text needs it.
function ChatPanel.FieldHeight(s)
    local F = Construct.CHAT.field
    return math.max(Layout.Px(F.height, s), math.ceil(ChatPanel.InputText(s) * F.room) + 2 * Style.CHAT.fieldLineSize)
end

local inst                  -- { store, win, side, area, paint, claimsInputs, hooks, art, input, fieldOn, strip }

-- == Settings ==

function ChatPanel.Store()
    local store = Layout.Store(ChatPanel.KEY)
    if not store then return nil end
    return Layout.Fill(store, ChatPanel.DEFAULTS, ChatPanel.FOLLOW)
end

local draft = Layout.Drafts(function(s) Layout.Fill(s, ChatPanel.DEFAULTS, ChatPanel.FOLLOW) end)

-- The chat's settings for the Settings page: the window's, else as it would draw them once made
-- (Layout.Drafts), which saves nothing. Then the saved table alone, or nil, and the table an edit
-- goes into, made when none is saved.
function ChatPanel.Settings() return inst and inst.store or draft(ChatPanel.KEY) end
function ChatPanel.Saved() return inst and inst.store or Layout.Peek(ChatPanel.KEY) end
function ChatPanel.Edit() return inst and inst.store or ChatPanel.Store() end

-- == Daylight UI's chat art ==
--
-- While PenUltimate UI draws the chat, Daylight UI's chat art is hidden by drawing only. No setting is
-- held or written for it (owner, 2026-12-14; docs/tasks/p1-chat-art-hide.yaml).
--
-- - The shells of the corner panel, the second panel and every window's own panel (parts panel,
--   side, floats) are hidden. Each shell carries its border, corners, background, shadow and
--   glow, and Daylight UI never shows a chat shell itself (Style.lua 1258-1364, 2550), so a
--   hidden shell stays hidden through its repaints.
-- - Both panes' accent top lines, both rules under the tabs and the conversation card's accent
--   line are set to alpha 0. Daylight UI colors them and never sets their alpha (Box.lua
--   1528-1529, 1812-1816; Convo.lua 227-228, 277-278). The three accent lines are hidden too,
--   because a gradient accent draws through alpha 0 in the client.
-- - While PenUltimate UI's field holds the typing box, every input shell is hidden and set to alpha 0.
--   The shell lies over the field, and a gradient on it draws through alpha 0. No channel is read.
--
-- Each piece is covered after every chat paint, after each paint pass once every painter has
-- run, after a new painter's first paint, after Daylight UI dresses a window (each pass, and as a
-- window or typing box is made) and after the conversation card opens. Each shell's shown state
-- is kept the first time. Each alpha to give back is the piece's own, or the last one another
-- painter drew over PenUltimate UI's 0.

local shells = {}           -- shell or accent line -> whether it was shown before PenUltimate UI hid it
local hidden = {}           -- piece -> the alpha to give back

local function plain(v)
    local f = rawget(_G, "issecretvalue")
    return type(v) == "number" and not (f and f(v))
end

local function hideShell(s)
    if type(s) ~= "table" or not (s.Hide and s.IsShown) then return end
    if shells[s] == nil then shells[s] = s:IsShown() == true end
    s:Hide()
end

local function showShell(s)
    if shells[s] ~= nil then s:SetShown(shells[s]) end
    shells[s] = nil
end

local function showShells()
    for s, was in pairs(shells) do s:SetShown(was) end
    wipe(shells)
end

-- Sets piece to alpha 0. An alpha that no longer reads PenUltimate UI's 0 was drawn by another
-- painter since, and becomes the one to give back.
local function hide(piece)
    if type(piece) ~= "table" or not (piece.SetAlpha and piece.GetAlpha) then return end
    local a = piece:GetAlpha()
    if hidden[piece] == nil or not plain(a) or a ~= 0 then hidden[piece] = a end
    piece:SetAlpha(0)
end

-- Gives each alpha back where the piece still reads PenUltimate UI's 0. A piece another painter drew
-- since keeps what it drew.
local function unhide()
    for piece, a in pairs(hidden) do
        local now = piece:GetAlpha()
        if plain(now) and now == 0 then piece:SetAlpha(a) end
    end
    wipe(hidden)
end

-- Covers every piece of Daylight UI's chat art in parts.
local function cover(parts)
    if type(parts) ~= "table" or not inst then return end
    hideShell(parts.panel)
    hideShell(parts.side)
    if type(parts.floats) == "table" then
        for _, s in ipairs(parts.floats) do hideShell(s) end
    end

    -- Daylight UI paints the accent lines with SetGradient on a gradient accent, and the client
    -- draws a gradient at its colors' alpha under SetAlpha(0) (DaylightUI_Chat/Box.lua 364-366),
    -- so each line is hidden as a shell is. Only Box.Dress and Convo.Open show them, and a cover
    -- follows each.

    hideShell(parts.boxTopLine)
    hideShell(Daylight.Chat.SideTopLine())
    hideShell(Daylight.Chat.CardLine())
    hide(parts.boxTopLine)
    hide(Daylight.Chat.SideTopLine())
    hide(parts.rule)
    hide(Daylight.Chat.SideRule())
    hide(Daylight.Chat.CardLine())
    for _, shell in ipairs(type(parts.inputs) == "table" and parts.inputs or {}) do
        if inst.fieldOn then
            hideShell(shell)
            hide(shell)
        else
            showShell(shell)
        end
    end
end

-- == The chat's state ==
--
-- One pure function, ChatPanel.Want, says what PenUltimate UI's chat should be from plain facts
-- (ChatPanel.Facts). One executor, reconcile, makes the pieces match it, and it is the only code
-- that takes, releases, shows or hides any of them: the paint claim, the three hooks, the two
-- holds, the shells and cleared alphas, PenUltimate UI's window, the field and the game's typing box,
-- the tabs and the icons. It never runs inside one of Daylight UI's callbacks. A callback
-- records what it saw, hides PenUltimate UI's own frames when the chat must stand down, and asks for
-- a run on the next frame (request). So no me.Override, API.Off, unhook or paint call of
-- PenUltimate UI's nests inside one of Daylight UI's.
--
-- - "taken": PenUltimate UI draws the chat. Every other state draws and holds nothing of PenUltimate UI's,
--   so Daylight UI's chat is whole, as with PenUltimate UI's chat off.
-- - "off": the chat switch is off, PenUltimate UI is off or Daylight UI's chat is gone.
-- - "classic": Daylight UI's chat is not on its Daylight style, by its setting or controller
--   mode (internal Box.On, which places the game's typing box), or its box is not drawn in that
--   style yet (in a fight Daylight UI redraws at the fight's end, Core.lua 1001-1004).
-- - "refused": Daylight UI refused a piece the take needs, or another plugin stands in for the
--   chat (me.StandIn "chat").
-- - "lost": a piece was ended from outside: the paint, a hook, or the background hold, which the
--   player's own change or another plugin's write ends (API.lua 3004-3013; their value stands).
--
-- "refused" and "lost" stay until the chat switch goes off (PenUltimate UI or its chat switched off),
-- Daylight UI's chat stops being available (its module off or its holder gone), or the UI
-- reloads. Nothing retakes on a timer. The state table and its tests are in the task file.

local state, because = "off", nil
local sticky                -- { reason = "refused" | "lost", item } until the switch goes off
local fieldBlock            -- "yielded" or "refused": the field stays off until the switch goes off
local us                    -- PenUltimate UI's name in Daylight UI's hold list (HeldBy), once read
local drawing = false       -- the executor's target is taken: the callbacks cover the art
local concealed = false     -- a callback hid PenUltimate UI's own frames until the next run

-- Holds Daylight UI's "Chat background" on while PenUltimate UI draws the chat: PenUltimate UI's tabs and
-- icons and Daylight UI's whisper tiles live on the panel it shows (owner, 2026-12-03). A plain
-- scalar with no side copy; Daylight UI keeps the player's value and puts it back on release.
ChatPanel.ART_HOLDS = { panelShown = true }

-- Whether PenUltimate UI's chat is switched on: PenUltimate UI on, its chat module on, Daylight UI's chat up.
local function wanted()
    return ns.ModuleOn("chat") and Daylight.Available("chat")
        and Daylight.Chat.Holder() ~= nil
end

-- The facts ChatPanel.Want reads, all plain: switch (the chat switch on and Daylight UI's chat
-- available), classic (Daylight UI's chat off its drawn Daylight style), standIn (another plugin
-- stands in for the chat; PenUltimate UI never does), refused and lost (the sticky reason's item) and
-- field (the field not yielded or refused).
function ChatPanel.Facts()
    local on = wanted()
    return {
        switch = on,
        classic = on and (Daylight.Chat.Classic() or not Daylight.Chat.Drawn()),
        standIn = on and Daylight.Chat.StoodIn(),
        refused = sticky and sticky.reason == "refused" and sticky.item or nil,
        lost = sticky and sticky.reason == "lost" and sticky.item or nil,
        field = fieldBlock == nil,
    }
end

-- The state PenUltimate UI's chat should be in for facts f: { state, item, field }. Pure.
function ChatPanel.Want(f)
    if not f.switch then return { state = "off" } end
    if f.refused then return { state = "refused", item = f.refused } end
    if f.lost then return { state = "lost", item = f.lost } end
    if f.standIn then return { state = "refused", item = "standin" } end
    if f.classic then return { state = "classic", item = "classic" } end
    return { state = "taken", field = f.field == true }
end

-- Whether Daylight UI holds chat setting key at value for PenUltimate UI: the value reads back and
-- Daylight UI's hold list names PenUltimate UI. Before PenUltimate UI's name is read the value decides.
local function holding(key, value)
    if Daylight.Chat.Setting(key) ~= value then return false end
    return not us or Daylight.HeldBy("Chat", key) == us
end

-- Reads PenUltimate UI's name off a hold it just took.
local function learn(key)
    if us then return end
    local who = Daylight.HeldBy("Chat", key)
    if type(who) == "string" then us = who end
end

-- The invariant of "taken": true, or false and the first piece missing: "paint", "dress",
-- "card", "pass", "background", "input" (the input position while the field is on) or
-- "classic".
function ChatPanel.Invariant()
    if not inst then return false, "off" end
    if not Daylight.Alive(inst.paint) then return false, "paint" end
    local h = inst.hooks or {}
    for _, name in ipairs({ "dress", "card", "pass" }) do
        if not Daylight.Alive(h[name]) then return false, name end
    end
    for key, value in pairs(ChatPanel.ART_HOLDS) do
        if not (inst.art and inst.art[key] and holding(key, value)) then return false, "background" end
    end
    if inst.fieldOn and not (inst.input and holding(ChatPanel.INPUT_AT, ChatPanel.INPUT_VALUE)) then return false, "input" end
    if Daylight.Chat.Classic() or not Daylight.Chat.Drawn() then return false, "classic" end
    return true
end

-- == The window ==

local function round(n) return math.floor(n + 0.5) end

-- The window's sizes in px as drawn at local scale s: Construct.ChatFrame's header and message
-- insets (the tab row is the larger of the configured row and its label), the corner legs, runs
-- and weights (whole physical px, unscaled), the tab padding and the field's place. strip (on
-- unless false) keeps the field's strip below the message area: the field's height and its
-- bottom inset, so the field never covers the lines (ledger 1.9ah, until Daylight UI has a
-- message-area inset).
function ChatPanel.Geometry(st, s, strip)
    local C, P = Construct.CHAT, function(n) return Layout.Px(n, s) end
    local tab = ChatPanel.TabText(st, s)
    local g = Construct.ChatFrame({ pad = P(st.pad), tabRow = P(st.tabRow or C.tabRow), need = tab.size + 2 * C.indicator,
        tabOffset = P(C.tabOffset), padX = P(st.padX or C.padX), msgTop = P(C.msgTop), msgBottom = P(C.msgBottom) })
    g.primaryLeg, g.secondaryLeg = P(st.primaryV), P(st.secondaryV)
    g.reach, g.secondaryReach = st.reach, st.secondaryReach
    g.primaryW = math.max(1, math.floor((st.cornerWeight or C.primary) + 0.5))
    g.secondaryW = math.max(1, math.floor((st.cornerWeight2 or C.secondary) + 0.5))
    g.tabPad, g.unreadGap = P(st.tabPad or C.tabPad), P(C.unreadGap)
    g.strip = strip ~= false and ChatPanel.FieldHeight(s) + P(C.field.inset) or 0
    g.bottom = g.bottom + g.strip
    return g
end

-- == The rail over Daylight UI's tab row ==
--
-- Daylight UI's tab strip clips its children 8 units above a 24-unit row (DaylightUI_Chat/Box.lua:46,
-- 836-841), too low for a tall rail. So the rail's tabs are children of the row the strip is in,
-- which shows, fades and moves with the panel and clips nothing.

-- The rectangle a panel's tab row shows its children in: the intersection of every clip
-- among the row and its ancestors, as screen px l, r, t, b. side picks the second panel's
-- row. false when nothing clips it; nil when there is no strip or a clip can't be read.
function ChatPanel.ClipRect(side)
    local strip = Daylight.Chat.Strip(side == true)
    if not strip then return nil end
    local l, r, t, b
    local f = strip:GetParent()
    while f do
        if f.DoesClipChildren and f:DoesClipChildren() then
            local fl, fr, ft, fb = Geometry.ScreenRect(f)
            if not fl then return nil end
            l, r = math.max(l or fl, fl), math.min(r or fr, fr)
            t, b = math.min(t or ft, ft), math.max(b or fb, fb)
        end
        f = f.GetParent and f:GetParent() or nil
    end
    if not l then return false end
    return l, r, t, b
end

-- The left and right ends of a panel's tab strip where it shows, screen px; nil when they can't be read.
-- Daylight UI's header icons come after the right one.
function ChatPanel.StripSpan(side)
    local strip = Daylight.Chat.Strip(side == true)
    local l, r = ChatPanel.ClipRect(side)
    if l == nil then return nil end
    local sl, sr = Geometry.ScreenRect(strip)
    if not sl then return nil end
    if l then return math.max(l, sl), math.min(r, sr) end
    return sl, sr
end

-- How far above the top of area, a panel's lines' spot, its tab row's clip reaches, px (whole,
-- down). side picks the second panel. false when nothing clips the row; nil when the clip can't
-- be read (no strip yet, not laid out, a clip that doesn't start at the lines' top).
function ChatPanel.Room(area, side)
    if not area then return nil end
    local _, _, at = Geometry.ScreenRect(area)
    if not at then return nil end
    local l, _, t, b = ChatPanel.ClipRect(side)
    if not l then return l end
    if b - at > 0.5 then return nil end
    return math.floor(t - at + 0.01)
end

-- The room of the default placement at local scale s for a label needing need px: the side
-- that is safe while the clip can't be read.
function ChatPanel.SafeRoom(s, need)
    local R = Style.WINDOW_RAIL
    local D = ChatPanel.Draw
    return D(R.pad, s) + D(R.gap, s) + math.max(D(R.tab.chat, s), need)
end

-- The px a stored rail size n draws at local scale s. The window, its limits and its sliders
-- all round through this.
function ChatPanel.Draw(n, s) return math.max(0, round(n * s)) end

-- The largest whole stored value that draws at most px px at local scale s (ChatPanel.Draw).
function ChatPanel.Stored(px, s)
    if px <= 0 then return 0 end
    local n = math.floor((px + 1) / s) + 1
    while n > 0 and ChatPanel.Draw(n, s) > px do n = n - 1 end
    return n
end

-- The rail's tab, gap and pad, px, from stored values tab, gap and pad, drawn inside room px
-- at local scale s for a label needing need px. Each is held to its limit, the largest stored
-- value that fits, before it is rounded, so a value past the limit draws as the limit does.
-- The pad gives way to the label, the rail's height to the pad, the gap to both. Returns the
-- drawn tab, gap and pad and the limits { tab, gap, pad }.
function ChatPanel.RailFit(tab, gap, pad, need, room, s)
    local D, S = ChatPanel.Draw, ChatPanel.Stored
    local limits = { pad = S(room - need, s) }
    local p = D(math.min(pad, limits.pad), s)
    limits.tab = S(room - p, s)
    local t = math.min(math.max(need, D(math.min(tab, limits.tab), s)), math.max(0, room - p))
    limits.gap = S(room - p - t, s)
    return t, D(math.min(gap, limits.gap), s), p, limits
end

-- The rail window's sizes in px at local scale s from its values v (ChatPanel.RailValues), in
-- the shape ChatPanel.Geometry gives: the rail is the tab row at the window's top and the body
-- pads the lines by pad. A tab label taller than the rail grows it to the label and 1 px above
-- and below, as the tonal row grows; g.values are the values drawn, with that rail. strip (on
-- unless false) adds the field's strip to the body below the lines, as the tonal window does:
-- the field sits 7 px in from the body's sides and bottom (ChatPanel.FieldGeometry). The
-- rounding is Construct.RailWindow's.
-- room (px at s, optional) is how far above the lines' top the rail's tabs may reach and stay
-- inside Daylight UI's clip (ChatPanel.Room). Over it, the gap gives way first, then the rail's
-- height down to its label, then the pad (ChatPanel.RailFit). The stored values never change;
-- g.limits holds each one's largest stored value that draws inside the room.
function ChatPanel.RailGeometry(st, s, strip, v, room)
    v = v or ChatPanel.RailValues(st)
    local C, P = Construct.CHAT, function(n) return Layout.Px(n, s) end
    local tab = ChatPanel.Draw(v.tab, s)
    local need = ChatPanel.TabText(st, s).size + 2 * C.indicator
    local grown = tab > 0 and need > tab
    if grown then tab = need end
    local gap = tab > 0 and ChatPanel.Draw(v.gap, s) or 0
    local pad = ChatPanel.Draw(v.pad, s)
    local limits
    if tab > 0 and room then
        local was = tab .. "," .. gap .. "," .. pad
        tab, gap, pad, limits = ChatPanel.RailFit(v.tab, v.gap, v.pad, need, room, s)
        grown = grown or was ~= tab .. "," .. gap .. "," .. pad
    end
    if grown then
        local drawn = {}
        for k, x in pairs(v) do drawn[k] = x end
        drawn.tab, drawn.gap, drawn.pad = tab / s, gap / s, pad / s
        v = drawn
    end
    local g = { look = "rail", values = v, tab = tab, gap = gap, pad = pad, left = pad, right = pad, tabTop = 0,
        tabRow = tab, tabLeft = 0, tabRight = 0, header = tab, unreadGap = P(C.unreadGap), room = room,
        limits = limits }
    g.strip = strip ~= false and ChatPanel.FieldHeight(s) + P(C.field.inset) or 0
    g.top = tab + gap + pad
    g.bottom = g.strip + pad
    return g
end

-- The field's place in px from the window's top left: inset from its left and right, and from its bottom unless under says how far.
function ChatPanel.FieldGeometry(W, H, s, under)
    local F = Construct.CHAT.field
    local inset, h = Layout.Px(F.inset, s), ChatPanel.FieldHeight(s)
    return { x = inset, y = H - (under or inset) - h, w = math.max(1, W - 2 * inset), h = h, pad = Layout.Px(F.pad, s),
        edge = math.min(Layout.Px(F.edge, s), inset), scale = s }
end

-- The dark shade of highlight c, kept while c stays.
local shadeKey, shade
local function shadeOf(c)
    local key = c[1] .. ":" .. c[2] .. ":" .. c[3]
    if key ~= shadeKey then shadeKey, shade = key, Style.Dusk(c, Style.CHAT.fieldShade) end
    return shade
end

-- Whether the player gave the typing box a color of its own.
function ChatPanel.FieldOwnColor(st)
    local c, d = st["field.typing"], ns.Palette.Of(ChatPanel.DEFAULTS["field.typing"])
    return c[1] ~= d[1] or c[2] ~= d[2] or c[3] ~= d[3]
end

-- The typing field's look from settings st. Its highlight is the class color unless the player chose a custom one (D16).
-- typing: the ground, which is the highlight's own dark shade over the look's ground, or the color the player gave the box.
function ChatPanel.FieldLook(st)
    local own = st["field.source"] == "custom" and st["field.color"]
    local color = type(own) == "table" and own or Style.Accent()
    return { color = color, line = st["field.line"], size = st["field.lineSize"], rest = st["field.rest"],
        typing = ChatPanel.FieldOwnColor(st) and st["field.typing"] or Style.Mix(st["field.typing"], shadeOf(color), st["field.wash"]),
        alpha = st["field.alpha"], edge = st["field.edge"], tag = st["field.tag"] }
end

-- The header band window's own strokes: Daylight UI's accent.
local function accent() return { Style.Color("accent") } end

local function draw(win, W, H, g, st, acc)
    win.w, win.h, win.geo, win.values = W, H, g, nil
    local f = win.frame
    f:SetSize(Geometry.Px(f, W), Geometry.Px(f, H))
    local back, art = Construct.ChatWindow(W, H, g, { background = st.background * st.overall,
        border = st.borderOn and st.borderOpacity * st.overall or 0, support = st.support * st.overall,
        tints = Style.WindowTints(), architecture = st.architecture * st.overall, secondaryAlpha = Style.CHAT.secondary })
    local list = Style.ChatContext(acc)
    for _, it in ipairs(back) do list[#list + 1] = it end
    for _, it in ipairs(art) do list[#list + 1] = it end
    Render.Execute(win.back, list)
    Render.Execute(win.art, list)
    if win.rail then Panel.RailAway(win.rail) end
end

-- The rail look: the tonal art cleared and a Panel.RailWindow, a child of the window's frame,
-- placed round the content rect, the lines (mw by mh px) and the field's strip, measured from
-- anchor, the lines' spot. The lines are never moved. The window takes the holder's
-- BACKGROUND strata, under the lines Daylight UI draws in LOW (DaylightUI_Chat/Chat.lua:447,
-- Box.lua:1304).
local function drawRail(win, W, H, g, v, s, anchor, mw, mh)
    win.w, win.h, win.geo, win.values, win.scale = W, H, g, v, s
    local f = win.frame
    f:SetSize(Geometry.Px(f, W), Geometry.Px(f, H))
    Render.Execute(win.back, {})
    Render.Execute(win.art, {})
    if not win.rail then win.rail = Panel.RailWindow(f, { level = f:GetFrameLevel() }) end
    Panel.RailPaint(win.rail, { values = v, scale = s, anchor = anchor,
        content = { x = 0, y = 0, w = mw, h = mh + g.strip } })
end
ChatPanel.DrawRail = drawRail

-- A chat window's frames on parent: { frame, back, art, o, w, h, geo }. The workspace's sample
-- draws one too, with ChatPanel.DrawWindow.
function ChatPanel.NewWindow(parent, name)
    local f = CreateFrame("Frame", name, parent)
    f:EnableMouse(false)
    local win = { frame = f, o = {}, w = 1, h = 1 }
    win.back = Render.NewView(f, { id = "back", level = f:GetFrameLevel() })
    win.art = Render.NewView(f, { id = "art", level = f:GetFrameLevel() + 6 })
    return win
end

-- Draws a window round a message area mw by mh px with the settings st at local scale s.
function ChatPanel.DrawWindow(win, mw, mh, st, s, acc)
    local g = ChatPanel.Geometry(st, s)
    local W, H = mw + g.left + g.right, g.top + mh + g.bottom
    draw(win, W, H, g, st, acc or accent())
    return g
end

-- == The window's geometry ==

-- Geometry g with a smaller gap under the typing field, down to the field's edge, where the window would end below holder.
-- g.under: that gap in px.
local function tuck(g, area, holder, s)
    if g.strip <= 0 then return end
    local _, _, _, foot = Geometry.ScreenRect(area)
    local _, _, _, low = Geometry.ScreenRect(holder)
    if not (foot and low) then return end
    local F = Construct.CHAT.field
    local inset = Layout.Px(F.inset, s)
    local cut = math.min(math.ceil(g.bottom - (foot - low) - 1e-3), inset - Layout.Px(F.edge, s))
    if cut <= 0 then return end
    g.strip, g.bottom, g.under = g.strip - cut, g.bottom - cut, inset - cut
end

-- The window round area, the lines' spot, for settings st at local scale s: { w, h, geo, values,
-- scale, mw, mh, read }. mw and mh are the area's px (unit is a px in the window's units), values the
-- rail look's, read whether Daylight UI's tab strip gave the room its rail has. side: the second panel's.
-- holder: Daylight UI's holder, which the window ends inside. Nil while the chat is off, when the lines are not where the window would put them.
local function plan(st, area, s, unit, strip, side, holder)
    local p = { scale = s, read = false }
    p.values = ChatPanel.Look(st) == "rail" and ChatPanel.RailValues(st) or nil
    local room
    if p.values then
        room = ChatPanel.Room(area, side)
        p.read = room ~= nil and room ~= false
        if room == nil then room = ChatPanel.SafeRoom(s, ChatPanel.TabText(st, s).size + 2 * Construct.CHAT.indicator) end
        room = room or nil
    end
    local g = p.values and ChatPanel.RailGeometry(st, s, strip, p.values, room) or ChatPanel.Geometry(st, s, strip)
    if holder then tuck(g, area, holder, s) end
    p.geo, p.mw, p.mh = g, round((area:GetWidth() or 0) / unit), round((area:GetHeight() or 0) / unit)
    p.w, p.h = p.mw + g.left + g.right, g.top + p.mh + g.bottom
    return p
end

-- The window as a Settings page describes it: the live one while PenUltimate UI draws the chat, else the one
-- it would draw round Daylight UI's lines now, with where it would be (rect: l, r, t, b in screen px)
-- in place of a frame. Nil while Daylight UI's chat is not there. Reads only.
function ChatPanel.Shown()
    if drawing then return inst and inst.win end
    local holder = Daylight.Chat.Holder()
    local area = holder and (inst and inst.area or Daylight.Chat.Lines() or holder)
    if not area then return nil end
    local l, _, t = Geometry.ScreenRect(area)
    if not l then return nil end
    local p = plan(ChatPanel.Settings(), area, Layout.Scale(holder), Geometry.Px(holder, 1), true)
    l, t = l - p.geo.left, t + p.geo.top
    p.rect = { l, l + p.w, t, t - p.h }
    return p
end

-- == Requests ==
--
-- request() asks for one run of the executor at the next frame (C_Timer.After 0, which the
-- client runs from its own frame update, outside every addon's call). Requests coalesce to one
-- run. A request during a run runs once more after it; past MAX_RUNS in a row the rest waits for
-- the next frame. The executor runs only from that timer, the follow's ticker and the end of a
-- fight. Every other entry, PenUltimate UI's own controls included, asks: a control runs inside
-- Daylight UI's widget callback, so it must never run the executor itself.

local reconcile             -- forward: the executor
local running, more, scheduled = false, false, false
ChatPanel.MAX_RUNS = 8

local function serve()
    scheduled = false
    reconcile()
end

local function request()
    if running then
        more = true
        return
    end
    if scheduled then return end
    scheduled = true
    C_Timer.After(0, serve)
end

-- == PenUltimate UI's own frames ==

-- Hides PenUltimate UI's window, field, tabs and icons at once, touching no Daylight UI call. A
-- callback runs this when the chat must stand down, so the one frame before the executor's run
-- shows none of them; the executor shows them again if it takes the chat.
local function hideOwn()
    if not inst then return end
    concealed = true
    inst.win.frame:Hide()
    if inst.side then inst.side.frame:Hide() end
    ns.ChatField.Conceal()
    ns.ChatTabs.Conceal()
    if ns.ChatIcons then ns.ChatIcons.Conceal() end
    ns.ChatName.Stop()
end

-- == Callbacks ==
--
-- Each records what it saw and asks for a run. While the executor's target is taken it covers
-- Daylight UI's art again: Hide and SetAlpha on Daylight UI's own pieces, no Daylight UI call.

-- In a callback: hides PenUltimate UI's own frames when the chat must stand down now (its style
-- left Daylight, the paint ended, the background written off), and asks for a run. Inside the
-- executor's own run the callback comes from its own step, and the run looks again itself.
local function noticed()
    if running then
        more = true
        return
    end
    if drawing and inst and not concealed then
        local w = ChatPanel.Want(ChatPanel.Facts())
        local dead = inst.paint ~= nil and not Daylight.Alive(inst.paint)
        local back = inst.art and inst.art.panelShown and Daylight.Chat.Setting("panelShown") ~= true
        if w.state ~= "taken" or dead or back then hideOwn() end
    end
    request()
end

local function covering()
    return drawing and not concealed and inst ~= nil and Daylight.Alive(inst.paint)
end

-- The chat paint's callback, after each of Daylight UI's chat paints.
local function painted(_, parts)
    ChatPanel.cleared = (ChatPanel.cleared or 0) + 1
    ChatPanel.lastParts = parts
    if type(parts) ~= "table" or not inst then return end
    if type(parts.area) == "table" and parts.area.GetWidth then inst.area = parts.area end
    if covering() then cover(parts) end
    noticed()
end
ChatPanel.Clear = painted

-- After each window Daylight UI dresses, each card it opens and each paint pass once every
-- painter has run (the hooks), after a painter starts or stops (PluginsChanged), after a
-- stand-in is taken or given back (StandInChanged) and after the game's controller mode turns on
-- or off (PadChanged: Box.On reads it at once, so the chat leaves or meets Classic then).
local function seen()
    -- PenUltimate UI's own hooks and its group aura painter claim nothing and paint no chat piece.
    if Daylight.OwnPaintStarting() then return end
    if covering() then cover(Daylight.Chat.Parts()) end
    noticed()
end

-- The settings listener. The chat switch going off clears refused and lost. Any other chat
-- setting is Daylight UI's own (size, text, tabs): PenUltimate UI's window is redrawn round its lines
-- at once, drawing only, and the run follows. The speech bubbles are no part of the window.
local function onSetting(scope, path)
    if scope == "Chat" and type(path) == "string" and path:find("^bubble") then return end
    if scope == "PenUltimateUI" and (path == "party.enabled" or path == "raid.enabled") then return end
    if scope == "PenUltimateUI" and (path == "enabled" or path == "chat.enabled") and not wanted() then
        sticky, fieldBlock = nil, nil
        hideOwn()
    end
    if scope == "Chat" and not running and drawing and not concealed then ChatPanel.Layout() end
    if scope == "Chat" or scope == "PenUltimateUI" then noticed() end
end

local listening = false
local fightLaid             -- Daylight UI's input position when the fight began
local function listen()
    if listening then return end
    listening = true
    if ns.me and ns.me.On then ns.me.On("SettingChanged", onSetting) end
    Daylight.OnPluginsChanged(seen)
    Daylight.OnStandIn(function(what) if what ~= "party" and what ~= "raid" then seen() end end)
    Daylight.OnPadChanged(seen)
    C_Timer.NewTicker(ChatPanel.TICK, function() reconcile() end)

    -- Daylight UI redraws a style changed in a fight at the fight's end. The input position it
    -- laid out when the fight began stays laid out until then.

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            fightLaid = Daylight.Chat.Setting(ChatPanel.INPUT_AT)
        else
            fightLaid = nil
            request()
        end
    end)
end

-- == The pieces ==

local HOOKS = {
    { "dress", Daylight.Chat.OnDress },
    { "card", Daylight.Chat.OnCard },
    { "pass", Daylight.Chat.OnPainted },
}

local function owns(inputs)
    return inputs and { "panel", "boxTopLine", "inputs" } or { "panel", "boxTopLine" }
end

-- Ends handle h (a hold of chat setting key, or a paint or hook) and says whether it is gone.
-- A hold no longer PenUltimate UI's (the player's write ended it) is forgotten, never released, so
-- their value stands. One Daylight UI still runs is kept and tried again on the next run.
local stuck = false
local function ended(h, key, value)
    if key then
        if us and Daylight.HeldBy("Chat", key) ~= us then return true end
        if not us and Daylight.Chat.Setting(key) ~= value then return true end
        Daylight.Release(h)
        if us and Daylight.HeldBy("Chat", key) == us then
            stuck = true
            return false
        end
        return true
    end
    if not Daylight.Alive(h) then return true end
    if type(h) == "table" and h.hook then Daylight.Unhook(h) else Daylight.Release(h) end

    -- A handle that carries no mark cannot say it ended, so the release is taken as done.

    if type(h) == "table" and Daylight.Alive(h) then
        stuck = true
        return false
    end
    return true
end

local function releaseInput()
    if inst.input and ended(inst.input, ChatPanel.INPUT_AT, ChatPanel.INPUT_VALUE) then inst.input = nil end
end

-- == The follow ==

-- Has both windows drawn whole at the next follow.
local function redraw()
    inst.win.key = nil
    if inst.side then inst.side.key = nil end
end

-- Places and sizes window win round area, its lines' spot, and draws it when what it shows changed. True when
-- it was drawn. side: the second panel's.
local function lay(win, area, strip, side)
    local f, st = win.frame, inst.store
    local s = Layout.Scale(f)
    local p = plan(st, area, s, Geometry.Px(f, 1), strip, side, Daylight.Chat.Holder())
    local v, g, W, H = p.values, p.geo, p.w, p.h
    if v then win.read = p.read end
    local acc, fl = accent(), ChatPanel.FieldLook(st)
    local key = table.concat({ ChatPanel.Look(st), W, H, g.header, g.left, g.primaryLeg or "", g.secondaryLeg or "", g.primaryW or "",
        g.secondaryW or "", g.reach or "", g.secondaryReach or "", g.tabPad or "", st.background, st.support, st.architecture,
        st.overall, tostring(st.borderOn), st.borderOpacity, acc[1], acc[2], acc[3], tostring(area), tostring(Style.TitleBar),
        fl.color[1], fl.color[2], fl.color[3], fl.typing[1], fl.typing[2], fl.typing[3], fl.line,
        v and ChatPanel.RailKey(g.values) or "", g.room or "", g.limits and table.concat({ g.limits.tab,
        g.limits.gap, g.limits.pad }, ",") or "" }, "|")
    local drawn = key ~= win.key
    if drawn then
        win.key = key
        if v then drawRail(win, W, H, g, g.values, s, area, p.mw, p.mh) else draw(win, W, H, g, st, acc) end
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", area, "TOPLEFT", -Geometry.Px(f, g.left), Geometry.Px(f, g.top))

    -- The client keeps the window, and the rail drawn over the same rect, on the screen. A
    -- padding or header that reaches past the holder slides the window in; the lines stay.

    if not f:IsClampedToScreen() then f:SetClampedToScreen(true) end
    if win.rail and not win.rail.frame:IsClampedToScreen() then win.rail.frame:SetClampedToScreen(true) end
    return drawn
end

-- The second panel's window, on Daylight UI's frame for that panel, so it shows, fades and moves with it.
-- Nobody types there, so it has no strip for the field.
local function followSide()
    local panel, area = Daylight.Chat.SidePanel()
    if not (panel and panel:IsVisible()) then return end
    if not inst.side then inst.side = ChatPanel.NewWindow(panel, "PenUltimateUIChatSide") end
    inst.side.frame:Show()
    lay(inst.side, area, false, true)
end

-- Places and sizes the window round the lines' spot, the public chat paint's area (Daylight UI's
-- lines frame before the first paint, its holder before the lines exist), at the window's local
-- scale, and fades it with the chat ("hides" modes float it away). The area holds still while
-- Daylight UI lifts the lines for its own footer, so the window does too. The lines are never
-- moved: the window grows out from them by the message padding, the rule and the header, and
-- below them by the field's strip while the field is wanted. Drawing only: a piece that must
-- change asks for a run.
function ChatPanel.Follow()
    if not (inst and drawing and not concealed) then return end
    local win = inst.win
    local holder = Daylight.Chat.Holder()
    if not (win and holder) then return end
    local f = win.frame
    if f:GetParent() ~= holder then
        f:SetParent(holder)
        f:SetFrameLevel(math.max(0, holder:GetFrameLevel() - 1))
    end
    if lay(win, inst.area or Daylight.Chat.Lines() or holder, inst.strip ~= false, false) and inst.fieldOn then
        local lines = Daylight.Chat.Lines()
        ns.ChatField.Place(f, ChatPanel.FieldGeometry(win.w, win.h, Layout.Scale(f), win.geo.under),
            { look = ChatPanel.FieldLook(inst.store), level = lines and lines.GetFrameLevel and lines:GetFrameLevel() + 2 or nil })
    end
    f:SetAlpha(Daylight.Chat.Float())
    followSide()

    -- The icons and the tabs follow the look and the rail's height; a change of either is the
    -- executor's, asked for here outside its own run.

    local bare = ChatPanel.RailBare()
    local icons = ns.ChatIcons and ChatPanel.Look(inst.store) == "rail" and not bare and Daylight.Chat.CanDrawIcons()
    local need = ns.ChatIcons and ns.ChatIcons.Draw()
    if ns.ChatIcons and (icons and not ns.ChatIcons.Holding(true) or not icons and ns.ChatIcons.Holding()) then
        need = true
    end
    if ns.ChatTabs.On() and ns.ChatTabs.Yielded() ~= bare then need = true end
    if need and not running then request() end
    ns.ChatTabs.Refresh()
    return need == true
end

-- Redraws the window now, drawing only. A piece the redraw changes (the icons, the tabs) is the
-- executor's, at the next frame (ChatPanel.Follow asks for it).
function ChatPanel.Layout()
    if not (inst and inst.win) then return end
    redraw()
    ChatPanel.Follow()
end

-- == The executor ==

-- Records a loss from outside: a piece PenUltimate UI holds that Daylight UI has ended. The input
-- position written by the player or another plugin yields the field and keeps the chat.
local function noticeLosses(on)
    if not (inst and on) or sticky then return end
    local item
    if inst.paint and not Daylight.Alive(inst.paint) then item = "paint" end
    for _, hk in ipairs(HOOKS) do
        local h = inst.hooks and inst.hooks[hk[1]]
        if not item and h and not Daylight.Alive(h) then item = hk[1] end
    end
    for key, value in pairs(ChatPanel.ART_HOLDS) do
        if not item and inst.art and inst.art[key] and not holding(key, value) then
            item = "background"
            inst.art[key] = nil
        end
    end
    if item then sticky = { reason = "lost", item = item } end
    if inst.input and not holding(ChatPanel.INPUT_AT, ChatPanel.INPUT_VALUE) then
        inst.input = nil
        fieldBlock = "yielded"
    end
end

-- Gives everything back: the icons and tabs, the input position before the typing box (so
-- Daylight UI places the box on its own spot for the player's position at once), the field,
-- the hooks, every shell as found, every alpha still PenUltimate UI's 0, the claim (so Daylight UI's
-- repaint and every other painter draw over it), the background hold and the window. A piece
-- Daylight UI will not let go stays recorded and is tried again on the next frame.
local quiet = false         -- the last give left nothing of PenUltimate UI's: the next can be skipped
local function give(w)
    if quiet and state == w.state and not stuck then
        because = w.item
        return
    end
    drawing = false
    hideOwn()
    if ns.ChatIcons then ns.ChatIcons.Off() end
    ns.ChatTabs.Stop()
    releaseInput()
    ns.ChatField.Off()
    inst.fieldOn = false
    if inst.hooks then
        for name, h in pairs(inst.hooks) do
            if ended(h) then inst.hooks[name] = nil end
        end
        if next(inst.hooks) == nil then inst.hooks = nil end
    end
    showShells()
    unhide()
    if inst.paint and ended(inst.paint) then inst.paint, inst.claimsInputs = nil, nil end
    if inst.art then
        for key, h in pairs(inst.art) do
            if ended(h, key, ChatPanel.ART_HOLDS[key]) then inst.art[key] = nil end
        end
        if next(inst.art) == nil then inst.art = nil end
    end
    if inst.win.rail then Panel.RailAway(inst.win.rail) end
    if inst.side and inst.side.rail then Panel.RailAway(inst.side.rail) end
    redraw()
    state, because = w.state, w.item
    quiet = not stuck
end

-- Takes the chat toward want w, one piece at a time, each verified after it is taken. A refusal
-- marks "refused" and asks for another run, which gives everything back. A callback that changed
-- the facts during a step ends this run; the next one starts from what is there.
local function take(w)
    drawing, quiet = true, false
    local function moved()
        noticeLosses(wanted())
        local got = ChatPanel.Want(ChatPanel.Facts())
        if got.state ~= w.state or got.field ~= w.field then
            more = true
            return true
        end
        return false
    end
    local function refuse(item)
        sticky = { reason = "refused", item = item }
        more = true
    end

    -- The background hold.

    inst.art = inst.art or {}
    for key, value in pairs(ChatPanel.ART_HOLDS) do
        if not inst.art[key] then
            local h = Daylight.Chat.Hold(key, value)
            if h then
                inst.art[key] = h
                learn(key)
            end
            if not (h and holding(key, value)) then return refuse("background") end
            if moved() then return end
        end
    end

    -- The hooks.

    inst.hooks = inst.hooks or {}
    for _, hk in ipairs(HOOKS) do
        if not inst.hooks[hk[1]] then
            local h = hk[2](seen)
            if not Daylight.Alive(h) then return refuse(hk[1]) end
            inst.hooks[hk[1]] = h
            if moved() then return end
        end
    end

    -- The claim, naming the inputs while the field holds the typing box.

    local function claim()
        if inst.paint and (inst.claimsInputs == true) == (inst.fieldOn == true) then return true end
        if inst.paint then
            unhide()
            if not ended(inst.paint) then return false end
            inst.paint = nil
        end
        inst.claimsInputs = inst.fieldOn == true
        local h = Daylight.Chat.Paint(painted, owns(inst.claimsInputs))
        if not Daylight.Alive(h) then
            refuse("paint")
            return false
        end
        inst.paint = h
        return not moved()
    end
    if not claim() then return end

    -- The window round the lines, shown, and the art covered.

    -- In a fight Daylight UI lays a changed input position out only at the fight's end
    -- (Core.lua 1006-1008). Unless its holder was laid out Under the panel when the fight began,
    -- the hold, the field and the window's strip wait for that moment.

    local field = w.field and (not InCombatLockdown() or fightLaid == ChatPanel.INPUT_VALUE)
    if concealed or inst.strip ~= field then redraw() end
    concealed = false
    inst.strip = field
    inst.win.frame:Show()
    ns.ChatTabs.Reveal()
    cover(Daylight.Chat.Parts())
    ChatPanel.Follow()

    -- The field: the input position held below the panel, then the game's typing box on its slot. Off,
    -- the input position goes back before the box.

    local win = inst.win
    if field and win.geo then
        if not inst.input then
            local h = Daylight.Chat.Hold(ChatPanel.INPUT_AT, ChatPanel.INPUT_VALUE)
            if h then
                inst.input = h
                learn(ChatPanel.INPUT_AT)
            end
            if not (h and holding(ChatPanel.INPUT_AT, ChatPanel.INPUT_VALUE)) then
                releaseInput()
                fieldBlock = "refused"
                more = true
                return
            end
            if moved() then return end
        end
        if not inst.fieldOn then
            local lines = Daylight.Chat.Lines()
            local on = ns.ChatField.Apply(win.frame, ChatPanel.FieldGeometry(win.w, win.h, Layout.Scale(win.frame), win.geo.under),
                { look = ChatPanel.FieldLook(inst.store), level = lines and lines.GetFrameLevel and lines:GetFrameLevel() + 2 or nil })
            if not on then
                releaseInput()
                fieldBlock = "refused"
                more = true
                return
            end
            inst.fieldOn = true
            if moved() then return end
        end
    elseif not field then
        releaseInput()
        if inst.fieldOn then ns.ChatField.Off() end
        inst.fieldOn = false
    end
    if not claim() then return end

    -- The tabs (Daylight UI's leave their strip; with no rail PenUltimate UI's step aside) and the
    -- header icons, then the window, tabs and icons drawn.

    local bare = ChatPanel.RailBare()
    if not ns.ChatTabs.On() then ns.ChatTabs.Start() end
    if ns.ChatTabs.On() then ns.ChatTabs.Yield(bare) end
    if moved() then return end
    if ns.ChatIcons then
        ns.ChatIcons.Sync(ChatPanel.Look(inst.store) == "rail" and not bare and Daylight.Chat.CanDrawIcons())
        if moved() then return end
    end
    ns.ChatName.Start()
    state, because = "taken", nil
    inst.win.frame:Show()
    ChatPanel.Follow()
    cover(Daylight.Chat.Parts())
end

local function once()
    stuck = false
    listen()
    if not inst then
        if not wanted() then
            state, because, sticky, fieldBlock = "off", nil, nil, nil
            return
        end
        local store = ChatPanel.Store()
        if not store then return end
        inst = { store = store }
        inst.win = ChatPanel.NewWindow(UIParent, "PenUltimateUIChat")
        inst.win.frame:Hide()
    end
    local on = wanted()
    if not on then sticky, fieldBlock = nil, nil end
    noticeLosses(on)
    local w = ChatPanel.Want(ChatPanel.Facts())
    if w.state == "refused" and not sticky then sticky = { reason = "refused", item = w.item } end
    if w.state == "taken" then take(w) else give(w) end
end

reconcile = function()
    if running then
        more = true
        return
    end
    running = true
    local n, was = 0, state
    repeat
        more = false
        n = n + 1
        once()
    until not more or n >= ChatPanel.MAX_RUNS
    running = false
    if state ~= was then ns.Shells.Stale("chat") end
    if more or stuck then request() end
end

-- == Lifecycle ==

-- Whether PenUltimate UI draws the chat now.
function ChatPanel.Wants() return state == "taken" and wanted() end

-- "taken", "classic", "refused", "lost" or "off".
function ChatPanel.State() return state end

-- Why PenUltimate UI's chat stands down, for the settings page, or nil while it draws or is off.
local WHY = {
    classic = "Daylight UI's chat is on its Classic style, which PenUltimate UI's window does not frame. "
        .. "PenUltimate UI's chat comes back with the Daylight style.",
    background = "Daylight UI's Chat background was turned off, so PenUltimate UI's chat stood down and Daylight UI's "
        .. "own chat shows. Switch PenUltimate UI chat off and on to draw it again; that turns the background back on.",
    paint = "Daylight UI ended or refused PenUltimate UI's hold on the chat's look (another addon may hold it), so "
        .. "Daylight UI's own chat shows. Switch PenUltimate UI chat off and on to try again.",
    hook = "Daylight UI refused a hook PenUltimate UI's chat needs, so Daylight UI's own chat shows. Switch "
        .. "PenUltimate UI chat off and on to try again.",
    standin = "Another addon draws Daylight UI's chat its own way, so PenUltimate UI's chat stood down. Switch "
        .. "PenUltimate UI chat off and on to try again once that addon lets go.",
}
WHY.dress, WHY.card, WHY.pass = WHY.hook, WHY.hook, WHY.hook
WHY.input = WHY.paint
function ChatPanel.Why()
    if state == "taken" or state == "off" then return nil end
    return WHY[because] or WHY[state]
end

-- Asks for a run on the next frame. The only way in from outside the chat: Daylight UI's module
-- callbacks (Options.lua), the tabs' and icons' watchers, and tests.
function ChatPanel.Request() request() end

-- Runs the executor at once, for Daylight.WatchImports only: the holds go back before Daylight UI reads its settings.
function ChatPanel.Settle() reconcile() end

-- Sets one of PenUltimate UI's chat settings and redraws PenUltimate UI's window, drawing only; nothing
-- is written to Daylight UI. A piece the redraw changes waits for the next frame's run. While
-- the chat is not taken the value is only stored, for the next take. False when it cannot be stored.
function ChatPanel.Set(key, value)
    local store = ChatPanel.Edit()
    if not store then return false end
    store[key] = value
    ChatPanel.Redraw()
end

-- Draws the stored settings again. Every setting lays the window out.
function ChatPanel.Redraw()
    if not inst then return end
    ChatPanel.Layout()
    ns.ChatName.Refresh()
end

-- A global value the window follows (Links.lua).
ns.Links.REDRAW[ChatPanel.KEY] = function(k, force)
    if not (inst and (force or ns.Links.Follows(ChatPanel.KEY, inst.store, k))) then return false end
    ChatPanel.Redraw()
    return true
end

-- Puts a group of PenUltimate UI's own settings back: "text" (the unread count's font, size, color
-- and opacity), "window" (the look and every rail window setting), "icons" (the header icons) or
-- "field" (the typing field's highlight).
local PARTS = { text = ChatPanel.TEXT_KEYS, window = ChatPanel.WINDOW_KEYS, icons = ChatPanel.ICON_KEYS,
    field = ChatPanel.FIELD_KEYS }
function ChatPanel.ResetPart(part)
    local keys = PARTS[part]
    local store = keys and ChatPanel.Edit()
    if not store then return end
    Layout.Reset(store, ChatPanel.DEFAULTS, keys)
    ChatPanel.Layout()
end

-- The largest stored value of rail setting name ("tab", "gap" or "pad") that the window
-- draws inside Daylight UI's tab strip, or nil when nothing bounds it.
function ChatPanel.RailLimit(name)
    local win = ChatPanel.Shown()
    local g = win and win.geo
    return g and g.look == "rail" and g.limits and g.limits[name] or nil
end

-- Why rail setting name's range stops short, for its control, or nil.
function ChatPanel.RailLimitReason(name)
    local hi = ChatPanel.RailLimit(name)
    if not hi then return nil end
    local set = ChatPanel.Settings()[ChatPanel.RAIL_PREFIX .. name]
    local why = ChatPanel.Shown().read and "the frame the chat is in cuts off the tabs above that"
        or "held to the default placement until Daylight UI's tab strip is laid out"
    if type(set) == "number" and set > hi then
        return ("Set to %s px, drawn at %d px: %s."):format(set, hi, why)
    end
    return ("Up to %d px: %s."):format(hi, why)
end

-- Whether the rail window draws no rail: its height is 0, so no tab sits in Daylight
-- UI's strip and the gap and the pad have nothing to place.
function ChatPanel.RailBare()
    local win = ChatPanel.Shown()
    local g = win and win.geo
    return g ~= nil and g.look == "rail" and (g.tab or 0) <= 0
end

-- The input position hold for the developer probe: "held", "refused", "yielded" or nil (off).
function ChatPanel.InputState()
    if not inst then return nil end
    return fieldBlock or (inst.input and "held") or nil
end
function ChatPanel.FieldOn() return inst ~= nil and inst.fieldOn == true end

function ChatPanel.Instance() return inst end
function ChatPanel.Panel(side) return inst and (side and inst.side or not side and inst.win) or nil end
