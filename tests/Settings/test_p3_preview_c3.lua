local stub = require("stub")

-- The target of target's, focus's and pet's Settings previews (docs/tasks/p3-preview-c3.yaml;
-- D15: every module has a preview, live while a slider moves). Each is a private instance on
-- Study 042-A's fixture: no events, no secure button, no read of the live unit, no store write,
-- and the live frame untouched.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- The live units carry names and health no fixture has, so a preview that read them would show.
local LIVE = {
    targettarget = { name = "Livetot", class = "WARRIOR", isPlayer = true, health = 100, maxHealth = 1000, pct = 10,
        power = 5, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 12, reaction = 2, guid = "Player-1-0000LIVE1" },
    focus = { name = "Livefocus", class = "ROGUE", isPlayer = true, health = 100, maxHealth = 1000, pct = 10,
        power = 5, maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 12, reaction = 2, guid = "Player-1-0000LIVE2" },
    pet = { name = "Livepet", isPlayer = false, health = 100, maxHealth = 1000, pct = 10, power = 5, maxPower = 100,
        powerType = 2, powerToken = "FOCUS", level = 12, reaction = 5, guid = "Pet-0-1-1-1-1-0000LIVEPET" },
}

local INSTANCE = { targettarget = "TargetTarget", focus = "Focus", pet = "Pet" }
local MODULES = { "targettarget", "focus", "pet" }

-- PenUltimate UI after login at 5120 x 1440, UI scale 0.64, the Target on a live target. o.on: the
-- secondary frames turned on and applied (each has a live unit then); o.saved: the saved
-- variables to load.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        if o.saved then _G.DaylightUIDB = o.saved end
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = true
    ns.Player.Apply()
    stub.units.target = { name = "Dark Iron Sapper", isPlayer = false, health = 64, maxHealth = 100, pct = 64,
        level = 58, reaction = 2, guid = "Creature-0-1-1-1-1-0000SAPPER" }
    ns.Player.Target.Apply()
    for _, m in ipairs(o.on or {}) do
        stub.units[m] = LIVE[m]
        ns.mod.db[m].enabled = true
        ns.Player[INSTANCE[m]].Apply()
    end
    return DUI, ns
end

