local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local NW = require("npcworld")
local CW = require("charworld")

-- The Windows page's border size with the dressed windows open (docs/tasks/p3-window-reach-review1.md
-- finding 3). A release is the public setting write and the page's refresh, as the slider commits
-- it; lag_drag_j measures the same release with the Character window alone.
--
-- Budget: POPULATED_RELEASE, 600000 Lua instructions a release with several dressed windows open
-- at once (the NPC window, Character, Bags, Bank). It is this file's own budget: lag_drag.lua
-- holds the same page to 199000 (WINDOW_RELEASE) with the Character window alone and a surface's
-- slider to 119000 (CLOSED_SURFACE_RELEASE) with its surface closed. The page's own refresh is
-- about 294000 of it. A square border is laid out
-- in work that does not grow with the window's size (Construct.BorderRing), so each open window
-- adds about the same small cost as an opacity change. Measured after the fix at most 331000 with
-- the NPC window open, 519000 with Character and Bags, 541000 with Character, Bags and Bank. Before
-- it the ring scan read every row of every open window: 2692200, 4654800 and 5580200.

local POPULATED_RELEASE = 600000

-- The Character page with the long list. Retail has no Skills page.
local LIST, LIST_PAGE = "SkillsFrame", "skills"
if os.getenv("PINNOUI_GAME") == "retail" then LIST, LIST_PAGE = "ReputationFrame", "reputation" end

-- Two test files run these, a and b, so neither nears the CPU budget of a file (tests/run.lua).
local cases = {}

local function only(part, name, fn) cases[#cases + 1] = { part, name, fn } end

-- An animated resize: each of its size changes, measured with the border drawn, may cost at most
-- RESIZE_STEP Lua instructions more than the same change with the border at 0. The ring itself
-- costs about 4000 at any size; the rest lays its strips again at the new size (Render.Execute),
-- about 23000 in all. Before the fix 12 size changes cost 21511300 with the border and 77900
-- without (the ring scan at each new height).
local RESIZE_STEP = 30000

local function count(run)
    local jitOn = jit and jit.status()
    if jit then
        jit.off()
        jit.flush()
    end
    local ticks = 0
    debug.sethook(function() ticks = ticks + 1 end, "", 100)
    local ok, err = pcall(run)
    debug.sethook()
    if jit and jitOn then jit.on() end
    if not ok then error(err, 0) end
    return ticks * 100
end

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

-- The pointer at frac of the slider's track. The fake game resolves no anchors, so the track's
-- edges are given as the client would report them (lag_drag.lua onTrack).
local function onTrack(c, frac)
    local hit = c.hit
    if hit:GetLeft() == nil then hit.GetLeft = function() return 100 end end
    if (hit:GetWidth() or 0) <= 0 and hit:GetNumPoints() >= 2 then
        local _, a, _, x1 = hit:GetPoint(1)
        local _, b, _, x2 = hit:GetPoint(2)
        if a == b and x2 > x1 then hit.GetWidth = function() return x2 - x1 end end
    end
    stub.cursorPos = { (hit:GetLeft() + frac * hit:GetWidth()) * hit:GetEffectiveScale(), 500 }
end

-- The slider labelled label on the Windows page's tab.
local function slider(ns, tab, label)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(tab)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o and c.o.label == label then return c end
        end
    end
    error("no slider " .. label)
end

-- The player's gesture on the slider: pressed at v's place on the track, then let go. Returns the
-- Lua instructions of the mouse-up alone (the commit, the page's refresh, the windows' repaint).
local function release(ns, tab, label, v)
    local c = slider(ns, tab, label)
    local o = c.o
    onTrack(c, (v - o.min) / (o.max - o.min))
    _G.IsMouseButtonDown = function() return true end
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    T.eq(c.drag, v, "fixture: the press holds " .. v)
    _G.IsMouseButtonDown = function() return false end
    local n = count(function() c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton") end)
    T.eq(c.hit:GetScript("OnUpdate"), nil, "the drag ends")
    T.near(o.get(), v, 1e-9, "the release stored " .. v)
    return n
end

local SIZES = { 0, 1, 2, 3, 4 }

-- Every first release from each starting size to each other, each on a fresh fixture: the worst.
local function firsts(load, key, tab, label, what)
    local worst, at = 0, nil
    for _, from in ipairs(SIZES) do
        for _, to in ipairs(SIZES) do
            if from ~= to then
                local ns = load(key, from)
                local n = release(ns, tab, label, to)
                print(("  %s, %s %d to %d: %d"):format(what, key, from, to, n))
                if n > worst then worst, at = n, ("%d to %d"):format(from, to) end
                R.noErrors()
            end
        end
    end
    T.truthy(worst <= POPULATED_RELEASE, ("%s: %s released in %d Lua instructions (%s), budget %d"):format(what, key, worst,
        at, POPULATED_RELEASE))
end

-- The Character window on its Skills page with its rows, the bags open, and the bank when bank.
local SKILLS = {
    CW.skill("Class Skills", { isHeader = true, skillID = 7 }),
    CW.skill("Arms", { skillLineCategoryID = 7, rank = 1, maxRank = 1 }),
    CW.skill("Defense", { skillLineCategoryID = 7, rank = 300, maxRank = 300 }),
    CW.skill("Professions", { isHeader = true, skillID = 11 }),
    CW.skill("Mining", { skillLineCategoryID = 11, rank = 285, maxRank = 300 }),
    CW.skill("Blacksmithing", { skillLineCategoryID = 11, rank = 300, maxRank = 300 }),
    CW.skill("Secondary Skills", { isHeader = true, skillID = 9 }),
    CW.skill("First Aid", { skillLineCategoryID = 9, rank = 300, maxRank = 300 }),
    CW.skill("Cooking", { skillLineCategoryID = 9, rank = 150, maxRank = 225 }),
    CW.skill("Fishing", { skillLineCategoryID = 9, rank = 75, maxRank = 150 }),
    CW.skill("Weapon Skills", { isHeader = true, skillID = 6 }),
    CW.skill("Swords", { skillLineCategoryID = 6, rank = 290, maxRank = 300 }),
    CW.skill("Two-Handed Swords", { skillLineCategoryID = 6, rank = 300, maxRank = 300 }),
    CW.skill("Maces", { skillLineCategoryID = 6, rank = 120, maxRank = 300 }),
    CW.skill("Languages", { isHeader = true, skillID = 10 }),
    CW.skill("Language: Common", { skillLineCategoryID = 10, rank = 300, maxRank = 300 }),
}

local function charAndBags(bank)
    return function(key, from)
        local DUI, ns = R.load(function()
            CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) }, skills = SKILLS })()
            BW.world()()
        end, { bags = true })
        R.set(ns, "enabled", true)
        R.set(ns, key, from)
        ToggleCharacter(LIST)
        DUI.Char.Follow.Tick()
        stub.RunTimers()
        BW.OpenBags()
        T.truthy(DaylightUICharacter:IsShown() and DaylightUIBag:IsShown(), "fixture: Character and Bags open")
        if bank then
            BW.OpenBank()
            T.truthy(DaylightUIBank:IsShown(), "fixture: the bank open")
        end
        return ns
    end
