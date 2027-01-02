local stub = require("stub")
local L = require("bars_parity")

-- The rows of Daylight UI's Action bars page that rule the key's text, while PenUltimate UI has that key on its tag.

local function held(DUI, label)
    local O = DUI.Options
    local page = O.GetPage("ActionBars.bars")
    for _, group in ipairs(page.groups) do
        for _, item in ipairs(group.items) do
            if item.label == label then return O.IsDisabled(page, item) == true end
        end
    end
    error("no row " .. label)
end

T.test("held rows: the key's color and place are PenUltimate UI's while its tag is there", function()
    local w = L.load()
    local DUI, ns = w.DUI, w.ns
    DUI:Set("ActionBars", "look.keybind", true)
    for _, on in ipairs({ true, false }) do
        ns.Daylight.SetOwn("actionbars.enabled", on)
        for _ = 1, 6 do stub.RunTimers() end
        for _, label in ipairs({ "Keybind color", "Keybind position", "Keybind X offset", "Keybind Y offset" }) do T.eq(held(DUI, label), on, label) end
        T.eq(held(DUI, "Keybind size"), false, "the key's size is Daylight UI's")
        T.eq(held(DUI, "Short keybinds"), false, "and so is how it is written")
    end
end)
