local stub = require("stub")
local Clip = require("chat_clip")
require("former_look").Use()

-- The chat window on the rail window (Study 037 D R2; docs/tasks/p1-chat.yaml): a
-- Panel.RailWindow placed round Daylight UI's lines frame by content rect, its tabs on the rail
-- with the class underline, the stationary field in the body's strip, and the header band look
-- kept as a choice. Every case runs on Daylight UI's own chat module.

-- PenUltimate UI's chat on Daylight UI's real chat, with one game window and its typing box, its
-- lines 400 x 180. o.tabs adds a tab on the second panel to Daylight UI's own. The game's
-- EventRegistry is a recorder the test fires.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
    end })
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    local fx = { reg = { cbs = {} }, DUI = DUI }
    function fx.reg:RegisterCallback(event, fn, owner) self.cbs[event] = { fn = fn, owner = owner } end
    function fx.reg:UnregisterCallback(event) self.cbs[event] = nil end
    function fx.reg:Fire(event, box)
        local c = self.cbs[event]
        if c then c.fn(c.owner, box) end
    end
    _G.EventRegistry = fx.reg
    if o.motion then ns.API.MotionOn = function() return o.motion() end end
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    if o.tabs then
        ns.API.AddChatTab(false, true)
        ns.API.SelectChatTab(1)
        stub.RunTimers()
    end
    fx.lines, fx.holder = ns.Daylight.Chat.Lines(), ns.Daylight.Chat.Holder()

    -- The harness lays nothing out: the lines' spot gets the size the game would give it.

    local area = ns.ChatPanel.Instance().area
    fx.lines:SetSize(400, 180)
    if area and area ~= fx.lines then area:SetSize(400, 180) end

    -- Daylight UI's tab strip and the lines' spot where the client lays them out, so the
    -- strip's clip reads as in game.

    fx.strip, fx.area = Clip.Lay(ns)

    -- o.clip: the row the strip is in clips its children where the strip does.

    if o.clip then
        fx.row = fx.strip:GetParent()
        fx.row:SetClipsChildren(true)
        fx.row.placed = true
        for _, k in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do
            fx.row[k] = function() return fx.strip[k](fx.strip) end
        end
    end
    Clip.Measure(ns.ChatPanel.Panel().frame)
    Clip.LaySide(ns)
    ns.ChatPanel.Layout()
    stub.RunTimers()
    return ns, fx
end

local function shown(view, prefix)
    local n = 0
    for key, t in pairs(view.jk) do
        if (not prefix or key:find(prefix, 1, true) == 1) and t:IsShown() then n = n + 1 end
    end
    return n
end

local function rect(r) return ("%d,%d %dx%d"):format(r.x, r.y, r.w, r.h) end

