local stub = require("stub")
local W = require("chat_art_world")

-- Corrections, round two, on Daylight UI's chat art under PenUltimate UI's chat
-- (docs/tasks/p1-chat-art-hide.yaml, corrections.round2), on Daylight UI's real chat module.
-- The chat is taken whole or stands down whole: one invariant names everything PenUltimate UI's chat
-- needs, every entry point checks it first and after its work, and a failure stands the chat
-- down whole.

local function state(ns) return ns.ChatPanel.State() end

-- Everything Daylight UI's again: nothing of PenUltimate UI's drawn, held, claimed or hooked, and the
-- game's typing box back on Daylight UI's own spot.
local function whole(DUI, ns, CH, what)
    local inst = ns.ChatPanel.Instance()
    T.falsy(inst and inst.win.frame:IsShown(), what .. ": PenUltimate UI's window hidden")
    T.falsy(W.FieldShown(ns), what .. ": PenUltimate UI's field hidden")
    T.falsy(ns.ChatPanel.FieldOn(), what .. ": the field off")
    T.falsy(ns.ChatTabs.On(), what .. ": PenUltimate UI's tabs off")
    T.falsy(W.IconsHeld(ns), what .. ": no Daylight UI icon held")
    T.truthy(W.ShownAll(ns), what .. ": every shell shown as found")
    T.eq(W.Drawn(CH.Box.main.topLine), 0.9, what .. ": the accent line Daylight UI's")
    T.eq(W.Parts(ns).rule:GetAlpha(), 1, what .. ": the rule back")
    T.falsy(DUI.APIReport.Owned("chat", "panel"), what .. ": no claim left")
    T.isnil(DUI.APIReport.HeldBy("Chat", "panelShown"), what .. ": panelShown released")
    T.isnil(DUI.APIReport.HeldBy("Chat", "boxInputAt"), what .. ": the input position released")
    T.isnil(inst and inst.hooks, what .. ": no hook")
    T.isnil(CH.Box.InputFrame(), what .. ": the typing box on Daylight UI's own target")
    T.falsy(W.EditBoxOn(ns), what .. ": the typing box not on PenUltimate UI's slot")
end

-- PenUltimate UI draws the chat and the invariant holds.
local function taken(DUI, ns, CH, what)
    T.eq(state(ns), "taken", what)
    T.truthy(ns.ChatPanel.Invariant(), what .. ": the invariant holds: " .. tostring((select(2, ns.ChatPanel.Invariant()))))
    T.truthy(ns.ChatPanel.Panel().frame:IsShown(), what .. ": the window shown")
    T.truthy(W.HiddenAll(ns), what .. ": the shells hidden")
    T.eq(W.Drawn(CH.Box.main.topLine), 0, what .. ": the top line clear")
    T.eq(DUI.APIReport.HeldBy("Chat", "panelShown"), "PenUltimate UI", what .. ": panelShown held")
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

-- == Finding 1: a paint ended from outside, then Apply before the follow ==

T.test("chat art r2: a paint ended from outside then Apply before any follow stands the chat down whole", function()
    local DUI, ns, CH = W.World()
    ns.API.Off(ns.ChatPanel.Instance().paint)
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    T.eq(state(ns), "lost")
    whole(DUI, ns, CH, "lost in Apply")
end)

-- == Finding 2: a paint ended from outside is never forgotten ==

T.test("chat art r2: after a paint ended from outside, a changed input position takes no fresh paint", function()
    local DUI, ns, CH = W.World()
    ns.API.Off(ns.ChatPanel.Instance().paint)
    local ok = DUI.API.For("OtherInput").SetSetting("Chat", "boxInputAt", "bottom")
    T.truthy(ok, "the setting written through the settings API")
    stub.RunTimers()
    T.eq(state(ns), "lost")
    T.isnil(ns.ChatPanel.Instance().paint, "no fresh paint")
    T.falsy(DUI.APIReport.Painting("chat"), "no chat painter")
    whole(DUI, ns, CH, "after the input position")
    T.eq(DUI:Get("Chat", "boxInputAt"), "bottom", "their value stands")
end)

T.test("chat art r2: a paint ended while Classic is not yet seen stays lost through Classic and back", function()
    local DUI, ns, CH = W.World()

    -- Controller mode turns the chat Classic with no setting change (Box.lua 70).

    local cfg = DUI:GetModule("Chat").db
    cfg.style = "classic"
    ns.API.Off(ns.ChatPanel.Instance().paint)
    tick()
    T.eq(state(ns), "lost", "the paint ended outranks Classic")
    cfg.style = "daylight"
    DUI.NotifyStyleChanged()
    tick()
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
    T.eq(state(ns), "lost", "nothing takes it again on its own")
    whole(DUI, ns, CH, "after Classic and back")
end)

