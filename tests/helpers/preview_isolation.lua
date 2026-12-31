local stub = require("stub")
local H = require("pu_harness")
local I = require("isolation")
local UI = require("unit_isolation")
local T = rawget(_G, "T")

-- A surface preview touches nothing live (docs/tasks/p3-preview-surfaces.yaml): round every draw, over every
-- control of its page, no live state is read and Daylight UI holds the values it held; and with Settings closed
-- a minute passes as if the page had never been open.

local M = {}

-- Daylight UI's look settings that read or invent something of the player's, on for the test.
local SETTINGS = {
    plates = { { "Nameplates", "mobTarget", true }, { "Nameplates", "pvpIcon", true }, { "Nameplates", "factionIcon", true },
        { "Nameplates", "threatPct", true }, { "Nameplates", "threat", true }, { "Nameplates", "execute", true },
        { "Nameplates", "targetLight", "comet" }, { "Nameplates", "targetStyle", "outline" }, { "Nameplates", "barFx.health.style", "flow" },
        { "Nameplates", "barFx.health.colors", "class" } },
    actionbars = { { "ActionBars", "look.back", true }, { "ActionBars", "look.edge", "class" }, { "ActionBars", "look.borderColor", "class" },
        { "ActionBars", "look.hoverBorderMode", "class" }, { "ActionBars", "look.costs", true }, { "ActionBars", "look.cdGray", true } },
}

-- Daylight UI's tables by region that it only looks a region up in, besides unit_isolation.lua's: nothing walks them.
-- A region in any other list fails the test, since Daylight UI paints it again or asks the game for it.
local KEYED = {}
for _, k in ipairs({ "gaveFile", "gaveFlags", "gaveShadow", "gaveSize", "slotOf", "fontSlot", "fontOf", "flagsOf", "shadowOf", "cutOf", "relaySig",
    "byFill", "shapeOf", "panels" }) do KEYED[k] = true end

-- Its bars it does walk, and has no way to let one go: at a change of style it gives each bar its texture file again
-- (fills, barBack), and works on its bar animations (worn), which rest while Settings is closed.
local BARS = { fills = true, barBack = true, worn = true }

local function styles(line)
    local path = line:gsub(": .*", "")
    if UI.keyed(path) then return true end
    for name in path:gmatch("%^([%w_]+)") do if KEYED[name] or BARS[name] then return true end end

    -- The preview's own zone name keeps its tag's letters. Daylight UI's record of held texts is weak.

    if path:find("^DUI%.Style%.%a+%^heldFonts%.") then return true end

    -- Its record of the texts it made is weak too, and only looked up in (Style.lua FollowDots, 3.5).

    if path:find("^DUI%.Style%.%a+Dots%^own%.") then return true end

    -- A Rich card's layout asks for one look at its tags a frame later, which finds none (Daylight.lua card).

    return line:find("^timer: begun by Daylight UI, Panel%.lua$") ~= nil or path:find("^timer%^p%f[^%w_]") ~= nil
end

-- What Daylight UI hears while Settings is closed: another style, group, role, scale and category.
local function elsewhere(w, n)
    local odd = n % 2 == 1
    for _, s in ipairs({ { "glow", odd and "neon" or "soft" }, { "accent", odd and "gradient" or "class" }, { "cornerPx", 3 + n },
        { "fontScale", 1 + n / 20 }, { "borderColor", odd and "class" or "accent" }, { "barTexture", odd and "glass" or "silk" }, { "scale", odd and 0.9 or 1.1 } }) do
        w.DUI:Set("general", s[1], s[2])
        stub.RunTimers()
    end
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_ENTERING_WORLD" }) do stub.FireEvent(e) end
    if stub.buffs then stub.buffs.Fire("CATEGORIES_CHANGED") end
    for _ = 1, 4 do stub.RunTimers() end
end

