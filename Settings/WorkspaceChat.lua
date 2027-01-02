-- The chat's pages in PenUltimate UI Settings, by player intent (settings contract 7.11; ledger
-- 1.9ad): General, Layout, Appearance, Visibility. Content has no chat control yet. Window, size and the chat's own
-- construction are PenUltimate UI's; the chat's size, font, text size, outline, tab text size, line
-- spacing and alignment are Daylight UI's, presented here through its public setting calls and
-- never copied (ledger 1.9ah item 4; owner, 2026-12-08); when the chat shows and fades stays Daylight
-- UI's, bound here; messages, links, whispers and filters are Daylight UI's own cards
-- (WorkspaceTheirs.lua). Moving a control never renames its key or rewrites its value.

local _, ns = ...
if not ns.ready then return end

local Workspace, Theirs, Controls, ChatPanel, Panel, Style, Layout, Media, Daylight, Render, Geometry =
    ns.Workspace, ns.WorkspaceTheirs, ns.Controls, ns.ChatPanel, ns.Panel, ns.Style, ns.Layout, ns.Media, ns.Daylight, ns.Render, ns.Geometry

local WC = {}
ns.WorkspaceChat = WC

-- What the Settings Preview's people say: the game's kind of message, its channel as the game links it (none for speech), the speaker, their
-- class and level, and the words.
WC.FIXTURE = {
    { kind = "GUILD", channel = "GUILD", label = "Guild", who = "Kael", class = "PALADIN", level = 60, says = "Ready for the raid?" },
    { kind = "CHANNEL2", channel = "channel:2", label = "2. Trade", who = "Mira", class = "MAGE", level = 42, says = "Selling silk." },
    { kind = "SAY", who = "Rynn", class = "HUNTER", level = 57, says = "Nice." },
}

-- Each kind of message on the Message colors page, by the word that shows its color.
WC.KINDS = { { "SAY", "Say" }, { "YELL", "Yell" }, { "EMOTE", "Emote" }, { "WHISPER", "Whisper" }, { "BN_WHISPER", "Battle.net" },
    { "PARTY", "Party" }, { "PARTY_LEADER", "Party leader" }, { "RAID", "Raid" }, { "RAID_LEADER", "Raid leader" },
    { "RAID_WARNING", "Raid warning" }, { "INSTANCE_CHAT", "Instance" }, { "GUILD", "Guild" }, { "OFFICER", "Officer" },
    { "CHANNEL1", "Channel 1" }, { "CHANNEL2", "Channel 2" }, { "CHANNEL3", "Channel 3" }, { "CHANNEL4", "Channel 4" },
    { "CHANNEL5", "Channel 5" }, { "SKILL", "Skill-up" }, { "TRADESKILLS", "Crafting" }, { "LOOT", "Loot" }, { "MONEY", "Money" },
    { "COMBAT_XP_GAIN", "Experience" }, { "COMBAT_FACTION_CHANGE", "Reputation" }, { "SYSTEM", "System" }, { "ACHIEVEMENT", "Achievement" } }
WC.TYPED = { "Guild: ", "pull in ten" }
WC.TABS = { "General", "Guild", "Trade" }

-- Controls rest only while the settings cannot be stored. A chat that is off still takes them (D15
-- Q4), and the first edit makes the store.
local st = ChatPanel.Settings
local function missing() return Workspace.CannotStore(ChatPanel.KEY) end
local function changed() Workspace.Refresh() end

local function binder(rests, link)
    return Workspace.Binder({ store = st, edit = ChatPanel.Edit, raw = ChatPanel.Saved, missing = rests, changed = changed,
        set = ChatPanel.Set, redraw = ChatPanel.Redraw, defaults = ChatPanel.DEFAULTS, link = link })
end
local B = binder(missing, ChatPanel.KEY)
local slider, action, rows = B.slider, B.action, B.rows

-- Each look's own controls are live only while that look is drawn.
local function look() return ChatPanel.Look(st()) end
local TB = binder(function() return missing() or look() ~= "tonal" end)
local RB = binder(function() return missing() or look() ~= "rail" end, ChatPanel.KEY)

-- == The rail window's settings (Style.WINDOW_RAIL_PROPS, stored under ChatPanel.RAIL_PREFIX) ==

