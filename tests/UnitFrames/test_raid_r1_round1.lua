local stub = require("stub")
local W = require("raid_world")

-- Codex round one on Raid R1 (docs/tasks/raid-r1.yaml corrections.round1).

local function near(a, b, label)
    T.truthy(math.abs(a - b) < 0.0001, (label or "") .. " expected " .. b .. ", got " .. a)
end

-- Counts each tile's SetUnit calls from now on.
local function countSetUnit(R, n)
    local calls = { n = 0 }
    for i = 1, n do
        local tile = R.Tile(i)
        local set = tile.SetUnit
        tile.SetUnit = function(...)
            calls.n = calls.n + 1
            return set(...)
        end
    end
    return calls
end

T.test("raid R1 round 1: a repeated unit assignment is a no-op, a changed one swaps once", function()
    local _, ns = W.Load({ raid = 40 })
    local R = ns.Raid
    local calls = countSetUnit(R, 40)
    -- Forever's state driver shows the headers again; each header assigns every child again.
    for gi = 1, 8 do
        for j = 1, 5 do
            local b = R.Header(gi):GetAttribute("child" .. j)
            W.Assign(b, b:GetAttribute("unit"))
        end
    end
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(calls.n, 0, "unchanged assignments swap nothing")
    W.SwapGroups(2, 40)
    T.eq(R.Tile(5).unit, "raid40", "raid40 joins group one")
    T.eq(R.Tile(36).unit, "raid2", "raid2 joins group eight")
    T.eq(calls.n, 9, "only the nine slots whose unit changed")
    -- A new member on an unchanged token: the tile's own roster event follows them.
    stub.units.raid3 = W.Member("Newcomer", "PRIEST", 37)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(stub.Text(R.Tile(2).Frame().text.name), "Newcomer")
    T.eq(stub.Text(R.Tile(2).Frame().text.percent), "37%")
    W.Clean()
end)

T.test("raid R1 round 1: a driver that fails to register on header four leaves no header driven", function()
    local _, ns = W.Load({ raid = 40, on = false })
    local R = ns.Raid
    ns.Daylight.SetOwn("raid.enabled", true)
    ns.Daylight.SetOwn("raid.enabled", false)
    local register = _G.RegisterStateDriver
    _G.RegisterStateDriver = function(f, ...)
        if f == R.Header(4) then error("injected driver failure") end
        return register(f, ...)
    end
    ns.Daylight.SetOwn("raid.enabled", true)
    _G.RegisterStateDriver = register
    T.falsy(R.StoodIn(), "the failed start gives the stand-in back")
    ns.Daylight.SetOwn("raid.enabled", false)
    stub.RunDrivers()
    for gi = 1, 8 do
        T.falsy(R.Header(gi):IsShown(), "header " .. gi .. " stays hidden")
        T.isnil(R.Header(gi).__stateDriver and R.Header(gi).__stateDriver.visibility, "header " .. gi .. " driver")
    end
    for i = 1, 40 do
        local b = R.Header(math.floor((i - 1) / 5) + 1):GetAttribute("child" .. ((i - 1) % 5 + 1))
        T.falsy(b:IsVisible(), "button " .. i .. " takes no clicks unseen")
    end
    stub.errors = {}
    W.Clean()
end)

T.test("raid R1 round 1: a failed header build gives the raid back and the retry builds all forty", function()
    local _, ns = W.Load({ raid = 40, on = false })
    local R = ns.Raid
    local create, failed = _G.CreateFrame, false
    _G.CreateFrame = function(kind, name, ...)
        if name == "PenUltimateUIRaidGroup4Header" and not failed then
            failed = true
            error("injected header failure")
        end
        return create(kind, name, ...)
    end
    ns.Daylight.SetOwn("raid.enabled", true)
    _G.CreateFrame = create
    T.truthy(failed)
    T.falsy(R.StoodIn(), "no stand-in with missing tiles")
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), true, "Daylight UI's raid back")
    stub.errors = {}
    ns.Daylight.SetOwn("raid.enabled", false)
    ns.Daylight.SetOwn("raid.enabled", true)
    T.truthy(R.StoodIn(), R.Why())
    T.truthy(R.Header(8), "eight headers")
    T.truthy(R.Tile(40), "forty tiles")
    T.eq(R.Tile(40).unit, "raid40")
    W.Clean()
end)

T.test("raid R1 round 1: with raid frames in a party, Daylight UI's party and ours never both show", function()
    local DUI, ns, UF = W.Load({ party = false })
    local R = ns.Raid
    local function settle()
        stub.RunTimers()
        stub.RunDrivers()
    end
    DUI:Set("UnitFrames", "raid.showInParty", true)
    settle()
    T.truthy(R.StoodIn(), R.Why())
    T.truthy(UF.Party.header:IsVisible(), "PenUltimate UI's Party off: Daylight UI's party shows")
    T.falsy(R.Header(1):IsVisible(), "PenUltimate UI's raid stays out of the party")
    T.falsy(R.Running())
    -- PenUltimate UI's Party takes the party, then the player turns Daylight UI's party back on.
    ns.Daylight.SetOwn("party.enabled", true)
    settle()
    T.truthy(R.Header(1):IsVisible(), "Party stood in: our raid takes the party")
    T.falsy(UF.Party.header:IsVisible())
    T.falsy(ns.Party.Header():IsVisible(), "Party steps aside")
    DUI:Set("UnitFrames", "party.enabled", true)
    settle()
    T.falsy(ns.Party.StoodIn(), "Party yielded")
    T.truthy(UF.Party.header:IsVisible(), "Daylight UI's party back")
    T.falsy(R.Header(1):IsVisible(), "our raid leaves the party to it")
    W.Clean()
end)

