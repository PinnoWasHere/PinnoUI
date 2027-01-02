local stub = require("stub")
local W = require("chat_art_world")

-- Corrections, round one, on Daylight UI's chat art under PenUltimate UI's chat
-- (docs/tasks/p1-chat-art-hide.yaml, corrections), on Daylight UI's real chat module.

local function shellOf(ns, f) return f and ns.DUI.Style.GetShell(f) end

-- The chat's art state, nil before ChatPanel.State existed.
local function state(ns) return ns.ChatPanel.State and ns.ChatPanel.State() or nil end

-- == Logout (finding 1) ==

-- Nothing PenUltimate UI draws survives a logout. What it must guarantee: no setting written,
-- Daylight UI releases the two scalar holds, and the next login takes the art again cleanly.

T.test("chat art r1: logout writes no setting, Daylight UI releases both holds, the next login takes the art again", function()
    local DUI, ns = W.World({ on = false, before = function(D)
        D:Set("Chat", "panelShown", false)
        D:Set("Chat", "boxInputAt", "top")
        D:Set("Chat", "frameStyle.global", false)
        D:Set("Chat", "frameStyle.cornerPx", 9)
    end })
    local mod = DUI:GetModule("Chat")
    local function copy(t)
        if type(t) ~= "table" then return t end
        local out = {}
        for k, v in pairs(t) do out[k] = copy(v) end
        return out
    end
    local was = copy(mod.db)
    W.On(DUI)
    T.eq(DUI.APIReport.HeldBy("Chat", "panelShown"), "PenUltimate UI", "on: panelShown held")
    T.eq(DUI.APIReport.HeldBy("Chat", "boxInputAt"), "PenUltimate UI", "on: the input position held")

    -- The logout, with no call into PenUltimate UI.

    -- Daylight UI puts each held value back and drops its saved record (API.lua 2867-2872,
    -- 3014-3016); its in-memory list is left as it is, since nothing runs after.

    stub.FireEvent("PLAYER_LOGOUT")
    T.eq(DUI:Get("Chat", "panelShown"), false, "the player's background setting put back")
    T.eq(DUI:Get("Chat", "boxInputAt"), "top", "the player's input position put back")
    local saved = _G.DaylightUIDB
    T.isnil(saved.pluginHolds, "no hold record left in the saved data")

    -- The saved chat table equals the player's, trimmed of defaults as Daylight UI's logout does.

    ns.DUI.DB.StripDefaults(was, mod.defaults)
    local function diff(a, b, at)
        if type(a) == "table" and type(b) == "table" then
            for k, v in pairs(a) do local d = diff(v, b[k], at .. "." .. tostring(k)); if d then return d end end
            for k in pairs(b) do if a[k] == nil then return at .. "." .. tostring(k) .. " added" end end
            return nil
        end
        if a ~= b then return ("%s: %s, was %s"):format(at, tostring(b), tostring(a)) end
    end
    local d = diff(was, mod.db, "Chat")
    T.isnil(d, "nothing written: " .. tostring(d))

    -- The next login on that saved profile.

    local DUI2, ns2 = W.World({ saved = saved })
    T.truthy(ns2.ChatPanel.Instance() and ns2.ChatPanel.Panel().frame:IsShown(), "reload: PenUltimate UI draws the chat")
    T.truthy(W.HiddenAll(ns2), "reload: the shells hidden")
    T.eq(W.Drawn(stub.chatModule.Box.main.topLine), 0, "reload: the top line clear")
    T.eq(DUI2.APIReport.HeldBy("Chat", "panelShown"), "PenUltimate UI", "reload: panelShown held again")
    T.eq(DUI2.APIReport.HeldBy("Chat", "boxInputAt"), "PenUltimate UI", "reload: the input position held again")
    W.Off(DUI2, ns2)
    T.eq(DUI2:Get("Chat", "panelShown"), false, "the player's background setting back")
    T.eq(DUI2:Get("Chat", "boxInputAt"), "top", "the player's input position back")
    T.eq(DUI2:Get("Chat", "frameStyle.cornerPx"), 9, "the player's look as it was")
end)

-- == A new typing box (finding 2) ==

T.test("chat art r1: a typing box made while on is clear as it is made and on every pass, whatever its channel", function()
    local DUI, ns, CH = W.World()
    T.truthy(ns.ChatPanel.FieldOn(), "PenUltimate UI's field holds the typing box")
    local cf = W.NewWindow(3)
    local repaints = ns.ChatPanel.cleared
    CH.Chat.Pass()
    T.eq(ns.ChatPanel.cleared, repaints, "no chat repaint ran")
    local back = CH.Feel.InputBackOf(cf.editBox)
    local shell = shellOf(ns, back)
    T.truthy(shell, "Daylight UI made its input shell")
    T.eq(shell:GetAlpha(), 0, "clear as it is made")

    -- A secret channel never repaints the chat; the box stays clear on every pass.

    cf.editBox:SetAttribute("chatType", stub.Secret("SAY"))
    for _ = 1, 3 do
        CH.Feel.InputColor(cf.editBox, true)
        CH.Chat.Pass()
        T.eq(shell:GetAlpha(), 0, "clear on a pass with a secret channel")
    end
    W.Off(DUI, ns)
    T.eq(shell:GetAlpha(), 1, "Daylight UI's again after off")
end)

