local stub = require("stub")
local W = require("chat_art_world")
local E = require("chat_art_edges")

-- Codex's round one on the chat at a screen edge (docs/tasks/chat-edge.yaml,
-- corrections.round1). The holder and PenUltimate UI's window are kept on the screen as the client
-- keeps a clamped frame (chat_clip.Clamp).

local SIDES = { "bottom", "right", "top", "left" }

-- UIParent scales: 1.406, 1.2 and 0.9 physical px per UI unit on the fake 1080-high screen.
local SCALES = { 1, 0.8533333, 0.64 }

local function inside(m, what)
    for _, side in ipairs(SIDES) do
        T.eq(m.holder[side], 0, what .. ": Daylight UI's holder inside the " .. side)
        T.eq(m.lines[side], 0, what .. ": Daylight UI's lines inside the " .. side)
        T.truthy(m.window[side] < 1e-6, what .. ": PenUltimate UI's window inside the " .. side .. ", " .. m.window[side] .. " past")
        if m.slot then
            T.truthy(m.slot[side] < 1e-6, what .. ": the typing slot inside the " .. side .. ", " .. m.slot[side] .. " past")
        end
    end
end

-- Where PenUltimate UI places its window before the client's clamp moves it.
local function unclamped(ns)
    local win = ns.ChatPanel.Panel()
    local frames = { win.frame, win.rail and win.rail.frame }
    for _, f in ipairs(frames) do f:SetClampedToScreen(false) end
    local placed = E.Past(ns)
    for _, f in ipairs(frames) do f:SetClampedToScreen(true) end
    return placed
end

-- Switched on in a fight, the input position's hold would change Daylight UI's value at once
-- while its layout waits for the fight's end (Core.lua 1006-1008). The field and the window's
-- strip wait with it: in the fight the window frames the lines alone, and at the fight's end the
-- hold, the strip under Daylight UI's panel and the field land together.

T.test("chat edge r1: switched on in a fight, the window stays on the screen and the field lands at the fight's end", function()
    for _, scale in ipairs({ 1, 0.8533333 }) do
        for _, t in ipairs({ 0, 8 }) do
            local m, DUI, ns = E.Measure(t, "bottom", { client = true, fight = true, scale = scale })
            local what = ("bottom T %d at %.3f px a unit"):format(t, ns.Layout.PxPerUnit())
            T.eq(ns.ChatPanel.State(), "taken", what .. ": PenUltimate UI draws the chat in the fight")
            inside(m, what .. ", in the fight")
            T.eq(ns.ChatPanel.Panel().geo.strip, 0, what .. ": no strip under the lines in the fight")
            T.truthy(m.rects.window.b >= m.rects.holder.b - 1e-6, what .. ": the window ends inside the holder in the fight")
            local errors = W.LeaveFight()
            T.eq(#errors, 0, what .. ": no protected change in the fight: " .. table.concat(errors, "; "))
            stub.RunTimers()
            T.eq(DUI:Get("Chat", "boxInputAt"), "below", what .. ": held Under the panel after the fight")
            T.truthy(W.EditBoxOn(ns), what .. ": the typing box on PenUltimate UI's field after the fight")
            local after = E.Past(ns)
            inside(after, what .. ", after the fight")
            T.truthy(ns.ChatPanel.Panel().geo.strip > 0, what .. ": the strip under the lines after the fight")
            T.truthy(after.rects.window.b >= after.rects.holder.b - 1e-6, what .. ": the window ends inside the holder")
        end
    end
end)

-- Every permitted padding and look stays on the screen at every edge. The rail's padding 20
-- and the header band (tonal) reach past Daylight UI's holder; the clamp slides the window in.

T.test("chat edge r1: padding 20 and the tonal look stay on the screen at every edge, T and scale", function()
    local out = {}
    for _, o in ipairs({ { pad = 20 }, { look = "tonal" } }) do
        for _, scale in ipairs(SCALES) do
            for _, edge in ipairs(SIDES) do
                for _, t in ipairs({ 0, 8 }) do
                    local m, _, ns = E.Measure(t, edge, { client = true, scale = scale, pad = o.pad, look = o.look })
                    local what = ("%s, %s T %d at %.3f px a unit"):format(o.pad and "pad 20" or "tonal", edge, t,
                        ns.Layout.PxPerUnit())
                    inside(m, what)
                    local placed = unclamped(ns)
                    local worst = {}
                    for _, side in ipairs(SIDES) do
                        local w = math.max(placed.window[side], placed.slot and placed.slot[side] or 0)
                        if w > 1e-6 then worst[#worst + 1] = ("%s %.2f/%.2f"):format(side, placed.window[side],
                            placed.slot and placed.slot[side] or 0) end
                    end
                    if #worst > 0 then out[#out + 1] = what .. ": " .. table.concat(worst, ", ") end
                end
            end
        end
    end
    io.write("    placed before the clamp, window/slot past (UI units): " .. table.concat(out, "; ") .. "\n")
end)

-- The default rail at 0.9 px a unit, where the field's 37 px strip and the pad outgrow the
-- holder's T + 36 units: kept on the screen, measured for the record.

T.test("chat edge r1: the default rail at 0.9 px a unit, measured", function()
    local out = {}
    for _, t in ipairs({ 0, 4, 8 }) do
        for _, edge in ipairs(SIDES) do
            local m, _, ns = E.Measure(t, edge, { client = true, scale = 0.64 })
            inside(m, ("%s T %d at %.3f px a unit"):format(edge, t, ns.Layout.PxPerUnit()))
            if edge == "bottom" then
                local placed = unclamped(ns)
                out[#out + 1] = ("T %d: placed %.2f / slot %.2f past, slid up %.2f, window bottom %.2f above the holder's"):format(t,
                    placed.window.bottom, placed.slot.bottom, m.rects.window.b - placed.rects.window.b,
                    m.rects.window.b - m.rects.holder.b)
            end
        end
    end
    io.write("    0.9 px a unit, docked at the bottom (UI units): " .. table.concat(out, "; ") .. "\n")
end)
