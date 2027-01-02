local stub = require("stub")

-- Modules that are off (docs/tasks/p3-preview-c9.yaml; D15 Q4): every built module is listed
-- whether PenUltimate UI or its own switch is on or off, its switch sits in the header, and while off
-- its preview is dimmed with the off note under it. Edits made while off reach the store and
-- the preview and never start the live frames.

-- Retail has no druid form bars, no flight timer and no carriers' frames (Carriers.STAYS), so no page for any of them. It alone has boss frames.
local RETAIL = os.getenv("PENULTIMATEUI_GAME") == "retail"
local GONE = RETAIL and 2 or 0

local function pages(list)
    return RETAIL and (list:gsub(" druidbars", ""):gsub(" flight", ""):gsub(" arena", " boss")) or list
end

local ORDER = pages("general profiles life allunits player target targettarget focus focustarget pet arena party raid healermana portraits totems druidbars actionbars cooldowns plates personal procs combattext buffs minimap databar datatexts xp meters"
    .. " threat chat tooltips banners loot flight afk questtracker questjournal character bags npc auction windows")

local function unit()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440, UI scale 0.64. o.master and o.player set the switches
-- before anything opens (both default on).
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = unit() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.enabled = o.master ~= false
    ns.mod.db.player.enabled = o.player ~= false
    ns.mod.db.target.enabled = o.player ~= false
    ns.Player.Apply()
    return DUI, ns
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function find(ns, tab, label)
    ns.Workspace.SelectTab(tab)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

