local stub = require("stub")
local LV = require("rail_levels")

-- The bars rose Player.BODY_RISE levels so the rails fit under them (docs/tasks/rail-layered.yaml);
-- every neighbour of the bars rose with them (corrections round one, finding 4). Each frame on
-- the Player and the Target and on the parts docked to them (the cast bar, the aura rows and
-- their buttons) stands at the same level against the health bar as on main before the layered
-- rails, with the review's settings and the defaults (tests/data/rail_levels_c9de28d.lua). The
-- records hold the former look's places and pieces, so of the Player's and the Target's own
-- frames only the levels are read; an aura row's line is read whole.

local BEFORE = dofile(stub.PLUGIN_DIR .. "tests/data/rail_levels_c9de28d.lua")
local QUIET = dofile(stub.PLUGIN_DIR .. "tests/data/rail_levels_quiet.lua")
local DAYLIGHT = dofile(stub.PLUGIN_DIR .. "tests/data/rail_levels_daylight.lua")

-- The lines of list that are not an aura row's.
local function bodyOnly(list)
    local out = {}
    for _, x in ipairs(list) do
        if not x:find("AuraContainer", 1, true) then out[#out + 1] = x end
    end
    return out
end

-- list with each line that is not an aura row's as its case, its frame's chain and its level.
local function levels(list)
    local out, seen = {}, {}
    for _, x in ipairs(list) do
        local case, chain, lv = x:match("^([^|]+)| ([^|]+)|[^|]+|[^|]+| (%-?%d+)$")
        local key = not x:find("AuraContainer", 1, true) and ("%s| %s| %s"):format(case, chain, lv) or x
        if key == x or not seen[key] then out[#out + 1] = key end
        seen[key] = true
    end
    return out
end

-- The record want without the layers behind the bars that hold only a glow or a shadow, which the
-- comic look leaves at 0, with the print it draws behind each body and what it
-- lays on each piece of healing and shielding under way, a level over the piece. Those pieces stand in a frame
-- that cuts them to the health bar.
local function comic(want)
    local out = {}
    for _, x in ipairs(want) do
        if not x:find("PlayerCastBar Frame<Frame<Frame | -1", 1, true) then out[#out + 1] = x end
        local body = x:match("^([^|]+| PenUltimateUI%u%l+Frame )StatusBar<F | 5$")
        if body then
            out[#out + 1] = body .. "Frame<Frame<F | -5"
            for _, lv in ipairs({ 5, 6 }) do out[#out + 1] = body .. "StatusBar<StatusBar<F | " .. lv end
        end
    end
    for i, x in ipairs(out) do
        if x:find("| PenUltimateUI%u%l+Frame [%a<]-StatusBar<F | [456]$") then out[i] = x:gsub("StatusBar<F ", "StatusBar<Frame<F ") end
    end
    return out
end

-- The lines that differ between want and now, sorted; "" when none.
local function differ(want_, now)
    local want, got = {}, {}
    for _, x in ipairs(want_) do want[x] = (want[x] or 0) + 1 end
    for _, x in ipairs(now) do got[x] = (got[x] or 0) + 1 end
    local bad = {}
    for x, n in pairs(want) do
        if (got[x] or 0) ~= n then bad[#bad + 1] = ("main had %d, now %d: %s"):format(n, got[x] or 0, x) end
    end
    for x, n in pairs(got) do if not want[x] then bad[#bad + 1] = ("now %d, main had none: %s"):format(n, x) end end
    table.sort(bad)
    return table.concat(bad, "\n")
end

-- The aura rows under Daylight UI's look. Every line but the aura buttons' is main's before the
-- layered rails; the buttons' time and count stand on a text layer (native fix 1).
T.test("rail levels: every neighbour of the bars keeps its level against them, with the review's settings and the defaults", function()
    T.truthy(#BEFORE > 100, "the record holds the frames")
    local now = LV.all({ ["auras.look"] = "daylight" })
    T.eq(differ(comic(levels(bodyOnly(BEFORE))), levels(bodyOnly(now))), "")
    T.eq(differ(comic(levels(DAYLIGHT)), levels(now)), "")
end)

-- The aura rows under Quiet Helpful (docs/tasks/p2-unit-auras.yaml): the same lines but the aura
-- buttons', whose rim and halo layers stand over the health fill and their time and count over those.
T.test("rail levels: under Quiet Helpful the aura layers stand over the health bar", function()
    local now = LV.all({ ["auras.look"] = "quiet" })
    T.eq(differ(comic(levels(QUIET)), levels(now)), "")
    for _, x in ipairs(now) do
        local lv = tonumber(x:match("| (%-?%d+)$"))
        if x:find("AuraContainer", 1, true) then T.truthy(lv >= 1, x) end
    end
end)
