local stub = require("stub")
require("former_look").Sizes()
local W = require("meter_world")
local load, wrote, ROWS, rowsOf = W.load, W.wrote, W.ROWS, W.rowsOf
local withBreakdownData, windowLeft, hoverRow = W.withBreakdownData, W.windowLeft, W.hoverRow
local withDetailsData, clickRow = W.withDetailsData, W.clickRow
local look009 = W.look009

-- The meter windows (PinnoUI/Meter/Meter.lua), split from test_meter.lua to keep each file under the
-- runner's CPU budget: the review round, touched-value storage, row styles, the Porcelain
-- default, the Thin Track, the Personal Readout, text elements and the details sizes.

-- == Review round (D05, D06, D07, D09, R02) ==

T.test("meter: D05 logout after an opt-out not yet applied puts every switch back without error", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } } })
    ns.Meter.Apply()
    local errors = #stub.errors
    ns.mod.db.enabled = false   -- the module callback has not run yet (deferred in a fight)
    stub.FireEvent("PLAYER_LOGOUT")
    T.eq(#stub.errors, errors, "no error inside Daylight UI's put-back")
    T.eq(fx.settings["meter.enabled"], true)
    T.eq(fx.settings["meters.windows.w1.enabled"], true)
end)

T.test("meter: D06 a yielded meter closes its details; no fight ticker with no meter held", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    clickRow(ns, 2)
    T.truthy(ns.MeterDetails.IsOpen())
    ns.DUI:Set("InfoPanel", "meter.enabled", true)
    T.falsy(ns.MeterDetails.IsOpen(), "the details go with the yielded window")
    stub.combat = true
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    T.falsy(ns.Meter.Ticking(), "nothing held: no ticker")
    stub.combat = false
end)

T.test("meter: D07 a meter closed with its close button shows no mover handle", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local key = ns.Layout.MoverKey("meter.main")
    local p = ns.Meter.Panel("main")
    p.close:GetScript("OnClick")(p.close)
    T.falsy(ns.DUI.Movers.InUse(key), "closed: no handle")
    ns.Meter.ShowAll()
    T.truthy(ns.DUI.Movers.InUse(key), "shown again: the handle is back")
end)

T.test("meter: D09 a closed details window keeps no layout watcher", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    local _, before = ns.Layout.Listening()
    clickRow(ns, 2)
    ns.MeterDetails.Close()
    local _, after = ns.Layout.Listening()
    T.eq(after, before, "the watcher goes with the window")
    for _, key in ipairs({ "meter", "focustarget", "boss" }) do ns.mod.db[key].enabled = false end
    ns.Meter.Apply()
    ns.Player.FocusTarget.Apply()
    if ns.Player.Boss then ns.Player.Boss.Apply() end
    T.falsy((ns.Layout.Listening()), "opted out: nothing listens")
end)

T.test("meter: R02 first use copies where Daylight UI's window stood before the stand-in", function()
    local ns, fx = load({ rows = ROWS })
    local set = ns.DUI.Set
    ns.DUI.Set = function(self, scope, path, value)
        if path == "meter.enabled" and value == false then fx.window.__center = { 500, 500 } end
        return set(self, scope, path, value)
    end
    ns.Meter.Apply()
    local home = ns.Meter.Instance("main").store.home
    T.truthy(home and home.x == 300 and home.y == -200, "the spot before the take")
    UIParent.__center = fx.uiCenter
end)

-- == Touched-value storage (ledger 1.9q) ==

-- A store as earlier builds left it: every default filled in, followed keys at their filled values.
local function oldStore(ns, extra)
    local function copy(v)
        if type(v) ~= "table" then return v end
        local t = {}
        for k, x in pairs(v) do t[k] = copy(x) end
        return t
    end
    local st = copy(ns.Meter.DEFAULTS)
    for k, v in pairs(ns.Meter.FOLLOW.filled) do st[k] = copy(v) end
    -- Keys earlier builds never stored.
    for _, k in ipairs({ "rowStyle", "trackHeight", "valueSize", "headerStyle", "captionSize", "amountSize",
        "shareCaptionSize", "shareSize", "cornerWeight", "cornerWeight2" }) do st[k] = nil end
    for _, k in ipairs(ns.Meter.LOOK_KEYS) do st[k] = nil end
    for _, k in ipairs(ns.Meter.BODY_KEYS) do st[k] = nil end
    for k, v in pairs(extra or {}) do st[k] = v end
    st.inherited = true
    return st
end

T.test("meter: an earlier build's store takes the current defaults and keeps a changed opacity after the migration", function()
    local ns = load({ rows = ROWS })
    local curated = {}
    for k, v in pairs(ns.Meter.DEFAULTS) do curated[k] = v end
    curated.background = 0.5
    -- A raw header is a set one (Panel.HeaderSetting); the curated header is untouched.
    curated.header = nil

    -- The stored text size earlier builds wrote is the player's, for the value too.
    curated.valueSize = curated.textSize
    local before = ns.Meter.SizesFor(curated, 1)
    local _, _, textBefore = ns.Meter.RowColors(curated, "MAGE")
    ns.mod.db.instances = { meter_main = oldStore(ns, { background = 0.5 }) }
    ns.Meter.Apply()
    local st = ns.Meter.Instance("main").store
    T.eq(st.schema, ns.Layout.SCHEMA, "migrated once")
    T.eq(rawget(st, "background"), 0.5, "the player's background opacity kept")
    for _, k in ipairs(ns.Meter.FOLLOW.keys) do
        if k ~= "background" and k ~= "textSize" then T.isnil(rawget(st, k), k .. " follows the default") end
    end
    local after = ns.Meter.SizesFor(st, 1)
    for k, v in pairs(before) do
        if k == "weights" then
            -- Built per call: compared by its corner weights.
            T.eq(after[k].primary .. "/" .. after[k].secondary, v.primary .. "/" .. v.secondary, "corner weights")
        elseif k == "text" then
            -- Built per call: compared by each element's font, size, style and color.
            for part, a in pairs(v) do
                local b = after.text[part]
                local function flat(t)
                    return table.concat({ tostring(t.font), t.size, tostring(t.style.outline), tostring(t.style.shadow),
                        tostring(t.color) }, "/")
                end
                T.eq(flat(b), flat(a), "text element " .. part .. " as the current defaults")
            end
        elseif type(v) == "table" then
            -- A color, handed out as a copy: compared by its channels.
            T.eq(table.concat(after[k], ","), table.concat(v, ","), "panel option " .. k .. " as the current defaults")
        else
            T.eq(after[k], v, "panel option " .. k .. " as the current defaults with the touched value")
        end
    end
    local _, _, textAfter = ns.Meter.RowColors(st, "MAGE")
    T.eq(textAfter, textBefore, "row text color as the current default")
end)

T.test("meter: a new window stores no appearance key until the player sets one; set and read back", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local st = ns.Meter.Instance("main").store
    for _, k in ipairs(ns.Meter.FOLLOW.keys) do T.isnil(rawget(st, k), k .. " not stored") end
    T.eq(st.support, ns.Meter.DEFAULTS.support, "read through the default")
    ns.Meter.Set("main", "support", ns.Meter.DEFAULTS.support)
    T.eq(rawget(st, "support"), ns.Meter.DEFAULTS.support, "a set value is stored, even the default's")
    ns.Meter.Set("main", "textCustom", { 0, 1, 0 })
    T.eq(rawget(st, "textCustom")[2], 1)
    ns.Meter.Apply()
    T.eq(rawget(ns.Meter.Instance("main").store, "support"), ns.Meter.DEFAULTS.support, "kept over another Apply")
end)

-- == No window is lit (owner, 2026-12-07): schema 2 retires illumination ==

local function rawCopy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = type(v) == "table" and rawCopy(v) or v end
    return out
end

