local stub = require("stub")
local W = require("chat_art_world")

-- Corrections, round three, on Daylight UI's chat art under PenUltimate UI's chat
-- (docs/tasks/p1-chat-art-hide.yaml, corrections.round3), on Daylight UI's real chat module. One
-- executor brings every piece to ChatPanel.Want at a safe point; Daylight UI's callbacks only
-- record, hide PenUltimate UI's own frames and ask for a run.

local function state(ns) return ns.ChatPanel.State() end

-- Everything Daylight UI's again: nothing of PenUltimate UI's drawn, held, claimed or hooked, its
-- tabs and menu button back, and the game's typing box back on Daylight UI's own spot.
local function whole(DUI, ns, CH, what)
    local inst = ns.ChatPanel.Instance()
    T.falsy(inst and inst.win.frame:IsShown(), what .. ": PenUltimate UI's window hidden")
    T.falsy(W.FieldShown(ns), what .. ": PenUltimate UI's field hidden")
    T.falsy(ns.ChatPanel.FieldOn(), what .. ": the field off")
    T.falsy(ns.ChatTabs.On(), what .. ": PenUltimate UI's tabs off")
    T.falsy(CH.Box.TabsHidden(), what .. ": Daylight UI's tabs in their strip")
    T.falsy(W.IconsHeld(ns), what .. ": no Daylight UI icon held")
    T.falsy(ns.ChatIcons.MenuHeld(), what .. ": the chat menu button Daylight UI's")
    T.truthy(W.ShownAll(ns), what .. ": every shell shown as found")
    T.eq(W.Drawn(CH.Box.main.topLine), 0.9, what .. ": the accent line Daylight UI's")
    T.falsy(DUI.APIReport.Painting("chat"), what .. ": no chat painter")
    T.isnil(DUI.APIReport.HeldBy("Chat", "panelShown"), what .. ": panelShown released")
    T.isnil(DUI.APIReport.HeldBy("Chat", "boxInputAt"), what .. ": the input position released")
    T.isnil(inst and inst.hooks, what .. ": no hook")
    T.isnil(CH.Box.InputFrame(), what .. ": the typing box on Daylight UI's own target")
    T.falsy(W.EditBoxOn(ns), what .. ": the typing box not on PenUltimate UI's slot")
end

local function taken(DUI, ns, CH, what)
    T.eq(state(ns), "taken", what)
    T.truthy(ns.ChatPanel.Invariant(), what .. ": the invariant holds: " .. tostring((select(2, ns.ChatPanel.Invariant()))))
    T.truthy(ns.ChatPanel.Panel().frame:IsShown(), what .. ": the window shown")
    T.truthy(W.HiddenAll(ns), what .. ": the shells hidden")
    T.eq(W.Drawn(CH.Box.main.topLine), 0, what .. ": the top line clear")
    T.eq(DUI.APIReport.HeldBy("Chat", "panelShown"), "PenUltimate UI", what .. ": panelShown held")
    T.truthy(ns.ChatTabs.On(), what .. ": PenUltimate UI's tabs on")
    if ns.ChatPanel.FieldOn() then
        T.truthy(W.FieldShown(ns), what .. ": the field shown")
        T.truthy(W.EditBoxOn(ns), what .. ": the typing box on PenUltimate UI's slot")
    end
end

local function tick()
    stub.Advance(0.2)
    stub.RunTickers()
    stub.RunTimers()
end

-- == Finding 1: another plugin's Classic hold ==

T.test("chat art r3: another plugin's Classic hold survives PenUltimate UI's stand-down; released, the player's style is stored, through logout and reload", function()
    local DUI, ns, CH = W.World()
    local mine = DUI:Get("Chat", "style")
    local other = DUI.API.For("OtherStyle").Override("Chat", "style", "classic")
    T.truthy(other, "fixture: another plugin holds Classic")
    stub.RunTimers()
    T.eq(state(ns), "classic")
    T.eq(DUI.APIReport.HeldBy("Chat", "style"), "OtherStyle", "its hold survives PenUltimate UI's stand-down")
    T.eq(DUI:Get("Chat", "style"), "classic", "its value")
    whole(DUI, ns, CH, "under the other plugin's Classic")
    ns.API.Off(other)
    stub.RunTimers()
    T.eq(DUI:Get("Chat", "style"), mine, "released: the player's style back")
    taken(DUI, ns, CH, "released")

    -- Logout and a reload with the other hold taken again: the stored style is the player's.

    other = DUI.API.For("OtherStyle").Override("Chat", "style", "classic")
    stub.RunTimers()
    stub.FireEvent("PLAYER_LOGOUT")
    T.truthy(DUI:Get("Chat", "style") ~= "classic", "logout: the other plugin's Classic not stored")
    local DUI2, ns2, CH2 = W.World({ saved = _G.DaylightUIDB })
    W.Size(ns2, 400, 180)
    T.eq(DUI2:Get("Chat", "style"), mine, "reload: the player's style")
    taken(DUI2, ns2, CH2, "reload")
end)

