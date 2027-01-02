local stub = require("stub")
local W = require("chat_art_world")

-- Daylight UI's chat art under PenUltimate UI's chat on the owner's look (docs/tasks/p1-chat-art-hide.yaml,
-- corrections round six): a custom accent gradient, the gradient border on and the chat's frame
-- style copied from General with global off. Daylight UI paints its accent lines with SetGradient
-- on a gradient accent, and the client draws a gradient through SetAlpha(0) (DaylightUI_Chat/Box.lua
-- 364-366), so a cleared alpha alone left the panel's top line drawn in game. Each case reads
-- what the client draws (W.ClientAlpha), not each texture's own alpha.

-- The owner's chat on, with a second panel, an undocked window and the conversation card open.
-- Motion is off, so Daylight UI's own fades (a held icon's) land at once: the harness runs no
-- frame updates.
local function world()
    local DUI, ns, CH = W.World({ loaded = function(_, n)
        n.Player.OwnClass = function() end      -- the accent stays Daylight UI's own gradient
        n.Daylight.HoldAccent(false)
    end, before = function(D)
        W.GradientLook(D)
        D:Set("general", "motion", false)
    end })
    CH.Convo.Open("w:Someone")
    stub.RunTimers()
    W.Pass(CH)
    return DUI, ns, CH
end

-- Frame f's parent chain as names, up to UIParent.
local function chain(f)
    local out = {}
    while f and f ~= UIParent do
        out[#out + 1] = f:GetName() or f:GetObjectType()
        f = f:GetParent()
    end
    return table.concat(out, "<")
end

-- Every Daylight UI texture under root the client draws, outside PenUltimate UI's own frames, as
-- "chain.rN: alpha". k is the frames' alpha below root: the holder's own fade is the chat's and
-- applies to PenUltimate UI's window as well, so it is left out.
local function drawn(root, skip, out, seen, k)
    if seen[root] or skip[root] then return out end
    seen[root] = true
    for i, r in ipairs({ root:GetRegions() }) do
        if r:GetObjectType() == "Texture" then
            local a = W.ClientAlpha(r) * k
            if a > 0 then
                local c = rawget(r, "__color")
                out[#out + 1] = ("%s.r%d: %.2f [%s %s %s %s]"):format(chain(root), i, a, tostring(rawget(r, "__texture")),
                    c and table.concat(c, ",") or "", tostring(rawget(root, "puui") or rawget(root, "key")), tostring(r:GetDrawLayer()))
            end
        end
    end
    for _, c in ipairs({ root:GetChildren() }) do
        local a = c:GetAlpha()
        drawn(c, skip, out, seen, k * (type(a) == "number" and a or 1))
    end
    return out
end

-- PenUltimate UI's own frames: its window (with its field and icons) and its tabs, which live in
-- Daylight UI's tab strip.
local function ours(ns)
    local skip = { [ns.ChatPanel.Panel().frame] = true }
    for _, side in ipairs({ false, true }) do
        local d = ns.ChatTabs.Strip(side)
        if d and d.frame then skip[d.frame] = true end
    end
    local icons = ns.ChatIcons.Pane(false)
    if icons and icons.frame then skip[icons.frame] = true end
    return skip
end

T.test("chat art gradient: the accent lines draw nothing in the client on a gradient accent while on, and come back after off", function()
    local DUI, ns, CH = world()
    T.eq(ns.ChatPanel.State(), "taken", "PenUltimate UI draws the chat")
    local lines = { top = CH.Box.main.topLine, side = CH.Box.side.topLine, card = CH.Convo.Card().top }
    T.truthy(rawget(lines.top, "__gradient") and rawget(lines.side, "__gradient"), "Daylight UI painted both top lines with a gradient")

    -- The second panel and the card are not drawn in this world, so each line's own shown state
    -- is read as well as what the client draws.

    for name, t in pairs(lines) do
        T.eq(W.ClientAlpha(t), 0, name .. " line: drawn by the client while on")
        T.falsy(t:IsShown(), name .. " line: hidden while on")
    end

    -- Through Daylight UI's repaints: a style change, a pass, the card opened again.

    for _, step in ipairs({
        { "a style change", function() DUI.NotifyStyleChanged() end },
        { "a pass", function() W.Pass(CH) end },
        { "the card opened again", function() CH.Convo.Open("w:Someone") end },
        { "the card repainted", function() CH.Convo.Repaint() end },
    }) do
        step[2]()
        stub.RunTimers()
        for name, t in pairs(lines) do
            T.eq(W.ClientAlpha(t), 0, step[1] .. ": " .. name .. " line drawn")
            T.falsy(t:IsShown(), step[1] .. ": " .. name .. " line shown")
        end
    end
    W.Off(DUI, ns)
    T.near(W.ClientAlpha(lines.top), 0.9, 1e-6, "off: Daylight UI's top line back")
    for _, name in ipairs({ "side", "card" }) do
        local t = lines[name]
        T.truthy(t:IsShown() and t:GetAlpha() == 1, "off: the " .. name .. " line shown at its own alpha")
    end
end)

T.test("chat art gradient: no Daylight UI texture of the chat draws in the client while on, on any edge or window", function()
    local DUI, ns, CH = world()
    local roots = { ns.Daylight.Chat.Holder() }
    local P = W.Parts(ns)
    for _, f in ipairs(P.floats or {}) do roots[#roots + 1] = f end
    for _, f in ipairs(P.inputs or {}) do roots[#roots + 1] = f end
    if P.side then roots[#roots + 1] = P.side end
    for _, name in ipairs({ "ChatFrame1", "ChatFrame2", "ChatFrame1EditBox", "ChatFrame2EditBox" }) do
        roots[#roots + 1] = _G[name]
    end
    roots[#roots + 1] = CH.Convo.Card()
    T.truthy(ns.ChatPanel.Instance().fieldOn, "PenUltimate UI's field is on, so the input shells are in the scan")
    local seen, out = {}, {}

    -- Each root's own alpha counts, the holder's aside (the chat's fade).

    local holder = roots[1]
    for _, r in ipairs(roots) do
        local a = r:GetAlpha()
        drawn(r, ours(ns), out, seen, (r == holder or type(a) ~= "number") and 1 or a)
    end
    T.eq(#out, 0, "drawn while on: " .. table.concat(out, ", "))
end)
