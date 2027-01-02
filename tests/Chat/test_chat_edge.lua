local stub = require("stub")
local W = require("chat_art_world")
local E = require("chat_art_edges")

-- The chat at a screen edge (docs/tasks/chat-edge.yaml), on Daylight UI's real chat module.
-- PenUltimate UI holds Daylight UI's "Chat input position" at "Under the panel", so Daylight UI's
-- holder keeps a strip under its panel (Chat.lua 688-690) and PenUltimate UI's field strip sits in
-- it. Measured with the lines at the size the client lays them out (chat_art_edges, client).

local SIDES = { "bottom", "right", "top", "left" }

-- UIParent scales: 1.406 and 1.2 physical px per UI unit on the fake 1080-high screen.
local SCALES = { 1, 0.8533333 }

T.test("chat edge: docked at each screen edge, PenUltimate UI's window and typing slot stay on the screen", function()
    local lines = {}
    for _, scale in ipairs(SCALES) do
        for _, edge in ipairs(SIDES) do
            for _, t in ipairs({ 0, 4, 8 }) do
                local m, _, ns = E.Measure(t, edge, { client = true, scale = scale })
                local what = ("%s T %d at %.3f px a unit"):format(edge, t, ns.Layout.PxPerUnit())
                for _, side in ipairs(SIDES) do
                    T.eq(m.holder[side], 0, what .. ": Daylight UI's holder inside the " .. side)
                    T.eq(m.lines[side], 0, what .. ": Daylight UI's lines inside the " .. side)
                    T.truthy(m.window[side] < 1e-6, what .. ": PenUltimate UI's window inside the " .. side .. ", " .. m.window[side] .. " past")
                    T.truthy(m.slot[side] < 1e-6, what .. ": the typing slot inside the " .. side .. ", " .. m.slot[side] .. " past")
                end
                local r = m.rects
                T.truthy(r.window.b >= r.holder.b - 1e-6, what .. ": the window ends inside Daylight UI's holder, " .. r.holder.b - r.window.b .. " past")
                if t ~= 4 then lines[#lines + 1] = ("%s: window %.2f, slot %.2f"):format(what, m.window[edge], m.slot[edge]) end
            end
        end
    end
    io.write("    edges, past the edge docked at (UI units): " .. table.concat(lines, "; ") .. "\n")
end)

-- Daylight UI places its lines. With PenUltimate UI's chat on they sit where Daylight UI's own chat
-- puts them for the player's "Under the panel", and switching it off puts them back where the
-- player's own input position puts them.

T.test("chat edge: the lines sit where Daylight UI's own chat puts them, on and off", function()
    local function rectOf(ns) return E.Rect(ns.Daylight.Chat.Lines()) end
    local function same(a, b, what)
        for _, k in ipairs({ "l", "r", "t", "b" }) do
            T.truthy(math.abs(a[k] - b[k]) < 1e-6, what .. ": " .. k .. " " .. a[k] .. " vs " .. b[k])
        end
    end

    local DUI, ns = W.World({ on = false, before = function(D) D:Set("Chat", "boxInputAt", "below") end })
    local under = rectOf(ns)
    DUI:Set("Chat", "boxInputAt", "bottom")
    stub.RunTimers()
    local own = rectOf(ns)
    T.truthy(under.b - own.b > 27.9, "fixture: Under the panel raises Daylight UI's panel by its strip")

    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
    T.eq(ns.ChatPanel.State(), "taken", "PenUltimate UI draws the chat")
    T.eq(DUI.APIReport.HeldBy("Chat", "boxInputAt"), "PenUltimate UI", "the input position held")
    T.eq(DUI:Get("Chat", "boxInputAt"), "below", "held Under the panel")
    same(rectOf(ns), under, "on: the lines where Daylight UI's own Under the panel puts them")
    same(E.Rect(W.Parts(ns).area), under, "on: the lines on Daylight UI's own spot for them")

    DUI:Set("PenUltimateUI", "chat.enabled", false)
    stub.RunTimers()
    T.isnil(DUI.APIReport.HeldBy("Chat", "boxInputAt"), "off: the hold released")
    T.eq(DUI:Get("Chat", "boxInputAt"), "bottom", "off: the player's own value")
    same(rectOf(ns), own, "off: the lines back where the player's input position puts them")
end)

-- A chat docked at the bottom by a centre anchor (a spot moved by hand with no anchor picked)
-- grows Daylight UI's holder half its strip each way. Daylight UI's mover clamps the holder to
-- the screen (Movers.lua 130), so the client slides it up by that half and everything in it
-- stays on the screen.

T.test("chat edge: a centre anchor at the bottom, kept on the screen by the mover's clamp", function()
    local out = {}
    for _, t in ipairs({ 0, 8 }) do
        local m, _, ns = E.Measure(t, "bottom", { client = true, at = "CENTER" })
        local holder = ns.Daylight.Chat.Holder()
        T.truthy(holder:IsClampedToScreen(), "fixture: Daylight UI's mover clamps the holder")
        holder:SetClampedToScreen(false)
        local placed = E.Past(ns)
        holder:SetClampedToScreen(true)
        T.truthy(math.abs(placed.holder.bottom - 14) < 1e-6, "T " .. t .. ": placed, the holder grows half its strip down")
        for _, what in ipairs({ "holder", "lines", "window", "slot" }) do
            T.truthy(m[what].bottom < 1e-6, "T " .. t .. ": the " .. what .. " on the screen, " .. m[what].bottom .. " past")
        end
        out[#out + 1] = ("T %d: placed holder %.2f; clamped holder %.2f, window %.2f, slot %.2f"):format(t,
            placed.holder.bottom, m.holder.bottom, m.window.bottom, m.slot.bottom)
    end
    io.write("    centre anchor, past the bottom (UI units): " .. table.concat(out, "; ") .. "\n")
end)
