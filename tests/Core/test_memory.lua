local H = require("pu_harness")

-- tests/memory.lua on a made-up PC of 10000 MB, where a test file or a simulator waits until there is memory for it.

local LIMIT = 8000

-- used is what others use. had[pid] is what a process of ours has now; a pid that is not in it has ended.
local function pc(used, had)
    local M = assert(loadfile(H.TESTS .. "memory.lua"))()
    local clock, sleeps = 0, 0
    M.ON, M.LIMIT, M.PATIENCE = true, 100 * LIMIT / 10000, 60
    M.FOLDER = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp") .. "/" .. tostring(had):match("%x+$") .. "_"
    local world = { M = M, used = used, had = had, said = {}, nap = function() end }
    M.PC.me = function() return 1 end
    M.PC.now = function() return clock end
    M.PC.alone = function(fn) return fn() end
    M.PC.started = function(pid) return had[pid] and pid * 10 end
    M.PC.parents = function() return {} end
    M.PC.tree = function(pid) return had[pid] end
    M.PC.peak = function(pid) return had[pid] end
    M.PC.used = function()
        local sum = world.used
        for _, mb in pairs(had) do sum = sum + mb end
        return sum, 10000
    end
    M.PC.sleep = function(seconds)
        clock, sleeps = clock + seconds, sleeps + 1
        world.nap(sleeps)
    end
    function world.hold(pid, need) return M.hold("p" .. pid, need, function(text) world.said[#world.said + 1] = text end, pid) end
    function world.over()
        for _, what in ipairs({ "memory", "memory_needs" }) do os.remove(M.FOLDER .. "pinnoui_" .. what .. ".txt") end
    end
    return world
end

T.test("memory: one starts at once while it stays under the limit with it", function()
    local w = pc(5000, { [2] = 0 })
    T.truthy(w.hold(2, 3000), "80% in all is the limit itself")
    T.eq(#w.said, 0, "nothing to say")
    w.over()
end)

T.test("memory: what those already running have yet to take counts, and what they have counts once", function()
    local w = pc(3000, { [2] = 500, [3] = 0 })
    T.truthy(w.hold(2, 3000), "the first runs")
    w.nap = function(n) if n == 5 then w.had[2] = nil end end
    T.truthy(w.hold(3, 2500), "the second runs")
    T.eq(w.M.PC.now(), 5, "once the first has ended")
    w.over()
    w = pc(3000, { [2] = 500, [3] = 0 })
    w.hold(2, 3000)
    w.had[2] = 3000
    T.truthy(w.hold(3, 2000), "the second fits beside the first at its full size")
    T.eq(w.M.PC.now(), 0, "at once")
    w.over()
end)

T.test("memory: one that waits says why once, and starts when memory is free or given back", function()
    local w = pc(7500, { [2] = 0 })
    w.nap = function(n) if n == 9 then w.used = 4000 end end
    T.truthy(w.hold(2, 1000), "it runs")
    T.eq(#w.said, 1, "said once")
    T.truthy(w.said[1]:find("75%% of this PC's memory is in use") and w.said[1]:find("the limit is 80%%"), w.said[1])
    w.over()
    w = pc(3000, { [2] = 0, [3] = 0 })
    local first = w.hold(2, 4000)
    w.nap = function() w.M.drop(first) end
    T.truthy(w.hold(3, 4000), "after the first gave its memory back")
    w.over()
end)

T.test("memory: a small one does not pass one that waits", function()
    local w = pc(6000, { [2] = 0, [3] = 0 })
    local ran, why
    w.nap = function(n)
        if n ~= 1 then return end
        w.M.PATIENCE = 0
        ran, why = w.hold(3, 100)
        w.M.PATIENCE = 60
        w.used = 1000
    end
    T.truthy(w.hold(2, 5000), "the first in line runs once it fits")
    T.falsy(ran, "the small one had room and still waited")
    T.truthy(why:find("1 ahead in line", 1, true), why)
    w.over()
end)

T.test("memory: a frozen waiter in front loses its place, and is last when it comes back", function()
    local w = pc(9000, { [2] = 0, [3] = 0, [4] = 0 })
    local ran, back
    w.nap = function()
        -- 2 has looked once and is frozen until this returns. There is room from now on.
        w.used, w.nap = 1000, function() end
        ran = w.hold(3, 1000)
        T.near(w.M.PC.now(), w.M.STILL + 2, 1, "3 goes after the time a waiter may be still")
        local f = assert(io.open(w.M.FOLDER .. "pinnoui_memory.txt", "a"))
        f:write(("4-0-1 wait 4 40 1000 p4 @%d\n"):format(w.M.PC.now()))
        f:close()
        back = w.M.PC.now()
        w.nap = function() w.had[4] = nil end
    end
    local runs, why = w.hold(2, 1000)
    T.truthy(runs, "2 runs in the end: " .. tostring(why))
    T.truthy(ran, "3 ran")
    T.eq(w.M.PC.now() - back, 1, "2 looks again, finds 4 ahead of it, and goes once 4 is out of the line")
    w.over()
end)

T.test("memory: a wait ends: after its time with why, or when its program has ended", function()
    local w = pc(9000, { [2] = 0, [3] = 0 })
    local ran, why = w.hold(2, 1000)
    T.falsy(ran, "it does not run")
    T.eq(w.M.PC.now(), 60, "after the time a wait may take")
    T.truthy(why:find("not run after 1 minutes in line", 1, true), why)
    w.nap = function() w.had[3] = nil end
    ran, why = w.hold(3, 1000)
    T.falsy(ran, "a program that ended")
    T.truthy(why:find("its program has ended", 1, true), why)
    w.over()
end)

T.test("memory: a file needs what it took last time and a little more, and a new one a lot", function()
    local w = pc(0, { [1] = 1000 })
    T.eq(w.M.need("test_a"), w.M.NEW, "not measured yet")
    w.M.learn("test_a")
    T.near(w.M.need("test_a"), 1150, 1, "measured")
    w.had[1] = 30000
    w.M.learn("test_a")
    T.eq(w.M.need("test_a"), w.M.MOST, "one that ran away does not close the line to itself")
    w.over()
end)
