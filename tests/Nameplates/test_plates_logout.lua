local stub = require("stub")

-- A plate given back after Daylight UI took its defaults out of the settings, as at a reload
-- (docs/tasks/bug-preview-cold.yaml).

T.test("plates: nothing of Daylight UI's is placed once its defaults are gone from the settings", function()
    local DUI, ns = stub.LoadPlugin({ module = true, nameplates = true })
    stub.RunTimers()
    local n = DUI:GetModule("Nameplates").ns
    local host = CreateFrame("Frame", nil, UIParent)
    local p = ns.Daylight.Plates.NewSample(host, "MAGE").p
    p.subPx = 0
    T.eq(ns.Daylight.Plates.Replace(p), true, "fixture: it is placed in play")
    p.factionOn = true
    DUI.DB.OnLogout()
    T.isnil(n.cfg.nameSize, "fixture: the defaults are gone")
    T.eq(ns.Daylight.Plates.Replace(p), false)
    T.eq(table.concat(stub.errors, "\n"), "")
end)
