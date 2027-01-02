local stub = require("stub")
local W = require("meter_world")
require("former_look").Use()
local load, wrote, ROWS, rowsOf = W.load, W.wrote, W.ROWS, W.rowsOf
local withBreakdownData, windowLeft, hoverRow = W.withBreakdownData, W.windowLeft, W.hoverRow
local withDetailsData, clickRow = W.withDetailsData, W.clickRow
local look009 = W.look009

-- The meter windows (PenUltimateUI/Meter/Meter.lua) on the shared layout (PenUltimateUI/Look/Layout.lua): one
-- instance per Daylight UI meter window, sizes copied once, content sizes and local scale,
-- the resize grip, Daylight UI's functional settings read live, holding and giving back.

-- == Instances and the first copy ==

T.test("meter: first use copies Daylight UI's window once, in px, and holds it off", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    T.truthy(inst and inst.p.frame:IsShown(), "the window is up")
    local k = ns.Layout.PxPerUnit()
    local st = inst.store
    T.eq(st.inherited, true)
    T.isnil(rawget(st, "rowHeight"), "row height is curated, not copied (product 7.2)")
    T.isnil(rawget(st, "rowGap"))
    T.eq(st.rowHeight, ns.Meter.ROW_STYLES.chromatic.rowHeight, "the Full Chromatic row height")
    T.isnil(rawget(st, "textSize"), "text sizes are curated, not copied (product 7.2)")
    T.eq(st.textSize, 12, "name 12")
    T.eq(st.valueSize, 12, "value 12")
    T.eq(st.w, math.floor(318 * k + 0.5) + 2 * ns.Meter.DEFAULTS.pad)
    T.truthy(st.home and st.home.x == 300 and st.home.y == -200, "home is where Daylight UI's window stood")
    T.eq(fx.settings["meter.enabled"], false, "Daylight UI's window is held off")
    T.truthy(ns.DUI.APIReport.StoodIn("meter:main"), "by Daylight UI's stand-in for that window")
    T.falsy(ns.DUI.APIReport.StoodIn("meter"), "never every meter and summary window")
    T.isnil(st.meterPrior, "PenUltimate UI saves no hold of its own")

    -- Later changes in Daylight UI's sizes are not copied again.
    fx.settings["meter.width"] = 500
    ns.Meter.Apply()
    T.eq(ns.Meter.Instance("main").store.w, math.floor(318 * k + 0.5) + 2 * ns.Meter.DEFAULTS.pad)
    UIParent.__center = fx.uiCenter
end)

-- == Holds saved by earlier builds ==

T.test("meter: a hold an earlier build saved is written back, cleared once it reads back, then stood in", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } },
        settings = { ["meter.enabled"] = false, ["meters.windows.w1.enabled"] = false } })
    ns.mod.db.instances = { meter_main = { meterPrior = true, inherited = true }, ["meter.w1"] = { meterPrior = false, inherited = true } }
    ns.Meter.Apply()
    T.truthy(wrote(fx, "InfoPanel:meter.enabled=true"), "the player's value first")
    T.isnil(ns.mod.db.instances.meter_main.meterPrior, "cleared after it read back")
    T.isnil(ns.mod.db.instances.meter_w1.meterPrior, "the older key moved over and cleared")
    T.isnil(ns.mod.db.instances["meter.w1"])
    T.truthy(ns.Meter.Panel("main").frame:IsShown(), "then PenUltimate UI stands in")
    T.eq(fx.settings["meter.enabled"], false)
    T.isnil(ns.Meter.Instance("w1"), "a window the player had off stays theirs")
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    T.eq(fx.settings["meter.enabled"], true, "off gives back the player's value")
    T.eq(fx.settings["meters.windows.w1.enabled"], false)
    local n = #fx.writes
    ns.Meter.Apply()
    T.eq(#fx.writes, n, "run again, nothing to do")
end)

T.test("meter: a saved hold stays, reported, while the info panel is off or the write does not take", function()
    local ns, fx = load({ rows = ROWS, settings = { ["meter.enabled"] = false }, stuck = { ["meter.enabled"] = true } })
    ns.mod.db.instances = { meter_main = { meterPrior = true, inherited = true } }
    ns.Meter.Apply()
    local st = ns.mod.db.instances.meter_main
    T.eq(st.meterPrior, true, "kept")
    T.eq(st.priorReport and st.priorReport.reason, "write-failed")
    T.falsy(ns.DUI.APIReport.StoodIn("meter:main"), "nothing held for that window")
    T.falsy(ns.Meter.Panel("main") and ns.Meter.Panel("main").frame:IsShown())
    fx.settings["meter.enabled"] = nil
    ns.Meter.Apply()
    T.eq(st.meterPrior, true)
    T.eq(st.priorReport.reason, "infopanel-off")
end)

T.test("meter: the first build's hold for main and a later false one keep the first build's", function()
    local ns, fx = load({ rows = ROWS, settings = { ["meter.enabled"] = false } })
    ns.mod.db.meter.meterPrior = true
    ns.mod.db.instances = { meter_main = { meterPrior = false, inherited = true } }
    ns.Meter.Apply()
    T.isnil(ns.mod.db.meter.meterPrior)
    T.isnil(ns.mod.db.instances.meter_main.meterPrior)
    T.truthy(ns.Meter.Panel("main").frame:IsShown(), "the player had it on")
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    T.eq(fx.settings["meter.enabled"], true, "and gets it back on")
end)

