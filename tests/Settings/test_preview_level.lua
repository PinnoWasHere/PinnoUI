local stub = require("stub")

-- A page's preview stands over the column's ground after the client raised the window on a click while the
-- preview was hidden (docs/tasks/bug-focus-power-page.yaml). The client is taken to move only the frames it
-- draws then: inferred from the owner's focus page, whose preview measured right and was not seen.

local PAGES = { "player", "target", "targettarget", "focus", "focustarget", "pet" }

-- Moves f and the shown frames under it by levels.
local function lift(f, by)
    f.__level = f.__level + by
    for _, c in ipairs({ f:GetChildren() }) do
        if type(rawget(c, "__level")) == "number" and c:IsShown() then lift(c, by) end
    end
end

local function load()
    local _, ns = stub.LoadPlugin({ module = true })
    stub.RunTimers()
    ns.Workspace.StepAhead = function() return false end
    return ns
end

-- Every shown frame of the open preview (hidden: the others too) stands over the column's ground and under the world's rounded frame.
local function stands(ns, what, hidden)
    local win = ns.Workspace.Window()
    local ground, rim = win.column:GetFrameLevel(), win.worldFrame:GetFrameLevel()
    local n = 0
    local function walk(f)
        T.truthy(f:GetFrameLevel() > ground, ("%s: level %d over the ground's %d"):format(what, f:GetFrameLevel(), ground))
        T.truthy(f:GetFrameLevel() < rim, what .. ": under the rounded frame")
        n = n + 1
        for _, c in ipairs({ f:GetChildren() }) do
            if type(rawget(c, "__level")) == "number" and (hidden or c:IsShown()) then walk(c) end
        end
    end
    walk(win.world.frame)
    T.truthy(n > 5, what .. ": frames seen " .. n)
end

T.test("preview level: a page left before the client raised the window shows its preview again", function()
    local ns = load()
    for _, id in ipairs(PAGES) do ns.Workspace.Open(id) end
    for _, id in ipairs(PAGES) do stands(ns, "before") ns.Workspace.Pick(id) end
    lift(ns.Workspace.Window().p.frame, 400)
    for _, id in ipairs(PAGES) do
        ns.Workspace.Pick(id)
        stands(ns, id .. " after the client's raise")
    end
end)

T.test("preview level: a preview first raised while left behind keeps its place", function()
    local ns = load()
    ns.Workspace.Open("player")
    ns.Workspace.Pick("focus")
    ns.Workspace.Pick("player")
    lift(ns.Workspace.Window().p.frame, 400)
    ns.Workspace.Raise()
    ns.Workspace.Pick("focus")
    stands(ns, "the focus after the window's own raise")
    ns.Workspace.Raise()
    stands(ns, "and after the next", true)
end)

-- The levels of the shown frames of the open preview over the window's, by their path.
local function heights(ns)
    local win, out = ns.Workspace.Window(), {}
    local base = win.p.frame:GetFrameLevel()
    local function walk(f, at)
        out[at] = f:GetFrameLevel() - base
        for i, c in ipairs({ f:GetChildren() }) do
            if type(rawget(c, "__level")) == "number" and c:IsShown() then walk(c, at .. "." .. i) end
        end
    end
    walk(win.world.frame, "")
    return out
end

T.test("preview level: a part hidden while the client raised the window comes back at its own height", function()
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true, chat = true })
    stub.RunTimers()
    ns.Workspace.StepAhead = function() return false end
    local function trip(id, key, first, second, set)
        ns.Workspace.Open(id)
        set(first)
        ns.Workspace.Raise()
        local before = heights(ns)
        set(second)
        lift(ns.Workspace.Window().p.frame, 8)
        ns.Workspace.Raise()
        set(first)
        ns.Workspace.Raise()
        local after, n = heights(ns), 0
        for at, h in pairs(before) do
            n = n + 1
            T.eq(after[at], h, id .. " " .. key .. " part " .. at)
        end
        T.truthy(n > 5, id .. ": parts seen " .. n)
        stands(ns, id .. " " .. key)
    end
    trip("chat", "look", "rail", "tonal", function(v) ns.ChatPanel.Set("look", v) ns.Workspace.Refresh() stub.RunTimers() end)
end)
