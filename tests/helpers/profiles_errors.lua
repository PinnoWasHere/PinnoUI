local stub = require("stub")
local W = require("profiles_world")

-- A switch between profiles that fails (PenUltimateUI/Settings/Profiles.lua switch): an error raised at each line it runs
-- leaves the settings, the places and the saved profiles as they were, or as the whole switch makes them. An edit that
-- fails saves nothing.

local F = {}

-- Runs f with an error raised as line number stop of Profiles.lua starts. Gives the lines run, each as "P:line".
local function raising(f, stop)
    local seen, busy = {}, false
    jit.off()
    jit.flush()
    debug.sethook(function(_, line)
        local source = debug.getinfo(2, "S").source
        local file = source:find("PenUltimateUI/Settings/Profiles.lua", 1, true) and "P"
        if not file or busy then return end
        seen[#seen + 1] = file .. ":" .. line
        if #seen == stop then
            busy = true
            error("raised at " .. seen[#seen], 0)
        end
    end, "l")
    local ok, err = pcall(f)
    debug.sethook()
    jit.on()
    return seen, ok, err
end

-- The line of text in Profiles.lua, as "P:line".
local function lineOf(text)
    local n = 0
    for line in io.lines(require("pu_harness").ROOT .. "Settings/Profiles.lua") do
        n = n + 1
        if line:find(text, 1, true) then return "P:" .. n end
    end
    error("no line holds " .. text)
end

-- The steps worth raising at: each line's first run, and about twenty of the writes.
local PUT = lineOf("rawset(w[1], w[2], w[3])")
local function steps(seen)
    local first, puts, out = {}, {}, {}
    for i, at in ipairs(seen) do
        if not first[at] then first[at], out[#out + 1] = true, i end
        if at == PUT then puts[#puts + 1] = i end
    end
    for i = 2, #puts, math.ceil(#puts / 20) do out[#out + 1] = puts[i] end
    out[#out + 1] = puts[#puts]
    return out, #puts
end

-- The tables a switch may write to, and a way to put each back.
local function hold(DUI, ns)
    local db, positions, general, mine = ns.mod.db, DUI.DB.Positions(), DUI.DB.General(), W.mine(DUI)
    local was = W.deep({ db = db, positions = positions, general = general, mine = mine })
    local function back(t, from)
        for k in pairs(t) do t[k] = nil end
        for k, v in pairs(W.deep(from)) do t[k] = v end
    end
    local mod = ns.mod
    return function() return W.text({ db, positions, general, mine }) end, function()

        -- An error put on a line that cannot raise, just before a look's read is over, leaves another in its place.

        ns.mod = mod
        back(db, was.db)
        back(positions, was.positions)
        back(general, was.general)
        back(mine, was.mine)
    end
end

local function two(kind)
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("plates.other.nameSize", 21)
    ns.Daylight.SetOwn("minimap.textFont", "AsapCondensed500")
    ns.Meter.Set("main", "rowHeight", 33)
    ns.Daylight.Mover.SetSpot(ns.Layout.MoverKey("player"), 40, 50)
    ns.Daylight.Mover.SetPieceScale(ns.Layout.MoverKey("target"), 1.5)
    T.eq(ns.Profiles.SetKind(W.id(ns, "Default"), kind), true)
    T.truthy((ns.Profiles.Copy(W.id(ns, "Default"), "Other")))
    ns.Daylight.SetOwn("minimap.textFont", "AsapCondensed600")
    ns.Meter.Set("main", "rowHeight", 12)
    ns.Daylight.Mover.SetSpot(ns.Layout.MoverKey("player"), -10, -20)
    return DUI, ns
end

-- An error at each step of a switch to a profile of kind, or of going back from one.
function F.Switching(kind, goBack)
    T.test("profiles: an error at any step of a " .. (goBack and "Go back" or kind) .. " switch leaves the settings before or after it", function()
        local DUI, ns = two(kind)
        if goBack then
            DUI, ns = W.use(DUI, ns, "Other")
            ns.Daylight.SetOwn("minimap.textFont", "AsapCondensed700")
        end
        local db, id = ns.mod.db, W.id(ns, "Other")
        local function run() if goBack then return ns.Profiles.GoBack() end return ns.Profiles.Use(id) end

        -- Only what is saved is under test here. test_profiles_switch turns PenUltimate UI off for real.
        local down
        ns.Daylight.StandDown = function(_, f)
            down = f(ns.mod.db)
            return down
        end
        ns.Daylight.AskReload = function() end
        local random = math.random
        math.random = function() return 7 end
        local read, back = hold(DUI, ns)
        local before = read()
        local seen, ok, err = raising(run)
        T.truthy(ok, tostring(err))
        local after = read()
        T.truthy(after ~= before and db.minimap.textFont == (goBack and "AsapCondensed600" or "AsapCondensed500"), "fixture: the switch changes the settings")

        local list, puts = steps(seen)
        T.truthy(puts > 20, puts .. " writes in the switch")
        local tries, unchanged = 0, 0
        for _, i in ipairs(list) do
            back()
            down = nil
            local at = raising(run, i)
            local now = read()
            T.truthy(now == before or now == after, "between, after an error at step " .. i .. " " .. at[#at])
            if now == before then T.isnil(down, "PenUltimate UI can come back after an error at " .. at[#at]) end
            tries, unchanged = tries + 1, unchanged + (now == before and 1 or 0)
        end
        T.truthy(tries > 100 and unchanged > 80, tries .. " steps, " .. unchanged .. " changed nothing")
        back()
        T.eq((run()), true)
        T.eq(read(), after, "and it works afterwards")
        math.random = random
        stub.errors = {}
    end)
end

-- An error at each step of each edit of the list.
function F.Edits()
    T.test("profiles: an edit that raises at any step saves nothing or all of it", function()
        local DUI, ns = two("full")
        local db, default, other = ns.mod.db, W.id(ns, "Default"), W.id(ns, "Other")
        local read, back = hold(DUI, ns)
        local edits = {
            create = function() return ns.Profiles.Create("New", "full") end,
            copy = function() return ns.Profiles.Copy(default, "New") end,
            rename = function() return ns.Profiles.Rename(default, "New") end,
            delete = function() return ns.Profiles.Delete(other) end,
            kind = function() return ns.Profiles.SetKind(other, "look") end,
        }
        local random = math.random
        math.random = function() return 7 end        -- a new profile's id, the same in every run
        for name, run in pairs(edits) do
            back()
            local before = read()
            local seen = raising(run)
            local after = read()
            T.truthy(after ~= before, name .. " saves something")
            for _, i in ipairs((steps(seen))) do
                back()
                local at = raising(run, i)
                local now = read()
                T.truthy(now == before or now == after, name .. " half saved after an error at " .. at[#at])
            end
        end
        math.random = random
        T.eq(db, ns.mod.db)
        stub.errors = {}
    end)
end

return F