T.test("meter: an ambiguous pair of holds for main is kept and reported, and nothing is held", function()
    local ns, fx = load({ rows = ROWS, settings = { ["meter.enabled"] = false } })
    ns.mod.db.meter.meterPrior = false
    ns.mod.db.instances = { meter_main = { meterPrior = true, inherited = true } }
    ns.Meter.Apply()
    ns.Meter.Apply()
    local st = ns.mod.db.instances.meter_main
    T.eq(ns.mod.db.meter.meterPrior, false, "both kept")
    T.eq(st.meterPrior, true)
    T.truthy(st.priorReport and st.priorReport.reason == "ambiguous" and st.priorReport.first == false
        and st.priorReport.later == true, "reported with both values")
    T.eq(#fx.writes, 0, "no guess written")
    T.falsy(ns.DUI.APIReport.StoodIn("meter:main"))
end)

T.test("meter: a saved hold in another profile is not touched", function()
    local ns, fx = load({ rows = ROWS })
    local root = ns.DUI.DB.Root()
    local other = { modules = { PenUltimateUI = { instances = { meter_main = { meterPrior = false } } } } }
    root.profileData = root.profileData or {}
    root.profileData.Other = other
    ns.Meter.Apply()
    T.eq(other.modules.PenUltimateUI.instances.meter_main.meterPrior, false, "left for when that profile is used")
    T.eq(fx.settings["meter.enabled"], false, "the active profile's window is stood in, not rewritten")
end)

-- == Standing in ==

T.test("meter: a stand-in that does not switch Daylight UI's window off shows no PenUltimate UI window", function()
    local ns, fx = load({ rows = ROWS, stuck = { ["meter.enabled"] = true } })
    ns.Meter.Apply()
    T.falsy(ns.Meter.Panel("main") and ns.Meter.Panel("main").frame:IsShown(), "no duplicate")
    T.falsy(ns.DUI.APIReport.StoodIn("meter:main"), "given back")
    T.eq(fx.settings["meter.enabled"], true)
end)

T.test("meter: another plugin holding the window's switch first leaves PenUltimate UI's hidden and Daylight UI's as it was", function()
    local ns, fx = load({ rows = ROWS })
    local other = ns.API.For("OtherPlugin")
    local h = other.Override("InfoPanel", "meter.enabled", false)
    T.truthy(h, "the other plugin holds it")
    ns.Meter.Apply()
    T.falsy(ns.Meter.Panel("main") and ns.Meter.Panel("main").frame:IsShown())
    T.falsy(ns.DUI.APIReport.StoodIn("meter:main"))
    T.eq(fx.writes[#fx.writes], "InfoPanel:meter.enabled=false", "PenUltimate UI wrote nothing")
    ns.API.Off(h)
    T.eq(fx.writes[2], "InfoPanel:meter.enabled=true", "the other plugin's release gives the player's value")
    T.truthy(ns.Meter.Panel("main").frame:IsShown(), "the window is on in Daylight UI now: PenUltimate UI stands in")
end)

T.test("meter: a window the player switches on that PenUltimate UI never held is taken, whichever listener runs first", function()
    for _, threatFirst in ipairs({ false, true }) do
        local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } },
            settings = { ["meters.windows.w1.enabled"] = false, ["threat.enabled"] = true } })
        if threatFirst then ns.Daylight.Take("threat") end
        ns.Meter.Apply()
        T.isnil(ns.Meter.Instance("w1"), "off: left alone")
        ns.DUI:Set("InfoPanel", "meters.windows.w1.enabled", true)
        T.truthy(ns.Daylight.Holds("meter:w1"), "taken and kept (threat first: " .. tostring(threatFirst) .. ")")
        T.eq(fx.settings["meters.windows.w1.enabled"], false, "Daylight UI's is off while held")
        T.truthy(ns.Meter.Panel("w1") and ns.Meter.Panel("w1").frame:IsShown(), "PenUltimate UI's shows")
    end
end)

T.test("meter: Daylight UI's window switched back on hides PenUltimate UI's until the module's next start", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    ns.DUI:Set("InfoPanel", "meter.enabled", true)
    T.falsy(p.frame:IsShown(), "PenUltimate UI's yields")
    T.falsy(ns.DUI.APIReport.StoodIn("meter:main"))
    T.eq(fx.settings["meter.enabled"], true, "the player's choice stands")
    stub.FireEvent("PLAYER_ENTERING_WORLD")
    ns.Meter.Apply()
    T.falsy(p.frame:IsShown(), "not taken again on its own")
    T.eq(fx.settings["meter.enabled"], true)
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    ns.mod.db.meter.enabled = true
    ns.Meter.Apply()
    T.truthy(p.frame:IsShown(), "the module turned off and on takes it again")
    T.eq(fx.settings["meter.enabled"], false)
end)

T.test("meter: logout puts every window's switch back", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } } })
    ns.Meter.Apply()
    T.eq(fx.settings["meter.enabled"], false)
    T.eq(fx.settings["meters.windows.w1.enabled"], false)
    stub.FireEvent("PLAYER_LOGOUT")
    T.eq(fx.settings["meter.enabled"], true)
    T.eq(fx.settings["meters.windows.w1.enabled"], true)
end)

T.test("meter: PenUltimate UI's Enabled off gives every window back at once", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" },
        { id = "w2", kind = "meter" } }, settings = { ["meters.windows.w2.enabled"] = false } })
    ns.Meter.Apply()
    ns.mod.db.enabled = false
    ns.Meter.Apply()
    T.eq(fx.settings["meter.enabled"], true)
    T.eq(fx.settings["meters.windows.w1.enabled"], true)
    T.eq(fx.settings["meters.windows.w2.enabled"], false, "one the player had off stays off")
    T.falsy(ns.DUI.APIReport.StoodIn("meter:main") or ns.DUI.APIReport.StoodIn("meter:w1"))
    T.falsy(ns.Meter.Panel("main").frame:IsShown() or ns.Meter.Panel("w1").frame:IsShown())
end)

T.test("meter: an off or removed window's mover handle is out of unlock mode", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } } })
    ns.Meter.Apply()
    local M = ns.DUI.Movers
    local main, w1 = ns.Layout.MoverKey("meter.main"), ns.Layout.MoverKey("meter.w1")
    T.truthy(M.InUse(main) and M.InUse(w1), "on: both handles")
    fx.windows = { { id = "main", kind = "meter" } }
    ns.Meter.Apply()
    T.falsy(M.InUse(w1), "removed: no handle")
    fx.windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } }
    ns.Meter.Apply()
    T.truthy(M.InUse(w1) and ns.Meter.Panel("w1").frame:IsShown(), "the same id again: its frame and handle back")
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    T.falsy(M.InUse(main) or M.InUse(w1), "off: no handles")
    ns.mod.db.meter.enabled = true
    ns.Meter.Apply()
    T.truthy(M.InUse(main), "on again")
end)

T.test("meter: each Daylight UI meter window gets its own instance and settings", function()
    local ns = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" },
        { id = "threat", kind = "threat" } } })
    ns.Meter.Apply()
    local a, b = ns.Meter.Instance("main"), ns.Meter.Instance("w1")
    T.truthy(a and b and a.p ~= b.p, "two windows")
    T.isnil(ns.Meter.Instance("threat"), "threat has its own backend")
    ns.Meter.Set("w1", "rowHeight", 30)
    T.truthy(a.store.rowHeight ~= 30, "settings stay apart")
    T.truthy(ns.mod.db.instances["meter_w1"].rowHeight == 30, "kept by window id")
end)

T.test("meter: a window the player switched off in Daylight UI is left alone", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } },
        settings = { ["meters.windows.w1.enabled"] = false } })
    ns.Meter.Apply()
    T.isnil(ns.Meter.Instance("w1"))
    T.eq(fx.settings["meters.windows.w1.enabled"], false)
end)

-- == Sizing ==