local function sameRaw(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not sameRaw(v, rawget(b, k)) then return false end end
    for k in pairs(b) do if rawget(a, k) == nil then return false end end
    return true
end

T.test("meter: windows are Pure Tonal with no illumination setting, whatever a store once saved", function()
    local ns = load({ rows = ROWS })
    T.isnil(ns.Meter.DEFAULTS.illumination)
    T.isnil(ns.Threat.DEFAULTS.illumination)
    T.isnil(ns.ChatPanel.DEFAULTS.illumination)
    T.truthy(ns.Layout.SCHEMA >= 2)
    ns.mod.db.instances = { meter_main = oldStore(ns, { illumination = 0.41, schema = 1 }) }
    ns.Meter.Apply()
    look009(ns)
    local p = ns.Meter.Panel("main")
    T.truthy(p.pure, "Pure Tonal")
    T.isnil(p.o.illumination, "no illumination reaches the panel")
    T.isnil(rawget(ns.Meter.Instance("main").store, "illumination"), "the saved 0.41 is gone")
end)

T.test("meter: schema 2 removes illumination from schema 0 and 1 stores and keeps every other value", function()
    local ns = load({ rows = ROWS })
    local L, F = ns.Layout, ns.Meter.FOLLOW
    -- Schema 0, as earlier builds saved it: the filled 0.35, a touched support.
    local zero = oldStore(ns, { illumination = 0.35, support = 0.75 })
    -- Schema 1 with a touched illumination (the owner's 0.41) and touched values beside it.
    local oneTouched = { schema = 1, illumination = 0.41, support = 0.75, overall = 0.95, w = 300, inherited = true }
    -- Schema 1 without one.
    local oneClean = { schema = 1, support = 0.75, w = 300, inherited = true }
    local cleanBefore = rawCopy(oneClean)
    L.Migrate(zero, F)
    L.Migrate(oneTouched, F)
    L.Migrate(oneClean, F)
    T.isnil(rawget(zero, "illumination"), "schema 0: removed")
    T.eq(rawget(zero, "support"), 0.75, "schema 0: touched support kept")
    T.isnil(rawget(zero, "background"), "schema 0: filled default still dropped")
    T.eq(zero.schema, L.SCHEMA)
    T.isnil(rawget(oneTouched, "illumination"), "schema 1: the touched 0.41 removed")
    T.eq(oneTouched.support, 0.75)
    T.eq(oneTouched.overall, 0.95)
    T.eq(oneTouched.w, 300)
    T.eq(oneTouched.schema, L.SCHEMA)
    cleanBefore.schema = L.SCHEMA
    T.truthy(sameRaw(oneClean, cleanBefore), "schema 1 without illumination: only the mark changes")
    local again = rawCopy(oneTouched)
    L.Migrate(oneTouched, F)
    T.truthy(sameRaw(oneTouched, again), "a second run changes nothing")
end)

T.test("meter: a schema 0 store ends where one that went 0, 1, 2 ends", function()
    local ns = load({ rows = ROWS })
    local L, F = ns.Layout, ns.Meter.FOLLOW
    for _, illum in ipairs({ 0.35, 0.41 }) do
        local direct = oldStore(ns, { illumination = illum, support = 0.75 })
        L.Migrate(direct, F)
        -- The same store as schema 1 left it: the filled defaults dropped, illumination dropped
        -- only when it held the filled 0.35.
        local stepped = oldStore(ns, { illumination = illum, support = 0.75 })
        for k, v in pairs(F.filled) do
            local raw = rawget(stepped, k)
            if type(v) ~= "table" and raw == v then stepped[k] = nil end
        end
        stepped.textCustom = nil
        if illum == 0.35 then stepped.illumination = nil end
        stepped.schema = 1
        L.Migrate(stepped, F)
        T.truthy(sameRaw(direct, stepped), "illumination " .. illum)
    end
end)

T.test("meter: a copied profile migrates on its own; the profile it came from is left as it is", function()
    local ns = load({ rows = ROWS })
    local root = ns.DUI.DB.Root()
    local other = { modules = { PinnoUI = { instances = { meter_main = { schema = 1, illumination = 0.41, support = 0.75 } } } } }
    root.profileData = root.profileData or {}
    root.profileData.Other = other
    -- The active profile is a key-by-key copy of it (Daylight UI's DB.Copy).
    ns.mod.db.instances = { meter_main = rawCopy(other.modules.PinnoUI.instances.meter_main) }
    ns.Meter.Apply()
    local st = ns.Meter.Instance("main").store
    T.isnil(rawget(st, "illumination"))
    T.eq(rawget(st, "support"), 0.75)
    T.eq(st.schema, ns.Layout.SCHEMA)
    T.eq(other.modules.PinnoUI.instances.meter_main.illumination, 0.41, "the inactive profile is untouched")
end)

T.test("meter: names show Daylight UI's configured name color, white included; never written (1.9ai item 2)", function()
    local ns, fx = load({ rows = ROWS })
    local r, g, b = ns.Style.PANEL.text[1], ns.Style.PANEL.text[2], ns.Style.PANEL.text[3]
    T.truthy(math.floor(r * 255 + 0.5) == 0xe5 and math.floor(g * 255 + 0.5) == 0xd6 and math.floor(b * 255 + 0.5) == 0xb9,
        "#E5D6B9")
    local f = ns.Style.FILLED_TEXT_CUSTOM
    T.eq(math.floor(f[1] * 255 + 0.5), 0xee, "the migration's record of the old default is unchanged")
    -- Daylight UI's own defaults: names in one color, white; no class-colored text. The
    -- descriptor says untouched, and the names still show white: intent is never inferred.
    fx.settings["meter.nameColorBy"], fx.settings["meter.nameColor"], fx.settings["meter.classText"] = "custom", { 1, 1, 1 }, false
    local infoReads = 0
    ns.API.SettingInfo = function(scope, path)
        if scope == "InfoPanel" and path == "meter.nameColor" then
            infoReads = infoReads + 1
            return { type = "color", value = fx.settings[path], isDefault = true }
        end
    end
    local writes = 0
    local set, mset = ns.DUI.Set, ns.me.SetSetting
    -- The stand-in's own hold on meter.enabled is Daylight UI's; the name color keys are counted.
    local function nameKey(path) return type(path) == "string" and (path:find("nameColor") or path:find("classText")) end
    ns.DUI.Set = function(self, scope, path, ...) if nameKey(path) then writes = writes + 1 end return set(self, scope, path, ...) end
    ns.me.SetSetting = function(...) writes = writes + 1; return mset(...) end
    -- A text color an earlier build stored stays in the store, unread.
    ns.mod.db.instances = { meter_main = oldStore(ns, { textColor = "custom", textCustom = { 0, 1, 0 } }) }
    ns.Meter.Apply()
    local st = ns.Meter.Instance("main").store
    T.eq(rawget(st, "textColor"), "custom", "the stored copy is kept")
    T.eq(rawget(st, "textCustom")[2], 1)
    local _, _, tc, vc = ns.Meter.RowColors(st, "MAGE", "main")
    T.deq(tc, { 1, 1, 1 }, "Daylight UI's white, as Daylight UI draws it")
    T.isnil(vc, "values keep the 009 text")
    T.eq(infoReads, 0, "no default check decides the color")
    local p = ns.Meter.Panel("main")
    local nr, ng, nb = p.rows[1].name:GetTextColor()
    T.truthy(nr > 0.999 and ng > 0.999 and nb > 0.999, "an explicit white shows white")
    T.isnil(select(3, ns.Meter.RowColors(st, "MAGE")), "no window id: the 009 text")
    -- A name color that cannot be read leaves the 009 text.
    fx.settings["meter.nameColor"] = nil
    ns.Meter.ForgetNameStyles()
    T.isnil(select(3, ns.Meter.RowColors(st, "MAGE", "main")), "unreadable: the 009 text")
    -- The player's own choices in Daylight UI.
    fx.settings["meter.nameColor"] = { 0, 0, 1 }
    ns.Meter.ForgetNameStyles()
    tc, vc = select(3, ns.Meter.RowColors(st, "MAGE", "main"))
    T.deq(tc, { 0, 0, 1 }, "a picked name color")
    T.isnil(vc)
    fx.settings["meter.nameColorBy"] = "class"
    ns.Meter.ForgetNameStyles()
    tc, vc = select(3, ns.Meter.RowColors(st, "MAGE", "main"))
    T.deq({ tc[1], tc[2], tc[3] }, { ns.Style.ClassTextColor("MAGE")[1], ns.Style.ClassTextColor("MAGE")[2],
        ns.Style.ClassTextColor("MAGE")[3] }, "names by class")
    T.isnil(vc, "values keep the 009 text")
    fx.settings["meter.classText"] = true
    ns.Meter.ForgetNameStyles()
    tc, vc = select(3, ns.Meter.RowColors(st, "MAGE", "main"))
    T.truthy(tc ~= nil and vc == tc, "class-colored names and numbers")
    ns.Meter.Refresh()
    T.eq(writes, 0, "no Daylight UI setting written")
    ns.DUI.Set, ns.me.SetSetting = set, mset
end)

-- == Row styles (meter contract 4.3; ledger 1.9v item 3) ==

T.test("meter: Thin Track is the default; untouched row sizes follow the style, touched ones survive a switch", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local st, p = inst.store, inst.p
    T.isnil(rawget(st, "rowStyle"), "the style is not stored until set")
    T.eq(st.rowStyle, "chromatic")
    T.eq(p.o.rowStyle, "chromatic")
    T.eq(p.o.rowHeight, 16)
    ns.Meter.Set("main", "rowStyle", "thin")
    T.eq(p.o.rowStyle, "thin")
    T.eq(p.o.rowHeight, 22)
    T.eq(p.o.trackTop, 14)
    T.eq(p.o.trackHeight, 5)
    ns.Meter.Set("main", "rowStyle", "full")
    T.eq(rawget(st, "rowStyle"), "full", "stored per window")
    T.eq(st.rowHeight, 18, "untouched height follows Full Row")
    T.eq(st.rowGap, 2)
    T.eq(p.o.rowHeight, 18)
    T.eq(p.o.rowStyle, "full")
    T.eq(p.rows[1].lift, 0, "the bar fills the row again")
    ns.Meter.Set("main", "rowHeight", 25)
    ns.Meter.Set("main", "rowStyle", "thin")
    T.eq(st.rowHeight, 25, "a touched height is kept under Thin Track")
    T.eq(st.rowGap, 2, "the untouched gap follows")
    T.eq(p.o.rowHeight, 25)
    T.eq(p.rows[1].lift, 17, "the track keeps its 3 px bottom inset in a 25 px row: 25 - 3 - 5")
    ns.Meter.Set("main", "rowStyle", "full")
    T.eq(st.rowHeight, 25, "and under Full Row")
    ns.Meter.ResetPart("main", "content")
    T.isnil(rawget(st, "rowHeight"), "a reset gives the height back to the style")
    T.eq(st.rowHeight, 18)
    T.eq(st.rowStyle, "full", "the reset leaves the style")
end)

T.test("meter: schema 3 lets an earlier build's filled 18 and 2 follow the style and keeps every other row size", function()
    local ns = load({ rows = ROWS })
    local L, F = ns.Layout, ns.Meter.FOLLOW
    T.truthy(L.SCHEMA >= 3)
    local filled = { schema = 2, rowHeight = 18, rowGap = 2, support = 0.75, w = 300, inherited = true }
    local custom = { schema = 2, rowHeight = 23, rowGap = 5, inherited = true }
    local customBefore = rawCopy(custom)
    L.Migrate(filled, F)
    L.Migrate(custom, F)
    T.isnil(rawget(filled, "rowHeight"), "the filled 18 follows")
    T.isnil(rawget(filled, "rowGap"))
    T.eq(filled.support, 0.75)
    T.eq(filled.w, 300)
    T.eq(filled.schema, L.SCHEMA)
    customBefore.schema = L.SCHEMA
    T.truthy(sameRaw(custom, customBefore), "a row height of 23 and a gap of 5 are the player's")
    local again = rawCopy(filled)
    L.Migrate(filled, F)
    T.truthy(sameRaw(filled, again), "a second run changes nothing")

    -- Loaded through the meter: Full Chromatic at its curated sizes.
    ns.mod.db.instances = { meter_main = { schema = 2, rowHeight = 18, rowGap = 2, inherited = true } }
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    T.eq(p.o.rowStyle, "chromatic")
    T.eq(p.o.rowHeight, 16)
    T.eq(p.o.rowGap, 3)
end)

T.test("meter: a Thin Track row keeps hover, click and the popup at the row's top", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    ns.Meter.Set("main", "rowStyle", "thin")
    windowLeft(ns, 900)
    local p = ns.Meter.Panel("main")
    local r = p.rows[2]
    local unit = ns.Geometry.Px(p.content, 1)
    local hit = r.bar.__hitRect
    T.eq(math.floor(-hit[3] / unit + 0.5), 14, "the hit area reaches up to the row's top")
    T.eq(math.floor(-hit[4] / unit + 0.5), 3, "and down to its bottom")
    local bar = hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp.frame:IsShown(), "hover opens the breakdown")
    local _, rel, _, _, y = hp.frame:GetPoint(1)
    T.eq(rel, bar)
    T.eq(y, ns.Geometry.Px(hp.frame, 14), "the popup's top is level with the row's top, not the track's")
    bar:GetScript("OnLeave")(bar)
    bar:GetScript("OnMouseUp")(bar, "LeftButton")
    local details = ns.MeterDetails.Window()
    T.truthy((details and details.p.frame:IsShown()) or table.concat(fx.calls, ","):find("breakdown:main:2", 1, true),
        "a click opens the player's details")
end)

T.test("meter: the Row style control sits on Layout, Rows and sets the selected window", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    ns.Workspace.Open("meters")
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
    T.eq(rawget(ns.Meter.Instance("main").store, "rowStyle"), "full")
    T.eq(ns.Meter.Panel("main").o.rowStyle, "full")
    T.eq(ns.WorkspaceMeter.Specimen().o.rowStyle, "full", "the Settings Preview follows")
    ns.Workspace.Close()
end)

-- == Porcelain default (meter contract 4.3; ledger 1.9v item 3) ==

T.test("meter: Porcelain is the default material; a material the player set is kept", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    ns.Meter.Set("main", "rowStyle", "thin")
    local st, p = ns.Meter.Instance("main").store, ns.Meter.Panel("main")
    T.isnil(rawget(st, "material"), "not stored until set")
    T.eq(st.material, "Porcelain")
    T.eq(p.rows[1].bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain)
    T.eq(p.rows[1].bar.back:GetTexture(), ns.Media.Backs.Porcelain)
    ns.Meter.Set("main", "material", "SoftRelief")
    T.eq(rawget(st, "material"), "SoftRelief", "set, even to the old default, is kept")
    T.eq(p.rows[1].bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.SoftRelief)
    T.eq(p.rows[1].bar.back:GetTexture(), ns.Media.WHITE)
    ns.Meter.Apply()
    T.eq(rawget(ns.Meter.Instance("main").store, "material"), "SoftRelief", "kept over another Apply")
end)

T.test("meter: schema 4 lets the filled SoftRelief follow Porcelain from every earlier schema, once", function()
    local ns = load({ rows = ROWS })
    local L, F = ns.Layout, ns.Meter.FOLLOW
    T.truthy(L.SCHEMA >= 4)
    for _, v in ipairs({ 0, 1, 2, 3 }) do
        local filled = { schema = v ~= 0 and v or nil, material = "SoftRelief", support = 0.75, inherited = true }
        local glass = { schema = v ~= 0 and v or nil, material = "Glass", inherited = true }
        local lsm = { schema = v ~= 0 and v or nil, material = "lsm:Smooth", inherited = true }
        for _, st in ipairs({ filled, glass, lsm }) do L.Migrate(st, F) end
        T.isnil(rawget(filled, "material"), "schema " .. v .. ": the filled SoftRelief follows")
        T.eq(filled.support, 0.75, "schema " .. v .. ": other values kept")
        T.eq(glass.material, "Glass", "schema " .. v .. ": a chosen material kept")
        T.eq(lsm.material, "lsm:Smooth", "schema " .. v .. ": a SharedMedia bar kept")
        T.eq(filled.schema, L.SCHEMA)
        local again = rawCopy(filled)
        L.Migrate(filled, F)
        T.truthy(sameRaw(filled, again), "schema " .. v .. ": a second run changes nothing")
    end
    ns.mod.db.instances = { meter_main = { schema = 3, material = "SoftRelief", rowStyle = "thin", inherited = true } }
    ns.Meter.Apply()
    T.eq(ns.Meter.Instance("main").store.material, "Porcelain", "the owner's stored SoftRelief now draws Porcelain")
end)

T.test("meter: a gradient window keeps its gradient as built under the default Porcelain", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    look009(ns)
    ns.Meter.Set("main", "barColor", "gradient")
    local bar = ns.Meter.Panel("main").rows[1].bar
    T.eq(bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.SoftRelief, "no Porcelain gradient is invented")
    T.eq(bar.back:GetTexture(), ns.Media.WHITE)
    ns.Meter.Set("main", "barColor", "class")
    T.eq(bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain)
end)

-- == Responsive Thin Track (owner and graphics partnership, 2026-12-07 night) ==

T.test("meter: each row setting relays the rows at once; text sizes never follow the row height", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    ns.Meter.Set("main", "rowStyle", "thin")
    local inst = ns.Meter.Instance("main")
    local p, st = inst.p, inst.store
    T.eq(p.o.trackTop .. "+" .. p.o.trackHeight, "14+5", "the reference")
    ns.Meter.Set("main", "trackHeight", 6)
    T.eq(rawget(st, "trackHeight"), 6, "stored per window")
    T.eq(p.o.trackTop .. "+" .. p.o.trackHeight, "13+6", "taller track, same 3 px bottom inset")
    T.eq(p.rows[1].lift, 13, "the row moved at once")
    ns.Meter.Set("main", "rowHeight", 30)
    T.eq(p.o.trackTop .. "+" .. p.o.trackHeight, "21+6", "30 - 3 - 6")
    T.eq(p.o.textCenter, 11, "text centered in 0..21, half up")
    T.eq(p.o.textSize, 11, "the name size is not scaled with the row")
    T.eq(p.o.valueSize, 10, "nor the value size")
    ns.Meter.Set("main", "rowGap", 0)
    local _, _, _, _, y1 = p.rows[1].bar:GetPoint(1)
    local _, _, _, _, y2 = p.rows[2].bar:GetPoint(1)
    T.eq(math.floor((y1 - y2) / ns.Geometry.Px(p.content, 1) + 0.5), 30, "zero spacing: pitch is the row")
    ns.Meter.Set("main", "valueSize", 14)
    local _, size = p.rows[1].value:GetFont()
    local _, nameSize = p.rows[1].name:GetFont()
    T.truthy(size ~= nameSize, "value and name sizes apart")
    ns.Meter.Set("main", "rowStyle", "full")
    T.eq(p.rows[1].lift, 0, "Full Row: the bar is the row")
    local f = p.frame
    f:SetScale(5 / 6)
    ns.Meter.Layout(inst)
    T.eq(p.o.rowHeight, 25, "scale relays at once")
    ns.Meter.Set("main", "rowStyle", "thin")
    T.eq(p.o.trackTop .. "+" .. p.o.trackHeight, "18+5", "ends 21 x 5/6 = 17.5 and 27 x 5/6 = 22.5 snap to 18 and 23")
end)

T.test("meter: a stored text size stays the player's for name and value until the value size is set", function()
    local ns = load({ rows = ROWS })
    ns.mod.db.instances = { meter_main = { schema = ns.Layout.SCHEMA, textSize = 13, inherited = true } }
    ns.Meter.Apply()
    local st, p = ns.Meter.Instance("main").store, ns.Meter.Panel("main")
    T.eq(st.textSize, 13)
    T.isnil(rawget(st, "valueSize"), "not stored")
    T.eq(st.valueSize, 13, "the stored text size, not the curated 10")
    T.eq(p.o.valueSize, 13)
    ns.Meter.Set("main", "valueSize", 9)
    T.eq(p.o.valueSize, 9, "set apart")
    T.eq(p.o.textSize, 13, "the name keeps its size")
    ns.Meter.ResetPart("main", "content")
    T.eq(st.textSize, 12, "a content reset gives the curated name size")
    T.eq(st.valueSize, 12, "and the curated value size")

    -- A window with no stored text size takes the curated pair.
    local ns2 = load({ rows = ROWS })
    ns2.Meter.Apply()
    local p2 = ns2.Meter.Panel("main")
    T.eq(p2.o.textSize .. "/" .. p2.o.valueSize, "12/12")
end)

T.test("meter: Track height sits beside the row controls on Layout; row text sizes are on Appearance, Fonts", function()
    local ns = load({ rows = rowsOf(10) })
    ns.Meter.Apply()
    ns.Meter.Set("main", "rowStyle", "thin")
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local function labels()
        local found = {}
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.label then found[T.label(c)] = c end
            end
        end
        return found
    end
    ns.Workspace.SelectTab(4)
    local fonts = labels()
    T.truthy(fonts["Row text size"], "Row text size on Appearance")
    T.falsy(fonts["Text element"], "no element list (ledger 1.9af)")
    ns.Controls.Set(fonts["Value text size"], 14)
    T.eq(rawget(ns.Meter.Instance("main").store, "valueSize"), 14, "the value text size")
    ns.Workspace.SelectTab(2)
    local found = labels()
    for _, label in ipairs({ "Row height", "Row spacing", "Track height" }) do
        T.truthy(found[label], label .. " on Layout")
    end
    ns.Controls.Set(found["Track height"], 7)
    T.eq(ns.Meter.Panel("main").o.trackHeight, 7)
    T.eq(ns.WorkspaceMeter.Specimen().o.trackHeight, 7, "the Settings Preview follows")
    ns.Workspace.Close()
end)

T.test("meter: a stored Support resolves through the Porcelain track rule; Overall dims every layer", function()
    local ns = load({ rows = ROWS })
    ns.mod.db.instances = { meter_main = { schema = ns.Layout.SCHEMA, support = 0.75, rowStyle = "thin", inherited = true } }
    ns.Meter.Apply()
    local bar = ns.Meter.Panel("main").rows[1].bar
    local _, _, _, ta = bar.back:GetVertexColor()
    T.near(ta, 0.75 / 0.8, 1e-9, "the owner's 75% draws the track at 0.9375, nothing migrated")
    T.eq(rawget(ns.Meter.Instance("main").store, "support"), 0.75)
    ns.Meter.Set("main", "overall", 0.5)
    _, _, _, ta = bar.back:GetVertexColor()
    T.near(ta, 0.75 / 0.8 * 0.5, 1e-9, "Overall times the role")
    T.near(ns.Meter.Panel("main").o.background, 0.4, 1e-9, "Overall on the body too")
end)

-- == Personal Readout and the hover header (meter contract 4.2, 5) ==

local function readoutRows(extra)
    local rows = {
        { rank = 1, name = "Pinno", class = "MAGE", amount = 1420, isMine = true },
        { rank = 2, name = "Kael", class = "PRIEST", amount = 580 },
    }
    for k, v in pairs(extra or {}) do rows[k] = v end
    return rows
end

local function anchorY(fs) local _, _, _, _, y = fs:GetPoint(1) return y end

T.test("meter: the Personal Readout is the default header, laid out from the contract's tokens at 0.64 and 0.5333", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local st = inst.store
    T.isnil(rawget(st, "headerStyle"), "not stored until set")
    T.eq(st.headerStyle, "totals", "Study 038's totals strip by default")
    look009(ns)
    for _, s in ipairs({ 1, 0.5333 / 0.64 }) do
        local p = inst.p
        p.frame:SetScale(s)
        ns.Meter.Layout(inst)
        local L, G = ns.Layout, ns.Geometry
        local R = ns.Meter.ReadoutGeometry(st)
        T.eq(R.caption .. "/" .. R.amount .. "/" .. R.shareCaption .. "/" .. R.share .. "/" .. R.separator .. "/" .. R.height,
            "13/48/13/48/54/60", "captions on one baseline, values on one baseline; separator and height at the curated sizes")
        local f, o, r = p.frame, p.o, p.readout
        local hairline = ns.Construct.PanelTop(o.preset, o) - o.pad
        T.eq(o.lead, L.Px(60, s), s .. ": 60 reserved")
        T.eq(ns.Panel.Top(p), ns.Construct.PanelTop(o.preset, o) + L.Px(60, s), s .. ": rows start under it")
        local function center(part)
            local size = math.max(4, L.Px(R.sizes[part], s))
            return hairline + L.Px(R[part], s) - math.floor(size * ns.Meter.BASELINE_DROP + 0.5), size
        end
        for _, c in ipairs({ { r.caption, "caption", "LEFT", "TOPLEFT" }, { r.amount, "amount", "LEFT", "TOPLEFT" },
                             { r.shareCaption, "shareCaption", "RIGHT", "TOPRIGHT" }, { r.share, "share", "RIGHT", "TOPRIGHT" } }) do
            local point, rel, relPoint, x, y = c[1]:GetPoint(1)
            local want, size = center(c[2])
            T.eq(point .. ">" .. relPoint, c[3] .. ">" .. c[4], s .. " " .. c[2])
            T.eq(rel, f)
            T.eq(x, (c[3] == "LEFT" and 1 or -1) * G.Px(f, o.pad), s .. " " .. c[2] .. ": content edge")
            T.eq(y, -G.Px(f, want), s .. " " .. c[2] .. ": baseline " .. R[c[2]])
            local _, px = c[1]:GetFont()
            T.truthy(px ~= nil, s .. " " .. c[2] .. " sized " .. size)
        end
        local sep = r.view.last[r.view.jk.separator]
        T.eq(sep.y, hairline + L.Px(54, s), s .. ": separator at 54")
        T.eq(sep.h, 2, s .. ": 2 physical px at every scale")
        T.eq(sep.w, p.w - 2 * o.pad, s .. ": full content width")
        T.near(sep.alpha, 0.58, 1e-9, s .. ": accent at 58%")
    end
end)

T.test("meter: the readout's amount goes through the setter; the share hides with its caption unless every amount is plain", function()
    local secretMine = readoutRows({ [1] = { rank = 1, name = "Pinno", class = "MAGE", amount = stub.Secret(1420), isMine = true } })
    local ns = load({ rows = secretMine })
    ns.Meter.Apply()
    look009(ns)
    local p = ns.Meter.Panel("main")
    local r = p.readout
    local lead, y = p.o.lead, anchorY(r.caption)
    T.truthy(r.amount:IsShown(), "the amount shows")
    T.falsy(r.share:IsShown(), "secret own amount: no share")
    T.falsy(r.shareCaption:IsShown(), "and no caption")
    T.eq(p.o.lead, lead)

    local ns2 = load({ rows = readoutRows({ [2] = { rank = 2, name = "Kael", class = "PRIEST", amount = stub.Secret(580) } }) })
    ns2.Meter.Apply()
    look009(ns2)
    local r2 = ns2.Meter.Panel("main").readout
    T.eq(stub.Text(r2.amount), "1.4K", "the plain amount formatted")
    T.falsy(r2.share:IsShown() or r2.shareCaption:IsShown(), "another row secret: no share")

    local ns3 = load({ rows = readoutRows() })
    ns3.Meter.Apply()
    look009(ns3)
    local p3 = ns3.Meter.Panel("main")
    T.truthy(p3.readout.share:IsShown() and p3.readout.shareCaption:IsShown(), "all plain: shown")
    T.eq(stub.Text(p3.readout.share), "71.0%", "1420 of 2000")
    T.eq(anchorY(p3.readout.caption), y, "the same geometry either way")

    local ns4 = load({ rows = { { rank = 1, name = "Kael", class = "PRIEST", amount = 580 } } })
    ns4.Meter.Apply()
    look009(ns4)
    local r4 = ns4.Meter.Panel("main").readout
    T.eq(stub.Text(r4.amount), "", "no own row: no amount, no invented zero")
    T.falsy(r4.share:IsShown() or r4.shareCaption:IsShown())
    T.truthy(r4.caption:IsShown(), "the caption keeps its place")
    T.eq(ns4.Meter.Panel("main").o.lead, lead, "geometry reserved")
end)

T.test("meter: the readout keeps its curated faces; the header and numbers fonts are the header's and rows' (ledger 1.9af)", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local r = inst.p.readout
    local faces, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...) faces[fs] = key; return font(fs, key, ...) end
    ns.Meter.Layout(inst)
    T.eq(faces[r.caption], ns.Style.TYPE.heading.font, "default caption face")
    T.eq(faces[r.shareCaption], ns.Style.TYPE.heading.font, "default share caption face")
    T.eq(faces[r.amount], ns.Style.TYPE.numbers.font, "default amount face")
    T.eq(faces[r.share], ns.Style.TYPE.numbers.font, "default share face")
    ns.Meter.Set("main", "titleFont", "TitleProbe")
    ns.Meter.Set("main", "numberFont", "NumberProbe")
    ns.Meter.Layout(inst)
    ns.Render.Font = font
    T.eq(faces[r.caption], ns.Style.TYPE.heading.font, "caption keeps its face")
    T.eq(faces[r.shareCaption], ns.Style.TYPE.heading.font, "share caption keeps its face")
    T.eq(faces[r.amount], ns.Style.TYPE.numbers.font, "amount keeps its face")
    T.eq(faces[r.share], ns.Style.TYPE.numbers.font, "share keeps its face")
    T.eq(faces[inst.p.title], "TitleProbe", "the title takes the header font")
end)

T.test("meter: the hover header fades its texts over 180 ms from where they are; rows and the readout never move", function()
    local ns, fx = load({ rows = readoutRows(), settings = { ["meter.header"] = "hover" } })
    local fades = {}
    local fade = ns.Daylight.Fade
    ns.Daylight.Fade = function(region, alpha, speed) fades[#fades + 1] = { region, alpha, speed }; return fade(region, alpha, speed) end
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local p = inst.p
    local rowY, readY = anchorY(p.rows[1].bar), anchorY(p.readout.amount)
    for _, r in ipairs({ p.title, p.fightButton, p.close }) do
        T.eq(r:GetAlpha(), 0, "built at rest, hidden at once")
        for _, f in ipairs(fades) do T.truthy(f[1] ~= r, "no fade at build") end
    end
    local n = #fades
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    T.eq(#fades, n + 3, "title, fight label and close")
    for i = n + 1, n + 3 do T.eq(fades[i][2], 1); T.eq(fades[i][3], 0.18, "over 180 ms") end
    T.eq(fades[n + 1][1], p.title)
    ns.Meter.HeaderHover(inst)
    T.eq(#fades, n + 3, "no new fade while the target holds: nothing runs at rest")
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    T.eq(fades[#fades][2], 0, "leaving retargets to 0; Daylight UI's fade starts from the displayed alpha")
    T.eq(anchorY(p.rows[1].bar), rowY, "rows stationary")
    T.eq(anchorY(p.readout.amount), readY, "readout stationary")
    T.truthy(p.readout.amount:IsShown(), "readout visible")

    ns.Daylight.MotionOn = function() return false end
    p.frame.__over = true
    n = #fades
    ns.Meter.HeaderHover(inst)
    T.eq(#fades, n, "motion off: no fade")
    T.eq(p.title:GetAlpha(), 1, "set at once")
    fx.settings["meter.header"] = "always"
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    T.eq(p.title:GetAlpha(), 1, "always: shown")
end)

T.test("meter: Standard Band is today's header; a chosen header style is kept; the control is on Content", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local p = inst.p
    ns.Meter.Set("main", "headerStyle", "band")
    T.eq(rawget(inst.store, "headerStyle"), "band")
    T.eq(p.o.lead, 0, "no readout height")
    T.eq(ns.Panel.Top(p), ns.Construct.PanelTop(p.o.preset, p.o), "rows where they always started")
    T.falsy(p.readout.amount:IsShown() or p.readout.caption:IsShown(), "readout hidden")
    T.isnil(next(p.readout.view.jk) and p.readout.view.jk.separator:IsShown() or nil, "no separator")
    local _, _, _, x, y = p.title:GetPoint(1)
    T.eq(x, ns.Geometry.Px(p.frame, p.o.pad + 2))
    T.eq(y, -ns.Geometry.Px(p.frame, ns.Panel.Header(p) / 2), "the title centered in the resolved header, as built")
    ns.Meter.Apply()
    T.eq(ns.Meter.Instance("main").store.headerStyle, "band", "kept")
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(3)
    local control
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == "Header style" then control = c end
        end
    end
    T.truthy(control, "Header style on Content")
    ns.Controls.Set(control, "readout")
    T.eq(p.o.lead, 60)
    T.eq(ns.WorkspaceMeter.Specimen().o.lead, ns.Meter.ReadoutLead(inst.store, ns.Layout.Scale(ns.WorkspaceMeter.Specimen().frame)))
    ns.Workspace.Close()
end)

-- == Owner corrections (2026-12-07 late night) ==

T.test("meter: each readout text size is the player's; the readout's height follows them at once", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local p, st = inst.p, inst.store
    for _, k in ipairs({ "captionSize", "amountSize", "shareCaptionSize", "shareSize" }) do
        T.isnil(rawget(st, k), k .. " follows its curated default")
    end
    T.eq(st.captionSize .. "/" .. st.amountSize .. "/" .. st.shareCaptionSize .. "/" .. st.shareSize, "9/38/9/25",
        "the contract's readout tokens")
    local capY = anchorY(p.readout.caption)
    ns.Meter.Set("main", "amountSize", 50)
    T.eq(p.o.lead, 72, "12 px more amount: the reserved height grows by 12")
    T.eq(anchorY(p.readout.caption), capY, "the label above it stays")
    local _, size = p.readout.amount:GetFont()
    T.truthy(size ~= nil)
    ns.Meter.Set("main", "shareSize", 60)
    local G = ns.Meter.ReadoutGeometry(st)
    T.eq(G.share, G.amount, "the share on the amount's baseline")
    T.eq(G.separator, G.amount + 6, "the rule under the values' baseline")
    T.eq(p.o.lead, G.height)
    T.truthy(G.share < G.separator and G.amount < G.separator, "nothing crosses the rule")
    ns.Meter.Set("main", "rowHeight", 40)
    T.eq(st.amountSize, 50, "a chosen size is never scaled with the rows")
    ns.Meter.Set("main", "captionSize", 2)
    T.truthy(ns.Meter.ReadoutGeometry(st).caption >= 5, "a tiny label still sits under the band")
end)

T.test("meter: corner legs and weights are followed settings; schema 5 drops the filled 15 and 10", function()
    local ns = load({ rows = ROWS })
    local L, F = ns.Layout, ns.Meter.FOLLOW
    T.truthy(L.SCHEMA >= 5)
    local old = { schema = 4, primaryV = 15, secondaryV = 10, inherited = true }
    local mine = { schema = 4, primaryV = 22, secondaryV = 6, inherited = true }
    L.Migrate(old, F)
    L.Migrate(mine, F)
    T.isnil(rawget(old, "primaryV"))
    T.isnil(rawget(old, "secondaryV"))
    T.eq(mine.primaryV .. "/" .. mine.secondaryV, "22/6", "the player's legs kept")
    ns.mod.db.instances = { meter_main = old }
    ns.Meter.Apply()
    look009(ns)
    local p = ns.Meter.Panel("main")
    local st = ns.Meter.Instance("main").store
    T.eq(st.cornerWeight .. "/" .. st.cornerWeight2, "2/2", "curated 2/2 (ledger 1.9ae)")
    for _, it in pairs(p.art.last) do T.eq(math.min(it.w, it.h), 2, "every corner stroke 2 px") end
    ns.Meter.Set("main", "cornerWeight", 5)
    ns.Meter.Set("main", "primaryV", 30)
    local found
    for _, it in pairs(p.art.last) do if it.w == 5 and it.h == 30 + 4 then found = true end end
    T.truthy(found, "a 5 px primary leg 34 px long (30 + the reference 4)")
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    local seen = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.label then seen[T.label(c)] = true end end
    end
    for _, l in ipairs({ "Primary reach", "Primary corner length", "Secondary corner length", "Primary corner weight",
                         "Secondary corner weight" }) do T.truthy(seen[l], l .. " on Appearance") end
    ns.Workspace.Close()
end)

T.test("meter: details and hover windows draw 2/2 interior corners, Settings its own shell (ledger 1.9ae, D16)", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    withDetailsData(fx)
    ns.Meter.Apply()
    look009(ns)
    local function twoByTwo(p, name)
        local n = 0
        for _, it in pairs(p.art.last) do
            n = n + 1
            T.eq(math.min(it.w, it.h), 2, name .. ": 2 px")
            T.truthy(it.x >= 0 and it.y >= 0 and it.x + it.w <= p.w and it.y + it.h <= p.h, name .. ": inside")
        end
        T.eq(n, 4, name .. ": two corners, a leg and a foot each")
    end
    windowLeft(ns, 900)
    hoverRow(ns, 2)
    twoByTwo(ns.MeterHover.Panel(), "hover")
    clickRow(ns, 2)
    twoByTwo(ns.MeterDetails.Window().p, "details")
    ns.Workspace.Open("meters")
    T.isnil(next(ns.Workspace.Window().p.art.jk), "Settings: no panel corners under its own shell")
    ns.Workspace.Close()
end)

T.test("meter: the Settings Preview shows three rows with yours first, and the readout's amount and share", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    ns.Meter.Set("main", "headerStyle", "readout")
    ns.Workspace.Open("meters")
    local sp = ns.WorkspaceMeter.Specimen()
    T.eq(#ns.WorkspaceMeter.FIXTURE, 3)
    T.eq(#ns.WorkspaceThreat.FIXTURE, 3)
    T.eq(ns.WorkspaceMeter.FIXTURE[1].isMine, true, "yours first")
    T.eq(ns.WorkspaceThreat.FIXTURE[1][4], true, "threat: yours first")
    T.truthy(stub.Text(sp.readout.amount) ~= "", "an amount")
    T.truthy(sp.readout.share:IsShown() and sp.readout.shareCaption:IsShown(), "and a share")
    ns.Workspace.Open("threat")
    local tsp = ns.WorkspaceThreat.Specimen()
    T.eq(stub.Text(tsp.rows[1].name), "Pinno", "threat: yours on top")
    local a = ns.Style.PANEL.accent
    local r, g, b = tsp.rows[1].value:GetTextColor()
    T.eq(r .. "," .. g .. "," .. b, a[1] .. "," .. a[2] .. "," .. a[3], "your number in the accent")
    ns.Workspace.Close()
end)

T.test("meter details: the rows take the meter window's Thin Track and Porcelain; columns and icons keep their places", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    ns.Meter.Set("main", "rowStyle", "thin")
    clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    local mp = ns.Meter.Panel("main")
    T.eq(w.table.o.rowStyle, "thin")
    T.eq(w.table.o.rowHeight, mp.o.rowHeight, "the meter's row height")
    T.eq(w.table.o.rowGap, mp.o.rowGap)
    local r = w.table.rows[1]
    T.eq(r.lift, mp.o.trackTop, "the bar is the track")
    T.eq(r.bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain)
    local _, _, _, ix, iy = r.icon:GetPoint(1)
    local _, _, _, bx = r.bar:GetPoint(1)
    T.truthy(bx > ix, "the icon left of the bar")
    T.eq(select(3, r.cells[1]:GetPoint(1)), "TOPLEFT", "cells sit above the track")
    T.eq(w.side.o.rowStyle, "thin", "the player list too")
    ns.Meter.Set("main", "rowStyle", "full")
    ns.MeterDetails.Layout()
    T.eq(w.table.rows[1].lift, 0, "Full Row follows")
end)

T.test("meter: the shared close control and the responsive header", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local p = inst.p
    local c = p.closeCtl
    local ink = math.floor(ns.Controls.CLOSE.ink * ns.Layout.PxPerUnit() + 0.5)
    T.eq(c.rect.glyph, ink, "the ink follows the UI scale (test_controls holds 10 px at the reference)")
    T.eq(ns.Panel.Header(p), 24, "the header resolves to 24 at 0.64 (was a fixed 18)")
    T.eq(c.rect.w, math.floor(ns.Controls.CLOSE.area * ns.Layout.PxPerUnit() + 0.5), "the cell is the full area wide")
    T.eq(c.rect.h, 24, "and no taller than the 24 px header")
    T.eq(c.rect.right, p.o.pad, "its right edge at the window's padding")
    local point, rel, relPoint = p.fightButton:GetPoint(1)
    T.eq(rel, p.close, "the fight label sits left of the close area")
    T.eq(point .. ">" .. relPoint, "RIGHT>LEFT", "never overlapping it")

    -- Large text: the header grows; nothing is compressed; the stored height stays.
    ns.Meter.Set("main", "titleSize", 20)
    T.eq(ns.Panel.Header(p), math.ceil(20 + 2 * (20 * 3.5 / 11 + 3) - 1e-6), "grown to the title")
    T.isnil(rawget(inst.store, "header"), "nothing stored")
    T.eq(inst.store.header, ns.Panel.Header(p), "an untouched Header height reads the header shown")
    T.eq(c.rect.glyph, ink, "the ink ignores the window's text sizes")
    T.eq(ns.Panel.Top(p), ns.Panel.Header(p) + 2 + 2 + p.o.pad + p.o.lead, "ledge, hairline, readout and rows follow it")
    local _, _, _, _, ty = p.title:GetPoint(1)
    T.eq(ty, -ns.Geometry.Px(p.frame, ns.Panel.Header(p) / 2), "the title centered")
    ns.Meter.Set("main", "header", 40)
    T.eq(ns.Panel.Header(p), 40, "a taller stored header is the player's choice")

    -- Hover: the header's height never changes while its contents fade.
    local h = ns.Panel.Header(p)
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    T.eq(ns.Panel.Header(p), h)

    -- The accent on hover, #BBBBBB at rest (test_controls holds the colors and the motion).
    ns.API.MotionOn = function() return false end
    c.frame:GetScript("OnEnter")(c.frame)
    T.rgb(c.color, ns.Style.Accent(), "the accent on hover")
    c.frame:GetScript("OnLeave")(c.frame)
    T.rgb(c.color, ns.Style.CLOSE.rest, "#BBBBBB at rest")
    c.frame:GetScript("OnClick")(c.frame)
    T.falsy(p.frame:IsShown(), "close still hides the window")
end)

T.test("meter: a set Header height is the header's height, never below its contents; untouched keeps the curated header", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local p, C = inst.p, ns.Construct
    ns.Meter.Set("main", "titleSize", 20)
    local curated = math.ceil(20 + 2 * (20 * 3.5 / 11 + 3) - 1e-6)
    T.eq(ns.Panel.Header(p), curated, "untouched: the curated header, as before")
    T.eq(p.o.headerRule, "auto")
    T.eq(C.HeaderFloor(p.o.preset, p.o), 20 + 2 * 2, "the floor: the title and the corner's weight on both sides")

    -- Above the floor: exactly the set height, the title centered in it.
    ns.Meter.Set("main", "header", 30)
    T.eq(p.o.headerRule, "set")
    T.eq(ns.Panel.Header(p), 30, "the set height applies exactly")
    local _, _, _, _, ty = p.title:GetPoint(1)
    T.eq(ty, -ns.Geometry.Px(p.frame, 15), "the title centered: the room split evenly")
    T.eq(ns.Panel.Top(p), 30 + 2 + 2 + p.o.pad + p.o.lead, "ledge, hairline, readout and rows follow it")

    -- Below the floor: clamped to it; the stored value stays the player's.
    ns.Meter.Set("main", "header", 20)
    T.eq(ns.Panel.Header(p), 24, "clamped to the floor")
    T.eq(rawget(inst.store, "header"), 20, "the stored height kept")
    ns.Meter.Set("main", "titleSize", 11)
    T.eq(ns.Panel.Header(p), 20, "a smaller title lets the set height apply")

    -- The owner's case: 23 around an 18 px title.
    ns.Meter.Set("main", "titleSize", 18)
    ns.Meter.Set("main", "header", 23)
    T.eq(ns.Panel.Header(p), 23, "over the floor of 18 + 2 x 2: the set height, down from the curated 36")

    -- Reset content: the header follows the curated one again.
    ns.Meter.ResetPart("main", "content")
    T.isnil(rawget(inst.store, "header"))
    T.eq(ns.Panel.Header(p), 24, "curated at the default title")
end)

T.test("meter: schema 6 drops the filled header 18 and keeps a set one", function()
    local ns = load({ rows = ROWS })
    local L, F = ns.Layout, ns.Meter.FOLLOW
    T.truthy(L.SCHEMA >= 6)
    local filled = { schema = 5, header = 18, inherited = true }
    local mine = { schema = 5, header = 23, inherited = true }
    L.Migrate(filled, F)
    L.Migrate(mine, F)
    T.isnil(rawget(filled, "header"), "the filled 18 follows the curated header")
    T.eq(rawget(mine, "header"), 23, "the player's height kept")
    local tf = { schema = 5, header = 18 }
    L.Migrate(tf, ns.Threat.FOLLOW)
    T.isnil(rawget(tf, "header"), "the threat window's too")
    ns.mod.db.instances = { meter_main = filled }
    ns.Meter.Apply()
    T.eq(ns.Panel.Header(ns.Meter.Panel("main")), 24, "identical to before: the curated 24")
end)

T.test("meter: every architectural window takes the shared header rule and interior corners; chat does not", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    withDetailsData(fx)
    ns.Meter.Apply()
    look009(ns)
    windowLeft(ns, 900)
    hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.eq(ns.Panel.Header(hp), 24, "hover popup")
    clickRow(ns, 2)
    local dp = ns.MeterDetails.Window().p
    T.eq(ns.Panel.Header(dp), math.max(dp.o.header, ns.Construct.HeaderNeed(dp.o.preset, dp.o)), "details: its 60 or more")
    ns.Workspace.Open("meters")
    local wp = ns.Workspace.Window().p
    T.eq(ns.Panel.Header(wp), ns.Style.SHEET.head, "Settings window: its head")
    for _, q in ipairs({ hp, dp, ns.Meter.Panel("main") }) do
        for _, it in pairs(q.art.last) do
            T.truthy(it.x >= 0 and it.y >= 0 and it.x + it.w <= q.w and it.y + it.h <= q.h, "corners inside the window")
        end
    end
    ns.Workspace.Close()
    T.eq(ns.Construct.HeaderHeight(nil, { header = 0, headerRule = "fixed" }), 0, "chat's fixed header is its own")
end)

-- == Text elements (settings contract 7.11.3; ledger 1.9ad) ==

-- Every Render.Font call while fn runs: font string -> { key, px, outline, shadow, styled }.
local function fontsDuring(ns, fn)
    local seen, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, px, style)
        seen[fs] = { key = key, px = px, outline = style and style.outline or "", shadow = style and style.shadow,
            styled = style ~= nil }
        return font(fs, key, px, style)
    end
    fn()
    ns.Render.Font = font
    return seen
end

local function rgb(fs) local r, g, b = fs:GetTextColor(); return ("%.4f,%.4f,%.4f"):format(r, g, b) end
local function hex(c) return ("%.4f,%.4f,%.4f"):format(c[1], c[2], c[3]) end

T.test("meter text: an untouched window draws every text at its curated default", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local p, st, S = inst.p, inst.store, ns.Style
    local s = ns.Layout.Scale(p.frame)
    local f = fontsDuring(ns, function() ns.Meter.Layout(inst) end)
    local px = function(v) return math.max(4, ns.Layout.Px(v, s)) end
    local r = p.totals
    local function is(fs, key, size, shadow, what)
        local v = f[fs]
        T.truthy(v, what .. " laid out")
        T.eq(v.key, key, what .. " font")
        T.eq(v.px, size, what .. " size")
        T.eq(v.outline, "", what .. " outline")
        T.eq(v.shadow, shadow, what .. " shadow")
    end
    is(p.title, S.TYPE.heading.font, px(11), true, "title")
    is(r.label, S.TYPE.heading.font, px(9), true, "your total label")
    is(r.amount, S.TYPE.numbers.font, px(13), true, "your total")
    is(r.shareLabel, S.TYPE.heading.font, px(9), true, "group share label")
    is(r.share, S.TYPE.numbers.font, px(13), true, "group share")
    is(p.rows[1].name, S.TYPE.body.font, px(12), true, "row name")
    is(p.rows[1].value, S.TYPE.numbers.font, px(12), true, "row value")
    is(p.fightButton.text, S.TYPE.body.font, px(11), nil, "fight label (keeps its own shadow, as built)")
    T.eq(p.o.titleSize, px(11), "the header holds the 11 px title")
    T.eq(rgb(p.title), hex(S.PANEL.text))
    T.eq(rgb(p.fightButton.text), hex(S.PANEL.dim))
    T.eq(rgb(r.label), hex(S.METER_RAIL.label))
    T.eq(rgb(r.amount), hex(S.METER_RAIL.value))
    T.eq(rgb(r.shareLabel), hex(S.METER_RAIL.label))
    T.eq(rgb(r.share), hex(S.METER_RAIL.value))
    T.eq(rgb(p.rows[1].name), hex(S.PANEL.text))
    T.eq(p.rows[1].name:GetText(), "1. Pinno", "rank and name stay one string")
    T.isnil(p.rows[1].rankText, "no rank drawn apart")
    T.isnil(rawget(st, "nameSize"), "no per-element keys")
end)

T.test("meter text: the familiar set applies to the texts it always did; the readout keeps its faces", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    look009(ns)
    local inst = ns.Meter.Instance("main")
    local p, S = inst.p, ns.Style
    local f = fontsDuring(ns, function()
        ns.Meter.Set("main", "titleFont", "HeadingProbe")
        ns.Meter.Set("main", "numberFont", "NumberProbe")
        ns.Meter.Set("main", "font", "TextProbe")
        ns.Meter.Set("main", "outline", "OUTLINE")
    end)
    local r = p.readout
    for fs, want in pairs({ [p.title] = "HeadingProbe", [p.fightButton.text] = "TextProbe",
        [p.rows[1].value] = "NumberProbe", [p.rows[1].name] = "TextProbe" }) do
        T.eq(f[fs].key, want)
    end
    for fs, want in pairs({ [r.caption] = S.TYPE.heading.font, [r.shareCaption] = S.TYPE.heading.font,
        [r.amount] = S.TYPE.numbers.font, [r.share] = S.TYPE.numbers.font }) do
        T.eq(f[fs].key, want, "the readout keeps its curated face")
    end
    T.eq(f[p.rows[1].name].outline, "OUTLINE", "the text outline")
    ns.Meter.Set("main", "titleSize", 15)
    local s = ns.Layout.Scale(p.frame)
    local _, title = p.title:GetFont()
    local _, fight = p.fightButton.text:GetFont()
    T.eq(title, fight, "title and fight label share the header text size")
    T.eq(p.o.titleSize, math.max(4, ns.Layout.Px(15, s)), "the header holds it")
    ns.Meter.Set("main", "captionSize", 14)
    local _, cap = r.caption:GetFont()
    T.eq(cap, ns.Geometry.Px(r.caption, ns.Layout.Px(14, s)), "the total label size")
end)

T.test("meter text: the rank number is part of the name, in the name's font, size and color", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    local row = p.rows[1]
    T.eq(row.name:GetText(), "1. Pinno", "one string")
    T.isnil(row.rankText)
    T.isnil(ns.Panel.SetRank, "no rank drawn apart")
    T.isnil(ns.Panel.RANK_GAP)
    T.isnil(ns.Meter.RankApart)
    ns.API.SettingInfo = function(scope, path)
        if scope == "InfoPanel" and path == "meter.nameColor" then return { type = "color", value = { 0, 1, 0 }, isDefault = false } end
    end
    ns.API.GetSetting = function(scope, path)
        if scope == "InfoPanel" and path == "meter.nameColorBy" then return "custom" end
        if scope == "InfoPanel" and path == "meter.nameColor" then return { 0, 1, 0 } end
    end
    ns.Meter.ForgetNameStyles()
    ns.Meter.Draw(ns.Meter.Instance("main"))
    T.eq(rgb(row.name), "0.0000,1.0000,0.0000", "rank and name take one color")
    ns.Meter.Set("main", "rank", false)
    ns.Meter.Draw(ns.Meter.Instance("main"))
    T.eq(row.name:GetText(), "Pinno")
end)

T.test("meter text: no per-element model is left (ledger 1.9af)", function()
    local ns = load({ rows = readoutRows() })
    T.isnil(ns.Meter.TEXT)
    T.isnil(ns.Threat.TEXT)
    T.isnil(ns.ChatPanel.TEXT)
    T.isnil(ns.Panel.TextSpec)
    T.isnil(ns.Panel.TextInherited)
    T.isnil(ns.Workspace.INHERIT)
    T.isnil(ns.MeterDetails.TextSources)
end)

T.test("meter text: the details lists draw on the meter's fonts, outlined, with its shadow", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    local f = fontsDuring(ns, function() clickRow(ns, 2) end)
    local w = ns.MeterDetails.Window()
    local r = w.table.rows[1]
    local st = ns.Meter.Instance("main").store
    T.eq(f[r.name].key, st.font)
    T.eq(f[r.name].outline, "OUTLINE", "over the meter's None: cream on a yellow bar cannot be read")
    T.eq(f[r.name].shadow, st.shadow)
    local cell
    for _, fs in ipairs(r.cells) do if fs:IsShown() then cell = fs break end end
    T.eq(f[cell].key, st.numberFont)
end)

T.test("meter text: opening Settings and walking every tab writes no saved value", function()
    local ns = load({ rows = readoutRows() })
    ns.mod.db.instances = { meter_main = oldStore(ns, { schema = ns.Layout.SCHEMA, background = 0.5, titleFont = "Mine",
        textSize = 13, captionSize = 12 }) }
    ns.Meter.Apply()
    ns.Threat.Apply()
    local before = rawCopy(ns.mod.db.instances)
    for _, module in ipairs({ "meters", "threat" }) do
        ns.Workspace.Open(module)
        local win = ns.Workspace.Window()
        for i = 1, #T.sections(win) do
            ns.Workspace.SelectTab(i)
            ns.Workspace.Refresh()
        end
        ns.Workspace.Close()
    end
    local after = ns.mod.db.instances
    for _, key in ipairs({ "meter_main", "threat" }) do
        T.truthy(sameRaw(before[key], after[key]), key .. ": every saved value as it was")
    end
    T.isnil(rawget(after, ns.MeterDetails.KEY), "Settings makes no details store")
end)

-- == Details window sizes on their own page (M14, D23) ==

local DETAIL_SIZES = {
    { "Details width", "w", 768, 900 }, { "Details height", "h", 528, 600 }, { "Player list width", "side", 204, 240 },
    { "Details header height", "title", 60, 70 }, { "Details name size", "nameSize", 22, 26 },
    { "Details footer height", "footer", 40, 48 }, { "Details tab height", "tabs", 24, 30 },
    { "Details tab width", "tabW", 84, 100 }, { "Details section gap", "gap", 8, 12 },
}

local function detailControls(ns)
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(6)
    local found = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local text = c and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
            if text then found[text] = c end
        end
    end
    return found
end

T.test("meter details sizes: each control reads, writes and resets its key and the open window follows", function()
    local ns, fx = load({ rows = ROWS })
    withDetailsData(fx)
    ns.Meter.Apply()
    local D = ns.MeterDetails
    local c = detailControls(ns)
    T.isnil(rawget(ns.mod.db.instances, D.KEY), "reading makes no store")
    for _, v in ipairs(DETAIL_SIZES) do
        T.truthy(c[v[1]], v[1] .. " is on the page")
        T.eq(c[v[1]].o.get(), v[3], v[1] .. " reads its default")
        T.truthy(c[v[1]].o.reset.isDefault(), v[1] .. ": no reset mark at the default")
    end
    clickRow(ns, 2)
    local w = D.Window()
    local s = ns.Layout.Scale(w.p.frame)
    for _, v in ipairs(DETAIL_SIZES) do
        ns.Controls.Set(c[v[1]], v[4])
        T.eq(rawget(ns.mod.db.instances[D.KEY], v[2]), v[4], v[1] .. " writes " .. v[2])
        T.eq(c[v[1]].o.get(), v[4], v[1] .. " reads it back")
        T.falsy(c[v[1]].o.reset.isDefault(), v[1] .. " shows its reset mark")
    end
    T.eq(w.p.o.w, ns.Layout.Px(900, s), "the open window follows the width")
    T.eq(w.p.o.h, ns.Layout.Px(600, s), "the open window follows the height")
    -- One control's own reset puts back that key only.
    c["Details width"].o.reset.run()
    T.eq(rawget(ns.mod.db.instances[D.KEY], "w"), 768, "width reset")
    T.eq(w.p.o.w, ns.Layout.Px(768, s), "the window follows the reset")
    T.eq(rawget(ns.mod.db.instances[D.KEY], "h"), 600, "height kept")
    -- The group reset puts every size back.
    local all = c["Reset details window sizes"]
    all.hit:GetScript("OnClick")(all.hit)
    for _, v in ipairs(DETAIL_SIZES) do
        T.eq(rawget(ns.mod.db.instances[D.KEY], v[2]), v[3], v[2] .. " reset")
    end
    T.eq(w.p.o.h, ns.Layout.Px(528, s), "the window follows the group reset")
    ns.Workspace.Close()
end)

T.test("meter details sizes: a size is clamped to its range, the grip's bounds for width and height", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local c = detailControls(ns)
    ns.Controls.Set(c["Details width"], 100)
    T.eq(rawget(ns.mod.db.instances[ns.MeterDetails.KEY], "w"), ns.MeterDetails.RANGES.w[1], "width floor")
    ns.Controls.Set(c["Details height"], 99999)
    T.eq(rawget(ns.mod.db.instances[ns.MeterDetails.KEY], "h"), ns.MeterDetails.RANGES.h[2], "height ceiling")
    ns.Workspace.Close()
end)

-- Another plugin's one-shot SettingChanged callback switches Daylight UI's piece back on while
-- PinnoUI's stand-in is being taken (its first take yields).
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

-- PinnoUI on Daylight UI's real info panel.
local function onInfoPanel()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true })
    return DUI, ns
end

T.test("meter: a yield during the first take is ended by turning the meter off and on (real info panel)", function()
    local DUI, ns = onInfoPanel()
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    DUI:Set("InfoPanel", "meter.enabled", true)
    backOnDuringTake(DUI, ns, "InfoPanel", "meter.enabled")
    ns.mod.db.meter.enabled = true
    ns.Meter.Apply()
    T.falsy(ns.Daylight.Meter.Held("main"), "the first take yielded")
    T.eq(DUI.API.GetSetting("InfoPanel", "meter.enabled"), true)
    ns.Meter.Apply()
    T.falsy(ns.Daylight.Meter.Held("main"), "the yield holds while the meter stays on")
    ns.mod.db.meter.enabled = false
    ns.Meter.Apply()
    ns.mod.db.meter.enabled = true
    ns.Meter.Apply()
    T.truthy(ns.Daylight.Meter.Held("main"), "taken again after off and on")
    T.eq(DUI.API.GetSetting("InfoPanel", "meter.enabled"), false)
end)
