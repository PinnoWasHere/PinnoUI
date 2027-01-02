local stub = require("stub")

-- A fight starting under a held Settings gesture (docs/tasks/bug-focus-combat-drag.yaml). A
-- unit's page reads a detached copy of its settings until the store is filled; the fight's
-- events must not rebuild that copy under the gesture. The gesture ends with the value the
-- player last set, or the start value on a cancel, in the store the live frame reads, and stores
-- exactly what the same gesture stores outside a fight. Shared by test_combat_drag_<file>.lua,
-- each registering its own cases (register), so each file stays inside its CPU budget.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local UNITS = {
    target = { name = "Dark Iron Sapper", isPlayer = false, health = 64, maxHealth = 100, pct = 64, level = 58,
        reaction = 2, guid = "Creature-0-1-1-1-1-0000SAPPER" },
    targettarget = { name = "Livetot", class = "WARRIOR", isPlayer = true, health = 100, maxHealth = 1000, pct = 10,
        power = 5, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 12, reaction = 2, guid = "Player-1-0000LIVE1" },
    focus = { name = "Livefocus", class = "ROGUE", isPlayer = true, health = 100, maxHealth = 1000, pct = 10,
        power = 5, maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 12, reaction = 2, guid = "Player-1-0000LIVE2" },
    pet = { name = "Livepet", isPlayer = false, health = 100, maxHealth = 1000, pct = 10, power = 5, maxPower = 100,
        powerType = 2, powerToken = "FOCUS", level = 12, reaction = 5, guid = "Pet-0-1-1-1-1-0000LIVEPET" },
}

-- Each page: its instance (nil for Party) and the slider the gesture drags (the first live one
-- when nil; the Player's and Target's width is a stepper).
local PAGES = {
    { "focus", "Focus", "Width (px)" },
    { "targettarget", "TargetTarget", "Width (px)" },
    { "pet", "Pet", "Width (px)" },
    { "target", "Target" },
    { "player", "Production" },
    { "party", nil, "Width" },
}

