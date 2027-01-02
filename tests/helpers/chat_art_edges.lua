-- How far PenUltimate UI's window, its typing slot and Daylight UI's own pieces reach past the
-- screen with the chat's mover docked at a screen edge, for border thickness T (General's).
-- Shared by test_chat_art_round1, test_chat_edge and the same measure run on main.

local stub = require("stub")
local Clip = require("chat_clip")
local W = require("chat_art_world")

local M = {}

local function rect(f)
    if not f then return nil end
    local l, r, t, b = Clip.Screen(f)
    if not l then return nil end
    local k = f:GetEffectiveScale()
    return { l = l / k, r = r / k, t = t / k, b = b / k }
end
M.Rect = rect

-- The mover's point and offsets from the screen's middle (Movers.lua 377-394) for each dock.
-- at = "CENTER" docks the holder's centre the same distance in, as a spot saved by hand with
-- no anchor picked keeps it.
local function dockAt(edge, sw, sh, at, w, h)
    local point, x, y
    if edge == "bottom" then point, x, y = "BOTTOMLEFT", -sw / 2 + 40, -sh / 2
    elseif edge == "right" then point, x, y = "RIGHT", sw / 2, 0
    elseif edge == "top" then point, x, y = "TOPLEFT", -sw / 2 + 40, sh / 2
    else point, x, y = "LEFT", -sw / 2, 0 end
    if at ~= "CENTER" then return point, x, y end
    local s = { BOTTOMLEFT = { -1, -1 }, RIGHT = { 1, 0 }, TOPLEFT = { -1, 1 }, LEFT = { -1, 0 } }
    return "CENTER", x - s[point][1] * w / 2, y - s[point][2] * h / 2
end

-- Past the screen's edge, UI units, 0 when inside: { bottom, right, top, left }.
local function past(r, S)
    if not r then return nil end
    return { bottom = math.max(0, S.b - r.b), right = math.max(0, r.r - S.r), top = math.max(0, r.t - S.t),
        left = math.max(0, S.l - r.l) }
end

-- The lines and their spot at the size the client lays them out from their anchors. The fake
-- game keeps a frame's SetSize over its anchors, so chat_art_world's 400 x 180 stands for the
-- lines' spot, which the client lays out TAB_ROOM (24 units) shorter than the chat's height.
-- The client also lays out Daylight UI's tab strip, so PenUltimate UI reads the rail's room from
-- its clip as in the game (ChatPanel.Room), not the safe room it falls back to.
local function clientSize(ns)
    local a = rect(ns.ChatPanel.Instance().area or ns.Daylight.Chat.Lines())
    Clip.Lay(ns)
    W.Size(ns, a.r - a.l, a.t - a.b)
end

-- How far Daylight UI's holder and lines and PenUltimate UI's window and typing slot reach past the
-- screen now, and their rects.
function M.Past(ns)
    local S = rect(UIParent)
    local field = ns.ChatField and ns.ChatField.Frames and ns.ChatField.Frames()
    local slot = field and field.slot
    local r = { screen = S, holder = rect(ns.Daylight.Chat.Holder()), lines = rect(ns.Daylight.Chat.Lines()),
        area = rect(W.Parts(ns).area), window = rect(ns.ChatPanel.Panel().frame), slot = slot and rect(slot) or nil }
    return { holder = past(r.holder, S), lines = past(r.lines, S), window = past(r.window, S),
        slot = slot and past(r.slot, S) or nil, rects = r }
end

-- opts: client (the client's laid-out lines, above), at ("CENTER" for a centre anchor),
-- scale (UIParent's scale), pad (the rail's padding round the lines), look ("tonal"), fight
-- (PenUltimate UI's chat switched on in a fight, measured before it ends).
function M.Measure(T_, edge, opts)
    opts = opts or {}
    local DUI, ns, CH = W.World({ on = not opts.fight, before = function(D)
        if opts.scale then UIParent:SetScale(opts.scale) end
        D:Set("general", "borderPx", T_)
        D:Set("Chat", "matchInfo", false)
        D:Set("Chat", "width", 400)
        D:Set("Chat", "height", 180)
        local S = rect(UIParent)
        local point, x, y = dockAt(edge, S.r - S.l, S.t - S.b)
        D.DB.Positions().chat = { 0, 0, at = point, ax = x, ay = y }
        D.Movers.Apply("chat")

        -- A centre anchor docks the holder as Daylight UI's own chat sizes it, before
        -- PenUltimate UI's chat is on.

        if opts.at == "CENTER" then
            stub.RunTimers()
            local holder = _G.DaylightUIChat
            local h = rect(holder)
            local _, cx, cy = dockAt(edge, S.r - S.l, S.t - S.b, "CENTER", h.r - h.l, h.t - h.b)
            D.DB.Positions().chat = { 0, 0, at = "CENTER", ax = cx, ay = cy }
            D.Movers.Apply("chat")
        end
    end })
    if opts.pad then ns.ChatPanel.Set("window.pad", opts.pad) end
    if opts.look then ns.ChatPanel.Set("look", opts.look) end
    stub.RunTimers()
    if opts.fight then
        W.EnterFight()
        DUI:Set("PenUltimateUI", "chat.enabled", true)
        stub.RunTimers()
        if opts.client then clientSize(ns) end
        local out = M.Past(ns)
        out.T, out.edge = T_, edge
        return out, DUI, ns
    end
    if opts.client then clientSize(ns) end
    stub.FireEvent("CHAT_MSG_WHISPER", "hi", "Someone", "", "", "", "", 0, 0, "", 0, 1, "Player-1-0001")
    CH.Convo.Open("w:Someone")
    stub.RunTimers()
    CH.Tiles.Layout()
    local S = rect(UIParent)
    local out = M.Past(ns)
    out.T, out.edge = T_, edge
    out.drawer = past(rect(_G.DaylightUIChatDrawer), S)
    out.tiles = past(rect(_G.DaylightUIChatTiles), S)

    -- The whisper preview: the HIGH window on the holder, Tiles.PREVIEW_W wide (Tiles.lua 564-568).

    CH.Tiles.Preview(CH.Talk.Get("w:Someone"))
    for _, c in ipairs({ ns.Daylight.Chat.Holder():GetChildren() }) do
        if c:GetFrameStrata() == "HIGH" and c:IsShown() and math.abs((c:GetWidth() or 0) - CH.Tiles.PREVIEW_W) < 1e-6 then
            out.preview = past(rect(c), S)
        end
    end

    -- The conversation drawer with its slide run to the end (the card fully out), on the
    -- slider's own driver (Motion.lua 869-880).

    local _, slide = CH.Tiles.Sliders()
    for _ = 1, 20 do stub.RunOnUpdate(slide.driver, 0.1) end
    out.drawerSlide = slide.p
    CH.Tiles.Layout()
    out.drawerOpen = past(rect(_G.DaylightUIChatDrawer), S)
    CH.Convo.Close()
    return out, DUI, ns
end

-- One line of numbers for the record.
function M.Line(m)
    local function f(p, side) return p and ("%.2f"):format(p[side]) or "-" end
    local side = m.edge
    return ("%s T %d past the %s: lines %s, window %s, typing slot %s, card drawer %s (open %s), tiles %s, preview %s"):format(
        m.edge, m.T, side, f(m.lines, side), f(m.window, side), f(m.slot, side), f(m.drawer, side),
        f(m.drawerOpen, side), f(m.tiles, side), f(m.preview, side))
end

return M