-- == Findings 2 and 3: a plugin that takes Classic from inside Daylight UI's own calls ==

local HOOKED = {
    { "SetInputFrame", "the typing box's target" },
    { "HideTabs", "the tabs' hide" },
    { "SetMenuFrame", "the menu button's frame" },
}

for _, case in ipairs(HOOKED) do
    T.test("chat art r3: a plugin's after-hook on Box." .. case[1] .. " taking Classic leaves one consistent state", function()
        local DUI, ns, CH = W.World({ on = false })
        local other = DUI.API.For("HookStyle")
        local held
        local hook = other.Hook(CH.Box, case[1], function()
            if not held then held = other.Override("Chat", { style = "classic" }) end
        end)
        T.truthy(hook, "fixture: the hook on " .. case[2])
        W.On(DUI)
        for i = 1, 4 do
            T.eq(state(ns), "classic", case[1] .. ", pass " .. i)
            whole(DUI, ns, CH, case[1] .. ", pass " .. i)
            W.Pass(CH)
        end
        T.truthy(held, "fixture: the hook took Classic")
        T.eq(DUI.APIReport.HeldBy("Chat", "style"), "HookStyle", "its hold stands")
        ns.API.Off(held)
        stub.RunTimers()
        taken(DUI, ns, CH, case[1] .. ": released")
        ns.API.Off(hook)
    end)
end

-- == Finding 4: Classic before a fight, the Daylight style in it ==

T.test("chat art r3: Classic before a fight and the Daylight style in it: window, field, tabs and lines agree on every pass", function()
    local DUI, ns, CH = W.World()
    DUI:Set("Chat", "style", "classic")
    stub.RunTimers()
    T.eq(state(ns), "classic", "before the fight")
    W.EnterFight()
    DUI:Set("Chat", "style", "daylight")
    stub.RunTimers()
    for i = 1, 4 do
        local lines = CH.Box.main.frame:IsShown()
        local mine = ns.ChatPanel.Panel().frame:IsShown()
        T.eq(mine, lines, "pass " .. i .. ": PenUltimate UI's window with Daylight UI's lines")
        T.eq(W.FieldShown(ns), lines, "pass " .. i .. ": the field with them")
        T.eq(ns.ChatTabs.On(), lines, "pass " .. i .. ": the tabs with them")
        T.eq(W.EditBoxOn(ns), lines, "pass " .. i .. ": the typing box with them")
        W.Pass(CH)
    end
    local errors = W.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
    taken(DUI, ns, CH, "the fight over")
end)

-- == Finding 5: the switch in a fight ==

T.test("chat art r3: the chat switched off through the workspace in a fight goes whole; off and on in the fight recovers lost", function()
    local DUI, ns, CH = W.World()
    W.EnterFight()
    T.truthy(ns.Daylight.SetOwn("chat.enabled", false), "fixture: the workspace's switch")
    stub.RunTimers()
    for i = 1, 4 do
        T.eq(state(ns), "off", "pass " .. i)
        whole(DUI, ns, CH, "off in the fight, pass " .. i)
        W.Pass(CH)
    end
    ns.Daylight.SetOwn("chat.enabled", true)
    stub.RunTimers()
    taken(DUI, ns, CH, "on in the fight")
    ns.API.Off(ns.ChatPanel.Instance().paint)
    stub.RunTimers()
    T.eq(state(ns), "lost", "the paint ended in the fight")
    ns.Daylight.SetOwn("chat.enabled", false)
    ns.Daylight.SetOwn("chat.enabled", true)
    stub.RunTimers()
    taken(DUI, ns, CH, "off and on in the same frame of the fight")
    local errors = W.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
    taken(DUI, ns, CH, "after the fight")
end)

-- == Finding 6: another plugin stands in for the chat ==