end

local function npcOpen(key, from)
    local _, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    R.set(ns, key, from)
    NW.Quest("COMPLETE", NW.Candles())
    frame(30)
    T.truthy(DaylightUINpc:IsShown(), "fixture: the NPC window open")
    T.truthy(ns.Windows.Body(DaylightUINpc):IsShown(), "fixture: the NPC window dressed")
    return ns
end

only("a", "windows reach perf: NPC window border sizes, each first release, in budget", function()
    firsts(npcOpen, "borderSize", 1, "Border size (px)", "NPC")
end)

only("a", "windows reach perf: the border size with Character on Skills and Bags open, each first release, in budget", function()
    firsts(charAndBags(false), "borderSize", 1, "Border size (px)", "Character and Bags")
end)

only("a", "windows reach perf: the border size with Character on Skills, Bags and Bank open, each first release, in budget", function()
    firsts(charAndBags(true), "borderSize", 1, "Border size (px)", "Character, Bags and Bank")
end)

local function charAndBagsOpen()
    local DUI, ns = R.load(function()
        CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) } })()
        BW.world()()
    end, { bags = true })
    R.set(ns, "enabled", true)
    ToggleCharacter(LIST)
    DUI.Char.Follow.Tick()
    stub.RunTimers()
    BW.OpenBags()
    R.dressedAs(DUI, ns, DaylightUIBag, R.MAJOR, "bags")
    return DUI, ns
end

-- The client sizes the body with its window (SetAllPoints) and runs the body's OnSizeChanged; the
-- fake game runs none, so each step runs it.
only("a", "windows reach perf: an animated Bags resize lays the border out at a cost that does not grow", function()
    local DUI, ns = charAndBagsOpen()
    local f = DaylightUIBag
    local b = ns.Windows.Body(f)
    local onSize = b:GetScript("OnSizeChanged")
    local w, h = f:GetSize()
    local function animate(from)
        return count(function()
            for i = 1, 12 do
                f:SetHeight(from + i * 7)
                onSize(b, w, from + i * 7)
            end
        end)
    end
    R.set(ns, "borderSize", 0)
    local plain = animate(h)
    R.set(ns, "borderSize", 1)
    local drawn = animate(h + 100)
    print(("  12 size changes: %d with the border, %d without"):format(drawn, plain))
    T.truthy(drawn - plain <= 12 * RESIZE_STEP, ("12 size changes cost %d more with the border, at most %d"):format(
        drawn - plain, 12 * RESIZE_STEP))
    R.dressedAs(DUI, ns, f, R.MAJOR, "bags after the resize")
    R.noErrors()
end)

