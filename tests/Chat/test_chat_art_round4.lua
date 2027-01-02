local stub = require("stub")
local W = require("chat_art_world")

-- Corrections, round four, on Daylight UI's chat art under PenUltimate UI's chat
-- (docs/tasks/p1-chat-art-hide.yaml, corrections.round4), on Daylight UI's real chat module.

local function state(ns) return ns.ChatPanel.State() end

-- The game's controller mode, as Daylight UI reads it (Pad.lua 87-93) and hears of it
-- (INPUT_DEVICE_INTERFACE_TRANSITION, Pad.lua 1632-1641).
local function pad(on)
    _G.InputUtil = { IsGamepadUIEnabled = function() return on end }
    _G.GamepadMode = { FrameControlsManager = {} }
    stub.FireEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
end

-- == Finding 2: controller mode in a fight ==

T.test("chat art r4: controller mode turned on in a fight stands the chat down on the next frame, with no tick", function()
    local ok, err = pcall(function()
        local DUI, ns, CH = W.World()
        T.eq(state(ns), "taken", "fixture: taken")
        W.EnterFight()
        pad(true)
        T.falsy(ns.ChatPanel.Panel().frame:IsShown(), "PenUltimate UI's window hidden in the event")
        T.falsy(W.FieldShown(ns), "the field hidden in the event")
        stub.RunTimers()
        T.eq(state(ns), "classic", "classic on the next frame")
        T.falsy(W.EditBoxOn(ns), "the typing box off PenUltimate UI's slot")
        T.isnil(DUI.APIReport.HeldBy("Chat", "panelShown"), "panelShown released")
        T.falsy(CH.Box.TabsHidden(), "Daylight UI's tabs back")
        local errors = W.LeaveFight()
        T.eq(#errors, 0, table.concat(errors, "; "))
        pad(false)
        stub.RunTimers()
        T.eq(state(ns), "taken", "controller mode off: taken again")
    end)
    _G.InputUtil, _G.GamepadMode = nil, nil
    if not ok then error(err, 0) end
end)

-- == Finding 1: a workspace control inside Daylight UI's widget callback ==

T.test("chat art r4: a workspace control with a menu change pending only asks; the executor runs on the next frame", function()
    local DUI, ns = W.World()
    local inst = ns.ChatPanel.Instance()
    T.truthy(ns.ChatIcons.MenuHeld(), "fixture: the menu button on PenUltimate UI's icon")
    local calls = {}
    local off = ns.API.Off
    ns.API.Off = function(h, ...)
        calls[#calls + 1] = h
        return off(h, ...)
    end
    ns.ChatPanel.Set("icons.alpha", 0)
    ns.ChatPanel.Set("window.rail.color", inst.store["window.rail.color"])
    ns.API.Off = off
    T.eq(#calls, 0, "no release inside the control")
    T.truthy(ns.ChatIcons.MenuHeld(), "the menu still held until the next frame")
    stub.RunTimers()
    T.falsy(ns.ChatIcons.MenuHeld(), "given back on the next frame")
    ns.ChatPanel.ResetPart("icons")
    stub.RunTimers()
    T.truthy(ns.ChatIcons.MenuHeld(), "taken again after the reset")
    T.eq(state(ns), "taken")
    T.truthy(DUI.APIReport.Owned("chat", "panel"))
end)

-- == Finding 5: what clears the sticky reasons ==

T.test("chat art r4: lost and refused clear only when the switch goes off, Daylight UI's chat stops being available, or a reload", function()
    local DUI, ns, CH = W.World()
    ns.API.Off(ns.ChatPanel.Instance().paint)
    stub.RunTimers()
    T.eq(state(ns), "lost", "fixture: lost")

    -- Nothing else clears it: requests, the ticker, passes, the style, settings and controls.

    ns.ChatPanel.Request()
    stub.RunTimers()
    W.Pass(CH)
    DUI:Set("Chat", "style", "classic")
    stub.RunTimers()
    DUI:Set("Chat", "style", "daylight")
    stub.RunTimers()
    ns.ChatPanel.Set("icons.alpha", 0.5)
    ns.ChatPanel.ResetPart("icons")
    ns.ChatPanel.Layout()
    W.Pass(CH)
    T.eq(state(ns), "lost", "still lost")

    -- PenUltimate UI switched off as a whole clears it, as the chat switch does.

    DUI:Set("PenUltimateUI", "enabled", false)
    stub.RunTimers()
    T.eq(state(ns), "off")
    DUI:Set("PenUltimateUI", "enabled", true)
    stub.RunTimers()
    T.eq(state(ns), "taken", "PenUltimate UI off and on: taken")

    -- Daylight UI's chat module stopping: not available, so the reason goes.

    ns.API.Off(ns.ChatPanel.Instance().paint)
    stub.RunTimers()
    T.eq(state(ns), "lost", "lost again")
    local available = ns.Daylight.Available
    ns.Daylight.Available = function(name) if name == "chat" then return false end return available(name) end
    stub.RunTickers()
    stub.RunTimers()
    T.eq(state(ns), "off", "Daylight UI's chat gone: off")
    ns.Daylight.Available = available
    stub.RunTickers()
    stub.RunTimers()
    T.eq(state(ns), "taken", "back: taken, the reason gone")

    -- A reload starts clean.

    ns.API.Off(ns.ChatPanel.Instance().paint)
    stub.RunTimers()
    T.eq(state(ns), "lost")
    stub.FireEvent("PLAYER_LOGOUT")
    local DUI2, ns2 = W.World({ saved = _G.DaylightUIDB })
    W.Size(ns2, 400, 180)
    T.truthy(DUI2)
    T.eq(state(ns2), "taken", "reload: taken")
end)

T.test("chat art r4: PenUltimate UI's chat has no direct apply or off; Request only asks", function()
    local _, ns = W.World()
    T.isnil(ns.ChatPanel.Apply, "no Apply")
    T.isnil(ns.ChatPanel.Off, "no Off")
    T.isnil(ns.Daylight.Chat.OverrideAll, "no batch hold")
    ns.API.Off(ns.ChatPanel.Instance().paint)
    ns.ChatPanel.Request()
    T.eq(state(ns), "taken", "nothing runs inside the call")
    stub.RunTimers()
    T.eq(state(ns), "lost", "the run on the next frame")
end)

-- == A field built while another plugin has the typing box ==

T.test("chat art r4: a field built while another plugin holds the typing box shows nothing", function()
    local DUI, ns = W.World({ on = false })
    local frame = CreateFrame("Frame", nil, UIParent)
    local other = DUI.API.For("OtherInput").ChatInput(frame)
    T.truthy(other, "fixture: another plugin's typing box")
    W.On(DUI)
    T.eq(state(ns), "taken")
    T.eq(ns.ChatPanel.InputState(), "refused")
    T.falsy(W.FieldShown(ns), "no field shown")
    T.falsy(W.EditBoxOn(ns), "the typing box not on PenUltimate UI's slot")
    ns.API.Off(other)
end)

-- == A competing painter that stops while PenUltimate UI draws ==

T.test("chat art r4: a painter that stops while PenUltimate UI draws keeps its last alpha when PenUltimate UI gives the line back", function()
    local DUI, ns, CH = W.World()
    local line = CH.Box.main.topLine
    local n = 0
    local h = DUI.API.For("PainterA").Paint("chat", function(_, parts)
        n = n + 1
        parts.boxTopLine:SetAlpha(0.3 + n / 100)
    end, {})
    stub.RunTimers()
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    local last = 0.3 + n / 100
    T.truthy(n >= 2, "fixture: it painted twice while PenUltimate UI draws")
    T.eq(line:GetAlpha(), 0, "clear while PenUltimate UI draws")
    ns.API.Off(h)
    stub.RunTimers()
    W.Off(DUI, ns)
    T.eq(line:GetAlpha(), last, "its last alpha back, not the first")
end)

-- == Finding 4: the one frame, as the contract's table states it ==

T.test("chat art r4: one frame: a same-value panelShown write leaves PenUltimate UI's window until the run", function()
    local DUI, ns = W.World()
    DUI:Set("Chat", "panelShown", true)
    T.truthy(ns.ChatPanel.Panel().frame:IsShown(), "the frame before the run: PenUltimate UI's window still shown")
    stub.RunTimers()
    T.eq(state(ns), "lost", "the run: lost")
    T.falsy(ns.ChatPanel.Panel().frame:IsShown(), "the window gone")
end)

T.test("chat art r4: one frame: a paint ended out of combat leaves the typing box on the hidden slot until the run", function()
    local DUI, ns = W.World()
    T.truthy(W.EditBoxOn(ns), "fixture: the typing box on PenUltimate UI's slot")
    ns.API.Off(ns.ChatPanel.Instance().paint)
    T.falsy(W.FieldShown(ns), "the frame before the run: the field hidden")
    T.truthy(W.EditBoxOn(ns), "the frame before the run: the typing box still on PenUltimate UI's hidden slot")
    stub.RunTimers()
    T.eq(state(ns), "lost")
    T.falsy(W.EditBoxOn(ns), "the run: the typing box back on Daylight UI's spot")
    T.truthy(DUI)
end)

T.test("chat art r4: switched off in a fight with the player's background off, the value is theirs at once", function()
    local DUI, ns = W.World({ before = function(D) D:Set("Chat", "panelShown", false) end })
    T.eq(state(ns), "taken", "fixture: taken, background held on")
    W.EnterFight()
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    stub.RunTimers()
    T.eq(state(ns), "off")
    T.eq(DUI:Get("Chat", "panelShown"), false, "the player's false back at once, in the fight")
    T.isnil(DUI.APIReport.HeldBy("Chat", "panelShown"), "released")
    local errors = W.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
end)