T.test("meter: more height shows more rows at the same row height; width leaves text alone", function()
    local ns = load({ rows = rowsOf(40) })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local p = inst.p
    local fit, rowH = ns.Panel.RowsThatFit(p), p.o.rowHeight
    local text = p.o.textSize
    ns.Meter.Set("main", "h", inst.store.h + 3 * (inst.store.rowHeight + inst.store.rowGap))
    T.eq(ns.Panel.RowsThatFit(p), fit + 3, "three more rows")
    T.eq(p.o.rowHeight, rowH, "rows keep their height")
    ns.Meter.Set("main", "w", inst.store.w + 200)
    T.eq(p.o.textSize, text, "text keeps its size")
end)

T.test("meter: content sizes change on their own", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local w, h = inst.p.w, inst.p.h
    ns.Meter.Set("main", "rowHeight", 12)
    ns.Meter.Set("main", "textSize", 20)
    T.eq(inst.p.o.rowHeight, 12)
    T.eq(inst.p.o.textSize, 20)
    T.eq(inst.p.w, w, "the window keeps its size")
    T.eq(inst.p.h, h)
end)

T.test("meter: local scale multiplies sizes in whole px; repeated changes come back exact", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local f = inst.p.frame
    local base = { w = inst.p.w, row = inst.p.o.rowHeight, text = inst.p.o.textSize }
    for _, s in ipairs({ 1.35, 0.7, 1.9, 1 }) do
        f:SetScale(s)
        ns.Meter.Layout(inst)
        T.eq(inst.p.w, ns.Geometry.Even(inst.store.w * s), "width at " .. s .. ", whole and even")
        T.eq(inst.p.o.rowHeight, math.floor(inst.store.rowHeight * s + 0.5), "rows at " .. s)
    end
    T.eq(inst.p.w, base.w, "back to scale 1")
    T.eq(inst.p.o.rowHeight, base.row)
    T.eq(inst.p.o.textSize, base.text)
end)

T.test("meter: the resize grip shows only in unlock mode and saves px at scale 1", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    T.falsy(inst.grip:IsShown(), "locked: no grip")
    ns.Layout.Unlocked = function() return true end
    inst.grip.Place()
    T.truthy(inst.grip:IsShown(), "unlocked: grip")
    local f = inst.p.frame
    f:SetScale(1.5)
    local unit = ns.Geometry.Px(f, 1)
    inst.grip:GetScript("OnMouseDown")(inst.grip)
    f:SetSize(600 * unit, 300 * unit)
    inst.grip:GetScript("OnMouseUp")(inst.grip)
    T.eq(inst.store.w, 400, "600 px drawn at scale 1.5 is 400 px")
    T.eq(inst.store.h, 200)
end)

T.test("meter: resets put one group back and leave the others", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    ns.Meter.Set("main", "w", 999)
    ns.Meter.Set("main", "rowHeight", 40)
    ns.Meter.ResetPart("main", "size")
    T.eq(inst.store.w, ns.Meter.DEFAULTS.w)
    T.eq(inst.store.rowHeight, 40, "content untouched")
    ns.Meter.ResetPart("main", "content")
    T.eq(inst.store.rowHeight, ns.Meter.DEFAULTS.rowHeight)
end)

-- == Rows ==

T.test("meter: a secret rate under a thousand is a whole number, short or full", function()
    local ns = load({ rows = ROWS })
    local st = { numbers = "short" }
    T.eq(stub.Plain(ns.Meter.Number(st, stub.Secret(365.73684210526))), "365", "the client rounds it: no arithmetic here")
    T.eq(stub.Plain(ns.Meter.Number(st, stub.Secret(0.4))), "0", "below one is whole too")
    T.eq(stub.Plain(ns.Meter.Number(st, stub.Secret(12600))), "12.6K")
    T.eq(ns.Meter.Number(st, 365.73684210526), "366", "a plain rate is rounded here")
    local full = stub.Plain(ns.Meter.Number({ numbers = "full" }, stub.Secret(365.73684210526)))
    T.falsy(tostring(full):find(".", 1, true), "full numbers are whole: " .. tostring(full))
end)

T.test("meter: rows show what PenUltimate UI's settings pick, never Daylight UI's", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    T.eq(p.rows[1].name:GetText(), "1. Pinno-Silvermoon", "PenUltimate UI default: rank on")
    local function short(n) return AbbreviateNumbers(n, { breakpointData = ns.Meter.NUMBER_TIERS }) end
    T.eq(p.rows[1].value:GetText(), ("%s (%s)"):format(short(1420000), "55%"), "PenUltimate UI default: total and share")
    T.eq(short(1420000), "1.4M", "one decimal above a thousand, as the setting's label says")
    fx.settings["meter.rank"] = false
    fx.settings["meter.showShare"] = true
    ns.Meter.Refresh()
    T.eq(p.rows[1].name:GetText(), "1. Pinno-Silvermoon", "Daylight UI's settings do not drive it")
    ns.Meter.Set("main", "rank", false)
    ns.Meter.Set("main", "showRate", true)
    ns.Meter.Set("main", "showShare", true)
    T.eq(p.rows[2].name:GetText(), "Kael")
    T.eq(p.rows[2].value:GetText(), ("%s (%s, %s)"):format(short(1500), short(1164000), "45%"))
    ns.Meter.Set("main", "numbers", "full")
    T.truthy(p.rows[2].value:GetText():find(BreakUpLargeNumbers(1164000), 1, true), "full numbers")
    local _, max = p.rows[2].bar:GetMinMaxValues()
    T.eq(max, 1420000, "bars scale to the top row")
end)

T.test("meter: saves under the old key move over; fade runs on PenUltimate UI's own table", function()
    local ns = load({ rows = ROWS })
    ns.mod.db.instances = { ["meter.main"] = { w = 500, inherited = true } }
    local DUI = ns.DUI
    local faded
    ns.me.RegisterFade = function(def) faded = def; return true end
    ns.Meter.Apply()
    T.eq(ns.mod.db.instances.meter_main.w, 500, "moved, not copied again")
    T.isnil(ns.mod.db.instances["meter.main"])
    T.eq(faded.scope, "PenUltimateUI")
    T.eq(faded.path, "instances.meter_main.fade")
    T.eq(DUI:Get("PenUltimateUI", faded.path .. ".mode"), "never", "PenUltimate UI's default fade")
end)

T.test("meter: secret amounts go to the bar and text untouched; no share", function()
    local ns, fx = load({ rows = { { rank = 1, name = stub.Secret("Pinno"), class = "MAGE", amount = stub.Secret(500) } },
        settings = { ["meter.showShare"] = true } })
    ns.Meter.Apply()
    T.truthy(ns.Meter.Panel("main").rows[1].bar:IsShown())
    T.truthy(fx.calls[1] ~= nil)
end)

