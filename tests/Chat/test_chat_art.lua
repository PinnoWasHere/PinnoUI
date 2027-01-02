local stub = require("stub")
local Clip = require("chat_clip")
local Fights = require("chat_art_world")

-- Daylight UI's chat art under PenUltimate UI's chat (docs/tasks/p1-chat-art-hide.yaml), on Daylight
-- UI's real chat module: the art is hidden by drawing only, so the player's stored chat look is
-- never written, held or copied, and every shell, alpha and top line comes back when the chat
-- stops drawing.

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deepCopy(x) end
    return t
end

-- The first difference between a and b as a path, or nil.
local function diff(a, b, at)
    at = at or "frameStyle"
    if type(a) ~= "table" or type(b) ~= "table" then
        if a ~= b then return ("%s: %s, was %s"):format(at, tostring(b), tostring(a)) end
        return nil
    end
    for k, v in pairs(a) do
        local d = diff(v, b[k], at .. "." .. tostring(k))
        if d then return d end
    end
    for k in pairs(b) do
        if a[k] == nil then return at .. "." .. tostring(k) .. ": added" end
    end
    return nil
end

-- PenUltimate UI's chat on Daylight UI's own chat: the main window, one undocked window (ChatFrame2)
-- and a second panel. o.before(DUI) sets the player's profile before PenUltimate UI's chat is
-- switched on; o.on false leaves it off.
local function world(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1", "ChatFrame2" }
        for i = 1, 2 do
            local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame" .. i, UIParent)
            cf.editBox = CreateFrame("EditBox", "ChatFrame" .. i .. "EditBox", UIParent)
        end
        _G.ChatFrame1.isDocked = true
        _G.DEFAULT_CHAT_FRAME = _G.ChatFrame1
    end })
    stub.FireEvent("PLAYER_LOGIN")
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    stub.RunTimers()
    if o.before then o.before(DUI) end
    stub.RunTimers()
    if o.on ~= false then
        DUI:Set("PenUltimateUI", "chat.enabled", true)
        stub.RunTimers()
    end
    local lines, inst = ns.Daylight.Chat.Lines(), ns.ChatPanel.Instance()
    for _, f in ipairs({ lines, inst and inst.area }) do if f then f:SetSize(400, 180) end end
    ns.ChatPanel.Layout()
    stub.RunTimers()
    return DUI, ns, stub.chatModule
end

-- Daylight UI's chat parts now (public API.Parts on the holder).
local function parts(ns) return ns.API.Parts(ns.Daylight.Chat.Holder()) end

-- Every chat shell, by name.
local function shellsOf(ns)
    local p = parts(ns)
    local out = { panel = p.panel, side = p.side }
    for i, s in ipairs(p.floats) do out["float" .. i] = s end
    return out
end

local function hiddenAll(ns)
    for name, s in pairs(shellsOf(ns)) do
        if s:IsShown() then return false, name .. " shown" end
    end
    return true
end

local function shownAll(ns)
    for name, s in pairs(shellsOf(ns)) do
        if not s:IsShown() then return false, name .. " hidden" end
    end
    return true
end

-- What a line draws: its own alpha times its vertex alpha.
local function lineAlpha(t) return t:GetAlpha() * select(4, t:GetVertexColor()) end

local function off(DUI, ns)
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    stub.RunTimers()
end

-- == The stored look ==

-- The player's General look differs from the chat's defaults, so a copy from General would
-- show. custom sets a chat look of the player's own; global false starts from the chat's own
-- look, set the way the player sets it.
local function profile(global, custom)
    return function(DUI)
        DUI:Set("general", "borderPx", 4)
        DUI:Set("general", "cornerPx", 3)
        DUI:Set("general", "shadowPx", 2)
        DUI:Set("general", "shadowAlpha", 0.45)
        if not global then DUI:Set("Chat", "frameStyle.global", false) end
        if custom then
            DUI:Set("Chat", "frameStyle.borderPx", 8)
            DUI:Set("Chat", "frameStyle.cornerPx", 6)
            DUI:Set("Chat", "frameStyle.shadowPx", 4)
            DUI:Set("Chat", "frameStyle.shadowAlpha", 0.35)
            DUI:Set("Chat", "frameStyle.windowAlpha", 0.85)
        end
    end
