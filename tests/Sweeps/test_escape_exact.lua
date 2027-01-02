local stub = require("stub")

-- Escape in a number box and Cancel in the color picker leave the saved settings exactly as they
-- were (docs/tasks/escape-restore-exact.yaml). The cases here start from settings the sweeps
-- (tests/helpers/escape_sweep.lua) do not have: a value outside its range, a source already chosen, a
-- profile with no table yet, a change made in Daylight UI's own window.

local function open(ns, module, tab)
    ns.Workspace.Open(module)
    ns.Workspace.SelectTab(tab)
end

local function find(ns, label)
    for _, row in ipairs(ns.Workspace.Window().page.rows or {}) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.label and T.label(c) == label then return c end
        end
    end
    error("no control " .. label)
end

local function typeThenEscape(c, text)
    c.field:SetFocus()
    c.field:SetText(text)
    c.field:GetScript("OnTextChanged")(c.field, true)
    local typed = c.o.get()
    c.field:GetScript("OnEscapePressed")(c.field)
    return typed
end

local function pickThenCancel(c)
    local picker = stub.ColorPicker()
    c.hit:GetScript("OnClick")(c.hit)
    picker:Move(0.11, 0.42, 0.33)
    local picked = c.o.get()
    picker:Cancel()
    return picked
end

T.test("escape exact: an experience bar height past the range stays itself, saved and drawn", function()
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true })
    ns.Daylight.SetOwn("xp.enabled", true)
    local s = ns.Layout.Peek("xp")
    local hi = ns.XPBar.SETTINGS.h.hi
    s.h = hi + 12
    ns.XPBar.Apply()
    local bar = ns.XPBar.Bar()
    local before = bar.frame:GetHeight()
    open(ns, "xp", 1)
    T.eq(typeThenEscape(find(ns, "Height"), "20"), 20, "typed")
    T.eq(rawget(s, "h"), hi + 12, "saved")
    T.eq(bar.frame:GetHeight(), before, "drawn")
end)

T.test("escape exact: a Focus text on Class (dark) keeps its source after its solid color is cancelled", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Daylight.SetOwn("focus.enabled", true)
    local focus = ns.Player.Focus
    T.truthy(focus.Set("percent.source", "classdark"))
    open(ns, "focus", 5)
    pickThenCancel(find(ns, "Percent solid color"))
    T.eq(rawget(focus.Saved(), "percent.source"), "classdark")
    T.isnil(rawget(focus.Saved(), "percent.custom"), "no color saved")
end)

T.test("escape exact: a unit with no saved table gets none from a cancelled text color", function()
    local _, ns = stub.LoadPlugin({ module = true })
    open(ns, "focus", 5)
    T.isnil(ns.Layout.Peek("focus"))
    pickThenCancel(find(ns, "Percent solid color"))
    T.isnil(ns.Layout.Peek("focus"))
end)

T.test("escape exact: either end of a plate's face gradient cancelled leaves the set following the unit", function()
    for _, label in ipairs({ "Health bar gradient: light end", "Health bar gradient: dark end" }) do
        local _, ns = stub.LoadPlugin({ module = true, nameplates = true })
        ns.Daylight.SetOwn("plates.enabled", true)
        local was, source = rawget(ns.mod.db.plates, "other"), ns.Plates.Opt("faceSource", "other")
        open(ns, "plates", 2)
        pickThenCancel(find(ns, label))
        T.eq(rawget(ns.mod.db.plates, "other"), was, label .. ": no table made")
        T.eq(ns.Plates.Opt("faceSource", "other"), source, label)
    end
end)

T.test("escape exact: Details width before the window ever opened saves nothing; a typed one left is saved", function()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true })
    DUI:Set("InfoPanel", "meter.enabled", true)
    ns.Daylight.SetOwn("meter.enabled", true)
    stub.RunTimers()
    local key = ns.MeterDetails.KEY
    open(ns, "meters", 6)
    local c = find(ns, "Details width")
    local start = c.o.get()
    T.eq(typeThenEscape(c, tostring(start + 40)), start + 40, "typed")
    T.isnil(ns.Layout.Peek(key), "no table made")
    T.eq(c.o.get(), start)

    open(ns, "meters", 6)
    c = find(ns, "Details width")
    c.field:SetFocus()
    c.field:SetText(tostring(start + 40))
    c.field:GetScript("OnTextChanged")(c.field, true)
    c.field:ClearFocus()
    T.eq(ns.Layout.Peek(key).w, start + 40, "kept without Escape")
