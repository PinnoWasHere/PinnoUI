-- The PC's memory, shared by every test run and simulator on it (Windows): one starts only when the memory in use stays
-- under the limit with it, and with those already running grown to their full size. The others wait in line.
--
--   luajit tests/memory.lua                              who runs and who waits
--   luajit tests/memory.lua hold <process> <MB> <name>   waits its turn, for a program that is not Lua; prints "held <id>"
--   luajit tests/memory.lua drop <id>                    gives it back
--
-- A process that ends gives its memory back by itself. PENULTIMATEUI_MEMORY_LIMIT changes the limit, in percent,
-- and PENULTIMATEUI_MEMORY_PATIENCE the seconds in line.

local ON_WINDOWS = package.config:find("\\", 1, true) == 1

local Memory = {
    ON = ON_WINDOWS,
    LIMIT = tonumber(os.getenv("PENULTIMATEUI_MEMORY_LIMIT") or "") or 80,
    -- Seconds in line before a run stops with an error.
    PATIENCE = tonumber(os.getenv("PENULTIMATEUI_MEMORY_PATIENCE") or "") or 20 * 60,
    -- MB a test file is taken to need until its first run has measured it, and the most a measure counts for.
    NEW = 2048,
    -- Seconds without a look at the line after which a waiter has lost its place: it hangs. Once it looks again it is last.
    STILL = 30,
    MOST = 6144,
    FOLDER = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp") .. "/",
}

-- == The system ==

-- Sizes in MB. The tests put a made-up PC here.
local PC = {}
Memory.PC = PC

local ffi, k
local function kernel32()
    if k then return k end
    ffi = require("ffi")
    ffi.cdef [[
        typedef struct { uint32_t length, load; uint64_t total, free, rest[5]; } PU_MEMORY;
        typedef struct { uint32_t size, usage, pid; uintptr_t heap; uint32_t module, threads, parent; int32_t priority;
            uint32_t flags; char exe[260]; } PU_PROCESS;
        typedef struct { uint32_t size, faults; size_t peakSet, set, quota[4], own, peakOwn; } PU_PROCESS_MEMORY;
        void *CreateMutexA(void *security, int initialOwner, const char *mutexName);
        uint32_t WaitForSingleObject(void *object, uint32_t timeoutMs);
        int ReleaseMutex(void *mutex);
        int CloseHandle(void *object);
        void Sleep(uint32_t ms);
        uint32_t GetCurrentProcessId(void);
        int GlobalMemoryStatusEx(PU_MEMORY *status);
        void *OpenProcess(uint32_t access, int inherit, uint32_t pid);
        int GetProcessTimes(void *proc, uint64_t *creation, uint64_t *exit, uint64_t *kernelTime, uint64_t *userTime);
        int K32GetProcessMemoryInfo(void *proc, PU_PROCESS_MEMORY *counters, uint32_t size);
        void *CreateToolhelp32Snapshot(uint32_t flags, uint32_t pid);
        int Process32First(void *snapshot, PU_PROCESS *entry);
        int Process32Next(void *snapshot, PU_PROCESS *entry);
    ]]
    k = ffi.C
    return k
end

local MB = 1024 * 1024

-- When a running process started, its memory and its most memory so far; nil once it has ended.
local function process(pid)
    local QUERY, SYNCHRONIZE, TIMEOUT = 0x1000, 0x100000, 0x102
    local h = kernel32().OpenProcess(QUERY + SYNCHRONIZE, 0, pid)
    if h == nil then return end
    local running = k.WaitForSingleObject(h, 0) == TIMEOUT
    local t, m = ffi.new("uint64_t[4]"), ffi.new("PU_PROCESS_MEMORY")
    k.GetProcessTimes(h, t, t + 1, t + 2, t + 3)
    k.K32GetProcessMemoryInfo(h, m, ffi.sizeof(m))
    k.CloseHandle(h)
    if running then return tonumber(t[0]), tonumber(m.own) / MB, tonumber(m.peakOwn) / MB end
end

