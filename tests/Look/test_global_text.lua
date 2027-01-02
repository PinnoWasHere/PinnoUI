local stub = require("stub")
local W = require("profiles_world")

-- The shared text of Global appearance > Typography (docs/tasks/global-text.yaml; 059-J, D13, D28): every link of a
-- text's size and color against the defaults and a stored global value, what the frames and windows draw, the heading
-- font, the preview, and what an older build saved.

local text = W.text
local UNITS = { player = "Production", target = "Target", targettarget = "TargetTarget", focus = "Focus", focustarget = "FocusTarget", pet = "Pet", arena = "Arena" }
local RAID = { raid10 = 10, raid20 = 20, raid = 40 }
local BLUE = { 0.1, 0.2, 0.9 }

local function plateSet(id) return id:match("^plates%.(%a+)$") end

-- The settings store id is drawn from, as its module reads them, and one of them changed as its page does.
local function read(ns, id)
    if UNITS[id] then return (ns.Player[UNITS[id]].Settings()) end
    if RAID[id] then return ns.Raid.Settings(RAID[id]) end
    if id == "party" then return ns.Party.Settings() end
    if id == "chat" then return ns.ChatPanel.Instance().store end
    if id == "meter" then return ns.Meter.Instance("main").store end
    if id == "threat" then return ns.Threat.Instance().store end
    if id == "xp" then return (ns.XPBar.Settings()) end
    local set = plateSet(id)
    if set then return setmetatable({}, { __index = function(_, k) return ns.Plates.Opt(k, set) end }) end
    return ns.Links.Module(id)
end

local function own(ns, id)
    if UNITS[id] then return (ns.Player[UNITS[id]].Store()) end
    if RAID[id] then return ns.Raid.Own(RAID[id]) end
    if id == "party" then return ns.Party.Own() end
    local set = plateSet(id)
    if set then
        local all = ns.mod.db.plates
        if not rawget(all, set) then rawset(all, set, {}) end
        return rawget(all, set)
    end
    return read(ns, id)
end

local function put(ns, id, k, v)
    if UNITS[id] then return ns.Player[UNITS[id]].Set(k, v) end
    if RAID[id] then return ns.Raid.Set(k, v, RAID[id]) end
    if id == "party" then return ns.Party.Set(k, v) end
    if id == "chat" then return ns.ChatPanel.Set(k, v) end
    if id == "meter" then return ns.Meter.Set("main", k, v) end
    if id == "threat" then return ns.Threat.Set(k, v) end
    if id == "xp" then return ns.XPBar.Set(k, v) end
    return ns.Daylight.SetOwn(id .. "." .. k, v)
end

local function useGlobal(ns, id, k)
    return ns.Links.UseGlobal(id, own(ns, id), k, function(key) return put(ns, id, key, nil) end)
end

local function setGlobal(ns, g, v)
    T.truthy(ns.Links.SetGlobal(g, v), g)
    ns.Links.Changed(g)
end

local function isText(ns, g) return g:find("^text%.") ~= nil or ns.Links.GLOBAL[g].takes == "text.color" end

-- fn(store id, key, global key, name) for every link of a text.
local function each(ns, fn)
    for id, map in pairs(ns.Links.MAP) do
        for k in pairs(map) do
            local g = ns.Links.Of(id, k)
            if isText(ns, g) then fn(id, k, g, id .. " " .. k) end
        end
    end
end

local GLOBALS = { "text.body", "text.heading", "text.name", "text.number", "text.color", "text.muted", "text.value" }
local VALUES = { ["text.body"] = 17, ["text.heading"] = 18, ["text.name"] = 19, ["text.number"] = 21, ["text.color"] = BLUE,
    ["text.muted"] = { 0.4, 0.5, 0.1 }, ["text.value"] = { 0.9, 0.3, 0.2 } }

local function setAll(ns) for _, g in ipairs(GLOBALS) do setGlobal(ns, g, VALUES[g]) end end

-- What a link to g reads for its global value v.
local function wanted(ns, id, k, v)
    local _, _, to = ns.Links.Of(id, k)
    return to and to(v) or v
end

local function near(a, b, what)
    for i = 1, 3 do T.near(a[i], b[i], 0.003, what) end
end

local function px(fs) return select(2, fs:GetFont()) end
local function inkOf(fs) return { fs:GetTextColor() } end
local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

