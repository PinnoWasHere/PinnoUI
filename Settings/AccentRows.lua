-- The rows of Daylight UI's options that pick its accent or serve it alone: gray, with the reason, while the accent is the
-- player's class color (Daylight.HoldAccent; docs/tasks/lane-final-accent.yaml). The answers join HeldRows.PAGES.

local _, ns = ...
if not ns.ready then return end

local PAGES = ns.HeldRows.PAGES

local CLASS = "While PenUltimate UI is on, Daylight UI's accent is your class color."

local function accent(key)
    if not ns.Daylight.AccentHeld() then return nil end
    if key:find("gradientBorder$") then return "gone", CLASS .. " One color has no gradient to run along a border." end
    if key:find("^accent") then return "gone", CLASS .. " What you set here is kept, and is back when PenUltimate UI is off." end
end

-- The pages with such a row (tests/Look/test_accent.lua looks for one missing here).
for _, id in ipairs({ "appearance", "windows", "InfoPanel.panel", "InfoPanel.meter", "InfoPanel.map", "InfoPanel.databar",
    "Nameplates.plates", "Buffs.buffs", "Buffs.debuffs", "Tooltip.tooltip", "Chat.chat", "Character.window", "NPC.window" }) do
    local other = PAGES[id]
    PAGES[id] = other and function(key, path)
        local state, words, as = other(key, path)
        if state then return state, words, as end
        return accent(key)
    end or accent
end