function PC.me() return kernel32().GetCurrentProcessId() end
function PC.now() return os.time() end
function PC.sleep(seconds) kernel32().Sleep(seconds * 1000) end
function PC.peak(pid) return (select(3, process(pid))) end
function PC.started(pid) return (process(pid)) end

-- In use, and there in all.
function PC.used()
    kernel32()
    local m = ffi.new("PU_MEMORY")
    m.length = ffi.sizeof(m)
    k.GlobalMemoryStatusEx(m)
    return tonumber(m.total - m.free) / MB, tonumber(m.total) / MB
end

-- The parent of every process.
function PC.parents()
    local PROCESSES = 2
    local snapshot = kernel32().CreateToolhelp32Snapshot(PROCESSES, 0)
    local parents, e = {}, ffi.new("PU_PROCESS")
    e.size = ffi.sizeof(e)
    local more = k.Process32First(snapshot, e)
    while more ~= 0 do
        parents[e.pid] = e.parent
        more = k.Process32Next(snapshot, e)
    end
    k.CloseHandle(snapshot)
    return parents
end

-- A process's memory with that of the processes it started.
function PC.tree(pid, parents)
    local born, size = process(pid)
    if not born then return 0 end
    for child, parent in pairs(parents) do
        if parent == pid and child ~= pid then
            -- Windows uses a number again: a process older than its parent is not its child.
            local start = process(child)
            if start and start >= born then size = size + PC.tree(child, parents) end
        end
    end
    return size
end

-- Runs fn while no other process does.
local mutex
function PC.alone(fn)
    mutex = mutex or kernel32().CreateMutexA(nil, 0, "Local\\PinnoUI_memory")
    k.WaitForSingleObject(mutex, 0xFFFFFFFF)
    local ok, a, b, c = pcall(fn)
    k.ReleaseMutex(mutex)
    if not ok then error(a, 0) end
    return a, b, c
end

-- == The line ==

-- pinnoui_memory.txt has a row for each that runs or waits, the first come first:
-- { id, state = "hold" or "wait", pid, born, need, name, seen = when it last looked }.
local function path(what) return Memory.FOLDER .. "pinnoui_" .. what .. ".txt" end

local function readLine()
    local line = {}
    local f = io.open(path("memory"), "r")
    if not f then return line end
    for row in f:lines() do
        local id, state, pid, born, need, name = row:match("^(%S+) (%S+) (%d+) (%d+) (%d+) (.+)$")
        pid, born = tonumber(pid), tonumber(born)
        if id and PC.started(pid) == born then
            local bare, seen = name:match("^(.-) @(%d+)$")
            line[#line + 1] = { id = id, state = state, pid = pid, born = born, need = tonumber(need), name = bare or name,
                seen = tonumber(seen) or 0 }
        end
    end
    f:close()
    return line
end

local function writeLine(line)
    local f = assert(io.open(path("memory"), "w"))
    for _, e in ipairs(line) do f:write(("%s %s %d %.0f %d %s @%d\n"):format(e.id, e.state, e.pid, e.born, e.need, e.name, e.seen)) end
    f:close()
end

-- What the holders may still take: the need of each process, less what it and its children have.
local function owed(line)
    local need, parents, sum = {}, PC.parents(), 0
    for _, e in ipairs(line) do
        if e.state == "hold" then need[e.pid] = (need[e.pid] or 0) + e.need end
    end
    for pid, n in pairs(need) do sum = sum + math.max(0, n - PC.tree(pid, parents)) end
    return sum
end

-- Lets entry id run when it is the first that waits and there is room. Returns "runs", "waits" or "gone" (its process ended),
-- and why it waits.
local function try(id)
    local line, mine, ahead = readLine(), nil, 0
    for i, e in ipairs(line) do
        if e.id == id and PC.now() - e.seen > Memory.STILL then
            table.insert(line, (table.remove(line, i)))
            break
        end
    end
    for _, e in ipairs(line) do
        if e.id == id then mine = e break end
        if e.state == "wait" and PC.now() - e.seen <= Memory.STILL then ahead = ahead + 1 end
    end
    if not mine then return "gone", "its program has ended" end
    mine.seen = PC.now()
    local used, total = PC.used()
    local full = 100 * (used + owed(line)) / total
    if ahead == 0 and full + 100 * mine.need / total <= Memory.LIMIT then
        mine.state = "hold"
        writeLine(line)
        return "runs"
    end
    writeLine(line)
    return "waits", ("%.0f%% of this PC's memory is in use, and it is %.0f%% once the runs going on have what they need. "
        .. "%s needs %.1f GB more, and the limit is %d%%.%s"):format(100 * used / total, full, mine.name, mine.need / 1024,
        Memory.LIMIT, ahead > 0 and (" %d ahead in line."):format(ahead) or "")
