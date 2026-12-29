local stub = require("stub")
local W = require("raid_world")

-- Codex's round-one findings on R2 (docs/tasks/raid-r2.yaml corrections.round1).

local function settle()
    stub.UnitWatch()
    for _ = 1, 3 do
        stub.RunTimers()
        stub.RunTickers()
    end
end

-- Counts the calls into the function defined at line of Player.lua while run() runs. A call
-- hook misses calls inside a compiled trace, so the count runs interpreted. The JIT's state and
-- any hook set before are put back through protected cleanup, on an error too, which is then
-- raised again.
local function countCalls(line, run)
    local calls = 0
    local hook, mask, count = debug.gethook()
    local jitOn = jit and jit.status()
    if jit then
        jit.off()
        jit.flush()
    end
    local ok, err = pcall(function()
        debug.sethook(function()
            local info = debug.getinfo(2, "S")
            if info.linedefined == line and info.source:find("UnitFrames/Player.lua", 1, true) then calls = calls + 1 end
        end, "c")
        run()
    end)
    if hook then debug.sethook(hook, mask, count) else debug.sethook() end
    if jit then
        if jitOn then jit.on() else jit.off() end
    end
    if not ok then error(err, 0) end
    return calls
end

local function set(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

-- The highest level any health layer of tile f draws at: the body, its material and the tile's own housings.
local function healthTop(ns, f)
    local top = f.health:GetFrameLevel()
    local m = f.health.material
    for _, frame in ipairs({ m.past, m.view.layer, m.flash.view.layer, m.under, ns.Raid.Rim(f).host,
        ns.Raid.Soft(f).host }) do
        top = math.max(top, frame:GetFrameLevel())
    end
    return top
end

T.test("raid R2 round 1: centered rows, live and sample, draw above every health layer and under the cue", function()
    local DUI, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    -- R3: the live raid of five uses Raid 10's settings and test mode Raid 20's.
    for _, n in ipairs({ 10, 20 }) do
        for _, kind in ipairs({ "buff", "debuff" }) do
            R.Set(kind .. ".count", 1, n)
            R.Set(kind .. ".anchor", "center", n)
            R.Set(kind .. ".wellAlpha", 1, n)
        end
    end
    local tile = R.Tile(2)
    local f, S = tile.Frame(), set(ns, tile)
    local top = healthTop(ns, f)
    for _, kind in ipairs({ "buff", "debuff" }) do
        local kids = { S[kind].container:GetChildren() }
        T.truthy(#kids > 0, kind .. " icons")
        for _, icon in ipairs(kids) do
            T.truthy(icon:GetFrameLevel() > top, ("live %s icon %d over health %d"):format(kind, icon:GetFrameLevel(), top))
            T.truthy(icon:GetFrameLevel() < S.dispel.level, "live icon under the dispel cue")
        end
        local well = S.place[kind]
        T.truthy(well:GetParent():GetFrameLevel() > top, ("%s well %d over health %d")
            :format(kind, well:GetParent():GetFrameLevel(), top))
    end
    DUI.SetTestMode(true)
    stub.RunTimers()
    stub.RunTickers()
    -- Dawnguard carries the sample debuff.
    local sample
    for i = 1, 20 do
        if R.Fixture(i).UnitName == "Dawnguard" then sample = R.Sample(i) end
    end
    local sf, SS = sample.Frame(), set(ns, sample)
    local icon = SS.debuff.icons[1].frame
    T.truthy(icon:IsShown(), "Dawnguard's sample icon")
    T.truthy(icon:GetFrameLevel() > healthTop(ns, sf), ("sample icon %d over health %d")
        :format(icon:GetFrameLevel(), healthTop(ns, sf)))
    DUI.SetTestMode(false)
    W.Clean()
end)

-- The tile's text boxes from the top in px: name and percent { top, bottom }, or nil while hidden.
local function boxes(f)
    local function box(fs, b) return fs:IsShown() and b and { b.top, b.top + b.px } or nil end
    return box(f.text.name, f.boxes.name), box(f.text.percent, f.boxes.percent)
end

T.test("raid R2 round 1: a state word draws at its set size beside the name at any size, with percent on or off (D14)", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local tile = R.Tile(2)
    local f = tile.Frame()
    for _, percent in ipairs({ false, true }) do
        R.Set("percent.on", percent)
        for _, size in ipairs({ 6, 10, 14, 18, 24, 30 }) do
            R.Set("state.size", size)
            stub.units.raid2.dead = true
            stub.FireEvent("UNIT_HEALTH", "raid2")
            T.eq(stub.Text(f.text.percent), ns.Daylight.Text("DEAD"))
            local name, word = boxes(f)
            T.truthy(word, "the word shows")
            T.truthy(name, ("percent %s, state size %d: the name keeps showing"):format(tostring(percent), size))
            T.near(word[2] - word[1], size * f.px.k / ns.Player.REF, 1e-6, "the word at its set size")
            stub.units.raid2.dead = false
            stub.FireEvent("UNIT_HEALTH", "raid2")
            name, word = boxes(f)
            T.truthy(name, "the name shows again")
            if word then
                T.truthy(math.min(name[2], word[2]) - math.max(name[1], word[1]) <= 0, "the percent clears the name")
            end
        end
    end
    -- The default tile keeps the name and the word on their approved lines.
    R.Set("percent.on", nil)
    R.Set("state.size", nil)
    stub.units.raid2.dead = true
    stub.FireEvent("UNIT_HEALTH", "raid2")
    local name, word = boxes(f)
    T.truthy(name and word, "name over DEAD")
    local nameBase, pctBase = R.Baselines(R.Settings())
    local A = ns.Style.UNIT.ascent
    T.near(name[1] + A * ns.Style.RAID.name.size, math.floor(nameBase + 0.5), 1e-6, "the name's two-line spot")
    T.near(word[1] + A * ns.Style.RAID.percent.size, math.floor(pctBase + 0.5), 1e-6, "the word on the percent's line")
    W.Clean()
end)

T.test("raid R2 round 1: the name clears the dispel square at every square size", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local tile = R.Tile(2)
    local f = tile.Frame()
    for size = 3, 14 do
        R.Set("dispel.size", size)
        local d = set(ns, tile).dispel
        local _, _, _, x = d.square:GetPoint(1)
        local right = x + d.square:GetWidth()
        local px = ns.Geometry.Px(f.frame, 1)
        local left = f.boxes.name.x * px - f.text.name:GetWidth() / 2
        T.truthy(left >= right, ("square size %d ends at %.1f px, the name starts at %.1f px")
            :format(size, right / px, left / px))
    end
    W.Clean()
end)

T.test("raid R2 round 1: the player's own tile never fades for range, on any raid token", function()
    local DUI, ns = W.Load({ raid = 20 })
    DUI:Set("UnitFrames", "range.enabled", true)
    local R = ns.Raid
    local me = stub.units.player
    me.inRange = stub.Secret(false)
    settle()
    T.eq(R.Tile(1).unit, "raid1")
    T.eq(stub.Plain(R.Tile(1).Frame().frame:GetAlpha()), 1, "self on raid1 stays whole")
    -- The roster moves the player to raid18.
    local other = stub.units.raid18
    stub.units.raid1, stub.units.raid18 = other, me
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
    local tile
    for i = 1, 20 do
        if R.Tile(i).unit == "raid18" then tile = R.Tile(i) end
    end
    T.eq(stub.Plain(tile.Frame().frame:GetAlpha()), 1, "self on raid18 stays whole")
    W.Clean()
end)

T.test("raid R2 round 1: Raid 40's own lists reach the live holders after it stops following Raid 10", function()
    local DUI, ns = W.Load({ raid = 40 })
    stub.groupSize = 40
    DUI:Set("UnitFrames", "auraLists.watch.spells", "21562 17")
    local R = ns.Raid
    -- R3: forty players use Raid 40's settings and twenty Raid 20's.
    R.Set("buff.count", 2, 40)
    R.Set("buff.count", 2, 20)
    local S = set(ns, R.Tile(3))
    T.isnil(S.buff.container.__groups.buffs.opts.candidateFilters.includeSpellIDs, "Raid 10's none")
    DUI:Set("UnitFrames", "raid40.follow", false)
    DUI:Set("UnitFrames", "raid40.auras.buffs.only", "watch")
    R.Apply()
    local ids = S.buff.container.__groups.buffs.opts.candidateFilters.includeSpellIDs
    T.truthy(ids and ids[21562], "Raid 40's watch list on the live holder")
    -- Twenty players use Raid 20's setup, which still follows Raid 10.
    stub.groupSize = 20
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.isnil(S.buff.container.__groups.buffs.opts.candidateFilters.includeSpellIDs, "back to Raid 10's none")
    stub.groupSize = nil
    W.Clean()
end)

T.test("raid R2 round 1: tiles retired by a child replacement leave the shared range ticker", function()
    local DUI, ns = W.Load({ raid = 40 })
    DUI:Set("UnitFrames", "range.enabled", true)
    local R = ns.Raid
    settle()
    for gi = 1, 6 do
        local h = R.Header(gi)
        local b = CreateFrame("Button", nil, h, h:GetAttribute("template"))
        h:SetAttributeNoHandler("child1", b)
        h:GetScript("OnAttributeChanged")(h, "child1", b)
        b:SetAttributeNoHandler("unit", "raid" .. ((gi - 1) * 5 + 1))
        R.Apply()
    end
    settle()
    local line = debug.getinfo(R.Tile(1).RangeTick, "S").linedefined
    T.eq(countCalls(line, stub.RunTickers), 40, "one range read per tile")
    W.Clean()
end)

T.test("raid R2 round 1: the range read count puts back the JIT's state and an earlier hook, on an error too", function()
    if not jit then return end
    local before = jit.status()
    local outer, outerMask, outerCount = debug.gethook()
    local mine = function() end
    debug.sethook(mine, "r")
    local ok = pcall(function()
        for _, on in ipairs({ false, true }) do
            if on then jit.on() else jit.off() end
            countCalls(0, function() end)
            T.eq(jit.status(), on, "JIT " .. tostring(on) .. " kept")
            T.eq(debug.gethook(), mine, "the earlier hook kept")
            local raised = pcall(countCalls, 0, function() error("injected ticker failure") end)
            T.falsy(raised, "the error raised again")
            T.eq(jit.status(), on, "JIT " .. tostring(on) .. " kept after an error")
            local hook, mask = debug.gethook()
            T.eq(hook, mine, "the earlier hook kept after an error")
            T.eq(mask, "r", "its mask kept")
        end
    end)
    if outer then debug.sethook(outer, outerMask, outerCount) else debug.sethook() end
    if before then jit.on() else jit.off() end
    T.truthy(ok, "the checks ran")
end)
