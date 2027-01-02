local stub = require("stub")

-- The threat window's test worlds, shared by test_threat_body.lua and test_threat_dock.lua.

local PLAIN = {
    { name = "Kaladin", class = "WARRIOR", value = 12400, scaled = 100, tank = true },
    { name = "Pinno", class = "SHAMAN", value = 11458, scaled = 84, me = true },
    { name = "Shallan", class = "MAGE", value = 11284, scaled = 70 },
}

local SIX = {
    { name = "Kaladin", class = "WARRIOR", value = 12400, scaled = 100, tank = true },
    { name = "Shallan", class = "MAGE", value = 11600, scaled = 94 },
    { name = "Pinno", class = "SHAMAN", value = 11458, scaled = 84, me = true },
    { name = "Jasnah", class = "WARLOCK", value = 9833, scaled = 61 },
    { name = "Lift", class = "ROGUE", value = 6547, scaled = 48 },
    { name = "Navani", class = "PRIEST", value = 3224, scaled = 20 },
}

-- PenUltimate UI with a stand-in for Daylight UI's threat module (as test_threat.lua's): o.list the
-- rows, o.secret secret values, o.noMob no target. fx.wanted is Daylight UI's rule.
local function fake(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true })
    local fx = { writes = {}, wanted = true, level = "warn", list = o.list or PLAIN, secret = o.secret == true,
        settings = { ["threat.enabled"] = true, ["threat.auto"] = "group", ["threat.pullLine"] = true,
            ["threat.pullColor"] = { 1, 0.2, 0.2 } } }
    local TM = { SAMPLE_TARGET = "Torol Sadeas" }
    function TM.Sample() return false end
    function TM.Mob(pick) return pick end
    function TM.Collect(maxRows)
        fx.collected = maxRows
        if o.noMob then return nil end
        local out = {}
        for i = 1, math.min(maxRows, #fx.list) do out[i] = fx.list[i] end
        if fx.secret then return out, true end
        return out, false, 13640, 13640 * 1.3
    end
    function TM.WindowWanted(cfg) return fx.wanted and cfg.enabled == true end
    local info = { enabled = true, db = { meter = {} }, ns = { Panel = {}, ThreatMeter = TM } }
    local getModule, get = DUI.GetModule, DUI.Get
    DUI.GetModule = function(self, name) if name == "InfoPanel" then return info end return getModule(self, name) end
    DUI.Get = function(self, scope, path) if scope == "InfoPanel" then return fx.settings[path] end return get(self, scope, path) end
    DUI.API.GetSetting = function(scope, path) if scope == "InfoPanel" then return fx.settings[path] end end
    DUI.API.Colors = function() return { GOOD = { 0, 1, 0 }, WARN = { 1, 1, 0 }, BAD = { 1, 0, 0 } } end
    DUI.Threat = DUI.Threat or {}
    DUI.Threat.Level = function() return fx.level end
    DUI.UnitName = function() return "Torol Sadeas" end
    DUI.Set = function(_, scope, path, value)
        fx.writes[#fx.writes + 1] = scope .. ":" .. path .. "=" .. tostring(value)
        if scope == "InfoPanel" then fx.settings[path] = value end
        if scope == "PenUltimateUI" and path == "threat.enabled" then ns.mod.db.threat.enabled = value; ns.Threat.Apply() end
        if scope == "InfoPanel" then DUI.Fire("SettingChanged", scope, path, value) end
        return true
    end
    return ns, fx
end

-- PenUltimate UI on Daylight UI's real info panel with its main meter on: PenUltimate UI's meter and threat
-- window taken. o.before(DUI, ns) runs before they are applied.
local function real(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, login = false })
    stub.FireEvent("PLAYER_LOGIN")
    DUI:Set("InfoPanel", "meter.width", 208)       -- the player's own size, so the meter takes it over: tall enough to give a window below room
    DUI:Set("InfoPanel", "meter.enabled", true)
    stub.RunTimers()
    if o.before then o.before(DUI, ns) end
    ns.Meter.Apply()
    ns.Threat.Apply()
    stub.RunTimers()
    return DUI, ns, ns.Threat.Instance()
end

-- A fight starting (true) or ending, grouped unless solo: Daylight UI's own rule reads it a frame
-- later, as the client's events do.
local function fight(on, solo)
    stub.inGroup = not solo
    if on then stub.EnterCombat() else stub.LeaveCombat() end
    stub.RunTimers()
end

-- Runs the slide's driver for seconds at 60 frames a second, or until it stops.
local function step(inst, seconds)
    local d = inst.driver
    local t = 0
    while d:IsShown() and t < seconds - 1e-9 do
        d:GetScript("OnUpdate")(d, 1 / 60)
        t = t + 1 / 60
    end
end

local function settle(inst) step(inst, 60) end

-- The px a frame is wide or tall, at its own scale.
local function pxW(ns, f) return math.floor(f:GetWidth() / ns.Geometry.Px(f, 1) + 0.5) end
local function pxH(ns, f) return math.floor(f:GetHeight() / ns.Geometry.Px(f, 1) + 0.5) end

-- The control labeled label on the threat page's tab, the page open.
local function control(ns, tab, label)
    ns.Workspace.Open("threat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == label then return c end
        end
    end
end

-- Whether control c takes input now.
local function live(c) return not (c.o.disabled and c.o.disabled()) end

-- A pointer for the docked window, which the fake game has none of. Places are px from the main
-- meter's top left, y down. move(x, y) tells the topmost frame there that takes the mouse, as the
-- client does (the meter's rows and header button lie over its frame), then lets time pass.
local function pointer(ns, inst)
    local mp = ns.Meter.Panel("main")
    local mf, tab = mp.frame, inst.tab
    local px, py, focus
    local function rect(f)
        if f == mf then return 0, 0, mp.w, mp.h end
        local u = ns.Geometry.Px(f, 1)
        local w, h = f:GetWidth() / u, f:GetHeight() / u
        local pt, rel, rpt, x, y = f:GetPoint(1)
        local l, t, rw, rh = rect(rel)
        x = l + (rpt:find("RIGHT") and rw or 0) + x / u - (pt:find("RIGHT") and w or 0)
        y = t + (rpt:find("BOTTOM") and rh or 0) - y / u - (pt:find("BOTTOM") and h or 0)
        return x, y, w, h
    end
    local function over(f, top, bottom, left, right)
        if not px then return false end
        local u = ns.Geometry.Px(f, 1)
        local l, t, w, h = rect(f)
        return px >= l + (left or 0) / u and px < l + w + (right or 0) / u
            and py >= t - (top or 0) / u and py < t + h - (bottom or 0) / u
    end
    for _, f in ipairs({ mf, tab, inst.clip }) do f.IsMouseOver = over end
    local function topmost()
        if tab:IsShown() and over(tab) then
            if tab:IsMouseEnabled() then return tab end
            return inst.zone
        end
        if not over(mf) then return nil end
        if py < 4 or px < 4 then return mf end
        if py < ns.Panel.Header(mp) then return mp.modeButton end
        return mp.rows[1] and mp.rows[1].bar or mp.content
    end
    local function tell(f, script)
        local fn = f and f:GetScript(script)
        if fn then fn(f) end
    end
    local P = { rect = rect }
    function P.wait(seconds)
        for _ = 1, math.ceil(seconds * 60) do
            local w = inst.watcher
            if w:IsVisible() then w:GetScript("OnUpdate")(w, 1 / 60) end
        end
    end
    function P.move(x, y)
        px, py = x, y
        local now = topmost()
        if now ~= focus then
            local was = focus
            focus = now
            tell(was, "OnLeave")
            tell(now, "OnEnter")
        end
        P.wait(0.1)
    end
    function P.click()
        if topmost() == tab then tell(tab, "OnClick") end
    end
    -- The middle of the tab, where it is now.
    function P.tab()
        local l, t, w, h = rect(tab)
        return l + w / 2, t + h / 2
    end
    return P
end

return { pointer = pointer, PLAIN = PLAIN, SIX = SIX, fake = fake, real = real, fight = fight, step = step, settle = settle,
    pxW = pxW, pxH = pxH, control = control, live = live }
