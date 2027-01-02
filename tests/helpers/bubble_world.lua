local stub = require("stub")
local R = require("reach")

-- PenUltimate UI on Daylight UI's own chat module with its speech bubbles on (test_bubbles, test_opacity_surfaces).

local M = {}

-- The client's font families: each reads back as its first member.
local function families()
    _G.CreateFontFamily = function(name, members)
        local f = stub.NewWidget("Font", name)
        f:SetFont(members[1].file, members[1].height, members[1].flags)
        return f
    end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function() _G.CreateFontFamily = nil end)
end

-- stub.PixelMeasure for a text with line breaks, which the client starts a new line at.
local function measure()
    local one = stub.PixelMeasure()
    return function(fs, unbounded)
        local text = fs.__text
        if type(text) ~= "string" or not text:find("\n") then return one(fs, unbounded) end
        local wide, high = 0, 0
        for line in (text .. "\n"):gmatch("(.-)\n") do
            fs.__text = line
            local w, h = one(fs, unbounded)
            wide, high = math.max(wide, w), high + h
        end
        fs.__text = text
        return wide, high
    end
end

-- before(): runs before the addon loads. Returns PenUltimate UI's namespace, the chat module's and Daylight UI.
function M.load(before)
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        if before then before() end
        families()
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
    stub.measure = measure()
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()
    R.set(ns, "enabled", true)
    return ns, DUI:GetModule("Chat").ns, DUI
end

return M