T.test("meter: the wheel scrolls; always show me keeps your row in view", function()
    local rows = rowsOf(40)
    rows[30].isMine = true
    local ns = load({ rows = rows })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    local fit = ns.Panel.RowsThatFit(p)
    T.eq(p.rows[fit].name:GetText(), "30. P30", "your row in the last slot")
    p.content:GetScript("OnMouseWheel")(p.content, -2)
    T.eq(p.rows[1].name:GetText(), "3. P3", "scrolled two rows")
end)

-- Picks value from the open PenUltimate UI list, as a click on its row does.
local function pick(value)
    local list = _G.PenUltimateUIDropdownList
    T.truthy(list and list:IsShown(), "the list is open")
    for _, btn in ipairs(list.buttons) do
        if btn:IsShown() and btn.choice and btn.choice[1] == value then return btn:GetScript("OnClick")(btn) end
    end
    error("no choice " .. tostring(value))
end

local function choices()
    local out = {}
    for _, btn in ipairs(_G.PenUltimateUIDropdownList.buttons) do
        if btn:IsShown() and btn.choice then out[#out + 1] = btn.choice[1] end
    end
    return table.concat(out, ",")
end

T.test("meter: a row click opens its breakdown; the title's menu switches mode, reports, resets after asking", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    p.rows[2].bar:GetScript("OnMouseUp")(p.rows[2].bar, "LeftButton")
    T.truthy(table.concat(fx.calls, ","):find("breakdown:main:2", 1, true))
    p.modeButton:GetScript("OnClick")(p.modeButton)
    T.eq(choices(), "damage,healing," .. ns.Meter.REPORT .. "," .. ns.Meter.RESET, "modes, then report and reset")
    pick("healing")
    T.eq(fx.modes.main, "healing")
    T.eq(p.title:GetText(), "HEALING DONE")
    p.modeButton:GetScript("OnClick")(p.modeButton)
    pick(ns.Meter.REPORT)
    T.truthy(table.concat(fx.calls, ","):find("report:all", 1, true), "the whole list's report")
    p.modeButton:GetScript("OnClick")(p.modeButton)
    pick(ns.Meter.RESET)
    T.falsy(table.concat(fx.calls, ","):find("reset", 1, true), "asks first")
    T.eq(choices(), "yes,no")
    pick("no")
    T.falsy(table.concat(fx.calls, ","):find("reset", 1, true), "cancel clears nothing")
    p.modeButton:GetScript("OnClick")(p.modeButton)
    pick(ns.Meter.RESET)
    pick("yes")
    T.truthy(table.concat(fx.calls, ","):find("reset", 1, true))
    p.modeButton:GetScript("OnClick")(p.modeButton)
    p.modeButton:GetScript("OnClick")(p.modeButton)
    T.falsy(_G.PenUltimateUIDropdownList:IsShown(), "a second click on the title closes the list")
end)

T.test("meter: the fight button shows the window's fight and picks another through Daylight UI", function()
    local ns, fx = load({ rows = ROWS, settings = { ["meter.session"] = "current" } })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    T.eq(p.fightButton.text:GetText(), "CURRENT")
    p.fightButton:GetScript("OnClick")(p.fightButton)
    T.eq(choices(), "overall,current,fight2")
    pick("fight2")
    T.truthy(table.concat(fx.calls, ","):find("fight:fight2", 1, true))
    T.eq(fx.view.fight, 42)
    T.eq(p.fightButton.text:GetText(), "Boss", "the button follows the pick")
end)

T.test("meter: hover shows Daylight UI's breakdown beside the row; Shift-click reports that player", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    local bar = p.rows[2].bar
    bar:GetScript("OnEnter")(bar)
    T.truthy(table.concat(fx.calls, ","):find("hover:s2", 1, true), "the row's own source")
    T.eq(bar.name, p.rows[2].name, "the breakdown reads the row's name")
    ns.Meter.Refresh()
    T.truthy(table.concat(fx.calls, ","):find("hover-refresh", 1, true), "it follows the redraw")
    bar:GetScript("OnLeave")(bar)
    T.truthy(table.concat(fx.calls, ","):find("hover-hide", 1, true))
    stub.shift = true
    bar:GetScript("OnMouseUp")(bar, "LeftButton")
    stub.shift = nil
    T.truthy(table.concat(fx.calls, ","):find("report:s2", 1, true))
    local _, rel = fx.report.frame:GetPoint(1)
    T.eq(rel, p.frame, "the report opens beside PenUltimate UI's window")
end)

-- == Hover breakdown in a PenUltimate UI panel ==

-- Runs Daylight UI's tweens to their end.
local function settle(ns)
    local d = ns.DUI.Motion.Driver()
    if d then stub.RunOnUpdate(d, 1) end
end

-- Whether the popup is gone once its fade-out has run.
local function gone(hp)
    stub.RunTimers()
    return not hp.frame:IsShown()
end

local function rowText(hp, i) return stub.Text(hp.rows[i].name), stub.Text(hp.rows[i].value) end

T.test("meter hover: the popup body is opaque while the window keeps its background", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    windowLeft(ns, 900)
    hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.eq(hp.o.background, 1, "opaque at the default overall")
    local mp = ns.Meter.Instance("main").p
    T.eq(mp.o.background, 0.8, "the meter window keeps 80%")
end)

T.test("meter hover: Daylight UI's list in a PenUltimate UI panel beside the row", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    look009(ns)
    windowLeft(ns, 900)
    local bar = hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp and hp.frame:IsShown(), "PenUltimate UI's popup is up")
    T.falsy(table.concat(fx.calls, ","):find("hover:", 1, true), "Daylight UI's popup stays closed")
    T.eq(ns.MeterHover.Shown(), "puui")
    T.eq(stub.Text(hp.title), "2. Kael", "named as its row, rank included")
    T.eq(hp.title:GetJustifyH(), "LEFT")
    local want, named = ns.Style.ClassTextColor("PRIEST"), { hp.title:GetTextColor() }
    T.eq(named[1] .. "," .. named[2] .. "," .. named[3], want[1] .. "," .. want[2] .. "," .. want[3], "the class text color")
    local raw, lifted = ns.Style.ClassColor("SHAMAN"), ns.Style.ClassTextColor("SHAMAN")
    for k = 1, 3 do
        T.eq(math.floor(lifted[k] * 1000 + 0.5), math.floor((raw[k] + (1 - raw[k]) * ns.Style.NAME_LIFT) * 1000 + 0.5), "lifted toward white")
    end
    T.truthy(hp.hint:GetText():find("|cff", 1, true), "Click and Shift-click in the accent")
    local _, _, _, _, rowY = hp.rows[1].bar:GetPoint(1)
    local text = hp.o.textSize + 4
    T.eq(hp.rows[1].lift, hp.o.trackTop, "the popup's rows follow the window's Thin Track")
    T.eq(rowY, -ns.Geometry.Px(hp.content, text + ns.Layout.Px(ns.MeterHover.SUB_GAP, 1) + hp.rows[1].lift),
        "a gap under the mode line")
    T.truthy(stub.Text(hp.sub):find("Damage Done", 1, true) and stub.Text(hp.sub):find("Overall", 1, true))
    local name, value = rowText(hp, 1)
    T.eq(name, "Smite")
    T.truthy(value:find("(60%)", 1, true), "the share of a plain list: " .. value)
    T.truthy(hp.head:IsShown(), "damage done lists targets")
    T.eq(stub.Text(hp.rows[4].name), "Dummy")
    T.truthy(hp.rows[4].bar:IsShown())
    T.falsy(hp.rows[5] and hp.rows[5].bar:IsShown())
    local point, rel, relPoint = hp.frame:GetPoint(1)
    T.eq(point .. ">" .. relPoint, "TOPRIGHT>TOPLEFT", "left of the window")
    T.eq(rel, bar, "level with the row")
    T.eq(ns.MeterHover.last.side, "left")
    -- Spell icons in a slot left of the bar; a spell without one keeps the slot empty, and
    -- targets have no slot.
    T.eq(hp.rows[1].icon:GetTexture(), 135924)
    T.truthy(hp.rows[1].icon:IsShown())
    T.falsy(hp.rows[3].icon:IsShown(), "Melee has no icon")
    local function barLeft(i) local _, _, _, x = hp.rows[i].bar:GetPoint(1) return x end
    T.eq(barLeft(3), barLeft(1), "bars stay aligned")
    T.truthy(barLeft(1) > 0, "the bar starts after the icon")
    T.eq(barLeft(4), 0, "a target row has no icon slot")
    -- The popup uses the meter window's content sizes.
    T.eq(hp.o.rowHeight, ns.Meter.Panel("main").o.rowHeight)
    T.eq(hp.o.textSize, ns.Meter.Panel("main").o.textSize)
end)