-- == Another painter owning the top line (finding 3) ==

T.test("chat art r1: with another painter on boxTopLine, off gives each line back to what it or Daylight UI draws", function()
    local DUI, ns, CH = W.World({ on = false })
    local main, side = CH.Box.main.topLine, CH.Box.side.topLine
    T.eq(W.Drawn(side), 0.9, "the second panel's line starts with the accent")
    local other = DUI.API.For("OtherLine").Paint("chat", function(_, parts)
        parts.boxTopLine:SetVertexColor(1, 1, 1, 0.6)
    end, { owns = { "boxTopLine" } })
    stub.RunTimers()
    T.eq(W.Drawn(main), 0.6, "the other painter's main line")
    W.On(DUI)
    T.eq(W.Drawn(main), 0, "on: the main line clear")
    T.eq(W.Drawn(side), 0, "on: the side line clear")
    W.Off(DUI, ns)
    T.eq(W.Drawn(main), 0.6, "off: the other painter's main line back")
    T.eq(W.Drawn(side), 0.9, "off: Daylight UI's side line back")
    ns.API.Off(other)
end)

-- == The paint handle ended from outside (finding 4) ==

local function standingDown(DUI, ns, CH, what)
    T.falsy(ns.ChatPanel.Panel().frame:IsShown(), what .. ": PenUltimate UI's window gone")
    T.truthy(W.ShownAll(ns), what .. ": every shell shown as found")
    T.eq(W.Drawn(CH.Box.main.topLine), 0.9, what .. ": the accent line Daylight UI's")
    T.eq(W.Parts(ns).rule:GetAlpha(), 1, what .. ": the rule back")
    T.falsy(DUI.APIReport.Owned("chat", "panel"), what .. ": no claim left")
    T.isnil(DUI.APIReport.HeldBy("Chat", "panelShown"), what .. ": panelShown released")
    T.isnil(DUI.APIReport.HeldBy("Chat", "boxInputAt"), what .. ": the input position released")
    T.falsy(ns.ChatPanel.FieldOn(), what .. ": no field")
    T.isnil(ns.ChatPanel.Instance().hooks, what .. ": no dress or card hook")
end

T.test("chat art r1: a paint handle ended from outside stands the chat down whole until it is switched off and on", function()
    local DUI, ns, CH = W.World()
    local h = ns.ChatPanel.Instance().paint
    ns.API.Off(h)
    stub.Advance(0.2)
    stub.RunTickers()
    stub.RunTimers()
    standingDown(DUI, ns, CH, "lost")
    T.eq(state(ns), "lost", "the state says why")

    -- Nothing takes it again on its own, a repaint or a new window included.

    DUI.NotifyStyleChanged()
    W.NewWindow(3)
    CH.Chat.Pass()
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    T.eq(state(ns), "lost", "still standing down")
    T.truthy(W.ShownAll(ns), "Daylight UI's art stays")

    -- Switched off and on: taken again, whole.

    W.Off(DUI, ns)
    W.On(DUI)
    T.eq(state(ns), "taken")
    T.truthy(W.HiddenAll(ns), "taken again")
    T.truthy(ns.ChatPanel.Panel().frame:IsShown())
end)

-- == The second panel's rule (finding 7) ==

T.test("chat art r1: the second panel's rule is clear while on and Daylight UI's after off", function()
    local DUI, ns, CH = W.World()
    local rule = CH.Box.side.rule
    T.truthy(rule, "the second panel has its own rule")
    T.eq(W.Drawn(rule), 0, "clear while on")
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    T.eq(W.Drawn(rule), 0, "clear after a repaint (Box.lua 1816)")
    W.Off(DUI, ns)
    T.truthy(W.Drawn(rule) > 0, "Daylight UI's after off")
end)

-- == Classic (finding 8) ==

T.test("chat art r1: Daylight UI's Classic chat stands PenUltimate UI's chat down; the Daylight style takes it again", function()
    local DUI, ns, CH = W.World()
    DUI:Set("Chat", "style", "classic")
    stub.RunTimers()
    T.falsy(ns.ChatPanel.Wants(), "PenUltimate UI does not draw the chat")
    standingDown(DUI, ns, CH, "classic")
    T.eq(state(ns), "classic", "standing down on Classic")
    DUI:Set("Chat", "style", "daylight")
    stub.RunTimers()
    T.eq(state(ns), "taken", "the Daylight style back: taken again")
    T.truthy(ns.ChatPanel.Panel().frame:IsShown())
    T.truthy(W.HiddenAll(ns))
    T.truthy(ns.ChatPanel.FieldOn(), "the field back")
end)

