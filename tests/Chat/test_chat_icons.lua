local stub = require("stub")
local Clip = require("chat_clip")

-- PenUltimate UI's Precision Line icons in the chat's header on the rail look
-- (docs/tasks/p1-chat-icons.yaml): Daylight UI's icons on its rows "chat" and "chatside" hidden
-- with public me.HideIcon, PenUltimate UI's drawn on its own frames at the rail's right end, each
-- doing what Daylight UI's did. Every case runs on Daylight UI's own chat module.

-- PenUltimate UI's chat on Daylight UI's real chat, as test_chat_rail.lua loads it. o.tabs adds a
-- tab on the second panel, so its row is built.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        cf.editBox.languageID = 7
        _G.DEFAULT_CHAT_FRAME = cf
        _G.ChatFrameMenuButton = CreateFrame("Button", "ChatFrameMenuButton", UIParent)
        if o.before then o.before() end
    end })
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    local reg = { cbs = {} }
    function reg:RegisterCallback(event, fn, owner) self.cbs[event] = { fn = fn, owner = owner } end
    function reg:UnregisterCallback(event) self.cbs[event] = nil end
    _G.EventRegistry = reg
    if o.setup then o.setup(DUI, ns) end
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    if o.tabs then
        ns.API.AddChatTab(false, true)
        ns.API.SelectChatTab(1)
        stub.RunTimers()
    end
    local fx = { DUI = DUI, lines = ns.Daylight.Chat.Lines() }
    local area = ns.ChatPanel.Instance().area
    fx.lines:SetSize(400, 180)
    if area and area ~= fx.lines then area:SetSize(400, 180) end
    fx.strip, fx.area = Clip.Lay(ns)
    Clip.Measure(ns.ChatPanel.Panel().frame)

    Clip.LaySide(ns)
    ns.ChatPanel.Layout()
    stub.RunTimers()
    fx.Box = DUI:GetModule("Chat").ns.Box
    return ns, fx
end

local function keys(ns, side) return table.concat(ns.ChatIcons.Pane(side).keys or {}, ",") end