T.test("meter hover: secret amounts go to bars and text only, with no shares", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    fx.spells.s2 = { { name = stub.Secret("Smite"), amount = stub.Secret(600) }, { name = "Penance", amount = stub.Secret(300) } }
    fx.targets.s2 = nil
    ns.Meter.Apply()
    hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp.frame:IsShown())
    local name, value = rowText(hp, 1)
    T.eq(name, "Smite")
    T.falsy(value:find("%", 1, true), "no share from secrets: " .. value)
    T.falsy(hp.head:IsShown(), "no targets")
    T.eq(ns.MeterHover.last.secret, true)
end)

T.test("meter hover: a reason shows in the first row; nothing to show hides it", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    fx.spells.s2, fx.reason = nil, "Available after combat"
    ns.Meter.Apply()
    hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp.frame:IsShown())
    T.eq(stub.Text(hp.rows[1].name), "Available after combat")
    T.falsy(hp.head:IsShown())
    fx.reason = nil
    ns.Meter.Refresh()
    T.truthy(gone(hp), "Daylight UI would show nothing")
    T.falsy(table.concat(fx.calls, ","):find("hover:", 1, true))
end)

T.test("meter hover: follows its row's data and goes with the row or the window", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    fx.spells.s2 = { { name = "Holy Fire", amount = 50 } }
    ns.Meter.Refresh()
    T.eq(stub.Text(hp.rows[1].name), "Holy Fire", "a redraw reads the list again")
    T.eq(stub.Text(hp.rows[2].name), "Dummy", "targets move up under the shorter list")
    T.truthy(hp.rows[3].leaving, "a row too many fades out")
    stub.RunTimers()
    T.falsy(hp.rows[3].bar:IsShown())
    fx.rows = { ROWS[1] }
    ns.Meter.Refresh()
    T.truthy(gone(hp), "the row went")
    T.isnil(ns.MeterHover.Shown())
    fx.rows = ROWS
    ns.Meter.Refresh()
    hoverRow(ns, 2)
    T.truthy(hp.frame:IsShown())
    ns.Meter.SetShown("main", false)
    T.truthy(gone(hp), "the window went")
    ns.Meter.SetShown("main", true)
    local bar = hoverRow(ns, 2)
    bar:GetScript("OnLeave")(bar)
    T.truthy(gone(hp), "the pointer left")
end)

T.test("meter hover: fades in, fades out, and a new hover during the fade-out keeps it", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    local bar = hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp.frame:GetAlpha() < 1, "starts from clear")
    settle(ns)
    T.eq(hp.frame:GetAlpha(), 1, "faded in")
    fx.spells.s1 = { { name = "Fireball", amount = 900 } }
    bar:GetScript("OnLeave")(bar)
    T.truthy(hp.frame:IsShown(), "up while it fades out")
    hoverRow(ns, 1)
    T.truthy(not gone(hp), "a new hover cancels the hide")
    settle(ns)
    T.eq(hp.frame:GetAlpha(), 1)
    ns.MeterHover.Hide()
    settle(ns)
    T.eq(hp.frame:GetAlpha(), 0, "faded out")
    T.truthy(gone(hp))
end)

T.test("meter hover: right of the window when the left has no room", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    windowLeft(ns, 40)
    local bar = hoverRow(ns, 2)
    local point, rel, relPoint = ns.MeterHover.Panel().frame:GetPoint(1)
    T.eq(point .. ">" .. relPoint, "TOPLEFT>TOPRIGHT")
    T.eq(rel, bar)
    T.truthy(ns.MeterHover.Panel().frame:IsClampedToScreen(), "kept on screen")
end)

T.test("meter hover: Daylight UI's own popup when its data cannot be read", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    local spells = fx.breakdown.Spells
    fx.breakdown.Spells = nil
    hoverRow(ns, 2)
    T.truthy(table.concat(fx.calls, ","):find("hover:s2", 1, true), "Daylight UI's popup")
    T.eq(ns.MeterHover.Shown(), "daylight")
    local hp = ns.MeterHover.Panel()
    T.falsy(hp and hp.frame:IsShown())
    ns.Meter.Refresh()
    T.truthy(table.concat(fx.calls, ","):find("hover-refresh", 1, true), "refreshed, not reopened")
    fx.breakdown.Spells = spells
    ns.Meter.Refresh()
    T.truthy(table.concat(fx.calls, ","):find("hover-hide", 1, true), "Daylight UI's popup closes for PenUltimate UI's")
    T.truthy(ns.MeterHover.Panel().frame:IsShown())
    fx.breakdown.Spells = nil
    fx.calls = {}
    ns.Meter.Refresh()
    T.falsy(ns.MeterHover.Panel().frame:IsShown())
    T.truthy(table.concat(fx.calls, ","):find("hover:s2", 1, true), "data gone: Daylight UI's popup again")
end)

-- == Details window in a PenUltimate UI panel ==