WC.LOOKS = function() return { { "rail", "Floating header" }, { "tonal", "Header band" } } end
WC.RAIL_LABELS = {
    tab = "Tab height (px)", gap = "Gap under the header (px)", pad = "Padding round the lines (px)",
    ["rail.on"] = "Header", ["rail.color"] = "Header color", ["rail.alpha"] = "Header opacity",
    ["body.on"] = "Body", ["body.color"] = "Body color", ["body.alpha"] = "Body opacity",
    ["border.on"] = "Border", ["border.source"] = "Border color", ["border.color"] = "Custom border color",
    ["border.alpha"] = "Border opacity", ["border.size"] = "Border thickness (px)",
    ["shadow.on"] = "Shadow", ["shadow.color"] = "Shadow color", ["shadow.alpha"] = "Shadow opacity",
    ["shadow.softness"] = "Shadow softness (px)", ["shadow.spread"] = "Shadow spread (px)",
    ["shadow.x"] = "Shadow X (px)", ["shadow.y"] = "Shadow Y (px)",
    ["underline.on"] = "Tab underline", ["underline.source"] = "Underline color",
    ["underline.color"] = "Custom underline color", ["underline.alpha"] = "Underline opacity",
    ["underline.size"] = "Underline thickness (px)", ["underline.inset"] = "Underline inset (px)",
    ["underline.clear"] = "Underline lift (px)",
}
WC.RAIL_SECTIONS = { rail = "Header", body = "Body", border = "Border", shadow = "Shadow", underline = "Tab underline" }
WC.PIGMENTS = function() return { { "class", "Class color" }, { "graphite", "Graphite" }, { "custom", "Custom color" } } end

-- A rail setting's slider step and display scale: whole percent for an opacity, a quarter px
-- for a stroke or a blur, whole px otherwise.
local function railStep(name, spec)
    if spec.lo == 0 and spec.hi == 1 then return 1, 100 end
    if name:find("size$") or name:find("softness$") or name:find("spread$") then return 0.25 end
    return 1
end

-- The rail settings that move the tabs. Each slider's range ends
-- at the largest value drawn inside a clip round Daylight UI's tab row, when it has one (ChatPanel.RailLimit); a stored value past
-- it shows at that end, and the tooltip says why. While the rail's height is 0 the gap and
-- the pad wait, disabled, and keep their stored values.
WC.BOUNDED = { tab = true, gap = true, pad = true }
WC.WAIT_BARE = { gap = true, pad = true }

local function boundedSlider(label, key, name, spec)
    local make = RB.slider(label, key, spec.lo, spec.hi, 1)
    return function(parent)
        local c = make(parent)
        local o, refresh = c.o, c.Refresh
        o.desc = function() return ChatPanel.RailLimitReason(name) end
        if WC.WAIT_BARE[name] then
            local off = o.disabled
            o.disabled = function() return (off and off()) or ChatPanel.RailBare() end
            o.reason = function()
                if not ChatPanel.RailBare() then return nil end
                return "No header: its height is 0, so no tabs sit above the lines. Set a height to place them."
            end
        end
        function c:Refresh()
            local hi = ChatPanel.RailLimit(name)
            o.max = hi and math.max(spec.lo, math.min(spec.hi, hi)) or spec.hi
            return refresh(self)
        end
        return c
    end
end