end)

T.test("escape exact: an inherited bar panel fill is not saved or held after its color is cancelled", function()
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true })
    ns.Daylight.SetOwn("actionbars.enabled", true)
    local function held()
        local out = {}
        for path, v in pairs(ns.ActionBars.Values()) do
            out[#out + 1] = path .. "=" .. (type(v) == "table" and table.concat(v, ",") or tostring(v))
        end
        table.sort(out)
        return table.concat(out, " ")
    end
    local before = held()
    open(ns, "actionbars", 1)
    pickThenCancel(find(ns, "Panel fill color"))
    T.isnil(rawget(ns.mod.db.actionbars, "panelColor"))
    T.eq(held(), before)
end)

T.test("escape exact: Raid's first typed value, abandoned, leaves an unsplit profile unsplit", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Raid.SetEditing(20)
    ns.Layout.Store("raid").width = 120
    open(ns, "raid", 1)
    T.truthy(typeThenEscape(find(ns, "Width"), "90") ~= 120, "typed")
    T.isnil(ns.mod.db.raidSizes)
    T.isnil(ns.Layout.Peek("raid10"))
    T.isnil(ns.Layout.Peek("raid20"))
    T.eq(ns.Raid.Settings(20).width, 120)
end)

T.test("escape exact: a color cancelled after the profile changed writes nothing into the new one", function()
    local _, ns = stub.LoadPlugin({ module = true, buffs = true })
    ns.Daylight.SetOwn("buffs.enabled", true)
    open(ns, "buffs", 1)
    local c = find(ns, "Shadow color")
    local picker = stub.ColorPicker()
    c.hit:GetScript("OnClick")(c.hit)
    picker:Move(0.11, 0.42, 0.33)
    local other = { 0.9, 0.8, 0.7 }
    local new = {}
    for k, v in pairs(ns.mod.db.buffs) do new[k] = v end
    new.shadowColor = other
    ns.mod.db.buffs = new
    picker:Cancel()
    T.eq(rawget(new, "shadowColor"), other)
end)

T.test("escape exact: the Nameplates page follows Target highlight changed in Daylight UI's own options", function()
    local DUI, ns = stub.LoadPlugin({ module = true, nameplates = true })
    ns.Daylight.SetOwn("plates.enabled", true)
    open(ns, "plates", 1)
    local c = find(ns, "Target highlight")
    local n, refresh = 0, c.Refresh
    c.Refresh = function(...) n = n + 1 return refresh(...) end
    DUI:Set("Nameplates", "targetStyle", c.o.get() == "glow" and "outline" or "glow")
    T.truthy(n > 0, "the open page redrew")
end)

T.test("escape exact: a Daylight UI row that refuses the player now is not written past", function()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true })
    local row
    for _, page in DUI.Options.Pages() do
        for _, group in ipairs(page.groups or {}) do
            for _, item in ipairs(group.items or group) do
                if not row and type(item) == "table" and item.type == "slider" and item.key
                    and ns.Daylight.SetSetting("InfoPanel", item.key, item.min) then row = item end
            end
        end
    end
    T.truthy(row, "a slider row")
    local far = row.max + 1000
    DUI:Set("InfoPanel", row.key, far)
    local undo = ns.Daylight.KeepSetting("InfoPanel", row.key)
    T.truthy(ns.Daylight.SetSetting("InfoPanel", row.key, row.min))
    local locked = DUI.Options.Locked
    DUI.Options.Locked = function() return true end
    T.eq(undo(), false, "locked: not taken")
    T.eq(DUI:Get("InfoPanel", row.key), row.min, "locked: left as it is")
    DUI.Options.Locked = locked
    T.eq(undo(), true, "open again: back")
    T.eq(DUI:Get("InfoPanel", row.key), far, "a value saved out of range stays itself")
end)