local function cells(r)
    local out = {}
    for k, fs in ipairs(r.cells or {}) do if fs:IsShown() then out[k] = stub.Text(fs) or "" end end
    return table.concat(out, "|")
end

T.test("meter details: a click opens the player's spells in a PenUltimate UI window", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    local D = ns.MeterDetails
    T.truthy(D.IsOpen(), "PenUltimate UI's window")
    T.falsy(table.concat(fx.calls, ","):find("breakdown:", 1, true), "not Daylight UI's")
    local w = D.Window()
    T.eq(stub.Text(w.name), "Kael")
    T.truthy(stub.Text(w.sub):find("Damage Done", 1, true))
    local r = w.table.rows[1]
    T.eq(stub.Text(r.name), "Smite")
    T.eq(r.icon:GetTexture(), 135924, "the spell's icon")
    T.truthy(cells(r):find("60%", 1, true), "share: " .. cells(r))
    T.truthy(cells(r):find("40", 1, true), "overkill in damage done: " .. cells(r))
    T.eq(stub.Text(w.table.rows[3].name), "Melee")
    T.falsy(w.table.rows[4] and w.table.rows[4].bar:IsShown())
    -- The player list is the meter's rows, the picked one marked.
    T.eq(stub.Text(w.side.rows[2].name), "2. Kael")
    T.truthy(w.side.rows[1].bar:IsShown())
    T.eq(D.State().rank, 2)
    T.eq(stub.Text(w.heads[1].text), "SPELL", "in the header's capitals")
    T.eq(stub.Text(w.players), "PLAYERS")
    local _, parent = w.name:GetParent(), w.name:GetParent()
    T.truthy(parent ~= w.p.frame and parent:GetFrameLevel() > w.p.frame:GetFrameLevel(), "header text above the panel's layers")
    local _, rel = w.tabs.buttons[1]:GetPoint(1)
    T.eq(rel, w.top, "tabs in the header")

    -- The tabs' line is the class color, and follows it at the meter's next redraw.

    rawset(_G, "UnitClass", function() return "Warrior", "WARRIOR" end)
    ns.API.ClassColor = function() return 0.78, 0.61, 0.43 end
    D.Changed(D.State().inst)
    T.rgb({ w.tabs.top.jk["line:1"]:GetVertexColor() }, { 0.78, 0.61, 0.43 }, "the tab line in the class color")
end)

T.test("meter details: a header sorts a plain list; a secret one keeps the game's order", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    w.heads[1]:GetScript("OnClick")(w.heads[1])
    T.eq(stub.Text(w.table.rows[1].name), "Melee", "by name, A first")
    w.heads[2]:GetScript("OnClick")(w.heads[2])
    T.eq(stub.Text(w.table.rows[1].name), "Smite", "by amount, biggest first")
    w.heads[2]:GetScript("OnClick")(w.heads[2])
    T.eq(stub.Text(w.table.rows[1].name), "Melee", "again: smallest first")
    fx.spells.s2 = { { name = "Penance", amount = stub.Secret(300) }, { name = "Smite", amount = stub.Secret(600) } }
    ns.MeterDetails.Refill(true)
    T.eq(stub.Text(w.table.rows[1].name), "Penance", "secret: as the game gave it")
    T.falsy(cells(w.table.rows[1]):find("%", 1, true), "no share")
end)

T.test("meter details: targets, attackers in damage taken, and the death log", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    w.tabs.buttons[2]:GetScript("OnClick")(w.tabs.buttons[2])
    T.eq(stub.Text(w.table.rows[1].name), "Dummy")
    T.eq(stub.Text(w.heads[1].text), "NAME", "the headers follow the tab")
    T.eq(#w.heads > 3 and w.heads[4]:IsShown(), false, "two columns on Targets")
    T.falsy(w.table.rows[1].slot, "no icon slot for targets")
    w.tabs.buttons[3]:GetScript("OnClick")(w.tabs.buttons[3])
    T.eq(stub.Text(w.table.rows[1].name), "Shadow Bolt  ·  Imp")
    T.truthy(cells(w.table.rows[2]):find("-900", 1, true), cells(w.table.rows[2]))
    T.truthy(cells(w.table.rows[2]):find("120", 1, true), "the overkill on the killing blow")
    fx.modes.main = "taken"
    ns.MeterDetails.Refill(true)
    T.eq(stub.Text(w.tabs.buttons[2].text), "ATTACKERS")
    fx.deaths = {}
    ns.MeterDetails.Refill(true)
    T.truthy(w.empty:IsShown(), "no death: the reason shows")
end)

T.test("meter details: a list that comes after the fight gives Daylight UI's reason on Targets and Death", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    local wait = ns.DUI.L["Available after combat"]
    fx.breakdown.Targets = function() return nil, wait end
    fx.info.ns.DeathLog.Read = function() return nil, wait end
    ns.Meter.Apply()
    clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    w.tabs.buttons[2]:GetScript("OnClick")(w.tabs.buttons[2])
    T.truthy(w.empty:IsShown(), "no targets yet")
    T.eq(stub.Text(w.empty), wait, "Targets: the reason")
    w.tabs.buttons[3]:GetScript("OnClick")(w.tabs.buttons[3])
    T.eq(stub.Text(w.empty), wait, "Death: the reason")
    fx.info.ns.DeathLog.Read = function() return nil end
    ns.MeterDetails.Refill(true)
    T.eq(stub.Text(w.empty), ns.Daylight.Text("No death in this fight."), "no reason: the details window's own words")
    fx.breakdown.Targets = function() return nil end
    w.tabs.buttons[2]:GetScript("OnClick")(w.tabs.buttons[2])
    T.eq(stub.Text(w.empty), ns.Daylight.Text("Nothing here for this player yet."), "no target reason")
end)

T.test("meter details: follows its player as the list changes; the side list picks another", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    fx.sources[2].deathRecapID = nil   -- a death id only in deaths mode: matched by GUID here
    ns.Meter.Apply()
    clickRow(ns, 2)
    local D = ns.MeterDetails
    local w = D.Window()
    -- New tables, as each read of the game's list gives: only the GUID matches.
    fx.sources = { { id = "s2", name = "Kael", classFilename = "PRIEST", totalAmount = 1000, guid = "g2" },
                   { id = "s1", name = "Pinno", classFilename = "MAGE", totalAmount = 1420000, guid = "g1" } }
    D.Refill(true)
    T.eq(D.State().rank, 1, "found again by GUID")
    T.eq(stub.Text(w.name), "Kael")
    local bar = w.side.rows[2].bar
    bar:GetScript("OnMouseUp")(bar, "LeftButton")
    T.eq(stub.Text(w.name), "Pinno", "picked from the list")
    -- Meter redraws refill it, at most twice a second. The clock moves, so the scheduled refill
    -- runs on its own and not on a forced refill from some other timer.
    stub.timeTimers = true
    fx.sources[2].name = "Pinno-Silvermoon"
    ns.Meter.Refresh()
    stub.RunTimers()
    T.eq(stub.Text(w.name), "Pinno", "too soon")
    stub.Advance(ns.MeterDetails.REFILL)
    stub.RunTimers()
    T.eq(stub.Text(w.name), "Pinno-Silvermoon", "the scheduled refill")
end)

T.test("meter details: Report, Close, Escape, and a removed meter window close or report", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    local D = ns.MeterDetails
    local w = D.Window()
    w.report.hit:GetScript("OnClick")(w.report.hit)
    T.truthy(table.concat(fx.calls, ","):find("report:s2", 1, true))
    w.close.hit:GetScript("OnClick")(w.close.hit)
    T.falsy(D.IsOpen())
    clickRow(ns, 2)
    T.truthy(D.IsOpen())
    T.truthy(w.esc:IsShown(), "on the Escape list while open")
    w.esc:Hide()
    T.falsy(D.IsOpen(), "Escape")
    clickRow(ns, 2)
    D.MeterGone("main")
    T.falsy(D.IsOpen(), "its meter window went")
end)

T.test("meter details: Daylight UI's window when the lists cannot be read", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    local spells = fx.breakdown.Spells
    fx.breakdown.Spells = nil
    clickRow(ns, 2)
    T.truthy(table.concat(fx.calls, ","):find("breakdown:main:2", 1, true))
    T.falsy(ns.MeterDetails.IsOpen())
    fx.breakdown.Spells = spells
    fx.breakdown.Spells = nil
    clickRow(ns, 1)
    T.truthy(table.concat(fx.calls, ","):find("breakdown:main:1", 1, true))
end)

T.test("meter: a window Daylight UI removes takes its PenUltimate UI window and settings with it", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } } })
    ns.Meter.Apply()
    T.truthy(ns.Meter.Instance("w1"))
    fx.windows = { { id = "main", kind = "meter" } }
    ns.Meter.Apply()
    T.isnil(ns.Meter.Instance("w1"))
    T.isnil(ns.mod.db.instances[ns.Meter.Key("w1")])
    fx.windows = {}
    ns.Meter.Apply()
    T.truthy(ns.Meter.Instance("main"), "an unreadable list removes nothing")