T.test("chat art r2: Classic hides PenUltimate UI's frames in the call that sets it and ends the claim on the next frame", function()
    local DUI, ns = W.World()
    DUI:Set("Chat", "style", "classic")

    -- Inside Daylight UI's setting callback only PenUltimate UI's own frames go (round three).

    T.falsy(ns.ChatPanel.Panel().frame:IsShown(), "the window hidden in the call")
    T.falsy(W.FieldShown(ns), "the field hidden in the call")
    stub.RunTimers()
    T.eq(state(ns), "classic", "standing down on the next frame")
    T.isnil(ns.ChatPanel.Instance().paint, "the claim ended")
    T.falsy(DUI.APIReport.Owned("chat", "panel"), "nothing claimed")
end)

-- == Finding 3: Daylight UI's chat background turned off ==

T.test("chat art r2: the chat background turned off through the settings API stands the chat down whole; their value stands", function()
    local DUI, ns, CH = W.World()
    local ok = DUI.API.For("OtherBack").SetSetting("Chat", "panelShown", false)
    T.truthy(ok, "written through the settings API")
    stub.RunTimers()
    T.eq(state(ns), "lost")
    T.truthy(ns.ChatPanel.Why(), "a reason the settings page shows")
    T.eq(DUI:Get("Chat", "panelShown"), false, "their value stands")
    whole(DUI, ns, CH, "background off")
    tick()
    T.eq(state(ns), "lost", "not taken again on a follow")
    W.Off(DUI, ns)
    T.eq(DUI:Get("Chat", "panelShown"), false, "off: their value still")
    W.On(DUI)
    taken(DUI, ns, CH, "switched off and on")
    W.Off(DUI, ns)
    T.eq(DUI:Get("Chat", "panelShown"), false, "their value back after off")
end)

T.test("chat art r2: the player turning the chat background off on Daylight UI's own row does the same", function()
    local DUI, ns, CH = W.World()
    DUI:Set("Chat", "panelShown", false)
    stub.RunTimers()
    T.eq(state(ns), "lost")
    whole(DUI, ns, CH, "the player's own row")
end)

-- == Finding 4: Classic in a fight ==

T.test("chat art r2: Classic in a fight stands the chat down at once; the field and the typing box agree on every pass", function()
    local DUI, ns, CH = W.World()
    W.Size(ns, 400, 180)
    T.truthy(W.EditBoxOn(ns), "before: the typing box on PenUltimate UI's slot")
    W.EnterFight()
    DUI:Set("Chat", "style", "classic")
    T.falsy(W.FieldShown(ns), "in the call: no field shown")
    T.falsy(ns.ChatPanel.Panel().frame:IsShown(), "in the call: the window hidden")
    stub.RunTimers()
    for i = 1, 4 do
        T.eq(state(ns), "classic", "pass " .. i)
        T.falsy(W.FieldShown(ns), "pass " .. i .. ": no field shown")
        T.falsy(W.EditBoxOn(ns), "pass " .. i .. ": the typing box off PenUltimate UI's slot")
        T.falsy(ns.ChatPanel.Panel().frame:IsShown(), "pass " .. i .. ": the window hidden")
        T.falsy(ns.ChatTabs.On(), "pass " .. i .. ": PenUltimate UI's tabs off")
        W.Pass(CH)
    end

    -- The Daylight style back in the same fight: taken at once, field and box together.

    DUI:Set("Chat", "style", "daylight")
    stub.RunTimers()
    for i = 1, 4 do
        T.eq(state(ns), "taken", "back, pass " .. i)
        T.truthy(W.FieldShown(ns), "back, pass " .. i .. ": the field shown")
        T.truthy(W.EditBoxOn(ns), "back, pass " .. i .. ": the typing box on PenUltimate UI's slot")
        W.Pass(CH)
    end
    local errors = W.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
    taken(DUI, ns, CH, "after the fight")
end)

-- == Finding 5: the replacement paint refused ==