end

local count = 0

-- Waits until there is room for name's need in MB, saying so once, and holds it for process pid (this one). Returns the
-- hold, or nil and why once PATIENCE is over.
function Memory.hold(name, need, say, pid)
    if not Memory.ON then return "none" end
    pid = pid or PC.me()
    count = count + 1
    local id = ("%d-%d-%d"):format(PC.me(), PC.now(), count)
    PC.alone(function()
        local line = readLine()
        line[#line + 1] = { id = id, state = "wait", pid = pid, born = PC.started(pid) or 0, need = math.ceil(need), name = name,
            seen = PC.now() }
        writeLine(line)
    end)
    local since, told = PC.now(), false
    while true do
        local state, why = PC.alone(function() return try(id) end)
        if state == "runs" then return id end
        if state == "gone" then return nil, "not run: " .. why end
        if PC.now() - since >= Memory.PATIENCE then
            Memory.drop(id)
            return nil, ("not run after %.0f minutes in line. %s"):format(Memory.PATIENCE / 60, why)
        end
        if not told then
            told = true
            say(("%s Waiting for memory. %s It stops after %.0f minutes."):format(os.date("%H:%M"), why, Memory.PATIENCE / 60))
        end
        PC.sleep(1)
    end
end

function Memory.drop(id)
    if not Memory.ON then return end
    PC.alone(function()
        local line = readLine()
        for i = #line, 1, -1 do
            if line[i].id == id then table.remove(line, i) end
        end
        writeLine(line)
    end)
end

-- == What each test file needs ==

-- pinnoui_memory_needs.txt: the most memory each took on its last run.
local function readNeeds()
    local needs = {}
    local f = io.open(path("memory_needs"), "r")
    if not f then return needs end
    for row in f:lines() do
        local name, size = row:match("^(%S+) (%d+)$")
        if name then needs[name] = tonumber(size) end
    end
    f:close()
    return needs
end

function Memory.need(name)
    if not Memory.ON then return 0 end
    local measured = PC.alone(readNeeds)[name]
    return measured and math.min(measured * 1.15, Memory.MOST) or Memory.NEW
end

-- Notes the most this process took, as name's need for its next run.
function Memory.learn(name)
    if not Memory.ON then return end
    local size = math.ceil(PC.peak(PC.me()))
    PC.alone(function()
        local needs, names = readNeeds(), {}
        needs[name] = size
        for n in pairs(needs) do names[#names + 1] = n end
        table.sort(names)
        local f = assert(io.open(path("memory_needs"), "w"))
        for _, n in ipairs(names) do f:write(n, " ", needs[n], "\n") end
        f:close()
    end)
end

-- == On the command line ==

function Memory.Say(text)
    io.write(text, "\n")
    io.flush()
end

if arg and arg[0] and arg[0]:find("memory%.lua$") then
    if arg[1] == "hold" then
        local id, why = Memory.hold(arg[4], tonumber(arg[3]), Memory.Say, tonumber(arg[2]))
        Memory.Say(id and "held " .. id or "FAIL " .. arg[4] .. ": " .. why)
        os.exit(id and 0 or 2)
    elseif arg[1] == "drop" then
        Memory.drop(arg[2])
    else
        local used, total = PC.used()
        Memory.Say(("%.0f%% of memory in use, limit %d%%"):format(100 * used / total, Memory.LIMIT))
        for _, e in ipairs(PC.alone(readLine)) do
            Memory.Say(("%s  %s (process %d), %.1f GB"):format(e.state == "hold" and "runs " or "waits", e.name, e.pid, e.need / 1024))
        end
    end
end

return Memory