-- The rail window's rows, a section per layer, its controls in order, each bound through RB with
-- its reset mark. A custom color is live only while its layer's color is Custom.
local function railRows()
    local out, row, section = {}, nil, nil
    for _, p in ipairs(Style.WINDOW_RAIL_PROPS) do
        local name, spec = p[1], p[4]
        local key = ChatPanel.RAIL_PREFIX .. name
        local label = WC.RAIL_LABELS[name] or name
        local title = WC.RAIL_SECTIONS[p[2]]
        if title ~= section then
            section, row = title, nil
            out[#out + 1] = title
        end
        if not row or #row == 3 then
            row = {}
            out[#out + 1] = row
        end
        local source = name:match("^(%a+)%.color$")
        local off = function()
            if RB.missing() then return true end
            if source and (source == "border" or source == "underline") then
                return st()[ChatPanel.RAIL_PREFIX .. source .. ".source"] ~= "custom"
            end
            return false
        end
        if spec == "color" then
            row[#row + 1] = function(parent)
                local _, set = RB.bind(key)
                return Controls.Swatch(parent, { label = label, get = function()
                        local v = st()[key]
                        return type(v) == "table" and v or Style.SWATCH_FALLBACK
                    end, set = function(v) set({ v[1], v[2], v[3] }) end, keep = RB.keep(key), hold = RB.hold(key),
                    reset = RB.reset(key), source = RB.source(key), disabled = off })
            end
        elseif spec == "switch" then
            row[#row + 1] = RB.check(label, key)
        elseif WC.BOUNDED[name] then
            row[#row + 1] = boundedSlider(label, key, name, spec)
        elseif type(spec) == "table" and spec.lo then
            local step, scale = railStep(name, spec)
            row[#row + 1] = RB.slider(label, key, spec.lo * (scale or 1), spec.hi * (scale or 1), step, scale)
        else
            -- The window's accent is a Transfer Seal (plan 2.4); the underline's stays a Hinge.
            row[#row + 1] = (name == "border.source" and RB.seal or RB.dropdown)(label, key, WC.PIGMENTS)
        end
        if p[2] == "underline" then row[#row] = Workspace.Untagged(row[#row]) end
    end
    return out
end

-- == The header icons on the rail look (ChatIcons) ==

WC.ICON_HOVER = function() return { { "accent", "Class color" }, { "custom", "Custom color" } } end

local UNSAVED = "These settings cannot be saved now."

-- Why the icons' controls wait, or nil while they take effect. Each control is live only where
-- it changes what is drawn.
local function iconsWait()
    if missing() then return UNSAVED end
    if look() ~= "rail" then return "The header icons are drawn on the Floating header look; the Header band keeps Daylight UI's." end
    if ChatPanel.RailBare() then return "No header: its height is 0, so Daylight UI's own icons are shown." end
end

local function iconsNone()
    local S = st()
    if (S["icons.size"] or 0) <= 0 or (S["icons.alpha"] or 0) <= 0 then return "Icon size or opacity is 0, so no icon is drawn." end
end

local function hoverAccent()
    if st()["icons.hover"] ~= "custom" then return "The hover color is your class color. Choose Custom color to set one." end
end

-- A control made by make, live only while every check in waits passes; the first that fails
-- gives its reason.
local function gated(make, waits)
    return function(parent)
        local c = make(parent)
        local function why()
            for _, w in ipairs(waits) do
                local r = w()
                if r then return r end
            end
        end
        c.o.disabled = function() return why() ~= nil end
        c.o.reason = why
        return c
    end
end

-- shows: gives the color on screen, where it is not the setting's own value.
local function swatch(binder, label, key, shows)
    return function(parent)
        local _, set = binder.bind(key)
        return Controls.Swatch(parent, { label = label, get = function()
                local v = shows and shows() or st()[key]
                return type(v) == "table" and v or Style.SWATCH_FALLBACK
            end, set = function(v) set({ v[1], v[2], v[3] }) end, keep = binder.keep(key), hold = binder.hold(key),
            reset = binder.reset(key), source = binder.source(key) })
    end
end

local live, drawn, custom = { iconsWait }, { iconsWait, iconsNone }, { iconsWait, iconsNone, hoverAccent }
WC.ICON_ROWS = {
    "Header icons",
    { gated(swatch(RB, "Icon color", "icons.color"), drawn), gated(RB.dropdown("Icon hover color", "icons.hover", WC.ICON_HOVER), drawn),
        gated(swatch(RB, "Custom hover color", "icons.hoverColor"), custom) },
    { gated(RB.slider("Icon opacity", "icons.alpha", 0, 100, 1, 100), live), gated(RB.slider("Icon size (px)", "icons.size", 0, 40), live),
        gated(RB.slider("Icon spacing (px)", "icons.spacing", 0, 40), drawn) },
    { gated(action("Reset icons", function() ChatPanel.ResetPart("icons") end), live) },
}

-- == The typing field's highlight, on both looks ==

WC.FIELD_COLORS = function() return { { "class", "Class color" }, { "custom", "Custom color" } } end

local function fieldClass()
    if missing() then return UNSAVED end
    if st()["field.source"] ~= "custom" then return "The highlight is your class color. Choose Custom color to set one." end
end

local function fieldOwn()
    if missing() then return UNSAVED end
    if ChatPanel.FieldOwnColor(st()) then return "The box has the color you picked. Reset Box color to tint it with the highlight." end
end

WC.FIELD_ROWS = {
    "Typing field",
    { B.dropdown("Highlight color", "field.source", WC.FIELD_COLORS),
        gated(swatch(B, "Custom highlight color", "field.color"), { fieldClass }) },
    { gated(slider("Highlight tint opacity", "field.wash", 0, 100, 1, 100), { fieldOwn }), slider("Active line opacity", "field.line", 0, 100, 1, 100),
        slider("Active line size (px)", "field.lineSize", 1, 4) },
    { swatch(B, "Box color", "field.typing", function() return ChatPanel.FieldLook(st()).typing end), swatch(B, "Whisper reply box color", "field.rest"),
        slider("Box opacity", "field.alpha", 0, 100, 1, 100) },
    { slider("Box edge opacity", "field.edge", 0, 100, 1, 100), slider("Channel tag opacity", "field.tag", 0, 100, 1, 100),
        action("Reset typing field", function() ChatPanel.ResetPart("field") end) },
}

-- The unread count's placement (chat contract 4.3). Not offered until the superscript's raise
-- has a value (QUESTIONS Q-018): until then both draw on the name's line.
WC.UNREAD = function() return { { "super", "Raised after the name" }, { "inline", "On the name's line" } } end

WC.UNREAD_COLORS = function()
    return { { "class", "Class color" }, { "accent", "Daylight UI's accent" }, { "custom", "Custom color" } }
end

local function unreadCustom()
    if missing() then return UNSAVED end
    if st().unreadSource ~= "custom" then return "Choose Custom color to set your own." end
end

-- The Settings Preview's unread count while no tab has one: the tab it sits on and its words.
WC.SAMPLE_UNREAD = { tab = 2, words = "3" }

-- The preview's tab names, unread counts and picked tab: the corner panel's (row,
-- ChatTabs.Row), else the fixture's.
local function sampleTabs(row)
    local names, words, picked = {}, {}, 1
    for i, t in ipairs(row and row.tabs or {}) do
        names[i], words[i] = t.name, ns.ChatTabs.Count(t)
        if t.picked then picked = i end
    end
    if not row then names = WC.TABS end
    if next(words) == nil then
        local k = math.min(WC.SAMPLE_UNREAD.tab, #names)
        if k == picked and #names > 1 then k = k % #names + 1 end
        words[k] = WC.SAMPLE_UNREAD.words
    end
    return names, words, picked
end

-- The module's switch, in the header.
local function switch(parent)
    return Controls.Check(parent, { label = "PenUltimate UI chat",
        desc = function() return ChatPanel.Why() end,
        get = function() return ns.IsOn("chat.enabled") end,
        set = function(v) Daylight.SetOwn("chat.enabled", v == true); changed() end,
        reset = Workspace.DaylightReset("PenUltimateUI", "chat.enabled") })
end

local layout = rows({
    -- Daylight UI's own size (its rows, live; the window frames its lines).
    "Size",
    {
        Workspace.Consumed("Chat", "matchInfo", { label = "Match the info panel's size", kind = "toggle" }),
        Workspace.Consumed("Chat", "width", { label = "Chat width", kind = "slider" }),
        Workspace.Consumed("Chat", "height", { label = "Chat height", kind = "slider" }),
    },
    -- The detached rail's; its other sizes are on Appearance.
    "Tabs",
    { boundedSlider(WC.RAIL_LABELS.tab, ChatPanel.RAIL_PREFIX .. "tab", "tab", { lo = 0, hi = 60 }) },
    -- The header band look's own.
    "Header band look",
    { TB.slider("Tab row height", "tabRow", 12, 64), TB.slider("Padding", "pad", 0, 32) },
    "Spacing",
    { TB.slider("Side padding", "padX", 0, 32), TB.slider("Tab spacing", "tabPad", 0, 32) },
})

-- Daylight UI's "Chat text size" row declares no saved path, so the public calls cannot find it.
-- Its own row writes through DUI:Set (DaylightUI_Chat/Options.lua:349-351); the adapter's
-- registered setter does the same, with the row's 8-24 px range. 0 means the game's own size.

Workspace.Presented["Chat.textSize"] = true

local function chatTextSize(parent)
    return Controls.Slider(parent, { label = "Chat text size", min = 8, max = 24, step = 1,
        get = function() return ChatPanel.TextSize() or ChatPanel.FIXTURE_TEXT end,
        set = function(v) if Daylight.Chat.Set("textSize", v) then Workspace.Refresh() end end,
        keep = Workspace.SettingKeep("Chat", "textSize") })
end

local appearanceSpec = {
    -- The window's look: the detached rail (Study 037 D R2) or the header band (C3-R2).
    "Window",
    { B.dropdown("Window look", "look", WC.LOOKS), action("Reset window", function() ChatPanel.ResetPart("window") end) },
}
for _, entry in ipairs(railRows()) do appearanceSpec[#appearanceSpec + 1] = entry end
for _, entry in ipairs(WC.ICON_ROWS) do appearanceSpec[#appearanceSpec + 1] = entry end
for _, entry in ipairs(WC.FIELD_ROWS) do appearanceSpec[#appearanceSpec + 1] = entry end
for _, entry in ipairs({
    "Fonts",
    { Workspace.Consumed("Chat", "media.font", { label = "Chat font", kind = "dropdown", fonts = true }),
        chatTextSize,
        Workspace.Consumed("Chat", "lineSpacing", { label = "Line spacing", kind = "slider" }) },
    { Workspace.Consumed("Chat", "align", { label = "Alignment", kind = "dropdown" }), Workspace.Consumed("Chat", "outline", { label = "Chat text outline", kind = "toggle" }),
        Workspace.Consumed("Chat", "tabSize", { label = "Chat tab text size", kind = "slider" }) },
    { B.check("Name tag on your name", "name.tag") },
    -- PenUltimate UI's own: Daylight UI's tabs have no unread count text.
    {
        function(parent)
            return Controls.Dropdown(parent, { label = "Unread count font", disabled = missing,
                choices = function() return Media.FontChoices("numbers") end,
                get = function() return st().unreadFont or Style.TYPE.numbers.font end,
                set = function(v) if not missing() then ChatPanel.Set("unreadFont", v); changed() end end,
                reset = { isDefault = function() return missing() or (st().unreadFont or Style.TYPE.numbers.font) == Style.TYPE.numbers.font end,
                    run = function() if not missing() then ChatPanel.Set("unreadFont", nil); changed() end end } })
        end,
        slider("Unread count text size", "unreadSize", 6, 32),
    },
    { B.dropdown("Unread count color", "unreadSource", WC.UNREAD_COLORS),
        gated(swatch(B, "Custom unread color", "unreadColor"), { unreadCustom }),
        slider("Unread count opacity", "unreadAlpha", 0, 100, 1, 100) },
    -- The header band look's own.
    "Accents",
    { TB.slider("Main corner width", "reach", 0, 100, 1, 100), TB.slider("Other corner width", "secondaryReach", 0, 100, 1, 100) },
    { TB.slider("Main corner height", "primaryV", 0, 60), TB.slider("Other corner height", "secondaryV", 0, 60) },
    { TB.slider("Main corner thickness", "cornerWeight", 1, 8), TB.slider("Other corner thickness", "cornerWeight2", 1, 8) },
    "Opacity",
    {
        TB.slider("Overall", "overall", 0, 100, 5, 100),
        TB.slider("Background", "background", 0, 100, 5, 100),
        TB.slider("Inner lines", "support", 0, 100, 5, 100),
    },
    { TB.slider("Accents", "architecture", 0, 100, 5, 100) },
    "Window border",
    { TB.check("Window border", "borderOn"), TB.slider("Window border opacity", "borderOpacity", 0, 100, 5, 100) },
    "Reset",
    { action("Reset text", function() ChatPanel.ResetPart("text") end) },
}) do appearanceSpec[#appearanceSpec + 1] = entry end
local appearance = rows(appearanceSpec)

-- Daylight UI's own rows, read and written through its public descriptors (its ranges, choices
-- and labels).
local function dl(path, label, kind) return Workspace.Consumed("Chat", path, { label = label, kind = kind }) end

local visibility = rows({
    "When it hides (Daylight UI)",
    { dl("hides", "Chat hides", "dropdown"), dl("idleAfter", "Chat idle time", "slider"),
        dl("lineTime", "Chat message fade time", "slider") },
    { dl("lineFadeIn", "New messages ease in", "toggle"), dl("ignoreGains", "Loot and XP don't wake the chat", "toggle") },
    "Fade (Daylight UI)",
    { dl("fade.opacity", "Faded opacity", "slider") },
})

-- == Settings Preview ==

-- The production chat window round fixture lines, in the look the store names: the rail window
-- (Panel.RailWindow, its own rail tabs on fixture labels) or the tonal window
-- (ChatPanel.DrawWindow, wash tabs through Panel.Tabs), with the typing field active in its
-- strip (Construct.ChatField at scale 1), so its highlight's settings show. The lines and the
-- field sit on a frame over the window. No gameplay call.
-- The previews: "lines" with people talking, and "kinds" with each kind of message in its color.
local specimens = {}

-- The game's color for a kind of message, as the chat's lines have it.
local function inkOf(kind)
    local c = type(ChatTypeInfo) == "table" and ChatTypeInfo[kind]
    return type(c) == "table" and type(c.r) == "number" and { c.r, c.g, c.b } or Style.CHAT_SAMPLE[kind:lower()] or Style.CHAT_SAMPLE.say
end

-- 15:27:32 as the chat writes its times, with the space after, or nothing.
local AT = { year = 2026, month = 1, day = 1, hour = 15, min = 27, sec = 32 }
local function stamp()
    local format = Daylight.Chat.Setting("timestamps")
    if format == "game" then format = C_CVar and C_CVar.GetCVar("showTimestamps") end
    return type(format) == "string" and format:find("%", 1, true) and date(format, time(AT)) or ""
end

-- A line of WC.FIXTURE as Daylight UI's settings have the chat write it.
local function spoken(fx)
    local name = "|Hplayer:" .. fx.who .. "|h[" .. fx.who .. "]|h"
    local line = fx.channel and "|Hchannel:" .. fx.channel .. "|h[" .. fx.label .. "]|h " .. name .. ": "
        or (type(CHAT_SAY_GET) == "string" and CHAT_SAY_GET or "%s: "):format(name)
    line = Daylight.Chat.SampleLine(stamp() .. line .. fx.says, "CHAT_MSG_" .. fx.kind:gsub("%d", ""))
    local shown = Daylight.Chat.Setting("classColors") == true and Style.TextCode(Style.ClassColor(fx.class), fx.who) or fx.who
    local level, ink = "", Daylight.Chat.StampInk()
    if Daylight.Chat.Setting("levels") == true then
        level = "[" .. fx.level .. "]"
        level = (ink and ink .. level .. "|r" or Style.TextCode(Style.COMIC.white, level)) .. " "
    end
    line = line:gsub("|Hplayer:.-|h%[.-%]|h", function() return level .. "[" .. shown .. "]" end)
    return (line:gsub("|H.-|h(.-)|h", "%1"))
end

-- What stands between two of those words, and how far apart their rows are, in lines of text.
local APART, ROWS = "      ", 1.7

-- WC.KINDS in rows at most room wide in fs's font: each row's words in their colors.
local function kindRows(fs, room)
    local out, plain = {}, nil
    for _, k in ipairs(WC.KINDS) do
        local longer = plain and plain .. APART .. k[2]
        fs:SetText(longer or "")
        local fits = longer and (fs:GetStringWidth() or 0) <= room
        local word = Style.TextCode(inkOf(k[1]), k[2])
        if fits then out[#out] = out[#out] .. APART .. word else out[#out + 1] = word end
        plain = fits and longer or k[2]
    end
    return out
end

-- What the preview takes from the live row (ChatTabs.Row), to tell when it has changed.
local function rowKey(row)
    if not row then return "" end
    local out = { row.s, row.w, row.x, row.room }
    for _, t in ipairs(row.tabs) do
        out[#out + 1] = table.concat({ t.name, t.unread or 0, t.picked and 1 or 0 }, ",")
    end
    return table.concat(out, "|")
end

local onPage

local function draw(which, frame, w, h, s)
    local S, specimen = st(), specimens[which]
    if not specimen then
        specimen = ChatPanel.NewWindow(frame)
        specimens[which] = specimen
        specimen.over = CreateFrame("Frame", nil, specimen.frame)
        specimen.over:SetAllPoints(specimen.frame)
        specimen.over:SetFrameLevel(specimen.frame:GetFrameLevel() + 7)
        specimen.lines = {}
        specimen.over:RegisterEvent("UPDATE_CHAT_COLOR")
        specimen.over:SetScript("OnEvent", function() if onPage() == specimen then Workspace.Preview() end end)
        specimen.fieldBox = CreateFrame("Frame", nil, specimen.over)
        specimen.fieldBox:EnableMouse(false)
        specimen.field = Render.NewView(specimen.over, { id = "field", level = specimen.over:GetFrameLevel() + 1 })
        specimen.fieldBox:SetFrameLevel(specimen.over:GetFrameLevel() + 3)
        specimen.tag = ns.ChatField.NewTag(specimen.fieldBox)
        specimen.name, specimen.typed = Render.Text(specimen.fieldBox, "GameFontHighlightSmall", Style.PANEL.text),
            Render.Text(specimen.fieldBox, "GameFontHighlightSmall", Style.PANEL.text)
    end
    local rail = ChatPanel.Look(S) == "rail"

    -- The preview is the live window at its own width with its tabs and their row, drawn smaller
    -- where the world is narrower (D15).

    local row = ns.ChatTabs.Row()
    specimen.rowKey = rowKey(row)
    local live = ChatPanel.Shown()
    local lg = live and live.geo
    local wide = row and row.w
    if not wide then
        local dw = Daylight.Chat.Setting("width")
        wide = Layout.Px(math.floor((type(dw) == "number" and dw or 428) * Layout.PxPerUnit() + 0.5), s)
    end
    local base = row and row.s or s
    s = base * math.min(s / base, (w - Layout.Px(24, s)) / wide)
    local room = lg and lg.look == "rail" and lg.room and math.floor(lg.room / (live.scale or 1) * s + 0.01) or nil
    local g = rail and ChatPanel.RailGeometry(S, s, true, nil, room) or ChatPanel.Geometry(S, s)
    local mw = math.max(40, math.floor(wide * s / base + 0.5) - g.left - g.right)
    local names, words, picked = sampleTabs(row)
    local set = table.concat(names, "|") .. "#" .. picked
    local mh = math.max(20, h - Layout.Px(16, s) - g.top - g.bottom)
    local f = specimen.frame
    local tab = ChatPanel.TabText(S, s)
    if rail then
        if specimen.tabs then Panel.DropTabs(specimen.tabs) end
        specimen.tabs, specimen.tabKey = nil, nil
        local W, H = mw + g.left + g.right, g.top + mh + g.bottom
        specimen.w, specimen.h, specimen.geo = W, H, g
        f:SetSize(Geometry.Px(f, W), Geometry.Px(f, H))
        Render.Execute(specimen.back, {})
        Render.Execute(specimen.art, {})
        if not specimen.rail then
            specimen.rail = Panel.RailWindow(f, { labels = names, active = picked, sample = true })
        elseif specimen.railSet ~= set then
            Panel.DropTabs(specimen.rail.tabs)
            specimen.rail.tabs, specimen.rail.o.labels, specimen.rail.o.active = nil, names, picked
        end
        specimen.railSet = set
        specimen.rail.o.font, specimen.rail.o.textPx = tab.font, ChatPanel.TabText(S, 1).size
        Panel.RailPaint(specimen.rail, { values = g.values, scale = s, window = { x = 0, y = 0, w = W, h = H } })
        local tabs = specimen.rail.tabs
        if tabs then ns.ChatTabs.Sample(tabs, S, s, row, words) end
    else
        if specimen.rail then Panel.RailAway(specimen.rail) end
        ChatPanel.DrawWindow(specimen, mw, mh, S, s)
    end
    local fg = ChatPanel.FieldGeometry(specimen.w, specimen.h, s)
    local look = ChatPanel.FieldLook(S)
    local list = ns.ChatField.Art(fg, look, 1)
    for _, it in ipairs(list) do it.x, it.y = it.x + fg.x, it.y + fg.y end
    Render.Execute(specimen.field, list)
    local box = specimen.fieldBox
    if box.w ~= specimen.w or box.h ~= specimen.h or box.s ~= s then
        box.w, box.h, box.s = specimen.w, specimen.h, s
        box:ClearAllPoints()
        Geometry.At(box, specimen.over, fg.x, fg.y, fg.w, fg.h)
    end
    f:ClearAllPoints()
    f:SetPoint("CENTER", frame, "CENTER")
    local text = ChatPanel.LineText()
    local size = math.max(4, Layout.Px(text.size, s))

    -- The channel's name on its tag, as ChatField lays it under the game's, and words typed after it.

    local name, typed, typedPx = specimen.name, specimen.typed, math.max(4, ChatPanel.InputText(s))
    for i, fs in ipairs({ name, typed }) do
        local tagged = i == 1 and look.tag > 0
        Render.Font(fs, tagged and Style.TYPE.title.font or text.font, typedPx, { outline = tagged and "" or text.outline })
        fs:SetText(WC.TYPED[i])
    end
    local left = fg.pad + Layout.Px(15, s)
    local right = left + math.ceil((name:GetStringWidth() or 0) / Geometry.Px(box, 1))
    local guild = inkOf("GUILD")
    local past = ns.ChatField.PaintTag(specimen.tag, fg, left, right, guild, look.tag)
    Render.TextColor(name, look.tag > 0 and Style.Letters(guild) or guild)
    Render.TextColor(typed, guild)
    name:SetPoint("LEFT", box, "LEFT", Geometry.Px(box, left), 0)
    typed:SetPoint("LEFT", box, "LEFT", Geometry.Px(box, look.tag > 0 and past + Layout.Px(Style.CHAT_TAG.gap, s) or right), 0)
    local gap = Daylight.Chat.Setting("lineSpacing")
    local line = size + Layout.Px(math.floor((type(gap) == "number" and gap or 0) * Layout.PxPerUnit() + 0.5), s)
    local function lineOf(i)
        local fs = specimen.lines[i] or Render.Text(specimen.over, "GameFontHighlightSmall", Style.PANEL.text)
        specimen.lines[i] = fs
        Render.Font(fs, text.font, size, { outline = text.outline })
        return fs
    end
    local said, inks = {}, {}
    if which == "kinds" then said, line = kindRows(lineOf(1), Geometry.Px(f, mw)), line * ROWS
    else for i, fx in ipairs(WC.FIXTURE) do said[i], inks[i] = spoken(fx), inkOf(fx.kind) end end
    local toRight = Daylight.Chat.Setting("align") == "right"
    local corner, edge = toRight and "TOPRIGHT" or "TOPLEFT", toRight and g.left + mw or g.left
    for i, words in ipairs(said) do
        local fs = lineOf(i)
        Render.TextColor(fs, inks[i] or Style.PANEL.text)
        fs:SetText(words)
        fs:ClearAllPoints()
        fs:SetPoint(corner, f, "TOPLEFT", Geometry.Px(f, edge), -Geometry.Px(f, g.top + (i - 1) * line))
        fs:Show()
    end
    for i = #said + 1, #specimen.lines do specimen.lines[i]:Hide() end
    if rail then
        f:Show()
        return
    end

    -- The tabs: rebuilt when their row, font or size change; the wash follows the class color.

    local key = table.concat({ g.left, g.tabTop, specimen.w, g.tabRow, tab.size, Media.FontFile(tab.font), set }, "|")
    if specimen.tabKey ~= key then
        specimen.tabKey = key
        if specimen.tabs then Panel.DropTabs(specimen.tabs) end
        local C = Style.CHAT
        local tabs = Panel.Tabs(f, { labels = names, active = picked, x = g.left, y = g.tabTop,
            w = math.max(1, specimen.w - g.left - g.right), thick = g.tabRow, textPx = tab.size, font = tab.font, track = false,
            style = "wash", wash = C.wash, indicator = C.indicator, hoverTint = "chatHover", hoverAlpha = C.hoverAlpha,
            colors = { chatHover = C.hover }, labelPad = g.tabPad,
            architecture = S.architecture * S.overall })
        specimen.tabs = tabs
    else
        Panel.RecolorTabs(specimen.tabs)
    end
    ns.ChatTabs.Sample(specimen.tabs, S, s, row, words)
    f:Show()
end
local function drawSpecimen(...) draw("lines", ...) end
local function drawKinds(...) draw("kinds", ...) end
WC.DrawSpecimen = drawSpecimen

-- The preview the open tab shows, or nil.
function onPage()
    local win = Workspace.IsOpen() and Workspace.Window()
    local on = win and win.pageTab and win.pageTab.specimen
    return on == drawSpecimen and specimens.lines or on == drawKinds and specimens.kinds or nil
end

-- The live tabs were laid out again, some of it frames after a setting changed (the header
-- icons going, a Daylight UI setting): the open preview follows when the row it drew differs.
local asked = false
function WC.RowChanged()
    if asked or not next(specimens) then return end
    asked = true
    C_Timer.After(0, function()
        asked = false
        local specimen = onPage()
        if specimen and rowKey(ns.ChatTabs.Row()) ~= specimen.rowKey then Workspace.Preview() end
    end)
end
function WC.Specimen(which) return specimens[which or "lines"] end

-- What a click on each part opens (WorkspaceReveal.lua). The tabs keep their own clicks.
WC.PARTS = {
    { to = { page = "chat", section = "appearance", row = "Fonts" }, at = function(add) add((onPage() or {}).lines) end },
    { to = { page = "chat", section = "appearance", row = "Typing field" }, at = function(add) add((onPage() or {}).fieldBox) end },
}

local function section(id, label, own, cards, actions, specimen)
    return { id = id, label = label, rows = Theirs.Rows(own, cards), specimen = specimen or drawSpecimen, actions = actions }
end

local CHAT = "Chat.chat"

Workspace.AddModule({
    id = "chat", label = "Chat", subtitle = "PenUltimate UI's window and text on Daylight UI's chat",
    enabled = "chat.enabled", switch = switch, preview = { note = "native", parts = WC.PARTS },
    tabs = {
        section("layout", "Layout", layout, { { CHAT, "Panel" } }),
        section("appearance", "Appearance", appearance, { { CHAT, "Borders and background", "Daylight look" } }, RB.actions()),
        section("visibility", "Visibility", visibility, { { CHAT, "Opacity & fade" } }),
        section("messages", "Messages", nil, { { CHAT, "Messages", "Text", "Link tooltips", Theirs.REST, apart = { ["Your own short tags"] = "Text" } } }),
        section("filters", "Filters and alerts", nil, { { CHAT, "Filters and alerts", "Words and phrases to hide" } }),
        section("colors", "Message colors", nil, { { CHAT, "Message colors" } }, nil, drawKinds),
        section("whispers", "Whispers", nil, { { CHAT, "Whispers" } }),
        section("history", "History", nil, { { CHAT, "Chat history" } }),
        { id = "bubbles", label = "Speech bubbles", rows = Theirs.Rows(ns.WorkspaceBubbles.Rows, { { CHAT, "Chat bubbles" } }),
            specimen = ns.WorkspaceBubbles.Draw },
        section("second", "Second panel", nil, { { CHAT, "Second panel", "Buttons" } }),
    },
})
