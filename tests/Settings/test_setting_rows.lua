local stub = require("stub")

-- Daylight UI's options rows as Settings reads them (Daylight.SettingInfo, Daylight.IsDefault):
-- inside Daylight.KeepRows (each Settings layout and redraw) a row is read from Daylight UI once
-- and kept until KeepRows returns, a setting changes, or PinnoUI writes one; outside it every
-- read asks. The scopes in Daylight.ROW_PASS are read in one pass, which must give the same rows
-- and cost less than three single reads. A write from one of Settings' Daylight UI controls
-- redraws the page once.

local function world()
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true, login = false, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
    end })
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    return DUI, ns
end

-- Counts Daylight UI's own reads of a row, single and in a pass.
local function counted(ns)
    local n = { info = 0, rows = 0, default = 0 }
    for name, key in pairs({ SettingInfo = "info", SettingRows = "rows", IsDefault = "default" }) do
        local f = ns.API[name]
        ns.API[name] = function(...)
            n[key] = n[key] + 1
            return f(...)
        end
    end
    return n
end

local function instructions(f)
    local compiler = rawget(_G, "jit")
    if compiler then compiler.off(); compiler.flush() end
    local count = 0
    debug.sethook(function() count = count + 1 end, "", 10)
    local ok, err = pcall(f)
    debug.sethook()
    if compiler then compiler.on() end
    assert(ok, err)
    return count * 10
end

T.test("setting rows: kept inside KeepRows until a change or a write, read each time outside", function()
    local DUI, ns = world()
    local D = ns.Daylight
    local n = counted(ns)
    local scope, path = "UnitFrames", "player.enabled"
    local first = D.SettingInfo(scope, path)
    T.truthy(first, "the row reads")
    D.SettingInfo(scope, path)
    D.IsDefault(scope, path)
    D.IsDefault(scope, path)
    T.eq(n.info, 2, "outside: each read asks")
    T.eq(n.default, 2)

    n.info, n.default = 0, 0
    D.KeepRows(function()
        T.eq(D.SettingInfo(scope, path), D.SettingInfo(scope, path), "kept")
        T.eq(D.IsDefault(scope, path), D.IsDefault(scope, path))
        D.KeepRows(function() D.SettingInfo(scope, path) end)
        T.eq(n.info, 1, "one single read, a nested pass included")
        T.eq(n.default, 1, "one default read")

        -- Daylight UI's own change (SettingChanged) and PinnoUI's write are read at once.

        DUI:Set(scope, path, not first.value)
        T.eq(D.SettingInfo(scope, path).value, not first.value, "the change shows")
        T.eq(D.IsDefault(scope, path), false)
        T.eq(n.info, 2)
        D.ResetSetting(scope, path)
        T.eq(D.SettingInfo(scope, path).value, first.value, "a reset shows")
        T.eq(n.info, 3)
        T.isnil(D.SettingInfo(scope, "no.such.row"), "no row reads nil")
        T.isnil(D.SettingInfo(scope, "no.such.row"))
        T.eq(n.info, 4, "a missing row is kept too")
    end)
    D.SettingInfo(scope, path)
    T.eq(n.info, 5, "the pass over, reads ask again")

    -- A pass that raised is closed by the next frame.

    pcall(D.KeepRows, function() D.SettingInfo(scope, path); error("boom") end)
    stub.Advance(1 / 60)
    n.info = 0
    D.SettingInfo(scope, path)
    D.SettingInfo(scope, path)
    T.eq(n.info, 2, "closed: each read asks again")
end)

T.test("setting rows: a row of Daylight UI's pages is read once inside KeepRows too, and a change shows at once", function()
    local DUI, ns = world()
    local D = ns.Daylight
    local row
    for _, card in ipairs(D.Rows.Cards("InfoPanel.panel")) do
        for _, r in ipairs(card.rows) do
            local info = D.Rows.Read(r)
            if not row and info and info.type == "toggle" and not info.hidden and not info.disabled then row = r end
        end
    end
    T.truthy(row, "a switch on the page")
    local get, reads = DUI.Options.Get, 0
    DUI.Options.Get = function(...) reads = reads + 1; return get(...) end
    D.Rows.Read(row)
    local one = reads
    D.Rows.Read(row)
    T.eq(reads, 2 * one, "outside: each read asks")
    reads = 0
    D.KeepRows(function()
        local was = D.Rows.Read(row).value
        D.Rows.Read(row)
        T.eq(reads, one, "kept")
        T.truthy(D.Rows.Set(row, not was), "the change takes")
        T.eq(D.Rows.Read(row).value, not was, "and shows")
    end)
    DUI.Options.Get = get
end)