-- Values that say nothing of a preview: Daylight UI's counts of its own layouts, what it works out once and keeps
-- (the short names of keys, how wide a digit is in a font, the parts of a setting's path, a look's colors), and the one color it
-- mixes in before each use.
local COUNTS = { "layoutCount", "LayoutCount", "Body.Layout.layouts", "Skin.localRules", "wideDigit^widest", "^partsOf^split",
    "glowPiece^cut", "glowTrail^mix", "^restKept", "^shadowColors",

    -- How many calls of a plugin's hook are under way, back at none.

    "^rec.firing: nil -> 0",

    -- What Daylight UI's tooltip worked out for its texts, forgotten after any setting.

    "sellMemo.gen", "shortGood.gen", "shortMemo.gen",

    -- Which fade group each area is in, listed again after any setting.

    "groupsNow^groupIndex", "slantNow", "^slantDepth", "DUI.Gradients.Invalidate^", "DUI.Gradients.RGB^rgbCache" }

local function counted(line)
    for _, w in ipairs(COUNTS) do if line:find(w, 1, true) then return true end end
    return false
end

local function reset()
    for _, k in ipairs({ "nameplates", "buffs", "actionbars", "tooltip", "infopanel" }) do stub[k] = nil end
end

-- What is colored by the player's class, for every page.
local CLASSED = { { "accent", "classGradient" }, { "borderColor", "class" }, { "shadowColor", "class" }, { "glow", "neon" }, { "glowColor", "class" },
    { "windowTint", "class" } }

local function set(w, id)
    for _, s in ipairs(CLASSED) do w.DUI:Set("general", s[1], s[2]) end
    for _, s in ipairs(SETTINGS[id] or {}) do w.DUI:Set(s[1], s[2], s[3]) end
    w:tick(2)
end

