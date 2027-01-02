-- PenUltimate UI's side of the test harness.
--
-- The fake game is Daylight UI's own (tests/stub.lua and its helpers), loaded at run
-- time from a Daylight UI checkout at the tag in tests/pin.lua. None of its code is
-- copied here. This file finds the checkout, loads its harness modules, and fits the
-- fake game to PenUltimate UI by wrapping its functions and swapping its locals
-- through the debug library. Each local it reaches for is asserted by name, so a
-- re-pin that renames one fails with the name.

local H = {}

-- Paths. PU_ROOT is the addon folder as seen from the working folder: "" in the public
-- repo, "PenUltimateUI/" when the private project runs the suite. PU_EXTRA_TESTS adds
-- a second test folder (the private project's own tests).

H.ROOT = rawget(_G, "PU_ROOT") or os.getenv("PENULTIMATEUI_ROOT") or ""
H.TESTS = H.ROOT .. "tests/"
H.EXTRA_TESTS = rawget(_G, "PU_EXTRA_TESTS")
H.PIN = assert(loadfile(H.TESTS .. "pin.lua"))()

-- The .lua files under a tests folder, as paths inside it.
H.testFiles = assert(loadfile(H.TESTS .. "files.lua"))()

local function onDisk(path)
    local handle = io.open(path, "rb")
    if not handle then return false end
    handle:close()
    return true
end
H.exists = onDisk

local function slash(dir)
    dir = dir:gsub("\\", "/")
    if dir ~= "" and not dir:find("/$") then dir = dir .. "/" end
    return dir
end

-- Daylight UI's folder: DUI_ROOT, else a clone inside the repo (.daylight/DaylightUI,
-- where CI puts it), else the owner's pinned worktree beside the project.
local function findDaylight()
    local env = os.getenv("DUI_ROOT")
    if env and env ~= "" then return slash(env) end
    for _, dir in ipairs({ H.ROOT .. ".daylight/DaylightUI/", H.ROOT .. "../../DaylightUI-worktrees/pinlineui-pin-3.5.2/DaylightUI/" }) do
        if onDisk(dir .. "DaylightUI.toc") then return dir end
    end
    error(string.format("Daylight UI not found. Clone it at the pinned tag:\n"
        .. "  git clone --depth 1 --branch %s %s .daylight/DaylightUI\n"
        .. "or set DUI_ROOT to a checkout of %s.", H.PIN.tag, H.PIN.repo, H.PIN.tag), 0)
end
H.DUI_ROOT = findDaylight()
H.DUI_TESTS = H.DUI_ROOT .. "tests/"

-- The fake game tells test code from addon code by the chunk name: anything under
-- "@tests/" is test code. Files outside tests/ (the private project's run of the
-- public suite, the Daylight UI checkout) get a name that still starts there.
function H.chunkname(path)
    path = path:gsub("\\", "/")
    if path:find("^%.?/?tests/") then return "@" .. path end
    return "@tests/../" .. path
end

function H.read(path)
    local fh = io.open(path, "rb")
    if not fh then return nil end
    local text = fh:read("*a")
    fh:close()
    return text
end

function H.loadTestFile(path, env)
    local text = H.read(path)
    if not text then return nil, "cannot open " .. path end
    local chunk, err = load(text, H.chunkname(path))
    if chunk and env then setfenv(chunk, env) end
    return chunk, err
end

-- == Module search: our test folders first, then Daylight UI's tests/ ==

-- A Daylight UI helper that opens Daylight UI files by a path relative to its own
-- root (cdmworld reads CdmSpells.lua and the Cooldown Manager catalogue) runs with
-- loadfile and dofile reading a missing local path from the checkout.
local function fromCheckout(path)
    if type(path) == "string" and not onDisk(path) and onDisk(H.DUI_ROOT .. path) then
        return H.DUI_ROOT .. path
    end
    return path
end
local REDIRECT = { cdmworld = true }
local function redirectEnv()
    return setmetatable({
        loadfile = function(path, ...) return loadfile(fromCheckout(path), ...) end,
        dofile = function(path) return dofile(fromCheckout(path)) end,
    }, { __index = _G, __newindex = _G })
end

