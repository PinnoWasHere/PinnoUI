local stub = require("stub")

-- The experience bar's page in PenUltimate UI Settings (PenUltimateUI/Settings/WorkspaceXP.lua) on the real pinned
-- Daylight UI info panel: its tabs and controls, the missing rule that keeps the store unmade,
-- the bar's own settings written through XPBar.Set, its replacements for Daylight UI's XP rows
-- the stand-in makes unwritable (ledger 1.9ap, 1.9aq), its fade, Daylight UI's reputation bar
-- rows on their own tab, and the Settings Preview on the contract's fixture.

local TABS = { "General", "Layout", "Content", "Appearance", "Gains", "Visibility", "Reputation" }

-- The page's PenUltimate UI controls, by label, and the tab each sits on.
local OWN = {
    { "Width", 2 }, { "Height", 2 }, { "Scale %", 2 }, { "Lanes", 2 }, { "Reset position", 2 }, { "Reset size", 2 },
    { "Reset scale", 2 }, { "Right text", 3 }, { "Show XP from finished quests", 3 }, { "Font", 4 },
    { "Experience text size", 4 }, { "Experience bar color", 4 }, { "Custom experience color", 4 },
    { "Rested XP color", 4 }, { "Finished quests color", 4 }, { "Background color", 4 }, { "Background opacity", 4 },
    { "Fill edge", 4 }, { "Fill strength", 4 }, { "Look", 4 }, { "Border", 4 }, { "Border color", 4 },
    { "Custom border color", 4 }, { "Border opacity", 4 }, { "Border size", 4 }, { "Bloom", 4 }, { "Bloom color", 4 },
    { "Custom bloom color", 4 }, { "Bloom opacity", 4 }, { "Bloom softness", 4 }, { "Bloom spread", 4 }, { "Shadow", 4 },
    { "Shadow color", 4 }, { "Shadow opacity", 4 }, { "Shadow softness", 4 }, { "Shadow offset", 4 }, { "Ticks", 4 },
    { "Tick color", 4 }, { "Tick opacity", 4 }, { "Tick size", 4 }, { "Gain number color", 5 },
    { "Custom gain number color", 5 }, { "Gain number opacity", 5 }, { "Gain number size", 5 }, { "Flash color", 5 }, { "Custom flash color", 5 },
    { "Flash opacity", 5 }, { "Flash height %", 5 }, { "Light color", 5 }, { "Custom light color", 5 }, { "Light opacity", 5 },
    { "Light width %", 5 }, { "Reputation color", 5 }, { "Custom reputation color", 5 }, { "Glide (ms)", 6 }, { "Visible", 6 }, { "Opacity", 6 },
    { "Faded opacity", 6 }, { "Show on mouseover", 6 }, { "Show with a target", 6 }, { "Only enemies", 6 }, { "Delay", 6 },
}
local SWITCH = "PenUltimate UI experience bar"
local REP = 7

-- Daylight UI's reputation bar rows, in its order (DaylightUI_InfoPanel/Options.lua, Reputation).
local REP_ROWS = { "rep.enabled", "rep.orientation", "rep.width", "rep.height", "rep.showName", "rep.showText",
    "rep.showPercent", "rep.textSize", "rep.gradient", "rep.tipSide", "rep.shell.own", "rep.shell.borderPx",
    "rep.shell.cornerPx", "rep.shell.borderAlpha", "rep.shell.borderColor", "rep.shell.borderCustom", "rep.shell.shadowPx",
    "rep.shell.shadowColor", "rep.shell.shadowCustom", "rep.shell.glowPart", "rep.shell.glowColor", "rep.shell.glowCustom",
    "rep.shell.glowCustom2", "rep.shell.glowPx", "rep.shell.glowAlpha" }

-- Daylight UI's XP rows the bar's own controls replace while PenUltimate UI stands in.
local REPLACED = { "xp.banked", "xp.textSize", "xp.color", "xp.restedColor", "xp.bankedColor", "xp.fade.mode",
    "xp.fade.opacity", "xp.fade.alpha", "xp.fade.mouseover", "xp.fade.target", "xp.fade.targetEnemy", "xp.fade.delay" }

-- The game's XP, level and quest log, each call counted in calls.
local function game(calls)
    local function counted(name, f)
        return function(...)
            calls.n = calls.n + 1
            calls[name] = (calls[name] or 0) + 1
            return f(...)
        end
    end
    _G.UnitXP = counted("UnitXP", function() return 600 end)
    _G.UnitXPMax = counted("UnitXPMax", function() return 1000 end)
    _G.GetXPExhaustion = counted("GetXPExhaustion", function() return 200 end)
    _G.UnitLevel = counted("UnitLevel", function() return 52 end)
    _G.GetMaxPlayerLevel = counted("GetMaxPlayerLevel", function() return 60 end)
    _G.C_QuestLog = {
        GetNumQuestLogEntries = counted("GetNumQuestLogEntries", function() return 1, 1 end),
        GetInfo = counted("GetInfo", function() return { questID = 7, isHeader = false } end),
        IsComplete = counted("IsComplete", function() return true end),
        ReadyForTurnIn = counted("ReadyForTurnIn", function() return true end),
        IsFailed = counted("IsFailed", function() return false end),
    }
    _G.GetQuestLogRewardXP = counted("GetQuestLogRewardXP", function() return 150 end)
end

-- PenUltimate UI on Daylight UI's info panel after login. o.off: PenUltimate UI's bar switched off before
-- login, so the bar is never built and no store is made. o.store: a saved store to start from.
local function world(o)
    o = o or {}
    local calls = { n = 0 }
    game(calls)
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, login = false })
    ns.XPBar.DEFAULTS.look = "current"
    if o.off then ns.DEFAULTS.xp.enabled = false end
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    if o.store then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances[ns.XPBar.KEY] = o.store
    end
    return { DUI = DUI, ns = ns, calls = calls }
end

local function saved(ns)
    return { schema = ns.Layout.SCHEMA, w = 300, h = 12, home = { x = 0, y = -300 }, inherited = true, adopted = true }
end

local function store(ns) return ns.mod.db.instances and ns.mod.db.instances[ns.XPBar.KEY] end

