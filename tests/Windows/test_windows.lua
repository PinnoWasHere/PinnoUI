local stub = require("stub")
local CW = require("charworld")
require("former_look").Use()

-- PinnoUI's Chromatic window (PinnoUI/Windows/Windows.lua, Study 044-045 B; docs/tasks/p3-window-shell.yaml)
-- on Daylight UI's real Character window in its fake character world: the switch, the shell and
-- header through the public paint, the body roles through the guarded internals, the version
-- check, the independent opacities, the settings page, and off giving every piece back as found.

local SKILLS = {
    CW.skill("Professions", { isHeader = true, skillID = 11 }),
    CW.skill("Leatherworking", { skillID = 165, skillLineCategoryID = 11, rank = 265, maxRank = 300 }),
    CW.skill("Skinning", { skillID = 393, skillLineCategoryID = 11, rank = 300, maxRank = 300 }),
}

local FACTIONS = {
    CW.faction("Alliance", 0, 0, 0, 0, { isHeader = true }),
    CW.faction("Stormwind", 6, 12600, 9000, 21000, { isChild = true, canSetInactive = true }),
}

local function load(version, spec, opts)
    spec = spec or {}
    spec.skills = spec.skills or SKILLS
    spec.factions = spec.factions or FACTIONS
    spec.pvp = spec.pvp or { renownLevel = 0, renownReputationEarned = 0, renownLevelThreshold = 750, maxLevel = 6 }
    spec.items = spec.items or { Head = CW.item("Crown of Tyranny", { quality = 3 }), Chest = CW.item("Tunic", { quality = 2 }) }
    local world = CW.world(spec)
    local DUI, ns = stub.LoadPlugin({ module = true, character = true, login = opts and opts.login, before = function()
        stub.addonMeta.DaylightUI = { Version = version or "3.4" }
        world()
    end })
    stub.RunTimers()
    return DUI, ns, DUI.Char
end

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

local function set(ns, key, v)
    ns.mod.db.windows[key] = v
    ns.Windows.Apply()
    stub.RunTimers()
end

local function openPage(C, frameName)
    ToggleCharacter(frameName)
    C.Follow.Tick()
    stub.RunTimers()
    return C.window.pages[C.window.current]
end

local function vc(t) return { t:GetVertexColor() } end

local function near(a, b, what)
    for i = 1, 3 do T.near(a[i], b[i], 1e-6, what) end
end

-- A bar track as drawn: Daylight UI's own while it shows, else PinnoUI's stand-in over it (alpha 0
-- when neither shows).
local function seenTrack(ns, t)
    if t:IsShown() then return vc(t) end
    local s = ns.Windows.StandIn and ns.Windows.StandIn(t)
    if s and s:IsShown() then return vc(s) end
    local c = vc(s or t)
    c[4] = 0
    return c
end

local function warrior(ns) return ns.Style.M028.classes.WARRIOR end

-- Every region and child frame under frame f: shown, alpha, size, anchors, and a seen texture's
-- vertex color and gradient, keyed by path. Paint is read only where it is seen: Daylight UI paints
-- a tab's line or a row's wash before it shows it, and a hidden page refills as it shows. skip:
-- frames left out; ignore: regions or frames whose own entry is left out.
local function anchors(r)
    local out = {}
    for i = 1, r:GetNumPoints() do
        local p, rel, relP, x, y = r:GetPoint(i)
        out[#out + 1] = { p, rel or "parent", relP, x or 0, y or 0 }
    end
    return out
end

local function snap(f, skip, ignore)
    local out = {}
    local function walk(frame, path)
        if skip and skip[frame] then return end
        for i, r in ipairs({ frame:GetRegions() }) do
            if not (ignore and ignore[r]) then
                local e = { r:IsShown(), r:GetAlpha(), r:GetWidth(), r:GetHeight(), anchors(r) }
                if r:GetObjectType() == "Texture" and r:IsVisible() then
                    e[#e + 1] = { r:GetVertexColor() }
                    local g = r.__gradient
                    e[#e + 1] = g and { g[2].r, g[2].g, g[2].b, g[2].a or 1, g[3].r, g[3].g, g[3].b, g[3].a or 1 } or "flat"
                end
                out[path .. "/r" .. i] = e
            end
        end
        for i, c in ipairs({ frame:GetChildren() }) do
            local p = path .. "/c" .. i
            if not (ignore and ignore[c]) then
                out[p] = { c:IsShown(), c:GetAlpha(), c:GetWidth() or 0, c:GetHeight() or 0, anchors(c) }
            end
            walk(c, p)
        end
    end
    walk(f, "")
    return out
end

local function sameValue(a, b, what)
    if type(a) == "table" and type(b) == "table" then
        T.eq(#b, #a, what .. " count")
        for j = 1, #a do sameValue(a[j], b[j], what .. "." .. j) end
    elseif type(a) == "number" then
        T.near(b, a, 1e-6, what)
    else
        T.eq(b, a, what)
    end
end

local function sameSnap(before, after, what)
    for k, v in pairs(before) do
        local w = after[k]
        T.truthy(w ~= nil, what .. ": " .. k .. " still there")
        for i, x in ipairs(v) do sameValue(x, w[i], what .. ": " .. k .. " field " .. i) end
    end
end

local function shellOf(DUI, f) return DUI.Style.GetShell(f) end

local function pickedTab(f)
    for _, b in ipairs(f.tabs) do if b.picked then return b end end
end

-- What the Character window has behind its open page, and the plate on its picked tab (WindowCharacter.lua).
local function sheetOf(ns, C) return ns.Windows.Kit.Sheet.Of(C.window) end
local function plateOf(ns, C) return ns.Windows.Kit.Sheet.Plate(pickedTab(C.window)) end

local function plated(ns, C, what)
    local p, tab = plateOf(ns, C), pickedTab(C.window)
    T.truthy(p and p.fill:IsVisible(), what .. ": the picked tab's plate")
    T.eq(tab.line:IsShown(), false, what .. ": Daylight UI's line under it hidden")
end

T.test("windows: off dresses nothing", function()
    local DUI, ns, C = load()
    T.eq(ns.DEFAULTS.windows.enabled, true, "on for a new player")
    openPage(C, "PaperDollFrame")
    ns.Windows.Apply()
    stub.RunTimers()
    T.eq(ns.Windows.State(), "off")
    T.isnil(ns.Windows.Body(C.window), "no body made")
    T.eq(shellOf(DUI, C.window):IsShown(), true, "Daylight UI's shell stays")
    T.falsy(DUI.APIReport.Painting("window"), "no window painter")
    noErrors()
end)

T.test("windows: the tokens are 044-045 B's export, the border the chat's", function()
    local _, ns = load()
    local d = ns.DEFAULTS.windows
    local B = { body = 75, border = 100, rule = 40, side = 100, wash = 21, tab = 100, track = 30,
        fill = 100, rarity = 100, footer = 30, shadow = 26, header = 0 }
    for k, pct in pairs(B) do T.near(d[k .. "Alpha"], pct / 100, 1e-9, k) end
    T.eq(d.borderSize, ns.Former.STORES.chat["window.border.size"]); T.eq(d.washSize, 3); T.eq(d.tabSize, 3); T.eq(d.raritySize, 2)
    near(d.bodyColor, ns.Style.Hex("161819"), "body #161819")
    for _, l in ipairs(ns.Style.WINDOW.layers) do
        if l[6] == "accent" then T.eq(d[l[1] .. "Source"], "class", l[1] .. " follows the class") end
    end
end)

T.test("windows: on dresses the Character window's shell and header through the paint, claiming nothing", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    set(ns, "enabled", true)
    T.eq(ns.Windows.State(), "on")
    for _, part in ipairs({ "shell", "topLine", "rule", "tabs", "title" }) do
        T.falsy(DUI.APIReport.Owned("window", part), "claims nothing: " .. part)
    end
    T.eq(shellOf(DUI, f):IsShown(), false, "Daylight UI's shell hidden")
    local b = ns.Windows.Body(f)
    T.truthy(b and b:IsShown(), "PinnoUI's body")
    require("reach").under(b, f, "the window")
    local well = b.housing.well
    T.truthy(well and well:IsShown(), "background drawn")
    local c = vc(well)
    near(c, ns.Style.Hex("161819"), "background color")
    T.near(c[4], 0.75, 1e-6, "background 75%")
    local rule = f.rule
    T.near(vc(rule)[4], 0, 1e-6, "no header rule: its strip has a dividing line")
    T.truthy(b.band:IsShown() and b.bandFoot:IsShown(), "the title's strip and its line")
    T.near(vc(f.topLine)[4], 0, 1e-6, "no top line: B has none")
    local tab = pickedTab(f)
    T.truthy(tab, "fixture: a picked tab")
    plated(ns, C, "on")
    near(vc(plateOf(ns, C).fill), warrior(ns)[1], "in the class color")
    noErrors()
end)

T.test("windows: only the hosts' windows are dressed; another Daylight UI window keeps its look", function()
    local DUI, ns, C = load()
    local other = DUI.Win.New({ name = "DaylightUIProbeWindow", w = 300, h = 200 })
    local before = snap(other)
    set(ns, "enabled", true)
    T.isnil(ns.Windows.Body(other), "no body on another window")
    T.eq(shellOf(DUI, other):IsShown(), true)
    sameSnap(before, snap(other), "other window")
    T.isnil(ns.Windows.Body(C.window), "the closed Character window waits to show (docs/tasks/p3-window-reach.yaml)")
    openPage(C, "PaperDollFrame")
    T.truthy(ns.Windows.Body(C.window), "the Character window is dressed as it shows")
    noErrors()
end)

-- The leaning plate of a list's picked row: its fill, or nil while it has none.
local function pickOf(ns, row)
    local o = ns.Windows.Kit.Page.Plate(row)
    return o and o.cell.fill:IsShown() and o.cell.fill or nil
end

T.test("windows: a list page's selected row, section rules and bars take B's roles", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "SkillsFrame")
    local L = page.list
    local row
    for _, r in ipairs(L.rows) do
        if r.item and r.item.kind ~= "head" then row = r break end
    end
    T.truthy(row, "fixture: a skill row")
    row:GetScript("OnClick")(row)
    stub.RunTimers()
    local pair = warrior(ns)
    T.truthy(pickOf(ns, row), "the picked row stands on its plate")
    near(vc(pickOf(ns, row)), pair[1], "the plate in the class color")
    T.falsy(row.pick:IsShown() or row.mark:IsShown(), "Daylight UI's wash and edge hidden")
    T.truthy(row.bar.leanEnd and row.bar.leanEnd.front:IsShown(), "the bar's fill ends on a lean")
    local head = L.rows[1]
    T.eq(head.item.kind, "head", "fixture: a header row")
    near(vc(head.line), ns.Style.COMIC.ink, "a heading's rule in ink")
    near(seenTrack(ns, row.bar.track), ns.Style.Hex("777980"), "track color")
    T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "track 30%")
    local pane = page.pane
    local o = sheetOf(ns, C)
    T.eq(pane.bg:IsShown(), false, "Daylight UI's pane fill hidden")
    T.truthy(o and o.side:IsShown(), "PinnoUI's pane fill")
    T.near(vc(o.side)[4], 1, 1e-6, "side pane 100%")
    T.truthy(o.sideLine:IsShown(), "pane edge")
    near(vc(o.sideLine), ns.Style.COMIC.ink, "the pane edge in ink")
    T.falsy(o.foot:IsShown() or o.stage:IsShown(), "a list page has no foot strip and no dots")
    noErrors()
end)

local function gradientOf(t)
    local g = t.__gradient
    if not g then return nil end
    return { g[2].r, g[2].g, g[2].b, g[3].r, g[3].g, g[3].b }
end

T.test("windows: a standing's bar keeps its own color; own progress takes the class pair", function()
    local _, ns, C = load()
    local page = openPage(C, "ReputationFrame")
    local row
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.kind ~= "head" and r.item.bar then row = r break end
    end
    T.truthy(row, "fixture: a faction row with a bar")
    local fillBefore, gradBefore = vc(row.bar.fill), gradientOf(row.bar.fill)
    set(ns, "enabled", true)
    openPage(C, "ReputationFrame")
    T.deq(vc(row.bar.fill), fillBefore, "standing fill's color untouched")
    T.deq(gradientOf(row.bar.fill), gradBefore, "standing fill's gradient untouched")
    T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "its track is B's")
    local skills = openPage(C, "SkillsFrame")
    local skill
    for _, r in ipairs(skills.list.rows) do
        if r.item and r.item.kind ~= "head" and r.item.bar then skill = r break end
    end
    T.truthy(skill, "fixture: a skill row with a bar")
    local pair = warrior(ns)
    local g = gradientOf(skill.bar.fill)
    T.truthy(g, "own progress drawn as a pair")
    near({ g[1], g[2], g[3] }, pair[2], "starts at the pair's dark end")
    near({ g[4], g[5], g[6] }, pair[1], "ends at the pair's light end")
    local pvp = openPage(C, "PVPRankFrame")
    local cards = 0
    for _, card in pairs(pvp.cards) do
        local over = ns.Windows.Overlay(card.fill)
        T.truthy(over and over:IsShown(), "card fill")
        T.near(vc(over)[4], 1, 1e-6, "PvP card 100%")
        T.eq(card.fill:IsShown(), false, "Daylight UI's card fill hidden")
        cards = cards + 1
    end
    T.eq(cards, 4, "every PvP card")
    noErrors()
end)

T.test("windows: gear slots wear a 2 px edge in their quality color; an empty slot is a dark well in the button border", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "PaperDollFrame")
    local head, wrist = C.Slots.frames.Head, C.Slots.frames.Wrist
    T.eq(head.edge.frame:IsShown(), false, "Daylight UI's outline hidden")
    local o = ns.Windows.Outline(head)
    T.truthy(o and o.top and o.top:IsShown(), "PinnoUI's edge")
    near(vc(o.top), ns.Style.QUALITY[3], "rare's color in the comic look")
    local _, _, _, _, y = o.top:GetPoint(1)
    T.near(y, ns.Geometry.Px(head.icon, 2), 1e-6, "2 px out")
    local e = ns.Windows.Outline(wrist)
    T.falsy(e.top and e.top:IsShown(), "no quality edge on an empty slot")
    near(vc(e.ink.top), ns.Windows.Kit.values.buttonEdge.color, "the button border round it")
    local well = ns.Windows.Kit.Sheet.Well(wrist)
    T.truthy(well and well:IsShown(), "the well over its picture")
    T.isnil(ns.Windows.Kit.Sheet.Well(head), "none over an item")
    local s = sheetOf(ns, C)
    T.truthy(s.foot:IsShown() and s.footLine:IsShown() and s.stage:IsShown(), "the foot strip, its line and the dots")
    T.eq(page.foot.line:IsShown(), false, "Daylight UI's footer rule hidden")
    near(vc(s.stage), warrior(ns)[1], "the dots in the class color")
    noErrors()
end)

