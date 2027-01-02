local stub = require("stub")
local L = require("totems_parity")

-- How a thing that runs out goes (PenUltimateUI/Look/Ending.lua, Study 084), on its own, on the totem timers (Buffs/Totems.lua) and in its
-- settings' preview.

local function load()
    stub.timeAnimations = true
    local w = L.load()
    w.DUI:Set("general", "motion", true)
    function w.update()
        local tf = _G.TotemFrame
        tf:GetScript("OnEvent")(tf, "PLAYER_TOTEM_UPDATE")
        stub.RunTimers()
    end
    -- In a row, where the game's layout frame would have them.

    for i, b in ipairs(w.live) do b.Icon.Texture.__center = { 100 + 40 * i, 500 } end
    stub.RunTimers()
    w.update()
    return w
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function global(ns, key, v)
    T.truthy(ns.Links.SetGlobal("ending." .. key, v), key)
    ns.Links.Changed("ending." .. key)
end

local PARTS = { { pts = { { -10, -10 }, { -10, 10 }, { 10, -10 }, { 10, 10 } }, color = { 1, 0, 0 } } }

local function play(ns) return ns.Ending.Play(UIParent, PARTS, { x = 100, y = 100, width = 20, color = { 1, 0, 0 } }) end

-- The driver every ending plays on: the one frame of no other that runs while one plays.
local function driver()
    local f = EnumerateFrames()
    while f do
        local u = f.GetScript and f:IsShown() and f:GetScript("OnUpdate")
        if u and debug.getinfo(u, "S").source:find("Ending%.lua$") then return f end
        f = EnumerateFrames(f)
    end
end

-- Lets s seconds pass in frames, and answers how long an ending played.
local function run(ns, s)
    local d, lasted = driver(), 0
    for _ = 1, math.floor(s / 0.01 + 0.5) do
        stub.Advance(0.01)
        stub.RunOnUpdate(d, 0.01)
        if #ns.Ending.Playing() > 0 then lasted = lasted + 0.01 end
    end
    return lasted
end

T.test("ending: each style plays for its time and leaves nothing on the screen", function()
    local ns = load().ns
    T.eq(ns.Links.Global("ending.style"), "quick", "Quick pop is the default")
    for _, choice in ipairs(ns.Links.GLOBAL["ending.style"].choices) do
        local style = choice[1]
        local lasts = ns.Style.COMIC.ending.lasts[style]
        global(ns, "style", style)
        T.near(play(ns), lasts, 1e-6, style)
        local p = ns.Ending.Playing()[1]
        T.truthy(p.frame:IsShown() and p.pieces[1]:IsShown(), style .. " starts as the thing looked")
        T.near(run(ns, 1), lasts, 0.021, style)
        T.falsy(p.frame:IsShown(), style .. " is gone")
    end
    noErrors()
end)