-- The store states a page meets: none saved; one saved this session has not filled (a detached
-- copy, the review's w = 175); the live frame on, its store filled.
local STATES = { "none", "saved", "live" }

-- PenUltimate UI after login; the Target page opened and closed first, as the review did.
local function load(m, inst, state)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    for k, u in pairs(UNITS) do stub.units[k] = u end
    if state == "saved" and inst then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances[ns.Player[inst].key] = { w = 175 }
    elseif state == "live" and inst then
        ns.mod.db[m].enabled = true
        ns.Player[inst].Apply()
    end
    ns.Workspace.Open("target")
    ns.Workspace.Close()
    return DUI, ns
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

-- The first live control of kind on the open page labelled label (any label when nil), section
-- by section.
local function find(ns, kind, label)
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.kind == kind and (label == nil or labelOf(c) == label)
                    and not (c.o.disabled and c.o.disabled()) then
                    return c
                end
            end
        end
    end
end

-- A plain copy of v, the Settings window's own saved view left out.
local function plain(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in next, v do
        if k ~= "workspace" then c[k] = plain(x) end
    end
    return c
end

-- Every path whose value differs between a and b.
local function diff(a, b, at, out)
    out = out or {}
    at = at or ""
    if type(a) ~= "table" or type(b) ~= "table" then
        if type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-9 then return out end
        if a ~= b then out[#out + 1] = at end
        return out
    end
    local keys = {}
    for k in next, a do keys[k] = true end
    for k in next, b do keys[k] = true end
    for k in pairs(keys) do diff(a[k], b[k], at .. "." .. tostring(k), out) end
    table.sort(out)
    return out
end

-- A real drag of slider c from where it sits, one frame per value; fight[i] runs after frame i.
local function drag(c, values, fight)
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local o = c.o
    local function at(v) stub.cursorPos = { (100 + (v - o.min) / (o.max - o.min) * 200) * c.hit:GetEffectiveScale(), 500 } end
    local down = rawget(_G, "IsMouseButtonDown")
    local held = true
    _G.IsMouseButtonDown = function() return held end
    at(o.get())
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    for i, v in ipairs(values) do
        at(v)
        c.hit:GetScript("OnUpdate")(c.hit, 1 / 60)
        if fight and fight[i] then fight[i]() end
    end
    held = false
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    _G.IsMouseButtonDown = down
end

-- Runs gesture(ns, c) on page m in state, in a fight from its middle or not; returns what it
-- stored (the saved variables' paths that changed), what the gesture returns and the plugin.
local function run(page, state, fighting, gesture)
    local m, inst, label = page[1], page[2], page[3]
    local _, ns = load(m, inst, state)
    ns.Workspace.Open(m)
    local before = plain(_G.DaylightUIDB)
    local value = gesture(ns, m, label, fighting and function() stub.EnterCombat() end or nil)
    if fighting then stub.LeaveCombat() end
    local stored = table.concat(diff(before, plain(_G.DaylightUIDB)), " ")
    ns.Workspace.Close()
    return stored, value, ns
end

local function slide(values, at)
    return function(ns, _, label, fight)
        local c = find(ns, "slider", label)
        T.truthy(c, tostring(label))
        local v0 = c.o.get()
        local steps = {}
        for i, d in ipairs(values) do steps[i] = math.max(c.o.min, math.min(c.o.max, v0 + d)) end
        drag(c, steps, fight and { [at] = fight } or nil)
        return { shown = c.o.get(), want = steps[#steps], v0 = v0, c = c }
    end
end

local function name(page, state, what) return ("%s (%s): %s"):format(page[1], state, what) end

-- The live store's width in the slider's px, or nil with no store.
local function liveWidth(ns, page)
    local I = ns.Player[page[2]]
    return I.Saved() and I.Settings().w * ns.Player.REF or nil
end

-- What a gesture that ends where it began stores: nothing. Party keeps an empty store table
-- made by its first write, in a fight or not (outside this task).
local function nothing(page, calm) return page[1] == "party" and calm or "" end

-- Each case registers its test (register).
local CASES = {}

-- == A drag across a fight's start ==

CASES.last = function() T.test("combat drag: a drag across a fight's start stores the value the player last set, as outside a fight", function()
    for _, page in ipairs(PAGES) do
        for _, state in ipairs(STATES) do
            if page[2] or state == "none" then
                local gesture = slide({ 40, 114, 90 }, 2)
                local calm = run(page, state, false, gesture)
                local stored, v, ns = run(page, state, true, gesture)
                T.eq(v.shown, v.want, name(page, state, "the slider shows the last value set"))
                T.eq(stored, calm, name(page, state, "stores what the same drag stores outside a fight"))
                if page[3] == "Width (px)" then
                    T.near(liveWidth(ns, page), v.want, 1e-6, name(page, state, "the live store holds it"))
                end
            end
        end
    end
end) end

CASES.back = function() T.test("combat drag: a drag across a fight's start that ends where it began stores nothing", function()
    for _, page in ipairs(PAGES) do
        for _, state in ipairs(STATES) do
            if page[2] or state == "none" then
                local gesture = slide({ 40, 114, 90, 0 }, 2)
                local calm = run(page, state, false, gesture)
                local stored, v = run(page, state, true, gesture)
                T.eq(v.shown, v.v0, name(page, state, "the slider is back on its start"))
                T.eq(stored, nothing(page, calm), name(page, state, "nothing stored"))
            end
        end
    end
end) end

-- == A color picker across a fight's start, then Cancel ==

CASES.cancel = function() T.test("combat drag: a color picked across a fight's start, then cancelled, stores nothing", function()
    for _, page in ipairs(PAGES) do
        for _, state in ipairs(STATES) do
            if page[2] or state == "none" then
                local calm = page[1] == "party" and run(page, state, false, slide({ 40, 0 }, 1)) or ""
                local stored = run(page, state, true, function(ns, _, _, fight)
                    local c = find(ns, "swatch")
                    T.truthy(c, page[1] .. ": a swatch")
                    local change, close
                    ns.Daylight.OpenColorPicker = function(_, onChange, onClose)
                        change, close = onChange, onClose
                        return true
                    end
                    local start = c.o.get()
                    c.hit:GetScript("OnClick")(c.hit)
                    change({ 0.1, 0.9, 0.2 })
                    fight()
                    change({ 0.3, 0.2, 0.8 })
                    change({ start[1], start[2], start[3] })
                    close()
                    for i = 1, 3 do
                        T.near(c.o.get()[i], start[i], 1e-4, name(page, state, "the color is back"))
                    end
                end)
                T.eq(stored, nothing(page, calm), name(page, state, "nothing stored"))
            end
        end
    end
end) end

-- == The cause: building a unit's tables adds no key ==

-- Player.keysAdded counts keys added to the shared defaults. A unit's built defaults are a copy;
-- building one (the Target preview's fight cue does) must not count, or every other unit's
-- detached copy is made again under a held gesture.
CASES.keys = function() T.test("combat drag: building every unit's tables and a fight's start leave Player.keysAdded as it was", function()
    local _, ns = load("focus", "Focus", "none")
    local P = ns.Player
    local at = P.keysAdded
    for _, u in pairs(P.UNITS) do
        u.builtAt = nil
        P.Tables(u)
    end
    T.eq(P.keysAdded, at, "building the tables again added nothing")
    ns.Workspace.Open("focus")
    local copy = P.Focus.Settings()
    stub.EnterCombat()
    T.eq(P.keysAdded, at, "the fight added nothing")
    T.eq(P.Focus.Settings(), copy, "the page reads the same copy")
    stub.LeaveCombat()
    ns.Workspace.Close()
end) end

return { register = function(...) for _, k in ipairs({ ... }) do CASES[k]() end end }