end

T.test("chat art: on and off leave every stored chat frameStyle key as found, global on or off, defaults or custom", function()
    for _, case in ipairs({ { true, false }, { true, true }, { false, false }, { false, true } }) do
        local global, custom = case[1], case[2]
        local name = ("global %s, %s look"):format(tostring(global), custom and "custom" or "default")
        local was
        local DUI, ns = world({ on = false, before = function(D)
            profile(global, custom)(D)
            was = deepCopy(D:Get("Chat", "frameStyle"))
        end })
        T.eq(was.global, global, name .. ": the starting state")
        DUI:Set("PenUltimateUI", "chat.enabled", true)
        stub.RunTimers()
        T.truthy(ns.ChatPanel.Instance() and ns.ChatPanel.Panel().frame:IsShown(), name .. ": PenUltimate UI draws the chat")
        off(DUI, ns)
        local d = diff(was, DUI:Get("Chat", "frameStyle"))
        T.isnil(d, name .. ", stored after off: " .. tostring(d))

        -- Nothing is held, so what Daylight UI reads while on is the stored look itself.

        DUI:Set("PenUltimateUI", "chat.enabled", true)
        stub.RunTimers()
        d = diff(was, DUI:Get("Chat", "frameStyle"))
        T.isnil(d, name .. ", while on: " .. tostring(d))
        off(DUI, ns)
        d = diff(was, DUI:Get("Chat", "frameStyle"))
        T.isnil(d, name .. ", after a second on and off: " .. tostring(d))
        T.eq(DUI.APIReport.HeldBy("Chat", "frameStyle.global"), nil, name .. ": nothing held")
    end
end)

