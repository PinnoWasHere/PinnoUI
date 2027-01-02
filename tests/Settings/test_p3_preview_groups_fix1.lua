local stub = require("stub")

-- The first review of the Party, Raid and Portraits previews (docs/tasks/p3-preview-groups.yaml, fix1):
-- what decides how much a draw redraws, a specimen for every color, and sealed previews that no
-- production registry reaches.

local GW = require("group_preview_world")
local load, section, open, group, click, names = GW.load, GW.section, GW.open, GW.group, GW.click, GW.names
local tileOf, picture, firstDiff, turns, healRows = GW.tileOf, GW.picture, GW.firstDiff, GW.turns, GW.healRows

local function control(ns, label)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o.label == label then return c end
        end
    end
    error("no control " .. label)
end

-- Runs fn with a slider held: fn(set), where set(label, value) stores a value as its drag does.
local function holding(ns, fn)
    local real, held = ns.Controls.Dragging, nil
    ns.Controls.Dragging = function() return held end
    fn(function(label, v)
        held = control(ns, label)
        held.o.set(v)
    end)
    ns.Controls.Dragging = real
end

local function castOf(tile)
    for _, p in ipairs(tile.Parts()) do if p.cast then return p.cast end end
end

local function portraitOf(tile)
    for _, p in ipairs(tile.Parts()) do if p.Spot then return p end end
end