T.test("windows: the footer's words are in the font of the button beside them, and a gear slot's stay in the window font", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "PaperDollFrame")
    local title = ns.Media.FontFile("pinlineDisplay")
    T.eq((page.foot.sets.text:GetFont()), title, "fixture: the button's words")
    for _, key in ipairs({ "level", "dura", "ammo" }) do T.eq((page.foot[key]:GetFont()), title, key) end
    T.eq((C.Slots.frames.Head.name:GetFont()), ns.Media.WindowFile("strong"), "an item's name")
    set(ns, "enabled", false)
    T.truthy(page.foot.level:GetFont() ~= title, "Daylight UI's own font again")
    noErrors()
end)

T.test("windows: another addon's page in the window keeps its own look", function()
    local _, ns, C = load()
    C.Window.Register("advisor", { Available = function() return true end, Build = function(page)
        page.pane = C.List.Pane(page)
        page.list = C.List.Make(page, {})
    end })
    openPage(C, "PaperDollFrame")
    set(ns, "enabled", true)
    C.Window.ShowPage("advisor")
    stub.RunTimers()
    local p = C.window.pages.advisor
    T.truthy(p, "fixture: the page is built")
    T.isnil(ns.Windows.Overlay(p.pane.bg), "no fill over its pane")
    T.eq(p.pane.bg:IsShown(), true, "its pane's own fill")
    local s = sheetOf(ns, C)
    for name, t in pairs(s) do T.falsy(t:IsShown(), "nothing of the sheet: " .. name) end
    noErrors()
end)

T.test("windows: every opacity is its own, and 0 draws nothing", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "SkillsFrame")
    set(ns, "bodyAlpha", 0)
    local b = ns.Windows.Body(C.window)
    T.falsy(b.housing.well and b.housing.well:IsShown(), "no background at 0")
    local s = sheetOf(ns, C)
    T.near(vc(s.side)[4], 1, 1e-6, "the side pane keeps its own")
    set(ns, "sideAlpha", 0)
    T.falsy(s.side:IsShown(), "no pane fill at 0")
    T.eq(page.pane.bg:IsShown(), false, "nor Daylight UI's")
    T.eq(s.sideLine:IsShown(), true, "the pane edge keeps its own")
    set(ns, "strokeAlpha", 0.5)
    T.near(vc(s.sideLine)[4], 0.5, 1e-6, "dividing lines 50%")
    set(ns, "shadowAlpha", 0)
    T.falsy(b.shade.top and b.shade.top:IsShown(), "no shadow at 0")
    set(ns, "headerAlpha", 0.5)
    T.truthy(b.band and b.band:IsShown(), "header tint drawn once above 0")
    noErrors()
end)

T.test("windows: a custom color replaces the class pigment on that layer only", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    openPage(C, "PaperDollFrame")
    set(ns, "stageColor", { 0.1, 0.2, 0.3 })
    near(vc(sheetOf(ns, C).stage), warrior(ns)[1], "Class color still")
    set(ns, "stageSource", "custom")
    near(vc(sheetOf(ns, C).stage), { 0.1, 0.2, 0.3 }, "custom")
    near(vc(plateOf(ns, C).fill), warrior(ns)[1], "the tab keeps the class color")
    noErrors()
end)

T.test("windows: off gives the whole window back as Daylight UI drew it", function()
    local DUI, ns, C = load()
    local f = C.window
    local function visit()
        for _, id in ipairs({ "SkillsFrame", "PVPRankFrame", "PaperDollFrame" }) do openPage(C, id) end
    end

    -- Daylight UI's own page switches repaint the footer's button, so the baseline is taken after
    -- the same visits the dressed window gets.

    visit()
    visit()
    local before = snap(f)
    set(ns, "enabled", true)
    visit()
    set(ns, "enabled", false)
    T.eq(ns.Windows.State(), "off")
    T.eq(shellOf(DUI, f):IsShown(), true, "shell back")
    local skip = { [ns.Windows.Body(f)] = true }
    sameSnap(before, snap(f, skip), "after off")
    visit()
    sameSnap(before, snap(f, skip), "after off, every page seen again")
    T.falsy(DUI.APIReport.Painting("window"), "no painter left")
    noErrors()
end)

local function flat(t, prefix, out)
    out = out or {}
    for k, v in pairs(t) do
        local key = (prefix or "") .. tostring(k)
        if type(v) == "table" then flat(v, key .. ".", out) else out[key] = tostring(v) end
    end
    return out
end

T.test("windows: no Daylight UI setting is written, in a fight or out, and PinnoUI off takes it all back", function()
    local DUI, ns, C = load()
    openPage(C, "SkillsFrame")
    local before = flat(C.module.db)
    local general = flat(DUI.DB.General())
    stub.secure = true
    stub.EnterCombat()
    set(ns, "enabled", true)
    openPage(C, "PaperDollFrame")
    T.eq(stub.lockErrors or 0, 0, "nothing protected touched")
    noErrors()
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    T.deq(flat(C.module.db), before, "the Character module's settings")
    T.deq(flat(DUI.DB.General()), general, "General's settings")
    ns.mod.db.enabled = false
    ns.Windows.Apply()
    stub.RunTimers()
    T.eq(ns.Windows.State(), "off", "PinnoUI off takes the windows back")
    T.eq(DUI.Style.GetShell(C.window):IsShown(), true)
    noErrors()
end)

-- Counts the calls PinnoUI itself makes to Daylight UI's function tbl[name]. A call made inside
-- Daylight UI's own work (its repaint after API.Off) is Daylight UI's, and is not counted.
local function pinnoCalls(tbl, name, count)
    local orig = tbl[name]
    tbl[name] = function(...)
        local level = 2
        while true do
            local info = debug.getinfo(level, "S")
            if not info then break end
            local src = info.source or ""
            if info.what ~= "C" and not src:find("[/\\]API%.lua$") and not src:find("[/\\]Core%.lua$") then
                if src:find("PinnoUI[/\\]%u[%w/\\]+%.lua$") then count.n = count.n + 1 end
                break
            end
            level = level + 1
        end
        return orig(...)
    end
end

local function countInternals(DUI, C)
    local calls = { n = 0 }
    for _, at in ipairs({ { C.List, "Draw" }, { C.List, "PaintBar" }, { C.Colors, "Tab" }, { C.Colors, "Line" },
        { C.Slots, "Paint" }, { C.Window, "Refresh" }, { DUI.Widgets, "Tint" }, { DUI.Widgets, "PaintBarTexture" },
        { DUI.APIReport, "Owned" } }) do
        pinnoCalls(at[1], at[2], calls)
    end
    for _, def in pairs(C.Window.pages) do
        if type(def.Refresh) == "function" then pinnoCalls(def, "Refresh", calls) end
    end
    return calls
end

-- Review round 2, finding B: a failed check dresses nothing, public pieces included.
T.test("windows: an API PinnoUI is not written on dresses nothing and calls no internal", function()
    local DUI, ns, C = load()
    DUI.API.minor = 31
    local f = C.window
    T.falsy(ns.Daylight.Windows.Checked(), "fixture: unchecked")
    local calls = countInternals(DUI, C)
    openPage(C, "PaperDollFrame")
    local before = snap(f)
    set(ns, "enabled", true)
    T.eq(ns.Windows.State(), "off")
    T.isnil(ns.Windows.Body(f), "no body")
    T.falsy(DUI.APIReport.Painting("window"), "no paint")
    T.eq(shellOf(DUI, f):IsShown(), true, "Daylight UI's shell")
    T.isnil(ns.Windows.Outline(C.Slots.frames.Head), "no PinnoUI edge")
    sameSnap(before, snap(f), "the whole window Daylight UI's")
    set(ns, "bodyAlpha", 0.5)
    openPage(C, "SkillsFrame")
    T.eq(calls.n, 0, "no internal called")
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

T.test("windows: Daylight UI's style change keeps the dressing", function()
    local DUI, ns, C = load()
    set(ns, "enabled", true)
    openPage(C, "PaperDollFrame")
    DUI.Fire("StyleChanged")
    stub.RunTimers()
    T.eq(shellOf(DUI, C.window):IsShown(), false, "shell still hidden")
    T.near(vc(C.window.rule)[4], 0, 1e-6, "still no header rule")
    plated(ns, C, "still")
    noErrors()
end)

T.test("windows: the page has a switch, a control a layer and its sizes; opening it writes nothing", function()
    local _, ns = load()
    local listed = false
    for _, id in ipairs(ns.Workspace.Listed()) do listed = listed or id == "windows" end
    T.truthy(listed, "a Windows page")
    local stored = {}
    for k, v in pairs(ns.mod.db.windows) do stored[k] = v end
    ns.Workspace.Open("windows")
    local labels = {}
    labels["PinnoUI windows"] = true
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and (c.o.label or c.text and c.text:GetText())
            if label then labels[type(label) == "function" and label() or label] = true end
        end
    end
    T.truthy(labels["PinnoUI windows"], "the switch")
    for _, l in ipairs(ns.Style.WINDOW.layers) do
        T.truthy(labels[l[2] .. " (%)"], l[2])
        if l[5] then T.truthy(labels[(l.sizeLabel or l[2] .. " size") .. " (px)"], l[2] .. " size") end
    end
    for k, v in pairs(stored) do T.eq(ns.mod.db.windows[k], v, "unchanged: " .. k) end
    noErrors()
end)

-- == Review round 1 (docs/tasks/p3-window-shell-review1.md) ==

local HOOK_NAMES = { "tab", "line", "draw", "bar", "slot", "page" }

local function firstRow(L, withBar)
    for _, r in ipairs(L.rows) do
        if r.item and r.item.kind ~= "head" and (not withBar or r.item.bar) then return r end
    end
end

-- Retail has neither Skills nor PvP there.
local PAGES = os.getenv("PINNOUI_GAME") == "retail" and { "ReputationFrame", "PaperDollFrame", "ReputationFrame" }
    or { "SkillsFrame", "PVPRankFrame", "ReputationFrame", "PaperDollFrame", "SkillsFrame" }

local function visitAll(C)
    for _, id in ipairs(PAGES) do
        openPage(C, id)
    end
end

-- Finding 1, on Daylight UI's own switch (its test_character.lua "the game's window's link
-- switches back to Daylight UI's").
T.test("windows: switching from the game's Character window waits for Daylight UI's to be ready, with no error", function()
    local DUI, ns, C = load(nil, nil, { login = false })
    DUI.DB.Active().modules.Character = { enabled = false }
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    set(ns, "enabled", true)
    T.eq(ns.Windows.State(), "on")
    ToggleCharacter("SkillsFrame")
    T.isnil(C.window, "fixture: nothing built while the game's is picked")
    C.swap.link:Click()
    stub.RunTimers()
    C.Follow.Tick()
    stub.RunTimers()
    T.truthy(C.window and C.Window.IsOpen(), "fixture: Daylight UI's window took over")
    T.eq(C.window.current, "skills", "fixture: on the same page")
    noErrors()
    local hooks = ns.Windows.Hooks()
    for _, name in ipairs(HOOK_NAMES) do T.truthy(hooks[name], "the " .. name .. " hook") end
    T.eq(shellOf(DUI, C.window):IsShown(), false, "the shell dressed")
    plated(ns, C, "dressed")
    local page = C.window.pages.skills
    T.eq(page.pane.bg:IsShown(), false, "the open page dressed")
    T.truthy(sheetOf(ns, C).side:IsShown())
end)

-- Finding 2: Daylight UI refuses a hook on a table the game also names (API.lua gameTable).
T.test("windows: a refused hook leaves its own pieces Daylight UI's; the other hooks still dress", function()
    local _, ns, C = load()
    _G.PinnoUITestSlots = C.Slots
    set(ns, "enabled", true)
    _G.PinnoUITestSlots = nil
    openPage(C, "PaperDollFrame")
    local hooks = ns.Windows.Hooks()
    T.isnil(hooks.slot, "fixture: the slot hook was refused")
    T.truthy(hooks.tab and hooks.page, "the others were made")
    local head = C.Slots.frames.Head
    T.eq(head.edge.frame:IsShown(), true, "Daylight UI's edge stays")
    T.isnil(ns.Windows.Outline(head), "no PinnoUI edge over it")
    local e = {}
    for k, v in pairs(head.entry) do e[k] = v end
    e.quality = 2
    C.Slots.Paint(head, e, head.opts)
    T.eq(head.edge.frame:IsShown(), true, "a rare made uncommon: Daylight UI's edge shows its new color")
    T.isnil(ns.Windows.Outline(head))
    plated(ns, C, "still dressed")
    noErrors()
end)

-- Finding 3; review round 2, finding B.
T.test("windows: a version check lost while on gives the whole window back, public pieces too, with no internal called", function()
    local DUI, ns, C = load()
    local f = C.window
    local calls = countInternals(DUI, C)
    visitAll(C)
    local skills = f.pages.skills
    firstRow(skills.list):GetScript("OnClick")(firstRow(skills.list))
    stub.RunTimers()
    visitAll(C)
    local before = snap(f)
    set(ns, "enabled", true)
    visitAll(C)
    T.near(seenTrack(ns, firstRow(skills.list).bar.track)[4], 0.30, 1e-6, "fixture: dressed")
    T.eq(shellOf(DUI, f):IsShown(), false, "fixture: the shell dressed")
    DUI.API.minor = 31
    T.falsy(ns.Daylight.Windows.Checked(), "fixture: the check now fails")
    calls.n = 0
    set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off", "nothing dressed")
    T.isnil(next(ns.Windows.Hooks()), "every hook ended")
    T.eq(ns.Windows.Pending(), 0, "every piece given back")
    T.falsy(DUI.APIReport.Painting("window"), "the paint stopped")
    T.eq(shellOf(DUI, f):IsShown(), true, "Daylight UI's shell back")
    T.falsy(ns.Windows.Body(f):IsShown(), "PinnoUI's body gone")
    sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), "after the check was lost")
    visitAll(C)
    sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), "every page seen again")
    T.eq(calls.n, 0, "no internal called while giving back, nor after")
    set(ns, "sideAlpha", 0.9)
    set(ns, "enabled", false)
    set(ns, "enabled", true)
    T.eq(ns.Windows.State(), "off", "nor a new start under the unchecked version")
    T.eq(skills.pane.bg:IsShown(), true)
    T.falsy(sheetOf(ns, C).side:IsShown())
    T.eq(calls.n, 0)
    noErrors()
