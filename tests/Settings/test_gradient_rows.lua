-- The Gradients page shows a pair only while something draws in it.

local stub = require("stub")
local L = require("plates_parity")

-- The labels the page shows now: { ["Casts / Cast"] = true }.
local function shown(w)
    w:open("general", "Gradients")
    for _ = 1, 3 do stub.RunTimers() end
    local out = {}
    for _, x in ipairs(w:controls()) do
        if not (x.c.o.hidden and x.c.o.hidden()) then out[x.section .. " / " .. x.label:gsub(", %a+ end$", "")] = true end
    end
    return out
end

T.test("gradients page: a cast's and an interrupt's pairs come with what draws in them", function()
    local w = L.load()
    local DUI, retail = w.DUI, w.ns.Daylight.Retail()
    DUI:Set("UnitFrames", "casts.kickColor", false)
    DUI:Set("Nameplates", "castKickColor", false)
    local rows = shown(w)
    T.truthy(rows["Casts / Cast"], "plates fill a cast with its pair")
    T.falsy(rows["Casts / Interrupt on cooldown"], "Interrupt colors is off")
    T.falsy(rows["Casts / Can't interrupt (nameplates)"], "so nothing is gray either")
    DUI:Set("Nameplates", "castKickColor", true)
    rows = shown(w)
    T.truthy(rows["Casts / Interrupt on cooldown"], "Interrupt colors is on")
    T.eq(rows["Casts / Can't interrupt (nameplates)"] == true, retail, "only retail tells which cannot be interrupted")
end)