local function plain(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in next, v do c[k] = plain(x) end
    return c
end

local function dump(v)
    if type(v) ~= "table" then return type(v) == "number" and ("%.6f"):format(v) or tostring(v) end
    local keys = {}
    for k in next, v do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- The paths where a and b (plain tables) differ, but the Settings window's own saved view.
local function diff(a, b, at, out)
    out = out or {}
    at = at or ""
    if type(a) ~= "table" or type(b) ~= "table" then
        if dump(a) ~= dump(b) then out[#out + 1] = at end
        return out
    end
    local keys = {}
    for k in next, a do keys[k] = true end
    for k in next, b do keys[k] = true end
    for k in pairs(keys) do
        if k ~= "workspace" then diff(a[k], b[k], at .. "." .. tostring(k), out) end
    end
    return out
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

-- The control labelled label on the open module's section named tab.
local function find(ns, tab, label)
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        if b.text:GetText() == tab then b:GetScript("OnClick")(b) end
    end
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

local function preview(ns) return ns.Workspace.PreviewOf().instance() end
local function band(ns) return ns.Workspace.Window().inputs end
local function click(b) b:GetScript("OnClick")(b) end

-- The preview frame's drawn width in whole px.
local function px(ns, p) return math.floor(ns.Geometry.SizePx(p.Frame().frame) + 0.5) end

-- == Each draws ==

T.test("C3: the target of target, focus and pet each draw a preview, the column's unit inputs with it", function()
    local _, ns = load({ on = MODULES })
    local names = { targettarget = "Pinno Ashford", focus = "Frostweaver Hale", pet = "Duskfang" }
    if DaylightUI.IS_RETAIL then for m, name in pairs(names) do names[m] = name:match("^%S+") end end      -- no family names there
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local win = ns.Workspace.Window()
        local p = preview(ns)
        T.truthy(p and p.Frame(), m .. ": a preview instance")
        local f = p.Frame()
        T.truthy(f.frame:IsShown(), m .. ": shown")
        T.truthy(f.frame ~= (ns.Player[INSTANCE[m]].Frame() or {}).frame, m .. ": not the live frame")
        T.eq(select(2, p.stage.host:GetPoint(1)), win.specimen, m .. ": placed in the world")
        T.eq(stub.Text(f.text.percent), "74%", m .. ": Combat, 059-J's 74")
        local name = f.rail and f.rail.name and f.rail.name:IsShown() and f.rail.name:GetText() or stub.Text(f.text.name)
        T.eq(name, names[m], m .. ": 042-A's fixture name")
        T.eq((win.inputs.note:GetText():find(ns.WorkspacePreview.NOTE.unit, 1, true)), 1, m .. ": the unit note")
        T.truthy(win.inputs.health.frame:IsShown() and win.inputs.hit.frame:IsShown(), m .. ": states, Hit and Heal")

        -- Every section shows the same preview.
        for _, b in ipairs(T.sections(win)) do
            b:GetScript("OnClick")(b)
            T.truthy(preview(ns) == p and f.frame:IsShown(), m .. " / " .. b.text:GetText() .. ": the preview")
            T.truthy(win.inputs.note:GetText() ~= ns.WorkspacePreview.NOTE.none, m .. ": never 'no preview'")
        end
        ns.Workspace.Close()
    end
end)

T.test("C3: the class picker on the target of target and the focus; the pet has none", function()
    local _, ns = load()
    for _, case in ipairs({ { "targettarget", "DRUID" }, { "focus", "MAGE" } }) do
        ns.Workspace.Open(case[1])
        local b, p = band(ns), preview(ns)
        T.truthy(b.class.frame:IsShown(), case[1] .. ": Class")
        T.eq(p.ClassToken(), case[2], case[1] .. ": the fixture's own class on Your class")
        ns.Controls.Set(b.class, "ROGUE")
        T.eq(p.ClassToken(), "ROGUE", case[1])
        T.eq(select(4, p.Resource()), "ENERGY", case[1] .. ": a rogue's energy")
        ns.Controls.Set(b.class, "own")
        T.eq(p.ClassToken(), case[2], case[1])
        ns.Workspace.Close()
    end
    ns.Workspace.Open("pet")
    local b = band(ns)
    T.falsy(b.class.frame:IsShown(), "a pet has no class to pick")
    T.truthy(b.note:GetText():find("A fixture pet, never your own.", 1, true), "its note says whose it is")
    ns.Workspace.Close()
end)

T.test("C3: the focus draws its threat stroke and sample cast; the pet its happiness", function()
    local _, ns = load()
    ns.Workspace.Open("focus")
    local p = preview(ns)
    local f = p.Frame()
    T.truthy(f.aggro and f.aggro.layer:IsShown(), "the fixture's aggro stroke")
    T.truthy(p.cast and p.cast.holder:IsShown(), "the sample cast")
    ns.Workspace.Close()

    ns.Workspace.Open("pet")
    local cue
    for _, part in ipairs(preview(ns).Parts()) do if part.Cue then cue = part.Cue() end end
    T.truthy(cue and cue:IsShown(), "the happiness cue")
    ns.Workspace.Close()
end)

T.test("C3: Health states, Hit and Heal move each preview", function()
    local _, ns = load()
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local b = band(ns)
        local function pct() return stub.Text(preview(ns).Frame().text.percent) end
        ns.Controls.Set(b.health, "low")
        T.eq(pct(), "25%", m)
        click(b.hit.hit)
        T.eq(pct(), "5%", m .. ": Hit")
        click(b.heal.hit)
        T.eq(pct(), "25%", m .. ": Heal")
        ns.Workspace.Close()
    end
end)

T.test("C3: a module that is off draws its preview dimmed", function()
    local _, ns = load()
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local win = ns.Workspace.Window()
        T.truthy(preview(ns).Frame().frame:IsShown(), m .. ": drawn while off")
        T.eq(win.specimen:GetAlpha(), ns.Workspace.OFF.alpha, m .. ": dimmed")
        T.eq((win.inputs.note:GetText():find(ns.WorkspacePreview.NOTE.off, 1, true)), 1, m)
        ns.Workspace.Close()
    end
end)

-- The target of target's, focus's and pet's preview width (px) with the window's own room,
-- the preview ceiling pinned at ceil.
local function widthAt(m, ceil)
    local _, ns = load({ on = MODULES })
    local was = ns.Workspace.PREVIEW_CEIL
    ns.Workspace.PREVIEW_CEIL = ceil
    ns.Workspace.Open(m)
    for _ = 1, 4 do stub.RunTimers() end
    local w = px(ns, preview(ns))
    ns.Workspace.Close()
    ns.Workspace.PREVIEW_CEIL = was
    return w
end

-- Focus is not raised: a slider that changes its own footprint only finished its resize on
-- release once it could grow, and several of its sliders crossed their Lua-instruction budget
-- at the larger scale (owner, 2026-12-31; test_live_drag_j/_s, the build thread's slider
-- budgets). It stays at native size until that is fixed.
T.test("C3: targettarget and pet grow past their native size to use the window's room; focus stays native", function()
    for _, m in ipairs({ "targettarget", "pet" }) do
        local native, grown = widthAt(m, 1), widthAt(m, 1.5)
        T.truthy(grown > native, m .. ": " .. grown .. " > " .. native)
        T.truthy(grown <= native * 1.5 + 1, m .. ": " .. grown .. " holds at the ceiling")
    end
    local native, grown = widthAt("focus", 1), widthAt("focus", 1.5)
    T.eq(grown, native, "focus: stays native")
end)

-- == Live while sliding ==

-- A real drag of slider c: pressed where its value v0 sits, moved one frame per value of values
-- (each stored as it is passed, D15), then released. seen() runs after each moved frame.
local function drag(c, v0, values, seen)
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local o = c.o
    local function at(v) stub.cursorPos = { (100 + (v - o.min) / (o.max - o.min) * 200) * c.hit:GetEffectiveScale(), 500 } end
    local down = rawget(_G, "IsMouseButtonDown")
    local held = true
    _G.IsMouseButtonDown = function() return held end
    at(v0)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    local out = {}
    for i, v in ipairs(values) do
        at(v)
        c.hit:GetScript("OnUpdate")(c.hit, 1 / 60)
        out[i] = seen and seen() or nil
    end
    held = false
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    _G.IsMouseButtonDown = down
    return out
end

local function hold(c, values, seen) return drag(c, c.o.get(), values, seen) end

local function cases(ns)
    local P = ns.Player
    return {
        { "targettarget", "General", "Width (px)", { 140, 150, 160, 170 }, P.TargetTarget },
        { "focus", "General", "Width (px)", { 220, 230, 240, 250 }, P.Focus },
        { "pet", "General", "Width (px)", { 150, 160, 170, 180 }, P.Pet },
    }
end

T.test("C3: a held width slider moves each preview at every step, saved store or none", function()
    for _, on in ipairs({ false, true }) do
        local _, ns = load({ on = on and MODULES or nil })
        for _, c in ipairs(cases(ns)) do
            local m, tab, label, values = c[1], c[2], c[3], c[4]
            ns.Workspace.Open(m)
            local slider = find(ns, tab, label)
            T.truthy(slider, m .. ": " .. label)
            local p = preview(ns)
            local before = px(ns, p)
            local seen = hold(slider, values, function() return px(ns, p) end)
            local what = ("%s %s (%s)"):format(m, label, on and "saved, live frame on" or "nothing saved")
            T.truthy(seen[1] ~= before, what .. ": the first step draws")
            for i = 2, #seen do
                T.truthy(seen[i] > seen[i - 1], ("%s: step %d draws wider, %d after %d"):format(what, i, seen[i], seen[i - 1]))
            end
            ns.Workspace.Close()
        end
    end
end)

T.test("C3: a held paint slider repaints each preview at every step", function()
    local _, ns = load()
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local slider = find(ns, "Text", "Percent size (px)")
        T.truthy(slider, m)
        local fs = preview(ns).Frame().text.percent
        local seen = hold(slider, { 10, 12, 14, 16 }, function() return select(2, fs:GetFont()) end)
        for i = 2, #seen do
            T.truthy(seen[i] > seen[i - 1], ("%s: step %d draws larger, %s after %s"):format(m, i, tostring(seen[i]),
                tostring(seen[i - 1])))
        end
        ns.Workspace.Close()
    end
end)

T.test("C3: a held slider released where it began writes nothing, and the preview draws the value again", function()
    local _, ns = load()
    local saved = plain(_G.DaylightUIDB)
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local slider = find(ns, "General", "Width (px)")
        local p = preview(ns)
        local v0 = slider.o.get()
        local before = px(ns, p)
        local seen = drag(slider, v0, { v0 + 40, v0 }, function() return px(ns, p) end)
        T.truthy(seen[1] > before, m .. ": held wider")
        T.eq(px(ns, p), before, m .. ": back as it was")
        T.isnil(ns.Player[INSTANCE[m]].Saved(), m .. ": no store made")
        ns.Workspace.Close()
    end
    T.eq(table.concat(diff(saved, plain(_G.DaylightUIDB)), " "), "", "nothing written")
end)

-- == Isolation ==

T.test("C3: no preview reads the live unit, registers an event or takes a secure template", function()
    local made = {}
    local was = _G.CreateFrame
    local _, ns = load({ on = MODULES })
    _G.CreateFrame = function(kind, name, parent, template, ...)
        local f = was(kind, name, parent, template, ...)
        made[f] = template or false
        return f
    end
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local p = preview(ns)
        local f = p.Frame()
        T.eq(stub.Text(f.text.percent), "74%", m .. ": the fixture's health, not the live 10%")
        stub.units[m].health, stub.units[m].pct = 900, 90
        click(band(ns).hit.hit)
        T.eq(stub.Text(f.text.percent), "54%", m .. ": still the fixture's")
        T.truthy(not p.IsPlayer() == (m == "pet"), m .. ": the fixture's player flag")
        local level = p.Frame().text.level
        if level and level:IsShown() then T.truthy(level:GetText() ~= "12", m .. ": not the live level") end

        -- Every frame of the preview: no event, no template.
        local function walk(fr)
            if type(fr) ~= "table" then return end
            T.falsy(next(fr.__events or {}), m .. ": an event registered on a preview frame")
            T.falsy(next(fr.__unitEvents or {}), m .. ": a unit event registered on a preview frame")
            T.falsy(made[fr], m .. ": a template on a preview frame: " .. tostring(made[fr]))
            for _, kid in ipairs({ fr:GetChildren() }) do walk(kid) end
        end
        walk(f.frame)
        walk(f.events)
        T.falsy(f.pollDriver, m .. ": no poll")
        T.falsy(f.rangeDriver, m .. ": no range read")
        ns.Workspace.Close()
    end
    _G.CreateFrame = was
end)

T.test("C3: no preview draw, input or held slider asks the game about the live unit", function()

    -- The units are there and the frames off, so no live frame asks about them either.

    local _, ns = load()
    for m, u in pairs(LIVE) do stub.units[m] = u end
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local b = band(ns)
        local slider = find(ns, "Text", "Percent size (px)")
        local asked, kept = {}, {}
        for k, fn in pairs(_G) do
            if type(k) == "string" and k:find("^Unit") and type(fn) == "function" then
                kept[k] = fn
                _G[k] = function(u, ...)
                    if u == m then asked[#asked + 1] = k .. "\n" .. debug.traceback("", 2):sub(1, 900) end
                    return fn(u, ...)
                end
            end
        end
        for _, h in ipairs({ "full", "low", "combat" }) do ns.Controls.Set(b.health, h) end
        click(b.hit.hit)
        click(b.heal.hit)
        if b.class.frame:IsShown() then ns.Controls.Set(b.class, "PRIEST") end

        -- The held frames and the preview count. The release refreshes the page's controls, whose
        -- color defaults read the live unit as on any page draw.
        local held
        hold(slider, { 10, 12 }, function() held = #asked end)
        for i = #asked, held + 1, -1 do asked[i] = nil end
        ns.Workspace.Preview()
        for k, fn in pairs(kept) do _G[k] = fn end
        T.eq(table.concat(asked, ", "), "", m .. ": game reads of the live unit")
        ns.Workspace.Close()
    end
end)

T.test("C3: no preview draw or input writes a store or touches a live frame", function()
    local _, ns = load({ on = MODULES })

    -- Building a page reads each mover's lock, which Daylight UI keeps (general.frameLocks); the
    -- snapshot is taken after every page was built once.

    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        for _, tab in ipairs(T.sections(ns.Workspace.Window())) do tab:GetScript("OnClick")(tab) end
        ns.Workspace.Close()
    end
    local saved = plain(_G.DaylightUIDB)
    local calls, kept = {}, {}
    for _, m in ipairs(MODULES) do
        local live = ns.Player[INSTANCE[m]]
        kept[live] = {}
        for _, name in ipairs({ "Refresh", "Layout", "Apply", "Colors", "Health", "Power", "Flash", "Redraw", "Threat" }) do
            local fn = live[name]
            kept[live][name] = fn
            live[name] = function(...)
                calls[#calls + 1] = m .. "." .. name
                return fn(...)
            end
        end
    end
    for _, m in ipairs(MODULES) do
        ns.Workspace.Open(m)
        local b = band(ns)
        for _, tab in ipairs(T.sections(ns.Workspace.Window())) do tab:GetScript("OnClick")(tab) end
        for _, s in ipairs({ "dark", "bright", "mid" }) do ns.Controls.Set(b.scene, s) end
        if b.class.frame:IsShown() then
            for _, c in ipairs({ "ROGUE", "WARRIOR", "own" }) do ns.Controls.Set(b.class, c) end
        end
        for _, h in ipairs({ "full", "low", "combat" }) do ns.Controls.Set(b.health, h) end
        click(b.hit.hit)
        click(b.heal.hit)
        ns.Workspace.Close()
    end
    for live, fns in pairs(kept) do
        for name, fn in pairs(fns) do live[name] = fn end
    end
    T.eq(table.concat(calls, ", "), "", "the live frames")
    T.eq(table.concat(diff(saved, plain(_G.DaylightUIDB)), " "), "", "no store written")
end)

T.test("C3: inputs start over when Settings closes", function()
    local _, ns = load()
    ns.Workspace.Open("focus")
    ns.Controls.Set(band(ns).class, "WARLOCK")
    ns.Controls.Set(band(ns).health, "low")
    ns.Workspace.Close()
    ns.Workspace.Open("focus")
    T.eq(stub.Text(preview(ns).Frame().text.percent), "74%")
    T.eq(preview(ns).ClassToken(), "MAGE")
    ns.Workspace.Close()
end)