local function searchDirs()
    local dirs = {}
    if H.EXTRA_TESTS then dirs[#dirs + 1] = H.EXTRA_TESTS end
    dirs[#dirs + 1] = H.TESTS .. "helpers/"
    dirs[#dirs + 1] = H.TESTS
    dirs[#dirs + 1] = H.DUI_TESTS
    return dirs
end

local function searcher(name)
    local file = name:gsub("%.", "/") .. ".lua"
    for _, dir in ipairs(searchDirs()) do
        local candidate = dir .. file
        if onDisk(candidate) then
            local env = dir == H.DUI_TESTS and REDIRECT[name] and redirectEnv() or nil
            local chunk, why = H.loadTestFile(candidate, env)
            if not chunk then error(why, 0) end
            return chunk
        end
    end
    return "\n\tno file '" .. file .. "' in the test folders or " .. H.DUI_TESTS
end

-- == Reaching Daylight UI's locals ==

local function upvalueOf(fn, name)
    for i = 1, math.huge do
        local n, v = debug.getupvalue(fn, i)
        if not n then return nil end
        if n == name then return i, v end
    end
end

-- The value of a local that fn closes over; errors when fn no longer reaches it.
local function need(fn, name, where)
    local i, v = upvalueOf(fn, name)
    if not i then
        error(string.format("Daylight UI's %s no longer reaches a local %q: re-fit tests/pu_harness.lua", where, name), 2)
    end
    return v, i
end
H.need = need

-- Points the local fn closes over at a new value. Every function sharing that local
-- sees the change.
local function swap(fn, name, value, where)
    local _, i = need(fn, name, where)
    debug.setupvalue(fn, i, value)
end
H.swap = swap

-- Every local the functions in list reach, directly or through the functions they
-- reach: name -> { fn, index, value }. Used on a Daylight UI test file's checks.
function H.locals(list)
    local found, seen = {}, {}
    local function walk(fn)
        if seen[fn] then return end
        seen[fn] = true
        for i = 1, math.huge do
            local n, v = debug.getupvalue(fn, i)
            if not n then break end
            if not found[n] then found[n] = { fn = fn, i = i, value = v } end
            if type(v) == "function" then walk(v) end
        end
    end
    for _, fn in ipairs(list) do walk(fn) end
    return found
end

-- == The fits to Daylight UI's fake game ==

local stub

-- With stub.timeTimers on, a timer with a delay waits until stub.Advance has moved
-- the clock past it; otherwise every timer runs on the next stub.RunTimers.
local later = {}
local function fitTimers()
    local after = need(stub.ResetTimers, "timerAfter", "stub.ResetTimers")
    swap(stub.ResetTimers, "timerAfter", function(d, fn)
        if stub.timeTimers and type(d) == "number" and d > 0 then
            later[#later + 1] = { due = GetTime() + d, fn = fn }
        else
            after(d, fn)
        end
    end, "stub.ResetTimers")
    stub.ResetTimers()
    local runTimers = stub.RunTimers
    function stub.RunTimers(...)
        if #later > 0 then
            local now, keep = GetTime(), {}
            for _, t in ipairs(later) do
                if t.due <= now then after(0, t.fn) else keep[#keep + 1] = t end
            end
            later = keep
        end
        return runTimers(...)
    end
end

-- A restriction's event comes before the restriction is active and after it lifts
-- (RestrictedActionsDocumentation.lua), so while it is sent for one coming on, the
-- game still answers plainly. Entering combat sends the combat restriction first;
-- which of the two the client sends first is not known.
local function fitRestrictions()
    local setRestriction, enterCombat = stub.SetRestriction, stub.EnterCombat
    stub.SetRestriction = function(kind, turnOn)
        local t = Enum.AddOnRestrictionType[kind]
        if not turnOn or t == nil or stub.restrictions[t] then return setRestriction(kind, turnOn) end
        local view = {}
        for k, v in pairs(stub.restrictions) do view[k] = v end
        stub.restrictions = setmetatable(view, { __newindex = function(tbl, k, v)
            if k ~= t then rawset(tbl, k, v) end
        end })
        local fine, problem = pcall(setRestriction, kind, turnOn)
        local now = {}
        for k, v in pairs(stub.restrictions) do now[k] = v end
        now[t] = true
        stub.restrictions = now
        if not fine then error(problem, 0) end
    end
    stub.EnterCombat = function(...)
        stub.SetRestriction("Combat", true)
        return enterCombat(...)
    end
end

-- PENULTIMATEUI_GAME=retail runs any test on Daylight UI's fake retail game, with a character of the
-- class PENULTIMATEUI_CLASS names (a warrior without it, which the shared tests assume), unless the test asks for a game itself. A test
-- that loads with retail = "<class>" gets the same for that load. The
-- game's retail code comes from Daylight UI's tools/fetch_blizzard.py --game retail.
local GAME, CLASS = os.getenv("PENULTIMATEUI_GAME"), os.getenv("PENULTIMATEUI_CLASS")

-- The most a class resource counted in points holds, by its power type. The fake game answers with the unit's own
-- power there (a mage's mana, 10000), and Daylight UI builds one frame for each point.
local POINTS = { [4] = 5, [5] = 6, [7] = 5, [9] = 5, [12] = 5, [16] = 4, [19] = 5 }
local pointsMax
local function countPoints()
    if _G.UnitPowerMax == pointsMax then return end
    local max = _G.UnitPowerMax
    pointsMax = function(u, kind, ...)
        local x = stub.units[u]
        if POINTS[kind] and not (x and x.maxPowers and x.maxPowers[kind]) then return POINTS[kind] end
        return max(u, kind, ...)
    end
    _G.UnitPowerMax = pointsMax
end

-- Daylight UI's fake worlds of the Character and Social windows have a retail one each: a test that asks for the
-- first gets the second. The retail one is made on top of the first.
local function retailWorlds()
    for forever, retail in pairs({ charworld = "charworld_retail", socialworld = "socialretail" }) do
        local W, R = require(forever), require(retail)
        local plain, own = W.world, nil
        own = function(spec)
            W.world = plain
            local ok, made = pcall(R.world, spec)
            W.world = own
            if not ok then error(made, 0) end
            return made
        end
        W.world = own
    end
end

-- Windows Daylight UI has on retail and ships off there (its ForGame defaults). Run as retail, a test has them on.
local OFF_ON_RETAIL = { { "Quests", "journal" }, { "Guild", "enabled" }, { "AuctionHouse", "enabled" }, { "Professions", "enabled" } }

local function asked(opts)
    if opts.game or not (GAME == "retail" or opts.retail) then return opts end
    local out = {}
    for k, v in pairs(opts) do out[k] = v end
    out.game = "retail"
    out.before = function(...)
        require("retailworld").Player({ class = opts.retail or CLASS or "WARRIOR" })
        RAID_CLASS_COLORS.WARRIOR = RAID_CLASS_COLORS.WARRIOR or { r = 0.78, g = 0.61, b = 0.43 }
        countPoints()
        if opts.before then return opts.before(...) end
    end
    out.after = function(DUI)
        for _, row in ipairs(OFF_ON_RETAIL) do
            local module = DUI:GetModule(row[1])
            if module and module.defaults then module.defaults[row[2]] = true end
        end

        -- A test's saved profile is an old one, for which Daylight UI keeps the game's social window (DB.SocialOff).

        local social = (DUI.DB.Active().modules or {}).Social
        if social and social.enabled == false then social.enabled = nil end
        if opts.after then return opts.after(DUI) end
    end
    return out
end

-- Loading. Daylight UI's files come from the checkout. opts.after(DUI) runs after
-- Daylight UI's ADDON_LOADED events and before PLAYER_LOGIN (at the end with
-- login = false), where the client loads an addon that depends on it. It runs as
-- stub.Load sends PLAYER_LOGIN, ahead of it, through whatever stub.FireEvent is
-- then, so a test watching the events sees them in the client's order.
local loadingDUI
local function fitLoad()
    local loadFiles = need(stub.Load, "loadFiles", "stub.Load")
    swap(stub.Load, "loadFiles", function(dir, files, addonName, ns, after)
        if type(addonName) == "string" and addonName:find("^DaylightUI") then
            if addonName == "DaylightUI" then loadingDUI = ns end
            dir = H.DUI_ROOT .. dir
        end
        return loadFiles(dir, files, addonName, ns, after)
    end, "stub.Load")

    local load = stub.Load
    stub.Load = function(options)
        local opts = asked(options or {})
        local after = opts.after
        if not after then return load(opts) end
        local outer, done = stub.FireEvent, false
        stub.FireEvent = function(event, ...)
            if event == "PLAYER_LOGIN" and not done then
                done = true
                stub.FireEvent = outer
                after(loadingDUI)
            end
            return outer(event, ...)
        end
        local ok, DUI, UF = xpcall(load, debug.traceback, opts)
        if not done then stub.FireEvent = outer end
        if not ok then error(DUI, 0) end
        if not done then after(DUI) end
        return DUI, UF
    end
end

local function fitReset()
    local reset = stub.Reset
    function stub.Reset(...)
        reset(...)
        later, stub.timeTimers = {}, nil
    end
end

-- == PenUltimate UI on top of Daylight UI ==

-- The name a .toc gives each game, in "[AllowLoadGameType standard]" after a file only that game loads.
local GAME_TYPES = { camelot = "forever", standard = "retail" }

-- A .toc's ## fields, its Lua files in order, and the one game a marked file is for, by file. With game, only the files that game loads.
local function readToc(path, game)
    local meta, files, only = {}, {}, {}
    local text = assert(H.read(path), "cannot read " .. path)
    for raw in (text .. "\n"):gmatch("(.-)\r?\n") do
        local entry = raw:gsub("\\", "/"):match("^(.-)%s*$")
        local field, value = entry:match("^##%s*([^:]+):%s*(.-)$")
        if field then
            meta[field] = value
        elseif entry:sub(1, 1) ~= "#" then
            local file, mark = entry:match("^(.-)%s+(%[.*)$")
            file = file or entry
            if mark and mark:find("^%[AllowLoadTextLocale ") then mark = nil end
            local its = mark and (GAME_TYPES[mark:match("^%[AllowLoadGameType (%l+)%]$")] or error(path .. " has a mark the tests do not read: " .. entry))
            if file:sub(-4) == ".lua" and (not game or not its or its == game) then files[#files + 1], only[file] = file, its end
        end
    end
    return meta, files, only
end

-- The frame a layer hangs on: its parent, or the button for a layer on what a frame comes and goes on (Passage.lua).
local function holder(region)
    local p = region:GetParent()
    return p and rawget(p, "stands") or p
end

-- The parts a new player starts with that a test switches on for itself: without opts.asShipped they start off and the setup
-- guide has no PenUltimate UI page (Preset.lua), so a test loads and measures only what it is about.
local PARTS = { "actionbars", "arena", "buffs", "focus", "minimap", "party", "pet", "plates", "player", "raid", "target",
    "targettarget", "tooltips", "totems", "windows" }

local function partsOff(DUI, addon)
    local register = DUI.RegisterModule
    DUI.RegisterModule = function(self, name, spec, ...)
        if name == addon then
            for _, part in ipairs(PARTS) do spec.defaults[part].enabled = false end
        end
        return register(self, name, spec, ...)
    end
    return function() DUI.RegisterModule = register end
end

-- Daylight UI (opts as stub.Load), then PenUltimate UI from its .toc the way the
-- client loads it: after Daylight UI, before login, Libs/ left out. opts.everyFile loads the
-- other game's files too. Returns DUI, PenUltimate UI's namespace and UF.
local function loadPlugin(opts)
    opts = opts or {}
    local toc = stub.PLUGIN_TOC
    local dir = toc:gsub("[^/]*$", "")
    local addon = toc:match("([^/]+)%.toc$")
    local meta, listed = readToc(toc, not opts.everyFile and (opts.game or GAME or "forever") or nil)
    local files = {}
    for _, f in ipairs(listed) do
        if not f:find("^Libs/") and (opts.asShipped or f ~= "Preset.lua") then files[#files + 1] = f end
    end
    local ns, load = {}, {}
    for k, v in pairs(opts) do load[k] = v end
    load.after = function(DUI)
        if opts.after then opts.after(DUI) end
        stub.addonMeta[addon] = meta
        stub.installedAddOns[addon], stub.loadedAddOns[addon] = true, true
        local back = not opts.asShipped and partsOff(DUI, addon)
        stub.LoadFiles(dir, files, addon, ns)
        if back then back() end
        _G.GetMouseButtonClicked = _G.GetMouseButtonClicked or function() return "" end
        _G.GetMouseFoci = _G.GetMouseFoci or function() return {} end
        _G.C_NamePlate = _G.C_NamePlate or { GetNamePlateForUnit = function() end }

        -- A fade ends at once unless the test times animations.
        if ns.Passage then
            local seconds = ns.Passage.Seconds
            ns.Passage.Seconds = function() return stub.timeAnimations and seconds() or 0 end
        end
        -- A General setting's redraw is done in one frame unless the test sets a slice.
        if ns.Daylight and ns.Daylight.REDRAW_SLICE then ns.Daylight.REDRAW_SLICE, ns.Daylight.HIDDEN_SLICE, ns.Daylight.FIRST_SLICE = math.huge, math.huge, math.huge end
        -- So are a settings page's rows under the fold and a preview made over frames: a slow PC leaves none waiting.
        if ns.Controls and ns.Controls.LATER_MS then ns.Controls.LATER_MS = false end
        if ns.Workspace and ns.Workspace.GROW_MS then ns.Workspace.GROW_MS = math.huge end
        if stub.pluginLoaded then stub.pluginLoaded(ns) end
        stub.FireEvent("ADDON_LOADED", addon)
    end
    local DUI, UF = stub.Load(load)
    stub.plugin = ns
    return DUI, ns, UF
end

-- Is a chunk source ("@path" or a path) one of the files PenUltimate UI's .toc lists?
local pluginFiles = {}
function H.IsPluginFile(source)
    local toc = stub.PLUGIN_TOC
    local set = pluginFiles[toc]
    if not set then
        set = {}
        local dir = toc:gsub("[^/]*$", "")
        local _, files = readToc(toc)
        for _, f in ipairs(files) do set[dir .. f] = true end
        pluginFiles[toc] = set
    end
    local path = tostring(source):gsub("^@", ""):gsub("\\", "/"):gsub("^%./", "")
    return set[path] == true or H.ROOT == "" and path:sub(1, 8) == "PenUltimateUI/" and set[path:sub(9)] == true
end

-- Each OnUpdate script's source, looked up once.
local scriptSource = setmetatable({}, { __mode = "k" })

-- The script tables of the widgets that can have an OnUpdate, in the order the widgets were made, and their widgets.
-- A sweep asks for them each frame, over thousands of widgets, so only the widgets made since the last call are looked at.
-- A new world empties stub.frames in place (stub.Reset), so its first widget is another.
local REGIONS = { Texture = true, MaskTexture = true, FontString = true, Line = true }
local able = { scripts = {}, frames = {}, seen = 0 }
local function scriptTables(list)
    if list[1] ~= able.first or #list < able.seen then
        able = { scripts = {}, frames = {}, seen = 0, first = list[1] }
    end
    local n = #able.scripts
    for i = able.seen + 1, #list do
        local frame = list[i]
        if not REGIONS[rawget(frame, "__type")] then
            n = n + 1
            able.scripts[n], able.frames[n] = rawget(frame, "__scripts") or {}, frame
        end
    end
    able.seen = #list
    return able.scripts, able.frames
end

-- Every frame whose OnUpdate the client would run now (it and its parents shown):
-- { frame, fn, src, line, ours }, ours when the script is in one of the plugin's files. The
-- fake game's widget list (stub.frames) is read in place: the same widgets in the same order as
-- EnumerateFrames, without a call per widget.
function H.OnUpdateFrames()
    local found = {}
    local function visit(frame)
        local onUpdate = frame.__scripts and frame.__scripts.OnUpdate
        if onUpdate and frame:IsVisible() then
            local s = scriptSource[onUpdate]
            if not s then
                local info = debug.getinfo(onUpdate, "S")
                local src = info.source:gsub("^@", "")
                s = { src = src, line = info.linedefined, ours = H.IsPluginFile(src) }
                scriptSource[onUpdate] = s
            end
            found[#found + 1] = { frame = frame, fn = onUpdate, src = s.src, line = s.line, ours = s.ours }
        end
    end
    local list = stub and stub.frames
    if type(list) == "table" then
        local scripts, frames = scriptTables(list)
        for i = 1, #scripts do
            if scripts[i].OnUpdate then visit(frames[i]) end
        end
    else
        local frame = EnumerateFrames(nil)
        while frame do
            visit(frame)
            frame = EnumerateFrames(frame)
        end
    end
    return found
end

-- Runs a frame of s seconds of every OnUpdate a plugin file named so (a Lua pattern) runs now.
function H.StepFile(file, s)
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.ours and d.src:find(file) then stub.RunOnUpdate(d.frame, s) end
    end
end

-- How many of those run the plugin's code.
function H.PluginDriverCount()
    local n = 0
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.ours then n = n + 1 end
    end
    return n
end

-- PenUltimate UI's own animation templates, from the .xml lines of its .toc (Motion.xml). This
-- client makes a TextureCoordTranslation only from XML, and Daylight UI's stub learns only
-- Daylight UI's XML, so the fake learns PenUltimate UI's the same way: a group made from one of
-- them gets its looping and its TextureCoordTranslation, aimed at the region it was made on.
-- The .toc reader above stays Lua-only, so the load-order checks are unchanged.
local templatesOf = {}
local function pluginTemplates()
    local toc = stub.PLUGIN_TOC
    if templatesOf[toc] then return templatesOf[toc] end
    local found, dir = {}, toc:gsub("[^/]*$", "")
    for raw in ((H.read(toc) or "") .. "\n"):gmatch("(.-)\r?\n") do
        local file = raw:gsub("\\", "/"):match("^([^#].-%.xml)%s*$")
        local xml = file and H.read(dir .. file)
        for attrs, body in (xml or ""):gmatch("<AnimationGroup(.-)>(.-)</AnimationGroup>") do
            local name = attrs:match('name="([^"]+)"')
            if name then
                local t = { looping = attrs:match('looping="([^"]+)"'), anims = {} }
                for kind, a in body:gmatch("<(%w+)(.-)/>") do
                    t.anims[#t.anims + 1] = { kind = kind, duration = tonumber(a:match('duration="([^"]+)"')),
                        u = tonumber(a:match('offsetU="([^"]+)"')) or 0, v = tonumber(a:match('offsetV="([^"]+)"')) or 0 }
                end
                found[name] = t
            end
        end
    end
    templatesOf[toc] = found
    return found
end
H.PluginTemplates = pluginTemplates

local function fitTemplates()
    local make = stub.Widget.CreateAnimationGroup
    stub.Widget.CreateAnimationGroup = function(self, name, template, ...)
        local t = type(template) == "string" and pluginTemplates()[template]
        if not t then return make(self, name, template, ...) end
        local g = make(self, name, nil, ...)
        if t.looping then g:SetLooping(t.looping) end
        for _, spec in ipairs(t.anims) do
            local a = g:CreateAnimation("Animation")
            a.__target, a.__offset = self, { spec.u, spec.v }
            if spec.duration then a:SetDuration(spec.duration) end
            function a:GetObjectType() return spec.kind end
            function a:GetOffset() return self.__offset[1], self.__offset[2] end
            function a:GetTarget() return self.__target end
        end
        return g
    end
end

-- The strata frame w is given or has from its parents, read without a call.
local function strataOf(w)
    while w do
        local strata = rawget(w, "__strata")
        if strata then return strata end
        w = rawget(w, "__parent")
    end
end

-- The fake game's Raise asks every frame for its strata, which was most of a page opening's time. Here only a frame of the same strata over
-- the highest one found so far is asked. The result is the same.
local function fitRaise()
    local Widget = stub.Widget
    function Widget:Raise()
        local strata, was, top = self:GetFrameStrata(), self.__level or 0, 0
        for _, w in ipairs(stub.frames) do
            local level = rawget(w, "__level")
            if type(level) == "number" and level > top and w ~= self and strataOf(w) == strata and w.GetFrameStrata then top = level end
        end
        self.__level = math.min(10000, math.max(was, top + 1))
        local delta = self.__level - was
        if delta == 0 then return end
        local function lift(f)
            for _, child in ipairs({ f:GetChildren() }) do
                if type(child.__level) == "number" then child.__level = math.max(child.__level + delta, f.__level + 1) end
                lift(child)
            end
        end
        lift(self)
    end
end

-- The client's animation of a group's alpha, when a test sets stub.timeAnimations: Play notes
-- the time, stub.AnimatedAlpha(region) is the alpha a playing group's Alpha animation shows now
-- (linear, as smoothing NONE), and stub.RunTimers ends a group whose time is up, as the client
-- does: not playing, then its OnFinished. Off, groups stay as Daylight UI's stub keeps them.
local playing = setmetatable({}, { __mode = "k" })

local function groupTime(g)
    local t = 0
    for _, a in ipairs(g.__anims or {}) do t = math.max(t, a:GetStartDelay() + a:GetDuration() + a:GetEndDelay()) end
    return t
end

local function fitAnimations()
    local make = stub.Widget.CreateAnimationGroup
    stub.Widget.CreateAnimationGroup = function(self, ...)
        local g = make(self, ...)
        local play, stop = g.Play, g.Stop
        function g:Play(...)
            self.__startedAt = GetTime()
            if stub.timeAnimations then playing[self] = true end
            return play(self, ...)
        end
        function g:Stop(...)
            playing[self] = nil
            return stop(self, ...)
        end
        return g
    end
    function stub.AnimatedAlpha(region)
        for _, g in ipairs({ region:GetAnimationGroups() }) do
            if g:IsPlaying() and g.__startedAt then
                for _, a in ipairs(g.__anims or {}) do
                    if a:GetObjectType() == "Alpha" then
                        local d = a:GetDuration()
                        local k = d > 0 and math.min(1, math.max(0, (GetTime() - g.__startedAt - a:GetStartDelay()) / d)) or 1
                        return a:GetFromAlpha() + (a:GetToAlpha() - a:GetFromAlpha()) * k
                    end
                end
            end
        end
        return region:GetAlpha()
    end
    local runTimers = stub.RunTimers
    function stub.RunTimers(...)
        local done = {}
        for g in pairs(playing) do
            if g:IsPlaying() and GetTime() - g.__startedAt >= groupTime(g) - 1e-9 and g:GetLooping() == "NONE" then
                done[#done + 1] = g
            end
        end
        for _, g in ipairs(done) do
            playing[g] = nil
            g.__playing = false
            local fn = g.__scripts.OnFinished
            if fn then fn(g, false) end
        end
        return runTimers(...)
    end
end

-- The width of a text's longest line as it wraps (SimpleFontStringAPIDocumentation.lua GetWrappedWidth), and 0 for a text not set yet.
local function fitWrappedWidth()
    local wide = stub.Widget.GetUnboundedStringWidth
    stub.Widget.GetUnboundedStringWidth = function(self)
        if stub.measure and self.__text == nil then return 0 end
        return wide(self)
    end
    stub.Widget.GetWrappedWidth = stub.Widget.GetWrappedWidth or function(self)
        if stub.measure and type(self.__text) == "string" then return (stub.measure(self)) end
    end
end

-- The client refuses addon code a new parent for anything inside an aura button it made, in
-- its initializeFrame and after it. Seen in game (2026-12-17, BugGrabber): "FontString:SetParent():
-- Function call not permitted due to forbidden aspect 'ChangeParent'", raised from
-- AuraContainerCustomFrameProviderMixin:CreateFrame (the unit rows' build), from Daylight UI's
-- StartPainter and from a buff bar repaint after a settings change. stub.parentRefusals counts
-- the refusals.
local function fitAuraParents()
    local setParent = stub.Widget.SetParent
    stub.parentRefusals = 0
    stub.Widget.SetParent = function(self, p)
        if rawget(self, "__inAura") ~= nil then
            local info = debug.getinfo(2, "S")
            local src = info and info.source or ""
            if src:sub(1, 1) == "@" and not src:find("tests[/\\]") then
                stub.parentRefusals = stub.parentRefusals + 1
                error(("%s:SetParent(): Function call not permitted due to forbidden aspect 'ChangeParent'")
                    :format(tostring(rawget(self, "__type"))), 2)
            end
        end
        return setParent(self, p)
    end
    local reset = stub.Reset
    stub.Reset = function(...)
        stub.parentRefusals = 0
        return reset(...)
    end
end

-- What the client keeps from addon code about a piece of an aura button, from the button's first moment: its draw layer. Seen in
-- game (2026-12-31, taint.log): "An attempt to compare a secret value was blocked", on GetDrawLayer, in the button's own
-- initializeFrame. A text's side is taken to be the same. Tests still read both.
local function fitAuraSecrets()
    for _, name in ipairs({ "GetDrawLayer", "GetJustifyH" }) do
        local get = stub.Widget[name]
        stub.Widget[name] = function(self)
            local a, b = get(self)
            local info = rawget(self, "__inAura") ~= nil and debug.getinfo(2, "S")
            local src = info and info.source or ""
            if src:sub(1, 1) ~= "@" or src:find("tests[/\\]") then return a, b end
            return stub.Secret(a), b ~= nil and stub.Secret(b) or nil
        end
    end
end

-- CooldownFrameTemplate is hidden="true" (Blizzard_FrameXMLUtil/Mainline/Cooldown.xml), and a time to run shows it. So what hangs on
-- the cooldown of a frame of the addon's own is not seen until it is given one. The cooldown of an icon the client owns stays
-- shown here: the client gives it its aura's time.
local function fitCooldowns()
    local function clientOwned(cd)
        local p = rawget(cd, "__parent")
        while p do
            if rawget(p, "__type") == "Button" and rawget(p, "SetDurationCooldown") then return true end
            p = rawget(p, "__parent")
        end
        return false
    end
    local function fitTemplate()
        local make = stub.TEMPLATES.CooldownFrameTemplate
        stub.TEMPLATES.CooldownFrameTemplate = function(cd)
            make(cd)
            if not clientOwned(cd) then rawset(cd, "__shown", false) end
        end
    end
    local set, clear, reset = stub.Widget.SetCooldown, stub.Widget.Clear, stub.Reset
    function stub.Widget:SetCooldown(start, duration, ...)
        set(self, start, duration, ...)
        if type(duration) == "number" then self:SetShown(duration > 0) end
    end
    function stub.Widget:Clear(...)
        clear(self, ...)
        if rawget(self, "__type") == "Cooldown" then self:Hide() end
    end
    stub.Reset = function(...)
        reset(...)
        fitTemplate()
    end
end

-- The client's number formatter writes a number by its rules (NumericFormatterAPIDocumentation.lua
-- FormatNumber; NumericRuleFormatterSharedDocumentation.lua): the last breakpoint at or under the
-- value, the value rounded to its step, then each component divided and rounded (Nearest unless it
-- says otherwise). A color answers its parts (Blizzard_SharedXMLBase/Color.lua ColorMixin).
local function fitFormats()
    local function rounded(v, step, how)
        if not step then return v end
        local n, E = v / step, Enum.NumericRuleFormatRounding
        if how == E.Up then
            n = math.ceil(n - 1e-9)
        elseif how == E.Down then
            n = math.floor(n + 1e-9)
        else
            n = math.floor(n + 0.5)
        end
        return n * step
    end
    local function formatNumber(self, v)
        local at
        for _, s in ipairs(self.steps or {}) do
            if v >= s.threshold then at = s end
        end
        if not at then return nil end
        v = rounded(v, at.step, at.rounding)
        if not at.format:find("%%") then return at.format end
        local args = {}
        for i, c in ipairs(at.components or { {} }) do
            args[i] = rounded(c.div and v / c.div or v, c.step, c.rounding)
        end
        return at.format:format(unpack(args))
    end
    local make, color = C_StringUtil.CreateNumericRuleFormatter, _G.CreateColor
    C_StringUtil.CreateNumericRuleFormatter = function()
        local f = make()
        f.FormatNumber = formatNumber
        return f
    end
    local function rgb(self) return self.r, self.g, self.b end
    local function rgba(self) return self.r, self.g, self.b, self.a or 1 end
    _G.CreateColor = function(...)
        local c = color(...)
        c.GetRGB, c.GetRGBA = rgb, rgba
        return c
    end
end

-- The client refuses a secret argument from tainted code to a method its docs mark
-- SecretArguments AllowedWhenUntainted or NotAllowed. The fake game's own guard never fires for
-- addon code, because it asks fromAddon(1) about its own frame. This guard asks about the
-- caller and refuses PenUltimate UI's code only; the fake game, Blizzard's code and Daylight UI pass.
--
-- Most names refuse on every widget type (stub.refusesSecrets, from Daylight UI's
-- tests/widget_api.lua). A few refuse on some types and accept on others (Slider:SetValue
-- refuses, StatusBar:SetValue accepts); SECRET_DOC_TYPES maps those docs to the fake game's types.
-- stub.secretArgErrors counts the refusals and stub.secretArgSites names each call.
local SECRET_DOC_TYPES = {
    SimpleFontAPI = { "Font" },
    SimpleButtonAPI = { "Button", "CheckButton" },
    SimpleEditBoxAPI = { "EditBox" },
    SimpleHTMLAPI = { "SimpleHTML" },
    SimpleMessageFrameAPI = { "MessageFrame", "ScrollingMessageFrame" },
    SimpleSliderAPI = { "Slider" },
    SimpleFontStringAPI = { "FontString" },
    SimpleVectorGraphicsAPI = { "VectorGraphics" },
    SimpleModelAPI = { "Model", "PlayerModel", "DressUpModel", "CinematicModel", "TabardModel" },
    FrameAPICharacterModelBase = { "PlayerModel", "DressUpModel", "CinematicModel", "TabardModel" },
    FrameAPICooldown = { "Cooldown" },
    FrameAPIModelSceneFrame = { "ModelScene" },
    FrameAPIModelSceneFrameActorBase = { "Actor" },
}

-- name -> { [type] = true } for each name some widget type accepts a secret for and another
-- refuses. Errors on a refusing doc SECRET_DOC_TYPES does not map, so a re-pin is caught.
local function typedRefusals()
    local WidgetAPI, Blizz = require("widget_api"), require("blizzard")
    local refuse, accept, file = {}, {}, nil
    local docs = {}
    function docs:AddDocumentationTable(t)
        for _, fn in ipairs(t.Functions or {}) do
            local s = fn.SecretArguments
            if s == "AllowedWhenTainted" then
                accept[fn.Name] = true
            elseif s == "AllowedWhenUntainted" or s == "NotAllowed" then
                refuse[fn.Name] = refuse[fn.Name] or {}
                refuse[fn.Name][file] = true
            end
        end
    end
    local env = setmetatable({ APIDocumentation = docs }, { __index = function() return Blizz.INERT end })
    for name in Blizz.List("") do
        if WidgetAPI.IsWidgetDoc(name) then
            local chunk = assert(loadfile(Blizz.DIR .. name))
            setfenv(chunk, env)
            file = name:gsub("Documentation%.lua$", "")
            chunk()
        end
    end
    local typed = {}
    for name, files in pairs(refuse) do
        if accept[name] then
            typed[name] = {}
            for doc in pairs(files) do
                local types = SECRET_DOC_TYPES[doc]
                if not types then
                    error(("%s refuses a secret to %s; add its widget types to SECRET_DOC_TYPES in tests/pu_harness.lua")
                        :format(doc, name), 0)
                end
                for _, t in ipairs(types) do typed[name][t] = true end
            end
        end
    end
    return typed
end

local function fitSecretArgs()
    local index = getmetatable(_G.UIParent).__index
    local method = need(index, "method", "WidgetMT.__index")
    local isSecret = need(need(method, "guardSecrets", "method"), "isSecret", "guardSecrets")
    local typed = typedRefusals()
    stub.typedSecretRefusals = typed

    local function ours(source)
        if H.IsPluginFile(source) then return true end
        local path = tostring(source):gsub("\\", "/")
        return path:find("PenUltimateUI_Dev/", 1, true) ~= nil and not path:find("PenUltimateUI_Dev/tests/", 1, true)
    end

    -- Raises the client's error when the guard's caller is PenUltimate UI's code.
    local function refuse(k, i)
        local level, info = 3, debug.getinfo(3, "Sl")
        while info and info.what == "C" do
            level = level + 1
            info = debug.getinfo(level, "Sl")
        end
        if not (info and ours(info.source)) then return end
        stub.secretArgErrors = stub.secretArgErrors + 1
        local site = info.short_src .. ":" .. tostring(info.currentline) .. " " .. k
        stub.secretArgSites[site] = (stub.secretArgSites[site] or 0) + 1
        error(("bad argument #%d to '%s' (Secret values are only allowed during untainted execution for this argument.)")
            :format(i, k), 3)
    end

    -- Names refused on every type: the stub's own guard, with the caller check that works. Its
    -- shape matches the stub's instruction for instruction, because the lag checks count every
    -- Lua instruction against budgets measured with it.
    local guarded = {}
    swap(method, "guardSecrets", function(k, m)
        local byM = guarded[k]
        if not byM then byM = setmetatable({}, { __mode = "k" }); guarded[k] = byM end
        local g = byM[m]
        if not g then
            g = function(self, ...)
                for i = 1, select("#", ...) do
                    if isSecret((select(i, ...))) then refuse(k, i); break end
                end
                return m(self, ...)
            end
            byM[m] = g
        end
        return g
    end, "method")

    -- Names refused on some types: a guard set on each widget of a refusing type when it is
    -- made, so the types that accept pay nothing. It looks the method up again through the
    -- fake game, so the method it calls is the one the widget has.
    local byType = {}
    for k, types in pairs(typed) do
        local g = function(self, ...)
            for i = 1, select("#", ...) do
                if isSecret((select(i, ...))) then refuse(k, i); break end
            end
            return index(self, k)(self, ...)
        end
        for t in pairs(types) do
            byType[t] = byType[t] or {}
            byType[t][k] = g
        end
    end
    local function arm(w, objType)
        local add = byType[objType]
        if add then for k, g in pairs(add) do rawset(w, k, g) end end
        return w
    end
    local new = need(_G.CreateFrame, "new", "CreateFrame")
    swap(_G.CreateFrame, "new", function(objType, name, parent, template)
        return arm(new(objType, name, parent, template), objType)
    end, "CreateFrame")
    local createFont = _G.CreateFont
    _G.CreateFont = function(name) return arm(createFont(name), "Font") end

    stub.secretArgErrors, stub.secretArgSites = 0, {}
    local reset = stub.Reset
    stub.Reset = function(...)
        stub.secretArgErrors, stub.secretArgSites = 0, {}
        return reset(...)
    end
end

-- The fake game's SetPoint follows the whole chain of anchors in Lua to refuse a loop. The client
-- does that natively, so a test that counts Lua instructions leaves the check out of its count.
-- The check still runs and still refuses.
local function fitAnchorCount()
    local reached, parts = H.locals({ _G.CreateFrame("Frame").SetPoint }), {}
    for i, name in ipairs({ "checkAnchor", "hangsOff" }) do
        if not reached[name] then error(("Daylight UI's SetPoint no longer reaches a local %q: re-fit tests/pu_harness.lua"):format(name), 0) end
        parts[i] = debug.getinfo(reached[name].value, "S")
    end
    local sethook, gethook, getinfo = debug.sethook, debug.gethook, debug.getinfo
    local own = setmetatable({}, { __mode = "k" })   -- the hook a test gave, by the one set for it
    local inCheck = setmetatable({}, { __mode = "k" })   -- function -> whether it is the check's code
    local function isCheck(fn)
        local d = getinfo(fn, "S")
        local is = false
        for _, at in ipairs(parts) do
            if d.source == at.source and d.linedefined >= at.linedefined and d.linedefined <= at.lastlinedefined then is = true end
        end
        inCheck[fn] = is
        return is
    end
    debug.sethook = function(fn, mask, every, ...)
        if type(fn) ~= "function" or mask ~= "" then return sethook(fn, mask, every, ...) end
        local function count(event, line)
            local running = getinfo(2, "f")
            running = running and running.func
            if running then
                local is = inCheck[running]
                if is == nil then is = isCheck(running) end
                if is then return end
            end
            return fn(event, line)
        end
        own[count] = fn
        return sethook(count, mask, every, ...)
    end
    debug.gethook = function(...)
        local fn, mask, every = gethook(...)
        return own[fn] or fn, mask, every
    end
end

-- With the addon folder as the working folder, its files still load under the name
-- "PenUltimateUI/<file>": the tests tell PenUltimate UI's code from the rest by that name.
local function nameChunks()
    if H.ROOT ~= "" then return end
    local real = loadfile
    _G.loadfile = function(path, ...)
        if type(path) ~= "string" or path:find("^tests/") or not H.IsPluginFile(path) then return real(path, ...) end
        return load(H.read(path), "@PenUltimateUI/" .. path)
    end
end

-- Loads Daylight UI's stub from the checkout and fits it. package.preload["stub"].
function H.loadStub()
    local chunk = assert(H.loadTestFile(H.DUI_TESTS .. "stub.lua"))
    stub = chunk("stub")
    package.loaded.stub = stub
    H.timers()

    fitTimers()
    fitRestrictions()
    if GAME == "retail" then retailWorlds() end
    fitLoad()
    fitReset()
    fitTemplates()
    fitRaise()
    fitAnimations()
    fitWrappedWidth()
    fitAuraParents()
    fitAuraSecrets()
    fitCooldowns()
    fitSecretArgs()
    fitAnchorCount()
    fitFormats()
    _G.GetNumSubgroupMembers = _G.GetNumSubgroupMembers or function() return IsInRaid() and 0 or math.max(0, GetNumGroupMembers() - 1) end

    stub.Holder = holder
    stub.DUI_ROOT = H.DUI_ROOT
    stub.PLUGIN_TOC = (os.getenv("PENULTIMATEUI_TOC") or (H.ROOT .. "PenUltimateUI.toc")):gsub("\\", "/")
    -- The addon folder as seen from the working folder: "" when the suite runs inside it.
    stub.PLUGIN_DIR = stub.PLUGIN_TOC:match("^(.*/)") or ""
    stub.ReadToc = readToc
    stub.LoadPlugin = loadPlugin

    -- Daylight UI's checks ask stub.TocFiles for an addon's files by its name and look for
    -- <name>/<name>.toc. The plugin's .toc is wherever PLUGIN_TOC says.
    local tocFiles = stub.TocFiles
    if tocFiles then
        stub.TocFiles = function(addon)
            if addon ~= stub.PLUGIN_TOC:match("([^/]+)%.toc$") then return tocFiles(addon) end
            local _, files = readToc(stub.PLUGIN_TOC)
            local out = {}
            for _, f in ipairs(files) do out[#out + 1] = { path = stub.PLUGIN_DIR .. f } end
            return out
        end
    end

    nameChunks()

    -- Traces compiled before the swaps above could hold the old locals.
    if jit then jit.flush() end
    stub.Reset()
    return stub
end

-- == Daylight UI's own check files ==

-- Runs Daylight UI's tests/<name>.lua and registers its checks with T.test. spec:
--   skip      check names left out (Daylight UI's own business)
--   rename    { [old name] = new name }
--   env       globals the file sees in place of the real ones
--   fit(L)    called with H.locals of every check before they run, to point the
--             file's lists and helpers at PenUltimate UI
-- Returns the locals, so the caller's own checks can use the file's helpers.
function H.daylightChecks(name, spec)
    spec = spec or {}
    local env
    if spec.env then env = setmetatable(spec.env, { __index = _G, __newindex = _G }) end
    local chunk = assert(H.loadTestFile(H.DUI_TESTS .. name .. ".lua", env))
    local found, test = {}, T.test
    T.test = function(title, fn) found[#found + 1] = { title = title, fn = fn } end
    local fine, problem = pcall(chunk)
    T.test = test
    if not fine then error(problem, 0) end
    local skip, fns, names = {}, {}, {}
    for _, s in ipairs(spec.skip or {}) do skip[s] = true end
    for _, t in ipairs(found) do
        fns[#fns + 1] = t.fn
        names[t.title] = true
    end
    for s in pairs(skip) do
        assert(names[s], "Daylight UI's " .. name .. " has no check called \"" .. s .. "\" any more: re-fit tests/" .. name .. ".lua")
    end
    local L = H.locals(fns)
    function L.set(n, value)
        local u = L[n]
        if not u then error("Daylight UI's " .. name .. " no longer has a local " .. n .. ": re-fit tests/" .. name .. ".lua", 2) end
        debug.setupvalue(u.fn, u.i, value)
        u.value = value
    end
    function L.get(n)
        local u = L[n]
        if not u then error("Daylight UI's " .. name .. " no longer has a local " .. n .. ": re-fit tests/" .. name .. ".lua", 2) end
        return u.value
    end
    if spec.fit then spec.fit(L) end
    if jit then jit.flush() end
    for _, t in ipairs(found) do
        if not skip[t.title] then T.test((spec.rename or {})[t.title] or t.title, t.fn) end
    end
    return L
end

-- Empties a table in place (an allow list every function holding it then sees empty).
function H.empty(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

-- The game's timer with a handle, on the fake game's own: Cancel keeps its callback from running.
function H.timers()
    C_Timer.NewTimer = C_Timer.NewTimer or function(d, f)
        local h = { Cancel = function(self) self.cancelled = true end, IsCancelled = function(self) return self.cancelled == true end }
        C_Timer.After(d, function()
            if h.cancelled then return end
            h.cancelled = true
            f(h)
        end)
        return h
    end
end

-- Puts the module searcher and the stub in place. Called once by tests/run.lua.
function H.install()
    package.preload.stub = H.loadStub
    table.insert(package.loaders, 2, searcher)
    package.loaded.pu_harness = H
end

return H