T.test("ending: Speed shortens it, Size makes it reach further, and with Daylight UI's motion off it does not play", function()
    local w = load()
    local ns = w.ns
    global(ns, "speed", 2)
    T.near(play(ns), 0.12, 1e-6)
    run(ns, 1)
    global(ns, "speed", 1)
    local function reach()
        play(ns)
        run(ns, 0.1)
        local most = 0
        for _, t in pairs(ns.Ending.Playing()[1].bits) do
            if t:IsShown() then most = math.max(most, math.abs(rawget(t, "__vertexOffsets")[4][1])) end
        end
        run(ns, 1)
        return most
    end
    local small = reach()
    global(ns, "size", 1.5)
    T.near(reach() / small, 1.5, 0.05, "half as far again")
    w.DUI:Set("general", "motion", false)
    T.eq(play(ns), 0)
    T.eq(#ns.Ending.Playing(), 0)
    noErrors()
end)

T.test("ending: a totem that goes ends where its timer stood, once, in its element's color, in both looks", function()
    for _, look in ipairs({ "paper", "graphite" }) do
        local w = load()
        local ns = w.ns
        ns.mod.db.totems.look = look
        ns.Totems.Apply()
        stub.RunTimers()
        w.update()
        T.eq(#ns.Ending.Playing(), 0, "none while all four are down")
        local b = w.live[2]
        local x, y = b.Icon.Texture:GetCenter()
        local k = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
        b:Hide()
        local info = _G.GetTotemInfo
        _G.GetTotemInfo = function(slot)
            if slot == b.slot then return false, "", 0, 0, nil end
            return info(slot)
        end
        w.update()
        w.update()
        local now = ns.Ending.Playing()
        T.eq(#now, 1, look .. ": one ending")
        if not w.DUI.IS_RETAIL then                 -- a slot there has no element
            T.eq(now[1].color[1], ns.Style.TOTEMS.elements[b.slot].lo[1], look .. ": its color")
        end
        if look == "paper" then T.eq(now[1].parts.words.text, "41s", "its time stays on the tag") end
        local _, _, _, px, py = now[1].frame:GetPoint(1)
        T.near(px, x * k, 0.01, look .. ": x")
        T.near(py, y * k, 0.01, look .. ": y")
        noErrors()
    end
end)

T.test("ending: the timers that stay hold their places until it is over, then slide to where the game put them", function()
    local w = load()
    local ns = w.ns
    local gone, stays = w.live[2], w.live[3]
    local made
    local create = stays.CreateAnimationGroup
    stays.CreateAnimationGroup = function(...)
        made = create(...)
        return made
    end
    gone:Hide()
    stays.Icon.Texture.__center = { 180, 500 }
    w.update()
    T.truthy(made and made:IsPlaying(), "it slides")
    T.near((made.away:GetOffset()), 40, 0.01, "from where it stood")
    T.near((made.home:GetOffset()), -40, 0.01, "to its place")
    T.near(made.away:GetEndDelay(), ns.Ending.Seconds(), 1e-6, "once the ending is over")
    noErrors()
end)

T.test("ending: four play at once and a fifth only fades, on textures that are used again, and nothing runs at rest", function()
    local ns = load().ns
    for _ = 1, 5 do play(ns) end
    local styles, made = {}, {}
    for i, p in ipairs(ns.Ending.Playing()) do styles[i], made[p] = p.style, true end
    T.eq(table.concat(styles, " "), "quick quick quick quick fade")
    local d = driver()
    run(ns, 1)
    T.falsy(d:IsShown(), "no driver at rest")
    for _ = 1, 5 do play(ns) end
    for _, p in ipairs(ns.Ending.Playing()) do T.truthy(made[p], "used again") end
    noErrors()
end)

T.test("ending: turning the totem timers off ends nothing", function()
    local w = load()
    w.ns.mod.db.totems.enabled = false
    w.ns.Totems.Apply()
    stub.RunTimers()
    T.eq(#w.ns.Ending.Playing(), 0)
    noErrors()
end)

T.test("ending: the preview's middle timer goes when a setting changes, and comes back", function()
    local w = load()
    local ns = w.ns
    ns.Workspace.Open()
    T.truthy(ns.Workspace.Reveal({ page = "general", section = "endings" }))
    stub.RunTimers()
    T.eq(#ns.Ending.Playing(), 0, "nothing plays as the page opens")
    global(ns, "style", "burst")
    ns.Workspace.Refresh()
    T.eq(#ns.Ending.Playing(), 1)
    T.eq(ns.Ending.Playing()[1].style, "burst")
    noErrors()
end)

T.test("ending: Play on the Totems page ends the preview's first timer and drops a new one in, and so does a changed drop in time", function()
    local w = load()
    local ns = w.ns
    ns.Workspace.Open()
    T.truthy(ns.Workspace.Reveal({ page = "totems", section = "animation" }))
    stub.RunTimers()
    local TP = ns.WorkspaceTotemsPreview
    local btn = TP.Row().timers[1]
    btn.Icon.Texture.__center = { 180, 500 }
    local function played(what)
        T.eq(#ns.Ending.Playing(), 1, what .. ": it ends")
        T.eq(btn:GetAlpha(), 0, what .. ": its place is empty")
    end
    TP.Play()
    played("Play")
    run(ns, 1)
    T.eq(#ns.Ending.Playing(), 0, "it is over")
    stub.RunTimers()
    ns.Daylight.SetOwn("totems.paperEase", 400)
    ns.Workspace.Refresh()
    played("a new time")
    ns.Daylight.SetOwn("totems.paperEase", 500)
    ns.Workspace.Refresh()
    T.eq(#ns.Ending.Playing(), 1, "asked for meanwhile, it waits its turn")
    w.DUI:Set("general", "motion", false)
    run(ns, 1)
    stub.RunTimers()
    T.eq(#ns.Ending.Playing(), 0)
    TP.Play()
    T.eq(#ns.Ending.Playing(), 0, "nothing plays with motion off")
    noErrors()
end)