-- Daylight UI's own icons on a panel that show now, left to right.
local function theirs(ns, row)
    local out = {}
    for _, it in ipairs(ns.API.Icons(row)) do
        if it.shown then out[#out + 1] = it.key end
    end
    return table.concat(out, ",")
end

T.test("chat icons: Daylight UI's header icons leave both rows; PenUltimate UI draws the approved glyphs in its order", function()
    local ns = load({ tabs = true })
    T.eq(theirs(ns, "chat"), "", "the corner panel's row is empty (voice is off by default)")
    T.eq(theirs(ns, "chatside"), "", "the second panel's is empty too")
    T.eq(keys(ns, false), "whispers,menu,copy,lock,options")
    T.eq(keys(ns, true), "copy,lock,options")
    local P = ns.ChatIcons.Pane(false)
    local glyphs = {}
    for _, k in ipairs(P.keys) do glyphs[#glyphs + 1] = P.icons[k]:Glyph() end
    T.eq(table.concat(glyphs, ","), "chat,lines,copy,unlock,sliders")
end)


-- Every icon of a panel Daylight UI shows now, with none of PenUltimate UI's drawn.
local DAYLIGHT = { chat = "whispers,menu,copy,lock,options", chatside = "copy,lock,options" }

local function given(ns, what)
    T.eq(theirs(ns, "chat"), DAYLIGHT.chat, what .. ": Daylight UI's corner icons are back")
    T.eq(theirs(ns, "chatside"), DAYLIGHT.chatside, what .. ": and the second panel's")
    for _, side in ipairs({ false, true }) do
        local P = ns.ChatIcons.Pane(side)
        T.falsy(P.frame and P.frame:IsShown(), what .. ": PenUltimate UI draws none")
        T.isnil(next(P.holds), what .. ": and holds none")
    end
    T.falsy(ns.ChatIcons.MenuHeld(), what .. ": the chat menu button is Daylight UI's")
end

local function taken(ns, what)
    T.eq(theirs(ns, "chat"), "", what .. ": Daylight UI's corner icons are hidden")
    T.eq(keys(ns, false), "whispers,menu,copy,lock,options", what .. ": PenUltimate UI's drawn")
end

T.test("chat icons: given back with chat off, PenUltimate UI off, the header band look and a rail of height 0; taken again after", function()
    local ns, fx = load({ tabs = true })
    taken(ns, "on")
    ns.ChatPanel.Set("window.tab", 0)
    stub.RunTimers()
    given(ns, "rail height 0")
    ns.ChatPanel.Set("window.tab", 18)
    stub.RunTimers()
    taken(ns, "a rail again")
    ns.ChatPanel.Set("look", "tonal")
    stub.RunTimers()
    given(ns, "header band look")
    ns.ChatPanel.Set("look", "rail")
    stub.RunTimers()
    taken(ns, "rail look again")
    fx.DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    given(ns, "PenUltimate UI's chat off")
    fx.DUI:Set("PenUltimateUI", "chat.enabled", true)
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    taken(ns, "chat on again")
    fx.DUI:Set("PenUltimateUI", "enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    given(ns, "PenUltimate UI off")
end)

-- Clicks icon key on a panel as the player would.
local function click(ns, side, key)
    local c = ns.ChatIcons.Pane(side).icons[key]
    c.frame:GetScript("OnClick")(c.frame, "LeftButton")
    stub.RunTimers()
end

T.test("chat icons: each icon's click reaches Daylight UI's public action for it, but Chat options; the menu is the game's own button", function()
    local ns, fx = load({ tabs = true })
    local calls = {}
    local real = ns.API.ChatAction
    ns.API.ChatAction = function(name)
        calls[#calls + 1] = name
        if name == "lock" then return real(name) end
        return true
    end
    for _, k in ipairs({ "whispers", "copy", "lock" }) do click(ns, false, k) end
    click(ns, true, "lock")
    T.eq(table.concat(calls, ","), "whispers,copy,lock,lock", "API.ChatAction, by name")
    T.falsy(ns.Daylight.Chat.Setting("locked"), "the two lock clicks flipped it twice")
    click(ns, false, "lock")
    ns.ChatPanel.Follow()
    T.truthy(ns.Daylight.Chat.Setting("locked"), "locked")
    T.eq(ns.ChatIcons.Pane(false).icons.lock:Glyph(), "lock", "the closed padlock")
    T.eq(ns.ChatIcons.Pane(true).icons.lock:Glyph(), "lock", "on both panels")
    local menu = ns.ChatIcons.Pane(false).icons.menu
    T.truthy(ns.ChatIcons.MenuHeld(), "me.ChatMenuButton is held")
    T.eq(fx.Box.MenuIcon(), menu.frame, "Daylight UI seats the game's chat menu button over PenUltimate UI's icon")
    local btn = _G.ChatFrameMenuButton
    T.eq(btn:GetParent():GetPoint(1), "ALL", "the button's seat covers the icon")
    local _, rel = btn:GetParent():GetPoint(1)
    T.eq(rel, menu.frame)
    T.eq(btn:GetAlpha(), 0, "unseen")
    ns.ChatPanel.Set("look", "tonal")
    stub.RunTimers()
    T.isnil(fx.Box.MenuIcon() == menu.frame and true or nil, "given back with the icons")
end)

T.test("chat icons: tooltips use Daylight UI's words; the whispers icon carries the unread count", function()
    local ns, fx = load()
    local P = ns.ChatIcons.Pane(false)
    local function tip(k) local a, b = P.icons[k].o.tip(); return a .. " / " .. b end
    T.eq(tip("copy"), "Copy chat / Opens the chat's text so you can select it and copy it with Ctrl+C.")
    T.truthy(tip("lock"):find("^Lock the chat"), tip("lock"))
    T.truthy(tip("options"):find("^Chat options"), tip("options"))
    T.truthy(tip("menu"):find("^Chat menu"), tip("menu"))
    T.truthy(tip("whispers"):find("^Whispers"), tip("whispers"))
    local n = 0
    ns.API.ChatWhispersUnread = function() return n end
    n = 3
    fx.DUI.Fire("ChatWhispersChanged")
    stub.RunTimers()
    T.eq(P.icons.whispers.count:GetText(), "3", "the count follows ChatWhispersChanged")
    n = 0
    fx.DUI.Fire("ChatWhispersChanged")
    T.eq(P.icons.whispers.count:GetText(), "", "none at 0")
end)

T.test("chat icons: the player's per-icon switches decide PenUltimate UI's icons as they decide Daylight UI's", function()
    local ns, fx = load({ tabs = true })
    local function set(path, v)
        fx.DUI:Set("Chat", path, v)
        stub.RunTimers()
        ns.ChatPanel.Follow()
    end
    set("copyButton", false)
    T.eq(keys(ns, false), "whispers,menu,lock,options", "Copy off")
    T.eq(theirs(ns, "chatside"), "", "and Daylight UI's second-panel Copy goes with it")
    set("copyButton", true)
    set("whispersButton", false)
    T.eq(keys(ns, false), "menu,copy,lock,options", "Whispers button off")
    set("whispersButton", true)
    set("whispersIn", "chat")
    T.eq(keys(ns, false), "menu,copy,lock,options", "whispers shown only in the chat: no bubble")
    set("whispersIn", "both")
    set("menuButton", false)
    T.eq(keys(ns, false), "whispers,copy,lock,options", "Chat menu button off")
    T.falsy(ns.ChatIcons.MenuHeld(), "the game's menu button is not held over a hidden icon")
    set("menuButton", true)
    T.truthy(ns.ChatIcons.MenuHeld(), "and held again")
    set("hideButtons", false)
    T.eq(keys(ns, false), "whispers,menu,copy,lock,options", "the side buttons switch hides no header icon")
    T.eq(theirs(ns, "chat"), "", "Daylight UI's stay hidden whatever the switches say")
end)

T.test("chat icons: the headset has no approved glyph, so it stays Daylight UI's; PenUltimate UI's end before it", function()
    local ns, fx = load({ tabs = true })
    fx.DUI:Set("Chat", "voiceButton", true)
    stub.RunTimers()
    ns.ChatPanel.Follow()
    T.eq(theirs(ns, "chat"), "voice", "Daylight UI's headset shows")
    T.eq(keys(ns, false), "whispers,menu,copy,lock,options")
    local P = ns.ChatIcons.Pane(false)
    local _, cr = ns.ChatPanel.StripSpan(false)
    local pl = ns.Geometry.ScreenRect(P.frame:GetParent())
    local last = P.icons.options.at
    T.truthy(pl + last.x + last.w <= cr + 0.01, ("PenUltimate UI's last icon ends at the strip's clip (%.2f <= %.2f), short of the headset"):format(pl + last.x + last.w, cr))
end)

-- Counts PenUltimate UI's hide requests and Daylight UI's conflict lines for an icon.
local function watchHides(ns, fx, key)
    local w = { calls = 0, lines = 0 }
    local hide = ns.me.HideIcon
    ns.me.HideIcon = function(row, k)
        if k == key then w.calls = w.calls + 1 end
        return hide(row, k)
    end
    local print = fx.DUI.Print
    fx.DUI.Print = function(text, ...)
        if type(text) == "string" and text:find("chat " .. key, 1, true) then w.lines = w.lines + 1 end
        return print(text, ...)
    end
    return w
end

T.test("chat icons: a refused hide leaves that icon Daylight UI's business; nothing retries; it is taken when let go", function()
    local ns, fx = load()
    ns.ChatPanel.Set("look", "tonal")
    stub.RunTimers()
    local other = fx.DUI.API.For("OtherIcons")
    local h = other.HideIcon("chat", "copy")
    T.truthy(h, "another plugin hides Daylight UI's Copy")
    local w = watchHides(ns, fx, "copy")
    ns.ChatPanel.Set("look", "rail")
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "1/1", "one request, one conflict line")
    T.eq(keys(ns, false), "whispers,menu,lock,options", "PenUltimate UI draws no Copy")
    for _ = 1, 50 do ns.ChatPanel.Follow() end
    ns.ChatPanel.Set("window.gap", 2)
    ns.ChatPanel.Set("look", "tonal")
    ns.ChatPanel.Set("look", "rail")
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "1/1", "no tick, setting or look change asks again")
    fx.DUI.API.Off(h)
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "2/1", "the holder let go: one request, taken")
    T.eq(keys(ns, false), "whispers,menu,copy,lock,options")
    T.eq(theirs(ns, "chat"), "")
end)

T.test("chat icons: a chat menu button another plugin holds leaves the menu icon Daylight UI's", function()
    local ns = load({ setup = function(DUI)
        local other = DUI.API.For("OtherMenu")
        other.ChatMenuButton(CreateFrame("Button", nil, UIParent))
    end })
    T.eq(keys(ns, false), "whispers,copy,lock,options", "no menu icon of PenUltimate UI's")
    T.eq(theirs(ns, "chat"), "menu", "Daylight UI's own menu icon stays")
    T.falsy(ns.ChatIcons.MenuHeld())
end)

-- == Room: tabs, "+" and icons ==

-- Region r's edges l, r, t, b in screen px, measured where the client lays it out.
local function edges(ns, r)
    Clip.Measure(r)
    return ns.Geometry.ScreenRect(r)
end

-- The rectangle a panel's strip shows its children in.
local function clipOf(ns, side)
    local f = ns.Daylight.Chat.Strip(side)
    local l, r, t, b
    while f do
        if f.DoesClipChildren and f:DoesClipChildren() then
            local fl, fr, ft, fb = edges(ns, f)
            l, r = math.max(l or fl, fl), math.min(r or fr, fr)
            t, b = math.min(t or ft, ft), math.max(b or fb, fb)
        end
        f = f:GetParent()
    end
    return { l = l, r = r, t = t, b = b }
end

-- The lines and the window sized as the client would size them from their anchors.
local function fit(ns, fx)
    local unit = ns.Geometry.Px(fx.area, 1)
    for _, f in ipairs({ fx.lines, fx.area }) do
        Clip.Measure(f)
        local l, r, t, b = ns.Geometry.ScreenRect(f)
        f:SetSize((r - l) * unit, (t - b) * unit)
    end
    Clip.LaySide(ns)
    ns.ChatPanel.Layout()
    stub.RunTimers()
    ns.ChatPanel.Layout()
    stub.RunTimers()
end

-- The rightmost edge of a panel's tabs and "+", and the leftmost of PenUltimate UI's icons, px.
local function room(ns, side)
    local d = ns.ChatTabs.Strip(side)
    local tabsR = -math.huge
    if d then
        for _, b in ipairs(d.tabs.buttons) do
            local _, r = edges(ns, b)
            tabsR = math.max(tabsR, r)
        end
        local _, pr = edges(ns, d.plus)
        tabsR = math.max(tabsR, pr)
    end
    local P = ns.ChatIcons.Pane(side)
    local iconsL, iconsR = math.huge, -math.huge
    local rects = {}
    for _, k in ipairs(P.keys or {}) do
        local l, r, t, b = edges(ns, P.icons[k].frame)
        iconsL, iconsR = math.min(iconsL, l), math.max(iconsR, r)
        rects[#rects + 1] = { k = k, l = l, r = r, t = t, b = b }
    end
    return tabsR, iconsL, iconsR, rects, d
end

-- Whether frame f has the strip among its ancestors.
local function under(f, strip)
    while f do
        if f == strip then return true end
        f = f:GetParent()
    end
    return false
end

T.test("chat icons: at narrow widths and every scale the tabs and + end before the icons; icons never overlap or clip", function()
    for _, scale in ipairs({ 0.5333, 0.64, 1, 1.5 }) do
        for _, width in ipairs({ 430, 250 }) do
            local ns, fx = load({ tabs = true })
            UIParent:SetScale(scale)
            fx.DUI:Set("Chat", "width", width)
            stub.RunTimers()
            fit(ns, fx)
            local what = ("scale %s, width %d"):format(scale, width)
            for _, side in ipairs({ false, true }) do
                local w2 = what .. (side and ", second panel" or "")
                local tabsR, iconsL, iconsR, rects, d = room(ns, side)
                T.truthy(d and #d.tabs.buttons >= 1, w2 .. ": tabs drawn")
                T.truthy(#rects == (side and 3 or 5), w2 .. ": icons drawn")
                T.truthy(tabsR <= iconsL + 0.01, ("%s: tabs and + end at %.2f, icons start at %.2f"):format(w2, tabsR, iconsL))
                for i = 2, #rects do
                    T.truthy(rects[i].l >= rects[i - 1].r - 0.01, ("%s: %s after %s"):format(w2, rects[i].k, rects[i - 1].k))
                end
                local strip = ns.Daylight.Chat.Strip(side)
                for _, k in ipairs(ns.ChatIcons.Pane(side).keys) do
                    T.falsy(under(ns.ChatIcons.Pane(side).icons[k].frame, strip), w2 .. ": " .. k .. " is not in the clipping strip")
                end
                local c = clipOf(ns, side)
                local _, r = edges(ns, d.plus)
                T.truthy(r <= c.r + 0.01, w2 .. ": the + inside the clip")
                local win = ns.ChatPanel.Panel(side)
                local wl, wr, wt = edges(ns, win.frame)
                T.near(iconsR, wr - win.geo.pad, 0.01, w2 .. ": the last icon ends pad px in from the rail's right")
                local mid = (rects[1].t + rects[1].b) / 2
                T.near(mid, wt - win.geo.tab / 2, 0.51, w2 .. ": centered on the rail")
                T.truthy(iconsL > wl, w2 .. ": inside the rail")
            end
            UIParent:SetScale(1)
        end
    end
end)

T.test("chat icons: size or opacity 0 draws nothing and gives the tabs the room; the icons' settings reset together", function()
    local ns, fx = load({ tabs = true })
    fit(ns, fx)
    local st = ns.ChatPanel.Instance().store
    local c = clipOf(ns, false)
    local tabsR = room(ns, false)
    T.truthy(tabsR < c.r - 20, "the icons hold the right end")
    for _, set in ipairs({ { "icons.size", 0 }, { "icons.alpha", 0 } }) do
        ns.ChatPanel.Set(set[1], set[2])
        ns.ChatPanel.Follow()
        stub.RunTimers()
        local P = ns.ChatIcons.Pane(false)
        T.eq(#P.keys, 0, set[1] .. " 0: no icon")
        for _, ic in pairs(P.icons) do T.falsy(ic.frame:IsShown(), set[1] .. " 0: nothing drawn") end
        T.isnil(ns.ChatIcons.Stop(false, ns.ChatPanel.Panel().frame), "no stop")
        local r = room(ns, false)
        T.near(r, c.r, 1, set[1] .. " 0: the + reaches the clip's right")
        T.eq(theirs(ns, "chat"), "", "Daylight UI's stay hidden: the player chose none")
        T.falsy(ns.ChatIcons.MenuHeld(), "the menu button is let go")
        ns.ChatPanel.ResetPart("icons")
        ns.ChatPanel.Follow()
    end
    ns.ChatPanel.Set("icons.size", 24)
    ns.ChatPanel.Set("icons.spacing", 2)
    ns.ChatPanel.Follow()
    local P = ns.ChatIcons.Pane(false)
    local a, b = P.icons.copy.at, P.icons.lock.at
    T.eq(b.x - (a.x + a.w), math.floor(2 / 1.2 * ns.Layout.PxPerUnit() + 0.5), "spacing in reference px")
    T.eq(P.icons.copy.rect.glyph, math.floor(24 / 1.2 * ns.Layout.PxPerUnit() + 0.5), "size in reference px")
    T.eq(a.w, math.floor(36 / 1.2 * ns.Layout.PxPerUnit() + 0.5), "the area keeps 24 to 16")
    ns.ChatPanel.ResetPart("icons")
    for _, k in ipairs(ns.ChatPanel.ICON_KEYS) do T.isnil(rawget(st, k), k .. " reset") end
    T.eq(st["icons.size"] .. "/" .. st["icons.spacing"] .. "/" .. st["icons.alpha"], "16/7/1", "the curated defaults")
end)

T.test("chat icons: cream at rest and the accent on hover by default; the colors and opacity are the player's", function()
    local ns = load()
    local St = ns.Style
    local P = ns.ChatIcons.Pane(false)
    local c = P.icons.copy
    T.rgb(c.color, St.ICON.rest, "cream #E5D6B9 at rest")
    T.eq(St.ToHex(ns.ChatPanel.DEFAULTS["icons.color"]), "#E5D6B9")
    ns.API.MotionOn = function() return false end
    c.frame:GetScript("OnEnter")(c.frame)
    T.rgb(c.color, St.Accent(), "the accent on hover")
    c.frame:GetScript("OnLeave")(c.frame)
    ns.ChatPanel.Set("icons.color", { 1, 0, 0 })
    ns.ChatPanel.Set("icons.hover", "custom")
    ns.ChatPanel.Set("icons.hoverColor", { 0, 1, 0 })
    ns.ChatPanel.Set("icons.alpha", 0.5)
    ns.ChatPanel.Follow()
    T.rgb(c.color, { 1, 0, 0 }, "the player's rest color")
    T.eq(c.frame:GetAlpha(), 0.5, "the player's opacity")
    c.frame:GetScript("OnEnter")(c.frame)
    T.rgb(c.color, { 0, 1, 0 }, "the player's hover color")
end)

T.test("chat icons settings: live only on the rail with a rail; a custom hover color waits for Custom; each with a reason", function()
    local ns = load({ tabs = true })
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local c = {}
    for _, row in ipairs(win.page.rows) do
        for _, x in ipairs(row.controls or {}) do
            if x and x.label then c[T.label(x)] = x end
        end
    end
    local labels = { "Icon color", "Icon hover color", "Custom hover color", "Icon opacity", "Icon size (px)", "Icon spacing (px)" }
    for _, l in ipairs(labels) do T.truthy(c[l], l) end
    local function off(l) return c[l].o.disabled() end
    T.falsy(off("Icon color") or off("Icon opacity") or off("Icon size (px)") or off("Icon spacing (px)"), "live on the rail")
    T.truthy(off("Custom hover color"), "waits for Custom")
    T.truthy(c["Custom hover color"].o.reason():find("class color", 1, true))
    ns.ChatPanel.Set("icons.hover", "custom")
    T.falsy(off("Custom hover color"), "Custom: live")
    ns.ChatPanel.Set("icons.size", 0)
    T.truthy(off("Icon color") and off("Icon spacing (px)"), "size 0: nothing to color or space")
    T.falsy(off("Icon size (px)") or off("Icon opacity"), "the size and opacity stay live to bring them back")
    ns.ChatPanel.Set("icons.size", 16)
    ns.ChatPanel.Set("window.tab", 0)
    T.truthy(off("Icon size (px)"), "no rail: Daylight UI's own icons")
    T.truthy(c["Icon size (px)"].o.reason():find("height is 0", 1, true))
    ns.ChatPanel.Set("window.tab", 18)
    ns.ChatPanel.Set("look", "tonal")
    T.truthy(off("Icon size (px)") and c["Icon size (px)"].o.reason():find("Header band", 1, true), "the header band keeps Daylight UI's")
    ns.Workspace.Close()
end)

T.test("chat icons: the whisper count takes the unread count's color and opacity", function()
    local ns, fx = load({ tabs = true })
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    ns.API.ClassColor = function() return 0.25, 0.78, 0.92 end
    ns.API.Accent = function() return 0, 0, 1 end
    ns.API.ChatWhispersUnread = function() return 2 end
    local function look()
        fx.DUI.Fire("ChatWhispersChanged")
        stub.RunTimers()
        local r, g, b, a = ns.ChatIcons.Pane(false).icons.whispers.count:GetTextColor()
        return string.format("%.2f %.2f %.2f %.2f", r, g, b, a or 1)
    end
    local c = ns.Style.Readable({ 0.25, 0.78, 0.92 }, ns.Style.HeaderGrounds(ns.ChatPanel.Settings()[ns.ChatPanel.RAIL_PREFIX .. "rail.color"]))
    T.eq(look(), ("%.2f %.2f %.2f 1.00"):format(c[1], c[2], c[3]), "the class color, as it reads on the header")
    ns.ChatPanel.Set("unreadColor", { 0, 1, 0 })
    ns.ChatPanel.Set("unreadSource", "custom")
    ns.ChatPanel.Set("unreadAlpha", 0.5)
    T.eq(look(), "0.00 1.00 0.00 0.50", "custom")
end)

T.test("chat icons: an idle pass writes no whisper count color", function()
    local ns, fx = load({ tabs = true })
    ns.API.ChatWhispersUnread = function() return 2 end
    fx.DUI.Fire("ChatWhispersChanged")
    stub.RunTimers()
    local fs, n = ns.ChatIcons.Pane(false).icons.whispers.count, 0
    local set = fs.SetTextColor
    fs.SetTextColor = function(...) n = n + 1; return set(...) end
    for _ = 1, 3 do
        fx.DUI.Fire("ChatWhispersChanged")
        ns.ChatPanel.Redraw()
        stub.RunTimers()
    end
    T.eq(n, 0)
end)

-- == The chat off: the page plans the window it would draw (DECISIONS D15 Q4, D17, D28) ==

local function planned(ns)
    local p, row = ns.ChatPanel.Shown(), ns.ChatTabs.Row()
    local names = {}
    for i, t in ipairs(row.tabs) do names[i] = t.name .. (t.picked and "*" or "") end
    return table.concat({ p.w, p.h, p.geo.top, p.geo.left, tostring(p.geo.room), tostring(ns.ChatPanel.RailLimit("gap")),
        tostring(ns.ChatPanel.RailBare()), row.s, row.w, row.x, row.room, table.concat(names, " ") }, "|")
end

for _, case in ipairs({
    { "the default look" },
    { "the headset on", setup = function(DUI) DUI:Set("Chat", "voiceButton", true) end },
    { "bigger icons, further apart", set = { ["icons.size"] = 22, ["icons.spacing"] = 12 } },
    { "a taller rail and a wide pad", set = { ["window.tab"] = 30, ["window.pad"] = 12, ["window.gap"] = 9 } },
    { "no rail", set = { ["window.tab"] = 0 } },
    { "no icons", set = { ["icons.alpha"] = 0 } },
    { "the header band", set = { look = "tonal" } },
}) do
    T.test("chat off: the page plans the window and the tab row the chat draws once on, with " .. case[1], function()
        local ns, fx = load({ setup = function(DUI) DUI:Set("Chat", "voiceButton", false) end })
        if case.setup then case.setup(fx.DUI) end
        for k, v in pairs(case.set or {}) do ns.ChatPanel.Set(k, v) end
        local function lay()
            for _ = 1, 2 do stub.RunTimers() end
            Clip.Lay(ns)
            Clip.Measure(ns.ChatPanel.Panel().frame)
            ns.ChatPanel.Layout()
            ns.ChatPanel.Request()
            stub.RunTimers()
        end
        lay()
        T.eq(ns.ChatPanel.State(), "taken")
        local live = planned(ns)
        fx.DUI:Set("PenUltimateUI", "chat.enabled", false)
        lay()
        T.eq(ns.ChatPanel.State(), "off")
        local win = ns.ChatPanel.Panel()
        win.geo, win.w, win.h, win.scale = nil, nil, nil, nil
        T.eq(planned(ns), live, "the plan while off")
    end)
end