-- == The conversation card's accent line (finding 13) ==

T.test("chat art r1: the conversation card's accent line is clear after Open and Repaint, and back after off", function()
    local DUI, ns, CH = W.World()
    stub.FireEvent("CHAT_MSG_WHISPER", "hi", "Someone", "", "", "", "", 0, 0, "", 0, 1, "Player-1-0001")
    CH.Convo.Open("w:Someone")
    local card = CH.Convo.Card()
    T.truthy(card and card.top, "the card has its accent line")
    T.eq(W.Drawn(card.top), 0, "clear after Open")
    CH.Convo.Repaint()
    T.eq(W.Drawn(card.top), 0, "clear after Repaint")
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    T.eq(W.Drawn(card.top), 0, "clear after a style change")
    W.Off(DUI, ns)
    CH.Convo.Repaint()
    T.truthy(W.Drawn(card.top) > 0, "Daylight UI's after off")
end)

-- == A refused panelShown hold (finding 14) ==

T.test("chat art r1: a refused panelShown hold stands the chat down whole; it is taken once switched off and on", function()
    local DUI, ns, CH = W.World({ on = false })
    local other = DUI.API.For("OtherBack").Override("Chat", "panelShown", false)
    T.truthy(other, "another plugin holds the background")
    W.On(DUI)
    T.falsy(ns.ChatPanel.Panel() and ns.ChatPanel.Panel().frame:IsShown(), "PenUltimate UI's window not shown")
    T.truthy(W.ShownAll(ns), "Daylight UI's art stays as found")
    T.falsy(DUI.APIReport.Owned("chat", "panel"), "no claim")
    T.isnil(DUI.APIReport.HeldBy("Chat", "boxInputAt"), "no input hold")
    T.eq(state(ns), "refused", "the state says why")
    ns.API.Off(other)
    stub.RunTimers()
    W.Off(DUI, ns)
    W.On(DUI)
    T.eq(state(ns), "taken", "taken once switched off and on")
    T.truthy(W.HiddenAll(ns))
    T.truthy(CH.Box.main.topLine)
end)

-- == In a fight (findings 2, 4, 8) ==

-- A style switched in a fight is followed at once (corrections round two, finding 4); each
-- fight runs with the client's protection enforced (W.Fight).

T.test("chat art r1: standing down and coming back in and after a fight touch no protected frame", function()
    local DUI, ns, CH = W.World()
    W.Fight(function()
        W.NewWindow(3)
        CH.Chat.Pass()
        DUI:Set("Chat", "style", "classic")
    end)
    T.eq(state(ns), "classic", "Classic set in a fight: standing down")
    T.truthy(W.ShownAll(ns))
    W.Fight(function() DUI:Set("Chat", "style", "daylight") end)
    T.eq(state(ns), "taken", "the Daylight style set in a fight: taken")
    T.truthy(W.HiddenAll(ns))
    W.EnterFight()
    ns.API.Off(ns.ChatPanel.Instance().paint)
    stub.Advance(0.2)
    stub.RunTickers()
    stub.RunTimers()
    T.falsy(ns.ChatPanel.Panel().frame:IsShown(), "lost in a fight: standing down at once")
    T.truthy(W.ShownAll(ns))
    local errors = W.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
end)

-- == Screen edges (finding 10) ==

-- Daylight UI's lines stay on the screen at every dock. PenUltimate UI's window never reaches
-- further past an edge at T 8 than at T 0, the held state before this change; what reaches
-- past at T 0 is older and recorded in the task file's follow-ups with these numbers.

T.test("chat art r1: docked at a screen edge, T 8 takes PenUltimate UI's window no further past the screen than T 0", function()
    local E = require("chat_art_edges")
    local lines = {}
    for _, edge in ipairs({ "bottom", "right", "top", "left" }) do
        local z = E.Measure(0, edge)
        local e = E.Measure(8, edge)
        lines[#lines + 1] = E.Line(z)
        lines[#lines + 1] = E.Line(e)
        T.eq(z.lines[edge], 0, edge .. " T 0: Daylight UI's lines on the screen")
        T.eq(e.lines[edge], 0, edge .. " T 8: Daylight UI's lines on the screen")
        T.truthy(e.window[edge] <= z.window[edge] + 1e-6, edge .. ": the window no further past at T 8")
        T.truthy(not e.slot or e.slot[edge] <= z.slot[edge] + 1e-6, edge .. ": nor the typing slot")
    end
    io.write("    edges (UI units): " .. table.concat(lines, "; ") .. "\n")
end)