T.test("raid R1 round 1: /dui test shows only the groups shown", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local function test(on)
        DUI.SetTestMode(on)
        stub.RunTimers()
        stub.RunTickers()
    end
    -- Samples built and started once, then a second test after groups went to one.
    test(true)
    test(false)
    -- R3: test mode shows the page's size, Raid 20 by default.
    R.Set("groups", 1, 20)
    test(true)
    for i = 1, 5 do T.truthy(R.Sample(i).Frame().frame:IsShown(), "sample " .. i) end
    -- R2: a sample past the groups shown is not started at all.
    for i = 6, 20 do T.isnil(R.Sample(i), "sample " .. i .. " past group one") end
    R.Set("groups", 2)
    stub.RunTimers()
    stub.RunTickers()
    T.truthy(R.Sample(10).Frame().frame:IsShown(), "group two again")
    T.isnil(R.Sample(11))
    DUI.SetTestMode(false)
    stub.RunTimers()
    W.Clean()
end)

-- The shown lines' boxes, top and bottom from the body's top in reference px.
local function boxes(ns, f)
    local A, out = ns.Style.UNIT.ascent, {}
    for _, key in ipairs({ "name", "percent" }) do
        if f.text[key]:IsShown() then
            local b = f.boxes[key]
            out[#out + 1] = { key = key, top = b.top, bottom = b.top + b.px, base = b.top + A * b.px }
        end
    end
    return out
end

T.test("raid R1 round 1: every tile height shows both lines the player turned on, overlapping on a short tile (D14)", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local f = R.Tile(1).Frame()
    for height = 14, 60 do
        R.Set("height", height)
        local body = height - 3
        local list = boxes(ns, f)
        T.eq(#list, 2, height .. ": the name and the percent show")
        T.truthy(list[1].top >= -0.5, ("%d: the name starts %.1f in a %d body"):format(height, list[1].top, body))
    end
    R.Set("height", 14)
    local list = boxes(ns, f)
    T.truthy(list[1].bottom > list[2].top, "on a short tile the two lines overlap")
    W.Clean()
end)

T.test("raid R1 round 1: a single line sits on the approved art's single-line baseline", function()
    local _, ns = W.Load({ raid = 5 })
    local R, RA = ns.Raid, ns.Style.RAID
    local f = R.Tile(1).Frame()
    R.Set("percent.on", false)
    local nameBase = R.Baselines(R.Settings())
    local body = RA.tile.h - RA.strip.h
    near(nameBase, body * RA.name.single, "name alone")
    near(boxes(ns, f)[1].base, math.floor(body * RA.name.single + 0.5), "name baseline on the pixel grid")
    R.Set("percent.on", true)
    R.Set("name.on", false)
    local _, pctBase = R.Baselines(R.Settings())
    near(pctBase, body * RA.percent.single, "percent alone")
    near(boxes(ns, f)[1].base, math.floor(body * RA.percent.single + 0.5), "percent baseline on the pixel grid")
    W.Clean()
end)

-- The lowest edge of the drawn rim on tile f, strokes or ink, in px from its top.
local function rimFoot(R, f)
    local foot = 0
    local lists = { f.health.material and f.health.material.strokes or {} }
    local rim = R.Rim and R.Rim(f)
    if rim then lists[#lists + 1] = rim.strokes or {} end
    local ink = rim and rim.ink and rim.ink.border
    if ink and ink.on and rim.last.border.alpha > 0 then
        local v = {}
        for n in ink.key:gmatch("[^:]+") do v[#v + 1] = tonumber(n) end
        for i = 7, #v, 2 do foot = math.max(foot, v[i]) end     -- the outline's corners
    end
    for _, list in ipairs(lists) do
        for _, item in ipairs(list) do
            if item.tint and item.tint.a == "matBorder" and item.alpha > 0 then
                foot = math.max(foot, item.y + item.h)
            end
        end
    end
    return foot
end

T.test("raid R1 round 1: the rim encloses the power strip, as 032 A's raidTile polygon does", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local f = R.Tile(1).Frame()
    local h = ns.Style.RAID.tile.h
    T.eq(f.px.frameH, h)
    T.truthy(rimFoot(R, f) >= h, "the rim reaches the tile's foot, got " .. rimFoot(R, f))
    near(f.material.border.size or 0, 0, "the body draws no rim of its own")
    R.Set("stripHeight", 0)
    T.truthy(rimFoot(R, f) >= h and rimFoot(R, f) <= h + 1, "no strip: the rim is the body's")
    R.Set("stripHeight", 5)
    T.truthy(rimFoot(R, f) >= 24, "a taller strip inside the same tile")
    W.Clean()
end)
