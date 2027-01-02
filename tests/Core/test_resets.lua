local stub = require("stub")

-- Individual reset marks in PenUltimate UI Settings (ledger 1.9ai item 3, settings contract 5.8):
-- an arrow beside each resettable setting, shown only while it is off its default. A
-- PenUltimate UI key loses its stored value (or takes its registered default back); a Daylight UI
-- key goes back through public me.ResetSetting and nothing else is written; a font returns to
-- its registered default. Each reset touches its own setting and redraws at once.

-- PenUltimate UI on Daylight UI with its Info Panel and chat, as the game loads them, with Daylight
-- UI's damage meter switched on (fixture setup, not a PenUltimate UI write).
local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, chat = true })
    DUI:Set("InfoPanel", "meter.enabled", true)
    stub.RunTimers()
    ns.Meter.Apply()
    return ns, DUI
end

-- A game tooltip that records its lines, for the test that needs one.
local function fakeTooltip()
    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner, self.lines = owner, {} end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown, self.owner = false, nil end
    return tip
end

-- The open page's control labeled label, after opening module at tab.
local function control(ns, module, tab, label)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    stub.RunTimers()
    if win.switch and T.label(win.switch) == label or win.switch and win.switch.o.label == label then
        return win.switch
    end
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == label then return c end
        end
    end
end

local function shown(c) return c.mark ~= nil and c.mark.frame:IsShown() end
local function click(c) c.mark.frame:GetScript("OnClick")(c.mark.frame) end

-- Every plain value in a store, keyed, for "nothing else changed".
local function plain(store)
    local out = {}
    for k, v in pairs(store) do
        if type(v) ~= "table" then out[k] = v end
    end
    return out
end

T.test("reset mark: hidden at the default, shown after a change, the reset restores it and hides", function()
    local ns = load()
    local c = control(ns, "meters", 2, "Row height")
    T.truthy(c and c.mark, "Row height has a reset mark")
    T.falsy(shown(c), "hidden at the default")
    local store = ns.Meter.Instance("main").store
    local before = plain(store)
    ns.Controls.Set(c, 30)
    T.truthy(shown(c), "shown once the player changed it")
    T.eq(ns.Meter.Panel("main").o.rowHeight, 30)
    click(c)
    T.isnil(rawget(store, "rowHeight"), "the stored value is gone: it follows the curated default")
    T.eq(store.rowHeight, ns.Meter.ROW_STYLES.chromatic.rowHeight)
    T.eq(c.o.get(), ns.Meter.ROW_STYLES.chromatic.rowHeight, "the control shows the default")
    T.falsy(shown(c), "hidden again")
    T.eq(ns.Meter.Panel("main").o.rowHeight, ns.Meter.ROW_STYLES.chromatic.rowHeight, "the live meter follows at once")
    T.eq(ns.WorkspaceMeter.Specimen().o.rowHeight, ns.Meter.ROW_STYLES.chromatic.rowHeight, "and the Settings Preview")
    T.deq(plain(store), before, "nothing else in the window's settings moved")
    ns.Workspace.Close()
end)

T.test("reset mark: a filled key takes its registered default back; one key only", function()
    local ns = load()
    local w = control(ns, "meters", 2, "Width")
    local h = control(ns, "meters", 2, "Height")
    local store = ns.Meter.Instance("main").store
    ns.Controls.Set(w, 400)
    ns.Controls.Set(h, 300)
    T.truthy(shown(w) and shown(h))
    click(w)
    T.eq(store.w, ns.Meter.DEFAULTS.w, "Width is back to its default")
    T.eq(store.h, 300, "Height keeps the player's value")
    T.falsy(shown(w))
    T.truthy(shown(h))
    ns.Workspace.Close()
end)

T.test("reset mark: a fade setting and one gradient color reset alone", function()
    local ns = load()
    local delay = control(ns, "meters", 5, "Fade delay (s)")
    local store = ns.Meter.Instance("main").store
    store.fade.mode = "ooc"
    ns.Workspace.Refresh()
    ns.Controls.Set(delay, 10)
    T.truthy(shown(delay))
    click(delay)
    T.eq(store.fade.delay, ns.Meter.DEFAULTS.fade.delay)
    T.eq(store.fade.mode, "ooc", "the fade mode stays")
    T.falsy(shown(delay))

    ns.Meter.Set("main", "barColor", "gradient")
    local c2 = control(ns, "meters", 4, "Color 2")
    c2.o.set({ 1, 0, 0 })
    local c1 = control(ns, "meters", 4, "Color 1")
    c1.o.set({ 0, 1, 0 })
    ns.Workspace.Refresh()
    T.truthy(shown(c2))
    click(c2)
    T.rgb(store.barStops.colors[2], ns.Meter.DEFAULTS.barStops.colors[2], "Color 2 is its default")
    T.rgb(store.barStops.colors[1], { 0, 1, 0 }, "Color 1 keeps the player's pick")
    T.falsy(shown(c2))
    T.truthy(shown(c1))
    ns.Workspace.Close()
end)

