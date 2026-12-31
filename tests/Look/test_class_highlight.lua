local stub = require("stub")
local Clip = require("chat_clip")
require("former_look").Use()

-- The highlight that sweeps in on activation takes the class color (docs/DECISIONS.md D16;
-- docs/tasks/class-highlight.yaml): the chat's typing field and every Panel.Tabs strip.

local MAGE, WARRIOR = { 0.25, 0.78, 0.92 }, { 0.78, 0.61, 0.43 }

-- Sets the class color Daylight UI gives, apart from its accent.
local function classIs(ns, c)
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    ns.API.ClassColor = function() return c[1], c[2], c[3] end
end

local function vertex(t)
    local r, g, b = t:GetVertexColor()
    return { r, g, b }
end

-- A gradient piece's color at its left end, and its opacity there.
local function washOf(t)
    local g = rawget(t, "__gradient")
    local a = g[2]
    return { a.r, a.g, a.b }, a.a
end

-- PinnoUI's chat on Daylight UI's own chat module.
local function chat()
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
    end })
    local reg = { cbs = {} }
    function reg:RegisterCallback(event, fn, owner) self.cbs[event] = { fn = fn, owner = owner } end
    function reg:UnregisterCallback(event) self.cbs[event] = nil end
    function reg:Fire(event, box) self.cbs[event].fn(self.cbs[event].owner, box) end
    _G.EventRegistry = reg
    classIs(ns, MAGE)
    ns.API.MotionOn = function() return false end
    DUI:Set("PinnoUI", "chat.enabled", true)
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    local area = ns.ChatPanel.Instance().area
    for _, f in ipairs({ ns.Daylight.Chat.Lines(), area }) do f:SetSize(400, 180) end
    Clip.Lay(ns)
    Clip.Measure(ns.ChatPanel.Panel().frame)
    ns.ChatPanel.Layout()
    stub.RunTimers()
    return ns, reg
end

T.test("class highlight: the typing field's line and wash are the class color, and follow it live", function()
    local ns, reg = chat()
    local F = ns.ChatField.Frames()
    ns.ChatPanel.Set("field.wash", 0.18)
    reg:Fire(ns.ChatField.GAINED, _G.ChatFrame1EditBox)
    T.rgb(vertex(F.view.jk["field:lineOn"]), MAGE, "the active line")
    local ground = ns.Palette.Of(ns.ChatPanel.DEFAULTS["field.typing"])
    T.rgb(vertex(F.view.jk["field:on"]), ns.Style.Mix(ground, ns.Style.Dusk(MAGE, ns.Style.CHAT.fieldShade), 0.18), "the ground, tinted at 18%")
    classIs(ns, WARRIOR)
    ns.ChatPanel.Follow()
    T.rgb(vertex(F.view.jk["field:lineOn"]), WARRIOR, "a palette change reaches the field while it is active")
    T.rgb(vertex(F.view.jk["field:on"]), ns.Style.Mix(ground, ns.Style.Dusk(WARRIOR, ns.Style.CHAT.fieldShade), 0.18), "and its tint")
    ns.API.ClassColor = function() return stub.Secret(1), stub.Secret(1), stub.Secret(1) end
    T.noerror(ns.ChatPanel.Follow, "a secret class color")
    T.rgb(vertex(F.view.jk["field:lineOn"]), ns.Style.PANEL.accent, "a secret class color draws the plain fallback")
end)

T.test("class highlight: the field's custom color and opacities are the player's; Reset clears them all", function()
    local ns, reg = chat()
    local CP, F = ns.ChatPanel, ns.ChatField.Frames()
    local st = CP.Instance().store
    for _, k in ipairs(CP.FIELD_KEYS) do T.isnil(rawget(st, k), k .. " is stored only when set") end
    reg:Fire(ns.ChatField.GAINED, _G.ChatFrame1EditBox)
    CP.Set("field.color", { 1, 0, 0 })
    T.rgb(vertex(F.view.jk["field:lineOn"]), MAGE, "a custom color waits for Custom color")
    CP.Set("field.source", "custom")
    CP.Set("field.wash", 0.5)
    CP.Set("field.line", 0.6)
    T.rgb(vertex(F.view.jk["field:lineOn"]), { 1, 0, 0 }, "custom")
    T.near(F.view.jk["field:lineOn"]:GetAlpha(), 0.6, 1e-9, "the active line's opacity")
    local ground = ns.Palette.Of(CP.DEFAULTS["field.typing"])
    T.rgb(vertex(F.view.jk["field:on"]), ns.Style.Mix(ground, ns.Style.Dusk({ 1, 0, 0 }, ns.Style.CHAT.fieldShade), 0.5), "the tint's strength")
    CP.Set("field.wash", 0)
    CP.Set("field.line", 0)
    T.rgb(vertex(F.view.jk["field:on"]), ground, "0 is no tint")
    T.isnil(F.view.jk["field:lineOn"], "0 draws no active line")
    CP.ResetPart("field")
    for _, k in ipairs(CP.FIELD_KEYS) do T.isnil(rawget(st, k), k .. " reset") end
    T.rgb(vertex(F.view.jk["field:lineOn"]), MAGE)
end)