-- Codex review 3 of p3-window-reach (docs/tasks/p3-window-reach-review3.md), finding 4: the
-- release budgets hold after the Character window has visited other pages, and at the Settings
-- scales a player sets (the window's own scale, 115% to 200%) on a 1080p and a 4K screen. Each
-- release is the first on a fresh fixture, so the slider's reset mark appears for the first time.
-- Before the fix: Skills, Character, Skills, then the active tab line opacity 398900 (budget
-- 360000); the border size at 115% 375000; Skills, Bags and Bank on 4K at 175% 606400 and at
-- 200% 631600 (budget 600000).

-- The release budget with the Character window alone, at any Settings scale and after any
-- navigation: review 3's. lag_drag.lua's WINDOW_RELEASE (199000) holds Settings at 100% on a fresh
-- Skills page.
local CHARACTER_RELEASE = 360000

local SCREENS = { { 1920, 1080, 1, "1080p" }, { 3840, 2160, 768 / 2160, "4K" } }

-- The Character window on Skills (then Character and Skills again when nav), with the bags and
-- bank open when bags, and Settings at scale on screen.
local function visited(opts)
    return function(key, from)
        local DUI, ns = R.load(function()
            CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) }, skills = SKILLS })()
            BW.world()()
        end, { bags = true })
        if opts.screen then
            stub.SetScreen(opts.screen[1], opts.screen[2], opts.screen[3])
            stub.FireEvent("UI_SCALE_CHANGED")
            stub.FireEvent("DISPLAY_SIZE_CHANGED")
            stub.RunTimers()
        end
        R.set(ns, "enabled", true)
        if key then R.set(ns, key, from) end
        ToggleCharacter(LIST)
        DUI.Char.Follow.Tick()
        stub.RunTimers()
        if opts.nav then
            DUI.Char.Window.ShowPage("character")
            stub.RunTimers()
            DUI.Char.Window.ShowPage(LIST_PAGE)
            stub.RunTimers()
        end
        T.truthy(DaylightUICharacter:IsShown(), "fixture: the Character window open")
        if opts.bags then
            BW.OpenBags()
            BW.OpenBank()
            T.truthy(DaylightUIBag:IsShown() and DaylightUIBank:IsShown(), "fixture: Bags and Bank open")
        end
        if opts.scale then
            ns.Workspace.Open("windows")
            ns.Workspace.Window().p.frame:SetScale(opts.scale)
            ns.Workspace.Layout()
            T.near(ns.Layout.Scale(ns.Workspace.Window().p.frame), opts.scale, 1e-9, "fixture: Settings at its scale")
        end
        return ns
    end
end

local function measured(load, key, from, label, to, budget, what)
    local ns = load(key, from)
    local n = release(ns, 1, label, to)
    print(("  %s: %d"):format(what, n))
    T.truthy(n <= budget, ("%s released in %d Lua instructions, budget %d"):format(what, n, budget))
    R.noErrors()
    return n
end

only("b", "windows reach perf: after Skills, Character and Skills, each General slider's first release is in budget", function()
    local load = visited({ nav = true })
    local worst, at = 0, nil
    local _, ns0 = R.load(function() end)
    for _, l in ipairs(ns0.Style.WINDOW.layers) do
        local label, default = l[2], l[3]
        local to = default >= 0.5 and 30 or 70
        local n = measured(load, nil, nil, label .. " (%)", to, CHARACTER_RELEASE,
            "visited, " .. label .. " opacity to " .. to)
        if n > worst then worst, at = n, label .. " opacity" end
        if l[5] then
            local size = l[4] == 1 and 3 or 1
            n = measured(load, nil, nil, (l.sizeLabel or label .. " size") .. " (px)", size, CHARACTER_RELEASE,
                "visited, " .. label .. " size to " .. size)
            if n > worst then worst, at = n, label .. " size" end
        end
    end
    print(("  worst after the visit: %d (%s)"):format(worst, at))
end)

only("b", "windows reach perf: the border size at Settings scales 115%, 175% and 200% on 1080p and 4K is in budget", function()
    for _, screen in ipairs(SCREENS) do
        for _, scale in ipairs({ 1.15, 1.75, 2 }) do
            local what = ("%s at %d%%"):format(screen[4], math.floor(scale * 100 + 0.5))
            measured(visited({ screen = screen, scale = scale }), "borderSize", 1, "Border size (px)", 3,
                CHARACTER_RELEASE, "Character on Skills, " .. what)
            measured(visited({ screen = screen, scale = scale, bags = true }), "borderSize", 1, "Border size (px)", 3,
                POPULATED_RELEASE, "Character on Skills, Bags and Bank, " .. what)
        end
    end
end)

-- Registers part's tests. A run of every file in one process loads this file once and calls it for each.
return function(part)
    for _, c in ipairs(cases) do
        if c[1] == part then T.test(c[2], c[3]) end
    end
end