end)

T.test("meter: G1 after opt-out, Set, SetShown and ShowAll store the value and show nothing", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } } })
    ns.Meter.Apply()
    local p, p1 = ns.Meter.Panel("main"), ns.Meter.Panel("w1")
    local store = ns.Meter.Instance("main").store
    for _, off in ipairs({ "meter", "global" }) do
        if off == "meter" then ns.mod.db.meter.enabled = false else ns.mod.db.enabled = false end
        ns.Meter.Apply()
        T.falsy(p.frame:IsShown(), off .. ": off hides it")
        local writes = #fx.writes
        ns.Meter.Set("main", "rowHeight", 24)
        T.eq(store.rowHeight, 24, off .. ": the value is stored for re-enable")
        T.falsy(p.frame:IsShown() or p1.frame:IsShown(), off .. ": Set shows nothing")
        ns.Meter.SetShown("main", false)
        ns.Meter.SetShown("main", true)
        T.eq(store.shown, true, off .. ": stored")
        T.falsy(p.frame:IsShown() or p1.frame:IsShown(), off .. ": SetShown shows nothing")
        ns.Meter.ShowAll()
        T.falsy(p.frame:IsShown() or p1.frame:IsShown(), off .. ": ShowAll shows nothing")
        ns.Meter.ResetPart("main", "content")
        T.falsy(p.frame:IsShown(), off .. ": ResetPart shows nothing")
        T.eq(#fx.writes, writes, off .. ": nothing held again")
        ns.mod.db.meter.enabled, ns.mod.db.enabled = true, true
        ns.Meter.Set("main", "rowHeight", 24)
        ns.Meter.Apply()
        T.truthy(p.frame:IsShown(), off .. ": on again shows it")
        T.eq(p.o.rowHeight, 24, off .. ": with the stored value")
    end
end)

T.test("meter details: closed, its mover handle stays out of unlock mode", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    local key = ns.Layout.MoverKey(ns.MeterDetails.KEY)
    T.truthy(ns.DUI.Movers.InUse(key), "open: the handle shows in unlock mode")
    ns.MeterDetails.Close()
    T.falsy(ns.DUI.Movers.InUse(key), "closed: no handle")
    clickRow(ns, 2)
    T.truthy(ns.DUI.Movers.InUse(key), "open again")
end)

T.test("meter: G5 opt-out closes an open details window", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    T.truthy(ns.MeterDetails.IsOpen())
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    T.falsy(ns.MeterDetails.IsOpen(), "closed with the meter")
end)

