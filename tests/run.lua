-- PenUltimate UI's test runner. From the repo root:
--
--   luajit tests/run.lua                      every test file
--   luajit tests/run.lua grammar              files whose name holds "grammar"
--   luajit tests/run.lua --par                every file in its own process, a few at a time
--   luajit tests/run.lua --par --quick        the same without the sweeps, while you work
--   luajit tests/run.lua --par --only test_a test_b   exactly these files
--   luajit tests/run.lua --one test_a         one file (each --par process runs this)
--
-- More than a few files always run as --par: in one process their memory adds up to tens of GB.
-- A file starts only when the PC has memory for it, and waits in line until then (tests/memory.lua).
--
-- The fake game is Daylight UI's, loaded from a checkout at the tag in tests/pin.lua
-- (see tests/pu_harness.lua and CONTRIBUTING.md). The game's own UI code the fake game
-- runs comes from `python tools/fetch_blizzard.py`.
--
-- Test files are test_*.lua in tests/ and its folders, and tests/repro/*.lua. A test file calls
-- T.test(name, fn); fn fails by raising an error, usually through one of the T
-- checks below. A run ends with "<n> passed, <n> failed".
--
-- The sweeps try every setting or every combination of settings, and take a large share of the
-- suite's time. They are the files in tests/Sweeps/ and tests/Parity/. Only --quick leaves them
-- out: a release and a pull request run every file.

local ON_WINDOWS = package.config:find("\\", 1, true) == 1
local ROOT = rawget(_G, "PU_ROOT") or ""
local EXTRA = rawget(_G, "PU_EXTRA_TESTS")
if arg and not arg[0] then
    io.write("FAIL the options were lost: run luajit tests/run.lua <options>, without -e \"arg={}\"\n")
    os.exit(2)
end
local SELF = arg and arg[0] or "tests/run.lua"
local Memory = assert(loadfile(ROOT .. "tests/memory.lua"))()

-- A file over this many CPU seconds fails a --par run, so a slow file is split
-- before it sets the pace of the whole run. PENULTIMATEUI_FILE_BUDGET changes it (CI runners
-- are slower than a desktop).
local FILE_BUDGET = tonumber(os.getenv("PENULTIMATEUI_FILE_BUDGET") or "") or 60

-- == Windows: CPU time, and a machine-wide cap on test processes ==

local ffi
local function kernel32()
    if ffi then return ffi end
    ffi = require("ffi")
    ffi.cdef [[
        void *CreateMutexA(void *security, int initialOwner, const char *mutexName);
        uint32_t WaitForSingleObject(void *object, uint32_t timeoutMs);
        uint32_t WaitForMultipleObjects(uint32_t n, void *const *objects, int waitAll, uint32_t timeoutMs);
        int ReleaseMutex(void *mutex);
        void *GetCurrentProcess(void);
        int GetProcessTimes(void *proc, uint64_t *creation, uint64_t *exit, uint64_t *kernelTime, uint64_t *userTime);
        typedef struct { uintptr_t mask; int relationship; uint64_t rest[2]; } PU_LOGICAL_PROCESSOR;
        int GetLogicalProcessorInformation(PU_LOGICAL_PROCESSOR *buffer, uint32_t *length);
        int SetProcessAffinityMask(void *proc, uintptr_t mask);
    ]]
    return ffi
end

-- The affinity mask of each physical core, last core first. Core 0 carries most system work,
-- so the busiest slot takes the last core.
--
-- A --par test process runs pinned to its slot's physical core. Left to itself, Windows packed
-- 12 test processes two to a core on a 16-core PC, and a process sharing its core is charged
-- about 40% more CPU time for the same work (docs/tasks/suite-timeout.yaml).
local function coreMasks()
    local k = kernel32()
    local len = k.new("uint32_t[1]", 0)
    k.C.GetLogicalProcessorInformation(nil, len)
    local count = math.floor(len[0] / k.sizeof("PU_LOGICAL_PROCESSOR"))
    if count == 0 then return {} end
    local info = k.new("PU_LOGICAL_PROCESSOR[?]", count)
    if k.C.GetLogicalProcessorInformation(info, len) == 0 then return {} end
    local masks = {}
    for i = 0, count - 1 do
        -- RelationProcessorCore is 0.
        if info[i].relationship == 0 then table.insert(masks, 1, info[i].mask) end
    end
    return masks
end

-- os.clock is wall time on Windows; ask the system for this process's CPU time there.
local function processCpu()
    if ON_WINDOWS then
        local k = kernel32()
        local t = k.new("uint64_t[4]")
        k.C.GetProcessTimes(k.C.GetCurrentProcess(), t + 0, t + 1, t + 2, t + 3)
        return tonumber(t[2] + t[3]) * 1e-7
    end
    return os.clock()
end

-- About three test processes for every eight logical cores, and never fewer than
-- two. More than that swamped a PC with the game open.
-- PENULTIMATEUI_PROCESSES sets the count (CI, where nothing else runs).
local function processCount()
    local set = tonumber(os.getenv("PENULTIMATEUI_PROCESSES") or "")
    if set and set >= 1 then return math.floor(set) end
    local cores = tonumber(os.getenv("NUMBER_OF_PROCESSORS") or "4") or 4
    local n = math.floor(cores * 0.375)
    if n < 2 then n = 2 end
    return n
end

-- Each test process holds one of these named mutexes while it runs, so PenUltimate UI's runs
-- share one cap per machine. The names are PenUltimate UI's own, so another project's suite
-- does not wait on this one. The system frees the mutex of a process that dies.
-- A wait for a slot or for another large run ends after an hour: what holds it hangs.
local HOUR, TIMEOUT = 60 * 60 * 1000, 0x102
local function machineSlots()
    if not ON_WINDOWS then return function() end, function() end end
    local k, n = kernel32(), processCount()
    local mutexes = k.new("void *[?]", n)
    for i = 0, n - 1 do mutexes[i] = k.C.CreateMutexA(nil, 0, "Local\\PinnoUI_tests_" .. (i + 1)) end
    local mine
    return function()
        local r = k.C.WaitForMultipleObjects(n, mutexes, 0, 0)
        if r == TIMEOUT then
            Memory.Say(("%s Waiting: other test runs have all %d places on this PC. It stops after an hour."):format(os.date("%H:%M"), n))
            r = k.C.WaitForMultipleObjects(n, mutexes, 0, HOUR)
        end
        -- 0x80 and up: the last holder died, and the mutex is ours now.
        if r < 0x100 then
            mine = mutexes[r % 0x80]
            return r % 0x80
        end
    end, function()
        if mine ~= nil then k.C.ReleaseMutex(mine) end
        mine = nil
    end
end

-- A run of this many files or more waits while another is going on this machine.
local LARGE_RUN = 100
local function oneLargeRunAtATime()
    if not ON_WINDOWS then return end
    local k = kernel32()
    local mutex = k.C.CreateMutexA(nil, 0, "Local\\PinnoUI_tests_full_run")
    if k.C.WaitForSingleObject(mutex, 0) ~= TIMEOUT then return end
    Memory.Say("Waiting: another large test run is going on this PC. It stops after an hour.")
    if k.C.WaitForSingleObject(mutex, HOUR) ~= TIMEOUT then return end
    io.write("FAIL not run: another large test run has gone on for an hour\n0 passed, 1 failed (0 files, 0 processes)\n")
    os.exit(2)
end

-- == Which files ==

local filesIn = assert(loadfile(ROOT .. "tests/files.lua"))()

-- Every test file: name -> path. A name is the file's own, without its folder and .lua ("test_bridge");
-- one in repro/ keeps that folder ("repro/mage_fire_blast_fade").
local function allTestFiles()
    local folders = { ROOT .. "tests/" }
    if EXTRA then folders[#folders + 1] = EXTRA end
    local pathOf, order, twice = {}, {}, {}
    local function note(name, path)
        -- Two files under one name: the second would replace the first without a word.
        if pathOf[name] and pathOf[name] ~= path then twice[#twice + 1] = name .. " (" .. pathOf[name] .. ", " .. path .. ")" end
        if not pathOf[name] then order[#order + 1] = name end
        pathOf[name] = path
    end
    for _, folder in ipairs(folders) do
        for _, file in ipairs(filesIn(folder)) do
            local name = file:match("^(repro/[^/]+)%.lua$") or file:match("([^/]+)%.lua$")
            if name:find("^repro/") or name:find("^test_.") then note(name, folder .. file) end
        end
    end
    -- The sweeps take longest, so --par starts them first.
    local function sweep(name) return name:find("sweep", 1, true) ~= nil end
    table.sort(order, function(a, b)
        if sweep(a) ~= sweep(b) then return sweep(a) end
        return a < b
    end)
    return order, pathOf, twice
end

local FLAGS = { par = true, quick = true, only = true, one = true, worker = true, held = true, silent = true }
local mode, picks = {}, {}
for i = 1, #(arg or {}) do
    local word = arg[i]
    local flag = word:match("^%-%-(.+)$")
    if (flag and not FLAGS[flag]) or (not flag and word:sub(1, 1) == "-") then
        -- A mistyped flag would leave the names after it as loose picks: say so and stop.
        io.write("FAIL unknown option ", word, " (known: --par, --quick, --only, --one)\n")
        io.write("0 passed, 1 failed (0 files, 0 processes)\n")
        os.exit(2)
    end
    if flag then mode[flag] = true else picks[#picks + 1] = word end
end

-- Modes that cannot be meant together, or that lack what they name, drop a request without a
-- word: an error instead.
do
    local problem
    if mode.one and (mode.only or mode.par) then
        problem = "--one runs one file in this process: it does not go with --only or --par"
    elseif mode.quick and (mode.one or mode.only) then
        problem = "--quick leaves the sweeps out: it does not go with files named by --one or --only"
    elseif mode.one and #picks ~= 1 then
        problem = "--one needs exactly one test file, got " .. #picks
    elseif mode.only and #picks == 0 then
        problem = "--only needs at least one test file"
    end
    if problem then
        io.write("FAIL ", problem, "\n")
        io.write("0 passed, 1 failed (0 files, 0 processes)\n")
        os.exit(2)
    end
end

-- == A --par worker: takes jobs off the queue until none are left ==

-- The queue is one empty file per job. A worker claims a job by renaming its file,
-- which fails for every other worker. The job's output goes into <job>.out.
local function save(path, text)
    local out = assert(io.open(path, "wb"))
    out:write(text)
    out:close()
end

if mode.worker then
    local queue = picks[1]
    -- The parent reads the first worker's output while it runs. Another's stays in a pipe of 1 KB, and a full pipe would
    -- stop it where it stands.
    if mode.silent then Memory.Say = function() end end
    local take, give = machineSlots()
    local masks = ON_WINDOWS and coreMasks() or {}
    for job in io.lines(queue .. ".list") do
        local ticket = queue .. "." .. job:gsub("/", "~")
        if os.rename(ticket, ticket .. ".taken") then
            local slot = take()
            local held, why
            if ON_WINDOWS and not slot then
                why = "not run after an hour: other test runs hold every place on this PC"
            else
                held, why = Memory.hold(job, Memory.need(job), Memory.Say)
            end
            if not held then
                give()
                save(ticket .. ".out", why)
                os.remove(ticket .. ".taken")
                break
            end
            local mask = slot and masks[slot + 1]
            if mask then kernel32().C.SetProcessAffinityMask(kernel32().C.GetCurrentProcess(), mask) end
            -- The shell adds the last line itself, from the child's exit code: no test can
            -- print after it.
            local child = io.popen("luajit " .. SELF .. " --one " .. job
                .. " --held 2>&1 && echo child-exit ok || echo child-exit failed")
            local text = child:read("*a")
            child:close()
            Memory.drop(held)
            give()
            save(ticket .. ".out", text)
            os.remove(ticket .. ".taken")
            -- The parent reads this pipe. Once it's gone, stop.
            local alive = io.write(".\n")
            alive = alive and io.flush()
            if not alive then break end
        end
    end
    os.exit(0)
end

local order, pathOf, twice = allTestFiles()

-- A name that means two files, or an --only name that means none, is an error: a run that
-- leaves a requested file out must not end as a pass.
do
    local problems = {}
    if #order == 0 and not mode.worker then problems[#problems + 1] = "no test file found in the tests folders" end
    for _, t in ipairs(twice) do problems[#problems + 1] = "two test files share the name " .. t end
    if mode.only or mode.one then
        for _, p in ipairs(picks) do
            if not pathOf[p] then problems[#problems + 1] = "no test file called " .. tostring(p) end
        end
    elseif not mode.worker then
        -- A loose pick is part of a name: one that matches no test file ran nothing.
        for _, p in ipairs(picks) do
            local hit = false
            for _, name in ipairs(order) do
                if name:find(p, 1, true) then hit = true break end
            end
            if not hit then problems[#problems + 1] = "no test file has " .. tostring(p) .. " in its name" end
        end
    end
    if #problems > 0 then
        for _, p in ipairs(problems) do io.write("FAIL ", p, "\n") end
        io.write(("0 passed, %d failed (0 files, 0 processes)\n"):format(#problems))
        os.exit(2)
    end
end

local function isSweep(name)
    return pathOf[name]:find("tests/Sweeps/", 1, true) ~= nil or pathOf[name]:find("tests/Parity/", 1, true) ~= nil
end

local function chosen(name)
    if mode.quick and isSweep(name) then return false end
    if mode.one then return name == picks[1] end
    if #picks == 0 then return true end
    for _, p in ipairs(picks) do
        if (mode.only and name == p) or (not mode.only and name:find(p, 1, true)) then return true end
    end
    return false
end

-- == --par: each file in its own process ==

local jobs = {}
local taken = {}
-- --only runs the files in the order given: tools/shares.py gives the slowest first, so none is left for the end.
for _, name in ipairs(mode.only and picks or order) do
    if chosen(name) and not taken[name] then
        jobs[#jobs + 1], taken[name] = name, true
    end
end
-- The most files one process runs.
local FEW = 4

if mode.par or #jobs > FEW then
    if #jobs >= LARGE_RUN then oneLargeRunAtATime() end

    local tmp = os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"
    local queue = ("%s/puui_par_%d_%s"):format(tmp, os.time(), tostring(jobs):match("%x+$"))
    for _, job in ipairs(jobs) do save(queue .. "." .. job:gsub("/", "~"), "") end
    save(queue .. ".list", table.concat(jobs, "\n") .. "\n")

    local procs = {}
    for i = 1, math.min(processCount(), #jobs) do
        local cmd = "luajit " .. SELF .. (i > 1 and " --silent" or "") .. ' --worker "' .. queue .. '" 2>&1'
        if ON_WINDOWS then cmd = 'start "" /b /low /wait ' .. cmd end
        procs[#procs + 1] = io.popen(cmd)
    end
    for i = 1, #procs do
        for line in procs[i]:lines() do
            if line:find("Waiting", 1, true) then Memory.Say(line) end
        end
        procs[i]:close()
    end
    os.remove(queue .. ".list")

    local good, bad, skipped, shown, notes, costs, ran = 0, 0, 0, {}, {}, {}, {}
    for _, job in ipairs(jobs) do
        local outFile = queue .. "." .. job:gsub("/", "~") .. ".out"
        local handle = io.open(outFile, "rb")
        local text = ""
        if handle then
            text = handle:read("*a")
            handle:close()
            os.remove(outFile)
        end
        costs[#costs + 1] = { job = job, cpu = tonumber(text:match("\ncpu ([%d%.]+)")) or 0 }
        -- A result is the child's closing lines and nothing after them: its count, its cpu
        -- time, then the shell's word on its exit code, which must agree with the count. A
        -- child that died has no result, whatever its tests printed along the way.
        local p, f, how = text:match("\n(%d+) passed, (%d+) failed\ncpu [%d%.]+\nchild%-exit (%a+)%s*$")
        p, f = tonumber(p), tonumber(f)
        if p and (how == "ok") ~= (f == 0) then p, f = nil, nil end
        if p then ran[#ran + 1] = job end
        for _ in text:gmatch("%f[^\n%z]SKIP ") do skipped = skipped + 1 end
        if not p then
            bad = bad + 1
            shown[#shown + 1] = job .. ": no result\n" .. text
            notes[#notes + 1] = "FAIL " .. job .. " (no result)"
        else
            good, bad = good + p, bad + f
            if f > 0 then
                shown[#shown + 1] = text
                notes[#notes + 1] = ("FAIL %s (%d of %d)"):format(job, f, p + f)
            end
        end
    end
    local cpuTotal = 0
    for _, c in ipairs(costs) do
        cpuTotal = cpuTotal + c.cpu
        if c.cpu > FILE_BUDGET then
            bad = bad + 1
            notes[#notes + 1] = ("FAIL %s took %.0f CPU s, over the %d s a file may take: split it"):format(c.job, c.cpu, FILE_BUDGET)
        end
    end
    table.sort(costs, function(a, b) return a.cpu > b.cpu end)

    -- PENULTIMATEUI_CPU_LOG names a file that takes every file's CPU time, slowest first.
    local costLog = os.getenv("PENULTIMATEUI_CPU_LOG")
    if costLog and costLog ~= "" then
        local lines = {}
        for _, c in ipairs(costs) do lines[#lines + 1] = ("%s\t%.1f"):format(c.job, c.cpu) end
        save(costLog, table.concat(lines, "\n") .. "\n")
    end
    local top = {}
    for i = 1, math.min(5, #costs) do top[i] = ("%s %.0f"):format(costs[i].job, costs[i].cpu) end

    -- Failing output first and the count last, so the tail of the output has the count.
    for _, text in ipairs(shown) do io.write("--- ", text, "\n\n") end
    io.write(("CPU %.0f s in all; slowest: %s\n"):format(cpuTotal, table.concat(top, ", ")))
    if #notes > 0 then io.write(table.concat(notes, "\n"), "\n") end
    if mode.quick then io.write("The sweeps were left out (--quick). A release runs every file.\n") end
    if skipped > 0 then io.write(("%d tests skipped: retail does not have what they test\n"):format(skipped)) end
    -- The files that returned a result, for a caller that checks what ran.
    io.write("ran: ", table.concat(ran, " "), "\n")
    io.write(("%d passed, %d failed (%d files, %d processes)\n"):format(good, bad, #ran, math.min(processCount(), #jobs)))
    os.exit(bad > 0 and 1 or 0)
end

-- == In this process ==

if not mode.held and #jobs > 0 then
    local need = 0
    for _, job in ipairs(jobs) do need = need + Memory.need(job) end
    local held, why = Memory.hold(table.concat(jobs, ","), need, Memory.Say)
    if not held then
        io.write("FAIL ", why, "\n0 passed, 1 failed\n")
        os.exit(2)
    end
end

-- Each test loads the whole addon again. LuaJIT spends more time compiling that code than the
-- compiled code saves, so the tests run interpreted.
if jit then jit.off() end

-- A later collector pause: less CPU across the suite for some memory.
collectgarbage("setpause", 400)

-- The harness loads as test code: the fake game reads a chunk name under "@tests/"
-- as a test's (see H.chunkname).
local H
do
    local path = ROOT .. "tests/pu_harness.lua"
    local src = assert(io.open(path, "rb"))
    local text = src:read("*a")
    src:close()
    H = assert(load(text, path:find("^%.?/?tests/") and "@" .. path or "@tests/../" .. path))()
end
H.install()

local T = {}
_G.T = T

local function show(v)
    return type(v) == "string" and ("%q"):format(v) or tostring(v)
end

function T.eq(got, want, what)
    if got == want then return end
    error(("%s: expected %s, got %s"):format(what or "eq", show(want), show(got)), 2)
end
function T.near(got, want, tolerance, what)
    if type(got) == "number" and math.abs(got - want) <= (tolerance or 1e-6) then return end
    error(("%s: expected ~%s, got %s"):format(what or "near", show(want), show(got)), 2)
end
-- Two { r, g, b } colors, channel by channel.
function T.rgb(got, want, what)
    local names = { "r", "g", "b" }
    for i = 1, 3 do
        if type(got[i]) ~= "number" or math.abs(got[i] - want[i]) > 1e-6 then
            error(("%s %s: expected ~%s, got %s"):format(what or "rgb", names[i], show(want[i]), show(got[i])), 2)
        end
    end
end
function T.truthy(v, what) if not v then error((what or "truthy") .. ": got " .. show(v), 2) end end
function T.falsy(v, what) if v then error((what or "falsy") .. ": got " .. show(v), 2) end end
function T.isnil(v, what) if v ~= nil then error((what or "isnil") .. ": got " .. show(v), 2) end end
function T.errors(fn, what)
    if not pcall(fn) then return end
    error((what or "errors") .. ": expected an error", 2)
end
function T.noerror(fn, what)
    local fine, problem = pcall(fn)
    if fine then return end
    error(("%s: unexpected error: %s"):format(what or "noerror", tostring(problem)), 2)
end

-- Where two values first differ, as a path, or nil when they match.
local function firstDifference(got, want, at)
    if type(got) ~= type(want) then return ("%s: type %s vs %s"):format(at, type(got), type(want)) end
    if type(got) == "table" then
        for key, value in pairs(got) do
            local d = firstDifference(value, want[key], at .. "." .. tostring(key))
            if d then return d end
        end
        for key in pairs(want) do
            if got[key] == nil then return at .. "." .. tostring(key) .. ": missing in actual" end
        end
        return nil
    end
    if got ~= want then return ("%s: %s vs %s"):format(at, show(got), show(want)) end
    return nil
end
function T.deq(got, want, what)
    local d = firstDifference(got, want, what or "deq")
    if d then error(d, 2) end
end
function T.count(t)
    local n = 0
    for _ in next, t do n = n + 1 end
    return n
end

require("window_reads")(T)

local registered = {}
function T.test(name, fn) registered[#registered + 1] = { name = name, fn = fn } end

-- The tests of what only Forever has, by file, with why (helpers/retail_skips.lua). Run as retail (PENULTIMATEUI_GAME), they are
-- skipped and why is printed. PENULTIMATEUI_SKIPS=off runs them all.
local skips = {}
for _, group in ipairs(require("retail_skips")) do
    for file, names in pairs(group.tests) do
        local list = skips[file] or {}
        skips[file] = list
        for _, name in ipairs(names) do list[#list + 1] = { name = name, why = group.why } end
    end
end
local SKIPPING = os.getenv("PENULTIMATEUI_GAME") == "retail" and os.getenv("PENULTIMATEUI_SKIPS") ~= "off"

-- Why the named test is left out on retail, or nil. A name ending in * covers every test it starts.
local function skipped(file, name)
    for _, skip in ipairs(skips[file] or {}) do
        local start = skip.name:match("^(.*)%*$")
        if start and name:sub(1, #start) == start or skip.name == name then
            skip.met = true
            if SKIPPING then return skip.why end
        end
    end
end

-- Every file starts from the globals the fake game made: files swap in their own
-- GameTooltip, C_* tables and the like, and a later file would meet them.
require("stub")
local pristine = {}
for k, v in next, _G do pristine[k] = v end
local function resetGlobals()
    local extra = {}
    for k in next, _G do
        if pristine[k] == nil then extra[#extra + 1] = k end
    end
    for _, k in ipairs(extra) do _G[k] = nil end
    for k, v in next, pristine do
        if rawget(_G, k) ~= v then rawset(_G, k, v) end
    end
end

local good, bad, report, files = 0, 0, {}, 0
local stubState = require("stub")
for _, name in ipairs(order) do
    if chosen(name) then
        files = files + 1
        resetGlobals()
        -- A text measure a file set (stub.measure) is the stub's, not a global: put the stub's own back.
        stubState.measure = nil
        stubState.pluginLoaded = nil
        registered = {}
        local chunk, loadProblem = H.loadTestFile(pathOf[name])
        if chunk then
            local loaded, why = xpcall(chunk, debug.traceback)
            if not loaded then
                bad = bad + 1
                report[#report + 1] = name .. " (while loading)\n" .. tostring(why)
            end
            for _, t in ipairs(registered) do
                local why = skipped(name, t.name)
                local passedIt, trace = true, nil
                if not why then passedIt, trace = xpcall(t.fn, debug.traceback) end
                if why then
                    io.write("SKIP ", name, " / ", t.name, ": ", why, "\n")
                elseif passedIt then
                    good = good + 1
                else
                    bad = bad + 1
                    report[#report + 1] = name .. " / " .. t.name .. "\n" .. tostring(trace)
                    io.write("FAIL ", name, " / ", t.name, "\n")
                end
            end
            for _, skip in ipairs(skips[name] or {}) do
                if not skip.met then
                    bad = bad + 1
                    report[#report + 1] = name .. ": retail_skips.lua names a test it does not have: " .. skip.name
                end
            end
            io.write(("%-24s %d tests\n"):format(name, #registered))
            -- A file that registers nothing ran nothing: that is not a pass.
            if #registered == 0 then
                bad = bad + 1
                report[#report + 1] = pathOf[name] .. ": the file registers no test"
            end
        else
            bad = bad + 1
            report[#report + 1] = pathOf[name] .. ": " .. tostring(loadProblem)
        end
    end
end
if mode.one and files == 0 then
    bad = bad + 1
    report[#report + 1] = "no test file called " .. tostring(picks[1])
end

-- What failed first and the count last: the count and the cpu line close the output, so no
-- text a test or an error printed can stand in for them.
for _, entry in ipairs(report) do io.write("\n--- ", entry, "\n") end
io.write(("\n%d passed, %d failed\n"):format(good, bad))
if mode.one then
    Memory.learn(picks[1])
    io.write(("cpu %.1f\n"):format(processCpu()))
end
os.exit(bad > 0 and 1 or 0)