T.test("escape exact: Escape after combat made the Player's store mid-typing keeps nothing typed", function()
    local _, ns = stub.LoadPlugin({ module = true })
    T.isnil(ns.Layout.Peek("player"))
    stub.EnterCombat()
    ns.Daylight.SetOwn("player.enabled", true)
    open(ns, "player", 4)
    local c = find(ns, "Opacity")
    T.isnil(ns.Layout.Peek("player"), "nothing stored before typing")
    c.field:SetFocus()
    c.field:SetText("50")
    c.field:GetScript("OnTextChanged")(c.field, true)
    T.eq(c.o.get(), 50, "typed")
    T.isnil(ns.Layout.Peek("player"), "typed into the detached copy")
    stub.LeaveCombat()
    T.truthy(ns.Layout.Peek("player"), "the end of combat made the store")
    c.field:GetScript("OnEscapePressed")(c.field)
    T.eq(ns.Layout.Peek("player").fade.opacity, ns.Player.DEFAULTS.fade.opacity, "saved")
    T.eq(c.o.get(), 100 * ns.Player.DEFAULTS.fade.opacity, "shown")
end)

T.test("escape exact: a global value abandoned on a fresh profile leaves no instances table", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.mod.db.instances = nil           -- the frames that are on from the start have made it
    open(ns, "general", 2)
    local c = find(ns, "Bloom opacity")
    T.isnil(rawget(ns.mod.db, "instances"), "nothing makes it as the page opens")
    typeThenEscape(c, "50")
    T.isnil(rawget(ns.mod.db, "instances"))
end)

T.test("escape exact: an instances table that was there stays, empty or not", function()
    for _, other in ipairs({ false, true }) do
        local _, ns = stub.LoadPlugin({ module = true })
        open(ns, "general", 2)
        local had = { party = other and { w = 1 } or nil }
        ns.mod.db.instances = had
        typeThenEscape(find(ns, "Bloom opacity"), "50")
        T.eq(rawget(ns.mod.db, "instances"), had)
        T.isnil(had.general)
        T.eq(had.party ~= nil, other)
    end
end)

-- == Which store a gesture belongs to (docs/tasks/gesture-store.yaml) ==

local function typed(c, text)
    c.field:SetText(text)
    c.field:GetScript("OnTextChanged")(c.field, true)
end

-- A number in the fade table and one followed key: the two ways a binder stores.
local ROWS = {
    { tab = 4, label = "Opacity", get = function(s) return s.fade and s.fade.opacity end, first = "50", last = "70", saved = 0.7,
        other = function() return { fade = { opacity = 0.4 } } end, kept = 0.4 },
    { tab = 5, label = "Cast bar height", get = function(s) return rawget(s, "cast.height") end, first = "20", last = "24", saved = 24,
        other = function() return { ["cast.height"] = 31 } end, kept = 31 },
}

T.test("gesture store: the last value typed is saved when the store went live mid-typing", function()
    for _, row in ipairs(ROWS) do
        local _, ns = stub.LoadPlugin({ module = true })
        stub.EnterCombat()
        ns.Daylight.SetOwn("player.enabled", true)
        open(ns, "player", row.tab)
        local c = find(ns, row.label)
        c.field:SetFocus()
        typed(c, row.first)
        T.isnil(ns.Layout.Peek("player"), row.label .. ": typed into the detached copy")
        stub.LeaveCombat()
        T.truthy(ns.Layout.Peek("player"), row.label .. ": the end of combat made the store")
        typed(c, row.last)
        c.field:GetScript("OnEnterPressed")(c.field)
        T.near(row.get(ns.Layout.Peek("player")), row.saved, 1e-9, row.label)
    end
end)

T.test("gesture store: the last value typed is saved when the new store is not filled yet", function()
    for _, row in ipairs(ROWS) do
        local _, ns = stub.LoadPlugin({ module = true })
        open(ns, "player", row.tab)
        local c = find(ns, row.label)
        c.field:SetFocus()
        typed(c, row.first)
        T.isnil(ns.Layout.Peek("player"), row.label .. ": no store")
        ns.Layout.Store("player")
        typed(c, row.last)
        c.field:GetScript("OnEnterPressed")(c.field)
        T.near(row.get(ns.Layout.Peek("player")), row.saved, 1e-9, row.label)
    end
end)

T.test("gesture store: a value typed before a profile switch never reaches the new profile", function()
    for _, row in ipairs(ROWS) do
        for _, key in ipairs({ "OnEscapePressed", "OnEnterPressed" }) do
            local _, ns = stub.LoadPlugin({ module = true })
            open(ns, "player", row.tab)
            local c = find(ns, row.label)
            local old, start = ns.mod.db, c.o.get()
            T.isnil(ns.Layout.Peek("player"), "no store")
            c.field:SetFocus()
            typed(c, row.first)
            local new = {}
            for k, v in pairs(old) do new[k] = v end
            new.instances = { player = row.other() }
            ns.mod.db = new
            c.field:GetScript(key)(c.field)
            T.near(row.get(new.instances.player), row.kept, 1e-9, row.label .. " " .. key)
            ns.mod.db = old
            T.isnil(ns.Layout.Peek("player"), "the old profile has none either")
            T.eq(c.o.get(), start, row.label .. " " .. key .. ": the old profile reads as before")
        end
    end
end)