T.test("chat art: no me.Override names a frameStyle path or the top line, on any path", function()
    local named = {}
    local DUI, ns = world({ on = false })

    -- Daylight UI applies and gives back every hold as a change with source "hold" (API.lua
    -- 2869, 2894), so a hold taken and released between two checks is still seen.

    ns.me.On("SettingChanged", function(scope, path, _, source)
        if source == "hold" and scope == "Chat" and (tostring(path):find("^frameStyle") or path == "topLine") then
            named[#named + 1] = scope .. ":" .. path
        end
    end)
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
    DUI:Set("Chat", "boxInputAt", "top")
    stub.RunTimers()
    DUI:Set("Chat", "outline", true)
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    off(DUI, ns)
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
    stub.FireEvent("PLAYER_LOGOUT")
    T.eq(#named, 0, table.concat(named, ", "))
    for key in pairs(ns.ChatPanel.ART_HOLDS) do
        T.falsy(key:find("^frameStyle") or key == "topLine", "not a held art key: " .. key)
    end
end)

-- == The hide ==

T.test("chat art: the shells of the corner panel, the second panel and each window are hidden while on and after every repaint", function()
    local DUI, ns, CH = world()
    local p = parts(ns)
    T.truthy(p.side, "the second panel's shell is a part")
    T.eq(#p.floats, 1, "the undocked window's shell is a part")
    local ok, why = hiddenAll(ns)
    T.truthy(ok, "on: " .. tostring(why))
    for _, step in ipairs({
        { "a style change (RepaintAll)", function() DUI.NotifyStyleChanged() end },
        { "a chat setting", function() DUI:Set("Chat", "outline", true) end },
        { "a General look setting", function() DUI:Set("general", "borderPx", 6) end },
        { "the chat's own look", function() DUI:Set("Chat", "frameStyle.global", false) end },
        { "a scale change", function() CH.Chat.ScaleTo(1.25); DUI:Set("Chat", "textSize", 15) end },
        { "a pass over the windows", function() CH.Chat.Pass() end },
    }) do
        step[2]()
        stub.RunTimers()
        ok, why = hiddenAll(ns)
        T.truthy(ok, step[1] .. ": " .. tostring(why))
    end
end)

T.test("chat art: a window opened or pulled out while on never shows Daylight UI's art", function()
    local _, ns, CH = world()
    local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame3", UIParent)
    cf.editBox = CreateFrame("EditBox", "ChatFrame3EditBox", UIParent)
    _G.CHAT_FRAMES[3] = "ChatFrame3"

    -- Daylight UI dresses it on its next pass, with no chat repaint: the dress hook catches it.

    local repaints = ns.ChatPanel.cleared
    CH.Chat.Pass()
    T.eq(ns.ChatPanel.cleared, repaints, "no chat repaint ran")
    local shell = CH.Chat.PanelOf(cf) and ns.DUI.Style.GetShell(CH.Chat.PanelOf(cf))
    T.truthy(shell and shell ~= parts(ns).panel, "the new window has its own panel")
    T.falsy(shell:IsShown(), "its shell is hidden as it is made")

    -- A docked window pulled out later: its panel shows on that pass, its shell stays hidden.

    local cf4 = CreateFrame("ScrollingMessageFrame", "ChatFrame4", UIParent)
    cf4.editBox = CreateFrame("EditBox", "ChatFrame4EditBox", UIParent)
    cf4.isDocked = true
    _G.CHAT_FRAMES[4] = "ChatFrame4"
    CH.Chat.Pass()

    -- Docked, its own panel is made hidden (Chat.lua 290-296, 757-764); its shell is hidden
    -- as it is made, so undocking never shows it.

    local own
    for _, s in ipairs(parts(ns).floats) do
        if s:GetParent() and s:GetParent():GetParent() == cf4 then own = s end
    end
    T.truthy(own, "the docked window has its own panel")
    T.falsy(own:IsShown(), "its shell is hidden while it is docked")
    cf4.isDocked = nil
    CH.Chat.Pass()
    local p4 = CH.Chat.PanelOf(cf4)
    T.truthy(p4 and p4:IsShown(), "its panel shows once undocked")
    T.falsy(ns.DUI.Style.GetShell(p4):IsShown(), "its shell does not")
    local ok, why = hiddenAll(ns)
    T.truthy(ok, tostring(why))
end)

T.test("chat art: both accent top lines are cleared while on and have the accent back after off", function()
    local DUI, ns, CH = world()
    local main, side = CH.Box.main.topLine, CH.Box.side.topLine
    T.truthy(main and side, "both panes have a top line")
    T.eq(lineAlpha(main), 0, "the corner panel's line is clear")
    T.eq(lineAlpha(side), 0, "the second panel's line is clear")
    DUI.NotifyStyleChanged()
    DUI:Set("general", "accent", { 0.2, 0.6, 0.9 })
    stub.RunTimers()
    T.eq(lineAlpha(main), 0, "clear after a repaint")
    T.eq(lineAlpha(side), 0)
    off(DUI, ns)
    T.truthy(main:IsShown(), "the line is Daylight UI's again")
    T.eq(lineAlpha(main), 0.9, "Daylight UI's accent at 0.9 (Box.lua 1529)")
    T.eq(lineAlpha(side), 0.9)
end)

-- Logout is test_chat_art_round1's: nothing drawn survives it, so it shows nothing back.

T.test("chat art: off, PenUltimate UI off and Daylight UI's chat gone show every shell as found and put every alpha back", function()
    for _, how in ipairs({ "chat off", "PenUltimate UI off", "Daylight UI's chat gone" }) do
        local DUI, ns = world({ on = false })
        local p = parts(ns)

        -- A shell the player's own setup left hidden stays hidden.

        p.side:Hide()
        local rule = p.rule:GetAlpha()
        DUI:Set("PenUltimateUI", "chat.enabled", true)
        stub.RunTimers()
        T.truthy(hiddenAll(ns), how .. ": hidden while on")
        T.eq(p.rule:GetAlpha(), 0, how .. ": the rule clear")
        if how == "chat off" then
            off(DUI, ns)
        elseif how == "PenUltimate UI off" then
            DUI:Set("PenUltimateUI", "enabled", false)
            stub.RunTimers()
        elseif how == "Daylight UI's chat gone" then
            local holder = ns.Daylight.Chat.Holder
            ns.Daylight.Chat.Holder = function() return nil end
            ns.ChatPanel.Request(); stub.RunTimers()
            ns.Daylight.Chat.Holder = holder
            stub.RunTimers()
        end
        T.truthy(p.panel:IsShown(), how .. ": the corner panel's shell shows")
        T.falsy(p.side:IsShown(), how .. ": the second panel's shell as it was found")
        T.truthy(p.floats[1]:IsShown(), how .. ": the window's shell shows")
        T.eq(p.rule:GetAlpha(), rule, how .. ": the rule's alpha back")
        T.falsy(DUI.APIReport.Painting("chat"), how .. ": the paint ended")
    end
end)

T.test("chat art: a refused input position keeps the hide; the art comes back only when the chat stops", function()
    local DUI, ns = world({ on = false })

    -- Another plugin holds the input position first, so Daylight UI refuses PenUltimate UI's hold.

    local other = DUI.API.For("OtherInput").Override("Chat", "boxInputAt", "top")
    T.truthy(other, "the other hold is taken")
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
    T.eq(ns.ChatPanel.InputState(), "refused")
    T.truthy(hiddenAll(ns), "the chat still draws, so the art stays hidden")
    off(DUI, ns)
    T.truthy(shownAll(ns), "shown once it stops")
end)

-- == The player's look while on ==

T.test("chat art: the player editing a chat look row while on keeps their value; nothing else changes, nothing is held", function()
    local DUI, ns = world({ before = profile(false, true) })
    local was = deepCopy(DUI:Get("Chat", "frameStyle"))
    local seen = {}
    local listen = ns.me.On("SettingChanged", function(scope, path, _, source)
        if scope == "Chat" then seen[#seen + 1] = path .. " " .. tostring(source) end
    end)
    T.truthy(ns.me.SetSetting("Chat", "frameStyle.cornerPx", 9), "the row takes the player's value")
    stub.RunTimers()
    T.eq(DUI:Get("Chat", "frameStyle.cornerPx"), 9, "the stored value is theirs")
    was.cornerPx = 9
    local d = diff(was, DUI:Get("Chat", "frameStyle"))
    T.isnil(d, "nothing else changed: " .. tostring(d))
    T.eq(DUI.APIReport.HeldBy("Chat", "frameStyle.cornerPx"), nil, "not held")
    T.truthy(hiddenAll(ns), "and nothing of it shows under PenUltimate UI's window")
    for _, line in ipairs(seen) do T.falsy(line:find("hold"), "no hold change: " .. line) end
    ns.API.Off(listen)
    off(DUI, ns)
    d = diff(was, DUI:Get("Chat", "frameStyle"))
    T.isnil(d, "after off: " .. tostring(d))
end)

T.test("chat art: another plugin holding a chat frameStyle key or claiming the panel neither stops nor is spoiled by the hide", function()
    local DUI, ns = world({ on = false, before = profile(true, false) })
    local me = DUI.API.For("OtherLook")
    local stored = DUI:Get("Chat", "frameStyle.shadowAlpha")
    local held = me.Override("Chat", "frameStyle.shadowAlpha", 0.66)
    local claim = me.Paint("chat", function() end, { owns = { "panel" } })
    stub.RunTimers()
    T.truthy(held, "the other hold is taken")
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
    T.truthy(ns.ChatPanel.Instance() and ns.ChatPanel.Panel().frame:IsShown(), "PenUltimate UI draws the chat")
    T.truthy(hiddenAll(ns), "its hide applies")
    T.eq(DUI:Get("Chat", "frameStyle.shadowAlpha"), 0.66, "the other hold stands while on")
    off(DUI, ns)
    T.eq(DUI:Get("Chat", "frameStyle.shadowAlpha"), 0.66, "and after PenUltimate UI's off")
    ns.API.Off(held)
    ns.API.Off(claim)
    stub.RunTimers()
    T.eq(DUI:Get("Chat", "frameStyle.shadowAlpha"), stored, "the player's value back when the other lets go")
    T.truthy(shownAll(ns), "the art is Daylight UI's")
end)

T.test("chat art: in a fight the hide and the show touch no protected frame", function()
    local DUI, ns, CH = world()
    Fights.EnterFight()

    -- Daylight UI repaints and dresses a new window, and PenUltimate UI's chat stops and starts
    -- again, all in the fight.

    DUI.NotifyStyleChanged()
    local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame3", UIParent)
    cf.editBox = CreateFrame("EditBox", "ChatFrame3EditBox", UIParent)
    _G.CHAT_FRAMES[3] = "ChatFrame3"
    CH.Chat.Pass()
    stub.RunTimers()
    T.truthy(hiddenAll(ns), "hidden through a repaint and a new window in combat")
    for name, s in pairs(shellsOf(ns)) do T.falsy(s:IsProtected(), name .. " is a plain frame") end
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    stub.RunTimers()
    T.truthy(shownAll(ns), "shown in combat")
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.RunTimers()
    T.truthy(hiddenAll(ns), "hidden again in combat")
    local errors = Fights.LeaveFight()
    T.eq(#errors, 0, table.concat(errors, "; "))
end)

-- == The layout ==

-- Where PenUltimate UI's window, the lines and Daylight UI's pieces sit, in UI units on the screen
-- and around each other, with the player's border thickness T (General's, on the global style)
-- and the chat's mover anchored at its point (Movers.lua 377-394), 100 units from the screen's
-- middle toward that corner.
local AWAY = { BOTTOMLEFT = { -100, -100 }, CENTER = { 0, 0 }, TOPRIGHT = { 100, 100 } }

local function measure(T_, point)
    point = point or "BOTTOMLEFT"
    local DUI, ns, CH = world({ before = function(D)
        D:Set("general", "borderPx", T_)

        -- The lines' laid-out size matches the size the fake gives them, as in game.

        D:Set("Chat", "matchInfo", false)
        D:Set("Chat", "width", 400)
        D:Set("Chat", "height", 180)
        D.DB.Positions().chat = { 0, 0, at = point, ax = AWAY[point][1], ay = AWAY[point][2] }
        D.Movers.Apply("chat")
    end })
    local holder = ns.Daylight.Chat.Holder()
    local area = ns.ChatPanel.Instance().area
    local win = ns.ChatPanel.Panel().frame
    local function rect(f)
        local l, r, t, b = Clip.Screen(f)
        if not l then return nil end
        local k = f:GetEffectiveScale()
        return { l = l / k, r = r / k, t = t / k, b = b / k }
    end
    local H, A, W = rect(holder), rect(area), rect(win)
    local G = rect(CH.Chat.grip)
    local tiles = rect(_G.DaylightUIChatTiles)
    local px = ns.DUI.Pixel.Px(CH.Chat.Panel(), T_)
    return { inset = CH.Chat.inset, px = px, area = { x = A.l - H.l, y = A.b - H.b }, holderW = H.r - H.l,
        screen = { area = A, win = W, holder = H },
        win = { x = W.l - H.l, y = W.b - H.b, top = W.t - A.t, right = W.r - A.r, bottom = A.b - W.b },
        grip = { right = G.r - W.r, bottom = W.b - G.b, l = G.l, r = G.r, t = G.t, b = G.b }, W = W,
        tiles = tiles and { bottom = tiles.b - W.t } or nil, linesW = A.r - A.l }
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

-- How far the lines and PenUltimate UI's window move on the screen for T, by anchor: the holder
-- grows by 2T away from its anchor and the inset by T, so a bottom-left anchor moves them T
-- right and up, a centre anchor not at all, a top-right anchor T left and down.
local MOVE = { BOTTOMLEFT = { 1, 1 }, CENTER = { 0, 0 }, TOPRIGHT = { -1, -1 } }

T.test("chat art: the player's border thickness T moves the block on the screen by anchor: bottom-left T right and up, centre none, top-right T left and down", function()
    local report = {}
    for _, point in ipairs({ "BOTTOMLEFT", "CENTER", "TOPRIGHT" }) do
        local m = { [0] = measure(0, point), [4] = measure(4, point), [8] = measure(8, point) }
        local dx, dy = MOVE[point][1], MOVE[point][2]
        for _, T_ in ipairs({ 0, 4, 8 }) do
            local v, z, n = m[T_], m[0], point .. " T " .. T_ .. ": "
            local shift = v.px
            local sa, za, sw, zw = v.screen.area, z.screen.area, v.screen.win, z.screen.win
            T.truthy(near(v.inset, z.inset + shift), n .. "Daylight UI's inset grows by T (Chat.lua 684-686)")
            T.truthy(near(sa.l, za.l + dx * shift), n .. ("the lines move %d x T across"):format(dx))
            T.truthy(near(sa.b, za.b + dy * shift), n .. ("and %d x T up"):format(dy))
            T.truthy(near(sw.l, zw.l + dx * shift) and near(sw.b, zw.b + dy * shift), n .. "PenUltimate UI's window moves with them")
            T.truthy(near(v.win.top, z.win.top), n .. "the header above the lines does not change")
            T.truthy(near(v.win.right, z.win.right) and near(v.win.bottom, z.win.bottom), n .. "nor the body round them")
            T.truthy(near(v.holderW, z.holderW + 2 * shift), n .. "the holder grows by 2T")
            T.truthy(near(v.grip.right, z.grip.right + shift), n .. "the grip sits T further out to the right")
            T.truthy(near(v.grip.bottom, z.grip.bottom + shift), n .. "and below")
            T.truthy(v.tiles and v.tiles.bottom >= 0, n .. "the whisper tiles sit above the window")
            T.truthy(near(v.tiles.bottom, z.tiles.bottom + shift), n .. "T further above it")

            -- The grip never reaches the rail or the tabs, which sit above the lines.

            T.truthy(v.grip.t < v.W.t - v.win.top, n .. "the grip stays below the lines' top")
        end
        report[#report + 1] = ("%s lines at T 0/4/8 (%.3f,%.3f) (%.3f,%.3f) (%.3f,%.3f)"):format(point,
            m[0].screen.area.l, m[0].screen.area.b, m[4].screen.area.l, m[4].screen.area.b,
            m[8].screen.area.l, m[8].screen.area.b)
        if point == "BOTTOMLEFT" then
            report[#report + 1] = ("T 0 inset %.3f; T 4 shift %.3f; T 8 shift %.3f; grip past the window's right "
                .. "%.3f/%.3f/%.3f and bottom %.3f/%.3f/%.3f; tiles above the window %.3f/%.3f/%.3f"):format(
                m[0].inset, m[4].px, m[8].px, m[0].grip.right, m[4].grip.right, m[8].grip.right,
                m[0].grip.bottom, m[4].grip.bottom, m[8].grip.bottom, m[0].tiles.bottom, m[4].tiles.bottom, m[8].tiles.bottom)
        end
    end
    io.write("    layout (UI units): " .. table.concat(report, "; ") .. "\n")
end)

T.test("chat art: a frameStyle.borderPx hold is inert on the global style, so it could not undo the move", function()
    local DUI, ns, CH = world({ before = function(D) D:Set("general", "borderPx", 8) end })
    local inset = CH.Chat.inset
    local h = DUI.API.For("OtherLook").Override("Chat", "frameStyle.borderPx", 0)
    stub.RunTimers()
    T.truthy(h, "the hold is taken")
    T.eq(DUI:Get("Chat", "frameStyle.borderPx"), 0, "the chat's own value reads 0")
    CH.Chat.Layout()
    T.eq(CH.Chat.inset, inset, "Daylight UI still draws General's 8 (Style.lua 460-485)")
    ns.API.Off(h)
end)
