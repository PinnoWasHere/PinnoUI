-- /puui test and /dui test (docs/tasks/lane-look-unlock.yaml, D33).
local stub = require("stub")
local W = require("unlock_world")
local MINE = W.MINE

local function pui(words) SlashCmdList.PENULTIMATEUI(words) end
local function dui(words) SlashCmdList.DAYLIGHTUI(words) end

T.test("test mode: /puui test has PenUltimate UI's samples and checkboxes alone, /dui test everything", function()
    local DUI, ns = W.Load()
    local function rows()
        local out = {}
        for _, r in ipairs(DUI.TestBox.rows) do if r.key and r:IsShown() then out[r.key] = true end end
        return out
    end
    pui("test")
    T.truthy(DUI.testMode)
    local mine = rows()
    T.truthy(mine[MINE .. "target"])
    T.truthy(mine.loot, "the loot feed wears the look")
    for _, key in ipairs({ "procs", "combattext", "buffreminder" }) do
        T.falsy(mine[key], key)
        T.falsy(DUI.TestPartShown(key), key .. "'s sample")
    end
    T.truthy(ns.UnitSamples.Sample("target"))
    pui("test raid")
    T.truthy(DUI.testMode and DUI.testRaid, "switches to the raid")
    pui("test raid")
    T.falsy(DUI.testMode, "and off")
    dui("test")
    T.truthy(rows().procs, "/dui test shows all")
    T.truthy(rows()[MINE .. "target"])
    pui("test")
    T.truthy(DUI.testMode, "/puui test takes over from it")
    T.falsy(rows().procs)
    ns.Daylight.SetOwn("enabled", false)
    DUI.SetTestMode(false)
    pui("test")
    T.truthy(DUI.TestPartShown("procs"), "with PenUltimate UI off it is Daylight UI's")
    W.Done(DUI)
end)