for _, when in ipairs({ "before", "after" }) do
    T.test("chat art r3: another plugin standing in for the chat " .. when .. " the take stands PenUltimate UI's down whole as refused", function()
        local DUI, ns, CH = W.World(when == "before" and { on = false } or nil)
        T.eq(ns.ChatPanel.State(), when == "before" and "off" or "taken", "fixture: the chat " .. (when == "before" and "off" or "taken") .. " before the stand-in")
        local other = DUI.API.For("OtherChat").StandIn("chat")
        T.truthy(other, "fixture: the stand-in")
        stub.RunTimers()
        if when == "before" then W.On(DUI) end
        tick()
        T.eq(state(ns), "refused")
        T.truthy(ns.ChatPanel.Why() and ns.ChatPanel.Why():find("Another addon", 1, true), tostring(ns.ChatPanel.Why()))
        whole(DUI, ns, CH, "stood in " .. when)
        ns.API.Off(other)
        stub.RunTimers()
        tick()
        T.eq(state(ns), "refused", "the stand-in gone: still refused until the switch")
        W.Off(DUI, ns)
        W.On(DUI)
        taken(DUI, ns, CH, "switched off and on")
    end)
end

-- == Finding 9: a hold released from outside while its value already matches ==

T.test("chat art r3: the background hold released from outside, its value unchanged, reads lost", function()
    local DUI, ns, CH = W.World()
    ns.API.Off(ns.ChatPanel.Instance().art.panelShown)
    T.eq(DUI:Get("Chat", "panelShown"), true, "fixture: the player's value is the held one")
    T.isnil(DUI.APIReport.HeldBy("Chat", "panelShown"), "fixture: no hold")
    stub.RunTimers()
    T.eq(state(ns), "lost")
    whole(DUI, ns, CH, "background hold gone")
end)

T.test("chat art r3: the input position hold released from outside, its value unchanged, gives the field up", function()
    local DUI, ns, CH = W.World({ before = function(D) D:Set("Chat", "boxInputAt", "below") end })
    T.truthy(ns.ChatPanel.FieldOn(), "fixture: the field on")
    ns.API.Off(ns.ChatPanel.Instance().input)
    T.isnil(DUI.APIReport.HeldBy("Chat", "boxInputAt"), "fixture: no hold")
    stub.RunTimers()
    T.eq(state(ns), "taken", "the chat stays")
    T.falsy(ns.ChatPanel.FieldOn(), "the field off")
    T.eq(ns.ChatPanel.InputState(), "yielded")
    T.falsy(W.EditBoxOn(ns), "the typing box off PenUltimate UI's slot")
    T.isnil(CH.Box.InputFrame(), "on Daylight UI's own target")
end)

-- == Finding 10: a painter stopping while another remains ==

T.test("chat art r3: a painter stopping while another draws the top line is cleared on the next frame", function()
    local DUI, ns, CH = W.World()
    local line = CH.Box.main.topLine
    local a = DUI.API.For("PainterA").Paint("chat", function(_, parts) parts.boxTopLine:SetAlpha(0.42) end, {})
    local b = DUI.API.For("PainterB").Paint("chat", function() end, {})
    stub.RunTimers()
    T.eq(line:GetAlpha(), 0, "clear with both painting")
    ns.API.Off(b)
    stub.RunTimers()
    T.eq(line:GetAlpha(), 0, "clear one frame after the other stopped")
    ns.API.Off(a)
end)

-- == Finding 11: the paint lost inside the field's take ==

T.test("chat art r3: the paint ended inside the field's take stands the chat down whole as lost; no claim is left", function()
    local DUI, ns, CH = W.World({ on = false })
    local input = ns.me.ChatInput
    ns.me.ChatInput = function(frame)
        local inst = ns.ChatPanel.Instance()
        if inst and inst.paint then ns.API.Off(inst.paint) end
        ns.me.ChatInput = input
        return input(frame)
    end
    W.On(DUI)
    ns.me.ChatInput = input
    T.eq(state(ns), "lost")
    whole(DUI, ns, CH, "lost in the field's take")
end)

-- == Advisory: a hook Daylight UI does not end is kept and tried again ==

T.test("chat art r3: an unhook Daylight UI does not carry out keeps the hook's record and is tried again next frame", function()
    local DUI, ns, CH = W.World()
    local hooks = {}
    for _, h in pairs(ns.ChatPanel.Instance().hooks) do hooks[#hooks + 1] = h end
    local unhook, skipped = ns.me.Unhook, 0
    ns.me.Unhook = function(h)
        if skipped == 0 then
            skipped = 1
            return
        end
        return unhook(h)
    end
    W.Off(DUI, ns)
    T.eq(skipped, 1, "fixture: one unhook skipped")
    stub.RunTimers()
    ns.me.Unhook = unhook
    for i, h in ipairs(hooks) do T.truthy(h.dead, "hook " .. i .. " ended after the retry") end
    whole(DUI, ns, CH, "after the retry")
end)