T.test("chat art r2: the second paint, which claims the inputs, refused stands the chat down whole as refused", function()
    local DUI, ns, CH = W.World({ on = false })
    local paint, n = ns.me.Paint, 0
    ns.me.Paint = function(kind, ...)
        if kind == "chat" then
            n = n + 1
            if n == 2 then return nil end
        end
        return paint(kind, ...)
    end
    W.On(DUI)
    ns.me.Paint = paint
    T.eq(n >= 2 and "asked" or "not asked", "asked", "the second paint was asked")
    T.eq(state(ns), "refused")
    whole(DUI, ns, CH, "second paint refused")
    for _, line in ipairs({ CH.Box.main.topLine, CH.Box.side.topLine }) do T.truthy(W.Drawn(line) > 0, "a top line back") end
end)

-- == Finding 6: a hook refused ==

for _, name in ipairs({ "Dress", "Open", "ApiPainted" }) do
    T.test("chat art r2: me.Hook refusing " .. name .. " stands the chat down whole as refused", function()
        local DUI, ns, CH = W.World({ on = false })
        local hook = ns.me.Hook
        ns.me.Hook = function(t, fname, fn)
            if fname == name then return false end
            return hook(t, fname, fn)
        end
        W.On(DUI)
        ns.me.Hook = hook
        T.eq(state(ns), "refused")
        whole(DUI, ns, CH, name .. " refused")
        W.NewWindow(3)
        CH.Chat.Pass()
        T.truthy(W.ShownAll(ns), "a new window's shell is Daylight UI's")
        CH.Convo.Open("w:Someone")
        local card = CH.Convo.Card()
        if card and card.top then T.truthy(W.Drawn(card.top) > 0, "the card's line Daylight UI's") end
    end)
end

-- == Finding 7: another painter's alpha ==

T.test("chat art r2: with another painter drawing the top line 0 then 1, a paint lost in a fight leaves its 1", function()
    local DUI, ns, CH = W.World({ on = false })
    local line = CH.Box.main.topLine
    local want = 0
    local other = DUI.API.For("OtherAlpha").Paint("chat", function(_, parts) parts.boxTopLine:SetAlpha(want) end, {})
    stub.RunTimers()
    W.On(DUI)
    want = 1
    CH.Chat.Refresh(DUI:GetModule("Chat"))
    T.eq(line:GetAlpha(), 0, "PenUltimate UI keeps it clear after the paint pass")
    W.EnterFight()
    ns.API.Off(ns.ChatPanel.Instance().paint)
    tick()
    T.eq(state(ns), "lost")
    T.eq(line:GetAlpha(), 1, "the other painter's 1 stands")
    local errors = W.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
    T.eq(line:GetAlpha(), 1, "after the fight")
    ns.API.Off(other)
end)

T.test("chat art r2: a painter registered later is cleared in the same frame, its first paint and every paint pass", function()
    local DUI, ns, CH = W.World()
    local line = CH.Box.main.topLine
    local other = DUI.API.For("LaterAlpha").Paint("chat", function(_, parts) parts.boxTopLine:SetAlpha(0.42) end, {})
    T.eq(line:GetAlpha(), 0, "clear right after its first paint")
    CH.Chat.Refresh(DUI:GetModule("Chat"))
    T.eq(line:GetAlpha(), 0, "clear right after a paint pass")
    W.Off(DUI, ns)
    T.truthy(math.abs(line:GetAlpha() - 0.42) < 1e-6, "off: the later painter's 0.42, got " .. line:GetAlpha())
    ns.API.Off(other)
end)

-- == The state table (task file, corrections.round2.states) ==

-- Each row: a state, an event, the next state. The world starts each row in its state.

local function from(name)
    if name == "off" then return W.World({ on = false }) end
    if name == "taken" then return W.World() end
    if name == "classic" then
        local DUI, ns, CH = W.World()
        DUI:Set("Chat", "style", "classic")
        stub.RunTimers()
        return DUI, ns, CH
    end
    if name == "refused" then
        local DUI, ns, CH = W.World({ on = false })
        local other = DUI.API.For("OtherBack").Override("Chat", "panelShown", false)
        W.On(DUI)
        ns.API.Off(other)
        stub.RunTimers()
        return DUI, ns, CH
    end
    if name == "lost" then
        local DUI, ns, CH = W.World()
        ns.API.Off(ns.ChatPanel.Instance().paint)
        tick()
        return DUI, ns, CH
    end
end