end)

-- Finding 4.
T.test("windows: a piece that refuses to go back is tried again; the rest goes back and the paint stops", function()
    local DUI, ns, C = load()
    set(ns, "enabled", true)
    local pvp = openPage(C, "PVPRankFrame")
    local page = openPage(C, "SkillsFrame")
    local bg = page.pane.bg
    bg.SetShown = function() error("refused SetShown") end
    set(ns, "enabled", false)
    T.eq(ns.Windows.State(), "off")
    T.falsy(DUI.APIReport.Painting("window"), "the paint stopped")
    T.eq(shellOf(DUI, C.window):IsShown(), true, "the shell back")
    for _, card in pairs(pvp.cards) do T.eq(card.fill:IsShown(), true, "every card back") end
    T.eq(C.Slots.frames.Head.edge.frame:IsShown(), true, "the gear edges back")
    T.eq(ns.Windows.Pending(), 1, "the refused piece waits")
    T.eq(bg:IsShown(), false)
    bg.SetShown = nil
    stub.RunTimers()
    T.eq(ns.Windows.Pending(), 0, "tried again")
    T.eq(bg:IsShown(), true, "and back")
    for _, err in ipairs(stub.errors) do T.truthy(tostring(err):find("refused SetShown", 1, true), "only the refusal: " .. tostring(err)) end
    wipe(stub.errors)
    set(ns, "enabled", true)
    C.window.IsShown = function() error("refused IsShown") end
    local ok, err = pcall(set, ns, "bodyAlpha", 0.5)
    T.truthy(ok, "a repaint lets no error out: " .. tostring(err))
    C.window.IsShown = nil
end)

-- Finding 5, with a tab and page made as Glowey's Gear makes its advisor's (GloweyGear/Advisor.lua).
T.test("windows: Gear Advisor's tab and page keep their own look, and no look change refills a page", function()
    local DUI, ns, C = load()
    local refills = 0
    C.Window.Register("advisor", { Available = function() return true end, Build = function(page) page.gg = true end,
        Refresh = function() refills = refills + 1 end })
    local f = C.window
    local b = DUI.Widgets.Tab(f, "Gear Advisor", { size = DUI.Win.TAB_SIZE, paintLine = function(t) C.Colors.Tab(t, 1) end })
    b.id = "advisor"
    f.tabs[#f.tabs + 1] = b
    openPage(C, "PaperDollFrame")
    C.Window.ShowPage("advisor")
    stub.RunTimers()
    T.truthy(b.picked, "fixture: the advisor's tab picked")
    local line, h = vc(b.line), b.lineRest:GetHeight()
    local n = refills
    set(ns, "enabled", true)
    T.eq(refills, n, "turning on refills no other addon's page")
    C.Window.ShowPage("character")
    C.Window.ShowPage("advisor")
    stub.RunTimers()
    sameValue(line, vc(b.line), "the advisor's tab line")
    T.eq(b.lineRest:GetHeight(), h, "its height")
    n = refills
    set(ns, "tabAlpha", 0)
    set(ns, "bodyAlpha", 0.5)
    set(ns, "sideAlpha", 0.1)
    T.eq(refills, n, "a look change refills nothing")
    sameValue(line, vc(b.line), "the advisor's tab line at a tab opacity of 0")
    set(ns, "enabled", false)
    sameValue(line, vc(b.line), "and after off")
    noErrors()
end)

-- Finding 6, with the client's one texture alpha (stub.AlphaRule).
T.test("windows: Daylight UI's palette changes keep hidden pieces hidden; off gives back its colors of now", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local DUI, ns, C = load()
        set(ns, "enabled", true)
        local pvp = openPage(C, "PVPRankFrame")
        local _, card = next(pvp.cards)
        local skills = openPage(C, "SkillsFrame")
        local row = firstRow(skills.list, true)
        DUI:Set("general", "palette", { ["character.inset"] = { 0.2, 0.3, 0.4, 0.58 }, ["widget.barTrack"] = { 0.5, 0.6, 0.7, 0.1 } })
        stub.RunTimers()
        T.eq(card.fill:IsShown(), false, "the card fill stays hidden")
        T.near(vc(ns.Windows.Overlay(card.fill))[4], 1, 1e-6, "PinnoUI's card 100%")
        set(ns, "sideAlpha", 0)
        T.eq(card.fill:IsShown(), false, "at 0 nothing shows")
        T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "the track stays B's")
        set(ns, "enabled", false)
        T.eq(card.fill:IsShown(), true, "the card back")
        near(vc(card.fill), { 0.2, 0.3, 0.4 }, "in the palette's color of now")
        T.near(vc(card.fill)[4], 0.58, 1e-6, "at its alpha")
        near(vc(row.bar.track), { 0.5, 0.6, 0.7 }, "the track in the palette's color of now")
        T.near(vc(row.bar.track)[4], 0.1, 1e-6)
        DUI:Set("general", "palette", { ["widget.barTrack"] = { 0.9, 0.8, 0.7, 0.2 } })
        stub.RunTimers()
        near(vc(row.bar.track), { 0.9, 0.8, 0.7 }, "and the palette's next change reaches it")
        near(vc(card.fill), C.List.INSET, "and the card's")
        noErrors()
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

-- Finding 7 (an unchecked version now starts no paint: test above).
T.test("windows: off leaves the tabs' widths and the title's anchors as Daylight UI laid them out", function()
    local _, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local widths = {}
    for i, b in ipairs(f.tabs) do widths[i] = b:GetWidth() end
    local title, sub = anchors(f.title), anchors(f.sub)
    local before = snap(f)
    set(ns, "enabled", true)
    set(ns, "enabled", false)
    for i, b in ipairs(f.tabs) do T.near(b:GetWidth(), widths[i], 1e-6, "tab " .. b.id .. " width") end
    sameValue(title, anchors(f.title), "the title's anchors")
    sameValue(sub, anchors(f.sub), "the sub line's anchors")
    sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), "after off")
    noErrors()
end)

-- Finding 8, with Daylight UI's Silk bar and background textures.
T.test("windows: textured bars: the track's texture and the fill's shading follow the opacities and go back", function()
    local DUI, ns, C = load()
    DUI:Set("general", "windowBar", "silk")
    DUI:Set("general", "windowBack", "silk")
    stub.RunTimers()
    local skills = openPage(C, "SkillsFrame")
    local bar = firstRow(skills.list, true).bar
    T.truthy(bar.trackGrain and bar.trackGrain:IsShown(), "fixture: a textured track")
    T.truthy(bar.grain and bar.grain:IsShown(), "fixture: a shaded fill")
    local grainA, grainTrack = bar.grain:GetAlpha(), vc(bar.trackGrain)
    set(ns, "enabled", true)
    near(seenTrack(ns, bar.trackGrain), ns.Style.Hex("777980"), "the textured track in B's color")
    T.near(seenTrack(ns, bar.trackGrain)[4], 0.30, 1e-6, "at B's 30%")
    set(ns, "trackAlpha", 0)
    T.near(seenTrack(ns, bar.trackGrain)[4], 0, 1e-6, "0 shows no track")
    set(ns, "trackAlpha", 1)
    T.near(seenTrack(ns, bar.trackGrain)[4], 1, 1e-6, "100% is 100%")
    set(ns, "fillAlpha", 0)
    T.near(bar.grain:GetAlpha(), 0, 1e-6, "no shading on an unseen fill")
    DUI.Fire("RepaintCore")
    DUI.Fire("StyleChanged")
    stub.RunTimers()
    T.near(seenTrack(ns, bar.trackGrain)[4], 1, 1e-6, "kept over Daylight UI's own repaint of its textures")
    set(ns, "enabled", false)
    sameValue(grainTrack, vc(bar.trackGrain), "the textured track back")
    T.near(bar.grain:GetAlpha(), grainA, 1e-6, "the shading back")
    noErrors()
end)

-- Finding 9 (studio/phase3/handoff/04-Windows/01-contracts/INTEGRATION.md item 4).
T.test("windows: another painter's rule, top line and tabs stay its own, on and off", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    DUI.API.For("Peer").Paint("window", function(w, parts)
        if w ~= f then return end
        parts.rule:SetVertexColor(1, 0, 0, 0.7)
        parts.topLine:SetVertexColor(0, 1, 0, 0.8)
        for _, b in ipairs(parts.tabs) do
            if b.picked then b.line:SetVertexColor(0, 0, 1, 0.8) end
        end
    end, { owns = { "rule", "topLine", "tabs" } })
    stub.RunTimers()
    local tab = pickedTab(f)
    local rule, top, line = vc(f.rule), vc(f.topLine), vc(tab.line)
    local ruleH, restH = f.rule:GetHeight(), tab.lineRest:GetHeight()
    T.near(rule[4], 0.7, 1e-6, "fixture: the peer's rule")
    set(ns, "enabled", true)
    sameValue(rule, vc(f.rule), "the rule the peer's")
    sameValue(top, vc(f.topLine), "the top line the peer's")
    sameValue(line, vc(tab.line), "the tab the peer's")
    T.eq(f.rule:GetHeight(), ruleH, "the rule's size Daylight UI's")
    T.eq(tab.lineRest:GetHeight(), restH, "the tab line's size Daylight UI's")
    T.truthy(ns.Windows.Body(f):IsShown(), "the unclaimed shell still dressed")
    set(ns, "enabled", false)
    sameValue(rule, vc(f.rule), "after off: the rule the peer's")
    sameValue(top, vc(f.topLine), "the top line the peer's")
    sameValue(line, vc(tab.line), "the tab the peer's")
    noErrors()
end)

-- Finding 10.
T.test("windows: a Character scale change measures PinnoUI's pieces again", function()
    local DUI, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "PaperDollFrame")
    local f, size = C.window, ns.Windows.Kit.values.stroke.size
    local s = sheetOf(ns, C)
    local was = s.sideLine:GetWidth()
    for _, scale in ipairs({ 1.5, 0.8 }) do
        DUI:Set("Character", "scale", scale)
        stub.RunTimers()
        T.truthy(math.abs(ns.Geometry.Px(f, size) - was) > 1e-6, "fixture: the scale moved the grid")
        T.near(s.sideLine:GetWidth(), ns.Geometry.Px(f, size), 1e-9, "pane edge at " .. scale)
        local head = page.stats.groups[page.stats.list[1]].head
        T.near(ns.Windows.Kit.Sheet.Box(head).line:GetHeight(), ns.Geometry.Px(page.stats.content, 3), 1e-9, "a stat box's line 3 px at " .. scale)
        plated(ns, C, "at " .. scale)
    end
    noErrors()
end)

-- Finding 11 (docs/areas/production.md: a secret-aspected ancestor makes every alpha below it secret).
T.test("windows: a secret alpha above Daylight UI's pieces is never kept or compared: that piece is left alone", function()
    local DUI, ns, C = load()
    DUI:Set("general", "windowBar", "silk")
    stub.RunTimers()
    local skills = openPage(C, "SkillsFrame")
    local bar = firstRow(skills.list, true).bar
    rawset(skills, "__secretAlpha", true)
    T.truthy(stub.Plain(bar.grain:GetAlpha()) ~= bar.grain:GetAlpha(), "fixture: the shading's alpha reads secret")
    local grainA = stub.Plain(bar.grain:GetAlpha())
    set(ns, "enabled", true)
    set(ns, "fillAlpha", 0)
    T.eq(stub.Plain(bar.grain:GetAlpha()), grainA, "the shading left as Daylight UI drew it")
    set(ns, "enabled", false)
    T.eq(stub.Plain(bar.grain:GetAlpha()), grainA)
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

-- == Review round 2 (docs/tasks/p3-window-shell-review2.md) ==

-- Whether the caller of the function at level 2 is PinnoUI itself (through Daylight UI's guard
-- or hook machinery), not Daylight UI's own code.
local function fromPinno()
    local level = 3
    while true do
        local info = debug.getinfo(level, "S")
        if not info then return false end
        local src = info.source or ""
        if info.what ~= "C" and not src:find("[/\\]API%.lua$") and not src:find("[/\\]Core%.lua$") then
            return src:find("PinnoUI[/\\]%u[%w/\\]+%.lua$") ~= nil
        end
        level = level + 1
    end
end

-- t[name] refuses its next call made by PinnoUI itself (Daylight UI's own calls pass), once.
local function refuseOnce(t, name, why)
    local orig = t[name]
    local armed = true
    t[name] = function(...)
        if armed and fromPinno() then
            armed = false
            error(why, 0)
        end
        return orig(...)
    end
    return function() return armed end
end

local function onlyRefusals(why)
    for _, err in ipairs(stub.errors) do
        local ok = false
        for _, w in ipairs(why) do ok = ok or tostring(err):find(w, 1, true) ~= nil end
        T.truthy(ok, "only the refusal: " .. tostring(err))
    end
    wipe(stub.errors)
end

-- Finding A.
T.test("windows: the hooks starting on an open page leave a peer's title alone and fill the page only", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "SkillsFrame")
    DUI.API.For("Peer").Paint("window", function(w, parts)
        if w == f then parts.title:SetTextColor(0.1, 0.2, 0.3, 0.4) end
    end, { owns = { "title" } })
    stub.RunTimers()
    local title = { f.title:GetTextColor() }
    T.near(title[1], 0.1, 1e-6, "fixture: the peer's title")
    local headers = 0
    local paintHeader = C.Window.PaintHeader
    C.Window.PaintHeader = function(...)
        headers = headers + 1
        return paintHeader(...)
    end
    set(ns, "enabled", true)
    T.truthy(DUI.APIReport.Owned("window", "title"), "the peer still claims the title")
    sameValue(title, { f.title:GetTextColor() }, "the peer's title")
    T.eq(headers, 0, "the header is not painted again")
    T.near(seenTrack(ns, firstRow(f.pages.skills.list, true).bar.track)[4], 0.30, 1e-6, "the open page was filled and dressed")
    C.Window.PaintHeader = paintHeader
    noErrors()
end)

-- Finding C.
T.test("windows: each piece goes back with only its own internals; a missing one elsewhere holds nothing", function()
    local _, ns, C = load()
    local f = C.window
    local skills = openPage(C, "SkillsFrame")
    firstRow(skills.list):GetScript("OnClick")(firstRow(skills.list))
    stub.RunTimers()
    local before = snap(f)
    set(ns, "enabled", true)
    openPage(C, "SkillsFrame")
    T.near(seenTrack(ns, firstRow(skills.list, true).bar.track)[4], 0.30, 1e-6, "fixture: dressed")
    local quality = C.Gear.QualityColor
    C.Gear.QualityColor = nil
    set(ns, "enabled", false)
    T.eq(ns.Windows.Pending(), 0, "nothing waits")
    sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), "the page given back")
    C.Gear.QualityColor = quality
    noErrors()