-- The registered module defs (Workspace's own table).
local function modulesOf(ns)
    local i = 1
    while true do
        local name, v = debug.getupvalue(ns.Workspace.Label, i)
        if not name then return nil end
        if name == "modules" then return v end
        i = i + 1
    end
end

local function click(c) c.hit:GetScript("OnClick")(c.hit, "LeftButton") end

local function setting(DUI, scope, path) return DUI.API.GetSetting(scope, path) end

T.test("C9: every built module is listed with PenUltimate UI off, the Player off, and both on", function()
    for _, case in ipairs({ { master = false }, { player = false }, { master = false, player = false }, {} }) do
        local what = ("master %s, player %s"):format(tostring(case.master ~= false), tostring(case.player ~= false))
        local _, ns = load(case)
        T.eq(table.concat(ns.Workspace.Listed(), " "), ORDER, what)
        ns.Workspace.Open("player")
        local win = ns.Workspace.Window()
        T.eq(#win.spine.items, 43 - GONE, what .. ": the spine lists them all")
        T.eq(win.title:GetText(), "Player frame", what .. ": the Player page opens")
        T.truthy(win.page and #win.page.rows > 0, what .. ": with its controls")
        ns.Workspace.Close()
    end
end)

T.test("C9: turning a switch off keeps its page listed and shown", function()
    local DUI, ns = load()
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    DUI:Set("PenUltimateUI", "target.enabled", false)
    T.eq(#win.spine.items, 43 - GONE, "still listed")
    T.eq(win.shown, "target", "the page stays")
    DUI:Set("PenUltimateUI", "enabled", false)
    T.eq(#win.spine.items, 43 - GONE, "PenUltimate UI off lists them all too")
    T.eq(win.shown, "target")
    T.truthy(ns.Workspace.Pick("player"), "a module that is off can be picked")
    T.eq(ns.mod.db.instances.workspace.module, "player", "and is saved")
    ns.Workspace.Close()
end)

T.test("C9: the header switch shows the module's own and turns it on and off", function()
    local _, ns = load({ player = false })
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local sw = win.switch
    T.truthy(sw, "the Player has a header switch")
    T.eq(labelOf(sw), "PenUltimate UI player frame")
    T.truthy(sw.frame:IsShown())
    T.falsy(sw.value, "it reads off")
    T.isnil(ns.Player.Frame(), "no live frame while off")
    T.eq(win.inputs.note:GetText(), ns.WorkspacePreview.NOTE.off, "the off note")
    T.eq(win.specimen:GetAlpha(), ns.Workspace.OFF.alpha, "the preview is dimmed")

    click(sw)
    T.eq(ns.mod.db.player.enabled, true, "the click saves the switch")
    T.truthy(sw.value, "it reads on")
    T.truthy(ns.Player.Frame(), "the live frame is built")
    T.eq(win.inputs.note:GetText(), ns.WorkspacePreview.NOTE.player, "the preview's own note again")
    T.eq(win.specimen:GetAlpha(), 1, "drawn at full opacity")

    click(sw)
    T.eq(ns.mod.db.player.enabled, false)
    T.falsy(ns.Player.StoodIn(), "Daylight UI's frame is back")
    T.eq(win.specimen:GetAlpha(), ns.Workspace.OFF.alpha)

    -- Another module shows its own switch; one with none shows no switch.
    ns.Workspace.Pick("target")
    T.eq(labelOf(win.switch), "PenUltimate UI target frame")
    T.falsy(sw.frame:IsShown(), "the Player's switch steps aside")
    ns.Workspace.Pick("general")
    T.isnil(win.switch, "Global appearance has no switch of its own")
    for _, c in pairs(win.switches) do T.falsy(c.frame:IsShown()) end
    ns.Workspace.Close()
end)

T.test("C9: the Player's header switch turns Daylight UI's own player switch on with it, but leaves the cast bar and swing timer switches exactly as the player had them", function()
    local DUI, ns = load({ player = false })
    DUI:Set("UnitFrames", "player.enabled", false)
    DUI:Set("UnitFrames", "playerCastbar.enabled", false)  -- the player's own choice: not this switch's to touch
    DUI:Set("UnitFrames", "swing.enabled", false)          -- same
    ns.Workspace.Open("player")
    local sw = ns.Workspace.Window().switch

    click(sw)
    T.eq(setting(DUI, "UnitFrames", "player.enabled"), false, "stood in")
    T.eq(setting(DUI, "UnitFrames", "playerCastbar.enabled"), false, "untouched: not this switch's piece")
    T.eq(setting(DUI, "UnitFrames", "swing.enabled"), false, "untouched: not this switch's piece")

    click(sw)
    T.eq(setting(DUI, "UnitFrames", "player.enabled"), false, "Daylight UI's own switch is exactly how the player had it")
    T.eq(setting(DUI, "UnitFrames", "playerCastbar.enabled"), false, "still untouched")
    T.eq(setting(DUI, "UnitFrames", "swing.enabled"), false, "still untouched")
    ns.Workspace.Close()
end)

T.test("C9: the Target's header switch turns Daylight UI's own target switch on with it, but leaves its cast bar switch exactly as the player had it", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "target.enabled", false)
    DUI:Set("UnitFrames", "targetCastbar.enabled", false)
    ns.Workspace.Open("target")
    local sw = ns.Workspace.Window().switch

    click(sw)
    T.eq(setting(DUI, "UnitFrames", "target.enabled"), false, "stood in")
    T.eq(setting(DUI, "UnitFrames", "targetCastbar.enabled"), false, "untouched: not this switch's piece")

    click(sw)
    T.eq(setting(DUI, "UnitFrames", "target.enabled"), false, "Daylight UI's own switch is exactly how the player had it")
    T.eq(setting(DUI, "UnitFrames", "targetCastbar.enabled"), false, "still untouched")
    ns.Workspace.Close()
end)

T.test("C9: the Player's \"Show cast bar\" and \"Show swing timer\" carry their own Daylight UI switch, and leave the player frame's switch alone", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "playerCastbar.enabled", false)
    DUI:Set("UnitFrames", "swing.enabled", false)
    ns.Workspace.Open("player")

    -- "Show cast bar"/"Show swing timer" default on; the first click here turns each off
    -- (a no-op on the native switch, which is already false) so the next two clicks exercise
    -- the native switch's own on/off transition from a known starting point.
    local castOn = find(ns, 5, "Show cast bar")
    -- The player frame is already live (load() turns it on), so Daylight UI's own
    -- player.enabled already reads false (PenUltimate UI stands in for it); the cast bar switch
    -- must leave that exactly as it found it.
    local playerBefore = setting(DUI, "UnitFrames", "player.enabled")
    click(castOn)
    click(castOn)
    T.eq(setting(DUI, "UnitFrames", "playerCastbar.enabled"), true, "stood in")
    T.eq(setting(DUI, "UnitFrames", "player.enabled"), playerBefore, "the player frame's own switch is untouched")
    click(castOn)
    T.eq(setting(DUI, "UnitFrames", "playerCastbar.enabled"), false, "given back to what it was")

    -- Retail has no swing timer, so its page has no switch for one.
    if not RETAIL then
        local swingOn = find(ns, 6, "Show swing timer")
        click(swingOn)
        click(swingOn)
        T.eq(setting(DUI, "UnitFrames", "swing.enabled"), true, "stood in")
        click(swingOn)
        T.eq(setting(DUI, "UnitFrames", "swing.enabled"), false, "given back to what it was")
        swingOn.o.reset.run()
        T.eq(setting(DUI, "UnitFrames", "swing.enabled"), true, "its reset turns the bar on as a click does")
    end
    ns.Workspace.Close()
end)

T.test("C9: the Target's \"Show cast bar\" carries its own Daylight UI switch, and leaves the target frame's switch alone", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "targetCastbar.enabled", false)
    ns.Workspace.Open("target")

    local castOn = find(ns, 5, "Show cast bar")
    click(castOn)
    click(castOn)
    T.eq(setting(DUI, "UnitFrames", "targetCastbar.enabled"), true, "stood in")
    T.eq(setting(DUI, "UnitFrames", "target.enabled"), true, "the target frame's own switch is untouched")
    click(castOn)
    T.eq(setting(DUI, "UnitFrames", "targetCastbar.enabled"), false, "given back to what it was")
    ns.Workspace.Close()
end)

T.test("C9: every module with a switch shows it in the header, reading its stored value", function()
    local _, ns = load()
    local defs = modulesOf(ns)
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    local seen = 0
    for _, id in ipairs(ns.Workspace.Listed()) do
        local d = defs[id]
        ns.Workspace.Pick(id)
        if d.enabled then
            seen = seen + 1
            T.truthy(win.switch and win.switch.frame:IsShown(), id .. ": its switch")
            T.eq(win.switch.value == true, ns.IsOn(d.enabled), id .. ": reads " .. d.enabled)
            -- After the page's tags, on their line, inside the splash.
            local unit, pl = ns.Geometry.Px(win.p.frame, 1), win.pl
            local _, _, _, x, y = win.switch.frame:GetPoint(1)
            local _, _, _, x1, y1 = win.switch.frame:GetPoint(2)
            T.truthy(x / unit >= pl.splash.x + win.sheet:TagsPx(pl.s), id .. ": after the tags")
            T.truthy(x1 / unit <= pl.aside.x, id .. ": left of the inputs")
            T.near(-(y + y1) / 2 / unit - pl.splash.y, ns.Layout.Px(ns.Style.SHEET.name.high, pl.s) / 2, 1, id .. ": centered on the title")
        elseif id ~= "databar" then                 -- its switch is Daylight UI's own (test_databar.lua)
            T.isnil(win.switch, id .. ": no switch")
        end
    end
    T.eq(seen, RETAIL and 26 or 27, "every module but Global appearance has one")
    ns.Workspace.Close()
end)

T.test("C9: PenUltimate UI off dims every preview with its own note, and the header switch still works", function()
    local _, ns = load({ master = false })
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    T.eq(win.inputs.note:GetText(), ns.WorkspacePreview.NOTE.master)
    T.eq(win.specimen:GetAlpha(), ns.Workspace.OFF.alpha)
    ns.Workspace.Pick("xp")
    T.eq(win.inputs.note:GetText(), ns.WorkspacePreview.NOTE.master)
    T.truthy(win.switch.value, "the bar's own switch still reads on")
    click(win.switch)
    T.eq(ns.mod.db.xp.enabled, false, "and saves")
    T.eq(win.inputs.note:GetText(), ns.WorkspacePreview.NOTE.master, "PenUltimate UI off is the reason shown")
    ns.mod.db.enabled = true
    ns.Workspace.Refresh()
    T.eq(win.inputs.note:GetText(), ns.WorkspacePreview.NOTE.off, "the bar's own switch is the reason now")
    click(win.switch)
    T.eq(win.specimen:GetAlpha(), 1, "both on: full opacity")
    T.truthy(win.inputs.note:GetText() ~= ns.WorkspacePreview.NOTE.off)
    ns.Workspace.Close()
end)

T.test("C9: edits while the Player is off reach the store and the preview, never the live frames", function()
    local _, ns = load({ player = false })
    local took = 0
    local take = ns.Daylight.Take
    ns.Daylight.Take = function(...)
        took = took + 1
        return take(...)
    end
    ns.Workspace.Open("player")
    local preview = ns.WorkspacePlayer.Preview()
    T.truthy(preview, "the preview is drawn while off")
    local layout = preview.Layout
    local drew = 0
    preview.Layout = function(...)
        drew = drew + 1
        return layout(...)
    end

    local width = find(ns, 1, "Width")
    T.truthy(width, "the Width control")
    local before = ns.Layout.Peek("player") and ns.Layout.Peek("player").w
    width.o.set((before or 240) + 20)
    T.eq(ns.Layout.Peek("player").w, (before or 240) + 20, "the store takes the edit")
    T.truthy(drew > 0, "the preview draws it")

    -- Every control of its tabs writes its own value back; none builds the live frame.
    for tab = 1, #ns.Workspace.TabLabels("player") do
        ns.Workspace.SelectTab(tab)
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.o and c.o.set and c.o.get then
                    pcall(c.o.set, c.o.get())
                end
            end
        end
    end
    T.isnil(ns.Player.Frame(), "no live frame")
    T.falsy(ns.Player.StoodIn(), "Daylight UI's frame stays")
    T.eq(took, 0, "Daylight UI's frame was never taken")
    T.eq(ns.mod.db.player.enabled, false, "the switch stays off")
    ns.Workspace.Close()
    ns.Daylight.Take = take
end)

-- One switch per module, bare in the header, clear of the title (docs/tasks/header-switch.yaml).
T.test("header switch: one per module, no page-row copy, no label, a gap to the title", function()
    local _, ns = load()
    local W = ns.Workspace
    local seen = 0
    for _, id in ipairs(W.Listed()) do
        W.Open(id)
        local win = W.Window()
        local sw = win.switch
        if sw then
            seen = seen + 1
            local label = sw.o.label
            T.truthy(sw.bare, id .. ": drawn without a label")
            T.falsy(sw.label:IsShown(), id .. ": its label is hidden")
            -- No page-row control reads the module's own switch value as a copy of it.
            local count = 0
            for t = 1, 12 do
                if not W.SelectTab(t) then break end
                for _, row in ipairs(W.Window().page.rows) do
                    for _, c in ipairs(row.controls or {}) do
                        if type(c) == "table" and c.o and c.o.label == label then count = count + 1 end
                    end
                end
            end
            T.eq(count, 0, id .. ": no page row repeats the header switch")
            W.SelectTab(1)
        end
        W.Close()
    end
    T.eq(seen, RETAIL and 27 or 28, "the modules with a header switch")
end)

T.test("header switch: at the smallest window the title and switch keep the gap", function()
    local _, ns = load()
    local W = ns.Workspace
    W.Open("player")
    local win = W.Window()
    local f = win.p.frame
    local s = ns.Layout.Scale(f)
    local st = ns.mod.db.instances.workspace
    st.w, st.h = 100, 100
    W.Layout()
    local unit = ns.Geometry.Px(f, 1)
    local _, _, _, x0 = win.switch.frame:GetPoint(1)
    local _, _, _, x1 = win.switch.frame:GetPoint(2)
    local swW, gap = (x1 - x0) / unit, ns.Layout.Px(W.HEADER.gap, s)
    T.truthy(x0 / unit >= win.pl.splash.x + win.sheet:TagsPx(s) + gap - 1e-6, "the tags, a gap and the switch")
    T.truthy(x1 / unit <= win.pl.splash.x + win.pl.splash.w, "inside the splash")
    T.truthy(swW < ns.Layout.Px(W.HEADER.switch, s), "the switch is only as wide as it needs")
    W.Close()
end)