local EVENTS = {
    on = function(DUI) W.On(DUI) end,
    offOn = function(DUI, ns) W.Off(DUI, ns); W.On(DUI) end,
    off = function(DUI, ns) W.Off(DUI, ns) end,
    classic = function(DUI) DUI:Set("Chat", "style", "classic"); stub.RunTimers() end,
    daylight = function(DUI) DUI:Set("Chat", "style", "daylight"); stub.RunTimers() end,
    paintEnded = function(_, ns) local p = ns.ChatPanel.Instance() and ns.ChatPanel.Instance().paint; if p then ns.API.Off(p) end; tick() end,
    backgroundOff = function(DUI) DUI:Set("Chat", "panelShown", false); stub.RunTimers() end,
    inputMoved = function(DUI) DUI:Set("Chat", "boxInputAt", "bottom"); stub.RunTimers() end,
    apply = function(_, ns) ns.ChatPanel.Request(); stub.RunTimers() end,
    follow = function() tick() end,
    repaint = function(DUI, _, CH) CH.Chat.Refresh(DUI:GetModule("Chat")); stub.RunTimers() end,
    set = function(_, ns) ns.ChatPanel.Set("background", 0.5); stub.RunTimers() end,
    reset = function(_, ns) ns.ChatPanel.ResetPart("window"); stub.RunTimers() end,
}

local ROWS = {
    { "off", "on", "taken" },
    { "off", "off", "off" },
    { "taken", "off", "off" },
    { "taken", "classic", "classic" },
    { "taken", "paintEnded", "lost" },
    { "taken", "backgroundOff", "lost" },
    { "taken", "inputMoved", "taken" },
    { "taken", "apply", "taken" },
    { "taken", "follow", "taken" },
    { "taken", "repaint", "taken" },
    { "taken", "set", "taken" },
    { "taken", "reset", "taken" },
    { "classic", "daylight", "taken" },
    { "classic", "apply", "classic" },
    { "classic", "off", "off" },
    { "refused", "apply", "refused" },
    { "refused", "daylight", "refused" },
    { "refused", "set", "refused" },
    { "refused", "offOn", "taken" },
    { "lost", "apply", "lost" },
    { "lost", "follow", "lost" },
    { "lost", "repaint", "lost" },
    { "lost", "inputMoved", "lost" },
    { "lost", "classic", "lost" },
    { "lost", "reset", "lost" },
    { "lost", "offOn", "taken" },
}

for _, row in ipairs(ROWS) do
    local a, event, b = row[1], row[2], row[3]
    T.test("chat art r2 state: " .. a .. " + " .. event .. " -> " .. b, function()
        local DUI, ns, CH = from(a)
        T.eq(state(ns), a, "starts " .. a)
        EVENTS[event](DUI, ns, CH)
        T.eq(state(ns), b, a .. " + " .. event)
        if b == "taken" then
            taken(DUI, ns, CH, b)
        else
            whole(DUI, ns, CH, b)
        end
    end)
end

T.test("chat art r2 state: taken + inputMoved keeps the chat and gives Daylight UI its footer", function()
    local DUI, ns, CH = W.World()
    DUI:Set("Chat", "boxInputAt", "bottom")
    stub.RunTimers()
    T.eq(state(ns), "taken")
    T.falsy(ns.ChatPanel.FieldOn(), "the field off")
    T.eq(ns.ChatPanel.InputState(), "yielded")
    T.eq(DUI:Get("Chat", "boxInputAt"), "bottom", "their value stands")
    T.falsy(DUI.APIReport.Owned("chat", "inputs"), "the input shells are Daylight UI's again")

    -- Where the game's typing box is (corrections round three, finding 8): off PenUltimate UI's
    -- slot, on Daylight UI's own target, over its footer field.

    T.falsy(W.EditBoxOn(ns), "the typing box off PenUltimate UI's slot")
    T.isnil(CH.Box.InputFrame(), "Daylight UI's own target")
    CH.Chat.Pass()
    local _, rel = _G.ChatFrame1EditBox:GetPoint(1)
    T.truthy(rel ~= nil and rel == CH.Box.Field(), "anchored on Daylight UI's footer field: " .. tostring(rel))
end)

-- == Finding 9: the fights enforce protection ==

T.test("chat art r2: the fight helper turns protection on, so a protected change in it fails", function()
    W.World()
    local f = CreateFrame("Frame", nil, UIParent)
    rawset(f, "__protected", true)
    W.EnterFight()
    T.truthy(stub.secure, "enforcement on in the fight")
    local ok = pcall(function() f:SetParent(UIParent) end)
    W.LeaveFight()
    T.falsy(ok, "a protected frame refuses a change from addon code in the fight")
    T.falsy(stub.secure, "off again after it")
end)