end)

local function layoutOf(f)
    local out = { title = anchors(f.title), sub = anchors(f.sub) }
    for i, b in ipairs(f.tabs) do out[i] = { b:GetWidth(), anchors(b) } end
    return out
end

-- Finding D: a refused API.Off.
T.test("windows: a refused API.Off is tried again, and the layout read before it is put back after it", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local layout = layoutOf(f)
    set(ns, "enabled", true)
    local off = DUI.API.Off
    local armed = true
    DUI.API.Off = function(h)
        if armed then
            armed = false
            error("refused API.Off", 0)
        end
        return off(h)
    end
    set(ns, "enabled", false)
    DUI.API.Off = off
    stub.RunTimers()
    T.falsy(armed, "fixture: refused once")
    T.falsy(DUI.APIReport.Painting("window"), "the paint stopped on a later try")
    sameValue(layout, layoutOf(f), "the tabs' widths and the title's anchors")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused API.Off" })
end)

-- Finding D: API.Off missing through off, then on again before a retry.
T.test("windows: on again while the paint waits to stop takes that paint up; no second painter", function()
    local DUI, ns, C = load()
    openPage(C, "PaperDollFrame")
    set(ns, "enabled", true)
    local off = DUI.API.Off
    DUI.API.Off = nil
    set(ns, "enabled", false)
    T.truthy(DUI.APIReport.Painting("window"), "fixture: the paint still runs")
    T.truthy(ns.Windows.Pending() > 0, "and waits")
    set(ns, "enabled", true)
    T.eq(DUI.APIReport.Changes("PinnoUI").paints.window, 1, "one painter")
    T.eq(shellOf(DUI, C.window):IsShown(), false, "the window dressed")
    DUI.API.Off = off
    set(ns, "enabled", false)
    T.eq(DUI.APIReport.Changes("PinnoUI").paints.window, 0, "none left")
    T.falsy(DUI.APIReport.Painting("window"))
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

-- Finding D: a refused Unhook.
T.test("windows: a hook that will not unhook is kept, taken up again on, never made twice, and unhooked later", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    openPage(C, "PaperDollFrame")
    local h = ns.Windows.Hooks().slot
    T.truthy(h, "fixture: the slot hook")
    local unhook = ns.me.Unhook
    ns.me.Unhook = function(x, ...)
        if x == h then error("refused Unhook", 0) end
        return unhook(x, ...)
    end
    set(ns, "enabled", false)
    T.truthy(ns.Daylight.Alive(h), "fixture: still hooked")
    T.truthy(ns.Windows.Pending() > 0, "it waits")
    set(ns, "enabled", true)
    T.eq(ns.Windows.Hooks().slot, h, "taken up again, not made twice")
    set(ns, "enabled", false)
    ns.me.Unhook = unhook
    stub.RunTimers()
    T.falsy(ns.Daylight.Alive(h), "unhooked on a later try")
    T.eq(ns.Windows.Pending(), 0)
    T.eq(C.Slots.frames.Head.edge.frame:IsShown(), true)
    onlyRefusals({ "refused Unhook" })
end)

-- Finding E: PinnoUI's own piece refuses to hide.
T.test("windows: PinnoUI's own piece that refuses to hide is tried again", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "SkillsFrame")
    local over = sheetOf(ns, C).side
    over.Hide = function() error("refused Hide", 0) end
    set(ns, "enabled", false)
    T.eq(page.pane.bg:IsShown(), true, "Daylight UI's fill back")
    T.eq(over:IsShown(), true, "fixture: PinnoUI's would not hide")
    T.truthy(ns.Windows.Pending() > 0, "it waits")
    over.Hide = nil
    stub.RunTimers()
    T.eq(over:IsShown(), false, "hidden on a later try")
    ns.Windows.Apply()
    stub.RunTimers()
    T.eq(over:IsShown(), false, "and stays hidden")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused Hide" })
end)

-- Finding E: the title refuses its anchor while the layout goes back.
T.test("windows: a layout that refuses to go back is tried again; the title keeps its anchors", function()
    local _, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local layout = layoutOf(f)
    set(ns, "enabled", true)
    local armed = refuseOnce(f.title, "SetPoint", "refused SetPoint")
    ns.mod.db.windows.enabled = false
    ns.Windows.Apply()
    T.falsy(armed(), "fixture: refused once")

    -- Daylight UI lays its header out again on a later frame, so the layout's own retry is seen
    -- as outstanding work before then.

    T.truthy(ns.Windows.Pending() > 0, "the title's layout waits to go back")
    stub.RunTimers()
    f.title.SetPoint = nil
    sameValue(layout, layoutOf(f), "the layout back")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused SetPoint" })
end)

-- Finding E: Daylight UI's repaint fails inside API.Off, and its error is swallowed there.
T.test("windows: a header line Daylight UI's repaint did not reach is repainted by a public route", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local rule, top = vc(f.rule), vc(f.topLine)
    set(ns, "enabled", true)
    T.near(vc(f.rule)[4], 0, 1e-6, "fixture: dressed")
    local repaint = DUI.Win.Repaint
    local armed = true
    DUI.Win.Repaint = function(w, ...)
        if armed and w == f then
            armed = false
            error("refused repaint", 0)
        end
        return repaint(w, ...)
    end
    set(ns, "enabled", false)
    stub.RunTimers()
    DUI.Win.Repaint = repaint
    T.falsy(armed, "fixture: refused once")
    sameValue(rule, vc(f.rule), "the rule Daylight UI's")
    sameValue(top, vc(f.topLine), "the top line Daylight UI's")
    T.eq(ns.Windows.Pending(), 0)
    T.falsy(DUI.APIReport.Painting("window"))
    onlyRefusals({ "refused repaint" })
end)

