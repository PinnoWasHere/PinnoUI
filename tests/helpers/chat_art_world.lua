-- PenUltimate UI's chat on Daylight UI's real chat module, for the chat art tests
-- (docs/tasks/p1-chat-art-hide.yaml): the main window, one undocked window (ChatFrame2) and a
-- second panel.

local stub = require("stub")

local M = {}

local function frames()
    _G.CHAT_FRAMES = { "ChatFrame1", "ChatFrame2" }
    for i = 1, 2 do
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame" .. i, UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame" .. i .. "EditBox", UIParent)
    end
    _G.ChatFrame1.isDocked = true
    _G.DEFAULT_CHAT_FRAME = _G.ChatFrame1
end
M.Frames = frames

-- o.before(DUI) sets the player's profile before PenUltimate UI's chat is switched on; o.on false
-- leaves it off; o.saved loads a saved DaylightUIDB, as a reload does; o.loaded(DUI, ns) runs
-- once both are loaded, before the login and PenUltimate UI's first chat run.
function M.World(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        frames()
        if o.saved then _G.DaylightUIDB = o.saved end
    end })
    if o.loaded then o.loaded(DUI, ns) end
    stub.FireEvent("PLAYER_LOGIN")
    if not o.saved then DUI:Set("PenUltimateUI", "chat.enabled", false) end
    stub.RunTimers()
    if o.before then o.before(DUI) end
    stub.RunTimers()
    if o.on ~= false and not o.saved then
        DUI:Set("PenUltimateUI", "chat.enabled", true)
        stub.RunTimers()
    end
    M.Size(ns, 400, 180)
    return DUI, ns, stub.chatModule
end

-- The lines' laid-out size, as the client gives it.
function M.Size(ns, w, h)
    local lines, inst = ns.Daylight.Chat.Lines(), ns.ChatPanel.Instance()
    for _, f in ipairs({ lines, inst and inst.area }) do if f then f:SetSize(w, h) end end
    ns.ChatPanel.Layout()
    stub.RunTimers()
end

-- Daylight UI's chat parts now (public API.Parts on the holder).
function M.Parts(ns) return ns.API.Parts(ns.Daylight.Chat.Holder()) end

-- Every chat window shell, by name.
function M.Shells(ns)
    local p = M.Parts(ns)
    local out = { panel = p.panel, side = p.side }
    for i, s in ipairs(p.floats) do out["float" .. i] = s end
    return out
end

function M.HiddenAll(ns)
    for name, s in pairs(M.Shells(ns)) do
        if s:IsShown() then return false, name .. " shown" end
    end
    return true
end

function M.ShownAll(ns)
    for name, s in pairs(M.Shells(ns)) do
        if not s:IsShown() then return false, name .. " hidden" end
    end
    return true
end

-- What a texture shows: its own alpha times its vertex alpha (the fake game has no
-- GetEffectiveAlpha, and no parent here fades).
function M.Drawn(t) return t:GetAlpha() * select(4, t:GetVertexColor()) end

function M.Off(DUI, ns)
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    stub.RunTimers()
end

function M.On(DUI)
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
end

-- == Fights ==

-- Every chat test that claims combat safety fights through these. Enforcement is on
-- (stub.secure): a protected frame changed from addon code in the fight raises
-- ADDON_ACTION_BLOCKED, as the client blocks it. stub.Reset turns it off for the next test.

function M.EnterFight()
    stub.secure = true
    stub.errors = {}
    stub.EnterCombat()
    assert(stub.secure and stub.combat, "a fight with enforcement on")
end

-- Ends the fight and returns every error raised in it.
function M.LeaveFight()
    stub.LeaveCombat()
    stub.RunTimers()
    local errors = stub.errors or {}
    stub.secure = false
    return errors
end

-- Runs fn in a fight with enforcement on and fails the test on any protected-call error.
function M.Fight(fn)
    M.EnterFight()
    fn()
    stub.RunTimers()
    local errors = M.LeaveFight()
    if #errors > 0 then error("protected calls in the fight: " .. table.concat(errors, "; "), 2) end
end

-- One of Daylight UI's passes over the chat windows and one PenUltimate UI follow, 0.25 s on.
function M.Pass(CH)
    stub.Advance(0.25)
    CH.Chat.Pass()
    stub.RunTickers()
    stub.RunTimers()
end

-- == What the player sees ==

-- The game's main typing box and where it is aimed: PenUltimate UI's field slot, or Daylight UI's.
function M.EditBoxOn(ns)
    local eb = _G.ChatFrame1EditBox
    local f = ns.ChatField.Frames()
    local _, rel = eb:GetPoint(1)
    return f ~= nil and rel == f.slot, rel
end

-- Whether PenUltimate UI's field shows.
function M.FieldShown(ns)
    local f = ns.ChatField.Frames()
    return f ~= nil and f.holder:IsShown() == true
end

-- Whether PenUltimate UI's icons hold any of Daylight UI's.
function M.IconsHeld(ns)
    for _, side in ipairs({ false, true }) do
        local pane = ns.ChatIcons.Pane(side)
        if pane and type(pane.holds) == "table" and next(pane.holds) ~= nil then return true end
    end
    return false
end

-- The owner's Pinno look (saved variables, 2026-12-14): a five-color custom accent gradient,
-- General's gradient border on, and the chat's frame style copied from General with global off,
-- as the old holds left it. Daylight UI paints its accent lines with SetGradient on this accent.
M.ACCENT = { count = 5, c1 = { 0.2157, 0.1294, 0.2039 }, c2 = { 0.2784, 0.2667, 0.4627 },
    c3 = { 0.2824, 0.5333, 0.7176 }, c4 = { 0.4275, 0.7373, 0.7255 }, c5 = { 0.5490, 0.9373, 0.7216 } }
M.LOOK = { borderPx = 4, cornerPx = 3, shadowPx = 2, shadowAlpha = 0.45, borderAlpha = 0.65, gradientBorder = true,
    windowAlpha = 0.55 }

function M.GradientLook(DUI)
    DUI:Set("general", "accent", "customGradient")
    DUI:Set("general", "accentGradient", M.ACCENT)
    for k, v in pairs(M.LOOK) do DUI:Set("general", k, v) end
    DUI:Set("Chat", "frameStyle.global", false)
    for k, v in pairs(M.LOOK) do DUI:Set("Chat", "frameStyle." .. k, v) end
end

-- What the client draws of texture t, its ancestors aside: nothing while it is not visible; a
-- gradient at its colors' alpha, since the client draws a gradient under SetAlpha(0)
-- (DaylightUI_Chat/Box.lua 364-366); otherwise its alpha times its vertex alpha.
function M.ClientAlpha(t)
    if not t:IsVisible() then return 0 end
    local g = rawget(t, "__gradient")
    if g then return math.max(g[2].a or 1, g[3].a or 1) end
    return M.Drawn(t)
end

-- A new chat window made by the game, docked or not, dressed on Daylight UI's next pass.
function M.NewWindow(i, docked)
    local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame" .. i, UIParent)
    cf.editBox = CreateFrame("EditBox", "ChatFrame" .. i .. "EditBox", UIParent)
    cf.isDocked = docked or nil
    _G.CHAT_FRAMES[i] = "ChatFrame" .. i
    return cf
end

return M