local function openTab(ns, tab)
    ns.Workspace.Open("xp")
    ns.Workspace.SelectTab(math.max(tab - 1, 1))
    return ns.Workspace.Window()
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

-- The control labeled label on tab, with the tab open.
local function find(ns, tab, label)
    local win = openTab(ns, tab)
    if tab == 1 then return label == SWITCH and win.switch or nil end
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

-- Every control on every tab: { c, tab, label }.
local function every(ns)
    local out = {}
    ns.Workspace.Open("xp")
    local sw = ns.Workspace.Window().switch
    if sw then out[1] = { c = sw, tab = 1, label = SWITCH } end
    for tab = 2, #TABS do
        local win = openTab(ns, tab)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" then out[#out + 1] = { c = c, tab = tab, label = labelOf(c) } end
            end
        end
    end
    return out
end

local function off(c) return type(c.o.disabled) == "function" and c.o.disabled() == true end

local function drawn(list)
    local out = {}
    for _, it in ipairs(list or {}) do if type(it) == "table" and it.key then out[it.key] = it end end
    return out
end

-- == The page ==

T.test("xp page: registers as Experience bar and opens on each of its six tabs", function()
    local w = world()
    local ns = w.ns
    ns.Workspace.Open("xp")
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Experience bar")
    T.truthy(#(win.subtitle:GetText() or "") > 10, "a subtitle")
    T.truthy(win.switch and win.switch.frame:IsShown(), "its switch is in the header")
    T.eq(#T.sections(win), #TABS - 1, "six tabs; the switch is the header's")
    local sections = { "Size and scale, Lanes, Reset, Experience bar size", "Text, Bar, Tooltip, Experience bar", "Look, Fonts, Comic look, Text colors, Colors, Background, Border, Bloom, Shadow, Ticks, Accents, Experience bar look, Experience bar border and shadow, Bar animation",
        "Effects, Play in the preview, Gain number, Flash on the gained part, Light on a level up or reputation gain, Reputation on the bar, XP orbs",
        "Motion, Fade, Experience bar fade", "Reputation bar, Border and shadow" }
    for i = 2, #TABS do
        T.eq(T.sections(win)[i - 1].text:GetText(), TABS[i], "tab " .. i)
        win = openTab(ns, i)
        local titles = {}
        for _, row in ipairs(win.page.rows) do
            if row.section then titles[#titles + 1] = row.section.heading:GetText() end
        end
        T.eq(table.concat(titles, ", "), sections[i - 1], TABS[i] .. "'s sections")
    end
    ns.Workspace.Close()
end)

-- Study 036 B's ticks have their controls (D10); the labels switch and Daylight UI's text rows
-- stay without one (Q-022).
T.test("xp page: no control for labels or Daylight UI's text switches", function()
    local w = world()
    for _, e in ipairs(every(w.ns)) do
        local l = e.tab == REP and "" or (e.label or ""):lower()
        T.falsy(l:find("label", 1, true) or l:find("show text", 1, true) or l:find("show percent", 1, true),
            "tab " .. e.tab .. ": " .. tostring(e.label))
    end
    w.ns.Workspace.Close()
end)

-- == The missing rule ==

T.test("xp page: with no saved store every PenUltimate UI control reads what the bar would, and looking makes nothing", function()
    local w = world({ off = true })
    local ns = w.ns
    w.DUI:Set("InfoPanel", "xp.width", 300)
    w.DUI:Set("InfoPanel", "xp.textSize", 14)
    T.isnil(ns.XPBar.Bar(), "the bar was never built")
    T.isnil(store(ns), "no store")
    local resting = { ["Custom experience color"] = true, ["Fill strength"] = true,
        ["Custom bloom color"] = true, ["Custom gain number color"] = true, ["Custom flash color"] = true,
        ["Custom light color"] = true, ["Custom reputation color"] = true, ["Faded opacity"] = true,
        ["Show on mouseover"] = true, ["Show with a target"] = true, ["Only enemies"] = true, ["Delay"] = true }
    for _, own in ipairs(OWN) do
        local c = find(ns, own[2], own[1])
        T.truthy(c, own[1] .. " is on the page")
        T.eq(off(c), resting[own[1]] == true, own[1] .. " rests only as it does on the live bar")
    end
    T.eq(find(ns, 2, "Width").o.get(), math.floor(300 * ns.Layout.PxPerUnit() + 0.5), "Daylight UI's bar's width, as first use takes it")
    T.eq(find(ns, 4, "Experience text size").o.get(), 14, "and its text size")
    w.DUI:Set("InfoPanel", "xp.textSize", 16)
    T.eq(find(ns, 4, "Experience text size").o.get(), 16, "still followed until something is set")
    T.isnil(store(ns), "touring creates no store")
    ns.Controls.Set(find(ns, 2, "Height"), 24)
    T.eq(store(ns).h .. " " .. store(ns).tagSize, "24 16", "the first edit makes it, from what the page showed")
    w.DUI:Set("InfoPanel", "xp.textSize", 20)
    T.eq(find(ns, 4, "Experience text size").o.get(), 16, "and it stands from then")
    ns.Workspace.Close()
    T.eq(ns.Get("xp.enabled"), false, "the switch is untouched")
end)

T.test("xp page: a store made while the bar is off takes its spot when the bar is made", function()
    local w = world({ off = true })
    local ns = w.ns
    ns.Controls.Set(find(ns, 2, "Height"), 24)
    w.DUI.DB.Positions()["infopanel.xp"] = { 40, -120 }
    ns.Controls.Set(find(ns, 1, SWITCH), true)
    T.eq(store(ns).home.x .. " " .. store(ns).home.y, "40 -120", "where Daylight UI's bar stands then")
    T.eq(store(ns).h, 24, "at the height set before")
    ns.Workspace.Close()
end)

T.test("xp page: with a store, each PenUltimate UI control writes through XPBar.Set and the live bar follows", function()
    local w = world()
    local ns = w.ns
    local b = ns.XPBar.Bar()
    local st = store(ns)
    T.truthy(b and st, "the bar and its store")
    local keys = {}
    local set = ns.XPBar.Set
    ns.XPBar.Set = function(k, v) keys[#keys + 1] = k return set(k, v) end
    local font, seen = ns.Render.Font, nil
    ns.Render.Font = function(fs, key, ...) if fs == b.left then seen = key end return font(fs, key, ...) end
    local s = ns.Layout.Scale(b.frame)

    -- One color's swatch and the fade's own controls rest until One color and a fade are picked.
    -- Opacity stays live: it applies in every mode, as on Daylight UI's own row.

    local resting = { ["Custom experience color"] = true, ["Fill strength"] = true,
        ["Custom bloom color"] = true, ["Custom gain number color"] = true, ["Custom flash color"] = true,
        ["Custom light color"] = true, ["Custom reputation color"] = true, ["Faded opacity"] = true,
        ["Show on mouseover"] = true, ["Show with a target"] = true, ["Only enemies"] = true, ["Delay"] = true }
    for _, own in ipairs(OWN) do
        if not resting[own[1]] then T.falsy(off(find(ns, own[2], own[1])), own[1] .. " is live") end
    end

    ns.Controls.Set(find(ns, 2, "Width"), 600)
    T.eq(rawget(st, "w"), 600, "Width stored")
    T.eq(b.w, ns.Layout.Px(600, s), "the bar takes the width")
    ns.Controls.Set(find(ns, 2, "Height"), 24)
    T.eq(rawget(st, "h"), 24, "Height stored")
    T.eq(b.h, ns.Layout.Px(24, s), "the bar takes the height")
    ns.Controls.Set(find(ns, 2, "Lanes"), "split")
    T.eq(rawget(st, "lanes"), "split", "Lanes stored")
    T.truthy(drawn(b.list)["xp:rested"].h < b.h, "the rested lane takes its own row")
    ns.Controls.Set(find(ns, 3, "Right text"), "none")
    T.eq(rawget(st, "tagRight"), "none", "Right text stored")
    T.falsy(b.right:IsShown(), "no right tag")
    ns.Controls.Set(find(ns, 4, "Font"), "Pinline600")
    T.eq(rawget(st, "font"), "Pinline600", "Font stored")
    T.eq(seen, "Pinline600", "the tags take the font")
    ns.Controls.Set(find(ns, 4, "Fill edge"), false)
    T.eq(rawget(st, "edge"), false, "Fill edge stored")
    T.isnil(drawn(b.list)["xp:trace"], "no trace")
    local palette = b.palette
    T.truthy(off(find(ns, 4, "Fill strength")), "Fill strength rests on Chromatic Current")
    ns.Controls.Set(find(ns, 4, "Look"), "classic")
    T.falsy(off(find(ns, 4, "Fill strength")), "and takes input on Material C")
    ns.Controls.Set(find(ns, 4, "Fill strength"), 50)
    T.eq(rawget(st, "intensity"), 50, "Fill strength stored")
    T.truthy(b.palette ~= palette, "the colors resolved again")
    ns.Controls.Set(find(ns, 6, "Glide (ms)"), 400)
    T.eq(rawget(st, "glide"), 400, "Glide stored")
    T.eq(b.motion:Ms(), 400, "the motion takes the glide")

    -- The replacements (ledger 1.9ap, 1.9aq) and the background.

    local size
    ns.Render.Font = function(fs, key, px, ...) if fs == b.left then size = px end return font(fs, key, px, ...) end
    ns.Controls.Set(find(ns, 4, "Experience text size"), 14)
    T.eq(rawget(st, "tagSize"), 14, "Experience text size stored")
    T.eq(size, math.max(4, ns.Layout.Px(math.floor(14 * ns.Layout.PxPerUnit() + 0.5), s)), "the tags take it")
    ns.Controls.Set(find(ns, 4, "Experience bar color"), "class")
    T.eq(rawget(st, "color"), "class", "Experience bar color stored")
    -- Material C's Class color is the player's class color (the look was set above).
    T.eq(ns.Style.BytesHex(b.colors.earned), ns.Style.BytesHex(ns.Style.FloatBytes({ ns.Style.Color("class") })), "Class color")
    T.truthy(off(find(ns, 4, "Custom experience color")), "the custom color rests unless One color")
    ns.Controls.Set(find(ns, 4, "Experience bar color"), "custom")
    T.falsy(off(find(ns, 4, "Custom experience color")), "and takes input for One color")
    ns.Controls.Set(find(ns, 4, "Custom experience color"), { 1, 1, 1 })
    T.eq(ns.Style.BytesHex(b.colors.earned), "#FFFFFF", "Custom experience color drawn")
    ns.Controls.Set(find(ns, 4, "Rested XP color"), { 1, 0, 0 })
    T.eq(ns.Style.BytesHex(b.colors.rested), "#FF0000", "Rested XP color drawn")
    ns.Controls.Set(find(ns, 4, "Finished quests color"), { 0, 0, 1 })
    T.eq(ns.Style.BytesHex(b.colors.banked), "#0000FF", "Finished quests color drawn")
    ns.Controls.Set(find(ns, 3, "Show XP from finished quests"), false)
    T.eq(rawget(st, "banked"), false, "Show XP from finished quests stored")
    T.falsy(b.right:IsShown(), "no banked tag")
    T.truthy(off(find(ns, 4, "Finished quests color")), "its color rests while it is off, as in Daylight UI")
    ns.Controls.Set(find(ns, 4, "Background color"), { 0.2, 0.3, 0.4 })
    T.eq(ns.Style.BytesHex(b.colors.track), "#334D66", "Background color drawn")
    ns.Controls.Set(find(ns, 4, "Background opacity"), 40)
    T.near(rawget(st, "trackAlpha"), 0.4, 1e-9, "Background opacity stored 0..1")
    T.near(b.view.jk["xp:track"]:GetAlpha(), 0.4, 1e-9, "the track at 40%")
    ns.Controls.Set(find(ns, 4, "Fill strength"), 300)
    T.eq(rawget(st, "intensity"), 300, "Fill strength to 300")
    ns.Workspace.Close()
    ns.XPBar.Set, ns.Render.Font = set, font
    T.eq(table.concat(keys, ","), "w,h,lanes,tagRight,font,edge,look,intensity,glide,tagSize,color,color,customColor,"
        .. "restedColor,bankedColor,banked,trackColor,trackAlpha,intensity", "each through XPBar.Set")
end)

T.test("xp page: a followed key's reset removes its value; Width and Height reset to the reset size", function()
    local w = world()
    local ns = w.ns
    local b, st = ns.XPBar.Bar(), store(ns)
    local values = { { 2, "Lanes", "lanes", "split" }, { 3, "Right text", "tagRight", "rested" }, { 4, "Font", "font", "Pinline600" },
        { 4, "Fill edge", "edge", false }, { 4, "Fill strength", "intensity", 60 }, { 6, "Glide (ms)", "glide", 300 },
        { 3, "Show XP from finished quests", "banked", false }, { 4, "Experience text size", "tagSize", 14 },
        { 4, "Experience bar color", "color", "class" }, { 4, "Rested XP color", "restedColor", { 1, 0, 0 } },
        { 4, "Finished quests color", "bankedColor", { 0, 0, 1 } }, { 4, "Background color", "trackColor", { 0.2, 0.3, 0.4 } },
        { 4, "Background opacity", "trackAlpha", 40, 0.4 }, { 4, "Look", "look", "classic" },
        { 4, "Border", "border", false }, { 4, "Border color", "borderColor", "graphite" },
        { 4, "Border opacity", "borderAlpha", 50, 0.5 }, { 4, "Border size", "borderSize", 2 }, { 4, "Bloom", "bloom", true },
        { 4, "Bloom color", "bloomColor", "custom" }, { 4, "Bloom opacity", "bloomAlpha", 40, 0.4 },
        { 4, "Bloom softness", "bloomBlur", 4 }, { 4, "Bloom spread", "bloomSpread", 2 }, { 4, "Shadow", "shadow", false },
        { 4, "Shadow color", "shadowColor", { 1, 0, 0 } }, { 4, "Shadow opacity", "shadowAlpha", 30, 0.3 },
        { 4, "Shadow softness", "shadowBlur", 3 }, { 4, "Shadow offset", "shadowY", 4 }, { 4, "Ticks", "ticks", true },
        { 4, "Tick color", "tickColor", { 1, 1, 1 } }, { 4, "Tick opacity", "tickAlpha", 50, 0.5 },
        { 4, "Tick size", "tickSize", 2 },
        { 5, "Gain number color", "gainColor", "class" }, { 5, "Gain number opacity", "gainAlpha", 40, 0.4 }, { 5, "Gain number size", "gainSize", 20 },
        { 5, "Flash color", "flashColor", "class" }, { 5, "Flash opacity", "flashAlpha", 40, 0.4 }, { 5, "Flash height %", "flashSize", 50, 0.5 },
        { 5, "Light color", "sweepColor", "fill" }, { 5, "Light opacity", "sweepAlpha", 40, 0.4 }, { 5, "Light width %", "sweepSize", 50, 0.5 },
        { 5, "Reputation color", "repColor", "custom" } }
    local function show(v) return type(v) == "table" and table.concat(v, ",") or tostring(v) end
    ns.Controls.Set(find(ns, 4, "Experience bar color"), "custom")
    local custom = find(ns, 4, "Custom experience color")
    ns.Controls.Set(custom, { 1, 1, 1 })
    T.eq(show(rawget(st, "customColor")), "1,1,1", "Custom experience color stored")
    T.falsy(custom.o.reset.isDefault(), "its reset mark")
    custom.o.reset.run()
    T.isnil(rawget(st, "customColor"), "Custom experience color: the reset removes it")
    T.eq(show(st.customColor), show({ ns.Style.Color("accent") }), "and it follows the accent again")
    ns.XPBar.Reset("color")
    for _, v in ipairs(values) do
        local c = find(ns, v[1], v[2])
        ns.Controls.Set(c, v[4])
        local want = v[5] or v[4]
        if type(want) == "number" then T.near(rawget(st, v[3]), want, 1e-9, v[2] .. " stored")
        else T.eq(show(rawget(st, v[3])), show(want), v[2] .. " stored") end
        T.falsy(c.o.reset.isDefault(), v[2] .. " shows its reset mark")
        c.o.reset.run()
        T.isnil(rawget(st, v[3]), v[2] .. ": the reset removes the stored value")
        T.truthy(ns.Layout.Follows(st, v[3]), v[2] .. " follows its default again")
        T.truthy(c.o.reset.isDefault(), v[2] .. ": no mark once reset")
    end
    ns.Controls.Set(find(ns, 4, "Border color"), "class")
    T.truthy(off(find(ns, 4, "Custom border color")), "the border's own color rests while it takes the class's")
    ns.XPBar.Reset("borderColor")
    T.falsy(off(find(ns, 4, "Custom border color")), "and is live again")
    local s = ns.Layout.Scale(b.frame)
    local wide = ns.XPBar.DEFAULTS.w
    for _, v in ipairs({ { "Width", "w", 700, wide }, { "Height", "h", 30, 20 } }) do
        local c = find(ns, 2, v[1])
        ns.Controls.Set(c, v[3])
        c.o.reset.run()
        T.eq(rawget(st, v[2]), v[4], v[1] .. " back to the reset size, and stored")
    end
    T.eq(b.w .. "x" .. b.h, ns.Layout.Px(wide, s) .. "x" .. ns.Layout.Px(20, s), "the bar at the reset size")
    ns.Workspace.Close()
end)

T.test("xp page: the switch writes through the public setter, and a change made with the bar off is kept", function()
    local w = world()
    local ns = w.ns
    local publicSets, changes = {}, {}
    local meSet = ns.me.Set
    ns.me.Set = function(...) publicSets[#publicSets + 1] = tostring(select(2, ...)) .. "=" .. tostring(select(3, ...)) return meSet(...) end
    local h = ns.me.On("SettingChanged", function(scope, path, _, source)
        if scope == "PenUltimateUI" and path == "xp.enabled" then changes[#changes + 1] = path .. "@" .. tostring(source) end
    end)
    local sw = find(ns, 1, SWITCH)
    ns.Controls.Set(sw, false)
    T.eq(ns.Get("xp.enabled"), false, "off")
    T.falsy(ns.XPBar.StoodIn(), "the stand-in given back")
    T.falsy(ns.XPBar.Bar().frame:IsShown(), "PenUltimate UI's bar hidden")
    T.falsy(off(find(ns, 2, "Lanes")), "the bar's controls stay live while it is off")
    ns.Controls.Set(find(ns, 2, "Lanes"), "split")
    ns.Controls.Set(find(ns, 2, "Width"), 555)
    T.eq(rawget(store(ns), "lanes"), "split", "stored with the bar off")
    ns.Controls.Set(find(ns, 1, SWITCH), true)
    T.eq(ns.Get("xp.enabled"), true, "on")
    local b = ns.XPBar.Bar()
    T.truthy(b.frame:IsShown(), "PenUltimate UI's bar back")
    T.eq(b.st.lanes, "split", "with the change made while it was off")
    T.eq(b.w, ns.Layout.Px(555, ns.Layout.Scale(b.frame)), "and the width")
    ns.Workspace.Close()
    T.eq(table.concat(publicSets, ","), "xp.enabled=false,xp.enabled=true", "each switch through me.Set")
    T.eq(table.concat(changes, ","), "xp.enabled@plugin:PenUltimateUI,xp.enabled@plugin:PenUltimateUI", "each change is the plugin's own")
    ns.me.Set = meSet
    ns.Daylight.Release(h)
    -- A direct DUI.Set from the page file is banned lexically by test_internals_boundary.lua.
end)

-- == Daylight UI's XP rows replaced (ledger 1.9ap, 1.9aq item 1) ==

local function show(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- Every event outside PenUltimate UI's own scope, or from a hold: a write the page must not make.
local function foreignWrites(ns)
    local foreign = {}
    local h = ns.me.On("SettingChanged", function(scope, path, _, source)
        if scope ~= "PenUltimateUI" or source == "hold" then
            foreign[#foreign + 1] = tostring(scope) .. ":" .. tostring(path) .. "@" .. tostring(source)
        end
    end)
    return foreign, h
end

T.test("xp page: Daylight UI's replaced XP rows are gone and the bar's own controls take their place with the bar on", function()
    local w = world()
    local ns = w.ns
    T.truthy(ns.XPBar.StoodIn(), "standing in")
    local before = {}
    for _, p in ipairs(REPLACED) do before[p] = show(ns.API.GetSetting("InfoPanel", p)) end
    local foreign, h = foreignWrites(ns)
    for _, e in ipairs(every(ns)) do
        local o = e.c.kind ~= "action" and e.c.o or {}
        T.isnil(o.reason ~= o.desc and o.reason or nil, tostring(e.label) .. ": no read-only row with a reason")
    end
    local st = store(ns)
    local cases = {
        { 4, "Experience text size", 14, "tagSize" }, { 4, "Experience bar color", "class", "color" },
        { 4, "Rested XP color", { 1, 0, 0 }, "restedColor" }, { 4, "Finished quests color", { 0, 0, 1 }, "bankedColor" },
        { 3, "Show XP from finished quests", false, "banked" },
    }
    for _, case in ipairs(cases) do
        local c = find(ns, case[1], case[2])
        T.truthy(c, case[2] .. " is on the page")
        T.falsy(off(c), case[2] .. " takes input while PenUltimate UI stands in")
        ns.Controls.Set(c, case[3])
        T.eq(show(rawget(st, case[4])), show(case[3]), case[2] .. " stored in the bar's own key")
    end
    local fades = { { "Visible", "always", "mode" }, { "Opacity", 80, "opacity", 0.8 }, { "Faded opacity", 30, "alpha", 0.3 },
        { "Show on mouseover", false, "mouseover" }, { "Show with a target", true, "target" },
        { "Only enemies", true, "targetEnemy" }, { "Delay", 2, "delay" } }
    for _, f in ipairs(fades) do
        local c = find(ns, 6, f[1])
        T.falsy(off(c), f[1] .. " takes input")
        ns.Controls.Set(c, f[2])
        local want, got = f[4] or f[2], ns.Layout.Peek("xp").fade[f[3]]
        if type(want) == "number" then T.near(got, want, 1e-9, f[1] .. " stored in the XP store's fade table")
        else T.eq(got, want, f[1] .. " stored in the XP store's fade table") end
    end
    ns.Workspace.Close()
    for _, p in ipairs(REPLACED) do T.eq(show(ns.API.GetSetting("InfoPanel", p)), before[p], p .. " unchanged") end
    T.eq(table.concat(foreign, ","), "", "no setting outside PenUltimate UI's scope changes, and no hold is taken or given back")
    ns.Daylight.Release(h)
    T.truthy(ns.XPBar.StoodIn(), "still standing in")
end)

T.test("xp page: the fade section takes Daylight UI's labels and choices, and each control resets to the curated fade", function()
    local w = world()
    local ns = w.ns
    local fade = function() return ns.Layout.Peek("xp").fade end
    local visible = find(ns, 6, "Visible")
    local keys, texts = {}, {}
    for _, ch in ipairs(visible.o.choices()) do keys[#keys + 1], texts[#texts + 1] = ch[1], ch[2] end
    T.eq(table.concat(keys, ","), "never,ooc,combat,always", "the modes a plugin's fade takes")
    T.eq(table.concat(texts, "|"), "Always|Fade out of combat|Fade in combat|Fade until mouseover", "Daylight UI's wording")
    T.truthy(off(find(ns, 6, "Faded opacity")), "the fade's other controls rest while it is always visible")
    ns.Controls.Set(visible, "ooc")
    T.eq(fade().mode, "ooc", "stored")
    local D = ns.XPBar.DEFAULTS.fade
    local cases = { { "Opacity", 50, "opacity" }, { "Faded opacity", 40, "alpha" }, { "Show on mouseover", false, "mouseover" },
        { "Show with a target", true, "target" }, { "Only enemies", true, "targetEnemy" }, { "Delay", 6, "delay" } }
    for _, case in ipairs(cases) do
        local c = find(ns, 6, case[1])
        ns.Controls.Set(c, case[2])
        T.falsy(c.o.reset.isDefault(), case[1] .. ": its reset mark")
        local others = {}
        for k, v in pairs(fade()) do if k ~= case[3] then others[k] = v end end
        c.o.reset.run()
        T.eq(fade()[case[3]], D[case[3]], case[1] .. ": back to the curated value")
        for k, v in pairs(others) do T.eq(fade()[k], v, case[1] .. "'s reset leaves " .. k) end
    end
    visible = find(ns, 6, "Visible")
    T.falsy(visible.o.reset.isDefault(), "Visible: its reset mark")
    visible.o.reset.run()
    T.eq(fade().mode, "never", "Visible: back to Always")
    T.truthy(visible.o.reset.isDefault(), "no mark once reset")
    ns.Workspace.Close()
end)

T.test("xp page: a fade change made with the bar off on a store not yet adopted survives the adoption", function()
    local w = world({ off = true })
    local ns, DUI = w.ns, w.DUI
    DUI:Set("InfoPanel", "xp.ownFade", true)
    DUI:Set("InfoPanel", "xp.fade.mode", "ooc")
    DUI:Set("InfoPanel", "xp.fade.delay", 2)
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances[ns.XPBar.KEY] = { schema = ns.Layout.SCHEMA, w = 300, h = 12, home = { x = 0, y = -300 }, inherited = 2 }
    ns.Controls.Set(find(ns, 6, "Visible"), "always")
    local st = store(ns)
    T.eq(rawget(st, "adopted"), true, "adopted at the page's first read")
    T.eq(st.fade.mode, "always", "the page's change")
    T.eq(st.fade.delay, 2, "the adopted delay")
    ns.Controls.Set(find(ns, 1, SWITCH), true)
    T.truthy(ns.XPBar.Bar() and ns.XPBar.StoodIn(), "the bar on")
    T.eq(store(ns).fade.mode, "always", "the change survives")
    ns.Workspace.Close()
end)

-- == Daylight UI's reputation bar (1.9an item 7; 1.9aq clarification (d)) ==

-- A value the control offers other than its current one.
local function other(c, info)
    local now = c.o.get()
    if info.type == "toggle" then return not now end
    if info.type == "dropdown" then
        for _, ch in ipairs(c.o.choices()) do if ch[1] ~= now then return ch[1] end end
    elseif info.type == "slider" then
        return now == c.o.max and c.o.min or c.o.max
    elseif info.type == "color" then
        return { 0.25, 0.5, 0.75 }
    end
end

T.test("xp page: the Reputation tab presents Daylight UI's reputation rows in its order and writes them with the bar on", function()
    local w = world()
    local ns = w.ns
    T.truthy(ns.XPBar.StoodIn(), "standing in")
    local labels = {}
    for _, row in ipairs(openTab(ns, REP).page.rows) do
        for _, c in ipairs(row.controls or {}) do if type(c) == "table" and c.kind ~= "action" then labels[#labels + 1] = labelOf(c) end end
    end
    local want = {}
    for _, p in ipairs(REP_ROWS) do want[#want + 1] = ns.API.SettingInfo("InfoPanel", p).label end
    table.insert(want, 11, ns.API.SettingInfo("InfoPanel", "media.xp").label)     -- the bar's texture, off its experience page
    T.eq(table.concat(labels, "|"), table.concat(want, "|"), "Daylight UI's rows, labels and order")
    T.truthy(off(find(ns, REP, want[2])), "Daylight UI's own condition: the bar's rows rest while it is off")

    -- Through each control's own setter and reset mark, in the states Daylight UI shows them in.

    local sources = {}
    local h = ns.me.On("SettingChanged", function(scope, path, _, source)
        if scope == "InfoPanel" and tostring(path):find("^rep%.") then sources[tostring(source)] = true end
    end)
    local function state(path, v)
        local c = find(ns, REP, ns.API.SettingInfo("InfoPanel", path).label)
        ns.Controls.Set(c, v)
        T.eq(show(ns.API.GetSetting("InfoPanel", path)), show(v), path .. " set through its control")
    end
    state("rep.enabled", true)
    state("rep.shell.own", true)
    state("rep.shell.borderColor", "custom")
    state("rep.shell.shadowColor", "custom")
    state("rep.shell.glowPart", "soft")
    local held = { ["rep.enabled"] = true, ["rep.shell.own"] = true, ["rep.shell.borderColor"] = true,
        ["rep.shell.shadowColor"] = true, ["rep.shell.glowPart"] = true }
    local done = 0
    for _, p in ipairs(REP_ROWS) do
        if not held[p] then
            local info = ns.API.SettingInfo("InfoPanel", p)
            local c = find(ns, REP, info.label)
            local hidden = type(c.o.hidden) == "function" and c.o.hidden()
            if not off(c) and not hidden then
                local v, was = other(c, info), show(ns.API.GetSetting("InfoPanel", p))
                ns.Controls.Set(c, v)
                T.truthy(show(ns.API.GetSetting("InfoPanel", p)) ~= was, p .. ": written")
                T.eq(show(find(ns, REP, info.label).o.get()), show(v), p .. ": reads back through its control")
                c = find(ns, REP, info.label)
                c.o.reset.run()
                T.eq(show(ns.API.GetSetting("InfoPanel", p)), show(ns.API.GetDefault("InfoPanel", p)), p .. ": reset to Daylight UI's default")
                done = done + 1
            end
        end
    end
    T.truthy(done >= 15, done .. " rows written and reset")
    ns.Workspace.Close()
    ns.Daylight.Release(h)
    T.falsy(sources.hold, "no hold")
    T.truthy(sources["plugin:PenUltimateUI"], "written as the plugin's own")
    T.truthy(ns.XPBar.StoodIn(), "still standing in")
end)

-- == Fonts, scale and motion ==

T.test("xp page: the font list leads with the General numbers font and holds the bar's default", function()
    local w = world()
    local ns = w.ns
    local c = find(ns, 4, "Font")
    local list = c.o.choices()
    T.eq(list[1][1], ns.Media.GENERAL_NUMBERS, "the General numbers font first")
    local has = false
    for _, ch in ipairs(list) do if ch[1] == ns.XPBar.DEFAULTS.font then has = true end end
    T.truthy(has, "the bar's default is a choice")
    T.eq(c.o.get(), ns.XPBar.DEFAULTS.font, "reads the default")
    ns.Workspace.Close()
end)

T.test("xp page: Scale %, Reset position and Reset scale work before the bar is made and after", function()
    local w = world({ off = true })
    local ns = w.ns
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances[ns.XPBar.KEY] = saved(ns)
    T.isnil(ns.XPBar.Bar(), "no mover")
    local key, M = ns.Layout.MoverKey(ns.XPBar.KEY), ns.Daylight.Mover
    w.DUI.DB.Positions()[key] = { 7, 9 }
    ns.Controls.Set(find(ns, 2, "Scale %"), 125)
    local before = find(ns, 2, "Reset position")
    before.hit:GetScript("OnClick")(before.hit)
    T.isnil(w.DUI.DB.Positions()[key], "the saved spot is gone")
    ns.Controls.Set(find(ns, 1, SWITCH), true)
    T.truthy(ns.XPBar.Bar(), "the bar built")
    T.near(ns.Layout.Scale(ns.XPBar.Bar().frame), 1.25, 1e-6, "at the scale set before")
    local scale = find(ns, 2, "Scale %")
    T.falsy(off(scale), "Scale % live")
    ns.Controls.Set(scale, 150)
    T.truthy(math.abs(M.PieceScale(key) - 1.5) < 1e-6, "the piece scale set")
    local rs = find(ns, 2, "Reset scale")
    T.falsy(off(rs), "Reset scale live")
    rs.hit:GetScript("OnClick")(rs.hit)
    T.truthy(math.abs(M.PieceScale(key) - 1) < 1e-6, "Reset scale puts it back")
    local resets, reset = 0, M.ResetPosition
    M.ResetPosition = function(...) resets = resets + 1 return reset(...) end
    local rp = find(ns, 2, "Reset position")
    T.falsy(off(rp), "Reset position live")
    rp.hit:GetScript("OnClick")(rp.hit)
    M.ResetPosition = reset
    T.eq(resets, 1, "Reset position resets the mover")
    local st = store(ns)
    ns.Controls.Set(find(ns, 2, "Width"), 700)
    local size = find(ns, 2, "Reset size")
    size.hit:GetScript("OnClick")(size.hit)
    T.eq(rawget(st, "w") .. "x" .. rawget(st, "h"), ns.XPBar.DEFAULTS.w .. "x20", "Reset size")
    ns.Workspace.Close()
end)

T.test("xp page: Glide is disabled while Daylight UI's motion is off", function()
    local w = world()
    local ns, DUI = w.ns, w.DUI
    T.falsy(off(find(ns, 6, "Glide (ms)")), "live with motion on")
    DUI:Set("general", "motion", false)
    T.truthy(off(find(ns, 6, "Glide (ms)")), "disabled with motion off")
    DUI:Set("general", "motion", true)
    T.falsy(off(find(ns, 6, "Glide (ms)")), "live again")
    ns.Workspace.Close()
end)

-- == The Settings Preview ==

T.test("xp page: the Settings Preview draws the production bar on the fixture with no game call", function()
    local w = world()
    local ns = w.ns
    w.calls.n = 0
    ns.Workspace.Open("xp")
    local win = ns.Workspace.Window()
    local p = ns.WorkspaceXP.Specimen()

    -- Material C's pieces, on the classic look.

    ns.Controls.Set(find(ns, 4, "Look"), "classic")
    win = ns.Workspace.Window()
    T.truthy(p, "a preview")
    T.eq(p.left:GetText(), "Level 46", "the fixture's level")
    T.eq(p.center:GetText(), "67%", "the fixture's percent")
    T.eq(p.right:GetText(), "+15% XP", "the fixture's banked")
    T.truthy(p.left:IsShown() and p.center:IsShown() and p.right:IsShown(), "the tags show")
    local s = ns.Layout.Scale(win.p.frame)
    local st = ns.XPBar.Settings()
    T.eq(p.h, ns.Layout.Px(st.h, s), "the stored height")
    local list = drawn(p.list)
    for _, k in ipairs({ "xp:track", "xp:rested", "xp:banked", "xp:earnedTop", "xp:earnedBottom", "xp:trace", "xp:head" }) do
        T.truthy(list[k], k .. " drawn")
    end
    T.eq(list["xp:earnedTop"].w, math.floor(p.w * 0.67 + 0.5), "the earned width at 67%")
    T.isnil(p.frame:GetScript("OnUpdate"), "no motion in the preview")
    ns.Controls.Set(find(ns, 3, "Right text"), "rested")
    T.eq(p.right:GetText(), "+60% Rested", "follows the right text")
    ns.Controls.Set(find(ns, 4, "Fill edge"), false)
    T.isnil(drawn(p.list)["xp:trace"], "follows the fill edge")
    ns.Controls.Set(find(ns, 2, "Lanes"), "split")
    T.truthy(drawn(p.list)["xp:rested"].h < p.h, "follows the lanes")
    ns.Controls.Set(find(ns, 2, "Height"), 6)
    T.falsy(p.left:IsShown(), "a thin bar hides the tags")
    ns.Controls.Set(find(ns, 2, "Height"), 14)

    -- The replacements and the background (ledger 1.9aq).

    -- A texture drawn as a gradient before the look changed draws flat as equal ends.

    local function hex(key)
        local t = p.view.jk[key]
        local gr = rawget(t, "__gradient")
        if gr and gr[2].r == gr[3].r and gr[2].g == gr[3].g and gr[2].b == gr[3].b then
            return ns.Style.ToHex({ gr[2].r, gr[2].g, gr[2].b })
        end
        local r, g, b = t:GetVertexColor()
        return ns.Style.ToHex({ r, g, b })
    end
    local function top() local g = rawget(p.view.jk["xp:earnedTop"], "__gradient") return ns.Style.ToHex({ g[3].r, g[3].g, g[3].b }) end
    local size
    local font = ns.Render.Font
    ns.Render.Font = function(fs, key, px, ...) if fs == p.left then size = px end return font(fs, key, px, ...) end
    ns.Controls.Set(find(ns, 4, "Experience text size"), 20)
    T.eq(size, math.max(4, ns.Layout.Px(math.floor(20 * ns.Layout.PxPerUnit() + 0.5), s)), "follows the text size")
    ns.Render.Font = font
    ns.Controls.Set(find(ns, 4, "Experience bar color"), "custom")
    ns.Controls.Set(find(ns, 4, "Custom experience color"), { 1, 0, 1 })
    T.eq(ns.Style.BytesHex(ns.Style.Blend(ns.Style.Bytes("090A0B"), { 255, 0, 255 }, 0.30)), top(), "follows the custom color")
    local was = top()
    ns.Controls.Set(find(ns, 4, "Experience bar color"), "class")
    T.truthy(top() ~= was, "follows the bar color")
    ns.Controls.Set(find(ns, 4, "Experience bar color"), "custom")
    was = top()
    ns.Controls.Set(find(ns, 4, "Fill strength"), 300)
    T.truthy(top() ~= was, "follows the fill strength")
    ns.Controls.Set(find(ns, 4, "Rested XP color"), { 1, 0, 0 })
    T.eq(hex("xp:rested"), "#580707", "follows the rested color")
    ns.Controls.Set(find(ns, 4, "Finished quests color"), { 0, 0, 1 })
    T.eq(hex("xp:banked"), ns.Style.BytesHex(ns.Style.Blend(ns.Style.Bytes("090A0B"), { 0, 0, 255 }, 0.75)),
        "follows the finished-quest color (Separate lanes: over the track)")
    ns.Controls.Set(find(ns, 4, "Background color"), { 0.2, 0.3, 0.4 })
    T.eq(hex("xp:track"), "#334D66", "follows the background color")
    ns.Controls.Set(find(ns, 4, "Background opacity"), 0)
    T.falsy(p.view.jk["xp:track"]:IsShown(), "follows the background opacity")
    ns.Controls.Set(find(ns, 3, "Right text"), "banked")
    T.truthy(p.right:IsShown(), "the banked tag with finished quests shown")
    T.eq(w.calls.n, 0, "no XP, level or quest call while the page opens and controls change")

    -- The finished-quest switch reads the game for the live bar, so banked turned back on is
    -- known again (xp.md 4.3); the Settings Preview still draws only the fixture.

    ns.Controls.Set(find(ns, 3, "Show XP from finished quests"), false)
    T.isnil(drawn(p.list)["xp:banked"], "follows the finished-quest switch: no lane")
    T.falsy(p.right:IsShown(), "and no banked tag")
    ns.Workspace.Close()
end)

T.test("xp page: the Settings Preview draws Study 036 B's layers and follows each new control", function()
    local w = world()
    local ns = w.ns
    w.calls.n = 0
    ns.Workspace.Open("xp")
    local p = ns.WorkspaceXP.Specimen()
    local function count(prefix)
        local n = 0
        for key in pairs(drawn(p.list)) do if key:find(prefix, 1, true) == 1 then n = n + 1 end end
        return n
    end
    local list = drawn(p.list)
    T.truthy(list["xp:earned"] and list["xp:banked"] and list["xp:rested"], "the full-height segments")
    T.eq(list["xp:banked"].x, list["xp:earned"].x + list["xp:earned"].w, "banked from the earned end")
    T.eq(list["xp:rested"].x, list["xp:banked"].x + list["xp:banked"].w, "rested from banked's end")
    T.truthy(count("xp:border:") > 0 and p.soft.shadow.used > 0, "border and shadow")
    T.eq(count("xp:tick:") + p.soft.bloom.used, 0, "no ticks and bloom until they are on")
    ns.Controls.Set(find(ns, 4, "Ticks"), true)
    T.truthy(count("xp:tick:") > 0, "ticks")
    ns.Controls.Set(find(ns, 4, "Bloom"), true)
    T.truthy(p.soft.bloom.used > 0, "bloom")
    ns.Controls.Set(find(ns, 4, "Ticks"), false)
    T.eq(count("xp:tick:"), 0, "follows the ticks switch")
    ns.Controls.Set(find(ns, 4, "Border opacity"), 0)
    T.eq(count("xp:border:"), 0, "follows the border opacity")
    ns.Controls.Set(find(ns, 4, "Bloom"), false)
    T.eq(p.soft.bloom.used, 0, "follows the bloom switch")
    ns.Controls.Set(find(ns, 4, "Shadow opacity"), 0)
    T.eq(p.soft.shadow.used, 0, "follows the shadow opacity")
    T.eq(w.calls.n, 0, "no XP, level or quest call")
    ns.Workspace.Close()
end)

T.test("xp page X8: the Settings Preview's bar draws on whole pixels when its frame sits off the grid", function()
    local w = world()
    local ns, DUI = w.ns, w.DUI
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(600, 80)
    host:Show()
    ns.XPBar.Set("look", "classic")
    ns.WorkspaceXP.DrawSpecimen(host, 600, 80, 1)
    local p = ns.WorkspaceXP.Specimen()
    local u = DUI.Pixel.Unit(p.frame)
    local l, t = 2200.5, 361.5
    p.frame.GetLeft = function() return l * u end
    p.frame.GetRight = function() return (l + p.w) * u end
    p.frame.GetTop = function() return t * u end
    p.frame.GetBottom = function() return (t - p.h) * u end
    ns.WorkspaceXP.DrawSpecimen(host, 600, 80, 1)
    local lu = DUI.Pixel.Unit(p.view.layer)
    local keys = { "xp:trace", "xp:head", "xp:track" }
    for key in pairs(drawn(p.list)) do if key:find("^xp:border:") then keys[#keys + 1] = key end end
    T.eq(#keys, 7, "the four border pieces")
    for _, key in ipairs(keys) do
        local _, _, _, x, y = p.view.jk[key]:GetPoint(1)
        local ax, ay = l + x / lu, t + y / lu
        T.truthy(math.abs(ax - math.floor(ax + 0.5)) < 1e-6 and math.abs(ay - math.floor(ay + 0.5)) < 1e-6,
            key .. " at " .. ax .. ", " .. ay)
    end
end)