T.test("gesture store: Raid's first value abandoned on a fresh profile leaves no instances table", function()
    local _, ns = stub.LoadPlugin({ module = true })
    open(ns, "raid", 1)
    local c = find(ns, "Width")

    -- Opening the page saved which page is open; without that the profile has no table.
    ns.mod.db.instances = nil
    typeThenEscape(c, "90")
    T.isnil(rawget(ns.mod.db, "instances"))
    T.isnil(ns.mod.db.raidSizes)
end)

-- The Player's page tab with label's control typed in once, in a fight, then the end of the fight,
-- which makes the store.
local function wentLive(tab, label, first)
    local _, ns = stub.LoadPlugin({ module = true })
    stub.EnterCombat()
    ns.Daylight.SetOwn("player.enabled", true)
    open(ns, "player", tab)
    local c = find(ns, label)
    local start = c.o.get()
    c.field:SetFocus()
    typed(c, first)
    T.isnil(ns.Layout.Peek("player"), label .. ": typed into the detached copy")
    stub.LeaveCombat()
    T.truthy(ns.Layout.Peek("player"), label .. ": the end of combat made the store")
    return ns, c, start
end

T.test("gesture store: Enter alone saves what was typed before the store went live", function()
    for _, row in ipairs(ROWS) do
        local ns, c = wentLive(row.tab, row.label, row.last)
        c.field:GetScript("OnEnterPressed")(c.field)
        T.near(row.get(ns.Layout.Peek("player")), row.saved, 1e-9, row.label)
        T.near(c.o.get(), tonumber(row.last), 1e-9, row.label .. ": shown")
    end
end)

-- The keys saved in t, in order.
local function keys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = tostring(k) end
    table.sort(out)
    return table.concat(out, " ")
end

T.test("gesture store: the first value typed again after the store went live saves nothing", function()
    for _, row in ipairs({ { 4, "Opacity", "50" }, { 3, "Health background color", "#112233" } }) do
        local ns, c, start = wentLive(unpack(row))
        local first = type(start) == "table" and ns.Style.ToHex(start) or tostring(start)
        local s = ns.Layout.Peek("player")
        local was = keys(s)
        typed(c, first)
        c.field:GetScript("OnEnterPressed")(c.field)
        T.eq(keys(s), was, row[2])
        T.deq(c.o.get(), start, row[2] .. ": shown")
    end
end)

T.test("gesture store: a value typed that the live store already holds replaces the one typed before", function()
    for _, row in ipairs(ROWS) do
        local ns, c = wentLive(row.tab, row.label, row.first)
        local s = ns.Layout.Peek("player")
        if row.label == "Opacity" then s.fade.opacity = row.saved else s["cast.height"] = row.saved end
        typed(c, row.last)
        c.field:GetScript("OnEnterPressed")(c.field)
        T.near(row.get(s), row.saved, 1e-9, row.label)
    end
end)

T.test("gesture store: a color typed before the store went live is saved by Enter alone", function()
    local ns, c = wentLive(3, "Health background color", "#112233")
    c.field:GetScript("OnEnterPressed")(c.field)
    T.eq(ns.Style.ToHex(c.o.get()), "#112233")
end)

T.test("gesture store: a color picked before the store went live is saved when the picker closes", function()
    local _, ns = stub.LoadPlugin({ module = true })
    stub.EnterCombat()
    ns.Daylight.SetOwn("player.enabled", true)
    open(ns, "player", 3)
    local c = find(ns, "Health background color")
    local pick, close
    ns.Daylight.OpenColorPicker = function(_, onChange, onClose)
        pick, close = onChange, onClose
        return true
    end
    c.hit:GetScript("OnClick")(c.hit)
    pick({ 0.11, 0.42, 0.33 })
    T.isnil(ns.Layout.Peek("player"), "picked into the detached copy")
    stub.LeaveCombat()
    close()
    T.near(c.o.get()[2], 0.42, 1e-6)
end)
