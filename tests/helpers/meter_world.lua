local stub = require("stub")

-- The meter's test world and fixtures, shared by test_meter.lua and test_meter_more.lua.

-- PenUltimate UI loaded with a stand-in Daylight UI meter. settings are InfoPanel paths; windows
-- the meter windows; tooltip and before load Daylight UI's Tooltip module and more of the world.
-- Returns ns and the fixture.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, tooltip = o.tooltip, before = o.before })
    DUI:Set("PenUltimateUI", "healerMana.enabled", false)
    -- The General font hold at enable asks Daylight UI for a style repaint: it runs now, as the
    -- rest of loading does, not inside a test's own timers.
    stub.RunTimers()
    local fx = { rows = o.rows or {}, calls = {}, writes = {},
        settings = { ["meter.enabled"] = true, ["meter.width"] = 318, ["meter.height"] = 227,
            ["meter.rowGap"] = 2, ["meter.textSize"] = 13, ["meter.showRate"] = false,
            ["meter.showShare"] = false, ["meter.icons"] = "class", ["media.meterFont"] = "general" },
        modes = { main = "damage" } }
    for k, v in pairs(o.settings or {}) do fx.settings[k] = v end
    fx.windows = o.windows or { { id = "main", kind = "meter" } }
    -- A player window is on unless a test says otherwise, as Daylight UI makes them.
    local function read(path)
        local v = fx.settings[path]
        local id = v == nil and path:match("^meters%.windows%.([^.]+)%.enabled$")
        if id then
            for _, w in ipairs(fx.windows) do if w.id == id then return true end end
        end
        return v
    end
    fx.read = read
    local API = DUI.API
    API.GetSetting = function(scope, path)
        if scope == "InfoPanel" then return read(path) end
        if scope == "general" and path == "fontScale" then return 1 end
    end
    ns.Daylight.IsDefault = function(_, path) return path ~= "meter.width" and path ~= "meter.height" end
    API.MeterWindows = function()
        local out = {}
        for i, w in ipairs(fx.windows) do out[i] = { id = w.id, kind = w.kind, mode = fx.modes[w.id] } end
        return out
    end
    API.MeterRows = function(id) fx.calls[#fx.calls + 1] = "rows:" .. id; return fx.rows end
    API.MeterModes = function() return { { key = "damage", name = "Damage Done" }, { key = "healing", name = "Healing Done" } } end
    API.SetMeterMode = function(id, key) fx.modes[id] = key; fx.calls[#fx.calls + 1] = "mode:" .. id .. ":" .. key; return true end
    API.ResetMeters = function() fx.calls[#fx.calls + 1] = "reset" end
    API.OpenMeterBreakdown = function(id, rank) fx.calls[#fx.calls + 1] = "breakdown:" .. id .. ":" .. rank end
    API.Menu = function(owner, keys, values, current, onPick) fx.menu = { keys = keys, current = current, pick = onPick } end
    fx.window = CreateFrame("Frame", nil, UIParent)
    fx.window:SetSize(318, 227)
    fx.window:SetPoint("CENTER", UIParent, "CENTER", 300, -200)
    -- The stub reports a centre only when a test sets it.
    fx.uiCenter = UIParent.__center
    UIParent.__center = { 1000, 500 }
    fx.window.__center = { 1300, 300 }
    API.GetMeterWindow = function() return fx.window end
    -- Daylight UI's meter internals as PenUltimate UI reaches them: the view, its fights and
    -- sources, the report, the hover breakdown.
    local view = { fight = nil }
    view.Sources = function() return { { id = "s1" }, { id = "s2" } } end
    view.FightChoices = function()
        return { { key = "overall", label = "OVERALL", text = "Overall", session = "overall" },
                 { key = "current", label = "CURRENT", text = "Current: Dummy", session = "current" },
                 { key = "fight2", label = "Boss", text = "Boss  1:02", fight = 42 } }
    end
    view.PickFight = function(c) view.fight = c.fight; fx.calls[#fx.calls + 1] = "fight:" .. c.key end
    fx.view = view
    fx.report = { frame = CreateFrame("Frame", nil, UIParent) }
    fx.report.Toggle = function(m, _, who)
        fx.calls[#fx.calls + 1] = "report:" .. (who and who.id or "all")
        fx.report.frame:Show()
    end
    fx.breakdown = {
        Show = function(bar) fx.calls[#fx.calls + 1] = "hover:" .. bar.src.id end,
        Refresh = function() fx.calls[#fx.calls + 1] = "hover-refresh" end,
        Hide = function() fx.calls[#fx.calls + 1] = "hover-hide" end,
    }
    -- The window list Daylight UI's stand-in reads (Windows.List and Get: id, kind, path).
    local function entries()
        local out = {}
        for i, w in ipairs(fx.windows) do
            out[i] = { id = w.id, kind = w.kind, cfg = {}, path = ns.Daylight.Meter.Path(w.id) }
        end
        return out
    end
    local Windows = { List = function() return entries() end }
    function Windows.Get(_, id) for _, e in ipairs(entries()) do if e.id == id then return e end end end
    fx.info = { enabled = true, db = { meter = {} }, ns = { Panel = {},
        Meter = { ViewOf = function(id) return id == "main" and view or nil end,
            KeyOf = function(src) return type(src.guid) == "string" and "p:" .. src.guid or nil end },
        Report = fx.report, Breakdown = fx.breakdown, Windows = Windows } }
    local getModule, get = DUI.GetModule, DUI.Get
    DUI.GetModule = function(self, name)
        if name == "InfoPanel" then return fx.info end
        return getModule(self, name)
    end
    DUI.Get = function(self, scope, path)
        if scope == "InfoPanel" then return read(path) end
        return get(self, scope, path)
    end
    -- Daylight UI's Set: o.stuck lists paths whose writes do not take.
    DUI.Set = function(_, scope, path, value)
        fx.writes[#fx.writes + 1] = scope .. ":" .. path .. "=" .. tostring(value)
        if scope == "InfoPanel" and not (o.stuck and o.stuck[path]) then fx.settings[path] = value end
        DUI.Fire("SettingChanged", scope, path, value)
        return true
    end
    return ns, fx
end

local function wrote(fx, s) return table.concat(fx.writes, ","):find(s, 1, true) ~= nil end

local ROWS = {
    { rank = 1, name = "Pinno-Silvermoon", class = "MAGE", amount = 1420000, perSecond = 2000, isMine = true },
    { rank = 2, name = "Kael", class = "PRIEST", amount = 1164000, perSecond = 1500 },
}

local function rowsOf(n)
    local out = {}
    for i = 1, n do out[i] = { rank = i, name = "P" .. i, class = "MAGE", amount = 1000 - i } end
    return out
end

-- Daylight UI's breakdown data functions as PenUltimate UI reads them: spells and targets by
-- source id from fx.spells and fx.targets, fx.reason when there is no list.
local function withBreakdownData(fx)
    fx.view.Sources = function()
        return { { id = "s1", classFilename = "MAGE", totalAmount = 1420000 },
                 { id = "s2", classFilename = "PRIEST", totalAmount = 1000 } }
    end
    fx.view.Mode = function() return { key = fx.modes.main, name = "Damage Done" } end
    fx.view.FightTitle = function() return "Overall" end
    fx.spells = { s2 = { { name = "Smite", amount = 600, icon = 135924 }, { name = "Penance", amount = 300, icon = 237545 },
        { name = "Melee", amount = 100 } } }
    fx.targets = { s2 = { { name = "Dummy", amount = 1000 } } }
    local B = fx.breakdown
    B.WIDTH, B.ROWS, B.TARGETS = 240, 8, 3

    -- Public API.MeterBreakdown reads these too: the wait reason and the death log (no recap,
    -- no log, as DeathLog.Read).

    B.WAIT = DaylightUI.L["Available after combat"]
    fx.info.ns.DeathLog = { Read = function() return nil end }
    B.SPELL_COLORS = { { 0.9, 0.7, 0.45 }, { 0.38, 0.66, 0.95 }, { 0.95, 0.42, 0.36 } }
    B.Spells = function(src)
        fx.calls[#fx.calls + 1] = "spells:" .. src.id
        return fx.spells[src.id], fx.reason
    end
    B.Targets = function(src) return fx.targets[src.id] end
    B.SpellColors = function(_, count)
        local out = {}
        for i = 1, count do out[i] = count - i + 1 end
        return out
    end
end

-- Puts the meter window's left edge at l screen px (the stub places nothing).
local function windowLeft(ns, l)
    local f = ns.Meter.Panel("main").frame
    function f:GetLeft() return l end
    function f:GetRight() return l + 300 end
    function f:GetTop() return 600 end
    function f:GetBottom() return 400 end
end

local function hoverRow(ns, slot)
    local bar = ns.Meter.Panel("main").rows[slot].bar
    bar:GetScript("OnEnter")(bar)
    return bar
end

-- Daylight UI's details data as PenUltimate UI reads it, on top of the breakdown data: player
-- matching by GUID and the death log.
local function withDetailsData(fx)
    withBreakdownData(fx)
    fx.sources = { { id = "s1", name = "Pinno", classFilename = "MAGE", totalAmount = 1420000, guid = "g1" },
                   { id = "s2", name = "Kael", classFilename = "PRIEST", totalAmount = 1000, guid = "g2", deathRecapID = 7 } }
    fx.view.Sources = function() return fx.sources end
    fx.info.ns.Meter.GuidOf = function(src) return src.guid end
    fx.spells.s2[1].id, fx.spells.s2[1].rate, fx.spells.s2[1].overkill = 585, 12, 40
    fx.deaths = { [7] = { events = {
        { ago = 2.5, spell = "Shadow Bolt", amount = 300, hp = 0.6, source = "Imp" },
        { ago = 0, spell = "Smite", amount = 900, hp = 0, killing = true, overkill = 120 } } } }
    fx.info.ns.DeathLog = { Read = function(id) return fx.deaths[id] end }
end

local function clickRow(ns, slot, shift)
    local bar = ns.Meter.Panel("main").rows[slot].bar
    stub.shift = shift
    bar:GetScript("OnMouseUp")(bar, "LeftButton")
    stub.shift = nil
end

-- The 009 looks on window id: the panel, Thin Track and the Personal Readout, the curated looks
-- before Study 038 and still the player's to choose.
local LOOK_009 = { { "windowStyle", "panel" }, { "rowStyle", "thin" }, { "headerStyle", "readout" } }
local function look009(ns, id)
    for _, kv in ipairs(LOOK_009) do ns.Meter.Set(id or "main", kv[1], kv[2]) end
end

return { load = load, wrote = wrote, ROWS = ROWS, rowsOf = rowsOf, withBreakdownData = withBreakdownData,
    windowLeft = windowLeft, hoverRow = hoverRow, withDetailsData = withDetailsData, clickRow = clickRow,
    look009 = look009 }