T.test("reset mark: a Daylight UI setting resets through me.ResetSetting and nothing else is written", function()
    local ns = load()
    local c = control(ns, "meters", 4, "Name color")
    T.truthy(c and c.mark, "Daylight UI's name color has a mark")
    T.falsy(shown(c), "Daylight UI's default: hidden")
    local pick
    for _, ch in ipairs(c.o.choices()) do if ch[1] ~= c.o.get() then pick = ch[1] end end
    ns.Controls.Set(c, pick)
    T.eq(ns.API.GetSetting("InfoPanel", "meter.nameColorBy"), pick, "the player's change, saved")
    T.truthy(shown(c), "off Daylight UI's default: shown")

    local calls, changes = {}, {}
    local set, reset, override = ns.me.SetSetting, ns.me.ResetSetting, ns.me.Override
    ns.me.SetSetting = function(...) calls[#calls + 1] = "set"; return set(...) end
    ns.me.Override = function(...) calls[#calls + 1] = "override"; return override(...) end
    ns.me.ResetSetting = function(scope, path)
        calls[#calls + 1] = "reset " .. scope .. ":" .. path
        return reset(scope, path)
    end
    local h = ns.me.On("SettingChanged", function(scope, path) changes[#changes + 1] = scope .. ":" .. path end)
    local store = ns.Meter.Instance("main").store
    local before = plain(store)
    click(c)
    T.eq(table.concat(calls, ","), "reset InfoPanel:meter.nameColorBy", "one public reset, no other write")
    T.eq(table.concat(changes, ","), "InfoPanel:meter.nameColorBy", "only that setting changed")
    T.eq(ns.API.IsDefault("InfoPanel", "meter.nameColorBy"), true, "Daylight UI's default again")
    T.eq(c.o.get(), ns.API.GetDefault("InfoPanel", "meter.nameColorBy"), "the control shows it")
    T.falsy(shown(c), "hidden again")
    T.deq(plain(store), before, "no PenUltimate UI setting moved")
    if ns.me.Off then ns.me.Off(h) end
    ns.me.SetSetting, ns.me.ResetSetting, ns.me.Override = set, reset, override
    ns.Workspace.Close()
end)

T.test("reset mark: the General font comes back, and the hold on Daylight UI's General font follows", function()
    local ns, DUI = load()
    local c = control(ns, "general", 1, "Font")
    T.falsy(shown(c))
    ns.Controls.Set(c, "Pinline450")
    T.eq(DUI:Get("general", "font"), "lsm:Comic Page", "held at the pick")
    T.truthy(shown(c))
    local numbers = control(ns, "general", 1, "Numbers font")
    ns.Controls.Set(numbers, "Pinline450")
    c = control(ns, "general", 1, "Font")
    click(c)
    local st = ns.Media.GeneralStore()
    T.isnil(rawget(st, "font"), "the stored pick is gone")
    T.eq(ns.Media.FontFile(ns.Media.GENERAL), ns.Media.Fonts.AsapCondensed600, "the curated font returns")
    T.eq(DUI:Get("general", "font"), "lsm:Comic Text", "and the hold follows it")
    T.eq(rawget(st, "numberFont"), "Pinline450", "the numbers font keeps the player's pick")
    T.falsy(shown(c))
    ns.Workspace.Close()
end)

T.test("reset mark: a component font resets to its registered default, General", function()
    local ns = load()
    local c = control(ns, "threat", 4, "Header font")
    T.falsy(shown(c))
    ns.Controls.Set(c, "Pinline450")
    T.truthy(shown(c))
    click(c)
    local store = ns.Threat.Instance().store
    T.isnil(rawget(store, "titleFont"))
    T.eq(store.titleFont, ns.Threat.DEFAULTS.titleFont)
    ns.Workspace.Close()
end)

T.test("reset mark: the arrow is drawn through Render in PenUltimate UI's colors with Daylight UI's tooltip", function()
    local ns = load()
    local c = control(ns, "chat", 2, "Line spacing")
    ns.Controls.Set(c, 9)
    local m = c.mark
    T.truthy(#m.ink > 0, "drawn ink")
    local covered = 0
    for _, q in ipairs(m.ink) do
        T.truthy(q.x >= 0 and q.x + q.w <= m.rect.glyph and q.y >= 0 and q.y < m.rect.glyph, "inside its box")
        covered = covered + q.w * q.a
    end
    T.truthy(covered > m.rect.glyph, "a ring, not a dot")
    local was, tip = rawget(_G, "GameTooltip"), fakeTooltip()
    rawset(_G, "GameTooltip", tip)
    m.frame:GetScript("OnEnter")(m.frame)
    T.eq(table.concat(tip.lines, "|"), "Reset|Put this back to its default.", "Daylight UI's wording")
    T.truthy(m.hover, "lit on hover")
    m.frame:GetScript("OnLeave")(m.frame)
    T.falsy(tip.shown, "the tooltip goes with the pointer")
    m.frame:GetScript("OnEnter")(m.frame)
    click(c)
    T.falsy(tip.shown, "and with the mark once it resets")
    rawset(_G, "GameTooltip", was)
    T.truthy(ns.Style.RESET.rest, "its rest color lives in Style")
    ns.Workspace.Close()
end)

T.test("reset mark: none on session fields, renames, actions or settings with no public reset", function()
    local ns = load()
    T.isnil(control(ns, "meters", 1, "Window").mark, "the window picker is a session field")
    T.isnil(control(ns, "meters", 1, "New window").mark)
    T.isnil(control(ns, "meters", 1, "Window name").mark, "no default name to go back to")
    T.isnil(control(ns, "threat", 3, "Name style").mark, "no options row saves it: no public reset")
    local size = control(ns, "chat", 2, "Chat text size")
    T.isnil(ns.API.SettingInfo("Chat", "textSize"), "Daylight UI's own row has its own get, so no row saves it")
    T.falsy(shown(size), "so its mark never shows")
    ns.Workspace.Close()
end)

T.test("reset mark: a module switch resets through Daylight UI's plugin row", function()
    local ns, DUI = load()
    local c = control(ns, "threat", 1, "PenUltimate UI threat")
    local default = ns.API.GetDefault("PenUltimateUI", "threat.enabled")
    ns.Controls.Set(c, not default)
    T.truthy(shown(c))
    click(c)
    T.eq(ns.Get("threat.enabled"), default, "back to the plugin row's default")
    T.falsy(shown(c))
    T.truthy(DUI ~= nil)
    ns.Workspace.Close()
end)
