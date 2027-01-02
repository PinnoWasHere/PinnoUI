local stub = require("stub")
local C = require("chat_art_world")

-- The Chat page's preview (PenUltimateUI/Settings/WorkspaceChat.lua): its people talk as the page's settings have the real chat write it, and
-- the Message colors page shows each kind of message in its color.

local INFO = { SAY = { r = 1, g = 1, b = 1 }, GUILD = { r = 0.25, g = 1, b = 0.25 }, CHANNEL2 = { r = 1, g = 0.75, b = 0.75 },
    YELL = { r = 1, g = 0.25, b = 0.25 } }

-- The page's tabs, by their place.
local MESSAGES, COLORS = 4, 6

local function world(tab)
    local DUI, ns = C.World()
    ChatTypeInfo, CHAT_SAY_GET = INFO, "%s says: "
    for _ = 1, 4 do stub.RunTimers() end
    ns.Workspace.Open("chat")
    ns.Workspace.SelectTab(tab)
    for _ = 1, 4 do stub.RunTimers() end
    local function lines(which)
        local out = {}
        for _, fs in ipairs(ns.WorkspaceChat.Specimen(which).lines) do if fs:IsShown() then out[#out + 1] = fs end end
        return out
    end
    local function said()
        local out = {}
        for i, fs in ipairs(lines()) do out[i] = fs:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
        return table.concat(out, " / ")
    end
    local function set(key, v)
        DUI:Set("Chat", key, v)
        ns.Workspace.Preview()
        for _ = 1, 2 do stub.RunTimers() end
    end
    return ns, { lines = lines, said = said, set = set }
end

T.test("chat preview: tags, channel numbers, levels and times are as set", function()
    local _, p = world(MESSAGES)
    p.set("timestamps", "none")
    T.eq(p.said(), "[G] [Kael]: Ready for the raid? / [T] [Mira]: Selling silk. / [S] [Rynn]: Nice.")
    p.set("channelNumbers", true)
    T.eq(p.said(), "[G] [Kael]: Ready for the raid? / [2. T] [Mira]: Selling silk. / [S] [Rynn]: Nice.")
    p.set("shortTags", false)
    p.set("levels", true)
    p.set("timestamps", "%H:%M ")
    T.eq(p.said(), "15:27 [Guild] [60] [Kael]: Ready for the raid? / 15:27 [2. Trade] [42] [Mira]: Selling silk. / 15:27 [57] [Rynn] says: Nice.")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("chat preview: names take their class color, and lines the side set", function()
    local _, p = world(MESSAGES)
    p.set("classColors", true)
    T.truthy(p.lines()[1]:GetText():find("%[|cff%x%x%x%x%x%xKael|r%]"))
    p.set("classColors", false)
    T.falsy(p.lines()[1]:GetText():find("|cff%x%x%x%x%x%xKael"))
    T.eq((p.lines()[1]:GetPoint(1)), "TOPLEFT")
    local _, _, _, left = p.lines()[1]:GetPoint(1)
    p.set("align", "right")
    local corner, _, _, right = p.lines()[1]:GetPoint(1)
    T.eq(corner, "TOPRIGHT")
    T.truthy(right > left, "at the far side")
end)

T.test("chat preview: Message colors shows every kind in the game's color, and follows a change", function()
    local ns, p = world(COLORS)
    local function all()
        local out = {}
        for i, fs in ipairs(p.lines("kinds")) do out[i] = fs:GetText() end
        return table.concat(out, " ")
    end
    for _, k in ipairs(ns.WorkspaceChat.KINDS) do T.truthy(all():find("|cff%x%x%x%x%x%x" .. k[2]:gsub("%p", "%%%0") .. "|r"), k[2]) end
    T.truthy(all():find("|cffff4040Yell|r", 1, true))
    INFO.YELL = { r = 0, g = 0, b = 1 }
    stub.FireEvent("UPDATE_CHAT_COLOR", "YELL", 0, 0, 1)
    for _ = 1, 2 do stub.RunTimers() end
    INFO.YELL = { r = 1, g = 0.25, b = 0.25 }
    T.truthy(all():find("|cff0000ffYell|r", 1, true), "the new color")
end)

T.test("chat preview: the kinds listed are the ones the page has a color for", function()
    local ns = world(COLORS)
    local shown, n = {}, 0
    for _, k in ipairs(ns.WorkspaceChat.KINDS) do shown[k[1]] = true end
    local ColorOf, CH = nil, DaylightUI:GetModule("Chat").ns
    ColorOf = CH.Chat.ColorOf
    CH.Chat.ColorOf = function(kind) n = n + 1 T.truthy(shown[kind], kind) return ColorOf(kind) end
    for _, item in ipairs(CH.MESSAGE_COLORS) do item.get() end
    CH.Chat.ColorOf = ColorOf
    T.eq(n, #ns.WorkspaceChat.KINDS)
end)
