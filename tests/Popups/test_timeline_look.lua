local stub = require("stub")
local BW = require("bossworld")
require("former_look").Use()

-- Retail's boss timeline in PenUltimate UI's look (TimelineLook.lua), on Daylight UI's own over a fake fight.

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function load()
    local DUI, ns = stub.LoadPlugin({ game = "retail", module = true, before = function()
        require("retailworld").Player({ class = "SHAMAN" })
        BW.Install()
    end })
    stub.RunTimers()
    for _, key in ipairs({ "enabled", "banners.enabled" }) do ns.Daylight.SetOwn(key, true) end
    stub.RunTimers()
    noErrors()
    return DUI, ns, DUI.BossTimeline.Live()
end

-- Two seconds pass for every frame that has something to do.
local function settle()
    for _ = 1, 40 do
        local due, f = {}, EnumerateFrames()
        while f do
            if f.GetScript and f:GetScript("OnUpdate") and f:IsVisible() then due[#due + 1] = f end
            f = EnumerateFrames(f)
        end
        for _, u in ipairs(due) do if u:IsVisible() and u:GetScript("OnUpdate") then stub.RunOnUpdate(u, 0.05) end end
        stub.Advance(0.05)
        stub.RunTimers()
    end
    BW.Frames(1)
end

local function markOf(ns, v, id) return ns.TimelineLook.Of(v).marks[v.entries[id]] end

T.test("boss timeline: PenUltimate UI's track and icons stand in for Daylight UI's, with hidden names in a fight", function()
    local DUI, ns, v = load()
    T.truthy(ns.TimelineLook.On())
    BW.Fight(true)
    local id = BW.Add({ name = "Quaking Stomp", time = 15 })
    settle()
    noErrors()
    local o, e, m = ns.TimelineLook.Of(v), v.entries[id], markOf(ns, v, id)
    T.truthy(o.back:IsVisible() and o.finish.fill:IsVisible())
    T.eq(DUI.Style.GetShell(v.lane):GetAlpha(), 0)
    for _, r in ipairs({ v.endLine, v.tint, e.rim, e.edge, e.glow, e.secs, e.name }) do T.falsy(r:IsVisible()) end
    T.truthy(m.body.fill:IsVisible() and m.tag:IsVisible() and m.name:IsVisible() and e.icon:IsVisible())
    T.eq(m.time:GetText(), "15")
    T.eq(stub.Plain(m.name:GetText()), "Quaking Stomp")
end)

T.test("boss timeline: about to land it turns red, held it is gray and says so", function()
    local _, ns, v = load()
    BW.Fight(true)
    local id = BW.Add({ name = "Quaking Stomp", time = 3.4 })
    local other = BW.Add({ name = "Burn Out", time = 15 })
    settle()
    local m, waiting = markOf(ns, v, id), markOf(ns, v, other)
    T.near((m.plate.fill:GetVertexColor()), ns.Palette.Of(ns.Style.Hex("e8443a"))[1], 1e-3)
    T.eq(m.time:GetText(), "3.4")
    T.rgb({ m.time:GetTextColor() }, ns.Style.COMIC.ink, "black letters on the red tag")
    T.truthy(m.S > waiting.S)
    BW.State(other, "Paused")
    settle()
    T.eq(waiting.time:GetText(), "Held")
    T.rgb({ waiting.time:GetTextColor() }, ns.Style.COMIC.white, "white letters on the dark tag")
    T.eq(ns.Passage.Lit(waiting.held), 1)
    T.falsy(waiting.status:IsShown())
    noErrors()
end)

T.test("boss timeline: landed it is cut in two, called off it slides away whole", function()
    local DUI, ns, v = load()
    DUI:Set("general", "motion", true)
    ns.Daylight.Speed = function() return 0.2 end
    ns.Passage.Seconds = function() return 0.2 end      -- 0 in the fake game
    DUI.Motion.NORMAL = 0.2
    BW.Fight(true)
    local id, off = BW.Add({ name = "Quaking Stomp", time = 1 }), BW.Add({ name = "Burn Out", time = 15 })
    settle()
    local m, gone = markOf(ns, v, id), markOf(ns, v, off)
    BW.State(id, "Finished")
    T.truthy(m.cut and m.cut.frame:IsShown(), "the halves")
    T.falsy(m.body.fill:IsShown())
    BW.State(off, "Canceled")
    T.falsy(gone.cut)
    T.truthy(gone.body.fill:IsShown())
    settle()
    T.falsy(m.cut.frame:IsShown())
    noErrors()

    -- The icon's frame is used again, whole.

    local again = BW.Add({ name = "Wail", time = 20 })
    local more = BW.Add({ name = "Hex", time = 30 })
    settle()
    for _, i in ipairs({ again, more }) do T.truthy(markOf(ns, v, i).body.fill:IsShown() and v.entries[i].icon:GetAlpha() == 1) end
    noErrors()
end)

T.test("boss timeline: a hidden time only counts, and never breaks the look", function()
    local _, ns, v = load()
    BW.Fight(true)
    BW.hideTimes = true
    local id = BW.Add({ name = "Quaking Stomp", time = 12 })
    settle()
    BW.hideTimes = false
    noErrors()
    T.eq(stub.Text(markOf(ns, v, id).time), "12")
end)

T.test("boss timeline: every side and direction of Daylight UI's settings draws, and the settings' sample", function()
    local DUI, ns, v = load()
    BW.Fight(true)
    for _, t in ipairs({ 2, 9, 11, 60 }) do BW.Add({ name = "Burn Out", time = t, blocked = t == 9 }) end
    for _, dir in ipairs({ "vertical", "horizontal" }) do
        for _, land in ipairs({ "start", "end" }) do
            for _, side in ipairs({ "left", "right" }) do
                for key, value in pairs({ dir = dir, land = land, nameSide = side }) do DUI:Set("general", "bossTimeline." .. key, value) end
                settle()
                noErrors()
                T.eq(ns.TimelineLook.Of(v).up, dir == "vertical")
            end
        end
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(1, 1)
        local parts = ns.TimelineLook.Sample("timeline", host)
        ns.TimelineLook.PaintSample(parts[1])
        noErrors()
        T.truthy(ns.TimelineLook.Of(parts[1]).back:IsVisible())
        T.truthy(ns.TimelineLook.Tall() > 26)
    end
end)

T.test("boss timeline: off gives Daylight UI's back as it was, and on again takes it", function()
    local DUI, ns, v = load()
    ns.Daylight.SetOwn("banners.timelineOn", false)
    BW.Fight(true)
    local id = BW.Add({ name = "Quaking Stomp", time = 15 })
    settle()
    local e = v.entries[id]
    local function snap()
        return table.concat({ DUI.Style.GetShell(v.lane):GetAlpha(), tostring(v.endLine:IsVisible()), tostring(e.edge:IsVisible()), tostring(e.secs:IsVisible()),
            tostring(e.secs:GetText()), e.icon:GetAlpha(), table.concat({ e.icon:GetTexCoord() }, ","), table.concat({ e.icon:GetVertexOffset(1) }, ",") }, "|")
    end
    local was = snap()
    for _, key in ipairs({ "banners.timelineOn", "banners.enabled", "enabled" }) do
        ns.Daylight.SetOwn("banners.timelineOn", true)
        ns.Daylight.SetOwn(key, true)
        settle()
        T.truthy(ns.TimelineLook.On(), key)
        T.truthy(snap() ~= was, key)
        ns.Daylight.SetOwn(key, false)
        settle()
        T.falsy(ns.TimelineLook.On(), key)
        T.eq(snap(), was, key)
        T.falsy(ns.TimelineLook.Of(v).marks[e].tag:IsShown())
        ns.Daylight.SetOwn(key, true)
    end
    noErrors()
end)
