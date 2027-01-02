local stub = require("stub")

-- The production chat window (PenUltimateUI/Chat/ChatPanel.lua, ChatTabs.lua, ChatField.lua) and its
-- Settings pages (PenUltimateUI/Settings/WorkspaceChat.lua): Daylight UI's chat art hidden by drawing only,
-- the Architectural Tonal window round the lines frame, the chat background and the input
-- position held for the panel and the typing field, everything given back when off.

-- The fake keeps me.Override's documented behavior (API.md 1.23): the held value is the
-- setting's value while held, the player's comes back on API.Off, and fx.refuse names the
-- settings another plugin already holds (a nil handle). fx.store stands for Daylight UI's own
-- record of the player's value while held.
local function load(saved)
    local DUI, ns = stub.LoadPlugin({ module = true })
    DUI:Set("PenUltimateUI", "healerMana.enabled", false)
    if saved then ns.mod.db.instances = { chat = saved } end
    local fx = { holds = {}, off = {}, n = 0, writes = {}, was = {}, refuse = {}, record = {}, inputs = {},
        settings = { matchInfo = false, width = 428, height = 208, textSize = 14, tabSize = 12, lineSpacing = 2, outline = false,
            align = "left", ["media.font"] = "general", hides = "fightsIdle", boxInputAt = "bottom" } }
    fx.holder = CreateFrame("Frame", "DaylightUIChat", UIParent)
    fx.holder:SetSize(440, 230)
    fx.holder:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 20)
    fx.panel = CreateFrame("Frame", "DaylightUIChatPanel", fx.holder)
    fx.chat = { float = 1, Dress = function() end, ApiPainted = function() end }
    fx.convo = { Open = function() end }
    fx.row = CreateFrame("Frame", nil, fx.panel)
    local box = { Tabs = function() return {} end, Pick = function() end, main = { row = fx.row } }
    fx.box = box
    local get = DUI.GetModule
    DUI.GetModule = function(self, name)
        if name == "Chat" then return { enabled = true, ns = { Box = box, Chat = fx.chat, Convo = fx.convo } } end
        return get(self, name)
    end

    -- me.Hook on the fake chat's tables: PenUltimate UI's chat takes the chat only with its three
    -- hooks in (corrections round two, docs/tasks/p1-chat-art-hide.yaml).

    fx.hooks = {}
    ns.me.Hook = function(t, name)
        local h = { hook = true, tbl = t, name = name }
        fx.hooks[h] = true
        return h
    end
    ns.me.Unhook = function(h) if type(h) == "table" then h.dead = true; fx.hooks[h] = nil end end
    DUI.API.GetFrame = function(what) if what == "chat" then return fx.panel end end
    DUI.API.GetSetting = function(scope, path) if scope == "Chat" then return fx.settings[path] end end
    DUI.Set = function(_, scope, path, v)
        fx.writes[#fx.writes + 1] = scope .. ":" .. path .. "=" .. tostring(v)
        if scope == "Chat" then fx.settings[path] = v end
        if scope == "PenUltimateUI" and path == "chat.enabled" then ns.mod.db.chat.enabled = v; ns.ChatPanel.Request() end
        return true
    end
    -- One setting, or many with one handle (API 1.23's batch form).
    local function take(key, val)
        local path = key:match("^Chat:(.+)$")
        if path then
            fx.was[key], fx.record[key] = fx.settings[path], fx.settings[path]
            fx.settings[path] = val
        end
        fx.holds[key] = val
    end
    ns.me.Override = function(scope, path, v)
        fx.handle = fx.handle or {}
        local keys = {}
        if type(path) == "table" then
            fx.calls = (fx.calls or 0) + 1
            for k, val in pairs(path) do
                if not fx.refuse[scope .. ":" .. k] then take(scope .. ":" .. k, val); keys[#keys + 1] = scope .. ":" .. k end
            end
        else
            fx.single = fx.single or {}
            fx.single[path] = (fx.single[path] or 0) + 1
            if fx.refuse[scope .. ":" .. path] then return nil end
            take(scope .. ":" .. path, v)
            keys[1] = scope .. ":" .. path
        end
        fx.n = fx.n + 1
        fx.handle[fx.n] = keys
        return fx.n
    end
    local off = DUI.API.Off
    DUI.API.Off = function(h)
        if type(h) == "number" and fx.handle and fx.handle[h] then
            for _, key in ipairs(fx.handle[h]) do
                fx.off[#fx.off + 1] = key
                if fx.holds[key] ~= nil then
                    local path = key:match("^Chat:(.+)$")
                    if path then fx.settings[path] = fx.was[key] end
                end
                fx.holds[key], fx.record[key] = nil, nil
            end
            fx.handle[h] = nil
            return
        end
        if fx.inputs[h] then
            fx.inputs[h], fx.input = nil, nil
            return
        end
        if off then return off(h) end
    end
    -- me.ChatInput (API 1.26): one owner; fx.noInput refuses it.
    ns.me.ChatInput = function(frame)
        if fx.noInput or fx.input then return nil end
        fx.input = frame
        local h = {}
        fx.inputs[h] = frame
        return h
    end
    -- The game's EventRegistry: one callback per owner and event.
    fx.reg = { cbs = {} }
    function fx.reg:RegisterCallback(event, fn, owner) self.cbs[event] = { fn = fn, owner = owner } end
    function fx.reg:UnregisterCallback(event) self.cbs[event] = nil end
    function fx.reg:Fire(event, box)
        local c = self.cbs[event]
        if c then c.fn(c.owner, box) end
    end
    _G.EventRegistry = fx.reg
    ns.me.Paint = function(kind, fn, o)
        fx.paint = { kind = kind, fn = fn, owns = o and o.owns }
        fx.n = fx.n + 1
        fx.handle = fx.handle or {}
        fx.handle[fx.n] = { "paint:" .. kind }
        fx.holds["paint:" .. kind] = true
        return fx.n
    end
    local on = ns.me.On
    ns.me.On = function(event, fn)
        if event == "SettingChanged" then
            fx.listeners = fx.listeners or {}
            fx.listeners[#fx.listeners + 1] = fn
            fx.changed = function(...) for _, l in ipairs(fx.listeners) do l(...) end end
        end
        return on and on(event, fn) or {}
    end
    -- Daylight UI's lines frame (API.ChatLines("main")) on its holder.
    fx.lines = CreateFrame("Frame", nil, fx.holder)
    fx.lines:SetSize(400, 180)
    fx.lines:SetPoint("BOTTOMLEFT", fx.holder, "BOTTOMLEFT", 10, 10)
    ns.API.ChatLines = function(pane) if pane == "main" then return fx.lines end end
    -- Daylight UI's chat rows (API 1.26 SettingInfo, me.SetSetting): fx.rows describes the rows
    -- that save one setting each; "textSize" has none (its row reads through its own get).
    fx.rows = {
        width = { type = "slider", label = "Chat width", min = 250, max = 1000, step = 1 },
        height = { type = "slider", label = "Chat height", min = 100, max = 600, step = 1 },
        matchInfo = { type = "toggle", label = "Match the info panel's size" },
        lineSpacing = { type = "slider", label = "Line spacing", min = 0, max = 12, step = 1, unit = "px" },
        align = { type = "dropdown", label = "Message alignment", choices = { { key = "left", text = "Left" }, { key = "right", text = "Right" } } },
        hides = { type = "dropdown", label = "Chat hides", choices = { { key = "never", text = "Never" }, { key = "fightsIdle", text = "In fights and when idle" } } },
    }
    fx.sets = {}
    ns.API.SettingInfo = function(scope, path)
        local r = scope == "Chat" and fx.rows[path]
        if not r then return nil end
        local t = { value = fx.settings[path] }
        for k, v in pairs(r) do t[k] = v end
        return t
    end
    ns.me.SetSetting = function(scope, path, v)
        if scope ~= "Chat" or not fx.rows[path] then return false, "no row" end
        fx.sets[#fx.sets + 1] = path .. "=" .. tostring(v)
        fx.settings[path] = v
        if fx.changed then fx.changed("Chat", path, v, "plugin:PenUltimateUI") end
        return true
    end
    return ns, fx
end

-- Daylight UI drops a held setting the player changes (they win) and says so.
local function playerSets(fx, path, value)
    local key = "Chat:" .. path
    fx.holds[key], fx.record[key] = nil, nil
    for _, keys in pairs(fx.handle or {}) do
        for i = #keys, 1, -1 do if keys[i] == key then table.remove(keys, i) end end
    end
    fx.settings[path] = value
    fx.changed("Chat", path, value, "player")
end

T.test("chat: no Daylight UI chat setting is held or copied; the input position is the one hold", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local st = ns.ChatPanel.Instance().store
    T.isnil(fx.calls, "no batch hold")
    local held = {}
    for key in pairs(fx.holds) do if key:find("^Chat:") then held[#held + 1] = key end end
    table.sort(held)
    local want = { "Chat:boxInputAt" }
    for key in pairs(ns.ChatPanel.ART_HOLDS) do want[#want + 1] = "Chat:" .. key end
    table.sort(want)
    T.eq(table.concat(held, ","), table.concat(want, ","), "the input position and the art-hiding holds")
    for _, key in ipairs({ "w", "h", "matchInfo", "lineSpacing", "align" }) do
        T.isnil(rawget(st, key), key .. " is not copied into PenUltimate UI's store")
    end
    -- PenUltimate UI's own settings write nothing to Daylight UI.
    local writes, offs = #fx.writes, #fx.off
    ns.ChatPanel.Set("cornerWeight", 3)
    ns.ChatPanel.Set("reach", 0.5)
    T.eq(#fx.writes, writes, "PenUltimate UI's own settings write nothing")
    T.eq(#fx.off, offs, "and release nothing")
    T.eq(#fx.sets, 0)
    for _, key in ipairs({ "media.font", "textSize", "outline", "tabSize", "lineSpacing", "align", "width", "height",
        "matchInfo" }) do
        T.isnil(fx.holds["Chat:" .. key], key .. " is never held")
    end
    T.eq(fx.settings.textSize, 14, "the player's chat text size stands")
    T.eq(fx.settings.lineSpacing, 2, "and their line spacing")
    T.eq(fx.settings["media.font"], "general", "and their chat font")
    T.eq(fx.settings.width, 428, "and their size")
end)

T.test("chat: copies an earlier build stored of Daylight UI's size, line spacing and alignment stay, unread", function()
    local ns, fx = load({ schema = 8, w = 700, h = 300, matchInfo = false, lineSpacing = 6, align = "right", inherited = true })
    ns.ChatPanel.Request(); stub.RunTimers()
    local st = ns.ChatPanel.Instance().store
    T.eq(table.concat({ rawget(st, "w"), rawget(st, "h"), tostring(rawget(st, "matchInfo")), rawget(st, "lineSpacing"),
        rawget(st, "align") }, ","), "700,300,false,6,right", "kept as stored")
    T.eq(fx.settings.lineSpacing, 2, "Daylight UI's own value is what draws")
    T.eq(fx.settings.align, "left")
    T.eq(#fx.writes, 0, "nothing written")
end)

T.test("chat: copies of Daylight UI's chat text an earlier build stored stay, unread; nothing is written", function()
    local ns, fx = load({ font = "lsm:Arial", textSize = 30, outline = true, tabSize = 40, schema = 7, w = 500, h = 200 })
    ns.ChatPanel.Request(); stub.RunTimers()
    local st = ns.ChatPanel.Instance().store
    T.eq(rawget(st, "font"), "lsm:Arial", "kept")
    T.eq(rawget(st, "textSize"), 30)
    T.eq(rawget(st, "outline"), true)
    T.eq(rawget(st, "tabSize"), 40)
    local tab = ns.ChatPanel.TabText(st, 1)
    T.eq(tab.font, ns.ChatPanel.Font(), "the tab labels take Daylight UI's chat font")
    T.eq(tab.size, math.floor(12 * ns.Layout.PxPerUnit() + 0.5), "at Daylight UI's tab text size")
    ns.ChatPanel.ResetPart("text")
    T.eq(rawget(st, "textSize"), 30, "a text reset leaves the old copy alone")
    for _, w in ipairs(fx.writes) do
        T.falsy(w:find("^Chat:media%.font") or w:find("^Chat:textSize") or w:find("^Chat:outline") or w:find("^Chat:tabSize"), w)
    end
    T.eq(fx.settings.textSize, 14)
    T.eq(fx.settings.tabSize, 12)
end)

T.test("chat preview: the text size is Daylight UI's live size, else a labeled fixture (1.9ai item 4)", function()
    local ns, fx = load()
    local px = function(u) return math.floor(u * ns.Layout.PxPerUnit() + 0.5) end
    -- A saved size above 0 is the player's.
    fx.settings.textSize = 16
    local t = ns.ChatPanel.LineText()
    T.eq(t.size, px(16))
    T.falsy(t.fixture)
    -- While the setting is 0 Daylight UI follows the game's own size: the size its message frame
    -- draws at now (public API.ChatLines("main"), read only).
    fx.settings.textSize = 0
    fx.lines.GetFont = function() return "font", 17.2, "" end
    t = ns.ChatPanel.LineText()
    T.eq(t.size, px(17), "the size the lines draw at")
    T.falsy(t.fixture)
    -- Neither reads: the fixture, marked as one.
    fx.lines.GetFont = nil
    t = ns.ChatPanel.LineText()
    T.eq(t.size, px(ns.ChatPanel.FIXTURE_TEXT))
    T.eq(t.fixture, true, "never presented as the player's size")
    T.eq(#fx.writes, 0, "nothing written")
end)

T.test("chat: the window is drawn round Daylight UI's lines frame, which it never moves, and fades with the chat", function()
    local ns, fx = load({ look = "tonal" })
    local _, rel0, _, lx0, ly0 = fx.lines:GetPoint(1)
    ns.ChatPanel.Request(); stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    T.eq(win.frame:GetParent(), fx.holder, "inside Daylight UI's holder: it moves and scales with the chat")
    T.truthy(win.frame:GetFrameLevel() <= fx.holder:GetFrameLevel(), "behind the lines and tabs")
    local unit = ns.Geometry.Px(win.frame, 1)
    local g = win.geo
    -- At local scale 1 the reference: header 36, the 2 px ledge and 2 px separation (chat contract
    -- 8.6), messages 7 at the sides and top, 8 below, then the field's strip (36 high for its text, 7 from the
    -- bottom; ledger 1.9ah).
    T.eq(g.header, 36)
    T.eq(g.top, 36 + 2 + 2 + 7)
    T.eq(g.left, 7)
    T.eq(g.strip, 36 + 7)
    T.eq(g.bottom, 8 + 36 + 7)
    T.eq(win.w, math.floor(400 / unit + 0.5) + 14, "the lines' width and the padding each side")
    T.eq(win.h, 47 + math.floor(180 / unit + 0.5) + 8 + 43)
    local _, rel, _, x, y = win.frame:GetPoint(1)
    T.eq(rel, fx.lines, "placed by the lines frame")
    T.eq(x, -ns.Geometry.Px(win.frame, 7))
    T.eq(y, ns.Geometry.Px(win.frame, 47))
    local _, rel1, _, lx1, ly1 = fx.lines:GetPoint(1)
    T.eq(rel1, rel0, "the lines stay where Daylight UI put them")
    T.eq(lx1, lx0)
    T.eq(ly1, ly0)
    fx.chat.float = 0.25
    ns.ChatPanel.Follow()
    T.eq(win.frame:GetAlpha(), 0.25, "Daylight UI's hides modes float the window away")
end)

T.test("chat: the construction at the contract's 360 x 210 fixture (chat contract 9)", function()
    local ns = load()
    local C = ns.Construct
    local g = C.ChatFrame({ pad = 6, tabRow = 24, padX = 7, msgTop = 7, msgBottom = 8 })
    g.primaryLeg, g.secondaryLeg, g.reach, g.secondaryReach = 10, 9, 0.4, 0.24
    local back, art = C.ChatWindow(360, 210, g, { background = 0.8, support = 0.8, border = 1, architecture = 1,
        secondaryAlpha = ns.Style.CHAT.secondary, tints = ns.Style.WindowTints() })
    local by = {}
    for _, it in ipairs(back) do by[it.key] = it end
    for _, it in ipairs(art) do by[it.key] = it end
    local function rect(k) local it = by[k]; return table.concat({ it.x, it.y, it.w, it.h }, ",") end
    T.eq(rect("chat:body"), "0,0,360,210")
    T.eq(by["chat:body"].alpha, 0.8)
    T.eq(rect("chat:borderB"), "0,209,360,1")
    T.eq(rect("chat:pRun"), "0,0,144,2", "primary run 40%, 2 px")
    T.eq(rect("chat:pLeg"), "0,2,2,8", "the leg below the run: 10 px in all")
    T.eq(rect("chat:sRun"), "274,208,86,2", "secondary run 24%, 2 px (ledger 1.9ae)")
    T.eq(rect("chat:sLeg"), "358,201,2,7", "the leg above the run: 9 px in all")
    -- The field at its open place: 7 from the left, right and bottom, 36 tall for its text of 20.
    local fg = ns.ChatPanel.FieldGeometry(360, 210, 1)
    T.eq(table.concat({ fg.x, fg.y, fg.w, fg.h }, ","), "7,167,346,36")
    -- A tab row's contents taller than 24 grow the header; smaller ones never shrink it.
    T.eq(C.ChatFrame({ pad = 6, tabRow = 24, need = 30, padX = 7, msgTop = 7, msgBottom = 8 }).header, 42)
    T.eq(C.ChatFrame({ pad = 6, tabRow = 24, need = 13, padX = 7, msgTop = 7, msgBottom = 8 }).header, 36)
end)

-- Header delta B (+1 px), chat contract 8.6 (ledger 1.9ao), on the 360 x 210 fixture.

T.test("chat: header delta B draws the meter's tint, ledge and separation and lowers the tab row 1 px", function()
    local ns = load()
    local C, L = ns.Construct, ns.Style
    local g = C.ChatFrame({ pad = 6, tabRow = 24, padX = 7, msgTop = 7, msgBottom = 8 })
    g.primaryLeg, g.secondaryLeg, g.reach, g.secondaryReach = 10, 9, 0.4, 0.24
    T.eq(g.header, 36, "header 6 + 24 + 6")
    T.eq(g.tabTop, 7, "the tab row 1 px below centered")
    T.eq(g.header - (g.tabTop + g.tabRow), 5, "5 px clear above the ledge")
    T.eq(g.tabTop + g.tabRow - C.CHAT.indicator, 30, "the indicator on the row's last physical pixel")
    T.eq(g.top, 36 + 2 + 2 + 7, "messages below the ledge and the separation")
    local function draw(support, arch)
        local back, art = C.ChatWindow(360, 210, g, { background = 0.8, support = support, border = 1,
            architecture = arch, secondaryAlpha = L.CHAT.secondary, tints = L.WindowTints() })
        local by = {}
        for _, it in ipairs(back) do by[it.key] = it end
        for _, it in ipairs(art) do by[it.key] = it end
        return by, back
    end
    local by, back = draw(0.8, 1)
    local function rect(k) local it = by[k]; return table.concat({ it.x, it.y, it.w, it.h }, ",") end
    T.eq(rect("chat:header"), "0,0,360,36")
    T.eq(by["chat:header"].tint.a, "tintWhite")
    T.near(by["chat:header"].alpha, 0.02, 1e-12, "white 2% at the curated support")
    T.isnil(by["chat:header"].grad, "no gradient")
    T.eq(rect("chat:ledge"), "0,36,360,2")
    T.eq(by["chat:ledge"].tint.a, "tintWhite")
    T.near(by["chat:ledge"].alpha, 0.094, 1e-12, "white 9.4% at the curated support")
    T.eq(rect("chat:separation"), "0,38,360,2")
    T.eq(by["chat:separation"].tint.a, "accent")
    T.near(by["chat:separation"].alpha, 0.8, 1e-12, "the accent at 80%")
    T.isnil(by["chat:rule"], "the 1 px rule is gone")
    T.eq(L.CHAT.secondary, 0.8)
    T.near(by["chat:sRun"].alpha, 0.8, 1e-12, "secondary corner at 80%")
    T.near(by["chat:sLeg"].alpha, 0.8, 1e-12)
    -- The border shows beside the messages and along the bottom, never across the header band.
    T.isnil(by["chat:borderT"], "no top border")
    for _, it in ipairs(back) do
        if it.key:find("^chat:border") then T.truthy(it.y >= 40, "no border in rows 0 to 39: " .. it.key) end
    end
    T.eq(rect("chat:borderL"), "0,40,1,169")
    T.eq(rect("chat:borderR"), "359,40,1,169")
    T.eq(rect("chat:borderB"), "0,209,360,1")
    -- The same construction as the meter at the same support: one multiplier, never two.
    local panel = C.Panel(0, 0, 200, 120, { tints = L.WindowTints(), support = 0.8 })
    T.near(by["chat:header"].alpha, panel[2].alpha, 1e-12, "the meter's header tint")
    T.near(by["chat:ledge"].alpha, panel[3].alpha, 1e-12, "the meter's ledge")
    T.near(by["chat:separation"].alpha, panel[4].alpha, 1e-12, "the meter's hairline")
    by = draw(0.4, 0.5)
    T.near(by["chat:header"].alpha, 0.01, 1e-12, "half the support, half the tint")
    T.near(by["chat:ledge"].alpha, 0.047, 1e-12, "half the support, half the ledge")
    T.near(by["chat:separation"].alpha, 0.4, 1e-12, "the separation follows Accents")
    T.near(by["chat:sRun"].alpha, 0.4, 1e-12, "the secondary's 80% times Accents")
    -- Padding 0 keeps the tab row inside the header.
    local g0 = C.ChatFrame({ pad = 0, tabRow = 24, padX = 7, msgTop = 7, msgBottom = 8 })
    T.eq(g0.tabTop, 0)
    T.eq(g0.header, 24)
end)

T.test("chat: the live window draws delta B at the store's Supporting x Overall", function()
    local ns = load({ look = "tonal" })
    ns.ChatPanel.Request(); stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    T.eq(win.geo.tabTop, 7)
    local jk = win.back.jk
    local function white(t)
        local r, g, b = t:GetVertexColor()
        return r == 1 and g == 1 and b == 1
    end
    T.truthy(white(jk["chat:header"]), "white tint")
    T.near(jk["chat:header"]:GetAlpha(), 0.02, 1e-12, "2% at the curated Supporting 80%")
    T.truthy(white(jk["chat:ledge"]))
    T.near(jk["chat:ledge"]:GetAlpha(), 0.094, 1e-12)
    T.near(jk["chat:separation"]:GetAlpha(), 0.8, 1e-12)
    T.isnil(jk["chat:rule"])
    T.near(win.art.jk["chat:sRun"]:GetAlpha(), 0.8, 1e-12)
    local st = ns.ChatPanel.Instance().store
    st.support = 0.4
    ns.ChatPanel.Layout()
    T.near(jk["chat:header"]:GetAlpha(), 0.01, 1e-12, "Supporting x Overall, as the meter takes it")
    T.near(jk["chat:ledge"]:GetAlpha(), 0.047, 1e-12)
    T.falsy(jk["chat:borderL"] and jk["chat:borderL"]:IsShown(), "Supporting does not draw the border")
end)

T.test("chat: the window border is off by default, draws at its own opacity, and Supporting leaves it alone", function()
    local ns = load({ look = "tonal" })
    ns.ChatPanel.Request(); stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    local jk = win.back.jk
    local st = ns.ChatPanel.Instance().store
    local function shown(piece) return piece and piece:IsShown() and piece:GetAlpha() > 0 end
    local pieces = { "chat:borderL", "chat:borderR", "chat:borderB" }
    T.eq(st.borderOn, false, "off by default")
    T.isnil(rawget(st, "borderOn"), "not stored until set")
    for _, k in ipairs(pieces) do T.falsy(shown(jk[k]), k .. " hidden by default") end

    ns.ChatPanel.Set("borderOn", true)
    for _, k in ipairs(pieces) do T.near(jk[k]:GetAlpha(), 1, 1e-12, k .. " opaque at the default opacity") end
    ns.ChatPanel.Set("borderOpacity", 0.5)
    for _, k in ipairs(pieces) do T.near(jk[k]:GetAlpha(), 0.5, 1e-12, k .. " at its own opacity") end
    ns.ChatPanel.Set("overall", 0.5)
    T.near(jk["chat:borderL"]:GetAlpha(), 0.25, 1e-12, "times Overall")
    ns.ChatPanel.Set("overall", nil)
    ns.ChatPanel.Set("support", 0.2)
    T.near(jk["chat:borderL"]:GetAlpha(), 0.5, 1e-12, "Supporting does not change it")
    ns.ChatPanel.Set("support", nil)

    ns.ChatPanel.Set("borderOn", false)
    for _, k in ipairs(pieces) do T.falsy(shown(jk[k]), k .. " hidden again") end
    T.eq(rawget(st, "borderOpacity"), 0.5, "the opacity persists while off")
end)

T.test("chat: the border's switch and opacity are bound, with reset marks", function()
    local ns = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.Workspace.Open("chat")
    local st = ns.ChatPanel.Instance().store
    local D = ns.ChatPanel.DEFAULTS
    T.eq(D.borderOn, false)
    T.eq(D.borderOpacity, 1)
    local B = ns.Workspace.Binder({ store = function() return st end, missing = function() return false end,
        changed = function() end, set = ns.ChatPanel.Set, defaults = D })
    for _, key in ipairs({ "borderOn", "borderOpacity" }) do
        local r = B.reset(key)
        T.truthy(r.isDefault(), key .. " reads default at first")
        ns.ChatPanel.Set(key, key == "borderOn" and true or 0.3)
        T.falsy(r.isDefault(), key .. " reads changed once set")
        r.run()
        T.truthy(r.isDefault(), key .. " resets")
        T.isnil(rawget(st, key), key .. " follows its default again")
    end
end)

T.test("chat: a large tab text grows the header; the saved sizes stay as set", function()
    local ns, fx = load({ look = "tonal" })
    ns.ChatPanel.Request(); stub.RunTimers()
    -- Daylight UI's tab text size, in its units.
    local tabPx = math.floor(27 * ns.Layout.PxPerUnit() + 0.5)
    fx.settings.tabSize = 27
    ns.ChatPanel.Layout()
    local win = ns.ChatPanel.Panel()
    T.eq(win.geo.tabRow, tabPx + 2, "the label and the indicator's 1 px above and below")
    T.eq(win.geo.header, 6 + tabPx + 2 + 6)
    T.eq(ns.ChatPanel.Instance().store.pad, 6, "the padding is not rewritten")
    fx.settings.tabSize = 12
    ns.ChatPanel.Layout()
    T.eq(win.geo.tabRow, 24, "back to the configured row")
end)

T.test("chat: off releases every hold and hides the panel", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local p = ns.ChatPanel.Panel()
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.isnil(next(fx.holds), "nothing held")
    T.falsy(p.frame:IsShown())
end)

T.test("chat: a resize with Daylight UI's own grip stays Daylight UI's; the window follows its lines", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    local w0 = win.w
    fx.settings.width = 500
    fx.lines:SetWidth(460)
    fx.changed("Chat", "width", 500, "player")
    T.isnil(rawget(ns.ChatPanel.Instance().store, "w"), "no copy")
    T.isnil(fx.holds["Chat:width"], "nothing held")
    T.eq(fx.settings.width, 500, "the player's size stands")
    T.truthy(win.w > w0, "the window redrawn round the wider lines")
end)

T.test("chat: the workspace binds when-it-hides to Daylight UI's setting", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Chat")
    ns.Workspace.SelectTab(3)
    local hides
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == "Chat hides" then hides = c end
        end
    end
    T.truthy(hides, "Daylight UI's own row and label")
    ns.Controls.Set(hides, "never")
    T.eq(table.concat(fx.sets, ","), "hides=never", "one source of truth, through public me.SetSetting")
    T.eq(#fx.writes, 0, "never the internal setter")
    ns.Workspace.Close()
end)

T.test("chat settings: size, line spacing and alignment are Daylight UI's own rows, live; a drag costs one write per value", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    local function control(label)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.label and T.label(c) == label then return c end
            end
        end
    end
    ns.Workspace.SelectTab(1)
    for _, label in ipairs({ "Match the info panel's size", "Chat width", "Chat height" }) do
        T.truthy(control(label), label)
    end
    ns.Controls.Set(control("Chat width"), 600)
    T.eq(table.concat(fx.sets, ","), "width=600", "Daylight UI's width, through public me.SetSetting")
    ns.Workspace.SelectTab(2)
    local spacing, align = control("Line spacing"), control("Message alignment")
    T.truthy(spacing and align, "Daylight UI's rows")
    T.falsy(spacing.o.disabled(), "live")
    -- Controls.Set given the same value again writes nothing: one write per new value, no
    -- hold, no release.
    fx.sets = {}
    local calls, offs, redraws = fx.calls, #fx.off, ns.ChatPanel.cleared or 0
    local layouts = 0
    local layout = ns.ChatPanel.Layout
    ns.ChatPanel.Layout = function(...) layouts = layouts + 1; return layout(...) end
    for _, v in ipairs({ 4, 4, 4, 4, 5, 5, 5, 6, 6 }) do ns.Controls.Set(spacing, v) end
    ns.ChatPanel.Layout = layout
    T.eq(table.concat(fx.sets, ","), "lineSpacing=4,lineSpacing=5,lineSpacing=6", "one write per value, as Daylight UI's own row")
    T.eq(fx.calls, calls, "no Override taken")
    T.eq(#fx.off, offs, "nothing released")
    T.eq(ns.ChatPanel.cleared or 0, redraws, "no repaint claimed again")
    T.eq(layouts, 3, "one window redraw per value")
    T.isnil(fx.holds["Chat:lineSpacing"])
    T.isnil(rawget(ns.ChatPanel.Instance().store, "lineSpacing"), "no copy")
    ns.Controls.Set(align, "right")
    T.eq(fx.sets[#fx.sets], "align=right")
    -- Chat text size has no row that saves it, so it writes through the adapter's registered
    -- setter, as Daylight UI's own row does; PenUltimate UI keeps no copy.
    local size = control("Chat text size")
    T.truthy(size and not (size.o.disabled and size.o.disabled()), "enabled")
    local wrote
    local real = ns.Daylight.Chat.Set
    ns.Daylight.Chat.Set = function(key, v) wrote = key .. "=" .. tostring(v); return true end
    ns.Controls.Set(size, 17)
    ns.Daylight.Chat.Set = real
    T.eq(wrote, "textSize=17", "Daylight UI's own textSize")
    T.isnil(rawget(ns.ChatPanel.Instance().store, "textSize"), "no copy")
    ns.Workspace.Close()
end)

T.test("chat: Daylight UI's shells are hidden and its rule and top line cleared through the public chat paint", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx.paint.kind, "chat")
    T.eq(table.concat(fx.paint.owns, ","), "panel,boxTopLine,inputs", "the shell, the top line and, with the field on, the input shells claimed")
    local shell, side, float, rule, row, input = CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame"),
        UIParent:CreateTexture(), CreateFrame("Frame"), CreateFrame("Frame")
    local top = UIParent:CreateTexture()
    fx.paint.fn(CreateFrame("Frame"), { panel = shell, side = side, floats = { float }, rule = rule, tabRow = row,
        inputs = { input }, boxTopLine = top })
    T.falsy(shell:IsShown(), "border, corners, background and shadow hidden with the corner panel's shell")
    T.falsy(side:IsShown() or float:IsShown(), "the second panel's and the window's shells too")
    T.eq(shell:GetAlpha(), 1, "hidden, not faded")
    T.eq(top:GetAlpha() * select(4, top:GetVertexColor()), 0, "Daylight UI's accent top line clear")
    T.eq(rule:GetAlpha(), 0, "the rule under the tabs clear")
    T.eq(input:GetAlpha(), 0, "Daylight UI's input shell clear: PenUltimate UI's field is the art")
    T.falsy(input:IsShown(), "and hidden, for its gradients")
    T.eq(row:GetAlpha(), 1, "the tabs stay")
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.isnil(fx.holds["paint:chat"], "off: the paint ends and Daylight UI paints its own again")
    T.truthy(shell:IsShown() and side:IsShown() and float:IsShown(), "off: every shell shows again")
    T.eq(rule:GetAlpha(), 1)
    T.truthy(input:GetAlpha() == 1 and input:IsShown(), "off: the input shell shows again")
end)

-- == PenUltimate UI's own tabs ==

-- Daylight UI's public chat tab calls as PenUltimate UI uses them (API 1.23 list, select and hide;
-- 1.26 add, remove, move, side, rename, channels; each logged) and the second panel's strip.
local function withTabs(ns, fx)
    fx.tabs = { { name = "General", picked = true, unread = 0 }, { name = "Guild", unread = 2 },
                { name = "Loot", side = true, picked = true, unread = 0 } }
    fx.strip = CreateFrame("Frame", nil, fx.panel)
    fx.strip:SetSize(300, 20)
    fx.strip:SetPoint("TOPLEFT", fx.panel, "TOPLEFT", 0, 0)
    local panel = CreateFrame("Frame", nil, UIParent)
    fx.sideStrip = CreateFrame("Frame", nil, panel)
    fx.sideStrip:SetSize(200, 20)
    fx.box.side = { strip = fx.sideStrip, panel = panel, area = CreateFrame("Frame", nil, panel) }
    fx.box.side.area:SetSize(220, 120)
    fx.acts = {}
    local function log(name, a, b) fx.acts[#fx.acts + 1] = name .. ":" .. tostring(a) .. "," .. tostring(b) end
    local API = ns.API
    local getFrame = API.GetFrame
    API.GetFrame = function(what) if what == "chattabs" then return fx.strip end return getFrame(what) end
    API.ChatTabs = function()
        local out = {}
        for i, t in ipairs(fx.tabs) do
            out[i] = { index = i, name = t.name, unread = t.unread, picked = t.picked, side = t.side, combat = t.combat }
        end
        return out
    end
    API.SelectChatTab = function(i) fx.acts[#fx.acts + 1] = "pick:" .. i; return true end
    API.MoveChatTab = function(a, b) log("move", a, b); return true end
    API.RemoveChatTab = function(i) log("remove", i); return true end
    API.SetChatTabSide = function(i, on) log("side", i, on); return true end
    API.RenameChatTab = function(i, name) log("rename", i, name); return true end
    API.ShowChatChannels = function(i) log("show", i); return true end
    API.AddChatTab = function(combat, side)
        log("add", combat, side)
        fx.tabs[#fx.tabs + 1] = { name = combat and "Combat Log" or "New tab", combat = combat or nil, side = side or nil, unread = 0 }
        return #fx.tabs
    end
    ns.me.HideChatTabs = function(v) fx.hidden = v; return true end
end

local function tabText(d, k) return stub.Text(d.tabs.buttons[k].text) end

T.test("chat tabs: PenUltimate UI draws each panel's tabs in Daylight UI's emptied strips", function()
    local ns, fx = load({ look = "tonal" })
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx.hidden, true, "Daylight UI's tabs leave their strip")
    T.truthy(ns.ChatTabs.On())
    local main, side = ns.ChatTabs.Strip(false), ns.ChatTabs.Strip(true)
    T.eq(#main.tabs.buttons, 2, "the corner panel's two")
    T.eq(tabText(main, 1), "General")
    T.eq(tabText(main, 2), "Guild")
    T.eq(stub.Text(main.tabs.buttons[2].count), "2", "the unread count, its own string")
    T.eq(#side.tabs.buttons, 1)
    T.eq(tabText(side, 1), "Loot")
    -- In PenUltimate UI's panel header: from its pad, the header's height; the frame a child of
    -- the row Daylight UI's strip is in, so it sits above the chat and hides with it.
    local p = ns.ChatPanel.Panel()
    T.eq(main.frame:GetParent(), fx.strip:GetParent())
    local _, rel, _, x, y = main.frame:GetPoint(1)
    T.eq(rel, p.frame, "placed by PenUltimate UI's window")
    T.eq(x, ns.Geometry.Px(p.frame, 7), "at the side padding")
    T.eq(y, -ns.Geometry.Px(p.frame, 7), "inside the header, 1 px below centered (chat contract 8.6)")
    T.eq(main.thick, 24, "the tab row")
    local sp = main.tabs.o.spans
    T.truthy(sp[2][1] == sp[1][2], "each as wide as its label, side by side")
end)

T.test("chat tabs: a click picks (SelectChatTab talks there too); drag moves; Daylight UI's pick is followed", function()
    local ns, fx = load()
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    local b2 = main.tabs.buttons[2]
    b2:GetScript("OnClick")(b2, "LeftButton")
    T.eq(table.concat(fx.acts, " "), "pick:2", "one public pick, no separate talk call")
    -- Daylight UI picked another tab (a new tab, a whisper): ours follows without picking again.
    fx.acts = {}
    fx.tabs[1].picked, fx.tabs[2].picked = true, nil
    ns.ChatTabs.Refresh()
    T.eq(main.tabs.active, 1)
    T.eq(#fx.acts, 0, "no pick back")
    -- Drag tab 1 onto tab 2.
    local b1 = main.tabs.buttons[1]
    b1:GetScript("OnDragStart")(b1)
    b2.IsMouseOver = function() return true end
    b1:GetScript("OnDragStop")(b1)
    T.eq(#fx.acts, 0, "nothing inside the drag's own script")
    stub.RunTimers()
    T.truthy(table.concat(fx.acts, " "):find("move:1,2", 1, true), table.concat(fx.acts, " "))
end)

T.test("chat tabs: the right-click menu is Daylight UI's, item for item; middle-click asks to remove", function()
    local ns, fx = load()
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    local menu
    local open = ns.Controls.Menu
    ns.Controls.Menu = function(anchor, o) menu = o; return {} end
    local function keys()
        local out = {}
        for _, c in ipairs(menu.choices()) do out[#out + 1] = c[1] end
        return table.concat(out, ",")
    end
    local acts = function() return table.concat(fx.acts, " ") end
    local b2 = main.tabs.buttons[2]
    b2:GetScript("OnClick")(b2, "RightButton")
    T.eq(keys(), "show,rename,size,new,combat,panel,remove")
    menu.set("panel")
    T.truthy(acts():find("side:2,true", 1, true), acts())
    menu.set("show")
    T.truthy(acts():find("show:2", 1, true), "Channels opens Daylight UI's window")
    b2:GetScript("OnClick")(b2, "MiddleButton")
    T.eq(menu.choices()[1][1], "yes", "asks first")
    menu.set("yes")
    T.truthy(acts():find("remove:2", 1, true))
    -- "+" then a plain tab: added, picked, its Channels opened, as Daylight UI's own "+" does.
    fx.acts = {}
    main.plus:GetScript("OnClick")(main.plus)
    menu.set("new")
    T.eq(acts(), "add:false,false pick:4 show:4,nil")
    -- A combat log tab: added and picked, no Channels; with one there, none is offered again.
    fx.acts = {}
    main.plus:GetScript("OnClick")(main.plus)
    menu.set("combat")
    T.eq(acts(), "add:true,false pick:5")
    main.plus:GetScript("OnClick")(main.plus)
    T.eq(keys(), "new", "one combat log at most")
    ns.Controls.Menu = open
end)

T.test("chat tabs: the corner panel's last tab offers no move and no remove", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs[2].side = true
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    T.eq(#main.tabs.buttons, 1)
    local menu
    local open = ns.Controls.Menu
    ns.Controls.Menu = function(anchor, o) menu = o; return {} end
    local b1 = main.tabs.buttons[1]
    b1:GetScript("OnClick")(b1, "RightButton")
    local out = {}
    for _, c in ipairs(menu.choices()) do out[#out + 1] = c[1] end
    T.eq(table.concat(out, ","), "show,rename,size,new,combat")
    fx.acts = {}
    b1:GetScript("OnClick")(b1, "MiddleButton")
    T.eq(#fx.acts, 0, "middle click asks nothing and removes nothing")
    ns.Controls.Menu = open
end)

T.test("chat tabs: labels refresh on ChatUnreadChanged, and the listener is given back when off", function()
    local ns, fx = load()
    withTabs(ns, fx)
    local live, released = {}, {}
    local on, off = ns.me.On, ns.API.Off
    ns.me.On = function(event, fn)
        local h = on(event, fn)
        if event == "ChatUnreadChanged" then live[#live + 1] = { h = h, fn = fn } end
        return h
    end
    ns.API.Off = function(h)
        for _, x in ipairs(live) do if x.h == h then released[#released + 1] = h end end
        return off(h)
    end
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(#live, 1, "one unread listener while on")
    fx.tabs[2].unread = 7
    live[1].fn()
    stub.RunTimers()
    T.eq(stub.Text(ns.ChatTabs.Strip(false).tabs.buttons[2].count), "7", "the new count shows")
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(#released, 1, "given back when off")
    ns.me.On, ns.API.Off = on, off
end)

T.test("chat tabs: no ChatUnreadChanged (tab dots off) still draws, and ChatTabsChanged keeps labels current", function()
    local ns, fx = load()
    withTabs(ns, fx)
    local on = ns.me.On
    local tabsChanged
    ns.me.On = function(event, fn)
        if event == "ChatUnreadChanged" then return nil end
        local h = on(event, fn)
        if event == "ChatTabsChanged" then tabsChanged = fn end
        return h
    end
    ns.ChatPanel.Request(); stub.RunTimers()
    T.truthy(ns.ChatTabs.On(), "tabs drawn without the unread event")
    fx.tabs[2].unread = 0
    tabsChanged()
    stub.RunTimers()
    T.eq(tabText(ns.ChatTabs.Strip(false), 2), "Guild")
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.falsy(ns.ChatTabs.On(), "off with a nil handle in hand")
    ns.me.On = on
end)

T.test("chat tabs: off gives Daylight UI its tabs back; without its public tab calls they never leave", function()
    local ns, fx = load()
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx.hidden, false, "back")
    T.falsy(ns.ChatTabs.On())
    T.isnil(ns.ChatTabs.Strip(false))
    ns.mod.db.chat.enabled = true
    ns.API.MoveChatTab = nil
    fx.hidden = nil
    ns.ChatPanel.Request(); stub.RunTimers()
    T.isnil(fx.hidden, "a missing public tab call: Daylight UI's tabs stay")
    T.falsy(ns.ChatTabs.On())
end)

T.test("chat tabs: G7 off releases the tab-change listener", function()
    local ns, fx = load()
    withTabs(ns, fx)
    local live, released = {}, {}
    local on, off = ns.me.On, ns.API.Off
    ns.me.On = function(event, fn)
        local h = on(event, fn)
        if event == "ChatTabsChanged" then live[#live + 1] = h end
        return h
    end
    ns.API.Off = function(h)
        for _, x in ipairs(live) do if x == h then released[#released + 1] = h end end
        return off(h)
    end
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(#live, 1, "one listener while on")
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(#released, 1, "given back when off")
    ns.mod.db.chat.enabled = true
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(#live, 2, "taken again when on")
    ns.me.On, ns.API.Off = on, off
end)

T.test("chat: G3 after opt-out, a setting change is stored and nothing is held", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local p = ns.ChatPanel.Panel()
    local store = ns.ChatPanel.Instance().store
    for _, off in ipairs({ "chat", "global" }) do
        if off == "chat" then ns.mod.db.chat.enabled = false else ns.mod.db.enabled = false end
        ns.ChatPanel.Request(); stub.RunTimers()
        T.isnil(next(fx.holds), off .. ": nothing held")
        ns.ChatPanel.Set("textSize", 17)
        T.eq(store.textSize, 17, off .. ": the value is stored for re-enable")
        T.isnil(next(fx.holds), off .. ": Set holds nothing")
        ns.ChatPanel.ResetPart("size")
        T.isnil(next(fx.holds), off .. ": ResetPart holds nothing")
        T.falsy(p.frame:IsShown(), off .. ": the panel stays hidden")
        ns.mod.db.chat.enabled, ns.mod.db.enabled = true, true
        ns.ChatPanel.Set("textSize", 17)
        ns.ChatPanel.Request(); stub.RunTimers()
        T.truthy(p.frame:IsShown(), off .. ": on again shows it")
        T.truthy(next(fx.holds), off .. ": and holds again")
    end
end)

T.test("chat tabs: a click that clears an unread count keeps one strip and leaves nothing behind", function()
    local ns, fx = load()
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    local tabs = main.tabs
    -- Daylight UI's pick clears Guild's unread and says so at once, inside the click.
    ns.API.SelectChatTab = function(i)
        fx.tabs[1].picked, fx.tabs[i].picked, fx.tabs[i].unread = nil, true, 0
        ns.ChatTabs.Refresh()
        return true
    end
    local b2 = tabs.buttons[2]
    b2:GetScript("OnClick")(b2, "LeftButton")
    T.eq(ns.ChatTabs.Strip(false).tabs, tabs, "the same strip: an unread count is a label change")
    T.eq(stub.Text(b2.text), "Guild")
    -- A strip that was dropped draws nothing, even mid-selection.
    ns.Panel.DropTabs(tabs)
    ns.Panel.DrawTabs(tabs)
    for _, t in pairs(tabs.view.jk) do T.falsy(t:IsShown(), "nothing drawn after a drop") end
end)

T.test("chat tabs: a drag dims the tab and marks where it lands", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs[3].side = nil
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    local b1, b3 = main.tabs.buttons[1], main.tabs.buttons[3]
    b1:GetScript("OnDragStart")(b1)
    T.eq(b1:GetAlpha(), 0.5, "the dragged tab dims")
    b3.IsMouseOver = function() return true end
    main.frame:GetScript("OnUpdate")(main.frame, 0)
    local mark = main.marks.jk.drop
    T.truthy(mark and mark:IsShown(), "the landing mark")
    b1:GetScript("OnDragStop")(b1)
    T.eq(b1:GetAlpha(), 1)
    T.falsy(mark:IsShown(), "gone after the drop")
    stub.RunTimers()
    T.truthy(table.concat(fx.acts, " "):find("move:1,3", 1, true))
end)


T.test("chat tabs: a pick glides, and Daylight UI's change notice after it doesn't stop the glide", function()
    local ns, fx = load()
    withTabs(ns, fx)
    ns.API.MotionOn = function() return true end
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    local tabs = main.tabs
    ns.API.SelectChatTab = function(i)
        fx.tabs[1].picked, fx.tabs[i].picked, fx.tabs[i].unread = nil, true, 0
        return true
    end
    local b2 = tabs.buttons[2]
    b2:GetScript("OnClick")(b2, "LeftButton")
    T.truthy(tabs.driver:GetScript("OnUpdate"), "the accent glides")
    ns.ChatTabs.Refresh()
    ns.ChatPanel.Follow()
    T.eq(ns.ChatTabs.Strip(false).tabs, tabs, "no rebuild")
    T.truthy(tabs.driver:GetScript("OnUpdate"), "still gliding after the refresh and the follow")
end)

T.test("chat: an earlier build's store migrates once; illumination is removed and a changed support kept", function()
    local ns = load()
    local old = {}
    for k, v in pairs(ns.ChatPanel.DEFAULTS) do old[k] = v end
    for k, v in pairs(ns.ChatPanel.FOLLOW.filled) do old[k] = v end
    old.illumination, old.support, old.inherited = 0.2, 0.5, true
    ns.mod.db.instances = { chat = old }
    ns.ChatPanel.Request(); stub.RunTimers()
    local st = ns.ChatPanel.Instance().store
    T.isnil(rawget(st, "illumination"), "illumination removed, even a changed one")
    T.eq(rawget(st, "support"), 0.5, "the changed support kept")
    for _, k in ipairs({ "overall", "background", "architecture" }) do
        T.isnil(rawget(st, k), k .. " follows the default")
        T.eq(st[k], ns.ChatPanel.DEFAULTS[k])
    end
    T.eq(st.schema, ns.Layout.SCHEMA)
    T.eq(st.w, ns.ChatPanel.DEFAULTS.w, "the size untouched")
end)

-- == The input position hold (chat contract 6.1; owner, 2026-12-08) ==

T.test("chat input: held Under the panel once while on, through the public hold; the player's value comes back on release", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx.settings.boxInputAt, "below", "no footer rises and no line lifts under the field")
    T.eq(ns.ChatPanel.InputState(), "held")
    T.eq(fx.record["Chat:boxInputAt"], "bottom", "Daylight UI keeps the player's value while held")
    T.truthy(ns.ChatPanel.FieldOn())
    T.eq(fx.input, ns.ChatField.Frames().slot, "the typing box goes over PenUltimate UI's field")
    -- Follows, redraws and setting changes write nothing more.
    for _ = 1, 20 do ns.ChatPanel.Follow() end
    ns.ChatPanel.Set("textSize", 18)
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx.single.boxInputAt, 1, "written once")
    T.falsy(table.concat(fx.writes, ","):find("boxInputAt", 1, true), "never through the internal setter")
    T.isnil(rawget(ns.ChatPanel.Instance().store, "boxInputAt"), "PenUltimate UI keeps no copy of Daylight UI's setting")
    -- Opt-out and global disable both give it back.
    for _, off in ipairs({ "chat", "global" }) do
        if off == "chat" then ns.mod.db.chat.enabled = false else ns.mod.db.enabled = false end
        ns.ChatPanel.Request(); stub.RunTimers()
        T.eq(fx.settings.boxInputAt, "bottom", off .. ": the player's value back")
        T.isnil(fx.record["Chat:boxInputAt"], off .. ": no record left")
        T.isnil(fx.input, off .. ": the typing box given back")
        T.isnil(ns.ChatPanel.InputState(), off .. ": nothing held")
        T.isnil(fx.reg.cbs[ns.ChatField.GAINED], off .. ": the focus callbacks given back")
        ns.mod.db.chat.enabled, ns.mod.db.enabled = true, true
        ns.ChatPanel.Request(); stub.RunTimers()
        T.eq(fx.settings.boxInputAt, "below", off .. ": held again when on")
    end
end)

T.test("chat input: a reload keeps the player's value with Daylight UI and takes the hold again", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local saved = ns.ChatPanel.Instance().store
    -- Logout or a crash: Daylight UI puts the player's value back (its record); the store keeps none.
    local was = fx.record["Chat:boxInputAt"]
    local ns2, fx2 = load(saved)
    fx2.settings.boxInputAt = was
    ns2.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx2.record["Chat:boxInputAt"], "bottom", "the player's own value is what Daylight UI records again")
    T.eq(fx2.settings.boxInputAt, "below")
    T.eq(fx2.single.boxInputAt, 1)
    T.isnil(rawget(ns2.ChatPanel.Instance().store, "boxInputAt"))
    -- A player whose own choice is "below" keeps it after release too.
    local ns3, fx3 = load()
    fx3.settings.boxInputAt = "below"
    ns3.ChatPanel.Request(); stub.RunTimers()
    ns3.mod.db.chat.enabled = false
    ns3.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx3.settings.boxInputAt, "below")
end)

T.test("chat input: refused by Daylight UI, the field stays off and Daylight UI's own footer and box stay", function()
    local ns, fx = load()
    fx.refuse["Chat:boxInputAt"] = true
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(ns.ChatPanel.InputState(), "refused")
    T.falsy(ns.ChatPanel.FieldOn())
    T.isnil(fx.input, "the typing box stays on Daylight UI's footer")
    T.eq(fx.settings.boxInputAt, "bottom")
    T.eq(table.concat(fx.paint.owns, ","), "panel,boxTopLine", "Daylight UI's input shell not claimed")
    T.truthy(ns.ChatPanel.Panel().frame:IsShown(), "the window and tabs still draw")
    -- No typing box for the field: the hold is let go at once.
    local ns2, fx2 = load()
    fx2.noInput = true
    ns2.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx2.settings.boxInputAt, "bottom", "nothing held without the field")
    T.falsy(ns2.ChatPanel.FieldOn())
end)

T.test("chat input: the player changing it wins until PenUltimate UI's chat is next switched on", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    playerSets(fx, "boxInputAt", "top")

    -- The setting's callback only asks for a run; the field goes on the next frame.

    stub.RunTimers()
    T.eq(ns.ChatPanel.InputState(), "yielded")
    T.falsy(ns.ChatPanel.FieldOn())
    T.isnil(fx.input, "the typing box given back")
    T.eq(table.concat(fx.paint.owns, ","), "panel,boxTopLine", "the input shell is Daylight UI's again")
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.ChatPanel.Set("textSize", 18)
    T.eq(fx.settings.boxInputAt, "top", "theirs stands")
    T.eq(fx.single.boxInputAt, 1, "not taken again")
    ns.mod.db.chat.enabled = false
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(fx.settings.boxInputAt, "top", "release writes nothing over it")
    ns.mod.db.chat.enabled = true
    ns.ChatPanel.Request(); stub.RunTimers()
    T.eq(ns.ChatPanel.InputState(), "held", "switched on again, it is held again")
end)

-- == The typing field (chat contract 4.4; ledger 1.9aj) ==

T.test("chat field: Chromatic Horizon expands left to right and retracts right to left over 500 ms on cubic-bezier(.2, .85, .25, 1); a turn starts from the drawn scale", function()
    local ns = load()
    local F = ns.ChatField
    local ease = ns.Construct.Bezier(0.2, 0.85, 0.25, 1)
    local m = F.Machine()
    T.eq(m.k, 0, "dormant at rest")
    T.truthy(F.Turn(m, true, true))
    F.Step(m, 100)
    T.near(m.k, ease(100 / 500), 1e-9, "expands on the curve")
    T.truthy(F.Step(m, 399), "still expanding at 499 ms")
    T.falsy(F.Step(m, 1), "done at 500 ms")
    T.eq(m.k, 1)
    T.truthy(F.Turn(m, false, true))
    F.Step(m, 150)
    local k = m.k
    T.near(k, 1 - ease(150 / 500), 1e-9, "retracts on the same curve over 500 ms")
    -- Interrupted: active again from the drawn scale, the full 500 ms, never from 0 or 1.
    F.Turn(m, true, true)
    T.eq(m.k0, k, "from the drawn state")
    T.eq(m.dur, 500)
    F.Step(m, 250)
    T.near(m.k, k + (1 - k) * ease(250 / 500), 1e-9, "toward 1 from the drawn scale")
    F.Step(m, 250)
    T.eq(m.k, 1)
    -- Motion off: at once both ways.
    T.falsy(F.Turn(m, false, false))
    T.eq(m.k, 0)
    T.falsy(F.Turn(m, true, false))
    T.eq(m.k, 1)
    -- The span keeps its left edge: whole px of the full width.
    T.eq(ns.Construct.HorizonSpan(346, 0.5), 173)
    T.eq(ns.Construct.HorizonSpan(346, 0), 0)
    T.eq(ns.Construct.HorizonSpan(346, 1.2), 346)
end)

T.test("chat field: at rest nothing at all; typed in, a tinted ground in an ink edge and the line round it, run in from the left", function()
    local ns = load()
    local C = ns.Style.CHAT
    T.deq(C.field, ns.Palette.Of(ns.Style.Hex("0b0d0f")))
    T.deq(C.fieldOn, ns.Palette.Of(ns.Style.Hex("15161a")))
    local a = { edge = 3, edgeAlpha = 1, alpha = 1, line = C.fieldLineSize, lineAlpha = C.fieldLineActive }
    local function at(k, o)
        local out = {}
        for _, it in ipairs(ns.Construct.ChatField(346, 24, "field", k, setmetatable(o or {}, { __index = a }))) do out[it.key] = it end
        return out
    end
    local function box(it) return table.concat({ it.x, it.y, it.w, it.h }, ",") end
    T.isnil(next(at(0)), "at rest: the window's own backdrop")
    local h = at(0.5)
    T.eq(box(h["field:lineOn"]) .. " " .. box(h["field:lineFoot"]), "0,0,173,2 0,22,173,2", "half way: both runs over the left half")
    T.eq(h["field:lineLeft"].alpha, 1, "the left side is in")
    T.isnil(h["field:lineRight"], "the right side waits for them")
    T.eq(h["field:on"].alpha, 0.5, "the ground half in")
    T.eq(h["field:edgeTop"].alpha, 0.5, "with its edge")
    T.eq(box(h["field:edgeTop"]) .. " " .. box(h["field:edgeLeft"]), "-3,-3,352,3 -3,0,3,24", "which lies outside the box")
    T.near(at(0.02)["field:lineLeft"].alpha, 0.1, 1e-9, "the left side eases in")
    T.near(at(0.9)["field:lineRight"].alpha, 0.5, 1e-9, "and so does the right")
    local f = at(1)
    T.eq(box(f["field:lineLeft"]) .. " " .. box(f["field:lineRight"]), "0,2,2,20 344,2,2,20", "typed in: all round")
    T.isnil(at(1, { lineAlpha = 0 })["field:lineOn"])
    T.isnil(at(1, { edgeAlpha = 0 })["field:edgeTop"])
end)

T.test("chat field: unseen until typed in; the game's focus callbacks bring it in and out; focus moving between boxes keeps it active", function()
    local ns, fx = load()
    ns.API.MotionOn = function() return false end
    ns.ChatPanel.Request(); stub.RunTimers()
    local F = ns.ChatField.Frames()
    local function unseen(what)
        for key, t in pairs(F.view.jk) do T.falsy(t:IsShown() and t:GetAlpha() > 0, what .. ": " .. key) end
        T.eq(F.ghost:GetAlpha(), 0, what .. ": the tag")
    end
    unseen("before anything is typed")
    local a, b = CreateFrame("EditBox", "ChatFrame1EditBox"), CreateFrame("EditBox", "ChatFrame2EditBox")
    fx.reg:Fire(ns.ChatField.GAINED, a)
    T.truthy(F.view.jk["field:on"] and F.view.jk["field:lineOn"], "active while typing (motion off: at once)")
    fx.reg:Fire(ns.ChatField.LOST, a)
    fx.reg:Fire(ns.ChatField.GAINED, b)
    T.truthy(F.view.jk["field:on"], "focus moved: still active")
    fx.reg:Fire(ns.ChatField.LOST, b)
    unseen("when no box has focus")
    T.eq(ns.ChatField.Report().focused, 0, "no box holds focus")
    -- The field sits above the lines frame, inset 7 at the window's bottom, 36 tall for its text of 20.
    T.eq(F.holder:GetFrameStrata(), "LOW")
    T.eq(F.holder:GetFrameLevel(), fx.lines:GetFrameLevel() + 2)
    local win = ns.ChatPanel.Panel()
    local _, rel, _, x, y = F.slot:GetPoint(1)
    T.eq(rel, win.frame)
    T.eq(x, ns.Geometry.Px(win.frame, 7 + 7), "the game's box 7 inside the field art (inner padding)")
    T.eq(y, -ns.Geometry.Px(win.frame, win.h - 7 - 36), "the box's top at the field's")
    local _, _, _, x2, y2 = F.slot:GetPoint(2)
    T.eq(x2, ns.Geometry.Px(win.frame, win.w - 7 - 7), "and 7 inside at the right")
    T.eq(y2, -ns.Geometry.Px(win.frame, win.h - 7), "and as high as the field")
    -- With motion on it steps on its own frame only while it moves.
    ns.API.MotionOn = function() return true end
    fx.reg:Fire(ns.ChatField.GAINED, a)
    T.truthy(F.driver:GetScript("OnUpdate"), "stepping while it expands")
    F.driver:GetScript("OnUpdate")(F.driver, 0.05)
    for _, key in ipairs({ "on", "edgeTop" }) do
        local alpha = F.view.jk["field:" .. key]:GetAlpha()
        T.truthy(alpha > 0 and alpha < 1, key .. ": on its way in")
    end
    F.driver:GetScript("OnUpdate")(F.driver, 0.6)
    T.isnil(F.driver:GetScript("OnUpdate"), "no work once in")
    fx.reg:Fire(ns.ChatField.LOST, a)
    F.driver:GetScript("OnUpdate")(F.driver, 0.05)
    T.truthy(F.view.jk["field:on"], "it goes the way it came")
    F.driver:GetScript("OnUpdate")(F.driver, 0.6)
    unseen("closed")
    T.isnil(F.driver:GetScript("OnUpdate"), "no work at rest")
end)

-- Color c's hue in degrees, or nil for a gray.
local function hue(c)
    local r, g, b = c[1], c[2], c[3]
    local top, low = math.max(r, g, b), math.min(r, g, b)
    if top - low < 0.02 then return nil end
    local d = top - low
    return 60 * (top == r and ((g - b) / d) % 6 or top == g and (b - r) / d + 2 or (r - g) / d + 4)
end

T.test("chat field: typed in, its ground is a dark shade of the player's class in the class's own hue, and its words can be read on it, in every color preset", function()
    local ns = load()
    local S, CP = ns.Style, ns.ChatPanel

    -- The game's own colors of its classes (RAID_CLASS_COLORS), and of what is typed (ChatTypeInfo).

    local CLASSES = { WARRIOR = "c69b6d", PALADIN = "f48cba", HUNTER = "aad372", ROGUE = "fff468", PRIEST = "ffffff", DEATHKNIGHT = "c41e3a", SHAMAN = "0070dd",
        MAGE = "3fc7eb", WARLOCK = "8788ee", MONK = "00ff98", DRUID = "ff7c0a", DEMONHUNTER = "a330c9", EVOKER = "33937f" }
    local WORDS = { say = { 1, 1, 1 }, guild = { 0.25, 1, 0.25 }, officer = { 0.25, 0.75, 0.25 }, party = { 0.67, 0.67, 1 }, raid = { 1, 0.5, 0 },
        warning = { 1, 0.28, 0 }, yell = { 1, 0.25, 0.25 }, whisper = { 1, 0.5, 1 }, battlenet = { 0, 1, 0.96 }, channel = { 1, 0.75, 0.75 } }
    local st = setmetatable({}, { __index = function(_, k) return ns.Palette.Of(CP.DEFAULTS[k]) end })
    local shaman
    for _, p in ipairs(ns.Palette.Choices()) do
        ns.Palette.Preview(p[1])
        ns.Palette.Sync()
        for token, hex in pairs(CLASSES) do
            local c, what = S.Hex(hex), p[1] .. " " .. token
            S.Accent = function() return c end
            local fill = CP.FieldLook(st).typing
            local own, got = hue(c), hue(fill)
            T.eq(got == nil, own == nil, what .. ": gray only for a gray class")
            if own then
                local off = math.abs(own - got)
                T.truthy(math.min(off, 360 - off) < 2, what .. ": hue " .. got .. " for " .. own)
            end
            for name, w in pairs(WORDS) do
                local r = S.Light(w) / S.Light(fill)
                T.truthy(r >= 4, what .. " " .. name .. ": " .. r)
            end
            if token == "SHAMAN" then shaman = fill end
        end
    end
    local picked = S.Hex("1a2450")
    for i = 1, 3 do T.truthy(math.abs(shaman[i] - picked[i]) < 0.07, "a shaman's is near the one owner picked: " .. i .. " " .. shaman[i]) end
end)

T.test("chat field: a color the player gives the box is drawn as picked, and its tint waits until it is reset", function()
    local ns = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local CP = ns.ChatPanel
    local function st() return CP.Instance().store end
    T.falsy(CP.FieldOwnColor(st()))
    local shade = CP.FieldLook(st()).typing
    CP.Set("field.wash", 0)
    T.rgb(CP.FieldLook(st()).typing, ns.Palette.Of(CP.DEFAULTS["field.typing"]), "no tint: the look's ground")
    CP.Set("field.wash", 1)
    CP.Set("field.typing", { 0.1, 0.4, 0.2 })
    T.truthy(CP.FieldOwnColor(st()))
    T.rgb(CP.FieldLook(st()).typing, { 0.1, 0.4, 0.2 }, "as picked")
    CP.ResetPart("field")
    T.rgb(CP.FieldLook(st()).typing, shade, "reset: the class's shade again")
end)

-- A typing box with the channel's name at its start, as the game makes it, its label l by w units from the left.
local function named(w)
    local box = CreateFrame("EditBox", nil, UIParent)
    box:SetPoint("BOTTOMLEFT", 100, 100)
    box:SetSize(300, 24)
    box.header = box:CreateFontString()
    box.header:SetPoint("LEFT", box, "LEFT", 15, 0)
    box.header:SetSize(w, 12)
    box.header:SetTextColor(0.25, 1, 0.25)
    box:SetTextInsets(15 + w, 13, 0, 0)
    for r, x in pairs({ [box] = { 100, 400 }, [box.header] = { 115, 115 + w } }) do
        r.GetLeft, r.GetRight, r.GetTop, r.GetBottom = function() return x[1] end, function() return x[2] end, function() return 124 end, function() return 100 end
    end
    return box
end

T.test("chat field: the channel's name stands dark on a tag of its color with the words after it, and gets all of it back", function()
    local ns, fx = load()
    ns.API.MotionOn = function() return false end
    ns.ChatPanel.Request(); stub.RunTimers()
    local F, dark = ns.ChatField.Frames(), ns.Style.CHAT_TAG.text
    local box = named(40)
    F.holder.GetLeft, F.holder.GetRight, F.holder.GetTop, F.holder.GetBottom = function() return 93 end, function() return 407 end, function() return 124 end,
        function() return 100 end
    local function color() return { box.header:GetTextColor() } end
    fx.reg:Fire(ns.ChatField.GAINED, box)
    local tag = ns.ChatField.TagOf(box)
    T.eq(tag.fill:GetParent(), box, "on the letters' own frame: nothing lies between the two")
    T.truthy(tag.fill:IsShown())
    T.truthy(F.ghost:GetFrameLevel() > F.view.layer:GetFrameLevel(), "over the lit ground's frame: on one level the client puts the ground on top")
    T.rgb({ tag.fill:GetVertexColor() }, { 0.25, 1, 0.25 }, "the tag in the channel's color")
    T.rgb(color(), dark, "the name dark on it")
    T.truthy((box:GetTextInsets()) > 55, "the words moved past the tag")
    T.eq(select(2, box:GetTextInsets()), 13, "the other insets as they were")

    -- The game writes its color and room again as the channel changes.

    local was = box:GetTextInsets()
    box.header:SetTextColor(1, 0.5, 1)
    box:SetTextInsets(55, 13, 0, 0)
    F.tagger:GetScript("OnUpdate")(F.tagger, 0.01)
    T.rgb({ tag.fill:GetVertexColor() }, { 1, 0.5, 1 }, "the next channel's color")
    T.rgb(color(), dark)
    T.near(box:GetTextInsets(), was, 0.01, "the room made again")
    F.tagger:GetScript("OnUpdate")(F.tagger, 0.01)
    T.near(box:GetTextInsets(), was, 0.01, "and only once")
    fx.reg:Fire(ns.ChatField.LOST, box)
    T.rgb(color(), { 1, 0.5, 1 }, "closed: its own color")
    T.near(box:GetTextInsets(), 55, 0.01, "and its own room")
    T.falsy(tag.fill:IsShown(), "and no tag")
    T.eq(F.ghost:GetAlpha(), 0)
    T.isnil(F.tagger:GetScript("OnUpdate"), "no work at rest")

    -- A name that cannot be read keeps the game's look, and 0 opacity draws no tag.

    box.header.GetTextColor = function() return stub.Secret(1), stub.Secret(1), stub.Secret(1) end
    T.noerror(function() fx.reg:Fire(ns.ChatField.GAINED, box) end, "a secret name")
    T.near(box:GetTextInsets(), 55, 0.01, "left alone")
    fx.reg:Fire(ns.ChatField.LOST, box)
    box.header.GetTextColor = nil
    ns.ChatPanel.Set("field.tag", 0)
    fx.reg:Fire(ns.ChatField.GAINED, box)
    T.rgb(color(), { 1, 0.5, 1 }, "no tag: the game's own color")
end)

T.test("chat field: the channel's name can be read on every channel's color, with no outline or black shadow to fill it in", function()
    local ns, fx = load()
    ns.API.MotionOn = function() return false end
    ns.ChatPanel.Request(); stub.RunTimers()
    local F, S = ns.ChatField.Frames(), ns.Style
    local box = named(40)
    F.holder.GetLeft, F.holder.GetRight, F.holder.GetTop, F.holder.GetBottom = function() return 93 end, function() return 407 end, function() return 124 end,
        function() return 100 end
    box.header:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    box.header:SetShadowColor(0, 0, 0, 0.9)
    box.header:SetShadowOffset(1, -1)
    function box.header:GetShadowColor() return unpack(self.__shadowColor) end
    function box.header:GetShadowOffset() return unpack(self.__shadowOffset) end
    fx.reg:Fire(ns.ChatField.GAINED, box)
    for name, c in pairs({ say = { 1, 1, 1 }, guild = { 0.25, 1, 0.25 }, officer = { 0.25, 0.75, 0.25 }, party = { 0.67, 0.67, 1 }, raid = { 1, 0.5, 0 },
        warning = { 1, 0.28, 0 }, yell = { 1, 0.25, 0.25 }, whisper = { 1, 0.5, 1 }, battlenet = { 0, 1, 0.96 }, channel = { 1, 0.75, 0.75 },
        blue = { 0.1, 0.1, 0.8 }, brown = { 0.3, 0.15, 0 }, black = { 0, 0, 0 } }) do
        box.header:SetTextColor(unpack(c))
        F.tagger:GetScript("OnUpdate")(F.tagger, 0.01)
        T.rgb({ ns.ChatField.TagOf(box).fill:GetVertexColor() }, c, name .. ": the tag")
        local a, b = S.Light({ box.header:GetTextColor() }), S.Light(c)
        T.truthy(math.max(a, b) / math.min(a, b) >= 4.3, name .. ": letters on tag " .. math.max(a, b) / math.min(a, b))
        T.eq(select(3, box.header:GetFont()), "", name .. ": no outline")
        local _, down = box.header:GetShadowOffset()
        local r, _, _, seen = box.header:GetShadowColor()
        T.truthy(seen == 0 or down == 0 and r == box.header:GetTextColor(), name .. ": no shadow but the letters drawn again beside themselves")
        T.eq((box.header:GetFont()), ns.Media.FontFile(S.TYPE.title.font), name .. ": in the other tags' letters")
    end

    -- From a dark channel to /say, whose white the letters on the dark tag must not be taken for.
    for _, c in ipairs({ { 0.1, 0.1, 0.8 }, { 1, 1, 1 }, { 0, 0, 0 }, { 1, 1, 1 } }) do
        box.header:SetTextColor(unpack(c))
        F.tagger:GetScript("OnUpdate")(F.tagger, 0.01)
        T.rgb({ ns.ChatField.TagOf(box).fill:GetVertexColor() }, c, "the tag follows the channel")
    end
    fx.reg:Fire(ns.ChatField.LOST, box)
    T.eq(select(3, box.header:GetFont()), "OUTLINE", "closed: its outline back")
    T.eq((box.header:GetFont()), "Fonts\\FRIZQT__.TTF", "its own letters")
    T.eq(select(4, box.header:GetShadowColor()), 0.9, "and its shadow")
end)

T.test("chat field: the name is dark only while its tag is there", function()
    local ns, fx = load()
    ns.API.MotionOn = function() return true end
    ns.ChatPanel.Request(); stub.RunTimers()
    local F, dark = ns.ChatField.Frames(), ns.Style.CHAT_TAG.text
    local box = named(40)
    F.holder.GetLeft, F.holder.GetRight, F.holder.GetTop, F.holder.GetBottom = function() return 93 end, function() return 407 end, function() return 124 end,
        function() return 100 end
    local function tagged() return ns.ChatField.TagOf(box).fill:IsShown() end
    local function color() return { box.header:GetTextColor() } end

    fx.reg:Fire(ns.ChatField.GAINED, box)
    T.eq(F.m.k, 0, "the field's own light has not moved yet")
    T.truthy(tagged(), "the tag is there with the first dark letter")
    T.rgb(color(), dark)

    fx.reg:Fire(ns.ChatField.LOST, box)
    T.truthy(F.shade.fill:IsShown() and not tagged(), "closed: the tag fades in the field")
    fx.reg:Fire(ns.ChatField.GAINED, box)
    T.truthy(tagged() and not F.shade.fill:IsShown(), "opened again before it is gone")

    ns.ChatField.Conceal()
    T.falsy(tagged(), "the field hidden under the letters")
    T.rgb(color(), { 0.25, 1, 0.25 }, "they have the channel's color again")
    F.holder:Show()
    F.tagger:GetScript("OnUpdate")(F.tagger, 0.01)
    T.truthy(tagged(), "and the tag comes back with the field")
    T.rgb(color(), dark)

    local read = box.header.GetTextColor
    box.header.GetTextColor = function() return stub.Secret(1), stub.Secret(1), stub.Secret(1) end
    F.tagger:GetScript("OnUpdate")(F.tagger, 0.01)
    box.header.GetTextColor = read
    T.falsy(tagged(), "a name that turned secret loses its tag")
    T.rgb(color(), { 0.25, 1, 0.25 }, "and its dark letters")
end)

T.test("chat field: it is high enough for the text typed in it, and the text stands in its middle", function()
    local ns, fx = load()
    local P = ns.ChatPanel
    for _, size in ipairs({ 8, 14, 20, 32 }) do
        fx.settings.textSize = size
        local text, g = P.InputText(1), P.FieldGeometry(500, 300, 1)
        local _, y, _, h = ns.ChatField.SlotAt(g)

        -- Asap Condensed's letters reach 0.753 over and 0.212 under the line they stand on, in a line 0.934 up and 0.212 down.

        local line = y + h / 2 + text * (0.934 - 0.212) / 2
        local inner = ns.Style.CHAT.fieldLineSize + 1
        T.near(line - text * 0.702 / 2, g.y + g.h / 2, 0.02 * text, size .. ": its capitals in the middle")
        T.truthy(line - 0.753 * text >= g.y + inner, size .. ": the top of a d inside")
        T.truthy(line + 0.212 * text <= g.y + g.h - inner, size .. ": the foot of a j inside")
        T.eq(P.RailGeometry(P.Store(), 1).strip, g.h + 7, size .. ": the window makes room for it")
    end

    -- With no size set in Daylight UI the box keeps the game's own, whatever the lines have.

    fx.settings.textSize = 0
    local was = rawget(_G, "ChatFrame1EditBox")
    _G.ChatFrame1EditBox = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 26, "" end }
    local own = P.InputText(1)
    _G.ChatFrame1EditBox = was
    T.eq(own, math.floor(26 * ns.Layout.PxPerUnit() + 0.5), "the box's own size")
end)

-- Every point of a frame as one string.
local function points(fr)
    local out = {}
    for i = 1, fr:GetNumPoints() do
        local p, rel, rp, x, y = fr:GetPoint(i)
        out[#out + 1] = table.concat({ tostring(p), tostring(rel), tostring(rp), tostring(x), tostring(y) }, " ")
    end
    return table.concat(out, ";")
end

T.test("chat field: only the art animates; the slot, the window and the strip never move, resize or clip", function()
    local ns, fx = load()
    ns.API.MotionOn = function() return true end
    ns.ChatPanel.Request(); stub.RunTimers()
    local F, win = ns.ChatField.Frames(), ns.ChatPanel.Panel()
    T.eq(fx.input, F.slot, "Daylight UI holds the game's box on the slot")
    local function snap()
        return table.concat({ points(F.slot), points(F.holder), win.w, win.h, win.geo.strip, win.geo.bottom,
            points(win.frame), tostring(F.slot:IsShown()), tostring(F.holder:GetAlpha()) }, "|")
    end
    local rest = snap()
    local box = CreateFrame("EditBox", "ChatFrame1EditBox")
    local seen = {}
    fx.reg:Fire(ns.ChatField.GAINED, box)
    for _ = 1, 30 do
        local run = F.driver:GetScript("OnUpdate")
        if not run then break end
        run(F.driver, 1 / 60)
        ns.ChatPanel.Follow()
        T.eq(snap(), rest, "still at k " .. F.m.k)
        seen[#seen + 1] = F.view.jk["field:lineOn"] and select(4, F.view.jk["field:lineOn"]:GetPoint(2)) or 0
    end
    for i = 2, #seen do T.truthy(seen[i] >= seen[i - 1], "the line's right end moves right") end
    fx.reg:Fire(ns.ChatField.LOST, box)
    F.driver:GetScript("OnUpdate")(F.driver, 0.25)
    T.eq(snap(), rest, "still while retracting")
    F.driver:GetScript("OnUpdate")(F.driver, 1)
    T.eq(snap(), rest, "still when dormant")
    T.isnil(F.clip, "no clip frame: nothing is clipped")
    T.eq(fx.input, F.slot, "the slot is never swapped: no new placement asked of Daylight UI")
end)

-- == Settings by player intent (settings contract 7.11; ledger 1.9ad) ==

local function pageLabels(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        if row.section and row.section.heading then out[#out + 1] = "#" .. (row.section.heading:GetText() or "") end
        for _, c in ipairs(row.controls or {}) do
            if c and c.label then out[#out + 1] = T.label(c) end
        end
    end
    return out
end

T.test("chat settings: Layout, Appearance, Visibility, with Fonts and Accents in plain words", function()
    local ns = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    local names = {}
    for _, b in ipairs(T.sections(win)) do names[#names + 1] = b.text:GetText() end
    T.eq(table.concat(names, ","), "Layout,Appearance,Visibility,Messages,Filters and alerts,Message colors,Whispers,History,Speech bubbles,Second panel")
    ns.Workspace.SelectTab(2)
    local text = table.concat(pageLabels(win), "|")
    T.truthy(text:find("#Fonts", 1, true), text)
    T.truthy(text:find("#Accents", 1, true), text)
    T.truthy(text:find("#Opacity", 1, true), text)
    T.falsy(text:find("Text element", 1, true), "no element picker (ledger 1.9af)")
    T.falsy(text:find("Inherits", 1, true), "no inherited choice")
    for _, label in ipairs({ "Chat font", "Chat text size", "Chat text outline", "Chat tab text size", "Unread count font",
        "Unread count text size" }) do
        T.truthy(text:find(label, 1, true), label)
    end
    for _, word in ipairs({ "Construction", "Typography", "Architecture" }) do
        T.falsy(text:find(word, 1, true), word .. " is not a player-facing word")
    end
    ns.Workspace.SelectTab(3)
    T.truthy(table.concat(pageLabels(win), "|"):find("Chat hides", 1, true), "Daylight UI's hides under Visibility")
    ns.Workspace.Close()
end)

T.test("chat settings: tab labels take the chat font at the tab text size; the unread count its own numbers font", function()
    local ns, fx = load()
    ns.ChatPanel.Request(); stub.RunTimers()
    local cp, st = ns.ChatPanel, ns.ChatPanel.Instance().store
    local tab, unread = cp.TabText(st, 1)
    -- Daylight UI's chat font "general" is its General font: PenUltimate UI's while held.
    T.eq(tab.font, ns.Daylight.Font.Held() and ns.Media.GENERAL or ns.Media.DAYLIGHT, "the chat font")
    T.eq(tab.size, math.floor(12 * ns.Layout.PxPerUnit() + 0.5), "Daylight UI's tab text size")
    T.eq(unread.font, ns.Style.TYPE.numbers.font, "PenUltimate UI's General numbers font")
    T.eq(ns.Media.FontFile(unread.font), ns.Media.Fonts.AsapCondensed500, "Asap Condensed 500, untouched")
    T.eq(unread.size, 11, "11 px at the reference")
    fx.settings["media.font"] = "lsm:Arial"
    cp.Set("unreadFont", "Pinline450")
    tab, unread = cp.TabText(st, 1)
    T.eq(tab.font, "lsm:Arial", "an explicit chat font is Daylight UI's own key")
    T.eq(unread.font, "Pinline450", "the unread count's own font")
end)

T.test("chat: schema step 7 moves untouched construction values to the contract's defaults and keeps set ones", function()
    local ns = load()
    local old = { schema = 6, primaryV = 15, secondaryV = 22, secondaryReach = 0.192, reach = 0.4, pad = 6, w = 500, h = 200,
        matchInfo = false, tabSize = 14, textSize = 17, header = 18 }
    local ns2 = load(old)
    ns2.ChatPanel.Request(); stub.RunTimers()
    local st = ns2.ChatPanel.Instance().store
    T.isnil(rawget(st, "primaryV"), "the filled 15 follows")
    T.eq(st.primaryV, 10)
    T.eq(st.secondaryV, 22, "a set leg stays")
    T.eq(st.secondaryReach, 0.24)
    T.eq(rawget(st, "tabSize"), 14, "the copied tab size stays")
    T.eq(st.w, 500)
    T.eq(st.schema, ns2.Layout.SCHEMA)
end)

T.test("chat tabs: Chromatic Wash and the indicator share one span; the count sits on the label's line until its raise has a value", function()
    local ns, fx = load({ look = "tonal" })
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    local main = ns.ChatTabs.Strip(false)
    local tabs = main.tabs
    T.eq(tabs.o.style, "wash")
    local wash, line = tabs.view.jk.wash, tabs.top.jk.line
    T.truthy(wash and wash:IsShown() and line and line:IsShown())
    local sp = tabs.o.spans[1]
    local function span(t)
        local _, _, _, x1 = t:GetPoint(1)
        local _, _, _, x2 = t:GetPoint(2)
        return x1, x2
    end
    local wl, wr = span(wash)
    local ll, lr = span(line)
    T.near(wr - wl, ns.Geometry.Px(main.frame, sp[2] - sp[1]), 1e-6, "the wash over the active span")
    T.eq(ll, wl, "the indicator over the same span")
    T.eq(lr, wr)
    T.isnil(tabs.view.jk.active, "no flat active fill")
    T.isnil(tabs.view.jk.track, "no track")
    -- The count's span is part of the tab.
    local b2 = tabs.buttons[2]
    local _, _, _, gx, gy = b2.count:GetPoint(1)
    T.eq(gx, ns.Geometry.Px(b2, 3), "3 px after the label")
    T.eq(gy, 0, "no raise value yet (Q-018): on the label's line")
    -- Once a raise is given, "super" raises and "inline" stays on the line.
    ns.Construct.CHAT.unreadRaise = 4
    ns.ChatPanel.Set("unread", "super")
    b2 = ns.ChatTabs.Strip(false).tabs.buttons[2]
    _, _, _, _, gy = b2.count:GetPoint(1)
    T.eq(gy, ns.Geometry.Px(b2, 4), "raised")
    ns.ChatPanel.Set("unread", "inline")
    b2 = ns.ChatTabs.Strip(false).tabs.buttons[2]
    _, _, _, _, gy = b2.count:GetPoint(1)
    T.eq(gy, 0, "on the label's line")
    ns.Construct.CHAT.unreadRaise = nil
    -- Hover fills the tab under the mouse, under its label.
    b2:GetScript("OnEnter")(b2)
    local hv = ns.ChatTabs.Strip(false).tabs.view.jk.hover
    T.truthy(hv and hv:IsShown())
    b2:GetScript("OnLeave")(b2)
    T.isnil(ns.ChatTabs.Strip(false).tabs.view.jk.hover)
end)

T.test("chat tabs: a tab's tooltip shows its name and the right-click hint on enter, hides on leave, keeps the hover fill", function()
    local ns, fx = load({ look = "tonal" })
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    local was = rawget(_G, "GameTooltip")
    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner, self.lines = owner, {} end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown, self.owner = false, nil end
    rawset(_G, "GameTooltip", tip)
    local d = ns.ChatTabs.Strip(false)
    local b2 = d.tabs.buttons[2]
    b2:GetScript("OnEnter")(b2)
    T.eq(tip.lines[1], d.mine[2].name, "the tab's name")
    T.eq(tip.lines[2], rawget(_G, "CHAT_TAB_RIGHT_CLICK") or "Right-click for options", "the hint")
    T.truthy(tip.shown and tip.owner == b2, "shown at the tab")
    T.truthy(d.tabs.view.jk.hover and d.tabs.view.jk.hover:IsShown(), "the hover fill still draws")
    b2:GetScript("OnLeave")(b2)
    T.falsy(tip.shown, "hidden on leave")
    -- A dragged tab shows none.
    d.dragFrom = 2
    b2:GetScript("OnEnter")(b2)
    T.falsy(tip.shown, "none while dragging")
    d.dragFrom = nil
    rawset(_G, "GameTooltip", was)
end)

-- == Owner corrections of 2026-12-08 (chat contract 4.2, 4.4, 6.1, 7; ledger 1.9ag) ==

local function slotRect(ns, F, win)
    local u = ns.Geometry.Px(win.frame, 1)
    local _, _, _, x1, y1 = F.slot:GetPoint(1)
    local _, _, _, x2, y2 = F.slot:GetPoint(2)
    local r = function(v) return math.floor(v / u + 0.5) end
    return r(x1), r(-y1), r(x2 - x1), r(y1 - y2)
end

-- The game's channel label rule (FrameXML ChatFrameEditBox.lua:713-721, ChatFrameEditBoxBaseMixin:
-- UpdateHeader): a label wider than half the box is cut to half the box and only the ":" suffix
-- shows. The game runs it as it opens the box, just after the focus callback, and on each
-- channel change. Daylight UI's short form (Chat.ShortHeader) only repairs numbered channels.
local function labelShown(boxW, labelW) return labelW <= boxW / 2 end

-- The game's box centers its text vertically in its own height (ChatFrameEditBox.xml: the label's
-- anchor is LEFT, y 0; text insets top and bottom 0, ChatFrameEditBox.lua:727).
T.test("chat field: the game's box is as tall as the field and in its middle", function()
    local ns = load()
    for _, s in ipairs({ 1, 0.83328125, 1.5 }) do
        local g = ns.ChatPanel.FieldGeometry(500, 300, s)
        local x, y, w, h = ns.ChatField.SlotAt(g, 0, 0)
        T.eq(y, g.y, s .. ": the box's top on the field's")
        T.eq(h, g.h, s .. ": as high as the field")
        T.eq(table.concat({ x, w }, ","), table.concat({ g.x + g.pad, g.w - 2 * g.pad }, ","), s .. ": side padding kept")
    end
end)

T.test("chat: the window keeps the field's strip below the lines; the field sits in it and the window stays still", function()
    local ns, fx = load({ look = "tonal" })
    ns.API.MotionOn = function() return true end
    ns.ChatPanel.Request(); stub.RunTimers()
    local win, F = ns.ChatPanel.Panel(), ns.ChatField.Frames()
    local unit = ns.Geometry.Px(win.frame, 1)
    local g = win.geo
    local linesBottom = g.top + math.floor(180 / unit + 0.5)
    T.eq(win.h - linesBottom, g.bottom, "below the lines: the message padding and the strip")
    T.eq(g.bottom, 8 + g.strip, "window bottom = the lines' bottom less padding and strip")
    local fg = F.geo
    T.truthy(fg.y >= linesBottom, "the field starts below the lines: no overlap with Daylight UI's area")
    T.eq(fg.y, linesBottom + 8, "the message padding above the field")
    T.eq(fg.y + fg.h + 7, win.h, "the field 7 above the window's bottom, inside the strip")
    local box = CreateFrame("EditBox", "ChatFrame1EditBox")
    local function frame() return table.concat({ win.w, win.h, select(4, win.frame:GetPoint(1)), select(5, win.frame:GetPoint(1)) }, ",") end
    local rest = frame()
    fx.reg:Fire(ns.ChatField.GAINED, box)
    F.driver:GetScript("OnUpdate")(F.driver, 0.1)
    ns.ChatPanel.Follow()
    T.eq(frame(), rest, "still while opening")
    F.driver:GetScript("OnUpdate")(F.driver, 1)
    T.eq(frame(), rest, "still when open")
    local x, y, w, h = slotRect(ns, F, win)
    T.truthy(y >= linesBottom and y + h <= win.h - 7 and x >= 0 and w > 0, "the typing box inside the strip")
    fx.reg:Fire(ns.ChatField.LOST, box)
    F.driver:GetScript("OnUpdate")(F.driver, 1)
    ns.ChatPanel.Follow()
    T.eq(frame(), rest, "still when closed")
end)

T.test("chat: no field (Daylight UI keeps its typing box) means no strip", function()
    local ns, fx = load({ look = "tonal" })
    fx.noInput = true
    ns.ChatPanel.Request(); stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    T.falsy(ns.ChatPanel.FieldOn())
    T.eq(win.geo.strip, 0)
    T.eq(win.geo.bottom, 8, "the window frames the lines alone")
end)

T.test("chat settings: the retired field motion controls are gone; their stored keys stay, unread", function()
    local ns = load({ schema = 8, fieldMotion = "rise", fieldOpen = 600, fieldClose = 150 })
    ns.ChatPanel.Request(); stub.RunTimers()
    local st = ns.ChatPanel.Instance().store
    T.eq(table.concat({ rawget(st, "fieldMotion"), rawget(st, "fieldOpen"), rawget(st, "fieldClose") }, ","), "rise,600,150")
    T.isnil(ns.ChatPanel.DEFAULTS.fieldOpen)
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(3)
    local text = table.concat(pageLabels(win), "|")
    for _, label in ipairs({ "Typing field", "Opens with", "Open time", "Close time" }) do
        T.falsy(text:find(label, 1, true), label .. " is gone (ledger 1.9aj)")
    end
    ns.Workspace.SelectTab(1)
    text = table.concat(pageLabels(win), "|")
    for _, label in ipairs({ "#Header", "Tab row height", "Padding", "#Spacing", "Side padding", "Tab spacing" }) do
        T.truthy(text:find(label, 1, true), label)
    end
    ns.Workspace.SelectTab(2)
    text = table.concat(pageLabels(win), "|")
    T.truthy(text:find("Primary corner weight", 1, true) and text:find("Secondary corner weight", 1, true), text)
    ns.Workspace.Close()
end)

T.test("chat: the tab row height is configured and grows for its label; side padding and corner weights are settings", function()
    local ns, fx = load({ look = "tonal" })
    ns.ChatPanel.Request(); stub.RunTimers()
    local win = ns.ChatPanel.Panel()
    ns.ChatPanel.Set("tabRow", 30)
    T.eq(win.geo.tabRow, 30)
    T.eq(win.geo.header, 6 + 30 + 6)
    fx.settings.tabSize = 33
    ns.ChatPanel.Layout()
    T.eq(win.geo.tabRow, math.floor(33 * ns.Layout.PxPerUnit() + 0.5) + 2, "effective = max(configured, required)")
    fx.settings.tabSize = 12
    ns.ChatPanel.Layout()
    T.eq(win.geo.tabRow, 30, "back to the configured row")
    T.eq(ns.ChatPanel.Instance().store.tabRow, 30, "never rewritten")
    ns.ChatPanel.Set("padX", 10)
    T.eq(win.geo.left, 10)
    ns.ChatPanel.Set("cornerWeight2", 3)
    local g = ns.ChatPanel.Geometry(ns.ChatPanel.Instance().store, 1)
    T.eq(g.primaryW, 2)
    T.eq(g.secondaryW, 3)
    local _, art = ns.Construct.ChatWindow(360, 210, g, {})
    local by = {}
    for _, it in ipairs(art) do by[it.key] = it end
    T.eq(by["chat:sRun"].h, 3, "the secondary run is 3 px")
    T.eq(by["chat:sLeg"].w, 3)
    T.eq(by["chat:pRun"].h, 2, "the primary keeps 2/2's 2 px")
end)

T.test("chat tabs: at a narrow width the tabs fit before Daylight UI's icons and no label runs into the next", function()
    local ns, fx = load({ look = "tonal" })
    withTabs(ns, fx)
    fx.tabs = { { name = "General", picked = true, unread = 0 }, { name = "Guild and officers", unread = 7 },
                { name = "Trade services", unread = 0 } }
    fx.panel:SetAllPoints(fx.holder)
    ns.ChatPanel.Request(); stub.RunTimers()
    local d = ns.ChatTabs.Strip(false)
    local wide = d.spans[#d.spans][2]
    -- Daylight UI's icons take the row's right end: its strip stops 120 px from the window's
    -- left. The harness places nothing, so the two rects are given here.
    local win = ns.ChatPanel.Panel()
    local u = ns.Geometry.Px(win.frame, 1)
    local function rect(f, l, r) f.GetLeft, f.GetRight = function() return l * u end, function() return r * u end
        f.GetTop, f.GetBottom = function() return 300 * u end, function() return 0 end end
    rect(win.frame, 0, win.w)
    rect(fx.strip, 0, 120)
    ns.ChatPanel.Layout()
    d = ns.ChatTabs.Strip(false)
    local bandW = 120 - win.geo.left
    local plus = ns.Layout.Px(ns.ChatTabs.PLUS, 1)
    T.truthy(d.spans[#d.spans][2] < wide, "shrunk together")
    T.truthy(d.spans[#d.spans][2] <= bandW - plus, "the last tab and the + end where Daylight UI's strip ends (its icons after it)")
    local pad = ns.Layout.Px(ns.ChatPanel.Instance().store.tabPad, 1)
    for k, b in ipairs(d.tabs.buttons) do
        local sp = d.spans[k]
        local room = sp[2] - sp[1] - 2 * pad
        if b.count and b.count:IsShown() then room = room - 3 - math.floor(b.count:GetStringWidth() / ns.Geometry.Px(b, 1) + 0.5) end
        local w = b.text:GetWidth()
        local natural = math.floor(b.text:GetStringWidth() / ns.Geometry.Px(b, 1) + 0.5)
        T.truthy(natural <= room or (w > 0 and math.floor(w / ns.Geometry.Px(b, 1) + 0.5) <= math.max(1, room)),
            "label " .. k .. " held inside its span")
    end
    -- Wide again: labels measure at their natural width once more.
    rect(fx.strip, 0, 1000)
    ns.ChatPanel.Layout()
    d = ns.ChatTabs.Strip(false)
    T.eq(d.spans[#d.spans][2], wide, "the natural spans return")
end)

-- == The rail's tabs on the fake ==

-- Where each rail tab's label and unread count are drawn, px from the tab's left: the label
-- anchored on its button, the count after it. Problems for any that leave their span or come
-- inside pad of its ends, or "" when all hold.
local function railBounds(ns, d, pad)
    local bad = {}
    for k, b in ipairs(d.tabs.buttons) do
        local u = ns.Geometry.Px(b, 1)
        local function px(v) return math.floor(v / u + 0.5) end
        local function width(fs) return fs:GetWidth() > 0 and px(fs:GetWidth()) or px(fs:GetStringWidth()) end
        local sp = d.spans[k]
        local w = sp[2] - sp[1]
        local _, rel, _, x = b.text:GetPoint(1)
        local left = px(x or 0)
        local right = left + width(b.text)
        if b.count and b.count:IsShown() then
            local _, crel, _, gx = b.count:GetPoint(1)
            if crel ~= b.text then bad[#bad + 1] = k .. ": the count is not after the label" end
            right = right + px(gx) + width(b.count)
        end
        if rel ~= b or left < pad or right > w - pad then
            bad[#bad + 1] = ("%d: label and count %d-%d in a %d px span, pad %d"):format(k, left, right, w, pad)
        end
    end
    return table.concat(bad, "; ")
end

-- The window's and Daylight UI's strip's screen rects, which the harness does not lay out: the
-- strip ends right px from the window's left.
local function stripEnds(ns, fx, right)
    local win = ns.ChatPanel.Panel()
    local u = ns.Geometry.Px(win.frame, 1)
    local function rect(f, l, r) f.GetLeft, f.GetRight = function() return l * u end, function() return r * u end
        f.GetTop, f.GetBottom = function() return 300 * u end, function() return 0 end end
    rect(win.frame, 0, win.w)
    rect(fx.strip, 0, right)
    ns.ChatPanel.Layout()
end

T.test("chat rail tabs: in a narrow span the label and its unread count stay inside the tab, centered together", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs = { { name = "General", picked = true, unread = 0 }, { name = "Guild and officers", unread = 150 },
                { name = "Trade services", unread = 3 }, { name = "Loot", side = true, unread = 0 } }
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.ChatPanel.Set("unreadSize", 24)
    stripEnds(ns, fx, 202)
    local d = ns.ChatTabs.Strip(false)
    T.eq(d.tabs.o.style, "rail")
    T.eq(d.spans[3][2], 202 - ns.ChatTabs.PLUS, "three equal spans before the +")
    T.eq(stub.Text(d.tabs.buttons[2].count), "99+")
    local pad = math.floor(ns.ChatPanel.Panel().values.underline.inset + 0.5)
    T.eq(railBounds(ns, d, pad), "", "every label and count inside its tab")
    T.truthy(d.tabs.buttons[2].text:GetWidth() > 0, "the long label gives way")
    T.isnil(d.tabs.buttons[1].count and d.tabs.buttons[1].count:IsShown() and true or nil, "no count on General")
    local b1 = d.tabs.buttons[1]
    local u = ns.Geometry.Px(b1, 1)
    local lw = math.floor((b1.text:GetWidth() > 0 and b1.text:GetWidth() or b1.text:GetStringWidth()) / u + 0.5)
    local left = math.floor(select(4, b1.text:GetPoint(1)) / u + 0.5)
    local w = d.spans[1][2] - d.spans[1][1]
    T.truthy(math.abs(left - (w - lw - left)) <= 1, "a label alone sits centered: " .. left .. " of " .. w)
end)

T.test("chat rail tabs: an unread change mid-move leaves the underline where it is drawn; a retarget starts there", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs[3].side, fx.tabs[3].picked = nil, nil
    ns.API.MotionOn = function() return true end
    ns.API.SelectChatTab = function(i)
        for _, t in ipairs(fx.tabs) do t.picked = nil end
        fx.tabs[i].picked = true
        return true
    end
    ns.ChatPanel.Request(); stub.RunTimers()
    local d = ns.ChatTabs.Strip(false)
    local s = d.tabs
    T.eq(s.o.style, "rail")
    local b1, b3 = s.buttons[1], s.buttons[3]
    b3:GetScript("OnClick")(b3, "LeftButton")
    local tick = s.driver:GetScript("OnUpdate")
    tick(s.driver, 0.2)
    local mid = s.line[1] .. "-" .. s.line[2]
    T.truthy(mid ~= d.spans[3][1] .. "-" .. d.spans[3][2], "under way: " .. mid)
    fx.tabs[2].unread = 9
    ns.ChatTabs.Refresh()
    T.eq(ns.ChatTabs.Strip(false).tabs, s, "a label change, not a rebuild")
    T.eq(stub.Text(s.buttons[2].count), "9")
    T.eq(s.line[1] .. "-" .. s.line[2], mid, "the underline stays on its drawn span")
    T.eq(s.driver:GetScript("OnUpdate"), tick, "the move runs on")
    b1:GetScript("OnClick")(b1, "LeftButton")
    T.eq(s.line[1] .. "-" .. s.line[2], mid, "a retarget starts from the drawn span")
    s.driver:GetScript("OnUpdate")(s.driver, 0.5)
    T.eq(s.line[1] .. "-" .. s.line[2], d.spans[1][1] .. "-" .. d.spans[1][2], "and lands on the new tab")
    T.isnil(s.driver:GetScript("OnUpdate"))
end)

T.test("chat rail tabs: a profile from before the rail keeps its tab spacing and opacities on the header band only", function()
    local ns, fx = load({ tabPad = 32, overall = 0.5, background = 0.3, support = 0.4, architecture = 0.6 })
    withTabs(ns, fx)
    ns.ChatPanel.Request(); stub.RunTimers()
    stripEnds(ns, fx, 202)
    local win = ns.ChatPanel.Panel()
    local d = ns.ChatTabs.Strip(false)
    T.eq(d.tabs.o.style, "rail", "the curated look")
    T.isnil(win.geo.tabPad, "the rail has no tab spacing of its own to read")
    local pad = math.floor(win.values.underline.inset + 0.5)
    T.eq(railBounds(ns, d, pad), "")
    for k, b in ipairs(d.tabs.buttons) do
        T.eq(b.text:GetWidth(), 0, "label " .. k .. " at its natural width in a " .. (d.spans[k][2] - d.spans[k][1]) .. " px span")
    end
    T.eq(win.values.body.alpha .. "/" .. win.values.rail.alpha, ns.Style.WINDOW_RAIL.body.alpha .. "/" .. ns.Style.WINDOW_RAIL.rail.alpha,
        "the rail's own opacities")
    local st = ns.ChatPanel.Instance().store
    T.eq(table.concat({ rawget(st, "tabPad"), rawget(st, "overall"), rawget(st, "background") }, ","), "32,0.5,0.3",
        "the header band's values kept, untouched")
    ns.Workspace.Open("chat")
    local ws = ns.Workspace.Window()
    ns.Workspace.SelectTab(1)
    local spacing
    for _, row in ipairs(ws.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == "Tab spacing" then spacing = c end
        end
    end
    T.truthy(spacing and spacing.o.disabled and spacing.o.disabled(), "Tab spacing waits for the header band")
    ns.ChatPanel.Set("look", "tonal")
    T.falsy(spacing.o.disabled(), "and is live on it")
    T.eq(ns.ChatTabs.Strip(false).tabs.o.labelPad, 32, "where it spaces the tabs")
    ns.Workspace.Close()
end)

T.test("chat rail tabs: a live resize and a scale change of the lines lay the tabs out again inside their spans", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs[2].unread = 120
    ns.ChatPanel.Request(); stub.RunTimers()

    -- The header icons drawn at size 0 leave the tabs the whole rail (test_chat_icons.lua).

    ns.ChatPanel.Set("icons.size", 0)
    local win = ns.ChatPanel.Panel()
    local plus = ns.Layout.Px(ns.ChatTabs.PLUS, 1)
    local d = ns.ChatTabs.Strip(false)
    T.eq(d.spans[#d.spans][2], win.w - plus, "the spans fill the rail before the +")
    local w0 = win.w
    fx.lines:SetSize(160, 180)
    ns.ChatPanel.Follow()
    d = ns.ChatTabs.Strip(false)
    T.truthy(win.w < w0, "the window follows the lines: " .. w0 .. " -> " .. win.w)
    T.eq(d.spans[#d.spans][2], win.w - plus, "the spans follow the window")
    local pad = math.floor(win.values.underline.inset + 0.5)
    T.eq(railBounds(ns, d, pad), "", "after the resize")
    fx.holder:SetScale(1.5)
    ns.ChatPanel.Follow()
    d = ns.ChatTabs.Strip(false)
    local s = ns.Layout.Scale(win.frame)
    T.eq(d.spans[#d.spans][2], win.w - ns.Layout.Px(ns.ChatTabs.PLUS, s), "the spans at the new scale")
    T.eq(d.thick, win.geo.tab, "the rail's height at the new scale")
    T.eq(railBounds(ns, d, math.floor(win.values.underline.inset * (win.scale or 1) + 0.5)), "", "after the scale change")
end)

T.test("chat rail tabs: switching looks during a tab drag releases the drag whole", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs[3].side = nil
    ns.ChatPanel.Request(); stub.RunTimers()
    local d = ns.ChatTabs.Strip(false)
    local b1, b3 = d.tabs.buttons[1], d.tabs.buttons[3]
    b1:GetScript("OnDragStart")(b1)
    b3.IsMouseOver = function() return true end
    d.frame:GetScript("OnUpdate")(d.frame, 0)
    T.truthy(d.marks.jk.drop and d.marks.jk.drop:IsShown(), "the landing mark")
    ns.ChatPanel.Set("look", "tonal")
    local now = ns.ChatTabs.Strip(false)
    T.truthy(now ~= d and now.tabs.o.style == "wash", "the header band's tabs")
    T.isnil(d.frame:GetScript("OnUpdate"), "the old strip's per-frame watch ends")
    T.eq(b1:GetAlpha(), 1, "the dragged tab is no longer dimmed")
    T.isnil(d.dragFrom)
    T.falsy(d.marks.jk.drop:IsShown(), "no landing mark")
    fx.acts = {}
    b1:GetScript("OnDragStop")(b1)
    T.eq(table.concat(fx.acts, " "), "", "the stop that comes after moves nothing")
    T.isnil(now.dragFrom)
    T.isnil(now.frame:GetScript("OnUpdate"), "nothing carried to the new tabs")
end)

T.test("chat: the window frames the paint's area, so it stays still while Daylight UI lifts the lines; the field never moves them", function()
    local ns, fx = load()
    ns.API.MotionOn = function() return false end
    fx.area = CreateFrame("Frame", nil, fx.holder)
    fx.area:SetSize(400, 180)
    fx.area:SetPoint("BOTTOMLEFT", fx.holder, "BOTTOMLEFT", 10, 10)
    ns.ChatPanel.Request(); stub.RunTimers()
    fx.paint.fn(nil, { area = fx.area, panel = CreateFrame("Frame") })
    ns.ChatPanel.Layout()
    local win = ns.ChatPanel.Panel()
    local w0, h0 = win.w, win.h
    local _, rel = win.frame:GetPoint(1)
    T.eq(rel, fx.area, "placed by the lines' spot")
    T.eq(fx.settings.boxInputAt, "below", "the input position is held Under the panel")
    -- Opening the field moves neither the lines nor the window (overlay; contraction has no public route).
    local p0 = { fx.lines:GetPoint(1) }
    fx.reg:Fire(ns.ChatField.GAINED, CreateFrame("EditBox", "ChatFrame1EditBox"))
    ns.ChatPanel.Follow()
    local p1 = { fx.lines:GetPoint(1) }
    T.eq(table.concat({ tostring(p1[2]), p1[4], p1[5] }, ","), table.concat({ tostring(p0[2]), p0[4], p0[5] }, ","), "lines untouched")
    T.eq(win.w, w0)
    T.eq(win.h, h0)
    T.eq(fx.settings.boxInputAt, "below", "the hold is unchanged")
    -- The fallback: Daylight UI's own footer lifts the lines 36 units; the window holds its size.
    fx.lines:SetHeight(180 - 36)
    ns.ChatPanel.Follow()
    T.eq(win.w, w0)
    T.eq(win.h, h0, "stable outer geometry while the lines rise")
end)

-- == On Daylight UI's real chat ==

-- PenUltimate UI's chat on Daylight UI's own chat module (no fakes), with one game window and its
-- typing box, so Daylight UI dresses the box and its input shell.
local function realChat()
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, login = false, before = function()
        _G.CHAT_FRAMES = { "ChatFrame1" }
        local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
        cf.editBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
        _G.DEFAULT_CHAT_FRAME = cf
    end })
    DUI:Set("PenUltimateUI", "chat.enabled", true)
    stub.FireEvent("PLAYER_LOGIN")
    stub.RunTimers()

    -- The harness lays nothing out: the lines get the size the game would give them, so the
    -- rail has room for its tabs and header icons.

    local lines, inst = ns.Daylight.Chat.Lines(), ns.ChatPanel.Instance()
    for _, f in ipairs({ lines, inst and inst.area }) do f:SetSize(400, 180) end
    ns.ChatPanel.Layout()
    stub.RunTimers()
    return ns, DUI, stub.chatModule
end

-- Every art piece the public "chat" paint names that PenUltimate UI hides or clears: 0 when it draws
-- nothing (shell hidden, or alpha times vertex alpha 0).
local function clearedAlphas(ns)
    local parts = ns.API.Parts(ns.Daylight.Chat.Holder())
    local out = { panel = parts.panel:IsShown() and 1 or 0, rule = parts.rule:GetAlpha(),
        boxTopLine = parts.boxTopLine:GetAlpha() * select(4, parts.boxTopLine:GetVertexColor()) }
    for i, shell in ipairs(parts.inputs) do out["input" .. i] = shell:GetAlpha() end
    return out, parts
end

local function allZero(t)
    for k, a in pairs(t) do if a ~= 0 then return false, k end end
    return true
end

T.test("chat on Daylight UI: the paint claim hides its shell and clears its rule, top line and input shells", function()
    local ns, DUI, CH = realChat()
    T.truthy(ns.ChatPanel.Instance() and ns.ChatPanel.FieldOn(), "PenUltimate UI's chat and field are on")
    local a, parts = clearedAlphas(ns)
    T.truthy(#parts.inputs >= 1, "the typing box's shell is a part")
    T.eq(DUI:Get("Chat", "topLine"), true, "the player's accent top line setting is not held")
    T.truthy(allZero(a))
    -- The shell holds the border, the shadow and the background: none is drawn outside it.
    local shell = parts.panel
    T.eq(shell:GetParent(), CH.Chat.Panel(), "the shell is the corner panel's")

    -- Daylight UI repaints on its own settings and style changes; the pieces stay clear. A write
    -- to the held "Chat background" ends the hold and stands the chat down whole
    -- (test_chat_art_round2.lua), so it is not among them.
    for _, set in ipairs({ { "Chat", "topLine", true }, { "Chat", "outline", true },
        { "general", "borderPx", 4 }, { "general", "shadowAlpha", 0.45 } }) do
        DUI:Set(set[1], set[2], set[3])
        stub.RunTimers()
        local ok, which = allZero((clearedAlphas(ns)))
        T.truthy(ok, set[1] .. "." .. set[2] .. ": " .. tostring(which))
    end
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    T.truthy(allZero((clearedAlphas(ns))), "after a style change")

    -- Off gives every piece back: the shell shown, each alpha 1, the top line Daylight UI's accent.
    DUI:Set("PenUltimateUI", "chat.enabled", false)
    ns.ChatPanel.Request(); stub.RunTimers()
    local back = clearedAlphas(ns)
    T.eq(back.boxTopLine, 0.9, "the top line's accent back (Box.lua 1529)")
    back.boxTopLine = nil
    for k, v in pairs(back) do T.eq(v, 1, k .. " given back") end
end)

-- The tab menu offered on PenUltimate UI's tab: picks the size and outline items.
local function tabMenu(ns)
    local menu
    local open = ns.Controls.Menu
    ns.Controls.Menu = function(_, o) menu = o; return {} end
    local b = ns.ChatTabs.Strip(false).tabs.buttons[1]
    b:GetScript("OnClick")(b, "RightButton")
    local first = menu
    first.set("size")
    ns.Controls.Menu = open
    return first, menu
end

T.test("chat on Daylight UI: the tab menu's text size and outline write Daylight UI's own settings, and the chat redraws", function()
    local ns, DUI, CH = realChat()
    local Box = CH.Box
    T.truthy(ns.ChatTabs.Strip(false), "PenUltimate UI draws the tabs")
    local writes = {}
    local set = DUI.Set
    DUI.Set = function(self, scope, path, v, ...)
        if scope == "Chat" then writes[#writes + 1] = path .. "=" .. tostring(v) end
        return set(self, scope, path, v, ...)
    end
    local main, size = tabMenu(ns)
    local label
    for _, c in ipairs(main.choices()) do if c[1] == "size" then label = c[2] end end
    T.truthy(label and label:find("14", 1, true), "the menu shows the size Daylight UI draws: " .. tostring(label))
    T.eq(size.get(), 14)
    size.set(18)
    T.eq(writes[#writes], "textSize=18", "Daylight UI's own path, through the setter its row and menu use")
    T.eq(DUI:Get("Chat", "textSize"), 18)
    T.eq(select(2, Box.main.frame:GetFont()), 18, "Daylight UI's lines redraw at once")
    T.eq(ns.ChatPanel.TextSize(), 18, "PenUltimate UI reads it back")
    local _, size2 = tabMenu(ns)
    T.eq(size2.get(), 18, "the menu shows it next time")
    size2.set("outline")
    T.eq(writes[#writes], "outline=true")
    T.eq(select(3, Box.main.frame:GetFont()), "OUTLINE", "the outline draws")
    DUI.Set = set
    T.isnil(rawget(ns.ChatPanel.Instance().store, "textSize"), "no copy")
    T.isnil(rawget(ns.ChatPanel.Instance().store, "outline"), "no copy")
end)

-- The chat page's control labeled label, on its Appearance tab.
local function appearance(ns, label)
    ns.Workspace.Open("chat")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == label then return c end
        end
    end
end

T.test("chat on Daylight UI: the Settings page's font, text size, outline and tab size write Daylight UI's paths and the chat redraws", function()
    local ns, DUI, CH = realChat()
    local Box = CH.Box
    local writes = {}
    local set = DUI.Set
    DUI.Set = function(self, scope, path, v, ...)
        if scope == "Chat" then writes[#writes + 1] = path .. "=" .. tostring(v) end
        return set(self, scope, path, v, ...)
    end

    local font = appearance(ns, "Chat font")
    T.truthy(font and not font.o.disabled(), "Chat font is offered")
    local pick
    for _, c in ipairs(font.o.choices()) do if c[1] ~= "general" then pick = c[1] break end end
    ns.Controls.Set(font, pick)
    T.eq(writes[#writes], "media.font=" .. pick)
    T.eq(Box.main.frame:GetFont(), DUI.Style.FontFileOf(pick), "the lines draw in it")
    T.eq(ns.ChatPanel.Font(), pick, "PenUltimate UI's tab labels follow it")

    local size = appearance(ns, "Chat text size")
    ns.Controls.Set(size, 19)
    T.eq(writes[#writes], "textSize=19")
    T.eq(select(2, Box.main.frame:GetFont()), 19)

    local outline = appearance(ns, "Chat text outline")
    ns.Controls.Set(outline, true)
    T.eq(writes[#writes], "outline=true")
    T.eq(select(3, Box.main.frame:GetFont()), "OUTLINE")

    local key = ns.ChatTabs.Strip(false).key
    local tab = appearance(ns, "Chat tab text size")
    ns.Controls.Set(tab, 16)
    T.eq(writes[#writes], "tabSize=16")
    stub.RunTimers()
    T.truthy(ns.ChatTabs.Strip(false).key ~= key, "PenUltimate UI's tabs redraw at the new size")
    DUI.Set = set
    ns.Workspace.Close()
end)

-- == The unread count's color and opacity (D22) ==

local CLASS, OWN = { 0.25, 0.78, 0.92 }, { 0, 1, 0 }

-- The corner panel's count on Guild and the second panel's on Loot, in the class color, which is
-- Daylight UI's accent too while PenUltimate UI is on (D30).
local function counted(look)
    local ns, fx = load({ look = look })
    withTabs(ns, fx)
    fx.tabs[3].unread = 4
    rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
    ns.API.ClassColor = function() return CLASS[1], CLASS[2], CLASS[3] end
    ns.ChatPanel.Request(); stub.RunTimers()
    return ns, fx
end

local function inked(fs, c, a, what)
    local r, g, b, alpha = fs:GetTextColor()
    T.rgb({ r, g, b }, c, what)
    T.near(alpha or 1, a, 1e-9, what .. " opacity")
end

-- The class color as the counts wear it: light enough to read on the header.
local function lit(ns) return ns.Style.Readable(CLASS, ns.Style.HeaderGrounds(ns.Style.COMIC.panel)) end

local function counts(ns)
    return ns.ChatTabs.Strip(false).tabs.buttons[2], ns.ChatTabs.Strip(true).tabs.buttons[1]
end

for _, look in ipairs({ "rail", "tonal" }) do
    T.test("unread color (" .. look .. "): both panels' counts take the class color by default, and each choice live", function()
        local ns = counted(look)
        local main, side = counts(ns)
        T.eq(stub.Text(side.text), "Loot", "the second panel's count is its own string")
        T.eq(stub.Text(side.count), "4")
        inked(main.count, lit(ns), 1, "the class color by default")
        inked(side.count, lit(ns), 1, "on the second panel too")
        ns.ChatPanel.Set("unreadSource", "accent")
        inked(main.count, lit(ns), 1, "Daylight UI's accent")
        inked(side.count, lit(ns), 1, "Daylight UI's accent")
        ns.ChatPanel.Set("unreadColor", OWN)
        ns.ChatPanel.Set("unreadSource", "custom")
        ns.ChatPanel.Set("unreadAlpha", 0.4)
        main, side = counts(ns)
        inked(main.count, OWN, 0.4, "custom")
        inked(side.count, OWN, 0.4, "custom")
        ns.ChatPanel.ResetPart("text")
        main, side = counts(ns)
        inked(main.count, lit(ns), 1, "reset")
        inked(side.count, lit(ns), 1, "reset")
    end)
end

T.test("unread color: a narrow tab's tooltip names the count in the count's color", function()
    local ns = counted()
    local was = rawget(_G, "GameTooltip")
    local lines, owner = {}, nil
    rawset(_G, "GameTooltip", { SetOwner = function(_, f) owner = f; lines = {} end, SetText = function() end,
        AddLine = function(_, text, r, g, b) lines[#lines + 1] = { text, r, g, b } end, Show = function() end,
        Hide = function() end, GetOwner = function() return owner end })
    ns.ChatPanel.Set("unreadColor", OWN)
    ns.ChatPanel.Set("unreadSource", "custom")
    local b = ns.ChatTabs.Strip(false).tabs.buttons[2]
    b.unreadHidden = true
    b:GetScript("OnEnter")(b)
    T.eq(lines[1][1], "2 unread")
    T.rgb({ lines[1][2], lines[1][3], lines[1][4] }, OWN)
    b:GetScript("OnLeave")(b)
    rawset(_G, "GameTooltip", was)
end)

T.test("unread color: the mark where a dragged tab lands is in the class color", function()
    local ns = counted()
    local d = ns.ChatTabs.Strip(false)
    local b1, b2 = d.tabs.buttons[1], d.tabs.buttons[2]
    b1:GetScript("OnDragStart")(b1)
    b2.IsMouseOver = function() return true end
    d.frame:GetScript("OnUpdate")(d.frame, 0)
    local r, g, b = d.marks.jk.drop:GetVertexColor()
    T.rgb({ r, g, b }, CLASS)
    b1:GetScript("OnDragStop")(b1)
end)

T.test("a preset without title bars takes the chat's off at once, so its counts stand on the ground they are lightened for", function()
    local ns = counted("rail")
    local function strip() return ns.ChatPanel.Shown().rail.titleStrip end
    T.truthy(strip():IsShown(), "full color has one")
    for _, step in ipairs({ { "night", false }, { "full", true }, { "dark", false }, { "headers", true } }) do
        local id, on = unpack(step)
        ns.Palette.Choose(id)
        stub.RunTimers()
        T.eq(ns.Style.TitleBar and true or false, on, id)
        T.eq(strip():IsShown(), on, id .. ": the chat's title bar")
    end
end)

T.test("unread color: the page's three rows write their keys, and both looks' previews draw a count as set", function()
    local ns = counted()
    ns.Workspace.Open("chat")
    ns.Workspace.SelectTab(2)
    local c = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, x in ipairs(row.controls or {}) do if x and x.label then c[T.label(x)] = x end end
    end
    for _, l in ipairs({ "Unread count color", "Custom unread color", "Unread count opacity" }) do T.truthy(c[l], l) end
    local color, custom, opacity = c["Unread count color"], c["Custom unread color"], c["Unread count opacity"]
    T.eq(color.o.get(), "class")
    T.truthy(custom.o.disabled(), "waits for Custom color")
    for _, look in ipairs({ "rail", "tonal" }) do
        ns.ChatPanel.ResetPart("text")
        ns.ChatPanel.Set("look", look)
        ns.Workspace.Refresh()
        local function sample()
            local sp = ns.WorkspaceChat.Specimen()
            local tabs = look == "rail" and sp.rail.tabs or sp.tabs
            return tabs.buttons[2].count
        end
        T.eq(stub.Text(sample()), "2", look .. " preview's count is the live one")
        T.truthy(sample():IsShown(), look .. " preview draws it")
        inked(sample(), lit(ns), 1, look .. " preview")
        color.o.set("custom")
        T.falsy(custom.o.disabled())
        custom.o.set(OWN)
        opacity.o.set(30)
        inked(sample(), OWN, 0.3, look .. " preview follows")
        inked((counts(ns)).count, OWN, 0.3, look .. " live follows")
        local before = select(2, sample():GetFont())
        ns.ChatPanel.Set("unreadSize", 20)
        ns.Workspace.Refresh()
        T.truthy(select(2, sample():GetFont()) > before, look .. " preview follows the size")
        local st = ns.ChatPanel.Instance().store
        T.eq(st.unreadSource .. " " .. st.unreadAlpha, "custom 0.3")
    end
    ns.Workspace.Close()
end)

-- == The preview's tabs against the live tabs (D17) ==

-- What each corner tab draws, live or in the preview: its name, label, cut and count, and its
-- share of the window's width.
local function fitted(tabs, wide)
    local out, widths = {}, {}
    for i, b in ipairs(tabs.buttons) do
        out[i] = table.concat({ stub.Text(b.text), b.text:IsShown() and "label" or "-",
            b.text:GetWidth() > 0 and "cut" or "-", b.count and b.count:IsShown() and stub.Text(b.count) or "-" }, " ")
        widths[i] = b:GetWidth() / wide
    end
    return out, widths
end

for _, look in ipairs({ "rail", "tonal" }) do
    T.test("unread preview (" .. look .. "): its tabs fit, cut and hide as the live ones at every room", function()
        local ns, fx = load({ look = look })
        withTabs(ns, fx)
        fx.tabs[4] = { name = "Trade", unread = 0 }
        fx.tabs[5] = { name = "Looking For Group", unread = 0 }
        ns.ChatPanel.Request(); stub.RunTimers()
        ns.Workspace.Open("chat")
        ns.Workspace.SelectTab(2)
        local seen = {}
        for _, room in ipairs({ 420, 330, 270, 230, 190, 150 }) do
            fx.lines:SetSize(room, 180)
            fx.strip:SetSize(room, 20)
            ns.ChatPanel.Redraw(); stub.RunTimers()
            ns.Workspace.Refresh()
            local live, sp = ns.ChatTabs.Strip(false), ns.WorkspaceChat.Specimen()
            local preview = look == "rail" and sp.rail.tabs or sp.tabs
            local want, ww = fitted(live.tabs, ns.ChatPanel.Panel().w)
            local got, gw = fitted(preview, sp.w)
            T.eq(table.concat(got, ", "), table.concat(want, ", "), "strip " .. room)
            for i = 1, #ww do
                T.near(gw[i], ww[i] * ns.Geometry.Px(preview.buttons[1], 1) / ns.Geometry.Px(live.tabs.buttons[1], 1),
                    3 / sp.w, "strip " .. room .. " tab " .. i .. ": its share of the window")
            end
            for _, line in ipairs(want) do
                if line:find("^Guild .- %-$") then seen.hidden = true end
                if line:find(" cut ", 1, true) then seen.cut = true end
            end
        end
        T.truthy(seen.hidden and seen.cut, "the widths reach a cut label and a hidden count")
        ns.Workspace.Close()
    end)
end

T.test("unread preview: with no tab unread it shows a sample count off the picked tab", function()
    local ns, fx = load()
    withTabs(ns, fx)
    fx.tabs[1].picked, fx.tabs[2].picked, fx.tabs[2].unread = false, true, 0
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.Workspace.Open("chat")
    local b = ns.WorkspaceChat.Specimen().rail.tabs.buttons
    T.eq(#b, 2, "the live corner panel's tabs")
    T.truthy(b[1].count:IsShown() and stub.Text(b[1].count) == "3")
    fx.tabs[3].side = false
    ns.ChatPanel.Request(); stub.RunTimers()
    ns.Workspace.Refresh()
    b = ns.WorkspaceChat.Specimen().rail.tabs.buttons
    T.eq(stub.Text(b[3].text), "Loot", "a tab added since is drawn")
    ns.Workspace.Close()
end)

T.test("unread preview: the header band's preview follows the numbers font and the tab spacing", function()
    local ns = counted("tonal")
    ns.Workspace.Open("chat")
    ns.Workspace.SelectTab(2)
    local function guild() return ns.WorkspaceChat.Specimen().tabs.buttons[2] end
    local function left() local _, _, _, x = guild().text:GetPoint(1); return x end
    local faces, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...) faces[fs] = ns.Media.FontFile(key); return font(fs, key, ...) end
    local at, file = left(), ns.Media.FontFile
    ns.Media.FontFile = function(key) return key == ns.Style.TYPE.numbers.font and "Other.ttf" or file(key) end
    ns.Workspace.Refresh()
    T.eq(faces[guild().count], "Other.ttf", "the count takes the new file")
    ns.Media.FontFile, ns.Render.Font = file, font
    ns.ChatPanel.Set("tabPad", 32)
    ns.Workspace.Refresh()
    T.truthy(left() > at, "the label starts at the new spacing")
    ns.Workspace.Close()
end)

T.test("unread color: an idle pass writes no count color, a change writes each shown count once", function()
    local ns, fx = counted()
    local n = 0
    for _, side in ipairs({ false, true }) do
        for _, b in ipairs(ns.ChatTabs.Strip(side).tabs.buttons) do
            local fs = b.count
            if fs then
                local set = fs.SetTextColor
                fs.SetTextColor = function(...) n = n + 1; return set(...) end
            end
        end
    end
    for _ = 1, 5 do ns.ChatTabs.Refresh() end
    T.eq(n, 0, "idle")
    ns.ChatPanel.Set("unreadAlpha", 0.5)
    T.eq(n, 2, "the opacity: Guild's and Loot's")
    ns.ChatPanel.Set("unreadColor", OWN)
    ns.ChatPanel.Set("unreadSource", "custom")
    T.eq(n, 4, "the color")
    fx.tabs[2].unread = 0
    ns.ChatTabs.Refresh()
    T.eq(n, 4, "a count going away is not colored")
    fx.tabs[2].unread = 5
    ns.ChatTabs.Refresh()
    T.eq(n, 5, "one coming back is")
end)
