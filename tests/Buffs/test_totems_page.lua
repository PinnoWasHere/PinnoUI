local stub = require("stub")
local L = require("totems_parity")

-- The Totems page (PenUltimateUI/Settings/WorkspaceTotems.lua; docs/tasks/totems-preview.yaml): Daylight UI's own settings for its timers edited
-- in place, their place through its mover, and the preview apart from the game's timers. That the preview draws what the live timers
-- draw is test_parity_totems.lua's.

local MOVER = "actionbars.totemtimers"

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function entry(w, label)
    for _, e in ipairs(w:controls()) do if e.label == label then return e.c end end
    error("no control " .. label, 2)
end

local function heading(w, i)
    for _, row in ipairs(w.ns.Workspace.Window().page.rows) do
        if row.section then
            i = i - 1
            if i == 0 then return row.section end
        end
    end
end

local function action(w, label)
    for _, row in ipairs(w.ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.text and c.text:GetText() == label then return c end end
    end
end

local function whole(t)
    if type(t) ~= "table" then return tostring(t) end
    local keys, out = {}, {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. whole(t[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- Types text into the number box of the control named label, then sends it key.
local function typing(w, label, text, key)
    w.ns.Workspace.Escape = function() end
    local c = entry(w, label)
    if not c.typing then c.field:SetFocus() end
    c.field:SetText(text)
    c.field:GetScript("OnTextChanged")(c.field, true)
    if key then c.field:GetScript(key)(c.field) end
    stub.RunTimers()
end

-- Gives f the center its anchor puts it at, which the fake game does not work out: home (from the screen's center) while it is not
-- anchored there.
local function placed(f, home)
    function f:GetCenter()
        local r = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local point, _, _, x, y = self:GetPoint(1)
        if point ~= "CENTER" then x, y = home[1] / r, home[2] / r end
        return UIParent:GetWidth() / 2 / r + x, UIParent:GetHeight() / 2 / r + y
    end
    return f
end

local function at(w, x, y, what)
    local px, py = w.ns.Daylight.Mover.Position(MOVER)
    T.near(px, x, 1, what .. ": X")
    T.near(py, y, 1, what .. ": Y")
end

T.test("totems page: with Daylight UI's timers off the page says so beside the switch, dims the preview and still draws it", function()
    local w = L.load()
    w:open("totems", "Timers")
    local win, NOTE = w.ns.Workspace.Window(), w.ns.WorkspacePreview.NOTE
    T.eq(heading(w, 1).heading:GetText(), "What shows")
    T.eq(win.specimen:GetAlpha(), 1)
    local switch = entry(w, "Show totem timers")
    switch.o.set(false)
    stub.RunTimers()
    T.eq(w.DUI:Get("ActionBars", "totemTimers"), false, "Daylight UI's own setting")
    local card = heading(w, 1)
    T.eq(card.heading:GetText(), "What shows")
    T.eq(card.note.o.text, "Daylight UI's totem timers are off, so no totem shows one.")
    T.truthy(card.note.frame:IsShown(), "the line is in sight")
    T.eq(win.inputs.note:GetText(), NOTE.totemsOff)
    T.eq(win.specimen:GetAlpha(), w.ns.Workspace.OFF.alpha, "dimmed")
    T.truthy(w.ns.WorkspaceTotemsPreview.Row().houses[w.ns.WorkspaceTotemsPreview.Row().timers[1]].host:IsVisible(), "drawn")
    T.truthy(entry(w, "Size").o.disabled() and entry(w, "Timers X").o.disabled(), "what it needs rests")
    T.eq(entry(w, "Size").o.reason(), "Daylight UI's totem timers are off.")
    switch.o.set(true)
    stub.RunTimers()
    T.falsy(card.note.frame:IsShown(), "on again, the line goes")
    T.eq(win.specimen:GetAlpha(), 1)
    clean()
end)

T.test("totems page: every row of Daylight UI's shows and saves whichever bar is picked in its own window, and leaves the pick", function()
    local w = L.load()
    local O = w.DUI.Options
    local item = O.FindRow("ActionBars", "totemTimersSize").item
    local hides = item.hidden
    T.truthy(hides(function() end), "fixture: Daylight UI has another bar picked, so its row is hidden there")
    local rows = {
        Timers = { ["Show totem timers"] = "totemTimers", Size = "totemTimersSize", Spacing = "totemTimersGap", ["Color by element"] = "totemTimersElements",
            ["Show the sweep"] = "totemTimersSwipe", ["Show time left"] = "totemTimersShowTime", ["Time left position"] = "totemTimersTimePos",
            ["Time left text size"] = "totemTimersTimeSize", ["Button font"] = "media.font" },
        Fade = { Opacity = "totemTimersFade.opacity", Visible = "totemTimersFade.mode", ["Faded opacity"] = "totemTimersFade.alpha",
            ["Show on mouseover"] = "totemTimersFade.mouseover", ["Show with a target"] = "totemTimersFade.target",
            ["Only enemies"] = "totemTimersFade.targetEnemy", Delay = "totemTimersFade.delay" },
    }

    if w.DUI.IS_RETAIL then rows.Timers["Color by element"] = nil end      -- a summon has no element there

    -- Every setting Daylight UI has for its timers, so a new one is missed here.

    local held = {}
    for _, tab in pairs(rows) do for _, path in pairs(tab) do held[path] = true end end
    for _, row in ipairs(w.ns.API.SettingRows("ActionBars")) do
        if row.path:find("^totemTimers") and not (w.DUI.IS_RETAIL and row.path == "totemTimersElements") then T.truthy(held[row.path], row.path .. " is on the page") end
    end
    for tab, list in pairs(rows) do
        w:open("totems", tab)
        for label, path in pairs(list) do
            local o = entry(w, label).o
            T.falsy(o.hidden(), label .. " shows")
            T.truthy(o.reset, label .. " has its reset mark")
        end
    end
    w:open("totems", "Timers")
    local size = entry(w, "Size").o
    local drawn = 0
    local refresh = w.ns.API.RefreshOptions
    w.ns.API.RefreshOptions = function() drawn = drawn + 1 end
    size.set(150)
    w.ns.API.RefreshOptions = refresh
    T.eq(drawn, 1, "Daylight UI's own window, if open, is drawn again with its row as it was")
    stub.RunTimers()
    T.eq(w.DUI:Get("ActionBars", "totemTimersSize"), 150)
    T.near(_G.TotemFrame:GetScale(), 1.5, 1e-6, "the live timers")
    T.near(w.ns.WorkspaceTotemsPreview.Row().holder:GetScale(), 1.5, 1e-6, "and the preview's")
    T.falsy(size.reset.isDefault())
    size.reset.run()
    stub.RunTimers()
    T.eq(w.DUI:Get("ActionBars", "totemTimersSize"), 100, "reset")
    T.eq(item.hidden, hides, "Daylight UI's row is as it was")
    typing(w, "Size", "180")
    T.eq(w.DUI:Get("ActionBars", "totemTimersSize"), 180, "live while typed")
    typing(w, "Size", "180", "OnEscapePressed")
    T.eq(w.DUI:Get("ActionBars", "totemTimersSize"), 100, "Escape")
    clean()
end)

T.test("totems page: opening each section saves nothing", function()
    local w = L.load()
    w.ns.Workspace.Open("general")
    stub.RunTimers()
    local function saved() return whole(w.DUI.DB.Positions()) .. whole(w.DUI:GetModule("ActionBars").db) .. whole(w.ns.mod.db.totems) end
    local was = saved()
    for _, tab in ipairs({ "Timers", "Look", "Animation", "Fade" }) do
        w:open("totems", tab)
        T.eq(saved(), was, tab)
    end
    clean()
end)

T.test("totems page: X and Y move the timers live, their group once entered, and Escape and Reset put them back", function()
    local w = L.load()
    local M, pos, tf = w.DUI.Movers, w.DUI.DB.Positions(), placed(_G.TotemFrame, { 200, -150 })
    local mate = placed(CreateFrame("Frame", nil, UIParent), { 0, 0 })
    mate:SetSize(100, 40)
    M.Register(mate, "demo", "Demo", { "CENTER", nil, "CENTER", 50, 60 })
    M.ToggleInGroup(MOVER, "demo")
    w:open("totems", "Timers")
    w.DUI:Set("ActionBars", "totemTimersSize", 150)
    stub.RunTimers()
    at(w, 200, -150, "home, above the player frame")

    typing(w, "Timers X", "30")
    at(w, 30, -150, "while typed")
    T.eq(pos[MOVER], nil, "nothing is saved yet")
    typing(w, "Timers X", "30", "OnEscapePressed")
    at(w, 200, -150, "Escape")
    T.eq(pos[MOVER], nil)

    typing(w, "Timers X", "30", "OnEnterPressed")
    typing(w, "Timers Y", "-40", "OnEnterPressed")
    at(w, 30, -40, "entered")
    T.near(pos[MOVER][1], 30, 1)
    T.near(pos[MOVER][2], -40, 1)
    T.near(pos.demo[1], 50 - 170, 1.5, "the group came along")
    T.near(pos.demo[2], 60 + 110, 1.5)
    typing(w, "Timers Y", "90", "OnEscapePressed")
    at(w, 30, -40, "Escape goes back to the saved spot")

    -- What unlock mode leaves behind: a handle that stands where the timers were.

    SlashCmdList.PENULTIMATEUI("unlock")
    M.Lock()
    stub.RunTimers()
    placed(M.Handle(MOVER), { -300, 300 })
    typing(w, "Timers X", "60", "OnEnterPressed")
    at(w, 60, -40, "after unlock mode")

    action(w, "Reset position").o.run()
    stub.RunTimers()
    T.eq(pos[MOVER], nil)
    at(w, 200, -150, "Reset")

    M.SetLocked(MOVER, true)
    T.truthy(entry(w, "Timers X").o.disabled(), "locked in unlock mode")
    M.SetLocked(MOVER, false)
    T.falsy(entry(w, "Timers X").o.disabled())
    clean()
end)

T.test("totems page: a place typed as a fight starts is taken when it ends; the timers are not touched in it", function()
    local w = L.load()
    local pos, tf = w.DUI.DB.Positions(), placed(_G.TotemFrame, { 200, -150 })
    function tf:IsProtected() return true end
    w:open("totems", "Timers")
    typing(w, "Timers X", "30")
    stub.EnterCombat()
    local calls, set = 0, tf.SetPoint
    function tf:SetPoint(...)
        calls = calls + 1
        return set(self, ...)
    end
    typing(w, "Timers X", "45")
    entry(w, "Timers X").o.set(45)
    typing(w, "Timers X", "45", "OnEnterPressed")
    T.eq(calls, 0, "no move in the fight")
    T.truthy(entry(w, "Timers X").o.disabled(), "and X rests")
    stub.LeaveCombat()
    stub.RunTimers()
    T.near(pos[MOVER][1], 45, 1)
    clean()
end)

T.test("totems page: while the timers fade with a group, the Fade card says so and opens the page of the group", function()
    local w = L.load()
    w:open("totems", "Fade")
    T.eq(heading(w, 1).heading:GetText(), "Fade")
    T.truthy(action(w, "Open Global appearance, Fading").o.hidden())
    w.DUI:Set("general", "fadeGroups", { { id = 1, name = "Bars", members = { ["ActionBars:totemTimersFade"] = true },
        fade = { mode = "never", alpha = 0, delay = 0, mouseover = false, opacity = 1 } } })
    stub.RunTimers()
    T.eq(heading(w, 1).note.o.text, "The timers fade with the group Bars, which is set on Global appearance, Fading.")
    T.truthy(entry(w, "Opacity").o.hidden(), "Daylight UI hides the timers' own rows")
    local open = action(w, "Open Global appearance, Fading")
    T.falsy(open.o.hidden())
    open.o.run()
    local win = w.ns.Workspace.Window()
    T.eq(win.shown, "general")
    T.eq(w.ns.Workspace.TabLabels("general")[win.tab], "Fading")
    clean()
end)

T.test("totems page: the preview touches no timer of the game's, on any class, with PenUltimate UI's timers on or off", function()
    for _, o in ipairs({ { class = "MAGE" }, { class = "MAGE", on = false }, { on = false } }) do
        local w = L.load(o)
        local tf, seen = _G.TotemFrame, 0
        local kids, houses = #{ tf:GetChildren() }, 0
        for _ in pairs(w.ns.Totems.Houses()) do houses = houses + 1 end
        T.eq(houses, o.on == false and 0 or 4, "fixture")
        w:open("totems", "Look")
        local row = w.ns.WorkspaceTotemsPreview.Row()
        for i, btn in ipairs(row.timers) do
            T.truthy(row.houses[btn].host:IsVisible(), "timer " .. i .. " drawn")
            T.eq(w.ns.Totems.Houses()[btn], nil, "and not among the live ones")
            seen = seen + 1
        end
        T.eq(seen, 4)
        T.eq(#{ tf:GetChildren() }, kids, "nothing on the game's frame")
        w.ns.Daylight.SetOwn("totems.enabled", o.on == false)
        stub.RunTimers()
        w.ns.Daylight.SetOwn("totems.enabled", false)
        stub.RunTimers()
        T.truthy(row.houses[row.timers[1]].host:IsShown(), "the switch does not take the sample's housing")
        clean()
    end
end)

T.test("totems page: the preview shows a totem of each element in the order the game shows a shaman's", function()
    local w = L.load()
    w:open("totems", "Timers")
    local out = {}
    for _, btn in ipairs(w.ns.WorkspaceTotemsPreview.Row().timers) do out[#out + 1] = w.ns.Style.TOTEMS.elements[btn.slot].key end
    T.eq(table.concat(out, " "), "earth fire water air")
end)

T.test("totems page: X, Y and Reset say why they rest: a fight, a lock in unlock mode, or a place not known yet", function()
    local w = L.load()
    local M, tf = w.DUI.Movers, placed(_G.TotemFrame, { 200, -150 })
    w:open("totems", "Timers")
    local function rests(why)
        for _, c in ipairs({ entry(w, "Timers X"), entry(w, "Timers Y"), action(w, "Reset position") }) do
            T.eq(c.o.disabled(), why ~= nil, tostring(why))
            T.eq(c.o.reason(), why)
        end
    end
    rests(nil)
    stub.EnterCombat()
    rests("It cannot be moved in a fight.")
    stub.LeaveCombat()
    M.SetLocked(MOVER, true)
    rests("Locked in unlock mode.")
    M.SetLocked(MOVER, false)
    function tf:GetCenter() return nil end
    rests("Its place on the screen is not known yet.")
    w.DUI:Set("ActionBars", "totemTimers", false)
    stub.RunTimers()
    rests("Daylight UI's totem timers are off.")
    clean()
end)