local function names(ns, side)
    local out = {}
    for _, t in ipairs(ns.API.ChatTabs()) do
        if (t.side == true) == side then out[#out + 1] = t.name end
    end
    return table.concat(out, ",")
end

-- == The window ==

T.test("chat rail: the window is a Panel.RailWindow round Daylight UI's lines by content rect; the lines never move", function()
    local ns, fx = load()
    local p0 = { fx.lines:GetPoint(1) }
    ns.ChatPanel.Layout()
    local win = ns.ChatPanel.Panel()
    T.eq(ns.ChatPanel.Look(ns.ChatPanel.Instance().store), "rail", "the curated default")
    local w = win.rail
    T.truthy(w and w.railHousing and w.bodyHousing and w.frame:IsShown(), "a Panel.RailWindow")
    T.eq(w.frame:GetParent(), win.frame, "inside the window's frame: it fades and hides with it")
    T.eq(win.frame:GetParent(), fx.holder, "in Daylight UI's holder")
    local area = ns.ChatPanel.Instance().area or fx.lines
    local unit = ns.Geometry.Px(win.frame, 1)
    local mw, mh = math.floor(area:GetWidth() / unit + 0.5), math.floor(area:GetHeight() / unit + 0.5)
    T.truthy(mw > 100 and mh > 50, "the lines have a size: " .. mw .. " x " .. mh)
    local g = win.geo
    T.eq(g.strip, 36 + 7, "the field's strip, as the tonal window keeps it")
    T.eq(rect(w.rects.content), ("0,0 %dx%d"):format(mw, mh + 43), "the content: the lines and the strip below them")
    T.eq(rect(w.rects.body), ("-6,-6 %dx%d"):format(mw + 12, mh + 43 + 12), "the body pad 6 round it")
    T.eq(rect(w.rects.rail), ("-6,-%d %dx%d"):format(6 + 3 + g.tab, mw + 12, g.tab), "the rail 3 above the body")
    local _, rel, _, x, y = w.frame:GetPoint(1)
    T.eq(rel, area, "placed from the lines' spot")
    T.eq(x, -ns.Geometry.Px(area, 6))
    T.eq(y, ns.Geometry.Px(area, 6 + 3 + g.tab))
    T.eq(win.w .. "x" .. win.h, (mw + 12) .. "x" .. (g.tab + 3 + 6 + mh + 43 + 6), "the window's frame is the outer rect")
    local _, frel, _, fx0, fy0 = win.frame:GetPoint(1)
    T.eq(frel, area)
    T.near(fx0, x, 1e-9, "and sits where the rail window does")
    T.near(fy0, y, 1e-9)
    local p1 = { fx.lines:GetPoint(1) }
    T.eq(table.concat({ tostring(p1[2]), p1[4], p1[5] }, ","), table.concat({ tostring(p0[2]), p0[4], p0[5] }, ","),
        "the lines stay where Daylight UI put them")
    T.eq(shown(win.back) + shown(win.art), 0, "no tonal art")
end)

T.test("chat rail: the handoff's values, the class perimeter first, Graphite and custom by choice", function()
    local ns = load()
    local St = ns.Style
    local win = ns.ChatPanel.Panel()
    local v = win.values
    T.eq(St.ToHex(v.rail.color) .. " " .. v.rail.alpha, "#151719 1")
    T.eq(St.ToHex(v.body.color) .. " " .. v.body.alpha, "#1A2022 0.8")
    T.eq(St.ToHex(v.border.color) .. " " .. v.border.size, St.ToHex(St.M028.classes.MAGE[1]) .. " 1.25", "class 1.25 on each")
    T.eq(v.gap .. "/" .. v.pad, "3/6")
    T.eq(St.ToHex(v.shadow.color) .. " " .. v.shadow.alpha .. " " .. v.shadow.sigma .. " " .. v.shadow.y, "#000000 0.65 3 -3")
    T.eq(ns.ChatPanel.RailValues(ns.ChatPanel.Instance().store, "MAGE").tab, 30, "tab 30")
    local rh, bh = win.rail.railHousing, win.rail.bodyHousing
    T.truthy(rh.well:IsShown() and bh.well:IsShown(), "both wells")
    T.truthy(shown(rh.view) > 0 and shown(bh.view) > 0, "both perimeters")
    T.truthy(rh.shadow.used > 0 and bh.shadow.used > 0, "a shadow on each")
    ns.ChatPanel.Set("window.border.source", "graphite")
    T.eq(St.ToHex(win.values.border.color), "#343E40", "Graphite")
    ns.ChatPanel.Set("window.border.source", "custom")
    ns.ChatPanel.Set("window.border.color", { 1, 0, 0 })
    T.eq(St.ToHex(win.values.border.color), "#FF0000", "custom")
end)

T.test("chat rail: every layer turns off, fades and sizes from its own setting; the window resets", function()
    local ns = load()
    local win = ns.ChatPanel.Panel()
    local st = ns.ChatPanel.Instance().store
    local rh, bh = win.rail.railHousing, win.rail.bodyHousing
    ns.ChatPanel.Set("window.rail.on", false)
    T.falsy(rh.well:IsShown(), "rail off: no well")
    ns.ChatPanel.Set("window.body.alpha", 0)
    T.falsy(bh.well:IsShown(), "body at 0: no well")
    ns.ChatPanel.Set("window.border.on", false)
    T.eq(shown(rh.view) + shown(bh.view), 0, "border off: no perimeter")
    ns.ChatPanel.Set("window.shadow.alpha", 0)
    T.eq(rh.shadow.used + bh.shadow.used, 0, "shadow at 0: none")
    ns.ChatPanel.Set("window.pad", 10)
    T.eq(win.rail.rects.body.x, -10, "the pad is the player's")
    for _, p in ipairs(ns.Style.WINDOW_RAIL_PROPS) do
        T.truthy(ns.ChatPanel.DEFAULTS["window." .. p[1]] ~= nil, p[1] .. " has a curated default")
    end
    ns.ChatPanel.ResetPart("window")
    for _, key in ipairs(ns.ChatPanel.WINDOW_KEYS) do T.isnil(rawget(st, key), key .. " follows its default again") end
    T.truthy(rh.well:IsShown() and bh.well:IsShown(), "drawn whole again")
    T.eq(win.rail.rects.body.x, -6)
end)

T.test("chat rail: a tab label taller than the rail grows it; Daylight UI's text sizes stay the source", function()
    local ns, fx = load()
    local win = ns.ChatPanel.Panel()
    local st = ns.ChatPanel.Instance().store
    T.eq(win.geo.tab, math.max(30, ns.ChatPanel.TabText(st, 1).size + 2), "30, or the label and 1 px above and below")
    fx.DUI:Set("Chat", "tabSize", 30)
    stub.RunTimers()
    ns.ChatPanel.Layout()
    T.eq(win.geo.tab, ns.ChatPanel.TabText(st, 1).size + 2, "grown for a large label")
    T.truthy(win.geo.tab > 30)
    T.eq(win.rail.rects.rail.h, win.geo.tab, "and drawn so")
    T.isnil(rawget(st, "window.tab"), "the saved rail height is not rewritten")
    for _, key in ipairs({ "textSize", "lineSpacing", "tabSize", "font" }) do
        T.isnil(ns.ChatPanel.DEFAULTS[key], key .. ": PenUltimate UI keeps no second owner of Daylight UI's text")
    end
end)

-- == Tabs ==

T.test("chat rail: the tabs sit on the rail with the class underline, 1.25 px, inset 3, 2 px clear of the stroke", function()
    local ns = load({ tabs = true })
    local win = ns.ChatPanel.Panel()
    local d = ns.ChatTabs.Strip(false)
    T.eq(d.tabs.o.style, "rail")
    T.eq(d.frame:GetParent(), ns.Daylight.Chat.Strip(false):GetParent(), "in the row of Daylight UI's strip: above the chat, hidden with it")
    local _, rel, _, x, y = d.frame:GetPoint(1)
    T.eq(rel, win.frame)
    T.truthy(x == 0 and y == 0, "over the rail from the window's top left corner: " .. x .. "," .. y)
    T.eq(d.thick, win.geo.tab, "the rail's height")
    local u = d.tabs.o.underline
    T.eq(table.concat({ u.size, u.inset, u.clear, u.border }, ","), "1.25,3,2,1.25")
    local sp = d.spans
    local want = {}
    for n in names(ns, false):gmatch("[^,]+") do want[#want + 1] = n end
    T.truthy(#want >= 3, "Daylight UI's corner tabs: " .. names(ns, false))
    T.eq(#sp, #want, "one span each")
    T.near(sp[2][2] - sp[2][1], sp[1][2] - sp[1][1], 1, "equal spans, within the rounding")
    T.eq(sp[2][1], sp[1][2], "side by side")
    local px = ns.Construct.RailUnderline(sp[1][1], sp[1][2], d.thick, u)
    T.eq(shown(d.tabs.top, "line:"), #px, "the underline's pixels under the first")
    local r, g, b = d.tabs.top.jk["line:1"]:GetVertexColor()
    local m = ns.Style.M028.classes.MAGE[1]
    T.near(r + g + b, m[1] + m[2] + m[3], 1e-6, "in the class pigment")
    for k = 1, #want do T.eq(stub.Text(d.tabs.buttons[k].text), want[k], "Daylight UI's tab names") end
    T.eq(#ns.ChatTabs.Strip(true).tabs.buttons, 1, "the second panel's tab stays in its strip")
    ns.ChatPanel.Set("window.underline.on", false)
    T.eq(shown(ns.ChatTabs.Strip(false).tabs.top, "line:"), 0, "underline off: none")
    T.eq(ns.ChatTabs.Strip(false), d, "changed in place, not rebuilt")
end)

-- A frame's anchors and size, as one string.
local function place(f)
    local out = {}
    for i = 1, f:GetNumPoints() do
        local p = { f:GetPoint(i) }
        out[#out + 1] = table.concat({ tostring(p[1]), tostring(p[2]), tostring(p[3]), tostring(p[4]), tostring(p[5]) }, ",")
    end
    return table.concat(out, ";") .. " " .. f:GetWidth() .. "x" .. f:GetHeight()
end

T.test("chat rail: a rail of height 0 draws no tabs and Daylight UI's own come back; a height brings PenUltimate UI's back whole", function()
    local ns, fx = load({ tabs = true })
    local B = fx.DUI:GetModule("Chat").ns.Box
    local strip = ns.Daylight.Chat.Strip(false)
    local before = place(strip)
    T.truthy(B.TabsHidden(), "PenUltimate UI draws the tabs")
    local d, side = ns.ChatTabs.Strip(false), ns.ChatTabs.Strip(true)
    local want = #d.tabs.buttons
    ns.ChatPanel.Set("window.tab", 0)
    stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    T.eq(win.geo.tab, 0, "no rail")
    T.falsy(win.rail.rail:IsShown(), "the rail's housing hidden")
    T.falsy(B.TabsHidden(), "Daylight UI's own tabs are back")
    T.truthy(ns.ChatTabs.On() and ns.ChatTabs.Yielded(), "PenUltimate UI's tabs stand aside, still listening")
    T.isnil(ns.ChatTabs.Strip(false), "no strip of PenUltimate UI's")
    T.isnil(ns.ChatTabs.Strip(true))
    T.falsy(d.frame:IsShown(), "the strip's frame hidden")
    T.falsy(d.plus:IsShown(), "the + hidden")
    for k, b in ipairs(d.tabs.buttons) do T.falsy(b:IsShown(), "tab " .. k .. " hidden") end
    T.falsy(side.frame:IsShown(), "the second panel's too")
    ns.ChatPanel.Follow()
    ns.ChatTabs.Refresh()
    stub.RunTimers()
    T.falsy(B.TabsHidden(), "a follow and a refresh leave Daylight UI's tabs shown")
    T.eq(place(strip), before, "Daylight UI's strip keeps its anchors and size")
    ns.ChatPanel.Set("window.tab", 18)
    stub.RunTimers()
    T.truthy(B.TabsHidden(), "a rail again: Daylight UI's tabs leave")
    T.falsy(ns.ChatTabs.Yielded())
    local now = ns.ChatTabs.Strip(false)
    T.truthy(now and now.frame:IsShown() and now.plus:IsShown(), "PenUltimate UI's strip and + back")
    T.eq(#now.tabs.buttons, want, "every tab")
    for k, b in ipairs(now.tabs.buttons) do T.truthy(b:IsShown(), "tab " .. k .. " shown") end
    T.eq(now.thick, win.geo.tab)
    T.eq(#ns.ChatTabs.Strip(true).tabs.buttons, 1, "the second panel's tab back in its strip")
    T.eq(place(strip), before, "Daylight UI's strip unchanged")
    ns.ChatPanel.Set("window.tab", 0)
    stub.RunTimers()
    fx.DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    T.falsy(B.TabsHidden(), "off from a bare rail: Daylight UI keeps its tabs")
    T.falsy(ns.ChatTabs.On())
    T.eq(place(strip), before)
end)

T.test("chat rail: a pick glides by Elastic and lands at 500 ms; a refresh or a follow never restarts it; motion off snaps", function()
    local motion = true
    local ns = load({ tabs = true, motion = function() return motion end })
    local d = ns.ChatTabs.Strip(false)
    local s = d.tabs
    local b3 = s.buttons[3]
    b3:GetScript("OnClick")(b3, "LeftButton")
    T.truthy(ns.API.ChatTabs()[3].picked, "Daylight UI picked the third")
    local tick = s.driver:GetScript("OnUpdate")
    T.truthy(tick, "the underline glides")
    tick(s.driver, 0.25)
    local mid = s.line[1] .. "-" .. s.line[2]
    T.truthy(s.line[1] < d.spans[1][2] and s.line[2] > d.spans[3][1], "stretched toward the union at mid-time: " .. mid
        .. " of " .. d.spans[1][1] .. "-" .. d.spans[3][2])
    stub.RunTimers()
    ns.ChatTabs.Refresh()
    ns.ChatPanel.Follow()
    T.eq(ns.ChatTabs.Strip(false).tabs, s, "no rebuild")
    T.eq(s.line[1] .. "-" .. s.line[2], mid, "drawn where it was")
    T.eq(s.driver:GetScript("OnUpdate"), tick, "the same move runs on")
    tick(s.driver, 0.25)
    T.eq(s.line[1] .. "-" .. s.line[2], d.spans[3][1] .. "-" .. d.spans[3][2], "lands on the third at 500 ms")
    T.isnil(s.driver:GetScript("OnUpdate"), "no work at rest")
    motion = false
    local b1 = s.buttons[1]
    b1:GetScript("OnClick")(b1, "LeftButton")
    T.eq(s.line[1] .. "-" .. s.line[2], d.spans[1][1] .. "-" .. d.spans[1][2], "motion off snaps")
    T.isnil(s.driver:GetScript("OnUpdate"))
end)

T.test("chat rail: the tab menu, a drag and the tooltip work on the rail's tabs", function()
    local ns = load({ tabs = true })
    local d = ns.ChatTabs.Strip(false)
    local menu
    local open = ns.Controls.Menu
    ns.Controls.Menu = function(_, o) menu = o; return {} end
    local b2 = d.tabs.buttons[2]
    b2:GetScript("OnClick")(b2, "RightButton")
    local keys = {}
    for _, c in ipairs(menu.choices()) do keys[#keys + 1] = c[1] end
    T.eq(table.concat(keys, ","), "show,rename,size,new,combat,panel,remove", "Daylight UI's tab menu, item for item")
    b2:GetScript("OnClick")(b2, "MiddleButton")
    T.eq(menu.choices()[1][1], "yes", "middle click asks before removing")
    ns.Controls.Menu = open
    local before = names(ns, false)
    local b1 = d.tabs.buttons[1]
    b1:GetScript("OnDragStart")(b1)
    b2.IsMouseOver = function() return true end
    b1:GetScript("OnDragStop")(b1)
    b2.IsMouseOver = nil
    stub.RunTimers()
    T.truthy(names(ns, false) ~= before, "a drag moves the tab in Daylight UI: " .. before .. " -> " .. names(ns, false))
    local was = rawget(_G, "GameTooltip")
    local tip = {}
    function tip:SetOwner(o) self.owner, self.lines = o, {} end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown = false end
    rawset(_G, "GameTooltip", tip)
    d = ns.ChatTabs.Strip(false)
    local b = d.tabs.buttons[2]
    b:GetScript("OnEnter")(b)
    T.eq(tip.lines[1], d.mine[2].name, "the tooltip names the tab")
    b:GetScript("OnLeave")(b)
    T.falsy(tip.shown)
    rawset(_G, "GameTooltip", was)
end)

-- == The field ==

T.test("chat rail: the stationary field sits in the body's strip below the lines and nothing moves while it opens", function()
    local ns, fx = load({ motion = function() return true end })
    local win, F = ns.ChatPanel.Panel(), ns.ChatField.Frames()
    T.truthy(ns.ChatPanel.FieldOn())
    T.eq(fx.DUI:Get("Chat", "boxInputAt"), "below", "the input position held Under the panel")
    local g = win.geo
    local area = ns.ChatPanel.Instance().area or fx.lines
    local unit = ns.Geometry.Px(win.frame, 1)
    local linesBottom = g.top + math.floor(area:GetHeight() / unit + 0.5)
    local fg = F.geo
    T.truthy(fg.y >= linesBottom, "below the lines")
    T.eq(fg.x .. "," .. (win.h - fg.y - fg.h) .. "," .. fg.h, "7,7,36", "7 in from the body's side and bottom, 36 tall for its text of 20")
    T.eq(win.h, win.rail.rects.outer.h, "the body's bottom is the window's")
    local box = rawget(_G, "ChatFrame1EditBox")
    local function snap()
        return table.concat({ win.w, win.h, select(4, win.frame:GetPoint(1)), select(5, win.frame:GetPoint(1)),
            select(4, F.slot:GetPoint(1)), select(5, F.slot:GetPoint(1)) }, ",")
    end
    local rest = snap()
    fx.reg:Fire(ns.ChatField.GAINED, box)
    T.truthy(F.driver:GetScript("OnUpdate"), "the field's art opens")
    F.driver:GetScript("OnUpdate")(F.driver, 0.1)
    ns.ChatPanel.Follow()
    T.eq(snap(), rest, "still while opening")
    fx.reg:Fire(ns.ChatField.LOST, box)
    F.driver:GetScript("OnUpdate")(F.driver, 1)
    ns.ChatPanel.Follow()
    T.eq(snap(), rest, "still when closed")
    local was = fx.DUI:Get("Chat", "topLine")
    fx.DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    T.falsy(win.frame:IsShown())
    T.truthy(fx.DUI:Get("Chat", "boxInputAt") ~= "below" or fx.DUI:Get("Chat", "topLine") ~= was,
        "off gives Daylight UI its own values back")
end)

T.test("chat rail: with no field there is no strip; the body frames the lines alone", function()
    local ns = load()
    local st = ns.ChatPanel.Instance().store
    local g = ns.ChatPanel.RailGeometry(st, 1, false)
    T.eq(g.strip, 0)
    T.eq(g.bottom, 6, "the pad alone below the lines")
    T.eq(ns.ChatPanel.RailGeometry(st, 1, true).bottom, 6 + 43)
end)

-- == The header band look ==

T.test("chat rail: the header band look stays a choice; each look keeps its settings", function()
    local ns = load({ tabs = true })
    local win = ns.ChatPanel.Panel()
    ns.ChatPanel.Set("reach", 0.5)
    ns.ChatPanel.Set("window.gap", 5)
    ns.ChatPanel.Set("look", "tonal")
    T.falsy(win.rail.frame:IsShown(), "the rail window put away")
    T.truthy(win.back.jk["chat:body"]:IsShown(), "the tonal body drawn")
    T.truthy(win.geo.header >= 36)
    T.eq(ns.ChatTabs.Strip(false).tabs.o.style, "wash", "wash tabs in its header")
    T.eq(ns.ChatField.Frames().geo.y + 36 + 7, win.h, "the field in the tonal strip")
    ns.ChatPanel.Set("look", "rail")
    T.truthy(win.rail.frame:IsShown(), "the rail window back")
    T.eq(shown(win.back), 0, "the tonal art cleared")
    T.eq(win.rail.rects.body.y - (win.rail.rects.rail.y + win.rail.rects.rail.h), 5, "the gap the player set")
    T.eq(ns.ChatTabs.Strip(false).tabs.o.style, "rail")
    T.eq(rawget(ns.ChatPanel.Instance().store, "reach"), 0.5, "the header band's own settings kept")
end)

-- == Settings ==

local function controls(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label then out[T.label(c)] = c end
        end
    end
    return out
end

T.test("chat rail settings: the look, then every rail layer, live only on its look; the header band's controls wait", function()
    local ns = load()
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local c = controls(win)
    for _, label in ipairs({ "Window look", "Tab height (px)", "Gap under the header (px)", "Padding round the lines (px)",
        "Header", "Header color", "Header opacity", "Body", "Body color", "Body opacity", "Border", "Border color",
        "Custom border color", "Border opacity", "Border thickness (px)", "Shadow", "Shadow color", "Shadow opacity",
        "Shadow softness (px)", "Tab underline", "Underline color", "Underline opacity", "Underline thickness (px)",
        "Underline inset (px)", "Underline lift (px)" }) do
        T.truthy(c[label], label)
    end
    local function off(label) return c[label].o.disabled and c[label].o.disabled() or false end
    T.falsy(off("Header opacity"), "rail controls live on the rail")
    T.truthy(off("Custom border color"), "a custom color waits for Custom")
    T.truthy(off("Main corner width"), "the header band's controls wait")
    ns.ChatPanel.Set("look", "tonal")
    T.truthy(off("Header opacity"), "rail controls wait on the header band")
    T.falsy(off("Main corner width"))
    ns.Workspace.Close()
end)

T.test("chat rail settings: the preview draws the chosen look", function()
    local ns = load()
    ns.Workspace.Open("chat")
    local sp = ns.WorkspaceChat.Specimen()
    T.truthy(sp and sp.rail and sp.rail.frame:IsShown(), "the rail window in the preview")
    T.eq(sp.rail.tabs.o.style, "rail")
    T.eq(shown(sp.back), 0)
    ns.ChatPanel.Set("look", "tonal")
    ns.Workspace.Refresh()
    sp = ns.WorkspaceChat.Specimen()
    T.falsy(sp.rail.frame:IsShown(), "put away on the header band")
    T.truthy(sp.tabs and sp.tabs.o.style == "wash")
    ns.Workspace.Close()
end)


-- == Inside Daylight UI's tab strip ==

-- The rail's tabs and the strip's clip, px above the lines' top: tabs top and bottom, clip top
-- and bottom. The tabs' frame is measured where the client lays it out.
local function reach(ns, fx)
    local d = ns.ChatTabs.Strip(false)
    Clip.Measure(d.frame)
    local tt, tb = Clip.Above(ns, d.frame, fx.area)
    local ct, cb = Clip.Above(ns, fx.strip, fx.area)
    return tt, tb, ct, cb
end

local function inside(ns, fx, what)
    local tt, tb, ct, cb = reach(ns, fx)
    T.truthy(tt <= ct + 1e-6 and tb >= cb - 1e-6,
        ("%s: the tabs %.2f-%.2f inside the clip %.2f-%.2f"):format(what, tb, tt, cb, ct))
end

T.test("chat rail: the tab height is the player's, past the end of Daylight UI's strip; its slider runs to 60", function()
    local ns, fx = load({ tabs = true })
    T.truthy(fx.strip:DoesClipChildren(), "the strip clips its children (Box.lua:838)")
    local win = ns.ChatPanel.Panel()
    T.isnil(win.geo.limits, "nothing bounds the tabs")
    ns.Workspace.Open("chat")
    local tall
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == "Tab height (px)" then tall = c end
        end
    end
    T.eq(tall.kind, "slider", "on the Layout page")
    T.eq(tall.o.max, 60)
    ns.Controls.Set(tall, 55)
    local s = win.scale
    T.eq(win.geo.tab, math.floor(55 * s + 0.5), "drawn as set")
    T.eq(ns.ChatTabs.Strip(false).thick, win.geo.tab, "the tabs too")
    T.truthy((win.geo.tab + win.geo.pad) > (Clip.Above(ns, fx.strip, fx.area)), "above the strip's clip")
    ns.Workspace.Close()
end)

T.test("chat rail: a clip round Daylight UI's tab row is read from its frames as laid out", function()
    local ns, fx = load({ tabs = true, clip = true })
    T.truthy(fx.strip:DoesClipChildren(), "the strip clips its children (Box.lua:838)")
    local d = ns.ChatTabs.Strip(false)
    T.eq(d.frame:GetParent(), fx.row, "PenUltimate UI's tabs are the row's children")
    local ct, cb = Clip.Above(ns, fx.strip, fx.area)
    local unit = ns.Geometry.Px(fx.strip, 1)
    T.near(ct * unit, 32, 1e-6, "the clip's top: the 24-unit row and 8 over it")
    T.near(cb, 0, 1e-6, "its bottom: the lines' top")
    local g = ns.ChatPanel.Panel().geo
    T.eq(g.room, math.floor(ct + 0.01), "the room is the clip as read")
    T.truthy(ns.ChatPanel.Panel().read)
    inside(ns, fx, "the defaults")
end)

T.test("chat rail: the gap's maximum keeps the tabs inside the clip at each scale and rail height", function()
    for _, scale in ipairs({ 1, 0.75, 1.5 }) do
        for _, tab in ipairs({ 18, 24, 30 }) do
            local ns, fx = load({ tabs = true, clip = true })
            fx.holder:SetScale(scale)
            ns.ChatPanel.Set("window.tab", tab)
            local win = ns.ChatPanel.Panel()
            local g = win.geo
            local s = win.scale
            local what = ("scale %s, rail %d"):format(scale, tab)
            local ct = Clip.Above(ns, fx.strip, fx.area)
            T.eq(g.room, math.floor(ct + 0.01), what .. ": the room follows the scale")
            local hi = g.limits.gap
            ns.ChatPanel.Set("window.gap", hi)
            g = win.geo
            T.eq(g.gap, math.floor(hi * s + 0.5), what .. ": the maximum draws as set")
            T.truthy(g.pad + g.gap + g.tab <= g.room, what .. ": and fits")
            inside(ns, fx, what .. " at the maximum")
            T.truthy(math.floor((hi + 1) * s + 0.5) + g.pad + g.tab > g.room, what .. ": one more would not fit")
        end
    end
end)

T.test("chat rail: a stored gap past the maximum is drawn at it, kept as the player set it, and the tabs stay", function()
    local ns, fx = load({ tabs = true, clip = true })
    local B = fx.DUI:GetModule("Chat").ns.Box
    local st = ns.ChatPanel.Instance().store
    local win = ns.ChatPanel.Panel()
    local hi = win.geo.limits.gap
    ns.ChatPanel.Set("window.gap", 40)
    T.eq(rawget(st, "window.gap"), 40, "storage keeps the player's value")
    T.eq(win.geo.gap, hi, "drawn at the maximum")
    T.eq(win.rail.rects.body.y - (win.rail.rects.rail.y + win.rail.rects.rail.h), hi, "the housing draws it too")
    inside(ns, fx, "gap 40")
    T.truthy(B.TabsHidden(), "PenUltimate UI's tabs hold the strip")
    local d = ns.ChatTabs.Strip(false)
    T.truthy(d and d.frame:IsShown() and d.plus:IsShown(), "its tabs and + shown")
    ns.ChatPanel.Follow()
    T.eq(rawget(st, "window.gap"), 40, "never rewritten")
end)

T.test("chat rail: the rail's height and the pad are bounded the same way; the gap gives way first", function()
    local ns, fx = load({ tabs = true, clip = true })
    local st = ns.ChatPanel.Instance().store
    local win = ns.ChatPanel.Panel()
    local room = win.geo.room
    local need = ns.ChatPanel.TabText(st, 1).size + 2 * ns.Construct.CHAT.indicator
    ns.ChatPanel.Set("window.tab", 60)
    T.eq(win.geo.gap, 0, "the gap gives way first")
    T.eq(win.geo.tab, room - win.geo.pad, "the rail as tall as the clip lets it")
    T.eq(win.geo.limits.tab, room - win.geo.pad)
    T.eq(rawget(st, "window.tab"), 60)
    inside(ns, fx, "rail 60")
    ns.ChatPanel.Set("window.tab", 18)
    ns.ChatPanel.Set("window.pad", 40)
    T.eq(win.geo.pad, room - need, "the pad stops where the rail still holds its label")
    T.eq(win.geo.tab, need)
    T.eq(win.geo.limits.pad, room - need)
    T.eq(rawget(st, "window.pad"), 40)
    inside(ns, fx, "pad 40")
    ns.ChatPanel.Set("window.border.size", 8)
    T.eq(win.geo.room, room, "the border moves nothing: it is drawn round the housing, not the tabs")
    inside(ns, fx, "border 8")
end)

-- The chat page's Appearance controls by label.
local function appearance(ns)
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label then out[T.label(c)] = c end
        end
    end
    return out
end

T.test("chat rail settings: the gap, rail and pad sliders end at the maximum; a value past it shows its limit and why", function()
    local ns = load({ tabs = true, clip = true })
    local c = appearance(ns)
    local gap, tab, pad = c["Gap under the header (px)"], c["Tab height (px)"], c["Padding round the lines (px)"]
    local L = ns.ChatPanel.Panel().geo.limits
    T.eq(gap.o.max, L.gap, "the gap's range")
    T.isnil(gap.hi, "the Fuse draws no bounds; its tooltip names the maximum")
    T.eq(tab.o.max, L.tab, "the rail's range")
    T.eq(pad.o.max, L.pad, "the pad's range")
    T.truthy(gap.o.desc():find("Up to " .. L.gap .. " px", 1, true), gap.o.desc())
    ns.ChatPanel.Set("window.gap", 40)
    ns.Workspace.Refresh()
    T.eq(stub.Text(gap.field), tostring(L.gap), "the field shows the drawn value")
    local why = gap.o.desc()
    T.truthy(why:find("Set to 40 px, drawn at " .. L.gap .. " px", 1, true) and why:find("cuts off", 1, true), why)
    T.eq(rawget(ns.ChatPanel.Instance().store, "window.gap"), 40, "showing it writes nothing")
    ns.ChatPanel.Set("window.tab", 36)
    ns.Workspace.Refresh()
    T.eq(gap.o.max, ns.ChatPanel.Panel().geo.limits.gap, "a taller rail lowers the gap's range")
    T.truthy(gap.o.max < L.gap)
    ns.Workspace.Close()
end)

T.test("chat rail: a clip that can't be read holds the rail to the default placement; no clip, no bound", function()
    local ns, fx = load({ tabs = true, clip = true })
    local st = ns.ChatPanel.Instance().store
    local win = ns.ChatPanel.Panel()
    fx.row.GetTop = function() return nil end
    ns.ChatPanel.Set("window.gap", 40)
    local s = win.scale
    local need = ns.ChatPanel.TabText(st, s).size + 2 * ns.Construct.CHAT.indicator
    local R = ns.Style.WINDOW_RAIL
    local safe = math.floor(R.pad * s + 0.5) + math.floor(R.gap * s + 0.5) + math.max(math.floor(R.tab.chat * s + 0.5), need)
    T.falsy(ns.ChatPanel.Panel().read, "not read")
    T.eq(win.geo.room, safe, "the default placement's room")
    T.eq(win.geo.pad + win.geo.gap + win.geo.tab, safe, "the rail reaches no higher than the default placement")
    T.truthy(ns.ChatPanel.RailLimitReason("gap"):find("default placement", 1, true))
    fx.row:SetClipsChildren(false)
    ns.ChatPanel.Layout()
    T.isnil(win.geo.limits, "nothing clips the tabs: nothing bounds them")
    T.eq(win.geo.gap, 40)
end)

-- == Nothing clipped, on any side ==

-- Region r's edges l, r, t, b in screen px, measured where the client lays it out.
local function edges(ns, r)
    if not r.placed then Clip.Measure(r) end
    return ns.Geometry.ScreenRect(r)
end

-- The rectangle a panel's tabs stay in: from its window's top left corner to the bottom right of Daylight UI's
-- strip, inside every clipping frame above that, each measured.
local function clipOf(ns, side)
    local f = ns.Daylight.Chat.Strip(side)
    local _, r, _, b = edges(ns, f)
    local l, _, t = edges(ns, ns.ChatPanel.Panel(side).frame)
    f = f:GetParent()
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

-- The lines and the window sized as the client would size them from their anchors, so the
-- window's width follows the chat's.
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
    ns.ChatTabs.Refresh()
end

-- Every region of a panel's tabs that draws: each tab button, its label and unread count, the
-- "+" and its text, the underline's pieces. A label with no set width is as wide as its text,
-- from its anchor: its left, or its center.
local function drawn(ns, d)
    local out = {}
    local function add(what, r, text)
        if not r:IsShown() then return end
        local l, rr, t, b = edges(ns, r)
        if text and rr - l < 1e-6 then
            local w = (r:GetStringWidth() or 0) / ns.Geometry.Px(r, 1)
            if r:GetPoint(1) == "CENTER" then l = l - w / 2 end
            rr = l + w
        end
        out[#out + 1] = { what = what, l = l, r = rr, t = t, b = b, text = text }
    end
    for k, b in ipairs(d.tabs.buttons) do
        add("tab " .. k, b)
        add("tab " .. k .. " label", b.text, true)
        if b.count then add("tab " .. k .. " count", b.count, true) end
    end
    add("+", d.plus)
    add("+ text", d.plus.text, true)
    for key, t in pairs(d.tabs.top.jk) do
        if key:find("line", 1, true) == 1 then add("underline " .. key, t) end
    end
    return out
end

local function within(ns, d, c, what)
    for _, it in ipairs(drawn(ns, d)) do
        local ok = it.l >= c.l - 0.01 and it.r <= c.r + 0.01
        if not it.text then ok = ok and it.t <= c.t + 0.01 and it.b >= c.b - 0.01 end
        T.truthy(ok, ("%s, %s: %.2f-%.2f x %.2f-%.2f inside the clip %.2f-%.2f x %.2f-%.2f"):format(what, it.what,
            it.l, it.r, it.b, it.t, c.l, c.r, c.b, c.t))
    end
end

-- Picks the last tab from the first and checks every frame of the Elastic move, then the
-- underline drawn at the move's widest stretch, the union of the two spans.
local function glide(ns, d, c, what)
    local s = d.tabs
    local first, last = d.spans[1], d.spans[#d.spans]
    local b = s.buttons[#s.buttons]
    b:GetScript("OnClick")(b, "LeftButton")
    local tick = s.driver:GetScript("OnUpdate")
    T.truthy(tick, what .. ": the underline glides")
    while s.driver:GetScript("OnUpdate") do
        tick(s.driver, 0.01)
        within(ns, d, c, what .. " mid-move")
    end
    ns.Panel.DrawTabs(s, first[1], last[2])
    within(ns, d, c, what .. " at the union")
end

T.test("chat rail: no tab, label, + or underline leaves the rail on any side, at rest or mid-move", function()
    for _, scale in ipairs({ 0.5333, 0.64, 1, 1.5 }) do
        for _, pad in ipairs({ 0, 6, 12 }) do
            for _, width in ipairs({ 430, 260 }) do
                local ns, fx = load({ tabs = true, motion = function() return true end })
                UIParent:SetScale(scale)
                fx.DUI:Set("Chat", "width", width)
                stub.RunTimers()
                ns.ChatPanel.Set("window.pad", pad)
                fit(ns, fx)
                local what = ("scale %s, pad %d, width %d"):format(scale, pad, width)
                local c = clipOf(ns, false)
                local d = ns.ChatTabs.Strip(false)
                T.truthy(d and #d.tabs.buttons >= 3, what .. ": the rail's tabs")
                within(ns, d, c, what)
                local first = edges(ns, d.tabs.buttons[1])
                T.near(first, c.l, 0.01, what .. ": the first tab begins at the rail's left")
                glide(ns, d, c, what)
                local side = ns.ChatTabs.Strip(true)
                T.truthy(side, what .. ": the second panel's tabs")
                Clip.Measure(ns.Daylight.Chat.Strip(true))
                within(ns, side, clipOf(ns, true), what .. ", second panel")
                UIParent:SetScale(1)
            end
        end
    end
end)

T.test("chat rail: at the defaults the first tab starts at the rail's left end; the + ends before the icons", function()
    local ns, fx = load({ tabs = true })
    fit(ns, fx)
    local win = ns.ChatPanel.Panel()
    local c = clipOf(ns, false)
    local wl, wr = edges(ns, win.frame)
    local d = ns.ChatTabs.Strip(false)
    local bl = edges(ns, d.tabs.buttons[1])
    T.near(bl, wl, 0.01, "at the rail's left")
    local _, pr = edges(ns, d.plus)
    local stop = wl + ns.ChatIcons.Stop(false, win.frame)
    T.truthy(pr <= stop + 0.01 and pr > stop - 1, ("the + ends where PenUltimate UI's header icons leave off, to the whole px: %.2f of %.2f"):format(pr, stop))
    T.truthy(pr <= c.r + 0.01, "before Daylight UI's strip ends")
    T.truthy(wr - c.r > win.geo.pad, "the clip ends short of the rail's right, where Daylight UI's header icons were")
end)

T.test("chat rail: every tab's button has width and height inside the clip for ordinary tab counts", function()
    for _, n in ipairs({ 4, 8, 16 }) do
        local ns, fx = load({ tabs = true })
        while #ns.API.ChatTabs() < n + 1 do ns.API.AddChatTab(false, false) end
        T.eq(#names(ns, false):gsub("[^,]", ""), n - 1, "Daylight UI's corner tabs: " .. names(ns, false))
        stub.RunTimers()
        fit(ns, fx)
        local c = clipOf(ns, false)
        local d = ns.ChatTabs.Strip(false)
        T.eq(#d.tabs.buttons, n, n .. " tabs")
        for k, b in ipairs(d.tabs.buttons) do
            local l, r, t, bb = edges(ns, b)
            T.truthy(b:IsShown() and math.min(r, c.r) - math.max(l, c.l) >= 1 and math.min(t, c.t) - math.max(bb, c.b) >= 1,
                ("%d tabs, tab %d: %.2f-%.2f x %.2f-%.2f has area inside the clip"):format(n, k, l, r, bb, t))
        end
    end
end)

T.test("chat rail: a value past its limit draws exactly as the slider's maximum does, at every scale", function()
    local D = function(n, s) return math.floor(n * s + 0.5) end

    -- The review's case first: local scale 1.5, room 48 px, pad 7, rail 18, a stored gap of 40.

    do
        local ns = load({ tabs = true, clip = true })
        local st = ns.ChatPanel.Instance().store
        ns.ChatPanel.Set("window.pad", 7)
        ns.ChatPanel.Set("window.gap", 40)
        for _, room in ipairs({ 48, 47, 49, 50 }) do
            local g = ns.ChatPanel.RailGeometry(st, 1.5, true, nil, room)
            T.eq(g.gap, D(g.limits.gap, 1.5), ("room %d: the drawn gap is the maximum's, %d px"):format(room, g.gap))
            T.truthy(g.pad + g.gap + g.tab <= room, "room " .. room .. ": inside it")
        end
    end
    local cases = { { holder = 1.5, pad = 7 } }
    for _, scale in ipairs({ 0.5333, 0.64, 1, 1.5 }) do cases[#cases + 1] = { ui = scale } end
    for _, case in ipairs(cases) do
        local ns, fx = load({ tabs = true, clip = true })
        if case.ui then UIParent:SetScale(case.ui) end
        if case.holder then fx.holder:SetScale(case.holder) end
        if case.pad then ns.ChatPanel.Set("window.pad", case.pad) end
        fit(ns, fx)
        local win = ns.ChatPanel.Panel()
        local s = win.scale
        local what = ("ui %s, holder %s, pad %s, scale %.4f, room %s"):format(case.ui or 1, case.holder or 1,
            case.pad or 6, s, tostring(win.geo.room))
        ns.ChatPanel.Set("window.gap", 40)
        local g = win.geo
        T.eq(g.gap, D(g.limits.gap, s), what .. ": the gap drawn is the maximum's")
        local c = appearance(ns)
        T.eq(c["Gap under the header (px)"].o.max, g.limits.gap, what .. ": the slider ends at that maximum")
        ns.Workspace.Close()
        T.truthy(g.pad + g.gap + g.tab <= g.room, what .. ": inside the room")
        within(ns, ns.ChatTabs.Strip(false), clipOf(ns, false), what)
        ns.ChatPanel.Set("window.gap", 3)
        ns.ChatPanel.Set("window.pad", 40)
        g = win.geo
        T.eq(g.pad, D(g.limits.pad, s), what .. ": the pad drawn is the maximum's")
        ns.ChatPanel.Set("window.pad", case.pad or 6)
        ns.ChatPanel.Set("window.tab", 200)
        g = win.geo
        local need = ns.ChatPanel.TabText(ns.ChatPanel.Instance().store, s).size + 2
        T.eq(g.tab, math.max(need, D(g.limits.tab, s)), what .. ": the rail drawn is the maximum's")
        UIParent:SetScale(1)
    end
end)

T.test("chat rail settings: with no rail the gap and pad wait, disabled with a reason; their values are kept", function()
    local ns = load({ tabs = true })
    local st = ns.ChatPanel.Instance().store
    ns.ChatPanel.Set("window.gap", 2)
    ns.ChatPanel.Set("window.pad", 9)
    local c = appearance(ns)
    local gap, pad, tab = c["Gap under the header (px)"], c["Padding round the lines (px)"], c["Tab height (px)"]
    T.falsy(gap.o.disabled() or pad.o.disabled(), "live with a rail")
    ns.ChatPanel.Set("window.tab", 0)
    ns.Workspace.Refresh()
    T.truthy(gap.o.disabled() and pad.o.disabled(), "no rail: both wait")
    T.falsy(tab.o.disabled(), "the rail's height stays live, to bring the rail back")
    T.truthy((gap.o.reason() or ""):find("height is 0", 1, true), tostring(gap.o.reason()))
    T.truthy((pad.o.reason() or ""):find("height is 0", 1, true), tostring(pad.o.reason()))
    T.eq(rawget(st, "window.gap") .. "/" .. rawget(st, "window.pad"), "2/9", "stored values kept")
    ns.ChatPanel.Set("window.tab", 18)
    ns.Workspace.Refresh()
    T.falsy(gap.o.disabled() or pad.o.disabled(), "a rail again: both live")
    T.isnil(gap.o.reason(), "no reason with a rail")
    T.eq(rawget(st, "window.gap") .. "/" .. rawget(st, "window.pad"), "2/9")
    ns.Workspace.Close()
end)

-- == Many narrow tabs ==

T.test("chat rail tabs: 45 tabs in 180 px keep every text inside its tab; each still clicks, drags and tells", function()
    local ns, fx = load({ tabs = true, motion = function() return false end })
    local B = fx.DUI:GetModule("Chat").ns.Box

    -- The header icons drawn at size 0 leave the tabs the whole rail (test_chat_icons.lua).

    ns.ChatPanel.Set("icons.size", 0)
    while #ns.API.ChatTabs() < 46 do ns.API.AddChatTab(false, false) end
    ns.API.SelectChatTab(1)
    stub.RunTimers()
    local unit = ns.Geometry.Px(ns.ChatPanel.Panel().frame, 1)
    local pad = ns.ChatPanel.Panel().geo.pad

    -- The tabs start at the rail's left, pad px before the lines, and end pad px after them.

    fx.area:SetSize((180 + ns.Layout.Px(ns.ChatTabs.PLUS, 1) - 2 * pad) * unit, 180)
    ns.ChatPanel.Follow()
    for i, b in ipairs(B.main.buttons) do
        if i > 1 and i % 2 == 0 then B.Alert(b, true) end
        if i == 3 then for _ = 1, 150 do B.Alert(b, true) end end
    end
    stub.RunTimers()
    ns.ChatTabs.Refresh()
    local d = ns.ChatTabs.Strip(false)
    T.eq(#d.tabs.buttons, 45, "the corner panel's 45")
    T.eq(d.spans[45][2], 180, "in 180 px")
    local inset = math.floor(ns.ChatPanel.Panel().values.underline.inset + 0.5)
    local u = ns.Geometry.Px(d.tabs.buttons[1], 1)
    local function px(v) return math.floor(v / u + 0.5) end
    local function width(fs) return fs:GetWidth() > 0 and px(fs:GetWidth()) or px(fs:GetStringWidth()) end
    local hidden, counts = 0, 0
    for k, b in ipairs(d.tabs.buttons) do
        local sp = d.spans[k]
        local w = sp[2] - sp[1]
        local _, _, _, x1 = b:GetPoint(1)
        local _, _, _, x2 = b:GetPoint(2)
        T.eq(px(x2 - x1), w, "tab " .. k .. " keeps its whole span")
        T.truthy(b:IsShown(), "tab " .. k .. " shown")
        if b.text:IsShown() then
            local left = px(select(4, b.text:GetPoint(1)))
            local right = left + width(b.text)
            if b.count and b.count:IsShown() then right = right + px(select(4, b.count:GetPoint(1))) + width(b.count) end
            T.truthy(left >= inset and right <= w - inset, ("tab %d: text %d-%d in a %d px span"):format(k, left, right, w))
        else
            hidden = hidden + 1
            T.falsy(b.count and b.count:IsShown(), "tab " .. k .. ": no count without its label")
        end
        if d.mine[k].unread and d.mine[k].unread > 0 then counts = counts + 1 end
    end
    T.truthy(hidden > 0 and counts > 0, "spans too narrow for text, some unread: " .. hidden .. " bare, " .. counts .. " unread")

    -- A bare tab still takes its click, its menu, its drag and its tooltip, unread included.

    local k = 3
    local b = d.tabs.buttons[k]
    T.falsy(b.text:IsShown(), "tab 3 draws no text")
    b:GetScript("OnClick")(b, "LeftButton")
    T.truthy(ns.API.ChatTabs()[d.mine[k].index].picked, "a click picks it")
    d = ns.ChatTabs.Strip(false)
    T.eq(d.tabs.line[1] .. "-" .. d.tabs.line[2], d.spans[k][1] .. "-" .. d.spans[k][2], "the underline marks it")
    local menu
    local open = ns.Controls.Menu
    ns.Controls.Menu = function(_, o) menu = o; return {} end
    b = d.tabs.buttons[5]
    b:GetScript("OnClick")(b, "RightButton")
    T.truthy(menu and #menu.choices() > 0, "its right click opens the tab menu")
    ns.Controls.Menu = open
    local was = rawget(_G, "GameTooltip")
    local tip = {}
    function tip:SetOwner(o) self.owner, self.lines = o, {} end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown = false end
    rawset(_G, "GameTooltip", tip)
    local unreadTab
    for j, t in ipairs(d.mine) do
        if (t.unread or 0) > 0 and not d.tabs.buttons[j].count:IsShown() then unreadTab = j break end
    end
    T.truthy(unreadTab, "a tab whose count can't be drawn")
    b = d.tabs.buttons[unreadTab]
    b:GetScript("OnEnter")(b)
    T.eq(tip.lines[1], d.mine[unreadTab].name, "the tooltip names it")
    T.eq(tip.lines[2], ns.ChatTabs.Count(d.mine[unreadTab]) .. " unread", "and says its unread count")
    b:GetScript("OnLeave")(b)
    rawset(_G, "GameTooltip", was)
    local before = ns.API.ChatTabs()[d.mine[2].index].name
    local b1, b2 = d.tabs.buttons[1], d.tabs.buttons[2]
    b1:GetScript("OnDragStart")(b1)
    b2.IsMouseOver = function() return true end
    b1:GetScript("OnDragStop")(b1)
    b2.IsMouseOver = nil
    stub.RunTimers()
    T.truthy(ns.API.ChatTabs()[d.mine[2].index].name ~= before, "a drag moves it")
end)

-- == Another plugin holding the tabs ==

-- Counts PenUltimate UI's claims of the tabs and Daylight UI's conflict lines.
local function watchClaims(ns, fx)
    local w = { calls = 0, lines = 0 }
    local hide = ns.me.HideChatTabs
    ns.me.HideChatTabs = function(on)
        if on then w.calls = w.calls + 1 end
        return hide(on)
    end
    local print = fx.DUI.Print
    fx.DUI.Print = function(text, ...)
        if type(text) == "string" and text:find("chat tabs", 1, true) then w.lines = w.lines + 1 end
        return print(text, ...)
    end
    return w
end

T.test("chat rail: a refused claim is made once; no tick retries it; the tabs come back when the holder lets go", function()
    local ns, fx = load({ tabs = true })
    local B = fx.DUI:GetModule("Chat").ns.Box
    local other = fx.DUI.API.For("OtherTabs")
    ns.ChatPanel.Set("window.tab", 0)
    stub.RunTimers()
    T.truthy(other.HideChatTabs(true), "another plugin takes the tabs while PenUltimate UI's yield")
    local w = watchClaims(ns, fx)
    ns.ChatPanel.Set("window.tab", 18)
    stub.RunTimers()
    T.eq(w.calls, 1, "one claim")
    T.eq(w.lines, 1, "one conflict line")
    for _ = 1, 50 do ns.ChatPanel.Follow() end
    stub.RunTimers()
    ns.ChatPanel.Set("window.tab", 0)
    ns.ChatPanel.Set("window.tab", 18)
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "1/1", "no tick and no setting claims again")
    T.isnil(ns.ChatTabs.Strip(false), "PenUltimate UI draws no tabs over the holder's")
    other.HideChatTabs(false)
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "2/1", "the holder let go: one claim, taken")
    T.truthy(B.TabsHidden() and not ns.ChatTabs.Yielded(), "PenUltimate UI holds the tabs again")
    local d = ns.ChatTabs.Strip(false)
    T.truthy(d and d.frame:IsShown(), "and draws them")
end)

T.test("chat rail: PenUltimate UI's chat switched on while another plugin holds the tabs waits for them without retrying", function()
    local ns, fx = load({ tabs = true })
    local B = fx.DUI:GetModule("Chat").ns.Box
    fx.DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    local other = fx.DUI.API.For("OtherTabs")
    T.truthy(other.HideChatTabs(true))
    local w = watchClaims(ns, fx)
    fx.DUI:Set("PenUltimateUI", "chat.enabled", true)
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "1/1", "one claim, one line")
    T.falsy(ns.ChatTabs.On())
    for _ = 1, 50 do ns.ChatPanel.Follow() end
    ns.ChatPanel.Set("window.gap", 4)
    stub.RunTimers()
    T.eq(w.calls .. "/" .. w.lines, "1/1", "nothing retries on a tick or a setting")
    other.HideChatTabs(false)
    stub.RunTimers()
    T.truthy(ns.ChatTabs.On() and B.TabsHidden(), "taken when free")
    T.eq(w.calls .. "/" .. w.lines, "2/1")
end)