T.test("setting rows: the two ends of a gradient leave the row they share as it is", function()
    local _, ns = world()
    local pair = { lo = { 1, 0, 0 }, hi = { 0, 1, 0 } }
    local shared = { type = "gradient", label = "Bar", value = pair }
    ns.Daylight.Rows.Read = function() return shared end
    local parent = CreateFrame("Frame", nil, UIParent)
    local lo = ns.Workspace.GradientEnd({}, "lo", "Dark end")(parent)
    local hi = ns.Workspace.GradientEnd({}, "hi", "Light end")(parent)
    T.deq(lo.o.get(), { 1, 0, 0 })
    T.deq(hi.o.get(), { 0, 1, 0 })
    T.eq(shared.value, pair)
    T.eq(shared.type, "gradient")
end)

T.test("setting rows: a pass scope's rows are its single reads, and one pass costs about three at most", function()
    local _, ns = world()
    local API = ns.API
    for scope in pairs(ns.Daylight.ROW_PASS) do
        local list = API.SettingRows(scope)
        T.truthy(#list > 0, scope .. ": rows to read")
        for _, row in ipairs(list) do
            local one = API.SettingInfo(scope, row.path)
            T.truthy(one, scope .. " " .. row.path .. ": a single read finds it")

            -- order counts within the list read, so a pass and a single read may differ there.

            local a, b = {}, {}
            for k, v in pairs(row) do if k ~= "order" then a[k] = v end end
            for k, v in pairs(one) do if k ~= "order" then b[k] = v end end
            T.deq(a, b, scope .. " " .. row.path)
        end
        local pass = instructions(function() API.SettingRows(scope) end)
        local single = instructions(function() API.SettingInfo(scope, list[1].path) end)
        T.truthy(pass < 3.1 * single, ("%s: one pass %d instructions against %d for one row"):format(scope, pass, single))
    end
end)

T.test("setting rows: a pass scope is read in one pass inside KeepRows, the rest one row at a time", function()
    local _, ns = world()
    local D = ns.Daylight
    local n = counted(ns)
    local list = ns.API.SettingRows("Chat")
    n.rows = 0
    D.KeepRows(function()
        for _, row in ipairs(list) do T.deq(D.SettingInfo("Chat", row.path), row) end
        T.eq(n.rows, 1, "one pass")
        T.eq(n.info, 0, "no single read")
        T.isnil(D.SettingInfo("Chat", "no.such.row"))
        T.eq(n.info, 1, "a path the pass lacks reads alone")
    end)
    D.SettingInfo("Chat", list[1].path)
    T.eq(n.rows, 1, "outside: no pass")
    T.eq(n.info, 2, "outside: a single read")
end)

T.test("setting rows: a Daylight UI slider in Settings writes and redraws the page once a change", function()
    local DUI, ns = world()
    local W = ns.Workspace
    W.Open("chat")
    local found
    for tab = 1, #W.TabLabels("chat") do
        W.SelectTab(tab)
        for _, row in ipairs(W.Window().page.rows or {}) do
            for _, c in ipairs(type(row) == "table" and row.controls or {}) do
                if type(c) == "table" and c.kind == "slider" and c.label and T.label(c) == "Line spacing" then
                    found = c
                end
            end
        end
        if found then break end
    end
    T.truthy(found, "the chat page's Line spacing")
    local o = found.o
    T.falsy(o.disabled and o.disabled(), "it takes input")
    local refresh, redraws = W.Refresh, 0
    W.Refresh = function(...) redraws = redraws + 1; return refresh(...) end
    local v0 = o.get()
    local v = v0 + o.step == v0 and v0 or (v0 + o.step <= o.max and v0 + o.step or v0 - o.step)
    o.set(v)
    W.Refresh = refresh
    T.eq(redraws, 1, "one redraw")
    T.eq(DUI:Get("Chat", "lineSpacing"), v, "Daylight UI holds it")
    T.eq(o.get(), v, "the control reads it in the same frame")
    W.Close()
end)