-- Every setting of every store as it reads now.
local function everything(ns)
    local out = {}
    for id in pairs(ns.Links.MAP) do
        local defaults
        if UNITS[id] then defaults = ns.Player.Tables(ns.Player[UNITS[id]].description).defaults
        elseif RAID[id] then defaults = ns.Raid.DEFAULTS
        elseif id == "party" then defaults = ns.Party.DEFAULTS
        elseif plateSet(id) then defaults = ns.DEFAULTS.plates
        else defaults = ({ chat = ns.ChatPanel, meter = ns.Meter, threat = ns.Threat, xp = ns.XPBar })[id]
            defaults = defaults and defaults.DEFAULTS or ns.DEFAULTS[id] end
        local st = read(ns, id)
        for k in pairs(defaults) do out[id .. " " .. k] = text(st[k]) end
    end
    return out
end

-- == The table ==

T.test("global text: with none stored, and with each stored at its default, every setting reads as with no links", function()
    local _, ns = W.fresh()
    local now, taken = everything(ns), {}
    each(ns, function(id, k) taken[#taken + 1] = { id, k, ns.Links.MAP[id][k] } end)
    T.truthy(#taken > 100, "every text looked at")
    for _, t in ipairs(taken) do ns.Links.MAP[t[1]][t[2]] = nil end
    local without = everything(ns)
    for _, t in ipairs(taken) do ns.Links.MAP[t[1]][t[2]] = t[3] end

    local function same(a, what)
        for k, v in pairs(without) do T.eq(a[k], v, what .. ": " .. k) end
    end

    -- With its link away a module's setting has no default at all (Links.Registered), so those are compared
    -- with what ships.

    for _, id in ipairs(ns.Links.MODULES) do for _, t in ipairs(taken) do
        local d = t[1] == id and ns.DEFAULTS[id]
        if d then without[t[1] .. " " .. t[2]] = text(d[t[2]]) end
    end end
    same(now, "none stored")
    for _, g in ipairs(GLOBALS) do setGlobal(ns, g, ns.Links.GLOBAL[g].default) end
    local stored = everything(ns)

    -- A color picked at the color a text draws anyway is that color, told as one of its own. A spell name's own
    -- color is unread until its source names it.

    for _, t in ipairs(taken) do
        local e = t[3]
        if type(e) == "table" and e.color or t[2] == "castSpell.custom" then stored[t[1] .. " " .. t[2]] = without[t[1] .. " " .. t[2]] end
    end
    same(stored, "each at its default")
    clean()
end)

T.test("global text: a link is calibrated exactly while its text draws another size or color than the global default", function()
    local _, ns = W.fresh()
    for _, style in ipairs({ "chromatic", "thin", "full" }) do
        put(ns, "meter", "rowStyle", style)
        put(ns, "threat", "rowStyle", style)
        each(ns, function(id, k, g, what)
            if g:find("^cast%.") then return end
            local st, e = read(ns, id), ns.Links.MAP[id][k]

            -- A source is calibrated with its color, for what the two draw.

            if type(e) == "table" and e.color then
                T.eq(ns.Links.Calibrated(id, st, k), ns.Links.Calibrated(id, st, e.color), what)
                return
            end
            local differs = text(st[k]) ~= text(wanted(ns, id, k, ns.Links.Default(g)))
            if k == "unreadColor" or k:find("^t%d%.custom$") or k == "percent.color" then differs = true end
            T.eq(ns.Links.Calibrated(id, st, k), differs, style .. " " .. what)
        end)
    end
end)

T.test("global text: a stored value reaches the shared ones, the others wait for Use global, and a value of its own wins", function()
    local _, ns = W.fresh()
    local before = {}
    each(ns, function(id, k, _, what) before[what] = text(read(ns, id)[k]) end)
    setAll(ns)
    local shared, waiting = 0, {}
    each(ns, function(id, k, g, what)
        if g:find("^cast%.") then return end
        if ns.Links.Calibrated(id, own(ns, id), k) then
            waiting[#waiting + 1] = { id, k }
            T.eq(text(read(ns, id)[k]), before[what], what .. " keeps its own")
            T.eq(ns.Links.Source(id, own(ns, id), k), "local", what)
        else
            shared = shared + 1
        end
    end)
    for _, w in ipairs(waiting) do T.truthy(useGlobal(ns, w[1], w[2]), w[1] .. " " .. w[2]) end
    each(ns, function(id, k, g, what)
        if g:find("^cast%.") then return end
        local v = wanted(ns, id, k, VALUES[g])
        T.eq(text(read(ns, id)[k]), text(v), what .. " is the global one")
        T.eq(ns.Links.Source(id, own(ns, id), k), "global", what)
        T.isnil(rawget(own(ns, id), k), what .. " stores nothing of its own")
    end)
    T.truthy(shared > 15 and #waiting > 60, shared .. " and " .. #waiting)

    for _, c in ipairs({ { "player", "rail.name.size", 30 }, { "raid", "name.size", 7 }, { "meter", "textSize", 9 }, { "minimap", "textSize", 8 },
        { "plates.other", "nameSize", 14 } }) do
        put(ns, c[1], c[2], c[3])
        T.eq(read(ns, c[1])[c[2]], c[3], c[1] .. " its own")
        T.eq(ns.Links.Source(c[1], own(ns, c[1]), c[2]), "local")
    end
    T.eq(read(ns, "plates.target").nameSize, 19, "the other set still follows")
    clean()
end)

T.test("global text: a size every follower takes is one its own setting can hold", function()
    local _, ns = W.fresh()
    each(ns, function(id, k, g, what)
        local spec = ns.Links.GLOBAL[g].spec
        if spec == "color" then return end
        for _, v in ipairs({ spec.lo, spec.hi }) do
            v = wanted(ns, id, k, v)
            useGlobal(ns, id, k)
            put(ns, id, k, v)
            T.near(read(ns, id)[k], v, 1e-9, what)
        end
    end)
end)

-- == What is drawn ==

local function first(p) return p.rows[1] end

T.test("global text: one name size and text color reach the player's rail and the party's, in the same px", function()
    local _, ns = W.fresh()
    local P = ns.Player
    local rail = P.Production.Frame().rail
    local was, ink = px(rail.name), text(inkOf(rail.name))
    setAll(ns)
    T.near(px(rail.name) / was, 19 / ns.Style.IDENTITY_RAIL.name.size, 0.05)

    -- A name is ink on the rail's paper, and its level smaller, until their page says otherwise.

    T.eq(text(inkOf(rail.name)), ink)
    for _, k in ipairs({ "rail.name.custom", "rail.level.size" }) do T.truthy(useGlobal(ns, "player", k), k) end
    near(inkOf(rail.name), BLUE, "the player's name")
    T.near(px(rail.level), px(rail.name), 1e-6, "its level goes with it")
    local target = P.Target.Frame().rail
    T.near(px(target.name), px(rail.name), 1e-6, "the target's")

    -- The focus has a smaller name too.

    local focus = P.Focus.Frame().rail
    T.truthy(px(focus.name) < px(rail.name))
    for _, k in ipairs({ "rail.name.custom", "rail.name.size" }) do T.truthy(useGlobal(ns, "focus", k), k) end
    near(inkOf(focus.name), BLUE, "the shared color")
    T.near(px(focus.name), px(rail.name), 1e-6)
    clean()
end)

T.test("global text: health and power numbers take the size and color in the same px once they follow", function()
    local _, ns = W.fresh()
    local P = ns.Player
    setAll(ns)
    setGlobal(ns, "text.number", 27)
    local f = P.Production.Frame()
    T.truthy(useGlobal(ns, "player", "name.size"))
    T.near(P.Settings()["name.size"], 19 / 1.2, 1e-9, "a size in UI units")
    for _, k in ipairs({ "percent.size", "percent.custom" }) do T.truthy(useGlobal(ns, "player", k), k) end
    T.near(px(f.text.percent), px(f.rail.name) * 27 / 19, 1e-6, "27 px beside a 19 px name")
    near(inkOf(f.text.percent), VALUES["text.value"], "the percent's color")
    T.eq(P.Settings()["percent.source"], "custom", "its source came with it")
    clean()
end)

T.test("global text: the meter's and the threat window's rows, titles and totals, live", function()
    local _, ns = W.fresh()
    local M = ns.Meter.Instance("main")
    setAll(ns)
    for name, o in pairs({ meter = M.p.o, threat = ns.Threat.SizesFor(ns.Threat.Instance().store, 1) }) do
        T.eq(o.textSize, 17, name)
        T.eq(o.valueSize, 21, name)
        T.eq(o.titleSize, 18, name)
    end
    T.eq(text(M.store["totalsValue.color"]), text(VALUES["text.value"]))
    T.eq(text(M.store["totalsLabel.color"]), text(VALUES["text.muted"]))

    -- A row text size of the window's own no longer carries the numbers along once a number size is shared.

    setGlobal(ns, "text.number", nil)
    T.eq(M.store.valueSize, ns.Meter.DEFAULTS.valueSize, "a shared body size is not the numbers'")
    put(ns, "meter", "textSize", 14)
    T.eq(M.store.valueSize, 14, "its own row size still is")
    clean()
end)

T.test("global text: the minimap's data texts, the experience bar and the unread count", function()
    local _, ns = W.fresh()
    setAll(ns)
    T.eq(ns.Get("minimap.textSize"), 17, "from the start")
    T.eq(text(ns.Get("minimap.textColor")), text(BLUE))
    T.eq(text(ns.Get("windows.controlTextColor")), text(BLUE), "the windows' control text follows from the start")
    T.truthy(useGlobal(ns, "xp", "tagSize"))
    T.eq(ns.XPBar.TextPx(), 21, "in UI units, the same px")
    T.truthy(useGlobal(ns, "chat", "unreadColor"))
    T.eq(read(ns, "chat").unreadSource, "custom")
    T.eq(text(read(ns, "chat").unreadColor), text(VALUES["text.value"]))
    clean()
end)

T.test("global text: a party percent that follows takes the color, and one picked over it stays", function()
    local _, ns = W.fresh()
    setAll(ns)
    T.truthy(useGlobal(ns, "party", "percent.color"))
    local st = ns.Party.Settings()
    T.eq(st["percent.source"], "custom")
    T.eq(text(st["percent.color"]), text(VALUES["text.value"]))
    put(ns, "party", "percent.color", BLUE)
    setGlobal(ns, "text.value", nil)
    T.eq(text(ns.Party.Settings()["percent.color"]), text(BLUE), "a color picked over it stays")
    T.eq(ns.Party.Settings()["percent.source"], "custom")
end)

T.test("global text: spell names on cast bars take the text color until the cast bars have their own", function()
    local _, ns = W.fresh()
    local edits = ns.Links.CastEdits()
    setGlobal(ns, "text.color", BLUE)
    for _, id in ipairs({ "player", "target", "focus" }) do
        T.eq(text(read(ns, id)["castSpell.custom"]), text(BLUE), id)
        T.eq(read(ns, id)["castSpell.source"], "custom", id)
    end
    T.eq(text(read(ns, "party")["castSpell.custom"]), text(BLUE))
    T.eq(text(ns.Links.Global("cast.spellColor")), text(BLUE), "the Cast bars tab's swatch says so")
    T.truthy(ns.Links.CastEdits() > edits, "a bar out of sight lays out again")
    local red = { 0.9, 0.1, 0.1 }
    setGlobal(ns, "cast.spellColor", red)
    T.eq(text(read(ns, "player")["castSpell.custom"]), text(red), "the cast bars' own wins")
    edits = ns.Links.CastEdits()
    setGlobal(ns, "text.muted", BLUE)
    T.eq(ns.Links.CastEdits(), edits, "no cast bar draws a muted text")
end)

-- == The heading font ==

T.test("heading font: it follows the General font until picked, and then reaches every title and no row", function()
    local _, ns = W.fresh()
    local M, L = ns.Media, ns.Layout
    local general = M.GeneralStore(true)
    T.eq(M.FontFile(M.GENERAL_HEADING), M.FontFile(M.GENERAL))
    general.font = "Pinline450"
    T.eq(M.FontFile(M.GENERAL_HEADING), M.FontFile("Pinline450"), "unset, it is the General font")
    T.eq(M.HeadingKey(), M.GENERAL)
    for _, name in ipairs({ "AsapCondensed600", "lsm:Comic Text", "lsm:pUI 600", "lsm:Asap Condensed 600" }) do
        general.font = name
        T.eq(M.HeadingKey(), "KomikaDisplay", name .. ": headings are in the comic letters")
        T.eq(M.FontFile(M.NAME), M.Fonts.AsapCondensed600Italic, name .. ": players' names keep small letters")
    end
    general.font = "Pinline450"
    general.headingFont = "AsapCondensed700"
    ns.Workspace.GeneralChanged()
    T.eq(M.HeadingKey(), M.GENERAL_HEADING)
    T.eq(M.FontFile(M.NAME), M.FontFile("AsapCondensed700"), "a picked heading font reaches names too")
    for name, o in pairs({ meter = ns.Meter.Instance("main").p.o, threat = ns.Threat.SizesFor(ns.Threat.Instance().store, 1) }) do
        T.eq(M.FontFile(o.titleFont), M.FontFile("AsapCondensed700"), name .. "'s title")
        T.eq(M.FontFile(o.font), M.FontFile("Pinline450"), name .. "'s rows")
    end
    T.eq(M.FontChoices("heading")[1][1], M.GENERAL_HEADING)
    T.eq(M.FontChoices("heading")[2][1], M.GENERAL, "the General font can still be picked")
    T.falsy(M.FontChoices("base")[1][1] == M.GENERAL_HEADING)
    general.headingFont = M.GENERAL_HEADING
    T.eq(M.GeneralPick(M.GENERAL_HEADING), M.GENERAL_DEFAULTS.headingFont, "never itself")
    general.headingFont = nil
    T.eq(M.GeneralPick(M.GENERAL_HEADING), "Pinline450")
    T.truthy(L.Follows(general, "headingFont"))
end)

-- == What an older build saved ==

T.test("global text: a title size an older build filled in follows, one the player set stays", function()
    local DUI, ns = W.fresh()
    local saved = W.logout(DUI)
    local mine
    for _, p in pairs(saved.profileData) do mine = p.modules.PenUltimateUI.instances or mine end
    mine.meter_main.schema, mine.meter_main.titleSize = 12, 11
    mine.threat.schema, mine.threat.titleSize = 12, 14
    DUI, ns = W.load(saved)
    setGlobal(ns, "text.heading", 18)
    T.eq(read(ns, "meter").titleSize, 18)
    T.eq(read(ns, "threat").titleSize, 14)
end)

T.test("global text: the minimap and the windows drop a text default an older build left, and keep the rest", function()
    local _, ns = W.fresh()
    local d = ns.DEFAULTS.minimap
    local t = { schema = 1, textSize = d.textSize, textColor = W.deep(ns.Former.MODULE.minimap.textColor), mapBorderSize = d.mapBorderSize }
    ns.Minimap.Migrate(t)
    T.isnil(rawget(t, "textSize"))
    T.isnil(rawget(t, "textColor"))
    T.eq(rawget(t, "mapBorderSize"), d.mapBorderSize, "a border the player set to its default on that build")
    t = { schema = 1, textSize = 15 }
    ns.Minimap.Migrate(t)
    T.eq(rawget(t, "textSize"), 15)
    local w = { schema = 6, controlTextColor = W.deep(ns.DEFAULTS.windows.controlTextColor), borderSize = ns.DEFAULTS.windows.borderSize }
    ns.Windows.Upgrade({ modules = { PenUltimateUI = { windows = w } } })
    T.isnil(rawget(w, "controlTextColor"))
    T.isnil(rawget(w, "borderSize"), "the windows take the shared border")
end)

T.test("global text: it is there after a reload, follow marks too", function()
    local DUI, ns = W.fresh()
    setAll(ns)
    T.truthy(useGlobal(ns, "plates.other", "nameSize"))
    T.truthy(useGlobal(ns, "raid20", "name.size"))
    T.truthy(useGlobal(ns, "minimap", "textSize"))
    DUI, ns = W.reload(DUI)
    for _, g in ipairs(GLOBALS) do T.eq(text(ns.Links.Global(g)), text(VALUES[g]), g) end
    T.eq(read(ns, "plates.other").nameSize, 19)
    T.eq(read(ns, "plates.target").nameSize, 12)
    T.eq(read(ns, "raid20")["name.size"], 19)
    T.eq(ns.Get("minimap.textSize"), 17)
end)

-- == The pages ==

local function controls(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do if type(c) == "table" and c.o then out[#out + 1] = c end end
    end
    return out
end

local function tab(ns, module, id)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    for i = 1, #T.sections(win) do
        ns.Workspace.SelectTab(i)
        if win.pageTab.id == id then return win end
    end
    error("no tab " .. id .. " on " .. module)
end

local function row(win, label)
    for _, c in ipairs(controls(win)) do
        local l = c.o.label
        if type(l) == "function" then l = l() end
        if l == label then return c end
    end
    error("no row " .. label)
end

local function press(b) b.hit:GetScript("OnClick")(b.hit) end

T.test("typography page: its preview draws each shared font, size and color exactly, and follows a held slider", function()
    local _, ns = W.fresh()
    UnitLevel = function() return 42 end
    UnitRace = function() return "Tauren", "Tauren" end
    UnitHealth, UnitHealthMax = function() return 1200 end, function() return 3400 end
    local M, keys, font = ns.Media, {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...)
        keys[fs] = key
        return font(fs, key, ...)
    end
    local win = tab(ns, "general", "appearance")
    local function lines()
        local out = {}
        for _, section in ipairs({ "heading", "numbers", "body" }) do
            ns.WorkspacePreview.TypographyParts(function(fs) out[fs:GetText()] = fs end, section)
        end
        return out
    end
    local L = lines()
    local me = ns.WorkspacePreview.Me()
    local first, last = UnitFullName("player")
    if os.getenv("PENULTIMATEUI_GAME") == "retail" then last = nil end    -- the realm there
    T.eq(me.name, last and first .. " " .. last or first, "the character being played")
    local class = (UnitClass("player")) or ns.WorkspacePreview.ClassName(me.token)
    local title, name, body, muted, value = L["Character"], L[me.name], L["Your equipment and stats"],
        L["Level 42 · Tauren " .. class], L[BreakUpLargeNumbers(1200) .. " / " .. BreakUpLargeNumbers(3400)]
    local shipped = ns.Links.Default("text.name")
    local one = px(name) / shipped
    T.near(px(body), ns.Links.Default("text.body") * one, 1e-6)
    near(inkOf(muted), ns.Style.METER_RAIL.label)

    for label, v in pairs({ ["Body size (px)"] = 17, ["Heading size (px)"] = 18, ["Name size (px)"] = 19, ["Number size (px)"] = 21 }) do
        row(win, label).o.set(v)
    end
    for label, g in pairs({ ["Text color"] = "text.color", ["Muted text color"] = "text.muted", ["Value color"] = "text.value" }) do
        row(win, label).o.set(VALUES[g])
    end
    row(win, "Heading font").o.set("Pinline450")
    row(win, "Numbers font").o.set("AsapCondensed700")
    T.near(px(title), 18 * one, 1e-6)
    T.near(px(name), 19 * one, 1e-6)
    T.near(px(body), 17 * one, 1e-6)
    T.near(px(muted), 17 * one, 1e-6)
    T.near(px(value), 21 * one, 1e-6)
    near(inkOf(name), BLUE)
    near(inkOf(body), BLUE)
    near(inkOf(muted), VALUES["text.muted"])
    near(inkOf(value), VALUES["text.value"])
    ns.Render.Font = font
    T.eq(M.FontFile(keys[title]), M.FontFile("Pinline450"))
    T.eq(M.FontFile(keys[value]), M.FontFile("AsapCondensed700"))
    for _, fs in ipairs({ name, body, muted }) do T.eq(M.FontFile(keys[fs]), M.FontFile(M.GENERAL)) end

    -- Reset section gives everything on the page back, fonts too.

    press(win.actions.reset)
    for _, g in ipairs(GLOBALS) do T.isnil(ns.Links.Stored(g), g) end
    for _, k in ipairs({ "font", "numberFont", "headingFont" }) do T.isnil(rawget(M.GeneralStore(), k), k) end
    T.near(px(name), shipped * one, 1e-6)
    ns.Workspace.Close()
    clean()
end)

T.test("global text pages: a click on a part of the Typography preview has the card to open", function()
    local _, ns = W.fresh()
    local win = tab(ns, "general", "appearance")
    local cards, seen = {}, 0
    for _, r in ipairs(win.page.rows) do if r.section then cards[r.section.heading:GetText()] = true end end
    for _, part in ipairs(win.pageTab.preview.parts) do
        T.truthy(cards[part.to.row], part.to.row)
        part.at(function(fs) if fs then seen = seen + 1 end end)
    end
    T.eq(seen, 5, "every line of the sample opens one")
    ns.Workspace.Close()
end)

T.test("global text pages: the Player page's text rows are tagged, for the text picked, and Use global works", function()
    local _, ns = W.fresh()
    setAll(ns)
    local WP = ns.WorkspacePlayer
    local win = tab(ns, "player", "appearance")
    T.eq(row(win, "Rail name size (px)").o.source.state(), "global")
    T.eq(row(win, "Rail level size (px)").o.source.state(), "local", "the level is smaller")
    local solid = row(win, "Rail name solid color")
    T.eq(solid.o.source.state(), "local", "a name is ink")
    solid.o.source.use()
    T.eq(solid.o.source.state(), "global")
    near(solid.o.get(), BLUE, "the swatch shows the global color")
    T.truthy(solid.o.reset.isDefault(), "which is nothing of its own to reset")
    solid.o.set({ 0.9, 0.9, 0.1 })
    T.eq(solid.o.source.state(), "local")
    T.falsy(solid.o.reset.isDefault())
    solid.o.source.use()
    near(solid.o.get(), BLUE)

    WP.SelectText("percent")
    ns.Workspace.Refresh()
    local size, color = row(win, "Size"), row(win, "Solid color")
    T.eq(size.o.source.state(), "local")
    size.o.source.use()
    T.eq(size.o.source.state(), "global")
    T.near(ns.Player.Settings()["percent.size"], 21 / 1.2, 1e-9)
    color.o.source.use()
    T.eq(color.o.source.state(), "global")
    near(color.o.get(), VALUES["text.value"])
    ns.Player.Set("rail.on", false)         -- the rail shows the level in its own text
    WP.SelectText("level")
    ns.Workspace.Refresh()
    T.isnil(size.o.source.state(), "a text with no shared size has no tag")
    WP.SelectText("name")
    ns.Player.Reset("rail.on")

    -- Follow global takes the texts of the page, Reset section gives them their own look back.

    press(win.actions.follow)
    T.near(ns.Player.Settings()["amount.size"], 21 / 1.2, 1e-9)
    press(win.actions.reset)
    T.eq(ns.Player.Settings()["amount.source"], ns.Player.DEFAULTS["amount.source"])
    T.isnil(rawget(ns.Player.Settings(), "globalFollow"))
    ns.Workspace.Close()
    clean()
end)

T.test("global text pages: a nameplate set follows on its own, and its reset marks agree", function()
    local _, ns = W.fresh()
    setAll(ns)
    local win = tab(ns, "plates", "rail")
    T.eq(ns.Plates.Editing(), "target")
    row(win, "Settings for").o.set("other")
    local size = row(win, "Name size (px)")
    T.eq(size.o.source.state(), "local")
    size.o.source.use()
    T.eq(size.o.source.state(), "global")
    T.eq(size.o.get(), 19)
    T.truthy(size.o.reset.isDefault(), "nothing of its own")
    T.eq(ns.Plates.Opt("nameSize", "target"), 12)
    size.o.set(9)
    T.falsy(size.o.reset.isDefault())
    size.o.reset.run()
    T.eq(size.o.get(), 19, "its reset has it follow again")
    press(win.actions.reset)
    T.eq(size.o.get(), 12)
    T.eq(size.o.source.state(), "local")
    press(win.actions.follow)
    T.eq(row(win, "Level size (px)").o.get(), 19)
    near(ns.Plates.Opt("nameColor", "other"), BLUE)
    T.eq(row(win, "Level color").o.get(), "daylight", "a level keeps its difficulty's color")
    T.eq(ns.Links.Of("plates.other", "levelColor"), nil)
    ns.Workspace.Close()
    clean()
end)

T.test("global text pages: Reset section on the meters puts its outline, shadow and capitals back too", function()
    local _, ns = W.fresh()
    local win = tab(ns, "meters", "appearance")
    local d = ns.Meter.DEFAULTS
    for k, v in pairs({ outline = "OUTLINE", shadow = false, titleCase = "none", titleSize = 20, textSize = 9 }) do put(ns, "meter", k, v) end
    press(win.actions.reset)
    for _, k in ipairs({ "outline", "shadow", "titleCase", "titleSize", "textSize" }) do T.eq(read(ns, "meter")[k], d[k], k) end
    ns.Workspace.Close()
    clean()
end)

T.test("global text: a secret stored in place of a size or a color reads as none", function()
    local _, ns = W.fresh()
    local s = ns.Media.GeneralStore(true)
    rawset(s, "text.name", stub.Secret(30))
    rawset(s, "text.color", { 0.5, stub.Secret(0.5), 0.5 })
    T.eq(ns.Player.Settings()["rail.name.size"], ns.Style.IDENTITY_RAIL.name.size)
    T.eq(ns.Player.Settings()["rail.name.source"], "neutral")
    T.eq(text(ns.Links.Global("text.color")), text(ns.Links.Default("text.color")))
    ns.Player.Apply()
    clean()
end)
