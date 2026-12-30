local stub = require("stub")
local R = require("reach")

-- PinnoUI on Daylight UI's own chat module with its speech bubbles on (test_bubbles, test_opacity_surfaces).

local M = {}

-- before(): runs before the addon loads. Returns PinnoUI's namespace, the chat module's and Daylight UI.
function M.load(before)
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        if before then before() end
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
    end })
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    _G.Ambiguate = function(name) return (name:gsub("%-.*", "")) end
    _G.GetPlayerInfoByGUID = function(guid) return "", guid:match("^Player%-(%u+)") end
    _G.ChatTypeInfo = { SAY = { r = 1, g = 1, b = 1 }, YELL = { r = 1, g = 0.25, b = 0.25 }, PARTY = { r = 0.67, g = 0.67, b = 1 },
        MONSTER_SAY = { r = 1, g = 1, b = 0.62 }, EMOTE = { r = 1, g = 0.5, b = 0.25 } }
    stub.measure = stub.PixelMeasure()
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    R.set(ns, "enabled", true)
    return ns, DUI:GetModule("Chat").ns, DUI
end

return M