T.test("class highlight: the chat page's rows write the field's keys, and the preview shows the field active", function()
    local ns = chat()
    ns.Workspace.Open("chat")
    ns.Workspace.SelectTab(2)
    local c = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, x in ipairs(row.controls or {}) do if x and x.label then c[x.label:GetText()] = x end end
    end
    for _, l in ipairs({ "Highlight color", "Custom highlight color", "Highlight tint opacity", "Active line opacity", "Active line size",
        "Box color", "Whisper reply box color", "Box opacity", "Box edge opacity", "Channel tag opacity" }) do
        T.truthy(c[l], l)
    end
    T.eq(c["Highlight color"].o.get(), "class", "the class color by default")
    T.truthy(c["Custom highlight color"].o.disabled(), "waits for Custom color")
    local art = function(k) return ns.WorkspaceChat.Specimen().field.jk[k] end
    T.rgb(vertex(art("field:lineOn")), MAGE, "the preview's active line")
    T.truthy(art("field:on") and art("field:lineRight"), "active across the whole field")
    T.rgb(c["Box color"].o.get(), ns.ChatPanel.FieldLook(ns.ChatPanel.Instance().store).typing, "the box's own row shows the shade on screen")
    T.falsy(c["Highlight tint opacity"].o.disabled(), "its tint is live")
    c["Highlight color"].o.set("custom")
    T.falsy(c["Custom highlight color"].o.disabled(), "live")
    c["Custom highlight color"].o.set({ 0, 1, 0 })
    c["Active line opacity"].o.set(40)
    T.rgb(vertex(art("field:lineOn")), { 0, 1, 0 }, "the preview follows the color")
    T.near(art("field:lineOn"):GetAlpha(), 0.4, 1e-9, "and the opacity")
    T.eq(ns.ChatPanel.Instance().store["field.line"], 0.4)
    ns.Workspace.Close()
end)

T.test("class highlight: the chat page's preview shows the picked tab's tag over the title bar, whose dark letters need it", function()
    local ns = chat()
    ns.Links.SetGlobal("panel.tag", true)
    ns.Links.SetGlobal("bar.source", "class")
    stub.RunTimers()
    ns.Workspace.Open("chat")
    local rail = ns.WorkspaceChat.Specimen().rail
    local ORDER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3 }
    local function high(t)
        local layer, sub = t:GetDrawLayer()
        return ORDER[layer] * 100 + sub
    end
    local fill, strip = rail.tabs.cell.fill, rail.titleStrip
    T.truthy(fill:IsShown() and strip:IsShown())
    T.eq(fill:GetParent(), strip:GetParent(), "on one frame, so their layers decide")
    T.truthy(high(fill) > high(strip), "over the title bar")
    if strip.titleDots then T.truthy(high(fill) > high(strip.titleDots), "and over its dots") end
    ns.Workspace.Close()
end)

T.test("class highlight: every Panel.Tabs style but the rail's sweeps in the class color and follows it at rest and on the move", function()
    local _, ns = stub.LoadPlugin({ module = true })
    classIs(ns, MAGE)
    local p = ns.Panel.New({ title = "Chat", w = 300, h = 166 })
    for name, o in pairs({ plain = {}, wash = { style = "wash" }, vertical = { vertical = true }, box = { vertical = true, box = 4 } }) do
        o.labels, o.w, o.motionOn = { "A", "B", "C" }, 288, function() return true end
        local s = ns.Panel.Tabs(p.content, o)
        T.rgb(vertex(s.top.jk.line), MAGE, name .. ": the line")
        if name == "wash" then T.rgb((washOf(s.view.jk.wash)), MAGE, "wash: the wash") end
        classIs(ns, WARRIOR)
        ns.Panel.RecolorTabs(s)
        T.rgb(vertex(s.top.jk.line), WARRIOR, name .. ": follows a palette change at rest")
        ns.Panel.Select(s, 3)
        classIs(ns, MAGE)
        ns.Panel.RecolorTabs(s)
        T.truthy(s.line[1] < 150, name .. ": a recolor leaves the move alone")
        s.driver:GetScript("OnUpdate")(s.driver, 0.1)
        T.rgb(vertex(s.top.jk.line), MAGE, name .. ": follows it on the move")
    end
    local rail = ns.Panel.Tabs(p.content, { labels = { "A", "B" }, w = 200, style = "rail",
        underline = { size = 2, inset = 0, clear = 2, border = 0 }, colors = { underline = { 1, 0, 1 } } })
    T.rgb(vertex(rail.top.jk["line:1"]), { 1, 0, 1 }, "the rail's underline keeps the player's color")
end)

T.test("class highlight: the header band look's tabs take it and follow it; its corners keep the accent", function()
    local ns = chat()
    ns.ChatPanel.Set("look", "tonal")
    stub.RunTimers()
    ns.ChatPanel.Follow()
    local strip = ns.ChatTabs.Strip(false)
    T.eq(strip.tabs.o.style, "wash")
    T.rgb(vertex(strip.tabs.top.jk.line), MAGE, "the indicator")
    T.rgb((washOf(strip.tabs.view.jk.wash)), MAGE, "the wash")
    T.rgb(vertex(ns.ChatPanel.Panel().art.jk["chat:pRun"]), { ns.Style.Color("accent") }, "the corner is not a highlight")
    classIs(ns, WARRIOR)
    ns.ChatPanel.Follow()
    T.rgb(vertex(ns.ChatTabs.Strip(false).tabs.top.jk.line), WARRIOR, "live")
end)

T.test("class highlight: the close control and an icon light in the class color, not the fixed accent", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local gold = { 0.9, 0.7, 0.1 }
    local real = ns.Style.Accent
    ns.Style.Accent = function() return gold end
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(300, 200)
    local off = function() return false end
    local close = ns.Controls.Close(host, { run = function() end, motionOn = off })
    close:Layout(host, 30, 4, 1)
    local icon = ns.Controls.Icon(host, { glyph = "menu", run = function() end, motionOn = off })
    if icon.Layout then icon:Layout(1) end
    for _, c in ipairs({ close, icon }) do
        c.frame:GetScript("OnEnter")(c.frame)
        T.rgb(c.color, gold)
    end
    ns.Style.Accent = real
end)
