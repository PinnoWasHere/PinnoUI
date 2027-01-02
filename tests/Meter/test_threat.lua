local stub = require("stub")
require("former_look").Sizes()

-- The production threat window (PenUltimateUI/Meter/Threat.lua) and its workspace pages
-- (PenUltimateUI/Settings/WorkspaceThreat.lua): hold and release of Daylight UI's threat window, rows in
-- Daylight UI's order, secret rows drawn as given, the 2 px pull line, show rules, settings.

local PLAIN = {
    { name = "Kaladin", class = "WARRIOR", value = 12400, scaled = 100, tank = true },
    { name = "Pinno", class = "SHAMAN", value = 11458, scaled = 84, me = true },
    { name = "Shallan", class = "MAGE", value = 11284, scaled = 70 },
}

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true })

    -- These tests describe the window's earlier look, the 009 panel with Thin Track rows, which
    -- stays selectable: this world takes it as the default. The curated outlined body and Full
    -- Chromatic rows are test_threat_body.lua's.

    ns.Threat.DEFAULTS.windowStyle, ns.Threat.DEFAULTS.rowStyle = "panel", "thin"
    local fx = { writes = {}, wanted = true, level = "warn", list = o.list or PLAIN, secret = o.secret == true,
        settings = { ["threat.enabled"] = true, ["threat.auto"] = "group", ["threat.width"] = 170, ["threat.rows"] = 6,
            ["threat.pullLine"] = true, ["threat.pullColor"] = { 1, 0.2, 0.2 } } }
    local TM = { SAMPLE_TARGET = "Torol Sadeas" }
    function TM.Sample() return false end
    function TM.Mob(pick) fx.pick = pick; return pick end
    function TM.Collect(maxRows, mob)
        fx.collected = maxRows
        if o.noMob then return nil end
        local out = {}
        for i = 1, math.min(maxRows, #fx.list) do out[i] = fx.list[i] end
        if fx.secret then return out, true end
        return out, false, 13640, 13640 * 1.3
    end
    function TM.WindowWanted(cfg) fx.auto = cfg.auto; return fx.wanted and cfg.enabled == true end
    fx.TM = TM
    local info = { enabled = true, db = { meter = {} }, ns = { Panel = {}, ThreatMeter = TM } }
    local getModule, get = DUI.GetModule, DUI.Get
    DUI.GetModule = function(self, name) if name == "InfoPanel" then return info end return getModule(self, name) end
    DUI.Get = function(self, scope, path) if scope == "InfoPanel" then return fx.settings[path] end return get(self, scope, path) end
    DUI.API.GetSetting = function(scope, path) if scope == "InfoPanel" then return fx.settings[path] end end
    DUI.API.Colors = function() return { GOOD = { 0, 1, 0 }, WARN = { 1, 1, 0 }, BAD = { 1, 0, 0 } } end
    DUI.Threat = DUI.Threat or {}
    DUI.Threat.Level = function() return fx.level end
    DUI.UnitName = function() return "Torol Sadeas" end
    -- Daylight UI's Set: o.stuck, writes to the threat switch do not take.
    DUI.Set = function(_, scope, path, value)
        fx.writes[#fx.writes + 1] = scope .. ":" .. path .. "=" .. tostring(value)
        if scope == "InfoPanel" and not (o.stuck and path == "threat.enabled") then fx.settings[path] = value end
        if scope == "PenUltimateUI" and path == "threat.enabled" then ns.mod.db.threat.enabled = value; ns.Threat.Apply() end
        if scope == "InfoPanel" then DUI.Fire("SettingChanged", scope, path, value) end
        return true
    end
    return ns, fx
end

local function wrote(fx, s) return table.concat(fx.writes, ","):find(s, 1, true) ~= nil end

T.test("threat: PenUltimate UI's window comes up first, then Daylight UI's is held off; off gives it back", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.truthy(p and p.frame:IsShown(), "PenUltimate UI's threat window shows")
    T.truthy(wrote(fx, "InfoPanel:threat.enabled=false"), "held by Daylight UI's own switch at threat.*")
    T.truthy(ns.DUI.APIReport.StoodIn("threat"), "through Daylight UI's threat stand-in")
    T.isnil(ns.Threat.Instance().store.meterPrior, "PenUltimate UI saves no hold of its own")
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    T.falsy(p.frame:IsShown())
    T.truthy(wrote(fx, "InfoPanel:threat.enabled=true"), "released")
end)

T.test("threat: a threat window the player had off stays off and nothing is held", function()
    local ns, fx = load()
    fx.settings["threat.enabled"] = false
    ns.Threat.Apply()
    T.falsy(ns.Threat.Panel() and ns.Threat.Panel().frame:IsShown(), "no PenUltimate UI window")
    T.falsy(ns.DUI.APIReport.StoodIn("threat"))
    T.eq(#fx.writes, 0, "nothing turned on or off")
end)

T.test("threat: a stand-in that does not switch Daylight UI's window off shows no PenUltimate UI window", function()
    local ns, fx = load({ stuck = true })
    ns.Threat.Apply()
    T.falsy(ns.Threat.Panel() and ns.Threat.Panel().frame:IsShown(), "no duplicate")
    T.falsy(ns.DUI.APIReport.StoodIn("threat"), "given back")
    T.eq(fx.settings["threat.enabled"], true)
end)

T.test("threat: Daylight UI's window switched back on hides PenUltimate UI's until the module's next start", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    ns.DUI:Set("InfoPanel", "threat.enabled", true)
    stub.RunTimers()
    T.falsy(p.frame:IsShown(), "PenUltimate UI's yields")
    T.falsy(ns.DUI.APIReport.StoodIn("threat"))
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.RunTimers()
    ns.Threat.Apply()
    T.falsy(p.frame:IsShown(), "not taken again on its own")
    T.eq(fx.settings["threat.enabled"], true)
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    ns.mod.db.threat.enabled = true
    ns.Threat.Apply()
    T.truthy(p.frame:IsShown(), "the module turned off and on takes it again")
    T.eq(fx.settings["threat.enabled"], false)
end)

T.test("threat: a hold an earlier build saved is written back before the window is taken", function()
    local ns, fx = load()
    fx.settings["threat.enabled"] = false
    ns.mod.db.instances = { threat = { meterPrior = true, inherited = true } }
    ns.Threat.Apply()
    T.eq(fx.writes[1], "InfoPanel:threat.enabled=true", "the player's value first")
    T.isnil(ns.mod.db.instances.threat.meterPrior)
    T.truthy(ns.Threat.Panel().frame:IsShown(), "then stood in")
    stub.FireEvent("PLAYER_LOGOUT")
    T.eq(fx.settings["threat.enabled"], true, "logout puts the player's value back")
end)

T.test("threat: PenUltimate UI's Enabled off gives the window back at once; its mover handle goes with it", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local key = ns.Layout.MoverKey(ns.Threat.KEY)
    T.truthy(ns.DUI.Movers.InUse(key), "on: the handle shows in unlock mode")
    ns.mod.db.enabled = false
    ns.Threat.Apply()
    T.eq(fx.settings["threat.enabled"], true)
    T.falsy(ns.DUI.APIReport.StoodIn("threat"))
    T.falsy(ns.DUI.Movers.InUse(key), "off: no handle")
    ns.mod.db.enabled = true
    ns.Threat.Apply()
    T.truthy(ns.DUI.Movers.InUse(key), "on again")
end)

T.test("threat: rows in Daylight UI's order with percent values, your percent in your standing's color", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(fx.pick, "target", "the built-in threat window reads your target")
    T.eq(p.title:GetText(), "TOROL SADEAS")
    T.eq(p.rows[1].name:GetText(), "Kaladin")
    T.eq(p.rows[2].name:GetText(), "Pinno")
    T.eq(p.rows[2].value:GetText(), "84%")
    T.eq(p.yours:GetText(), "84%")
    local r, g = p.yours:GetTextColor()
    T.eq(r, 1)
    T.eq(g, 1, "warn: Daylight UI's WARN color")
end)

T.test("threat: the pull line is 2 px at the pull's share of the bars, in Daylight UI's pull color", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local inst, p = ns.Threat.Instance(), ns.Threat.Panel()
    local line = inst.pull.jk.pull
    T.truthy(line and line:IsShown(), "drawn")
    local cw = p.w - 2 * p.o.pad
    local L = inst.pull.last[line]
    T.eq(L.w, 2, "2 physical px")
    T.eq(L.x, math.floor(cw / 1.3 + 0.5), "pull / max of the bars")
    T.eq(L.h, 3 * (p.o.rowHeight + p.o.rowGap) - p.o.rowGap, "across the rows shown")
    T.eq(L.r, 1)
    T.eq(L.g, 0.2, "Daylight UI's pull line color")
    fx.settings["threat.pullLine"] = false
    ns.Threat.Draw()
    T.falsy(inst.pull.jk.pull and inst.pull.jk.pull:IsShown(), "Daylight UI's pull line setting off: none")
end)

T.test("threat: the Settings Preview shows the pull line and tank mark where the window would", function()
    local ns, fx = load()
    ns.Threat.Apply()
    ns.Workspace.Open("threat")
    local sp = ns.WorkspaceThreat.Specimen()
    local view = sp.marks
    T.truthy(view, "the preview holds marks")
    local line, mark = view.jk.pull, view.jk.tank
    T.truthy(line and line:IsShown(), "pull line drawn")
    local o = sp.o
    local cw = sp.w - 2 * o.pad
    local L = view.last[line]
    T.eq(L.w, 2, "2 physical px")
    T.eq(L.x, math.floor(cw / 1.3 + 0.5), "pull's share of the bars")
    T.eq(L.h, 3 * (o.rowHeight + o.rowGap) - o.rowGap, "across the rows shown")
    T.eq(L.g, 0.2, "Daylight UI's pull line color")
    T.truthy(mark and mark:IsShown(), "tank mark drawn")
    local M = view.last[mark]
    T.eq(M.w, 2)
    T.eq(M.y, o.rowHeight + o.rowGap, "on the tank's row, row 2")
    T.eq(M.h, o.rowHeight)
    fx.settings["threat.pullLine"] = false
    ns.Workspace.Refresh()
    T.falsy(view.jk.pull and view.jk.pull:IsShown(), "the pull line setting off: no line")
    ns.Workspace.Close()
end)

T.test("threat: secret rows are drawn as given, as percent of 100, with no pull line", function()
    local ns = load({ secret = true, list = { PLAIN[3], PLAIN[1], PLAIN[2] } })
    ns.Threat.Apply()
    local inst, p = ns.Threat.Instance(), ns.Threat.Panel()
    T.eq(p.rows[1].name:GetText(), "Shallan", "Daylight UI's fixed order, not re-sorted")
    local _, max = p.rows[1].bar:GetMinMaxValues()
    T.eq(max, 100)
    T.eq(p.rows[1].bar:GetValue(), 70)
    T.falsy(inst.pull.jk.pull and inst.pull.jk.pull:IsShown(), "no pull line on secret values")
end)

T.test("threat: Daylight UI's rule decides when it shows; hidden by PenUltimate UI's switch; always in unlock", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(fx.auto, "group", "Daylight UI's slide-out setting")
    fx.wanted = false
    ns.Threat.Update()
    T.falsy(p.frame:IsShown(), "out of combat or solo: hidden")
    stub.unlocked = true
    ns.DUI.Movers = ns.DUI.Movers or {}
    local unlocked = ns.Layout.Unlocked
    ns.Layout.Unlocked = function() return true end
    ns.Threat.Update()
    T.truthy(p.frame:IsShown(), "unlock mode shows it to place")
    ns.Layout.Unlocked = unlocked
    fx.wanted = true
    ns.Threat.SetShown(false)
    T.falsy(p.frame:IsShown(), "the window's own switch")
end)

local function liveTickers(ns)
    local n = 0
    for _, t in ipairs(stub.tickers) do
        if t.interval == ns.Threat.TICK and not t.cancelled then n = n + 1 end
    end
    return n
end

T.test("threat: G2 after opt-out, unlock and Set show nothing and start no ticker", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    local store = ns.Threat.Instance().store
    for _, off in ipairs({ "threat", "global" }) do
        if off == "threat" then ns.mod.db.threat.enabled = false else ns.mod.db.enabled = false end
        ns.Threat.Apply()
        T.falsy(p.frame:IsShown(), off .. ": off hides it")
        local writes = #fx.writes
        local unlocked = ns.Layout.Unlocked
        ns.Layout.Unlocked = function() return true end
        ns.DUI.Fire("UnlockChanged", true)
        T.falsy(p.frame:IsShown(), off .. ": unlock shows nothing")
        ns.Layout.Unlocked = unlocked
        ns.DUI.Fire("UnlockChanged", false)
        stub.combat = true
        ns.Threat.Set("rowHeight", 24)
        T.eq(store.rowHeight, 24, off .. ": the value is stored for re-enable")
        ns.Threat.SetShown(true)
        ns.Threat.ResetPart("content")
        T.falsy(p.frame:IsShown(), off .. ": Set shows nothing")
        T.eq(liveTickers(ns), 0, off .. ": no ticker")
        stub.combat = false
        T.eq(#fx.writes, writes, off .. ": nothing held again")
        ns.mod.db.threat.enabled, ns.mod.db.enabled = true, true
        ns.Threat.Apply()
        T.truthy(p.frame:IsShown(), off .. ": on again shows it")
    end
end)

T.test("threat: G6 an update scheduled before opt-out runs nothing after it", function()
    local ns = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    stub.RunTimers()
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    T.falsy(p.frame:IsShown())
    stub.RunTimers()
    T.falsy(p.frame:IsShown(), "the pending update shows nothing")
    T.eq(liveTickers(ns), 0, "and starts no ticker")
end)

T.test("threat: M2 and M3 after opt-out no watcher lays it out and its fade lists no frame", function()
    local ns = load()
    local fades = {}
    local reg = ns.me.RegisterFade
    ns.me.RegisterFade = function(def) fades[def.key] = def; return reg and reg(def) end
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    local fade = fades[ns.Threat.KEY]
    T.eq(#fade.frames(), 1, "on: the window fades")
    local n = 0
    local layout = ns.Threat.Layout
    ns.Threat.Layout = function(...) n = n + 1; return layout(...) end
    local key = ns.Layout.MoverKey(ns.Threat.KEY)
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    ns.DUI.Fire("MoverApplied", key)
    stub.FireEvent("UI_SCALE_CHANGED")
    T.eq(n, 0, "off: nothing lays it out")
    p.frame:Show()
    T.eq(#fade.frames(), 0, "off: no frame, even one shown by something else")
    p.frame:Hide()
    ns.mod.db.threat.enabled = true
    ns.Threat.Apply()
    n = 0
    ns.DUI.Fire("MoverApplied", key)
    T.truthy(n > 0, "on again: watched again")
    ns.Threat.Layout = layout
    ns.me.RegisterFade = reg
end)

T.test("threat: no mob reads No target and draws no rows", function()
    local ns = load({ noMob = true })
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(p.title:GetText(), "NO TARGET")
    T.falsy(p.rows[1] and p.rows[1].bar:IsShown())
end)

T.test("threat: the workspace module's bound controls write Daylight UI's settings", function()
    local ns, fx = load()
    ns.Threat.Apply()
    ns.Workspace.Open("threat")
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Threat")
    T.eq(#T.sections(win), 5)
    ns.Workspace.SelectTab(5)
    local slide
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == "Slide out" then slide = c end
        end
    end
    T.truthy(slide, "Slide out on Visibility, Show")
    ns.Controls.Set(slide, "tank")
    T.truthy(wrote(fx, "InfoPanel:threat.auto=tank"), "one source of truth: Daylight UI's")
    T.truthy(ns.WorkspaceThreat.Specimen().frame:IsShown())
    ns.Workspace.Open("meters")
    T.falsy(ns.WorkspaceThreat.Specimen().frame:IsVisible(), "another module's specimen steps aside")
    ns.Workspace.Close()
end)

T.test("threat: the tank's 2 px mark, your number in the accent, bars by standing when chosen", function()
    local ns = load()
    ns.Threat.Apply()
    local inst, p = ns.Threat.Instance(), ns.Threat.Panel()
    local mark = inst.pull.jk.tank
    T.truthy(mark and mark:IsShown(), "the tank's row is marked")
    local L = inst.pull.last[mark]
    T.eq(L.x, 0)
    T.eq(L.y, 0, "row 1, Kaladin")
    T.eq(L.w, 2)
    T.eq(L.h, p.o.rowHeight)
    local a = ns.Style.PANEL.accent
    local r, g, b = p.rows[2].value:GetTextColor()
    T.eq(r .. "," .. g .. "," .. b, a[1] .. "," .. a[2] .. "," .. a[3], "your number in the accent")
    r, g, b = p.rows[1].value:GetTextColor()
    T.falsy(r == a[1] and g == a[2] and b == a[3], "others keep the text color")
    ns.Threat.Set("barColor", "level")
    local fill = ns.Style.MaterialFill("Porcelain", { 1, 0, 0 })
    local fr, fg = p.rows[1].bar:GetStatusBarTexture():GetVertexColor()
    T.near(fr, fill[1], 1e-6)
    T.near(fg, fill[2], 1e-6, "100%: Daylight UI's BAD color under the default Porcelain")
end)

T.test("threat: secret rows carry no tank mark", function()
    local ns = load({ secret = true })
    ns.Threat.Apply()
    local mark = ns.Threat.Instance().pull.jk.tank
    T.falsy(mark and mark:IsShown())
end)

T.test("threat: an earlier build's store migrates once; a changed opacity is kept and the rest follow defaults", function()
    local ns = load()
    local old = {}
    for k, v in pairs(ns.Threat.DEFAULTS) do old[k] = v end
    for k, v in pairs(ns.Threat.FOLLOW.filled) do old[k] = v end
    old.fade, old.overall, old.inherited = { mode = "never", opacity = 1, alpha = 0 }, 0.7, true
    old.illumination = 0.35
    ns.mod.db.instances = { threat = old }
    ns.Threat.Apply()
    local st = ns.Threat.Instance().store
    T.eq(rawget(st, "overall"), 0.7, "kept")
    T.isnil(rawget(st, "background"))
    T.isnil(rawget(st, "illumination"), "the filled illumination removed")
    T.truthy(ns.Threat.Panel().pure, "Pure Tonal")
    T.eq(st.background, ns.Threat.DEFAULTS.background, "read through the default")
    T.eq(st.schema, ns.Layout.SCHEMA)
    T.eq(st.w, ns.Threat.DEFAULTS.w, "sizes untouched")
end)

T.test("threat: Header height applies when set, never below the title; untouched keeps the curated header", function()
    local ns = load()
    ns.Threat.Apply()
    local st, p = ns.Threat.Instance().store, ns.Threat.Panel()
    T.eq(ns.Panel.Header(p), 24, "untouched: the curated 24")
    T.eq(st.header, 24, "the control reads the header shown")
    ns.Threat.Set("header", 19)
    T.eq(ns.Panel.Header(p), 19, "set: exactly")
    ns.Threat.Set("header", 12)
    T.eq(ns.Panel.Header(p), 15, "below the floor: 11 + 2 x 2")
    ns.Threat.ResetPart("content")
    T.eq(ns.Panel.Header(p), 24, "reset: curated again")
end)

-- == Row styles (threat contract 4.2, 4.3) ==

T.test("threat: rows take Thin Track by default with the tank mark at row height; Full Row on choice", function()
    local ns = load()
    ns.Threat.Apply()
    local inst, p = ns.Threat.Instance(), ns.Threat.Panel()
    T.eq(p.o.rowStyle, "thin")
    T.eq(p.o.rowHeight, 22)
    T.eq(p.rows[1].lift, 15, "the track 15 below the row's top")
    local unit = ns.Geometry.Px(p.content, 1)
    local _, _, _, _, y1 = p.rows[1].bar:GetPoint(1)
    local _, _, _, _, y2 = p.rows[1].bar:GetPoint(2)
    T.eq(math.floor((y1 - y2) / unit + 0.5), 4, "a 4 px track")
    local _, _, _, _, r2 = p.rows[2].bar:GetPoint(1)
    T.eq(math.floor((y1 - r2) / unit + 0.5), 24, "pitch 24")
    local L = inst.pull.last[inst.pull.jk.tank]
    T.eq(L.y, 0, "the tank mark from the row's top")
    T.eq(L.h, 22, "for the row height")
    T.eq(L.w, 2)
    local pull = inst.pull.last[inst.pull.jk.pull]
    T.eq(pull.y, 0)
    T.eq(pull.h, 3 * 24 - 2, "the pull line from the first row's top to the last row's bottom")
    ns.Threat.Set("rowStyle", "full")
    T.eq(p.o.rowHeight, 18, "the untouched height follows Full Row")
    T.eq(p.rows[1].lift, 0)
    L = inst.pull.last[inst.pull.jk.tank]
    T.eq(L.h, 18, "the tank mark at the Full Row height")
    T.eq(inst.pull.last[inst.pull.jk.pull].h, 3 * 20 - 2)
end)

T.test("threat: schema 3 lets the filled 18 and 2 follow Thin Track; the Row style control is on Layout", function()
    local ns = load()
    ns.mod.db.instances = { threat = { schema = 2, rowHeight = 18, rowGap = 2, w = 240, h = 150, inherited = true } }
    ns.Threat.Apply()
    local st = ns.Threat.Instance().store
    T.isnil(rawget(st, "rowHeight"))
    T.eq(st.rowHeight, 22)
    T.eq(st.schema, ns.Layout.SCHEMA)
    ns.Workspace.Open("threat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local control
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == "Row style" then control = c end
        end
    end
    T.truthy(control, "Row style on Layout")
    ns.Controls.Set(control, "full")
    T.eq(rawget(st, "rowStyle"), "full")
    T.eq(ns.WorkspaceThreat.Specimen().o.rowStyle, "full", "the Settings Preview follows")
    ns.Workspace.Close()
end)

T.test("threat: Porcelain by default; an earlier build's filled SoftRelief follows, a chosen material stays", function()
    local ns = load()
    ns.mod.db.instances = { threat = { schema = 3, material = "SoftRelief", w = 240, h = 150, inherited = true } }
    ns.Threat.Apply()
    local st, p = ns.Threat.Instance().store, ns.Threat.Panel()
    T.isnil(rawget(st, "material"))
    T.eq(p.rows[1].bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain)
    T.eq(p.rows[1].bar.back:GetTexture(), ns.Media.Backs.Porcelain)
    local ns2 = load()
    ns2.mod.db.instances = { threat = { schema = 3, material = "Inlay", w = 240, h = 150, inherited = true } }
    ns2.Threat.Apply()
    T.eq(rawget(ns2.Threat.Instance().store, "material"), "Inlay")
end)

T.test("threat: track height and value size follow the meter's rules; the tank mark stays at row height", function()
    local ns = load()
    ns.Threat.Apply()
    local inst, p = ns.Threat.Instance(), ns.Threat.Panel()
    T.eq(p.o.textSize .. "/" .. p.o.valueSize, "11/10", "curated name and value sizes")
    ns.Threat.Set("trackHeight", 8)
    T.eq(p.rows[1].lift, 11, "22 - 3 - 8")
    T.eq(inst.pull.last[inst.pull.jk.tank].h, 22, "the tank mark keeps the row height")
    ns.Threat.Set("rowHeight", 1)
    T.truthy(p.rows[1].lift == 0, "a 1 px row: the track is the row")
    local ns2 = load()
    ns2.mod.db.instances = { threat = { schema = ns2.Layout.SCHEMA, textSize = 12, w = 240, h = 150, inherited = true } }
    ns2.Threat.Apply()
    T.eq(ns2.Threat.Panel().o.valueSize, 12, "a stored text size is kept for the value")
end)

T.test("threat: the responsive header and 2/2 interior corners; the percent centered in it", function()
    local ns = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(ns.Panel.Header(p), 24)
    local _, _, _, _, y = p.yours:GetPoint(1)
    T.eq(y, -ns.Geometry.Px(p.frame, 12))
    for _, it in pairs(p.art.last) do
        T.truthy(it.x >= 0 and it.y >= 0 and it.x + it.w <= p.w and it.y + it.h <= p.h, "inside")
    end
    local st = ns.Threat.Instance().store
    T.eq(st.cornerWeight .. "/" .. st.cornerWeight2, "2/2", "curated 2/2 (ledger 1.9ae)")
    for _, it in pairs(p.art.last) do T.eq(math.min(it.w, it.h), 2, "every corner stroke 2 px") end

    -- A weight the player set stays theirs.
    ns.Threat.Set("cornerWeight", 4)
    T.eq(rawget(st, "cornerWeight"), 4)
    T.isnil(rawget(st, "cornerWeight2"), "the other weight still follows")
    local four
    for _, it in pairs(p.art.last) do if it.w == 4 and it.h == 19 then four = true end end
    T.truthy(four, "a 4 px primary leg, 19 px as before")
end)

-- == Rows (owner, 2026-12-12: "our threat meter needs to function like Daylight's") ==

local SIX = {
    { name = "Kaladin", class = "WARRIOR", value = 12400, scaled = 100, tank = true },
    { name = "Shallan", class = "MAGE", value = 11600, scaled = 94 },
    { name = "Pinno", class = "SHAMAN", value = 11458, scaled = 84, me = true },
    { name = "Jasnah", class = "WARLOCK", value = 9833, scaled = 61 },
    { name = "Lift", class = "ROGUE", value = 6547, scaled = 48 },
    { name = "Navani", class = "PRIEST", value = 3224, scaled = 20 },
}

-- The height of n rows in options o (px as drawn), as the window lays them out.
local function rowsHeight(ns, o, n)
    return ns.Construct.PanelTop(o.preset, o) + n * (o.rowHeight + o.rowGap) - o.rowGap + o.pad
end

local function shownNames(p)
    local out = {}
    for _, r in ipairs(p.rows) do if r.bar:IsShown() then out[#out + 1] = r.name:GetText() end end
    return table.concat(out, ",")
end

-- The height of the window's mover frame in px at local scale 1.
local function hostPx(ns)
    local h = ns.Threat.Host()
    return math.floor(h:GetHeight() / ns.Geometry.Px(h, 1) + 0.5)
end

-- The window's panel options at local scale 1 on a fresh store.
local function freshOptions()
    local ns = load()
    ns.Threat.Apply()
    return ns.Threat.Panel().o
end

T.test("threat: a new window counts five rows, asks for five and draws five of six", function()
    local ns, fx = load({ list = SIX })
    ns.Threat.Apply()
    local st, p = ns.Threat.Instance().store, ns.Threat.Panel()
    T.eq(st.rows, 5, "Rows is 5 by default")
    T.isnil(rawget(st, "h"), "no height setting")
    T.eq(ns.Panel.RowsThatFit(p), 5)
    T.eq(p.h, rowsHeight(ns, p.o, 5), "exactly five rows, no spare room")
    T.eq(fx.collected, 5, "asks Daylight UI for five")
    T.eq(shownNames(p), "Kaladin,Shallan,Pinno,Jasnah,Lift")
    T.eq(st.w, ns.Threat.DEFAULTS.w, "PenUltimate UI's width")
    T.isnil(rawget(st, "inherited"), "nothing taken from Daylight UI's window")
end)

T.test("threat: Daylight UI's threat window at one or two rows does not size PenUltimate UI's", function()
    for _, n in ipairs({ 1, 2 }) do
        local ns, fx = load({ list = SIX })
        fx.settings["threat.rows"], fx.settings["threat.width"] = n, 90
        ns.Threat.Apply()
        local p = ns.Threat.Panel()
        T.eq(ns.Panel.RowsThatFit(p), 5, n .. " rows in Daylight UI: five here")
        T.eq(ns.Threat.Instance().store.rows, 5, n .. ": PenUltimate UI's own count")
        T.eq(ns.Threat.Instance().store.w, ns.Threat.DEFAULTS.w, n .. ": width is PenUltimate UI's")
    end
end)

T.test("threat: the window shrinks to the rows it shows, never under two, keeping its top", function()
    local ns, fx = load()
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(shownNames(p), "Kaladin,Pinno,Shallan")
    T.eq(p.h, rowsHeight(ns, p.o, 3), "three on the list: three rows tall")
    T.eq(hostPx(ns), rowsHeight(ns, p.o, 5), "the mover's frame keeps the five rows")
    local pt, rel, rpt, x, y = p.frame:GetPoint(1)
    T.eq(pt .. "/" .. rpt, "TOPLEFT/TOPLEFT", "hung from the top")
    T.truthy(rel == ns.Threat.Host(), "of the mover's frame")
    T.eq(x .. "," .. y, "0,0")
    fx.list = { PLAIN[1] }
    ns.Threat.Draw()
    T.eq(p.h, rowsHeight(ns, p.o, 2), "one on the list: two rows tall, Daylight UI's minimum")
    stub.RunTimers()
    T.eq(shownNames(p), "Kaladin", "the rows that left are gone once they faded")
    fx.list = SIX
    ns.Threat.Draw()
    T.eq(p.h, rowsHeight(ns, p.o, 5), "six on the list: the five counted")
    T.eq(shownNames(p), "Kaladin,Shallan,Pinno,Jasnah,Lift")
end)

T.test("threat: its height moves to the rows it shows, and the window fades out before it hides", function()
    local ns, fx = load()
    stub.timeAnimations = true
    ns.Threat.Apply()
    local inst, p = ns.Threat.Instance(), ns.Threat.Panel()
    stub.Advance(0.3)
    stub.RunTimers()
    local tall, low = rowsHeight(ns, p.o, 3), rowsHeight(ns, p.o, 2)
    local function step(dt) stub.RunOnUpdate(inst.grower, dt) end
    if inst.grower then step(0.3) end
    T.eq(p.h, tall)
    fx.list = { PLAIN[1] }
    ns.Threat.Draw()
    T.eq(p.h, tall, "it starts from the height it had")
    step(0.05)
    T.truthy(p.h < tall and p.h > low, "on its way: " .. p.h)
    ns.Threat.Draw()
    step(0.2)
    T.eq(p.h, low, "the same rows drawn again do not restart it")
    T.falsy(inst.grower:IsShown(), "and it rests")
    fx.wanted = false
    ns.Threat.Update()
    T.truthy(p.frame:IsVisible(), "still there while it fades")
    stub.Advance(0.4)
    stub.RunTimers()
    T.falsy(p.frame:IsVisible(), "then gone")
    stub.timeAnimations = nil
end)

T.test("threat: no target reads No target in a two-row window", function()
    local ns = load({ noMob = true })
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(p.title:GetText(), "NO TARGET")
    T.eq(p.h, rowsHeight(ns, p.o, 2), "two rows tall")
    T.eq(hostPx(ns), rowsHeight(ns, p.o, 5))
end)

T.test("threat: Rows sets the count; the height fits it in any style and scale; Reset size gives five", function()
    local ns, fx = load({ list = SIX })
    ns.Threat.Apply()
    local st, p = ns.Threat.Instance().store, ns.Threat.Panel()
    ns.Threat.Set("rows", 3)
    T.eq(fx.collected, 3, "asks for three")
    stub.RunTimers()
    T.eq(shownNames(p), "Kaladin,Shallan,Pinno")
    T.eq(p.h, rowsHeight(ns, p.o, 3))
    T.eq(hostPx(ns), rowsHeight(ns, p.o, 3), "the mover's frame follows the count")
    ns.Threat.Set("rowStyle", "full")
    ns.Threat.Set("rowHeight", 31)
    ns.Threat.Set("header", 40)
    ns.Threat.Set("pad", 11)
    T.eq(ns.Panel.RowsThatFit(p), 3, "taller rows, header and padding: still three")
    for _, s in ipairs({ 0.5333, 0.8, 1.25, 1.7 }) do
        local o = ns.Threat.SizesFor(st, s)
        T.eq(ns.Panel.RowsThatFit({ o = o, h = o.h }), 3, "local scale " .. s)
    end
    ns.Threat.Set("rows", 8)
    T.eq(shownNames(p), "Kaladin,Shallan,Pinno,Jasnah,Lift,Navani", "eight counted, six on the list")
    T.eq(p.h, rowsHeight(ns, p.o, 6), "six rows tall")
    ns.Threat.ResetPart("size")
    T.eq(st.rows, 5, "reset: five")
    T.eq(st.w, ns.Threat.DEFAULTS.w)
    T.eq(ns.Panel.RowsThatFit(p), 5)
end)

T.test("threat: the grip stores the nearest whole row count, from two to ten", function()
    local ns = load({ list = SIX })
    ns.Threat.Apply()
    local inst, st, p = ns.Threat.Instance(), ns.Threat.Instance().store, ns.Threat.Panel()
    local host = ns.Threat.Host()
    local unit = ns.Geometry.Px(host, 1)
    local pitch = p.o.rowHeight + p.o.rowGap
    local function drag(w, h)
        inst.grip:GetScript("OnMouseDown")(inst.grip)
        host:SetSize(w * unit, h * unit)
        inst.grip:GetScript("OnMouseUp")(inst.grip)
    end
    drag(300, rowsHeight(ns, p.o, 7) + math.floor(pitch * 0.4))
    T.eq(st.w, 300)
    T.eq(st.rows, 7, "a little past seven rows: seven")
    T.isnil(rawget(st, "h"), "no height stored")
    T.eq(hostPx(ns), rowsHeight(ns, p.o, 7), "the frame snaps to whole rows")
    drag(300, rowsHeight(ns, p.o, 7) + math.ceil(pitch * 0.6))
    T.eq(st.rows, 8, "most of the way to eight: eight")
    drag(300, 10)
    T.eq(st.rows, 2, "never under two")
    drag(300, 3000)
    T.eq(st.rows, 10, "never over ten")
    local minW, minH, maxW, maxH = ns.Threat.GripBounds(st)
    local o = ns.Threat.SizesFor(st, 1)
    T.eq(minW .. "/" .. maxW, ns.Threat.MIN_W .. "/" .. ns.Threat.MAX_W)
    T.eq(minH, rowsHeight(ns, o, 2), "the drag stops at two rows")
    T.eq(maxH, rowsHeight(ns, o, 10), "and at ten")
end)

T.test("threat: an earlier build's inherited window takes five rows once; a later count is kept", function()
    local ns = load({ list = SIX })
    local old = { schema = ns.Layout.SCHEMA, w = 212, h = 72, inherited = true }
    ns.mod.db.instances = { threat = old }
    ns.Threat.Apply()
    local st, p = ns.Threat.Instance().store, ns.Threat.Panel()
    T.isnil(rawget(st, "h"), "the inherited 72 is dropped")
    T.eq(st.rows, 5)
    T.eq(ns.Panel.RowsThatFit(p), 5)
    T.eq(st.w, 212, "the width stays")
    T.eq(st.sizeRule, ns.Threat.SIZE_RULE, "marked")
    T.isnil(rawget(st, "inherited"), "the old mark goes")
    ns.Threat.Set("rows", 3)
    local saved = {}
    for k, v in pairs(st) do saved[k] = v end
    local ns2 = load({ list = SIX })
    ns2.mod.db.instances = { threat = saved }
    ns2.Threat.Apply()
    T.eq(ns2.Threat.Instance().store.rows, 3, "set after the rule: kept on the next load")
end)

T.test("threat: a height set by hand on an earlier build becomes the nearest row count, once", function()
    local o = freshOptions()
    local pitch = o.rowHeight + o.rowGap
    local cases = {
        { math.floor(pitch * 0.3), 3, "a little past three rows" },
        { math.ceil(pitch * 0.6), 4, "most of the way to four" },
    }
    for _, c in ipairs(cases) do
        local ns = load({ list = SIX })
        local h = rowsHeight(ns, o, 3) + c[1]
        ns.mod.db.instances = { threat = { schema = ns.Layout.SCHEMA, sizeRule = ns.Threat.SIZE_RULE, w = 212, h = h } }
        ns.Threat.Apply()
        local st = ns.Threat.Instance().store
        T.eq(rawget(st, "rows"), c[2], c[3])
        T.isnil(rawget(st, "h"), c[3] .. ": the height goes")
        T.eq(st.w, 212, c[3] .. ": the width stays")
    end
    for _, c in ipairs({ { 30, 2 }, { 2000, 10 } }) do
        local ns = load()
        ns.mod.db.instances = { threat = { schema = ns.Layout.SCHEMA, sizeRule = ns.Threat.SIZE_RULE, h = c[1] } }
        ns.Threat.Apply()
        T.eq(ns.Threat.Instance().store.rows, c[2], c[1] .. " px: " .. c[2] .. " rows")
    end
end)

T.test("threat: secret values give five rows in Daylight UI's order, you among them", function()
    local order = { SIX[3], SIX[1], SIX[2], SIX[4], SIX[5], SIX[6] }
    local ns = load({ secret = true, list = order })
    ns.Threat.Apply()
    local p = ns.Threat.Panel()
    T.eq(shownNames(p), "Pinno,Kaladin,Shallan,Jasnah,Lift", "as given, never re-sorted")
end)

T.test("threat: the Layout page has Rows, not Height, and it writes the count", function()
    local ns = load({ list = SIX })
    ns.Threat.Apply()
    local st = ns.Threat.Instance().store
    ns.Workspace.Open("threat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local found = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label then found[T.label(c)] = c end
        end
    end
    T.falsy(found["Height"], "no Height control")
    T.truthy(found["Rows"], "Rows on Layout")
    ns.Controls.Set(found["Rows"], 4)
    T.eq(rawget(st, "rows"), 4)
    T.eq(ns.Panel.RowsThatFit(ns.Threat.Panel()), 4)
    ns.Workspace.Close()
end)

-- == Text elements (settings contract 7.11.3; ledger 1.9ad) ==

T.test("threat text: the header font reaches the title and your percent; the content reset restores it", function()
    local ns = load()
    ns.Threat.Apply()
    local p, st = ns.Threat.Panel(), ns.Threat.Instance().store
    local seen, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...) seen[fs] = key; return font(fs, key, ...) end
    ns.Threat.Set("titleFont", "HeadingProbe")
    T.eq(seen[p.title], "HeadingProbe")
    T.eq(seen[p.yours], "HeadingProbe", "your percent shares the header font")
    T.eq(seen[p.rows[1].name], ns.Style.TYPE.body.font, "the rows keep the row font")
    ns.Render.Font = font
    local a = ns.Style.PANEL.accent
    local r, g = p.rows[2].value:GetTextColor()
    T.eq(r .. "," .. g, a[1] .. "," .. a[2], "your number in the accent")
    ns.Threat.ResetPart("content")
    T.eq(st.titleFont, ns.Style.TYPE.heading.font)
end)

-- Another plugin's one-shot SettingChanged callback switches Daylight UI's piece back on while
-- PenUltimate UI's stand-in is being taken (its first take yields).
local function backOnDuringTake(DUI, ns, scope, path)
    local other = ns.API.For("OtherPlugin")
    local h
    h = other.On("SettingChanged", function(s, p, v)
        if s == scope and p == path and v == false and h then
            ns.API.Off(h)
            h = nil
            DUI:Set(scope, path, true)
        end
    end)
end

-- PenUltimate UI on Daylight UI's real info panel.
local function onInfoPanel()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true })
    return DUI, ns
end

T.test("threat: a yield during the first take is ended by turning the window off and on (real info panel)", function()
    local DUI, ns = onInfoPanel()
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    DUI:Set("InfoPanel", "threat.enabled", true)
    backOnDuringTake(DUI, ns, "InfoPanel", "threat.enabled")
    ns.mod.db.threat.enabled = true
    ns.Threat.Apply()
    T.falsy(ns.Daylight.Holds("threat"), "the first take yielded")
    T.eq(DUI.API.GetSetting("InfoPanel", "threat.enabled"), true)
    ns.Threat.Apply()
    T.falsy(ns.Daylight.Holds("threat"), "the yield holds while the window stays on")
    ns.mod.db.threat.enabled = false
    ns.Threat.Apply()
    ns.mod.db.threat.enabled = true
    ns.Threat.Apply()
    T.truthy(ns.Daylight.Holds("threat"), "taken again after off and on")
    T.eq(DUI.API.GetSetting("InfoPanel", "threat.enabled"), false)
end)