T.test("meter: M3 an opted-out window's fade lists no frame", function()
    local ns = load({ rows = ROWS })
    local fades = {}
    local reg = ns.me.RegisterFade
    ns.me.RegisterFade = function(def) fades[def.key] = def; return reg and reg(def) end
    ns.Meter.Apply()
    local fade = fades[ns.Meter.Key("main")]
    T.truthy(fade, "registered")
    local p = ns.Meter.Panel("main")
    T.eq(#fade.frames(), 1, "on: the window fades")
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    p.frame:Show()
    T.eq(#fade.frames(), 0, "off: no frame, even one shown by something else")
    p.frame:Hide()
    ns.mod.db.meter.enabled = true
    ns.Meter.Apply()
    T.eq(#fade.frames(), 1, "on again")
    ns.me.RegisterFade = reg
end)

T.test("meter: M2 after opt-out a placed mover runs no window layout", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    local n = 0
    local configure = ns.Panel.Configure
    ns.Panel.Configure = function(q, ...) if q == p then n = n + 1 end return configure(q, ...) end
    local key = ns.Layout.MoverKey("meter.main")
    ns.DUI.Fire("MoverApplied", key)
    T.truthy(n > 0, "on: its placement lays it out")
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    n = 0
    ns.DUI.Fire("MoverApplied", key)
    stub.FireEvent("UI_SCALE_CHANGED")
    T.eq(n, 0, "off: nothing lays it out")
    ns.mod.db.meter.enabled = true
    ns.Meter.Apply()
    n = 0
    ns.DUI.Fire("MoverApplied", key)
    T.truthy(n > 0, "on again: watched again")
    ns.Panel.Configure = configure
end)

-- == Visibility and lifecycle ==

T.test("meter: PenUltimate UI's show rules and click-through apply to its window", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    ns.Meter.Set("main", "inCombat", true)
    ns.Meter.Refresh()
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    local p = ns.Meter.Panel("main")
    T.falsy(p.frame:IsShown(), "only in combat")
    stub.combat = true
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    T.truthy(p.frame:IsShown())
    ns.Meter.Set("main", "clickThrough", "combat")
    T.falsy(p.frame:IsMouseEnabled(), "clicks go through in combat")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.falsy(p.frame:IsShown())
end)

T.test("meter: reads on a ticker only in a fight", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    fx.calls = {}
    stub.RunTickers()
    T.eq(#fx.calls, 0, "no reads at rest")
    stub.combat = true
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    local ours = stub.tickers[#stub.tickers]
    T.eq(ours.interval, ns.Meter.TICK)
    fx.calls = {}
    stub.RunTickers()
    T.eq(table.concat(fx.calls, ","), "rows:main", "one read per tick in a fight")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.truthy(ours.cancelled, "the ticker stops after the fight")
end)

T.test("meter: close hides a window and keeps the hold; off gives every window back", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    p.close:GetScript("OnClick")(p.close)
    T.falsy(p.frame:IsShown())
    T.eq(fx.settings["meter.enabled"], false, "still held")
    ns.Meter.ShowAll()
    T.truthy(p.frame:IsShown())

    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    T.falsy(p.frame:IsShown())
    T.eq(fx.settings["meter.enabled"], true, "Daylight UI's window is back")
    T.isnil(ns.Meter.Instance("main").store.meterPrior)
    stub.combat = true
    fx.calls = {}
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    stub.RunTickers()
    T.eq(#fx.calls, 0, "no events or ticker once off")
    stub.combat = false
end)

T.test("meter: with no meter source no window opens and nothing is held", function()
    local ns, fx = load({ rows = ROWS })
    ns.API.MeterRows = nil
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    T.falsy(p and p.frame:IsShown(), "no window up")
    T.eq(#fx.writes, 0)
end)

T.test("meter: bar and text colors follow the window's color settings", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    look009(ns)
    local p = ns.Meter.Panel("main")
    local mage = ns.Style.MaterialFill("Porcelain", ns.Style.ClassColor("MAGE"))
    local r = p.rows[1].bar:GetStatusBarTexture():GetVertexColor()
    T.truthy(math.abs(r - mage[1]) < 0.01, "class color by default, under the default Porcelain")
    ns.Meter.Set("main", "barColor", "custom")
    ns.Meter.Set("main", "barCustom", { 1, 0, 0 })
    local want = ns.Style.MaterialFill("Porcelain", { 1, 0, 0 })
    r = p.rows[1].bar:GetStatusBarTexture():GetVertexColor()
    T.truthy(math.abs(r - want[1]) < 0.01, "the custom color under the material's fill rule")
    -- The names take Daylight UI's custom name color once the player picked one (1.9ah item 3).
    fx.settings["meter.nameColorBy"], fx.settings["meter.nameColor"] = "custom", { 0, 1, 0 }
    ns.API.SettingInfo = function(scope, path)
        if scope == "InfoPanel" and path == "meter.nameColor" then return { type = "color", value = { 0, 1, 0 }, isDefault = false } end
    end
    ns.Meter.ForgetNameStyles()
    ns.Meter.Refresh()
    local _, g = p.rows[1].name:GetTextColor()
    T.truthy(g > 0.99, "Daylight UI's custom name color")
    local vr, vg, vb = p.rows[1].value:GetTextColor()
    T.truthy(math.abs(vr - ns.Style.PANEL.text[1]) < 0.01 and math.abs(vg - ns.Style.PANEL.text[2]) < 0.01,
        "the values keep the 009 text, as Daylight UI's numbers keep theirs")
    local c, stops = ns.Meter.RowColors({ barColor = "gradient",
        barStops = { count = 3, colors = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 1, 1 }, { 0, 0, 0 } } } }, "MAGE")
    T.eq(c[1], 1)
    T.eq(#stops, 3, "the count picks how many colors")
    T.truthy(ns.Style.METER_COLORS.barCustom ~= ns.Meter.Instance("main").store.barCustom, "defaults are copies")
end)

T.test("meter: a gradient of three to five colors draws four pieces over the fill", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    ns.Meter.Set("main", "barColor", "gradient")
    ns.Meter.Set("main", "barStops", { count = 4, colors = ns.Style.METER_COLORS.stops })
    local bar = p.rows[1].bar
    T.truthy(bar.stops, "pieces made")
    T.eq(#bar.stops.pieces, 4)
    T.truthy(bar.stops.pieces[1]:IsShown())
    local _, _, _, a = bar:GetStatusBarTexture():GetVertexColor()
    T.eq(a, 0, "the fill itself only anchors them")
    ns.Meter.Set("main", "barStops", { count = 2, colors = ns.Style.METER_COLORS.stops })
    T.falsy(bar.stops.pieces[1]:IsShown(), "two colors paint the fill itself")
    ns.Meter.Set("main", "barColor", "class")
    _, _, _, a = bar:GetStatusBarTexture():GetVertexColor()
    T.eq(a, 1)
end)

T.test("meter: one more row than fits is drawn, cut by the edge", function()
    local ns = load({ rows = rowsOf(40) })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    local fit = ns.Panel.RowsThatFit(p)
    T.truthy(p.rows[fit + 1] and p.rows[fit + 1].bar:IsShown(), "a partial row")
    T.falsy(p.rows[fit + 2] and p.rows[fit + 2].bar:IsShown(), "only one")
end)

T.test("meter: old saves migrate: two-color gradient to stops, relative secondary reach to width", function()
    local ns = load({ rows = ROWS })
    ns.mod.db.instances = { meter_main = { barFrom = { 1, 0, 0 }, barTo = { 0, 0, 1 }, secondary = 0.5, reach = 0.4, inherited = true } }
    ns.Meter.Apply()
    local st = ns.Meter.Instance("main").store
    T.eq(st.barStops.count, 2)
    T.eq(st.barStops.colors[1][1], 1)
    T.eq(st.barStops.colors[2][3], 1)
    T.isnil(st.barFrom)
    T.eq(st.secondaryReach, 0.2, "0.4 x 0.5")
    T.isnil(st.secondary)
end)

T.test("meter: the header and the rows take their own font and text size", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    ns.Meter.Set("main", "titleSize", 15)
    ns.Meter.Set("main", "textSize", 9)
    local px = function(n) return ns.Geometry.Px(p.frame, n) end
    local _, ts = p.title:GetFont()
    local _, rs = p.rows[1].name:GetFont()
    T.near(ts, px(15), 1e-6, "header text size")
    T.near(rs, px(9), 1e-6, "row text size, apart from the header's")
    local _, fs = p.fightButton.text:GetFont()
    T.near(fs, px(15), 1e-6, "the fight button is header text")
    ns.Meter.ResetPart("main", "content")
    _, ts = p.title:GetFont()
    T.near(ts, px(11), 1e-6, "a content reset puts the header back too")
end)