T.test("fix1: the first draw of each page reads no unit, on Your class too", function()
    local _, ns = load()
    local asked, kept = {}, {}
    for k, fn in pairs(_G) do
        if type(k) == "string" and k:find("^Unit") and type(fn) == "function" then
            kept[k] = fn
            _G[k] = function(u, ...)
                local from = debug.traceback("", 2)
                if from:find("WorkspaceGroupPreview") and not (k == "UnitLevel" and u == "player") then
                    asked[#asked + 1] = k .. " " .. tostring(u)
                end
                return fn(u, ...)
            end
        end
    end
    ns.Party.Set("showPlayer", true)
    for _, p in ipairs({ "raid", "party", "portraits" }) do
        open(ns, p)
        for _, b in ipairs(T.sections(ns.Workspace.Window())) do click(b) end
        T.eq(table.concat(asked, "; "), "", p)
        if p ~= "portraits" then
            section(ns, "General")      -- the last ones are under Daylight UI's own sample
            T.eq(group(ns).Subject().ClassToken(), "DRUID", p .. ": your class")
        end
    end
    for k, fn in pairs(kept) do _G[k] = fn end
end)

T.test("fix1: aggro comes back while its slider is held, after it was left at 0", function()
    local _, ns = load()
    local n = ns.Raid.Editing()
    for _, p in ipairs({ { "party", ns.Party.Settings }, { "raid", function() return ns.Raid.Settings(n) end } }) do
        for _, key in ipairs({ "aggro.size", "aggro.alpha" }) do
            open(ns, p[1], "States")
            local g = group(ns)
            local layer = tileOf(g, "Ironfell").Frame().aggro.layer
            local was = p[2]()[key]
            local set = p[1] == "party" and ns.Party.Set or function(k, v) return ns.Raid.Set(k, v, n) end
            local real, held = ns.Controls.Dragging, true
            ns.Controls.Dragging = function() return held end
            local function drag(v)
                set(key, v)
                ns.Workspace.Changed(key, ns.Workspace.Refresh)
                turns(g)
            end
            drag(0)
            held = false
            ns.Workspace.Refresh()
            T.falsy(layer:IsShown(), key .. " at 0")
            held = true
            drag(was)
            T.truthy(layer:IsShown(), p[1] .. " " .. key .. ": back while held")
            held = false
            ns.Workspace.Refresh()
            ns.Controls.Dragging = real
        end
    end
end)

T.test("fix1: a held slider that changes the preview's scale lays no member out again for it", function()
    local _, ns = load()
    open(ns, "portraits", "Party")
    stub.RunTimers()
    local g = group(ns)
    local full = 0
    for _, tile in pairs(g.tiles) do
        local real = tile.SetUnit
        tile.SetUnit = function(...)
            full = full + 1
            return real(...)
        end
    end
    local scale, want = ns.Workspace.Window().world.scale, 0.5
    ns.WorkspacePreview.FitScale = function() return want, false end
    holding(ns, function(set)
        set("Portrait Y", 40)
        T.falsy(ns.Workspace.Window().world.scale == scale, "another scale")
        T.eq(g.Waiting(), 3)
        turns(g)
        want = 0.7
        stub.RunTimers()
        T.eq(ns.Workspace.Window().world.scale, 0.7, "a measure of the same gesture moves it again")
        T.eq(full, 0, "the tiles keep the live frame's own layout")
    end)
    ns.Workspace.Refresh()
    T.eq(g.Waiting(), 0)
    local a = picture(g.host)
    ns.Workspace.Preview()
    T.isnil(firstDiff(a, picture(g.host)), "the release drew all of it")
end)

T.test("fix1: a page opened again draws everything that changed while another was open", function()
    local _, ns = load()
    ns.WorkspacePreview.FitScale = function() return 1, false end
    open(ns, "portraits", "Party")
    local g = group(ns)
    section(ns, "Player")
    ns.WorkspacePreview.SetHealth("low")
    section(ns, "General")
    control(ns, "Art style").o.set(ns.Media.PORTRAIT_COLLECTIONS[2])
    section(ns, "Party")
    local a = picture(g.host)
    ns.Workspace.Refresh()
    T.isnil(firstDiff(a, picture(g.host)), "Portraits, Party")

    -- The Party page's own preview draws the live portraits' settings.

    ns.Daylight.SetOwn("portraits.enabled", true)
    open(ns, "party")
    g = group(ns)
    open(ns, "portraits", "Player")
    ns.WorkspacePreview.SetHealth("full")
    section(ns, "General")
    control(ns, "Art style").o.set(ns.Media.PORTRAIT_COLLECTIONS[3])
    open(ns, "party")
    a = picture(g.host)
    ns.Workspace.Refresh()
    T.isnil(firstDiff(a, picture(g.host)), "Party")
end)

T.test("fix1: a preview input draws its one member again and no other", function()
    local _, ns = load()
    open(ns, "raid")
    local g, drawn = group(ns), {}
    for fx, tile in pairs(g.tiles) do
        local real = tile.SetUnit
        tile.SetUnit = function(...)
            drawn[#drawn + 1] = fx.UnitName
            return real(...)
        end
    end
    ns.WorkspacePreview.SetHealth("low")
    T.eq(table.concat(drawn, " "), "Livename")
end)

-- Sets what a color needs to be drawn: custom sources, full opacities, switches on.
local function colorful(settings, set)
    for key, spec in pairs(settings) do
        if key:find("%.source$") then set(key, "custom") end
        if key:find("[aA]lpha$") or key == "fill.grain" then set(key, spec.hi) end
        if key:find("%.shadow$") or key:find("%.on$") or key:find("%.show$") then set(key, true) end
        if key:find("%.count$") then set(key, 2) end
        if key:find("%.size$") and spec.lo == 0 then set(key, math.min(2, spec.hi)) end
    end
end

-- Changes every color control of page through the control, in the section that holds it, and
-- names the ones that change nothing in the preview. before(label) sets what one color needs.
local function blind(ns, page, host, before, set)
    local out, count = {}, 0
    ns.WorkspacePreview.FitScale = function() return 1, false end
    open(ns, page)
    local list = {}
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do list[#list + 1] = b.text:GetText() end
    if page == "party" then T.eq(table.remove(list) .. table.remove(list), "TargetsPets", "under Daylight UI's own sample") end
    for _, name in ipairs(list) do
        section(ns, name)
        for r, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.kind == "swatch" then
                    count = count + 1
                    if before then before(c.o.label) end
                    if set then GW.wear(c.o.key or "", set) end
                    local was = c.o.get()
                    c.o.set({ 0.1, 0.9, 0.3 })
                    local a = table.concat(picture(host()), "\n")
                    c.o.set({ 0.8, 0.2, 0.7 })
                    if a == table.concat(picture(host()), "\n") then
                        out[#out + 1] = ("%s / %s (row %d)"):format(name, tostring(c.o.label), r)
                    end
                    c.o.set(was)
                end
            end
        end
    end
    return table.concat(out, "; "), count
end

T.test("fix1: every color control of the Party page shows in its section, with yourself hidden or shown", function()
    local DUI, ns = load()
    healRows(DUI)
    colorful(ns.Party.SETTINGS, ns.Party.Set)
    DUI:Set("UnitFrames", "party.targetMarkColor", "custom")
    for _, own in ipairs({ false, true }) do
        ns.Party.Set("showPlayer", own)

        -- A custom rim color stands in for each state's own rim.

        local bad, n = blind(ns, "party", function() return group(ns).host end, function(label)
            ns.Party.Set("castRim.source", label == "State rim" and "state" or "custom")
        end, ns.Party.Set)
        print("  party colors: " .. n)
        T.eq(bad, "", "Show yourself " .. tostring(own))
        T.truthy(n > 40, n .. " colors")
    end
end)

T.test("fix1: every color control of the Raid page shows in its section, with one group or two", function()
    local DUI, ns = load()
    healRows(DUI)
    local n = ns.Raid.Editing()
    colorful(ns.Raid.SETTINGS, function(k, v) return ns.Raid.Set(k, v, n) end)
    DUI:Set("UnitFrames", "raid.targetMarkColor", "custom")
    for _, groups in ipairs({ 1, 2 }) do
        ns.Raid.Set("groups", groups, n)
        local bad, count = blind(ns, "raid", function() return group(ns).host end, nil, function(k, v) return ns.Raid.Set(k, v, n) end)
        print("  raid colors: " .. count)
        T.eq(bad, "", "Groups shown " .. groups)
        T.truthy(count > 25, count .. " colors")
    end
end)

T.test("fix1: every color control of the Portraits page shows in its section", function()
    local _, ns = load()
    ns.Daylight.SetOwn("portraits.edgeSource", "custom")
    for _, unit in ipairs({ "player", "target" }) do ns.Daylight.SetOwn("portraits." .. unit, true) end
    local bad, n = blind(ns, "portraits", function() return ns.Workspace.Window().specimen end)
    T.eq(bad, "")

    -- The PvP frames' color goes with their frames, which Daylight UI draws on retail.
    T.eq(n, ns.Carriers.STAYS and 6 or 7)
end)

T.test("fix1: the Portraits page picked in an open window makes one portrait a step", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    ns.Workspace.GROW_MS = 0
    stub.RunTimers()
    local made, most, all, real = 0, 0, 0, ns.Render.Housing
    ns.Render.Housing = function(box, o, ...)
        if not box.housing and o.id:find(":portrait$") then made = made + 1 end
        return real(box, o, ...)
    end
    ns.Workspace.Pick("portraits")
    for _ = 1, 60 do
        made = 0
        stub.RunTimersOnce()
        most, all = math.max(most, made), all + made
    end
    ns.Render.Housing = real
    T.eq(most, 1, "portraits made in a step")
    T.eq(#ns.WorkspaceGroupPreview.Art(), 5)
    T.truthy(all >= 5, "all of the row: " .. all)
end)

T.test("fix1: no fight and no portrait setting reaches a preview, its window open or closed", function()
    local _, ns = load()
    local reached, parts = {}, {}
    for _, p in ipairs({ "party", "raid", "focus" }) do
        open(ns, p)
        local pv = ns.Workspace.PreviewOf()
        for _, tile in pairs(pv.group and pv.group.tiles or { pv.instance() }) do
            for _, fn in ipairs({ "Fighting", "RegenBegan", "RegenEnded" }) do
                tile[fn] = function() reached[#reached + 1] = p .. " " .. fn end
            end
            if p == "party" then parts[#parts + 1] = portraitOf(tile) end
        end
    end
    T.truthy(#parts >= 4, "the Party preview's portraits")
    local function fight()
        ns.Player.Fighting(true)
        ns.Player.Fighting(false)
        stub.FireEvent("PLAYER_REGEN_DISABLED")
        stub.FireEvent("PLAYER_REGEN_ENABLED")
    end
    fight()
    T.eq(table.concat(reached, "; "), "", "open")
    ns.Workspace.Close()
    fight()
    for _, part in ipairs(parts) do part.Layout = function() reached[#reached + 1] = "a portrait" end end
    ns.Portrait.Apply()
    T.eq(table.concat(reached, "; "), "", "closed")
end)

T.test("fix1: an open Party page draws a portrait change that waited for the fight's end", function()
    local _, ns = load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    open(ns, "party")
    local box = portraitOf(tileOf(group(ns), "Ironfell")).Box()
    local w = box:GetWidth()
    local was, combat, wait = _G.InCombatLockdown, true, nil
    _G.InCombatLockdown = function() return combat end
    local after = ns.Daylight.AfterCombat
    ns.Daylight.AfterCombat = function(fn, key) if key == "portraits" then wait = fn end end
    ns.Daylight.SetOwn("portraits.partySize", 80)
    ns.Portrait.Apply()
    ns.Daylight.AfterCombat = after
    combat = false
    wait()
    _G.InCombatLockdown = was
    T.truthy(box:GetWidth() > w + 1, "its new size")
end)

T.test("fix1: a member leaving a preview touches no druid bar watch", function()
    local _, ns = load()
    local calls, real = 0, ns.Daylight.DruidBars.Watch
    ns.Daylight.DruidBars.Watch = function(...)
        calls = calls + 1
        return real(...)
    end
    ns.Party.Set("showPlayer", true)
    open(ns, "party")
    ns.Party.Set("showPlayer", false)
    ns.Workspace.Refresh()
    T.isnil(names(group(ns)):find("Livename"), "gone")
    open(ns, "raid")
    ns.Raid.Set("groups", 1, ns.Raid.Editing())
    ns.Workspace.Refresh()
    ns.Daylight.DruidBars.Watch = real
    T.eq(calls, 0)
end)

T.test("fix1: a picked class brings its own resource to the member the inputs drive", function()
    local _, ns = load()
    open(ns, "party")
    local g = group(ns)
    local function token() return (select(2, g.subject.UnitPowerType())) end
    T.eq(g.subject.UnitName, "Ironfell")
    for _, c in ipairs({ { "MAGE", "MANA" }, { "ROGUE", "ENERGY" }, { "DRUID", "MANA" }, { "WARRIOR", "RAGE" }, { "PRIEST", "MANA" } }) do
        ns.WorkspacePreview.SetClass(c[1])
        T.eq(token(), c[2], c[1])
    end
    ns.WorkspacePreview.SetClass("own")
    T.eq(token(), "RAGE", "his own again")
end)

T.test("fix1: a finished cast shows full and an interrupted one where it stopped, with no time and no timer", function()
    local _, ns = load()
    ns.Party.Set("showPlayer", true)
    ns.Party.Set("cast.height", 12)
    open(ns, "party", "Cast")
    stub.RunTimers()
    local after, timers = _G.C_Timer.After, 0
    _G.C_Timer.After = function(...)
        if debug.traceback("", 2):find("PlayerTiming") then timers = timers + 1 end
        return after(...)
    end
    ns.Workspace.Refresh()
    local g = group(ns)
    local function bar(name) return castOf(tileOf(g, name)).bar end
    local function share(name) return castOf(tileOf(g, name)).state.drive.v end
    local by = ns.PlayerTiming.SAMPLE_KICKER
    local kicked = "Kicked by " .. ns.Style.TextCode(ns.Style.ClassTextColor(by.token), by.name)
    for _, c in ipairs({ { "Briscol", kicked, ns.PlayerTiming.SAMPLE_VALUE }, { "Livename", "Hearthstone", 1 } }) do
        T.eq(share(c[1]), c[3], c[1] .. ": its fill")
        T.eq(stub.Text(bar(c[1]).time) or "", "", c[1] .. ": no time")
        T.eq(stub.Text(bar(c[1]).label), c[2])
    end
    T.truthy(share("Ironfell") < 1, "a running cast is not")
    T.eq(stub.Text(bar("Ironfell").time), "1.2")

    -- A companion that takes the completed state holds too, and runs again on another state's color.

    ns.Party.Set("showPlayer", false)
    ns.Party.Set("castCompleted.color1", { 0.2, 0.4, 0.9 })
    ns.Workspace.Refresh()
    T.eq(share("Ironfell"), 1)
    ns.Party.Set("castNormal.color1", { 0.2, 0.4, 0.9 })
    ns.Workspace.Refresh()
    T.truthy(share("Ironfell") < 1)
    T.eq(stub.Text(bar("Ironfell").time), "1.2")
    _G.C_Timer.After = after
    T.eq(timers, 0)
end)

T.test("fix1: an ended cast draws no running accent", function()
    local _, ns = load()
    ns.Party.Set("showPlayer", true)
    local running, real = {}, ns.PlayerTiming.IvoryValues
    ns.PlayerTiming.IvoryValues = function(s, look, w, h, scale, reversed, on, ...)
        running[#running + 1] = tostring(on)
        return real(s, look, w, h, scale, reversed, on, ...)
    end
    open(ns, "party", "Cast")
    ns.PlayerTiming.IvoryValues = real
    local seen = table.concat(running, " ")
    T.truthy(seen:find("true") and seen:find("false"), "running and ended casts: " .. seen)
end)

T.test("groups: Groups shown held brings the second group in one member a frame, and draws the first no more", function()
    local _, ns = load()
    ns.WorkspacePreview.FitScale = function() return 1, false end
    ns.Raid.Set("groups", 1, ns.Raid.Editing())
    open(ns, "raid", "General")
    local g = group(ns)
    ns.Workspace.Refresh()
    local drawn, New = 0, ns.Player.New
    local function count(tile)
        local set = tile.SetUnit
        tile.SetUnit = function(unit, ...)
            if unit then drawn = drawn + 1 end
            return set(unit, ...)
        end
        return tile
    end
    for _, tile in pairs(g.tiles) do count(tile) end
    ns.Player.New = function(...) return count(New(...)) end
    local real = ns.Controls.Dragging
    ns.Controls.Dragging = function() return true end
    ns.Raid.Set("groups", 2, ns.Raid.Editing())
    ns.Workspace.Changed("groups", ns.Workspace.Refresh)
    T.truthy(drawn <= 1, "the frame that took the value drew " .. drawn)
    T.eq(g.Waiting(), 5, "the second group waits")
    for i = 1, 5 do
        local was = drawn
        g.host:GetScript("OnUpdate")(g.host, 1 / 60)
        T.eq(drawn, was + 1, "frame " .. i)
    end
    T.eq(g.Waiting(), 0)
    local a = picture(g.host)

    -- Back to one while the others wait: none is drawn for a group no longer shown.

    ns.Raid.Set("groups", 1, ns.Raid.Editing())
    ns.Workspace.Changed("groups", ns.Workspace.Refresh)
    ns.Raid.Set("groups", 2, ns.Raid.Editing())
    ns.Workspace.Changed("groups", ns.Workspace.Refresh)
    ns.Raid.Set("groups", 1, ns.Raid.Editing())
    ns.Workspace.Changed("groups", ns.Workspace.Refresh)
    local was = drawn
    turns(g)
    T.eq(drawn, was, "nobody left to draw")
    ns.Raid.Set("groups", 2, ns.Raid.Editing())
    ns.Controls.Dragging, ns.Player.New = real, New
    ns.Workspace.Refresh()
    T.isnil(firstDiff(a, picture(g.host)), "the release draws the same")
end)

T.test("fix1: a drag cut short leaves no member waiting, and the next page is whole", function()
    local _, ns = load()
    ns.WorkspacePreview.FitScale = function() return 1, false end
    for _, how in ipairs({ "another section", "a closed window", "another page" }) do
        open(ns, "party", "General")
        local g = group(ns)
        ns.Workspace.Refresh()
        local was = ns.Party.Settings().width
        local real = ns.Controls.Dragging
        ns.Controls.Dragging = function() return true end
        ns.Party.Set("width", was + 30)
        ns.Workspace.Changed("width", ns.Workspace.Refresh)
        T.eq(g.Waiting(), 3, how .. ": three wait")

        -- The slider never says it was let go.

        if how == "another section" then
            section(ns, "Health")
        elseif how == "a closed window" then
            ns.Workspace.Close()
            open(ns, "party")
        else
            open(ns, "raid")
            open(ns, "party")
        end
        T.eq(g.Waiting(), 0, how .. ": none waits")
        T.isnil(g.host:GetScript("OnUpdate"), how .. ": nothing runs")
        local a = picture(g.host)
        ns.Controls.Dragging = real
        ns.Workspace.Refresh()
        T.isnil(firstDiff(a, picture(g.host)), how .. ": whole")
        ns.Party.Set("width", was)
    end
end)
