local stub = require("stub")
local H = require("pu_harness")

-- Daylight UI's own quest checks, run with PenUltimate UI loaded and every quest surface dressed
-- (docs/tasks/p3-quests.yaml, "native function identical"). Each of Daylight UI's loads becomes a
-- PenUltimate UI load on the pinned Daylight UI version (tests/pin.lua) with the windows on, so the
-- clicks, folding, sorting, searching, the footer's actions, the tracker's clicks and drag and the
-- card run under PenUltimate UI's dressing and must answer as Daylight UI's own tests expect.
--
-- stub.Load is swapped only while one of these checks runs, and put back after it, so a later
-- file in the same process loads as it always does.

local N = {}

-- The counts of the run now (N.run): each run counts its own loads, so one file's loads never
-- answer for another's.
local counts

local QUEST_HOOKS = { "qlist", "qpage", "qrow", "qhover", "qdim", "qbox", "qcard", "qlight" }
local QUEST_PAINTS = { "questrow", "questitem" }

-- Whether every quest surface dresses on this load: the windows on, each quest hook still
-- hearing and each quest paint running.
local function allDressed(DUI, ns)
    if ns.Windows.State() ~= "on" then return false end
    local hooks, paints = ns.Windows.QuestHooks(), ns.Windows.QuestPaints()
    for _, name in ipairs(QUEST_HOOKS) do
        local h = hooks[name]
        if type(h) ~= "table" or h.dead == true or ns.Daylight.Windows.Detached(h) then return false end
    end
    for _, kind in ipairs(QUEST_PAINTS) do
        if type(paints[kind]) ~= "table" or not DUI.APIReport.Painting(kind) then return false end
    end
    return true
end

local original

local function dressed(opts)
    opts = opts or {}
    local before = opts.before
    local load = {}
    for k, v in pairs(opts) do load[k] = v end
    load.module = true
    load.before = function()
        stub.addonMeta.DaylightUI = { Version = H.PIN.version }
        if before then before() end
    end
    local DUI, ns, UF = stub.LoadPlugin(load)
    if ns.Daylight.SetOwn("windows.enabled", true) then stub.RunTimers() end

    -- A load that logs in later (login = false) has no Quests module yet: it dresses once the
    -- check fires PLAYER_LOGIN, which these counts do not wait for.

    if opts.login ~= false and counts then
        counts.loads = counts.loads + 1
        if allDressed(DUI, ns) then counts.dressed = counts.dressed + 1 end
    end
    N.ns = ns
    return DUI, UF
end

-- stub.LoadPlugin calls stub.Load itself: inside it, the plain load runs.
local function dressing(opts)
    stub.Load = original
    local ok, DUI, UF = pcall(dressed, opts)
    stub.Load = dressing
    if not ok then error(DUI, 0) end
    return DUI, UF
end

-- fn run with Daylight UI's loads dressed and counted in c, stub.Load put back after it whatever
-- happens.
local function within(fn, c)
    return function()
        original = stub.Load
        stub.Load = dressing
        counts = c
        local ok, trace = xpcall(fn, debug.traceback)
        counts = nil
        stub.Load = original
        if not ok then error(trace, 0) end
    end
end

-- The check names in Daylight UI's tests/<name>.lua.
local function names(name)
    local f = assert(io.open(H.DUI_TESTS .. name .. ".lua", "r"))
    local text = f:read("*a")
    f:close()
    local out = {}
    for title in text:gmatch('T%.test%("([^"]+)"') do out[#out + 1] = title end
    return out
end

-- Runs Daylight UI's tests/<name>.lua dressed. keep(title) picks the checks to run; skip lists
-- checks left out with the reason each is (a look PenUltimate UI changes on purpose).
function N.run(name, keep, skip)
    local left = {}
    for _, title in ipairs(names(name)) do
        if skip[title] or not keep(title) then left[#left + 1] = title end
    end
    local c = { loads = 0, dressed = 0 }
    local register = T.test
    T.test = function(title, fn) register(title, within(fn, c)) end
    local ok, err = pcall(H.daylightChecks, name, { skip = left })
    T.test = register
    if not ok then error(err, 0) end
    T.test(name .. " dressed: every load dressed every quest surface", function()
        T.truthy(c.loads > 0, "this run's loads ran")
        T.eq(c.dressed, c.loads, "each of this run's loads dressed every quest surface")
    end)
    T.test(name .. " dressed: stub.Load is the plain one again", function()
        T.truthy(stub.Load ~= dressing, "put back")
    end)
end

N.allDressed = allDressed

return N