-- Finding F, on the harness's secure enforcement (stub.secure).
T.test("windows: in a fight a protected frame waits for the fight's end, and the tries do not run out on it", function()
    local DUI, ns, C = load()
    local head = C.Slots.frames.Head
    openPage(C, "PaperDollFrame")
    local child = CreateFrame("Frame", nil, head.edge.frame)
    rawset(child, "__protected", true)
    stub.secure = true
    set(ns, "enabled", true)
    T.eq(head.edge.frame:IsShown(), false, "fixture: dressed before the fight")
    stub.EnterCombat()
    C.Slots.Paint(head, head.entry, head.opts)
    stub.RunTimers()
    T.eq(#stub.errors, 0, "no blocked Hide on an equipment repaint: " .. tostring(stub.errors[1]))
    DUI.API.minor = 31
    set(ns, "bodyAlpha", 0.5)
    T.eq(head.edge.frame:IsShown(), false, "the protected edge waits")
    T.truthy(ns.Windows.Pending() > 0, "and is outstanding")
    for _ = 1, 5 do stub.RunTimers() end
    T.eq(#stub.errors, 0, "nothing blocked: " .. tostring(stub.errors[1]))
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(head.edge.frame:IsShown(), true, "given back once the fight is over")
    T.falsy(ns.Windows.Outline(head).top:IsShown(), "PinnoUI's edge gone")
    T.eq(ns.Windows.Pending(), 0)
    T.falsy(DUI.APIReport.Painting("window"))
    stub.secure = false
    noErrors()
end)

-- Finding F: the timed tries ran out; the next event takes the work up again.
T.test("windows: work left after the timed tries is taken up at the next fight's end", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "SkillsFrame")
    local bg = page.pane.bg
    bg.SetShown = function() error("refused SetShown", 0) end
    set(ns, "enabled", false)
    for _ = 1, 5 do stub.RunTimers() end
    T.eq(ns.Windows.Pending(), 1, "fixture: still refused after every timed try")
    bg.SetShown = nil
    stub.EnterCombat()
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(bg:IsShown(), true, "given back at the fight's end")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused SetShown" })
end)

-- Finding G.
T.test("windows: a hook ended after it was made gives its pieces back on the next page or equipment paint", function()
    for _, path in ipairs({ "page", "equipment" }) do
        local _, ns, C = load()
        set(ns, "enabled", true)
        openPage(C, "PaperDollFrame")
        local head = C.Slots.frames.Head
        T.eq(head.edge.frame:IsShown(), false, "fixture: dressed")
        ns.me.Unhook(ns.Windows.Hooks().slot)
        CW.state.items[1] = CW.item("Plain Helm", { quality = 2 })
        if path == "page" then
            openPage(C, "ReputationFrame")
            openPage(C, "PaperDollFrame")
        else
            stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
            stub.RunTimers()
        end
        T.isnil(ns.Windows.Hooks().slot, path .. ": the ended hook dropped")
        T.eq(head.edge.frame:IsShown(), true, path .. ": Daylight UI's edge back")
        T.falsy(ns.Windows.Outline(head).top:IsShown(), path .. ": no stale PinnoUI edge")
        T.eq(ns.Windows.Pending(), 0, path)
        noErrors()
    end
end)

-- Finding H, with a shared bar texture as LibSharedMedia gives one.
T.test("windows: another addon's MOD bar texture is hidden at a fill opacity of 0 and stays hidden", function()
    local media = { statusbar = { Smooth = "Interface\\Smooth.tga" } }
    local lsm = {}
    function lsm:Fetch(kind, name) return media[kind] and media[kind][name] end
    function lsm:List(kind)
        local out = {}
        for name in pairs(media[kind] or {}) do out[#out + 1] = name end
        return out
    end
    function lsm.RegisterCallback() end
    local ok, err = pcall(function()
        local DUI, ns, C = load()
        _G.LibStub = function(name) return name == "LibSharedMedia-3.0" and lsm or nil end
        DUI:Set("general", "windowBar", "lsm:Smooth")
        stub.RunTimers()
        local skills = openPage(C, "SkillsFrame")
        local bar = firstRow(skills.list, true).bar
        T.eq(bar.grain:GetBlendMode(), "MOD", "fixture: a MOD-blend shading")

        -- The window's open fade and the page's lift-in, finished: Daylight UI's MOD pass shows
        -- the shading.

        local r = bar
        while r and r ~= UIParent do
            r:SetAlpha(1)
            r = r:GetParent()
        end
        DUI.Style.FollowMods()
        T.eq(bar.grain:IsShown(), true, "fixture: shown")
        set(ns, "enabled", true)
        set(ns, "fillAlpha", 0)
        T.eq(bar.grain:IsShown(), false, "hidden at 0")
        DUI.Style.FollowMods()
        C.window:SetAlpha(0.9)
        DUI.Style.FollowMods()
        C.window:SetAlpha(1)
        DUI.Style.FollowMods()
        stub.RunTimers()
        T.eq(bar.grain:IsShown(), false, "Daylight UI's MOD pass keeps it hidden")
        set(ns, "fillAlpha", 1)
        T.eq(bar.grain:IsShown(), true, "shown above 0")
        set(ns, "fillAlpha", 0)
        set(ns, "enabled", false)
        T.eq(bar.grain:IsShown(), true, "Daylight UI's again when off")
        T.eq(ns.Windows.Pending(), 0)
        noErrors()
    end)
    _G.LibStub = nil
    if not ok then error(err, 0) end
end)

-- Finding I.
T.test("windows: a first page fill that fails is tried again until the open page is dressed", function()
    for _, way in ipairs({ "IsShown", "Refresh" }) do
        local _, ns, C = load()
        local skills = openPage(C, "SkillsFrame")
        local track = firstRow(skills.list, true).bar.track
        local native = vc(track)[4]
        local armed
        if way == "IsShown" then
            armed = refuseOnce(C.window, "IsShown", "refused IsShown")
        else
            armed = refuseOnce(C.Window.pages.skills, "Refresh", "refused Refresh")
        end
        set(ns, "enabled", true)
        T.falsy(armed(), way .. ": fixture: refused once")
        T.eq(ns.Windows.State(), "on", way)
        stub.RunTimers()
        T.near(seenTrack(ns, track)[4], 0.30, 1e-6, way .. ": the open page dressed on a later try")
        set(ns, "trackAlpha", 0)
        T.near(seenTrack(ns, track)[4], 0, 1e-6, way .. ": and its opacity reaches it")
        T.eq(ns.Windows.Pending(), 0, way)
        set(ns, "enabled", false)
        T.near(vc(track)[4], native, 1e-6, way .. ": given back")
        onlyRefusals({ "refused IsShown", "refused Refresh" })
    end
end)

-- Coverage: the title claim, and a claim list that cannot be read.
T.test("windows: with Daylight UI's claim list unreadable, the header lines and tabs stay Daylight UI's", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local rule, top, line = vc(f.rule), vc(f.topLine), vc(pickedTab(f).line)
    local owned = DUI.APIReport.Owned
    DUI.APIReport.Owned = nil
    set(ns, "enabled", true)
    T.eq(shellOf(DUI, f):IsShown(), false, "the unclaimable shell still dressed")
    sameValue(rule, vc(f.rule), "the rule Daylight UI's")
    sameValue(top, vc(f.topLine), "the top line Daylight UI's")
    sameValue(line, vc(pickedTab(f).line), "the tab Daylight UI's")
    DUI.APIReport.Owned = owned
    set(ns, "enabled", false)
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

-- == Review round 3 (docs/tasks/p3-window-shell-review3.md) ==

-- A shared bar texture as LibSharedMedia gives one: Daylight UI lays it over a fill in MOD blend.
-- f(share) calls share() once its world is loaded.
local function withShared(f)
    local media = { statusbar = { Smooth = "Interface\\Smooth.tga" } }
    local lsm = {}
    function lsm:Fetch(kind, name) return media[kind] and media[kind][name] end
    function lsm:List(kind)
        local out = {}
        for name in pairs(media[kind] or {}) do out[#out + 1] = name end
        return out
    end
    function lsm.RegisterCallback() end
    local ok, err = pcall(f, function()
        _G.LibStub = function(name) return name == "LibSharedMedia-3.0" and lsm or nil end
    end)
    _G.LibStub = nil
    if not ok then error(err, 0) end
end

-- Every frame from r up to UIParent at alpha a.
local function opaque(r, a)
    while r and r ~= UIParent do
        r:SetAlpha(a or 1)
        r = r:GetParent()
    end
end

-- The Skills page with a shared MOD texture on its bars, open and fully faded in.
local function sharedSkills(DUI, C)
    DUI:Set("general", "windowBar", "lsm:Smooth")
    stub.RunTimers()
    local skills = openPage(C, "SkillsFrame")
    local bar = firstRow(skills.list, true).bar
    T.eq(bar.grain:GetBlendMode(), "MOD", "fixture: a MOD-blend shading")
    opaque(bar)
    DUI.Style.FollowMods()
    return skills, bar
end

-- Ordinary path: the MOD shading's shown state is Daylight UI's of now, through its fades.
T.test("windows: a MOD shading held hidden at 0 shows as Daylight UI's fade now asks once the fill shows", function()
    withShared(function(share)
        local DUI, ns, C = load()
        share()
        local _, bar = sharedSkills(DUI, C)
        C.window:SetAlpha(0.2)
        DUI.Style.FollowMods()
        T.eq(bar.grain:IsShown(), false, "fixture: Daylight UI hides it while the window is mostly faded")
        ns.mod.db.windows.fillAlpha = 0
        set(ns, "enabled", true)
        T.eq(bar.grain:IsShown(), false, "hidden at 0")
        C.window:SetAlpha(1)
        DUI.Style.FollowMods()
        stub.RunTimers()
        T.eq(bar.grain:IsShown(), false, "the fade in does not show it at 0")
        set(ns, "fillAlpha", 1)
        T.eq(bar.grain:IsShown(), true, "shown at 100%, as Daylight UI's finished fade asks")
        set(ns, "enabled", false)
        T.eq(bar.grain:IsShown(), true)
        T.eq(ns.Windows.Pending(), 0)
        noErrors()
    end)
end)

T.test("windows: a MOD shading held hidden at 0 stays hidden once Daylight UI drops the shared texture", function()
    withShared(function(share)
        local DUI, ns, C = load()
        share()
        local _, bar = sharedSkills(DUI, C)
        T.eq(bar.grain:IsShown(), true, "fixture: shown")
        set(ns, "enabled", true)
        set(ns, "fillAlpha", 0)
        T.eq(bar.grain:IsShown(), false, "hidden at 0")
        DUI:Set("general", "windowBar", "daylight")
        stub.RunTimers()
        T.isnil(DUI.Style.SharedBar("windows.bar"), "fixture: Daylight UI's own bar, no shared texture")
        set(ns, "fillAlpha", 1)
        T.eq(bar.grain:IsShown(), false, "the old texture stays hidden, as Daylight UI asks")
        set(ns, "enabled", false)
        T.eq(bar.grain:IsShown(), false)
        T.eq(ns.Windows.Pending(), 0)
        noErrors()
    end)
end)

T.test("windows: off gives every MOD shading the state Daylight UI's own repaint gives it", function()
    withShared(function(share)
        local DUI, ns, C = load()
        share()
        local skills = sharedSkills(DUI, C)
        ns.mod.db.windows.fillAlpha = 0
        set(ns, "enabled", true)
        C.window:SetAlpha(0.2)
        DUI.Style.FollowMods()
        set(ns, "enabled", false)
        T.eq(ns.Windows.Pending(), 0)
        local states = {}
        for i, r in ipairs(skills.list.rows) do
            if r.item and r.item.bar and r.bar.grain then states[i] = r.bar.grain:IsShown() end
        end
        T.truthy(next(states), "fixture: shaded bars")
        for _, r in ipairs(skills.list.rows) do
            if r.bar and r.bar.grain then DUI.Widgets.PaintBarTexture(r.bar) end
        end
        for i, r in ipairs(skills.list.rows) do
            if states[i] ~= nil then T.eq(r.bar.grain:IsShown(), states[i], "row " .. i .. " as Daylight UI's repaint") end
        end
        noErrors()
    end)
end)

-- Ordinary path: native redraws, counted by a second plugin's hooks.
local MANY = { CW.skill("Professions", { isHeader = true, skillID = 11 }) }
for i = 1, 11 do
    MANY[#MANY + 1] = CW.skill("Skill " .. i, { skillID = 100 + i, skillLineCategoryID = 11, rank = 10 * i, maxRank = 300 })
end

T.test("windows: selecting rows and giving them back draws no list and paints no bar beyond Daylight UI's own", function()
    local DUI, ns, C = load(nil, { skills = MANY })
    local skills = openPage(C, "SkillsFrame")
    local L = skills.list
    set(ns, "enabled", true)
    openPage(C, "SkillsFrame")
    local n = { draw = 0, bar = 0 }
    local peer = DUI.API.For("Peer")
    peer.Hook(C.List, "Draw", function() n.draw = n.draw + 1 end)
    peer.Hook(C.List, "PaintBar", function() n.bar = n.bar + 1 end)
    local rows = {}
    for _, r in ipairs(L.rows) do
        if r.item and r.item.kind ~= "head" then rows[#rows + 1] = r end
    end
    T.eq(#rows, 11, "fixture: eleven skill rows and a header")
    rows[1]:GetScript("OnClick")(rows[1])
    T.eq(n.draw, 1, "a first click on a row: one draw")
    T.eq(n.bar, 12, "and Daylight UI's own twelve bar paints")
    n.draw, n.bar = 0, 0
    for i = 2, 11 do rows[i]:GetScript("OnClick")(rows[i]) end
    T.eq(n.draw, 10, "ten selections: ten draws")
    T.eq(n.bar, 120)
    n.draw, n.bar = 0, 0
    set(ns, "enabled", false)
    T.eq(n.draw, 0, "off draws no list")
    T.eq(n.bar, 0, "off paints no bar through List.PaintBar")
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

-- Ordinary path: work done while off, by the shading's MOD pass, and per row selection.
T.test("windows: off, the recorders and watchers keep nothing and Daylight UI's refreshes cost them nothing", function()
    local _, ns, C = load()
    local skills = openPage(C, "SkillsFrame")
    local L = skills.list
    visitAll(C)
    firstRow(L):GetScript("OnClick")(firstRow(L))
    stub.RunTimers()

    -- Each call of PinnoUI's post-hooks is counted.

    local calls = 0
    local hsf = _G.hooksecurefunc
    _G.hooksecurefunc = function(tbl, name, fn)
        local info = debug.getinfo(2, "S")
        if info and (info.source or ""):find("Windows%.lua$") then
            return hsf(tbl, name, function(...)
                calls = calls + 1
                return fn(...)
            end)
        end
        return hsf(tbl, name, fn)
    end
    set(ns, "enabled", true)
    visitAll(C)
    set(ns, "enabled", false)
    T.eq(ns.Windows.Pending(), 0)
    local recs, held
    if ns.Windows.Watched then recs, held = ns.Windows.Watched() end
    T.eq(recs, 0, "no paint recorded for a piece given back")
    T.eq(held, 0, "no shown state watched for a piece given back")

    -- Lines PinnoUI runs (Windows.lua) per call of its post-hooks, over 100 of Daylight UI's
    -- refreshes while off: each returns at once.

    calls = 0
    local lines = 0
    local hasJit = type(jit) == "table"
    if hasJit then
        jit.off()
        jit.flush()
    end
    debug.sethook(function()
        local info = debug.getinfo(2, "S")
        if info and (info.source or ""):find("PinnoUI[/\\]Windows[/\\]Windows%.lua$") then lines = lines + 1 end
    end, "l")
    for _ = 1, 100 do C.Window.pages.skills.Refresh(skills) end
    debug.sethook()
    if hasJit then jit.on() end
    _G.hooksecurefunc = hsf
    T.truthy(calls > 0, "fixture: Daylight UI wrote to pieces PinnoUI dressed")
    T.truthy(lines <= calls, ("one line a call: %d lines for %d calls"):format(lines, calls))
    noErrors()
end)

T.test("windows: Daylight UI's MOD pass reads nothing of PinnoUI's; a row selection makes no color objects", function()
    withShared(function(share)
        local DUI, ns, C = load()
        share()
        local skills = sharedSkills(DUI, C)
        set(ns, "enabled", true)
        openPage(C, "SkillsFrame")
        local reads = { n = 0 }
        for _, r in ipairs(skills.list.rows) do
            if r.bar and r.bar.grain then pinnoCalls(r.bar.grain, "GetBlendMode", reads) end
        end
        C.window:Hide()
        reads.n = 0
        for i = 1, 100 do
            C.window:SetAlpha(i % 2 == 0 and 1 or 0.9)
            DUI.Style.FollowMods()
        end
        T.eq(reads.n, 0, "no blend mode read for Daylight UI's MOD pass")
        C.window:Show()
        local made = { n = 0 }
        pinnoCalls(_G, "CreateColor", made)
        local rows = {}
        for _, r in ipairs(skills.list.rows) do
            if r.item and r.item.kind ~= "head" then rows[#rows + 1] = r end
        end
        rows[1]:GetScript("OnClick")(rows[1])
        made.n = 0
        for i = 1, 100 do rows[i % #rows + 1]:GetScript("OnClick")(rows[i % #rows + 1]) end
        T.eq(made.n, 0, "the fills' pairs reuse their color objects")
        noErrors()
    end)
end)

-- Whether PinnoUI's window dressing (Windows.lua) is on the stack.
local function fromWindows()
    local level = 3
    while true do
        local info = debug.getinfo(level, "S")
        if not info then return false end
        if (info.source or ""):find("PinnoUI[/\\]Windows[/\\]Windows%.lua$") then return true end
        level = level + 1
    end
end

-- B1: the stop after a lost check calls no Daylight UI helper, nor reads a handle's internal field.
T.test("windows: a check lost while on stops with no Daylight UI helper or handle field, and without SafeReturn at all", function()
    for _, without in ipairs({ false, true }) do
        local DUI, ns, C = load()
        local f = C.window
        local reads = { n = 0 }
        local function watchHandle(h)
            if type(h) ~= "table" or getmetatable(h) then return end
            setmetatable(h, { __index = function(_, k)
                if k == "dead" then
                    local info = debug.getinfo(2, "S")
                    if info and (info.source or ""):find("PinnoUI[/\\]%u[%w/\\]+%.lua$") then reads.n = reads.n + 1 end
                end
            end })
        end
        local paintOrig, hookOrig = ns.me.Paint, ns.me.Hook
        ns.me.Paint = function(...)
            local h = paintOrig(...)
            watchHandle(h)
            return h
        end
        ns.me.Hook = function(...)
            local h = hookOrig(...)
            watchHandle(h)
            return h
        end
        visitAll(C)
        local before = snap(f)
        set(ns, "enabled", true)
        visitAll(C)
        T.eq(shellOf(DUI, f):IsShown(), false, "fixture: dressed")
        local calls = countInternals(DUI, C)

        -- Daylight UI's guard helpers, counted when PinnoUI's own code calls them (Daylight UI's
        -- public calls use them inside).

        for _, name in ipairs({ "SafeReturn", "SafeCall" }) do
            local orig = DUI[name]
            DUI[name] = function(...)
                local info = debug.getinfo(2, "S")
                    if info and (info.source or ""):find("PinnoUI[/\\]%u[%w/\\]+%.lua$") and fromWindows() then
                    calls.n = calls.n + 1
                end
                return orig(...)
            end
        end
        DUI.API.minor = 31
        local safe = DUI.SafeReturn
        if without then DUI.SafeReturn = nil end
        local Px = DUI.Pixel.Px
        DUI.Pixel.Px = function(...)
            local info = debug.getinfo(2, "S")
            if info and (info.source or ""):find("PinnoUI[/\\]%u[%w/\\]+%.lua$") and fromWindows() then
                calls.n = calls.n + 1
            end
            return Px(...)
        end
        calls.n, reads.n = 0, 0
        ns.Windows.Apply()

        -- Other modules' timers need SafeReturn; the stop above ran without it.

        DUI.SafeReturn = safe
        T.eq(ns.Windows.Pending(), 0, (without and "without SafeReturn: " or "") .. "everything given back at once")
        stub.RunTimers()
        DUI.Pixel.Px = Px
        local what = without and "without SafeReturn: " or ""
        T.eq(calls.n, 0, what .. "no Daylight UI helper or internal called")
        T.eq(reads.n, 0, what .. "no handle's dead field read")
        T.eq(ns.Windows.State(), "off", what)
        T.eq(ns.Windows.Pending(), 0, what .. "everything given back")
        T.falsy(DUI.APIReport.Painting("window"), what .. "no painter left")
        sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), what .. "the window Daylight UI's")
        ns.me.Paint, ns.me.Hook = paintOrig, hookOrig
        noErrors()
    end
end)

-- B2: Daylight UI's palette keeps following a track PinnoUI dressed, through a lost check.
T.test("windows: a palette change while dressed and a lost check leave the track following the palette", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local DUI, ns, C = load()
        local skills = openPage(C, "SkillsFrame")
        local row = firstRow(skills.list, true)
        set(ns, "enabled", true)
        openPage(C, "SkillsFrame")
        T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "fixture: dressed")
        DUI:Set("general", "palette", { ["widget.barTrack"] = { 0.4, 0.5, 0.6, 0.2 } })
        stub.RunTimers()
        DUI.API.minor = 31
        set(ns, "bodyAlpha", 0.5)
        T.eq(ns.Windows.State(), "off")
        T.eq(ns.Windows.Pending(), 0)
        near(vc(row.bar.track), { 0.4, 0.5, 0.6 }, "the track in the palette's color of now")
        T.near(vc(row.bar.track)[4], 0.2, 1e-6)
        DUI:Set("general", "palette", { ["widget.barTrack"] = { 0.9, 0.8, 0.7, 0.3 } })
        stub.RunTimers()
        near(vc(row.bar.track), { 0.9, 0.8, 0.7 }, "the palette's next change reaches it")
        openPage(C, "PaperDollFrame")
        openPage(C, "SkillsFrame")
        near(vc(row.bar.track), { 0.9, 0.8, 0.7 }, "and a reopened page")
        noErrors()
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

-- B3: deferred callbacks take the lost check's way out.
T.test("windows: a check lost while a retry waits, or before the body's size changes, gives everything back", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "SkillsFrame")
    local refresh = C.Window.pages.skills.Refresh
    C.Window.pages.skills.Refresh = function() error("refused Refresh", 0) end
    set(ns, "enabled", true)
    T.truthy(ns.Windows.Pending() > 0, "fixture: the first fill waits")
    DUI.API.minor = 31
    C.Window.pages.skills.Refresh = refresh
    for _ = 1, 5 do stub.RunTimers() end
    T.eq(ns.Windows.State(), "off", "the retry took the check's way out")
    T.eq(shellOf(DUI, f):IsShown(), true, "the shell back")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused Refresh" })

    DUI, ns, C = load()
    f = C.window
    openPage(C, "PaperDollFrame")
    set(ns, "enabled", true)
    local body = ns.Windows.Body(f)
    local px = { n = 0 }
    pinnoCalls(DUI.Pixel, "Px", px)
    DUI.API.minor = 31
    body:GetScript("OnSizeChanged")(body)
    T.eq(px.n, 0, "the size change paints nothing")
    stub.RunTimers()
    T.eq(ns.Windows.State(), "off", "and takes the check's way out")
    T.eq(shellOf(DUI, f):IsShown(), true)
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

-- C: a selection goes back with its own painters alone.
T.test("windows: a selected row goes back with Colors.Line or List.PaintBar gone", function()
    for _, gone in ipairs({ { "Colors", "Line" }, { "List", "PaintBar" } }) do
        local _, ns, C = load()
        local skills = openPage(C, "SkillsFrame")
        local row = firstRow(skills.list)
        row:GetScript("OnClick")(row)
        stub.RunTimers()
        local wash, edge = vc(row.pick), vc(row.mark)
        set(ns, "enabled", true)
        openPage(C, "SkillsFrame")
        T.truthy(pickOf(ns, row), "fixture: dressed")
        local had = C[gone[1]][gone[2]]
        C[gone[1]][gone[2]] = nil
        set(ns, "enabled", false)
        local what = gone[1] .. "." .. gone[2] .. " gone: "
        T.truthy(row.pick:IsShown() and row.mark:IsShown() and not pickOf(ns, row), what .. "Daylight UI's own pick")
        sameValue(wash, vc(row.pick), what .. "the wash Daylight UI's")
        sameValue(edge, vc(row.mark), what .. "the edge Daylight UI's")
        T.eq(ns.Windows.Pending(), 0, what .. "nothing waits")
        C[gone[1]][gone[2]] = had
        noErrors()
    end
end)

-- The Daylight UI window built while the game's is picked (Daylight UI's own test_character
-- scenario "the game's window's link switches back to Daylight UI's").
local function gameWindowFirst()
    local DUI, ns, C = load(nil, nil, { login = false })
    DUI.DB.Active().modules.Character = { enabled = false }
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    return DUI, ns, C
end

local function buildByLink(C)
    ToggleCharacter("ReputationFrame")
    T.isnil(C.window, "fixture: nothing built while the game's is picked")
    C.swap.link:Click()
    stub.RunTimers()
    C.Follow.Tick()
    stub.RunTimers()
    T.truthy(C.window and C.Window.IsOpen(), "fixture: Daylight UI's window built")
end

-- D1: a window built while the paint waits to stop.
T.test("windows: a window built while the paint waits to stop keeps its layout, and on again dresses it whole", function()
    for _, way in ipairs({ "off", "on" }) do
        local DUI, ns, C = gameWindowFirst()
        set(ns, "enabled", true)
        local off = DUI.API.Off
        DUI.API.Off = nil
        set(ns, "enabled", false)
        buildByLink(C)
        local f = C.window
        local layout = layoutOf(f)
        DUI.API.Off = off
        if way == "off" then
            ns.Windows.Apply()
            for _ = 1, 5 do stub.RunTimers() end
            T.falsy(DUI.APIReport.Painting("window"), "off: the paint stopped")
            sameValue(layout, layoutOf(f), "off: the tabs' widths and the title's anchors")
            T.eq(ns.Windows.Pending(), 0, "off")
        else
            set(ns, "enabled", true)
            T.eq(DUI.APIReport.Changes("PinnoUI").paints.window, 1, "on: one painter")
            T.eq(shellOf(DUI, f):IsShown(), false, "on: the shell dressed")
            T.truthy(ns.Windows.Body(f) and ns.Windows.Body(f):IsShown(), "on: PinnoUI's body")
            T.truthy(ns.Windows.Hooks().page, "on: the page hooks")
            set(ns, "enabled", false)
            sameValue(layout, layoutOf(f), "on, then off: the layout")
            T.eq(ns.Windows.Pending(), 0)
        end
        noErrors()
    end
end)

T.test("windows: a refused header repaint and a refused stop of its repaint paint leave one painter on again", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")

    -- Every window paint PinnoUI registers, and how many of them run as a new one first paints.
    -- The game windows' paint (docs/tasks/p3-gamewindow.yaml) is another kind's, and not counted.

    local handles, most = {}, 0
    local paint0 = ns.me.Paint
    ns.me.Paint = function(kind, fn, ...)
        if kind ~= "window" then return paint0(kind, fn, ...) end
        local fresh = true
        local h = paint0(kind, function(...)
            if fresh then
                fresh = false
                local alive = 1
                for _, o in ipairs(handles) do
                    if not o.dead then alive = alive + 1 end
                end
                most = math.max(most, alive)
            end
            return fn(...)
        end, ...)
        handles[#handles + 1] = h
        return h
    end
    set(ns, "enabled", true)
    local repaint, off = DUI.Win.Repaint, DUI.API.Off
    local repaints, offs = 0, 0
    DUI.Win.Repaint = function(w, ...)
        if w == f then
            repaints = repaints + 1
            if repaints == 1 then error("refused repaint", 0) end
        end
        return repaint(w, ...)
    end
    DUI.API.Off = function(h)
        offs = offs + 1
        if offs == 2 then error("refused API.Off", 0) end
        return off(h)
    end
    ns.mod.db.windows.enabled = false
    ns.Windows.Apply()
    T.truthy(offs >= 2, "fixture: the repaint paint's stop refused")
    most = 0
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    T.truthy(most <= 1, "never a second painter: " .. most)
    T.eq(DUI.APIReport.Changes("PinnoUI").paints.window, 1, "one painter")
    stub.RunTimers()
    T.eq(DUI.APIReport.Changes("PinnoUI").paints.window, 1, "one painter after the retries")
    ns.me.Paint = paint0
    DUI.Win.Repaint, DUI.API.Off = repaint, off
    set(ns, "enabled", false)
    T.eq(DUI.APIReport.Changes("PinnoUI").paints.window, 0)
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused repaint", "refused API.Off" })
end)

-- D2/E1: a read that fails while giving back loses nothing.
T.test("windows: PinnoUI's body or pane fill refusing its first IsShown off is still hidden", function()
    for _, which in ipairs({ "body", "overlay" }) do
        local DUI, ns, C = load()
        set(ns, "enabled", true)
        local page = openPage(C, "SkillsFrame")
        local piece = which == "body" and ns.Windows.Body(C.window) or sheetOf(ns, C).side
        local armed = refuseOnce(piece, "IsShown", "refused IsShown")
        set(ns, "enabled", false)
        piece.IsShown = nil
        T.falsy(armed(), which .. ": fixture: refused once")
        for _ = 1, 3 do stub.RunTimers() end
        T.eq(piece:IsShown(), false, which .. ": hidden")
        T.eq(page.pane.bg:IsShown(), true, which .. ": Daylight UI's pane fill back")
        T.falsy(DUI.APIReport.Painting("window"), which .. ": the paint stopped")
        T.eq(ns.Windows.Pending(), 0, which)
        onlyRefusals({ "refused IsShown" })
    end
end)

-- D3/E2: a failed layout read, and setters that refuse silently.
T.test("windows: a title anchor read that fails before the stop keeps the whole layout", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PVPRankFrame")
    local layout = layoutOf(f)
    set(ns, "enabled", true)
    local armed = refuseOnce(f.title, "GetPoint", "refused GetPoint")
    set(ns, "enabled", false)
    f.title.GetPoint = nil
    T.falsy(armed(), "fixture: refused once")
    for _ = 1, 3 do stub.RunTimers() end
    sameValue(layout, layoutOf(f), "the tabs' widths and the title's anchors")
    T.falsy(DUI.APIReport.Painting("window"))
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused GetPoint" })
end)

-- t[name] does nothing on its next call made by PinnoUI itself, once.
local function ignoreOnce(t, name)
    local orig = t[name]
    local armed = true
    t[name] = function(...)
        if armed and fromPinno() then
            armed = false
            return
        end
        return orig(...)
    end
    return function() return armed end
end

T.test("windows: a pane fill or tab width that silently refuses to go back is tried until it is seen back", function()
    for _, which in ipairs({ "pane", "width" }) do
        local _, ns, C = load()
        local f = C.window
        local page = openPage(C, "SkillsFrame")
        openPage(C, "PVPRankFrame")
        local layout = layoutOf(f)
        set(ns, "enabled", true)
        openPage(C, "SkillsFrame")
        local armed
        if which == "pane" then
            armed = ignoreOnce(page.pane.bg, "SetShown")
        else
            local pvp
            for _, b in ipairs(f.tabs) do if b.id == "pvp" then pvp = b end end
            armed = ignoreOnce(pvp, "SetWidth")
        end
        set(ns, "enabled", false)
        T.falsy(armed(), which .. ": fixture: ignored once")
        for _ = 1, 3 do stub.RunTimers() end
        T.eq(page.pane.bg:IsShown(), true, which .. ": Daylight UI's pane fill back")
        T.falsy(sheetOf(ns, C).side:IsShown(), which .. ": PinnoUI's hidden")
        sameValue(layout, layoutOf(f), which .. ": the layout")
        T.eq(ns.Windows.Pending(), 0, which)
        noErrors()
    end
end)

-- E3: the recorded paint survives a refused replay.
T.test("windows: a gradient refused while a lost check gives the page back is drawn on the next try", function()
    local DUI, ns, C = load()
    ns.Daylight.HoldAccent(false)          -- a gradient accent, as Daylight UI keeps without the hold
    stub.RunTimers()
    local f = C.window
    local skills = openPage(C, "SkillsFrame")
    local row = firstRow(skills.list, true)
    row:GetScript("OnClick")(row)
    stub.RunTimers()
    T.truthy(row.bar.fill.__gradient and row.pick.__gradient, "fixture: Daylight UI's fill and wash are gradients")
    local before = snap(f)
    set(ns, "enabled", true)
    openPage(C, "SkillsFrame")
    local armed = {}
    for _, t in ipairs({ row.bar.fill }) do armed[#armed + 1] = refuseOnce(t, "SetGradient", "refused SetGradient") end
    DUI.API.minor = 31
    set(ns, "bodyAlpha", 0.5)
    for _, a in ipairs(armed) do T.falsy(a(), "fixture: refused once") end
    for _ = 1, 3 do stub.RunTimers() end
    T.eq(ns.Windows.Pending(), 0)
    sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), "the page as Daylight UI drew it")
    onlyRefusals({ "refused SetGradient" })
end)

-- hooksecurefunc refuses its next install from Windows.lua on method name (on target, when
-- given), once.
local function refuseHookOnce(name, target)
    local hsf = _G.hooksecurefunc
    local armed = true
    _G.hooksecurefunc = function(tbl, method, fn)
        local info = debug.getinfo(2, "S")
        if armed and method == name and (target == nil or tbl == target) and info
            and (info.source or ""):find("Windows%.lua$") then
            armed = false
            error("refused hook", 0)
        end
        return hsf(tbl, method, fn)
    end
    return function() return armed end, function() _G.hooksecurefunc = hsf end
end

-- E4: hook installs and header writes that fail.
T.test("windows: a refused gradient watch is tried again, so a lost check draws the gradient back", function()
    local DUI, ns, C = load()
    local f = C.window
    local skills = openPage(C, "SkillsFrame")
    local row = firstRow(skills.list, true)
    row:GetScript("OnClick")(row)
    stub.RunTimers()
    local before = snap(f)
    local armed, undo = refuseHookOnce("SetGradient", row.bar.fill)
    set(ns, "enabled", true)
    openPage(C, "SkillsFrame")
    for _ = 1, 3 do stub.RunTimers() end
    undo()
    T.falsy(armed(), "fixture: refused once")
    T.truthy(pickOf(ns, row), "dressed")
    DUI.API.minor = 31
    set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.Pending(), 0)
    sameSnap(before, snap(f, { [ns.Windows.Body(f)] = true }), "the page as Daylight UI drew it")
    onlyRefusals({ "refused hook" })
end)

T.test("windows: a refused header watch costs no repaints and is dressed on a later try", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local repaint = DUI.Win.Repaint
    local repaints = 0
    DUI.Win.Repaint = function(w, ...)
        if w == f then repaints = repaints + 1 end
        return repaint(w, ...)
    end
    local armed, undo = refuseHookOnce("SetVertexColor")
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    stub.RunTimers()
    undo()
    T.falsy(armed(), "fixture: refused once")
    T.truthy(repaints <= 1, "no repaint storm: " .. repaints)
    for _ = 1, 3 do stub.RunTimers() end
    T.near(vc(f.rule)[4], 0, 1e-6, "the rule dressed on a later try")
    T.eq(ns.Windows.Pending(), 0)
    DUI.Win.Repaint = repaint
    onlyRefusals({ "refused hook" })
end)

T.test("windows: a top line whose gradient Daylight UI's repaint failed to write is repainted", function()
    local DUI, ns, C = load()
    ns.Daylight.HoldAccent(false)          -- a gradient accent, as Daylight UI keeps without the hold
    stub.RunTimers()
    local f = C.window
    openPage(C, "PaperDollFrame")
    DUI.API.For("Peer").Paint("window", function() end, { owns = { "rule" } })
    stub.RunTimers()
    local top = { vc(f.topLine), gradientOf(f.topLine) }
    T.truthy(top[2], "fixture: Daylight UI's top line is a gradient")
    set(ns, "enabled", true)
    local set0 = f.topLine.SetGradient
    local armed = true
    f.topLine.SetGradient = function(...)
        if armed then
            armed = false
            error("refused SetGradient", 0)
        end
        return set0(...)
    end
    ns.mod.db.windows.enabled = false
    ns.Windows.Apply()
    for _ = 1, 3 do stub.RunTimers() end
    f.topLine.SetGradient = set0
    T.falsy(armed, "fixture: refused once")
    sameValue(top, { vc(f.topLine), gradientOf(f.topLine) }, "the top line Daylight UI's, gradient and all")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused SetGradient" })
end)

T.test("windows: a claim list that fails to read while on keeps what PinnoUI painted owed", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    DUI.API.For("Peer").Paint("window", function(w, parts)
        if w == f then parts.title:SetTextColor(0.1, 0.2, 0.3, 0.4) end
    end, { owns = { "title" } })
    stub.RunTimers()
    local rule, top, line = vc(f.rule), vc(f.topLine), vc(pickedTab(f).line)
    set(ns, "enabled", true)
    T.near(vc(f.rule)[4], 0, 1e-6, "fixture: dressed")
    local owned = DUI.APIReport.Owned
    DUI.APIReport.Owned = function(kind, ...)
        if kind == "window" then error("refused Owned", 0) end
        return owned(kind, ...)
    end
    set(ns, "bodyAlpha", 0.5)
    set(ns, "enabled", false)
    DUI.APIReport.Owned = owned
    ns.Windows.Apply()
    for _ = 1, 3 do stub.RunTimers() end
    sameValue(rule, vc(f.rule), "the rule Daylight UI's")
    sameValue(top, vc(f.topLine), "the top line Daylight UI's")
    sameValue(line, vc(pickedTab(f).line), "the tab Daylight UI's")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused Owned" })
end)

-- F: protected work waits for the fight's end.
T.test("windows: the first fill waiting in a fight does not touch a protected row", function()
    local _, ns, C = load()
    local skills = openPage(C, "SkillsFrame")
    local row = firstRow(skills.list, true)
    row:GetScript("OnClick")(row)
    stub.RunTimers()
    local refresh = C.Window.pages.skills.Refresh
    local refusing = true
    C.Window.pages.skills.Refresh = function(...)
        if refusing and fromPinno() then error("refused Refresh", 0) end
        return refresh(...)
    end
    stub.secure = true
    set(ns, "enabled", true)
    T.truthy(ns.Windows.Pending() > 0, "fixture: the first fill waits")
    stub.EnterCombat()

    -- Daylight UI's own refresh queued before the fight runs first; the child comes after it.

    stub.RunTimers()
    rawset(CreateFrame("Frame", nil, row), "__protected", true)
    refusing = false
    for _ = 1, 5 do stub.RunTimers() end
    T.eq(stub.lockErrors or 0, 0, "nothing protected touched in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "filled and dressed after the fight")
    T.eq(ns.Windows.Pending(), 0)
    onlyRefusals({ "refused Refresh" })
end)

T.test("windows: a protected shell turned on in a fight is dressed when the fight ends", function()
    local DUI, ns, C = load()
    local f = C.window
    openPage(C, "PaperDollFrame")
    local shell = shellOf(DUI, f)
    rawset(shell, "__protected", true)
    stub.secure = true
    stub.EnterCombat()
    set(ns, "enabled", true)
    T.eq(shell:IsShown(), true, "fixture: the shell waits in the fight")
    T.truthy(ns.Windows.Pending() > 0, "and is outstanding")
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    T.eq(shell:IsShown(), false, "dressed once the fight is over")
    T.truthy(ns.Windows.Body(f) and ns.Windows.Body(f):IsShown(), "PinnoUI's body")
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

-- G/H: a hook whose function or table was replaced, and the MOD shading with no MOD pass hook.
T.test("windows: a slot hook whose function or table was replaced gives its pieces back on an equipment change", function()
    for _, way in ipairs({ "function", "table" }) do
        local _, ns, C = load()
        local paint = C.Slots.Paint
        set(ns, "enabled", true)
        openPage(C, "PaperDollFrame")
        local head = C.Slots.frames.Head
        T.eq(head.edge.frame:IsShown(), false, way .. ": fixture: dressed")
        local slots = C.Slots
        if way == "function" then
            C.Slots.Paint = paint
        else
            local copy = {}
            for k, v in pairs(C.Slots) do copy[k] = v end
            copy.Paint = paint
            C.Slots = copy
        end
        CW.state.items[1] = CW.item("Plain Helm", { quality = 2 })
        stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
        stub.RunTimers()
        T.isnil(ns.Windows.Hooks().slot, way .. ": the replaced hook dropped")
        T.eq(head.edge.frame:IsShown(), true, way .. ": Daylight UI's edge back")
        T.falsy(ns.Windows.Outline(head).top:IsShown(), way .. ": no stale PinnoUI edge")
        T.eq(ns.Windows.Pending(), 0, way)
        C.Slots = slots
        noErrors()
    end
end)

T.test("windows: a MOD shading at 0 stays hidden through Daylight UI's MOD pass with no hook on it", function()
    withShared(function(share)
        local DUI, ns, C = load()
        share()
        local _, bar = sharedSkills(DUI, C)
        set(ns, "enabled", true)
        local mods = ns.Windows.Hooks().mods
        if mods then ns.me.Unhook(mods) end
        set(ns, "fillAlpha", 0)
        T.eq(bar.grain:IsShown(), false, "hidden at 0")
        for _, a in ipairs({ 0.2, 1, 0.3, 1 }) do
            C.window:SetAlpha(a)
            DUI.Style.FollowMods()
            stub.RunTimers()
        end
        T.eq(bar.grain:IsShown(), false, "Daylight UI's MOD pass shows it no more")
        noErrors()
    end)
end)

-- I: the first fill counts only with every callback it set off done.
T.test("windows: a first fill with the page's Refresh gone, or a callback that failed, is tried again", function()
    for _, way in ipairs({ "Refresh", "GetVertexColor" }) do
        local _, ns, C = load()
        local skills = openPage(C, "SkillsFrame")
        local row = firstRow(skills.list, true)
        row:GetScript("OnClick")(row)
        stub.RunTimers()
        if way == "Refresh" then
            local refresh = C.Window.pages.skills.Refresh
            C.Window.pages.skills.Refresh = nil
            ns.mod.db.windows.enabled = true
            ns.Windows.Apply()
            C.Window.pages.skills.Refresh = refresh
        else
            local armed = refuseOnce(row.bar.fill, "GetVertexColor", "refused GetVertexColor")
            ns.mod.db.windows.enabled = true
            ns.Windows.Apply()
            T.falsy(armed(), way .. ": fixture: refused once")
        end
        for _ = 1, 5 do stub.RunTimers() end
        T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, way .. ": the track dressed")
        T.truthy(pickOf(ns, row), way .. ": the plate dressed")
        T.eq(ns.Windows.Pending(), 0, way)
        onlyRefusals({ "refused GetVertexColor" })
    end
end)

-- == Review round 4 (docs/tasks/p3-window-shell-review4.md) ==

-- Lua instructions (every VM instruction, the JIT off) one closed-window equipment event costs:
-- the event and the timers after it, after visiting four pages and closing the window.
--
-- Measured with the JIT off and flushed: off 8,059, on 11,637, added 3,578. Of the
-- added, about 1,650 is the one outstanding-work scan and about 1,550 the hook identity checks
-- each equipment change makes. The budget is that measurement with about 6% headroom.
local EQUIP_BUDGET = 3800

local function closedEquipCost(enabled, shared)
    local DUI, ns, C = load()
    if shared then shared(DUI, C) end
    if enabled then set(ns, "enabled", true) end
    visitAll(C)
    C.window:Hide()
    stub.RunTimers()
    local n = 0
    local hasJit = type(jit) == "table"
    local quality = 2
    local function event()
        quality = quality == 2 and 4 or 2
        CW.state.items[1] = CW.item("Helm", { quality = quality })
        stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
        stub.RunTimers()
    end
    event()

    -- Off and flushed, so no trace compiled in warmup runs outside the count.

    if hasJit then
        jit.off()
        jit.flush()
    end
    local by = {}
    local profile = os.getenv("PU_PROFILE")
    debug.sethook(function()
        n = n + 1
        if profile then
            local i = debug.getinfo(2, "S")
            local k = i and (i.short_src or "?"):match("[^/\\]+$") or "?"
            by[k] = (by[k] or 0) + 1
        end
    end, "", 1)
    event()
    debug.sethook()
    if hasJit then jit.on() end
    if profile then
        for f, v in pairs(by) do if v > 300 then print("      ", f, v) end end
    end
    noErrors()
    return n, ns, C, DUI
end

T.test("windows review4: a closed-window equipment event costs little more than with the windows off", function()
    local off = closedEquipCost(false)
    local onN = closedEquipCost(true)
    print(("    closed-window equipment event: off %d, on %d Lua instructions"):format(off, onN))
    T.truthy(onN <= off + EQUIP_BUDGET, ("on %d, off %d, budget %d"):format(onN, off, EQUIP_BUDGET))
end)

T.test("windows review4: closed-window equipment changes in one frame are taken up once, with the hooks still checked", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    visitAll(C)
    C.window:Hide()
    stub.RunTimers()
    local calls = 0
    local DUI = _G.DaylightUI
    local orig = DUI.GetModule
    DUI.GetModule = function(self, name, ...)
        if name == "Character" then calls = calls + 1 end
        return orig(self, name, ...)
    end
    for i = 1, 5 do
        CW.state.items[1] = CW.item("Helm " .. i, { quality = 2 + i % 3 })
        stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
    end
    stub.RunTimers()
    DUI.GetModule = orig
    T.truthy(calls <= 3, ("Character namespace read %d times for five events"):format(calls))
    openPage(C, "PaperDollFrame")
    local head = C.Slots.frames.Head
    local q = ITEM_QUALITY_COLORS[2 + 5 % 3]
    near(vc(ns.Windows.Outline(head).top), ns.Style.QualityInk({ q.r, q.g, q.b }), "opened, the last helm's quality")
    C.window:Hide()
    stub.RunTimers()

    -- A hook replaced since is still seen at the next equipment change.

    local paint = C.Slots.Paint
    local hooks = ns.Windows.Hooks()
    T.truthy(hooks.slot, "fixture: the slot hook")
    C.Slots.Paint = function(...) return paint(...) end
    stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
    stub.RunTimers()
    T.isnil(ns.Windows.Hooks().slot, "the replaced hook dropped")
    T.eq(head.edge.frame:IsShown(), true, "Daylight UI's edge back")
    C.Slots.Paint = paint
    noErrors()
end)

T.test("windows review4: closed-window equipment cost with a shared bar texture stays near the windows off", function()
    local cost = {}
    for _, enabled in ipairs({ false, true }) do
        withShared(function(share)
            cost[enabled] = closedEquipCost(enabled, function(DUI, C)
                share()
                sharedSkills(DUI, C)
            end)
        end)
    end
    local off, onN = cost[false], cost[true]
    print(("    closed-window equipment event, shared texture: off %d, on %d Lua instructions"):format(off, onN))
    T.truthy(onN <= off + EQUIP_BUDGET, ("on %d, off %d, budget %d"):format(onN, off, EQUIP_BUDGET))
end)

-- Item 1: Reputation's fills follow the fill opacity, its standing colors and gradient kept.
local function repRow(page)
    for _, r in ipairs(page.list.rows) do
        if r.item and r.item.kind ~= "head" and r.item.bar then return r end
    end
end

local function gradAlpha(t)
    local g = t.__gradient
    return g and { g[2].a or 1, g[3].a or 1 } or nil
end

T.test("windows review4: Reputation's row and pane fills follow the fill opacity and keep their standing colors", function()
    for _, gradient in ipairs({ true, false }) do
        local DUI, ns, C = load()
        if not gradient then DUI:Set("Character", "gradient", false) stub.RunTimers() end
        local page = openPage(C, "ReputationFrame")
        local row = repRow(page)
        row:GetScript("OnClick")(row)
        stub.RunTimers()
        local paneBar = page.pane.bar
        T.eq(paneBar:IsShown(), true, "fixture: the pane's bar shows")
        local fills = { row = row.bar.fill, pane = paneBar.fill }
        local before = {}
        for k, t in pairs(fills) do before[k] = { vc(t), gradientOf(t) } end
        set(ns, "enabled", true)
        for _, a in ipairs({ 0, 0.41, 1 }) do
            set(ns, "fillAlpha", a)
            for k, t in pairs(fills) do
                local what = ("%s fill at %.2f, gradient %s"):format(k, a, tostring(gradient))
                if gradient then
                    T.deq(gradientOf(t), before[k][2], what .. ": the standing's gradient kept")
                    T.near(vc(t)[4], a, 1e-6, what)
                    local ga = gradAlpha(t)
                    T.near(ga[1], a, 1e-6, what .. ": gradient's low end")
                    T.near(ga[2], a, 1e-6, what .. ": gradient's high end")
                else
                    near(vc(t), before[k][1], what .. ": the standing's color kept")
                    T.near(vc(t)[4], a, 1e-6, what)
                end
            end
        end
        T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "the track keeps its own opacity")
        set(ns, "enabled", false)
        for k, t in pairs(fills) do
            near(vc(t), before[k][1], k .. ": off gives Daylight UI's color back")
            T.near(vc(t)[4], before[k][1][4], 1e-6, k .. ": and its opacity")
            T.deq(gradientOf(t), before[k][2], k .. ": and its gradient")
        end
        T.eq(ns.Windows.Pending(), 0)
        noErrors()
    end
end)

T.test("windows review4: Reputation's MOD fill shading follows the fill opacity", function()
    withShared(function(share)
        local DUI, ns, C = load()
        share()
        DUI:Set("general", "windowBar", "lsm:Smooth")
        stub.RunTimers()
        local page = openPage(C, "ReputationFrame")
        local bar = repRow(page).bar
        T.eq(bar.grain:GetBlendMode(), "MOD", "fixture: a MOD-blend shading")
        opaque(bar)
        DUI.Style.FollowMods()
        T.eq(bar.grain:IsShown(), true, "fixture: the shading shows")
        set(ns, "enabled", true)
        set(ns, "fillAlpha", 0)
        T.eq(bar.grain:IsShown(), false, "hidden at a fill opacity of 0")
        set(ns, "fillAlpha", 0.41)
        T.eq(bar.grain:IsShown(), true, "shown above 0")
        set(ns, "enabled", false)
        T.eq(bar.grain:IsShown(), true, "given back")
        T.eq(ns.Windows.Pending(), 0)
        noErrors()
    end)
end)

-- Study 079: the plate is the class color on every list page, and the picked row's words stand out on it.
T.test("windows: Reputation's picked row stands on the class plate and gives its words back", function()
    local _, ns, C = load()
    set(ns, "enabled", true)
    local page = openPage(C, "ReputationFrame")
    local row = repRow(page)
    row:GetScript("OnClick")(row)
    stub.RunTimers()
    local standing = row.item.rightColor
    T.truthy(standing, "fixture: the row's standing color")
    near(vc(pickOf(ns, row)), warrior(ns)[1], "the plate in the class color")
    local word = ns.Windows.Kit.Page.Dark(warrior(ns)[1])
    near({ row.right:GetTextColor() }, word, "the standing readable on the plate")
    near({ row.text:GetTextColor() }, word, "and the name")
    set(ns, "enabled", false)
    near({ row.right:GetTextColor() }, standing, "off gives the standing its color back")
    T.eq(row.pick:IsShown(), true, "and the row its wash")
    noErrors()
end)

-- Item 2: the hunter's Pet XP bar.
local HUNTER_PET = { name = "Fang", level = 58, family = "Wolf", hunter = true, loyalty = "Loyalty Level 3",
    xp = 1200, xpNeed = 5000, mood = 3, damage = 125, rate = 1 }

local function openPet(C)
    openPage(C, "PaperDollFrame")
    for _, b in ipairs(C.window.tabs) do
        if b.id == "pet" then b:Click() end
    end
    stub.RunTimers()
    return C.window.pages.pet
end

T.test("windows: the Pet page's footer is in the title font, each word as wide as its own", function()
    local _, ns, C = load(nil, { class = "HUNTER", pet = HUNTER_PET })
    set(ns, "enabled", true)
    local foot = openPet(C).foot
    local title = ns.Media.FontFile("pinlineDisplay")
    for _, key in ipairs({ "moodText", "loyaltyText", "dietText", "xpText" }) do T.eq((foot[key]:GetFont()), title, key) end
    T.near(foot.loyaltyText:GetWidth(), math.ceil(foot.loyaltyText:GetStringWidth()), 1e-6, "the loyalty's room")
    noErrors()
end)

T.test("windows review4: the hunter's Pet XP bar takes the track and fill layers, and goes back as its page paints it", function()
    local _, ns, C = load(nil, { class = "HUNTER", pet = HUNTER_PET })
    local page = openPet(C)
    local xp = page.xp
    T.eq(xp:IsShown(), true, "fixture: the XP bar shows")
    local before = { vc(xp.fill), gradientOf(xp.fill), vc(xp.track) }
    set(ns, "enabled", true)
    openPet(C)
    local pair = ns.Style.M028.classes.HUNTER
    near(seenTrack(ns, xp.track), ns.Style.Hex("777980"), "track color")
    T.near(seenTrack(ns, xp.track)[4], 0.30, 1e-6, "track 30%")
    local g = gradientOf(xp.fill)
    T.truthy(g, "the fill drawn as a pair")
    near({ g[1], g[2], g[3] }, pair[2], "starts at the pair's dark end")
    near({ g[4], g[5], g[6] }, pair[1], "ends at the pair's light end")
    T.near(vc(xp.fill)[4], 1, 1e-6, "fill 100%")
    set(ns, "trackAlpha", 0)
    set(ns, "fillAlpha", 0)
    T.near(seenTrack(ns, xp.track)[4], 0, 1e-6, "track 0%")
    T.near(vc(xp.fill)[4], 0, 1e-6, "fill 0%")
    CW.state.pet.xp = 3100
    C.Window.Refresh(true)
    stub.RunTimers()
    T.near(seenTrack(ns, xp.track)[4], 0, 1e-6, "track 0% as XP rises")
    T.near(vc(xp.fill)[4], 0, 1e-6, "fill 0% as XP rises")
    set(ns, "enabled", false)
    T.eq(xp.track:IsShown(), true, "Daylight UI's track back")
    near(vc(xp.track), before[3], "its track color")
    T.deq(gradientOf(xp.fill), before[2], "the pair its page paints, back")
    T.near(vc(xp.fill)[4], before[1][4], 1e-6, "at its own opacity")
    T.eq(ns.Windows.Pending(), 0)
    noErrors()
end)

T.test("windows review4: the Pet XP fill goes back as Widgets.BarAccent draws it, with Gradient bars off too", function()
    local DUI, ns, C = load(nil, { class = "HUNTER", pet = HUNTER_PET })
    DUI:Set("Character", "gradient", false)
    stub.RunTimers()
    local page = openPet(C)
    local before = gradientOf(page.xp.fill)
    T.truthy(before, "fixture: the Pet page draws a pair whatever the setting")
    set(ns, "enabled", true)
    set(ns, "fillAlpha", 0.5)
    openPet(C)
    T.truthy(gradientOf(page.xp.fill), "dressed as a pair")
    T.near(vc(page.xp.fill)[4], 0.5, 1e-6, "at the fill opacity")
    set(ns, "enabled", false)
    T.near(vc(page.xp.fill)[4], 1, 1e-6, "its own opacity back")
    T.deq(gradientOf(page.xp.fill), before, "its own pair back")
    noErrors()
end)

-- Item 5: the guard never compares or formats a secret error, and its reporting never raises.
local function secretError()
    return setmetatable({ __secret = true }, {
        __tostring = function() error("attempt to format a secret value", 0) end,
        __eq = function() error("attempt to compare a secret value", 0) end,
    })
end

local function untextable()
    return setmetatable({}, { __tostring = function() error("no text for this error", 0) end })
end

T.test("windows review4: the guard reports a secret or untextable error without raising", function()
    local _, ns = load()
    local DW = ns.Daylight.Windows
    for what, err in pairs({ secret = secretError(), untextable = untextable() }) do
        for _ = 1, 2 do
            local ok, res = pcall(DW.Guard, function() error(err, 0) end)
            T.truthy(ok, what .. ": the guard did not raise: " .. (ok and "" or type(res)))
            T.eq(res, false, what .. ": reported as a failure")
        end
    end
    wipe(stub.errors)
end)

T.test("windows review4: a secret error inside PinnoUI's own write leaves its counters unwound", function()
    for _, make in ipairs({ secretError, untextable }) do
        local _, ns, C = load()
        local skills = openPage(C, "SkillsFrame")
        local row = firstRow(skills.list, true)
        row:GetScript("OnClick")(row)
        stub.RunTimers()
        local pane = skills.pane.bg
        local orig, armed = pane.Hide, true
        pane.Hide = function(...)
            if armed and fromWindows() then
                armed = false
                error(make(), 0)
            end
            return orig(...)
        end
        local ok = pcall(set, ns, "enabled", true)
        T.truthy(ok, "on did not raise")
        T.falsy(armed, "fixture: the first Hide refused")
        for _ = 1, 3 do stub.RunTimers() end
        openPage(C, "SkillsFrame")
        T.near(seenTrack(ns, row.bar.track)[4], 0.30, 1e-6, "the track still dressed")
        T.truthy(pickOf(ns, row), "the plate still dressed")
        T.near(vc(sheetOf(ns, C).side)[4], 1, 1e-6, "PinnoUI's pane fill painted")
        pane.Hide = orig
        set(ns, "enabled", false)
        T.eq(pane:IsShown(), true, "off gives the pane back")
        wipe(stub.errors)
    end
end)

-- Item 6: at a checked version the window dressing calls no DUI.SafeReturn, and a stop without
-- it, or without the Character namespace, leaves no registration behind.
local function hookCount(DUI)
    local c = DUI.APIReport.Changes("PinnoUI")
    return c and c.hooks or 0
end

T.test("windows review4: at a checked version the window dressing never calls DUI.SafeReturn", function()
    local DUI, ns, C = load("3.4")
    local n = { n = 0 }
    local sr = DUI.SafeReturn
    DUI.SafeReturn = function(...)
        -- A fade asks Daylight UI whether motion is on, and draws its steps through it (Passage.lua).
        if fromWindows() and not debug.traceback():find("Passage.lua", 1, true) then n.n = n.n + 1 end
        return sr(...)
    end
    set(ns, "enabled", true)
    visitAll(C)
    local row = firstRow(C.window.pages.skills.list, true)
    row:GetScript("OnClick")(row)
    stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
    stub.RunTimers()
    set(ns, "enabled", false)
    DUI.SafeReturn = sr
    T.eq(n.n, 0, "SafeReturn calls with the window dressing on the stack")
    noErrors()
end)

T.test("windows review4: off without DUI.SafeReturn or the Character namespace leaves no hook registered", function()
    for _, way in ipairs({ "SafeReturn", "namespace" }) do
        local DUI, ns, C = load("3.4")
        local base = hookCount(DUI)
        set(ns, "enabled", true)
        local skills = openPage(C, "SkillsFrame")
        local row = firstRow(skills.list, true)
        row:GetScript("OnClick")(row)
        stub.RunTimers()
        local made = hookCount(DUI) - base
        T.truthy(made >= 6, way .. ": fixture: the hooks made")
        local sr, get = DUI.SafeReturn, DUI.GetModule
        if way == "SafeReturn" then
            DUI.SafeReturn = nil
        else
            DUI.GetModule = function(self, name, ...)
                if name == "Character" then return nil end
                return get(self, name, ...)
            end
        end
        ns.mod.db.windows.enabled = false
        pcall(ns.Windows.Apply)
        DUI.SafeReturn, DUI.GetModule = sr, get
        for _ = 1, 3 do stub.RunTimers() end
        T.eq(hookCount(DUI), base, way .. ": every registration retired")
        T.eq(skills.pane.bg:IsShown(), true, way .. ": Daylight UI's pane back")
        T.falsy(sheetOf(ns, C).side:IsShown(), way .. ": PinnoUI's pane fill gone")
        T.eq(row.bar.track:IsShown(), true, way .. ": Daylight UI's track back")
        T.falsy(ns.Windows.StandIn(row.bar.track):IsShown(), way .. ": the stand-in gone")
        T.eq(ns.Windows.Pending(), 0, way)
        set(ns, "enabled", true)
        T.eq(hookCount(DUI) - base, made, way .. ": on again makes each hook once")
        set(ns, "enabled", false)
        T.eq(hookCount(DUI), base, way)
        wipe(stub.errors)
    end
end)

-- Item 7: a hook whose dispatcher was replaced is retired through me.Unhook, so on again hooks
-- the live function.
T.test("windows review4: a replaced slot or bar hook is retired, and on again hears Daylight UI's paints", function()
    for _, which in ipairs({ "slot", "bar" }) do
        local DUI, ns, C = load()
        local tbl, name = C.Slots, "Paint"
        if which == "bar" then tbl, name = C.List, "PaintBar" end
        local orig = tbl[name]
        local base = hookCount(DUI)
        set(ns, "enabled", true)
        openPage(C, "SkillsFrame")
        openPage(C, "PaperDollFrame")
        local made = hookCount(DUI) - base
        tbl[name] = orig
        stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
        stub.RunTimers()
        T.isnil(ns.Windows.Hooks()[which], which .. ": the replaced hook dropped")
        T.eq(hookCount(DUI) - base, made - 1, which .. ": its registration retired")
        set(ns, "enabled", false)
        set(ns, "enabled", true)
        T.eq(hookCount(DUI) - base, made, which .. ": on again registers each hook once")
        T.truthy(ns.Windows.Hooks()[which], which .. ": the hook made again")
        if which == "slot" then
            openPage(C, "PaperDollFrame")
            CW.state.items[1] = CW.item("Epic Helm", { quality = 4 })
            C.Window.Refresh(true)
            stub.RunTimers()
            local head = C.Slots.frames.Head
            near(vc(ns.Windows.Outline(head).top), ns.Style.QUALITY[4], "the epic edge")
            T.eq(head.edge.frame:IsShown(), false, "Daylight UI's outline hidden")
        else
            set(ns, "trackAlpha", 0)
            set(ns, "fillAlpha", 0)
            local skills = openPage(C, "SkillsFrame")
            C.Window.Refresh(true)
            stub.RunTimers()
            local row = firstRow(skills.list, true)
            T.near(seenTrack(ns, row.bar.track)[4], 0, 1e-6, "track at 0")
            T.near(vc(row.bar.fill)[4], 0, 1e-6, "fill at 0")
        end
        T.eq(ns.Windows.Pending(), 0, which)
        noErrors()
    end
end)

-- == Review round 5 (docs/tasks/p3-window-shell-review5.md) ==

-- The Pet XP fill's shading follows the Pet hook: losing it gives the shading back with the fill,
-- and losing the list-bar hook leaves it dressed.
T.test("windows review5: the Pet XP shading follows the Pet hook, never the list-bar hook", function()
    for _, texture in ipairs({ "silk", "shared" }) do
        for _, lost in ipairs({ "pet", "bar" }) do
            local way = texture .. ", " .. lost .. " hook lost"
            withShared(function(share)
                local DUI, ns, C = load(nil, { class = "HUNTER", pet = HUNTER_PET })
                if texture == "shared" then share() end
                DUI:Set("general", "windowBar", texture == "silk" and "silk" or "lsm:Smooth")
                stub.RunTimers()
                local xp = openPet(C).xp
                T.truthy(xp.grain, way .. ": fixture: a shaded XP fill")
                if texture == "shared" then
                    T.eq(xp.grain:GetBlendMode(), "MOD", way .. ": fixture: a MOD-blend shading")
                    opaque(xp)
                    DUI.Style.FollowMods()
                end
                T.eq(xp.grain:IsShown(), true, way .. ": fixture: the shading shows")
                local grainA = xp.grain:GetAlpha()
                set(ns, "enabled", true)
                set(ns, "fillAlpha", 0)
                openPet(C)
                if texture == "silk" then
                    T.near(xp.grain:GetAlpha(), 0, 1e-6, way .. ": dressed at 0")
                else
                    T.eq(xp.grain:IsShown(), false, way .. ": dressed hidden at 0")
                end
                ns.me.Unhook(ns.Windows.Hooks()[lost])
                stub.FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
                stub.RunTimers()
                T.isnil(ns.Windows.Hooks()[lost], way .. ": the ended hook dropped")
                if lost == "pet" then
                    T.near(vc(xp.fill)[4], 1, 1e-6, way .. ": the fill back")
                    T.eq(xp.grain:IsShown(), true, way .. ": the shading shown again")
                    T.near(xp.grain:GetAlpha(), grainA, 1e-6, way .. ": at its own alpha")
                else
                    T.truthy(ns.Windows.Hooks().pet, way .. ": the Pet hook still runs")
                    T.near(vc(xp.fill)[4], 0, 1e-6, way .. ": the fill still at 0")
                    if texture == "silk" then
                        T.near(xp.grain:GetAlpha(), 0, 1e-6, way .. ": the shading still at 0")
                    else
                        T.eq(xp.grain:IsShown(), false, way .. ": the shading still hidden")
                    end
                end
                T.eq(ns.Windows.Pending(), 0, way)
                noErrors()
            end)
        end
    end
end)