-- The tests of page { id, tab, load, words }.
function M.page(page)
    local id, tab, load = page[1], page[2], page[3]
    local what = id .. " / " .. tab .. (page[4] and ", " .. page[4] or "")

    T.test("preview isolation: " .. what .. ", round every draw", function()
        reset()
        local spy = I.Spy()
        local w = load()
        set(w, id)
        local WPv = w.ns.WorkspacePreview
        local found, draws, roots = {}, 0, {}
        local begin, scale = WPv.FitBegin, WPv.FitScale
        local before
        local function note(line)
            local l = line:gsub(":.*", "")
            found[l] = found[l] or line
        end
        WPv.FitBegin = function(...)
            begin(...)
            if w.ns.Workspace.Window().pageTab.label ~= tab then return end
            roots[w.ns.Workspace.Window().p.frame] = true
            before, draws = I.Snapshot(roots), draws + 1
            spy.on = true
        end
        WPv.FitScale = function(...)
            spy.on = false
            if before then
                for _, line in ipairs(I.Changed(before)) do
                    if not (styles(line) or counted(line)) then note(line) end
                end
                before = nil
            end
            return scale(...)
        end
        w.diff = function() return {} end
        w:whole(id, tab, { { ".", "only what a draw leaves is of interest" } })
        for _, e in ipairs(w:controls()) do
            local o = e.c.o
            if type(o.get) == "function" and type(o.set) == "function" then
                local v = o.get()
                if type(v) == "boolean" then o.set(not v) elseif type(v) == "number" then o.set(v + 1) end
                stub.RunTimers()
            end
        end
        w.ns.Workspace.Preview(true)
        stub.RunTimers()
        WPv.FitBegin, WPv.FitScale = begin, scale
        T.truthy(draws > 3, "it drew: " .. draws)

        -- One list, so a failure names all of it.

        local wrong = {}
        for name, from in pairs(spy.from) do

            -- Daylight UI's builder of a row of points asks for the player's class, and on retail for as many points as the player has.

            local points = name == "UnitClass" and from:find("^Combo%.lua") or name == "UnitPowerMax" and from:find("^ResourceKinds%.lua")
            if not points then wrong[#wrong + 1] = "live read: " .. name .. " from " .. from end
        end
        for _, line in pairs(found) do wrong[#wrong + 1] = "changed: " .. line end
        for path, n in pairs(I.Holding({ [w.ns.Workspace.Window().world.frame] = true })) do
            if not styles(path) then wrong[#wrong + 1] = "holds the preview's: " .. path .. " x" .. n end
        end
        table.sort(wrong)
        T.eq(table.concat(wrong, "\n"), "", "left by a draw")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)

    T.test("preview isolation: " .. what .. ", a minute with Settings closed", function()
        reset()
        local spy = I.Spy()
        local w = load()
        set(w, id)
        w:tick(4)
        local function minute()
            spy.reads, spy.on = {}, true
            w:tick(120)
            spy.on = false
            return I.Reads(spy)
        end
        local alone = minute()
        w:open(id, tab)
        w.ns.Workspace.Preview(true)
        w:tick(4)
        local world = w.ns.Workspace.Window().world.frame
        w.ns.Workspace.Window().p.frame:Hide()
        w:tick(4)
        T.eq(minute(), alone, "live reads in the minute")
        local moving = {}
        for _, d in ipairs(H.OnUpdateFrames()) do
            local f = d.frame
            while f and f ~= world do f = f:GetParent() end
            if f and d.frame:IsVisible() then moving[#moving + 1] = d.src end
        end
        T.eq(table.concat(moving, ", "), "", "frames of the preview still running")

        -- What changes meanwhile passes the preview by: no region of it moves but a bar's texture file, and nothing of
        -- ours asks the game anything.

        local listening = UI.watchers(w.ns)
        local was = UI.drawn(world)
        spy.reads, spy.from, spy.on = {}, {}, true
        elsewhere(w, 1)
        spy.on = false
        local wrong = {}
        for name, from in pairs(spy.from) do if from:find("Workspace") then wrong[#wrong + 1] = "live read: " .. name .. " from " .. from end end
        for _, line in ipairs(UI.moved(was, UI.drawn(world))) do

            -- A shell's own notes of its last layout (laidFrom, geo) hold General's settings table, which changed.

            if line ~= "Texture: __texture" and not line:find(": laidFrom$") and not line:find(": geo$") then wrong[#wrong + 1] = "changed while closed: " .. line end
        end
        T.eq(table.concat(wrong, "\n"), "", "while Settings is closed")
        w:open(id, tab)
        w.ns.Workspace.Window().p.frame:Hide()
        T.eq(UI.watchers(w.ns), listening, "mover watches")
    end)
end

-- What an open page follows is let go as Settings closes: a change on its way draws nothing more, and what the game
-- and Daylight UI tell of later is not heard. Nor does opening the page fill what Daylight UI keeps of the player.
function M.closed(page)
    T.test("preview isolation: " .. page[1] .. " / " .. page[2] .. ", nothing outlives the window", function()
        reset()
        local w = page[3]()
        w:tick(2)
        w.DUI.Threat.Forget()
        local WPv = w.ns.WorkspacePreview
        w:open(page[1], page[2])
        w.ns.Workspace.Preview(true)
        stub.RunTimers()
        for i = 1, 60 do
            local name, v = debug.getupvalue(w.DUI.Threat.IsTank, i)
            if name == "tankCache" and page.cold then T.eq(v, nil, "Daylight UI's own note of the player's role") end
        end
        local shown, heard, drawn = 0, 0, 0
        local again, changed = WPv.Again, WPv.LookChanged
        WPv.LookChanged = function(...) heard = heard + 1; return changed(...) end
        WPv.Again = function(...) drawn = drawn + 1; return again(...) end
        page.change(w)
        shown = heard
        T.truthy(shown > 0, "the open page heard the change")
        w.ns.Workspace.Window().p.frame:Hide()
        for _ = 1, 3 do stub.RunTimers() end
        T.eq(drawn, 0, "a draw on its way when the window closed")
        page.change(w)
        elsewhere(w, 1)
        T.eq(heard, shown, "what was told after it closed")
        T.eq(drawn, 0, "a draw after it closed")
        w:open(page[1], page[2])
        page.change(w)
        T.truthy(heard > shown, "the page opened again hears it")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)
end

return M
