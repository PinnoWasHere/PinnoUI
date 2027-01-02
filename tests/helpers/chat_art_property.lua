-- The chat reconciler's property run (docs/tasks/p1-chat-art-hide.yaml, corrections.round4 and
-- round5), on Daylight UI's real chat module, and the mutation harness that proves it catches
-- faults.
--
-- The test owns a model of the world: the chat switch, the player's style and held values
-- (taken from the saved profile before the addon loads, and carried across a reload),
-- combat, controller mode, the box Daylight UI has drawn, each sticky reason and what sets and
-- clears it, the foreign holds and stand-ins, a competing painter and which of PenUltimate UI's
-- requests Daylight UI refused. From the model alone it computes the state PenUltimate UI's chat
-- must be in and what each piece must show. It never asks the product what is right: no
-- ChatPanel.Facts, Want or Invariant. After every step and the runs it asks for, it reads the
-- world (frames, anchors, alphas, each icon and who holds it, every setting PenUltimate UI holds,
-- claims and stored settings) and compares, after the login, every step and every reload.
--
-- Run(o) returns nil on success, or the failure { seed, step, what }.

local stub = require("stub")
local W = require("chat_art_world")
local Clip = require("chat_clip")

local M = {}

M.STEPS = 20
M.FLOATS = 3

local HELD = { panelShown = true, boxInputAt = "below" }
local COMBAT_TEXT = { "hit", "spell", "avoid", "reduce", "heal", "hot" }
local PIECES = { "topLine", "sideTopLine", "rule", "sideRule" }

-- Daylight UI's icon rows by panel, and the icons PenUltimate UI replaces on each (chat contract
-- 4.2: the headset has no approved glyph).
local ROWS = { [false] = "chat", [true] = "chatside" }
local REPLACED = {
    chat = { whispers = true, menu = true, copy = true, lock = true, options = true },
    chatside = { copy = true, lock = true, options = true },
}
local ICON_HOLDS = { "hide", "place", "icon", "tip", "desc" }

-- == The world ==

local world, model

local function fail(what)
    error({ seed = model.seed, step = model.step, phase = model.phase, what = what, log = table.concat(model.log, ", ") }, 0)
end

-- == Daylight UI's callbacks ==
--
-- PenUltimate UI never calls into Daylight UI from inside one of Daylight UI's calls into PenUltimate UI.
-- The mark "inside a Daylight UI callback" is set at every way in:
--   * Daylight UI's dispatchers, DUI.SafeCall, SafeCallAs, SafeReturn and Fire, whenever
--     Daylight UI's own code calls them: module callbacks (Core.lua moduleCall: OnEnable,
--     OnSettingChanged, OnStyleChanged), plugin events and setting listeners (API.lua fire),
--     hooks, paints, stand-in and internal DUI.On events, and slash commands;
--   * every function PenUltimate UI hands to Daylight UI, as an argument to any me.* call or in
--     its module table (its callbacks and its options rows');
--   * the workspace control's simulated widget callback (the "control" event).
-- Any me.* call but a read, and any API.Off, from the chat's code under the mark fails.

-- Whether chunk source src is one of PenUltimate UI's product files.
local function product(src)
    src = tostring(src):gsub("\\", "/")
    return src:find("PenUltimateUI/[%w_/]+%.lua$") ~= nil and not src:find("/tests/", 1, true)
end

local function pack(...) return { n = select("#", ...), ... } end

-- Runs fn under the mark, entered at label (a string, or a debug.getinfo table).
local function within(label, fn, ...)
    local entries = world.entries
    local n = #entries + 1
    entries[n] = label
    local r = pack(pcall(fn, ...))
    entries[n] = nil
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, r.n)
end

local function entry()
    local e = world.entries[1]
    if type(e) == "table" then
        return ("%s from %s:%s"):format(e.what, (e.short_src:gsub("\\", "/"):match("[^/]+$")), tostring(e.currentline))
    end
    return tostring(e)
end

local function nested(name)
    if os.getenv("PROPERTY_TRACE") then io.write(debug.traceback(name, 2), "\n") end
    world.nested[#world.nested + 1] = name .. " inside a Daylight UI callback (" .. entry() .. ")"
end

-- Plain reads on the plugin handle, allowed anywhere.
local READS = { Get = true, IsPreviewing = true, InstallerSeen = true }

-- The chat's own file that made the call now running: the nearest of PenUltimate UI's files on the
-- stack past the adapter (Daylight.lua), when it is one of the chat's. Media's and the meters'
-- calls at login nest too (Daylight.lua 645, Meter.lua 1106-1132); they are not the chat's.
local CHAT = { ["Chat/ChatPanel.lua"] = true, ["Chat/ChatField.lua"] = true, ["Chat/ChatTabs.lua"] = true,
    ["Chat/ChatIcons.lua"] = true, ["Settings/WorkspaceChat.lua"] = true }

local function byChat()
    for level = 3, 40 do
        local i = debug.getinfo(level, "S")
        if not i then return false end
        if product(i.source) then
            local file = i.source:gsub("\\", "/"):match("PenUltimateUI/(.+)$")
            if file ~= "Daylight.lua" then return CHAT[file] == true end
        end
    end
    return false
end

-- Puts each of PenUltimate UI's functions in its module table, and in the options tables below it,
-- under the mark.
local function wrapCallbacks(t, seen)
    if seen[t] then return end
    seen[t] = true
    for k, v in pairs(t) do
        if type(v) == "function" and product(debug.getinfo(v, "S").source) then
            local label = "PenUltimate UI's module " .. tostring(k)
            t[k] = function(...) return within(label, v, ...) end
        elseif type(v) == "table" and (seen.top == t and k == "options" or seen.top ~= t) then
            wrapCallbacks(v, seen)
        end
    end
end

local function guard(DUI, ns)
    world.entries = {}

    -- The dispatchers. A call from one of PenUltimate UI's files is PenUltimate UI running its own code
    -- or its own call into Daylight UI under Daylight UI's guard (Daylight.lua call), not a
    -- callback.

    for _, name in ipairs({ "SafeCall", "SafeCallAs", "SafeReturn", "Fire" }) do
        local f = DUI[name]
        DUI[name] = function(...)
            local at = debug.getinfo(2, "Sl")
            if at and product(at.source) then return f(...) end
            at = at or { short_src = "?", currentline = 0 }
            at.what = "DUI." .. name
            return within(at, f, ...)
        end
    end

    -- The module table: OnEnable, OnSettingChanged and the options rows' functions.

    local mod = DUI:GetModule("PenUltimateUI")
    if type(mod) == "table" then wrapCallbacks(mod, { top = mod }) end

    -- Refusals at the next request. The watch below goes round them, so a refused call
    -- under the mark is caught too.

    local me = ns.me
    local hook, paint = me.Hook, me.Paint
    me.Hook = function(t, name, fn)
        local key = name == "Dress" and "dress" or name == "Open" and "card" or name == "ApiPainted" and "pass" or nil
        if key and world.refuse[key] then
            world.refuse[key] = nil
            model.refusal("hook " .. key)
            return false
        end
        return hook(t, name, fn)
    end
    me.Paint = function(kind, fn, o)
        if kind == "chat" and world.refuse.paint then
            world.refuse.paint = nil
            model.refusal("paint")
            return nil
        end
        return paint(kind, fn, o)
    end
    local input = me.ChatInput
    me.ChatInput = function(frame)
        local h = input(frame)
        if h == nil then model.fieldRefused("typing box") end
        return h
    end
    local override = me.Override
    me.Override = function(scope, path, ...)
        if scope == "Chat" and path == "panelShown" and world.refuse.background then
            world.refuse.background = nil
            model.refusal("background")
            return nil
        end
        if scope == "Chat" and path == "boxInputAt" and world.refuse.input then
            world.refuse.input = nil
            model.fieldRefused("input position")
            return nil
        end
        return override(scope, path, ...)
    end

    -- The plugin handle: every call but a read is watched, and every function handed over
    -- runs under the mark.

    for name, f in pairs(me) do
        if type(f) == "function" then
            local label = "me." .. name .. "'s callback"
            me[name] = function(...)
                if #world.entries > 0 and not READS[name] and byChat() then nested("me." .. name) end
                local a = pack(...)
                for i = 1, a.n do
                    local g = a[i]
                    if type(g) == "function" then a[i] = function(...) return within(label, g, ...) end end
                end
                return f(unpack(a, 1, a.n))
            end
        end
    end

    local off = ns.API.Off
    ns.API.Off = function(h, ...)
        if #world.entries > 0 and byChat() then nested("API.Off") end
        return off(h, ...)
    end
end

-- A plain deep copy.
local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

-- Runs once both addons are loaded, before the login: the saved profile as the game hands it
-- over, then the guard.
local function loaded(DUI, ns)
    world.saved = copy(_G.DaylightUIDB)
    guard(DUI, ns)
end

local function setup(saved)
    world.refuse, world.nested = {}, {}
    local DUI, ns, CH = W.World({ saved = saved, on = saved and nil or false, loaded = loaded })

    -- The fake game sizes a frame only by SetSize: the lines' spot gets the lines' size, as the
    -- client lays it out from its anchors.

    local area = W.Parts(ns).area
    if area then area:SetSize(400, 180) end

    -- The second panel shows, so its window and icons are PenUltimate UI's too.

    CH.Box.side.holder:Show()
    CH.Box.side.area:SetSize(300, 120)
    Clip.Measure(CH.Box.side.strip)
    W.Size(ns, 400, 180)
    world.DUI, world.ns, world.CH = DUI, ns, CH
    world.floats = 0
    world.defaults = DUI:GetModule("Chat").defaults
    world.other = DUI.API.For("OtherStyle")
    world.hooker = DUI.API.For("HookStyle")
    world.chat = DUI.API.For("OtherChat")
    world.input = DUI.API.For("OtherInput")
    world.painter = DUI.API.For("OtherPainter")
    world.inputFrame = CreateFrame("Frame", nil, UIParent)
    for i = 1, 40 do
        local n, v = debug.getupvalue(CH.Box.MenuIcon, i)
        if n == nil then break end
        if n == "menuFrame" then world.menuAt = i end
    end
end

-- The frame the game's chat menu button sits over, as Daylight UI keeps it (Box.lua 82, 88-91).
local function menuFrame()
    local _, v = debug.getupvalue(world.CH.Box.MenuIcon, world.menuAt)
    return v
end

-- == The model ==

local function db() return world.DUI:GetModule("Chat").db end

-- A plain copy of t with every key of defaults it lacks filled in, nested.
local function filled(t, defaults)
    local out = {}
    if type(defaults) == "table" then
        for k, v in pairs(defaults) do out[k] = type(v) == "table" and filled(nil, v) or v end
    end
    if type(t) == "table" then
        for k, v in pairs(t) do
            if type(v) == "table" then out[k] = filled(v, type(defaults) == "table" and defaults[k] or nil)
            elseif type(v) ~= "function" then out[k] = v end
        end
    end
    return out
end

-- Every path of t, top-level keys and nested ones dotted.
local function paths(t, prefix, out)
    for k, v in pairs(t) do
        local p = prefix and (prefix .. "." .. tostring(k)) or tostring(k)
        out[p] = true
        if type(v) == "table" then paths(v, p, out) end
    end
    return out
end

local function differ(a, b, path, out)
    for k, v in pairs(a) do
        local p = path and (path .. "." .. tostring(k)) or tostring(k)
        if type(v) == "table" and type(b[k]) == "table" then differ(v, b[k], p, out)
        elseif v ~= b[k] then out[#out + 1] = ("%s %s, the model's %s"):format(p, tostring(v), tostring(b[k])) end
    end
    for k, v in pairs(b) do
        if a[k] == nil then out[#out + 1] = ("%s nil, the model's %s"):format(path and (path .. "." .. tostring(k)) or tostring(k), tostring(v)) end
    end
    return out
end

-- The player's stored Chat table in the saved profile taken before the addon loaded.
local function savedChat()
    local sv = world.saved
    local p = type(sv) == "table" and type(sv.profileData) == "table" and sv.profileData[world.DUI.DB.ActiveName()]
    local m = type(p) == "table" and type(p.modules) == "table" and p.modules.Chat
    return type(m) == "table" and m or {}
end

local function newModel()
    model = { log = {}, step = 0, switch = false, fight = false, pad = false, drawn = true, iconsAlpha = 1 }
    model.player = filled(savedChat(), world.defaults)
    model.refusal = function(what)
        if not model.sticky then model.sticky = "refused" end
        model.log[#model.log + 1] = "(refused " .. what .. ")"
    end
    model.fieldRefused = function(what)
        if not model.fieldBlock then model.fieldBlock = "refused" end
        model.log[#model.log + 1] = "(refused " .. what .. ")"
    end
end

-- Daylight UI's chat style as it reads now: Classic by the player's setting, another plugin's
-- hold or controller mode (Box.On, Box.lua 70).
local function classicNow() return model.foreign ~= nil or model.player.style == "classic" or model.pad end

-- Whether the player's switches show icon key, as Daylight UI decides for its own
-- (DaylightUI_Chat/Box.lua 1363-1370).
local function iconWanted(key)
    local S = model.player
    if key == "copy" then return S.copyButton ~= false end
    if key == "whispers" then return S.whispersIn ~= "chat" and S.whispersButton ~= false end
    if key == "menu" then return S.menuButton ~= false end
    if key == "voice" then return S.voiceButton == true end
    return true
end

-- What PenUltimate UI's chat must be now: { state, field }.
local function expected()
    if not model.switch then return { state = "off" } end
    if model.sticky then return { state = model.sticky } end
    if model.standIn then return { state = "refused" } end
    if classicNow() or not model.drawn then return { state = "classic" } end

    -- In a fight the field waits for Daylight UI's layout unless the fight began with it laid
    -- out Under the panel (ChatPanel's take, Core.lua 1006-1008).

    local laid = not model.fight or model.fightLaid == HELD.boxInputAt
    return { state = "taken", field = model.fieldBlock == nil and laid }
end

-- After a step and its runs: what the step made sticky, and the box Daylight UI has drawn (out
-- of a fight at once, in one at its end: Core.lua 1001-1004, Chat.lua 1496).
local function settle()
    if not model.switch then model.sticky, model.fieldBlock = nil, nil end
    if not model.fight then model.drawn = not classicNow() and not model.standIn end
    if model.switch and not model.sticky and model.standIn then model.sticky = "refused" end
    model.now = expected()
end

-- == The oracle ==

local function alpha(t) return t and t:GetAlpha() end

local function check()
    local DUI, ns, CH = world.DUI, world.ns, world.CH
    local B = CH.Box
    local e = model.now
    local taken, field = e.state == "taken", e.state == "taken" and e.field == true

    if #world.nested > 0 then fail(table.concat(world.nested, "; ")) end
    if ns.ChatPanel.State() ~= e.state then fail("PenUltimate UI reports " .. ns.ChatPanel.State() .. ", the model " .. e.state) end

    local bad = {}
    local function want(ok, what) if not ok then bad[#bad + 1] = what end end

    -- PenUltimate UI's frames.

    local inst = ns.ChatPanel.Instance()
    local window = inst ~= nil and inst.win.frame:IsShown() == true
    want(window == taken, "window " .. tostring(window))
    want(W.FieldShown(ns) == true == field, "field shown " .. tostring(W.FieldShown(ns)))
    local strip = ns.ChatTabs.Strip(false)
    local tabs = strip ~= nil and strip.frame ~= nil and strip.frame:IsShown() == true
    want(tabs == taken, "PenUltimate UI's tabs shown " .. tostring(tabs))
    local pane = ns.ChatIcons.Pane(false)
    local icons = pane ~= nil and pane.frame ~= nil and pane.frame:IsShown() == true
    want(icons == taken, "PenUltimate UI's icons shown " .. tostring(icons))

    -- The game's typing box and Daylight UI's own pieces.

    local onSlot = W.EditBoxOn(ns) == true
    want(onSlot == field, "the typing box on PenUltimate UI's slot " .. tostring(onSlot))
    local f = ns.ChatField.Frames()
    local target = B.InputFrame()
    if not field then want(not (f and target == f.slot), "the typing box aimed at PenUltimate UI's slot") end
    if model.otherInput then want(target == world.inputFrame, "the other plugin's typing box taken") end
    want((B.TabsHidden() == true) == taken, "Daylight UI's tabs-hidden flag " .. tostring((B.TabsHidden())))
    for i, P in ipairs(B.Panes()) do
        if P.rail then want((P.rail:IsShown() == true) == not taken, "Daylight UI's tabs " .. i .. " shown " .. tostring(P.rail:IsShown())) end
    end
    -- Daylight UI's icons, one by one. While taken, each one PenUltimate UI replaces is hidden by
    -- PenUltimate UI's hide hold alone and gone from Daylight UI's row, and PenUltimate UI draws its own in
    -- its place when the icons show and the player's switch wants it. Otherwise no icon of
    -- either row is PenUltimate UI's in any way, and Daylight UI's own show as its switches say.

    local Wd = DUI.Widgets
    for side, row in pairs(ROWS) do
        local r = Wd.IconRowsOf(row)[1]
        local mine = ns.ChatIcons.Pane(side)
        for key, b in pairs(r and r.icons or {}) do
            local ours = taken and REPLACED[row][key] == true
            local name = row .. " " .. key
            for _, kind in ipairs(ICON_HOLDS) do
                local h = Wd.IconHeld(row, key, kind)
                local by = h and h.owner
                want((by == "PenUltimateUI") == (ours and kind == "hide"), name .. " " .. kind .. " held by " .. tostring(by))
            end
            if ours then want(b.gone == true, name .. ": Daylight UI's own still shows")
            else want((not b.gone) == (r.Wanted(key) == true), name .. ": Daylight UI's own shows " .. tostring(not b.gone)) end
            local c = mine and mine.icons[key]
            local drawn = c ~= nil and c.frame:IsShown() == true and mine.frame ~= nil and mine.frame:IsShown() == true
            local w = ours and model.iconsAlpha > 0 and iconWanted(key)
            want(drawn == w, name .. ": PenUltimate UI's drawn " .. tostring(drawn) .. ", want " .. tostring(w))
        end
    end
    local mf = menuFrame()
    local ours = mf ~= nil and pane ~= nil and pane.icons.menu ~= nil and mf == pane.icons.menu.frame
    want(ours == (taken and model.iconsAlpha > 0), "the menu button on PenUltimate UI's icon " .. tostring(ours))
    if not ours then want(mf == nil, "the menu button on a frame not Daylight UI's") end
    local parts = W.Parts(ns)
    local shellsOk, shellWhy
    if taken then shellsOk, shellWhy = W.HiddenAll(ns) else shellsOk, shellWhy = W.ShownAll(ns) end
    want(shellsOk, "shells " .. (taken and "hidden" or "shown as found") .. ": " .. tostring(shellWhy))
    local pieces = { topLine = parts.boxTopLine, sideTopLine = B.side and B.side.topLine, rule = parts.rule,
        sideRule = B.side and B.side.rule }
    for _, name in ipairs(PIECES) do
        local a = alpha(pieces[name])
        if a then
            local w = taken and 0 or (name == "topLine" and model.painted or 1)
            want(a == w, name .. " alpha " .. tostring(a) .. ", want " .. tostring(w))
        end
    end
    for i, s in ipairs(parts.inputs or {}) do
        local w = field and 0 or 1
        want(s:GetAlpha() == w, "input shell " .. i .. " alpha " .. tostring(s:GetAlpha()) .. ", want " .. w)
    end

    -- Claims and holds.

    want((DUI.APIReport.Owned("chat", "panel") == true) == taken, "the panel claimed " .. tostring((DUI.APIReport.Owned("chat", "panel"))))
    want((DUI.APIReport.Owned("chat", "inputs") == true) == field, "the inputs claimed " .. tostring((DUI.APIReport.Owned("chat", "inputs"))))
    local paint = inst and inst.paint
    local alive = type(paint) == "table" and not paint.dead
    want(alive == taken, "PenUltimate UI's paint handle alive " .. tostring(alive))

    -- Every setting PenUltimate UI holds, exactly: Media's general font, the message kinds its combat text shows, and panelShown while taken
    -- and boxInputAt while the field is on. Read from Daylight UI's saved hold list and from
    -- every stored Chat path, so an extra hold fails even at the player's own value.

    local wantHolds = { ["general:font"] = true }
    for _, kind in ipairs(COMBAT_TEXT) do wantHolds["general:sct.kinds." .. kind .. ".on"] = true end
    for piece, path in pairs({ healermana = "healerMana", focustarget = "focustarget", boss = "boss" }) do
        if ns.Daylight.Holds(piece) then wantHolds["UnitFrames:" .. path .. ".enabled"] = true end
    end
    if taken then wantHolds["Chat:panelShown"] = true end
    if field then wantHolds["Chat:boxInputAt"] = true end
    local holds = {}
    local function seen(scope, path)
        if DUI.APIReport.HeldBy(scope, path) == "PenUltimate UI" then holds[scope .. ":" .. path] = true end
    end
    local root = _G.DaylightUIDB
    local kept = type(root) == "table" and type(root.pluginHolds) == "table" and root.pluginHolds[DUI.DB.ActiveName() or "?"]
    for _, h in pairs(type(kept) == "table" and kept or {}) do
        if type(h) == "table" then seen(h.scope, h.path) end
    end
    for path in pairs(paths(db(), nil, {})) do seen("Chat", path) end
    for k in pairs(holds) do want(wantHolds[k], "held by PenUltimate UI: " .. k) end
    for k in pairs(wantHolds) do want(holds[k], "not held by PenUltimate UI: " .. k) end

    -- The stored Chat settings, whole and nested: the player's, but for the two holds while
    -- PenUltimate UI holds them and the style under another plugin's hold.

    local want_db = filled(model.player, nil)
    if taken then want_db.panelShown = HELD.panelShown end
    if field then want_db.boxInputAt = HELD.boxInputAt end
    if model.foreign then want_db.style = "classic" end
    local diffs = differ(filled(db(), world.defaults), want_db, nil, {})
    if #diffs > 0 then bad[#bad + 1] = "stored " .. table.concat(diffs, "; ") end

    -- Foreign holds, stand-ins and painters.

    if model.foreign then
        want(DUI.APIReport.HeldBy("Chat", "style") == model.foreignOwner, "the other plugin's style hold lost")
    end
    if model.standIn then want(DUI.APIReport.StoodIn("chat") and not model.standIn.dead, "the other plugin's stand-in lost") end
    if model.painter then want(not model.painter.dead, "the other painter's paint ended") end

    -- Protection.

    if model.fight and #(stub.errors or {}) > 0 then want(false, "protected call in a fight: " .. table.concat(stub.errors, "; ")) end

    if #bad > 0 then fail(e.state .. (field and " with the field" or "") .. ": " .. table.concat(bad, "; ")) end
end

-- == Events ==

local function playerSets(path, v)
    world.DUI:Set("Chat", path, v)
    model.player[path] = v
    if path == "style" then model.foreign, model.foreignOwner = nil, nil end
end

local function pad(on)
    model.pad = on
    _G.InputUtil = { IsGamepadUIEnabled = function() return on end }
    _G.GamepadMode = { FrameControlsManager = {} }
    stub.FireEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
end

local HOOKABLE = { "SetInputFrame", "HideTabs", "SetMenuFrame" }

M.EVENTS = {
    { "on", 6, function()
        world.DUI:Set("PenUltimateUI", "chat.enabled", true)
        model.switch = true
    end },
    { "off", 2, function()
        world.DUI:Set("PenUltimateUI", "chat.enabled", false)
        model.switch = false
    end },
    { "offOn", 5, function()
        world.DUI:Set("PenUltimateUI", "chat.enabled", false)
        model.switch, model.sticky, model.fieldBlock = false, nil, nil
        world.DUI:Set("PenUltimateUI", "chat.enabled", true)
        model.switch = true
    end },
    { "classic", 2, function() playerSets("style", "classic") end },
    { "daylight", 4, function() playerSets("style", "daylight") end },
    { "fight", 3, function()
        if model.fight then return end
        model.fightLaid = world.DUI:Get("Chat", "boxInputAt")
        W.EnterFight()
        model.fight = true
    end },
    { "peace", 3, function()
        if not model.fight then return end
        local errors = W.LeaveFight()
        model.fight = false
        if #errors > 0 then fail("protected call in a fight: " .. table.concat(errors, "; ")) end
    end },
    { "paintEnded", 2, function()
        local inst = world.ns.ChatPanel.Instance()
        if inst and inst.paint then world.DUI.API.Off(inst.paint) end
        if model.now.state == "taken" then model.sticky = "lost" end
    end },
    { "backgroundWritten", 1, function()
        playerSets("panelShown", math.random(2) == 1)
        if model.now.state == "taken" then model.sticky = "lost" end
    end },
    { "backgroundReleased", 1, function()
        local inst = world.ns.ChatPanel.Instance()
        if inst and inst.art and inst.art.panelShown then world.DUI.API.Off(inst.art.panelShown) end
        if model.now.state == "taken" then model.sticky = "lost" end
    end },
    { "inputWritten", 2, function()
        playerSets("boxInputAt", ({ "top", "bottom", "below" })[math.random(3)])
        if model.now.state == "taken" and model.now.field then model.fieldBlock = "yielded" end
    end },
    { "inputReleased", 1, function()
        local inst = world.ns.ChatPanel.Instance()
        if inst and inst.input then world.DUI.API.Off(inst.input) end
        if model.now.state == "taken" and model.now.field then model.fieldBlock = "yielded" end
    end },
    { "foreignStyle", 2, function()
        if model.foreign then return end
        local h = world.other.Override("Chat", "style", "classic")
        if h then model.foreign, model.foreignOwner = h, "OtherStyle" end
    end },
    { "foreignStyleOff", 3, function()
        if not model.foreign then return end
        world.DUI.API.Off(model.foreign)
        model.foreign, model.foreignOwner = nil, nil
    end },

    -- Another plugin takes Classic from inside one of Daylight UI's own calls that PenUltimate UI's
    -- take makes: the typing box's target, the tabs' hide or the menu button's frame.

    { "hookedClassic", 1, function()
        if world.hooked then return end
        local name = HOOKABLE[math.random(#HOOKABLE)]
        local fired = false
        world.hooked = world.hooker.Hook(world.CH.Box, name, function()
            if fired or model.foreign then return end
            fired = true
            local h = world.hooker.Override("Chat", { style = "classic" })
            if h then
                model.foreign, model.foreignOwner = h, "HookStyle"
                model.log[#model.log + 1] = "(classic inside " .. name .. ")"
            end
        end)
    end },
    { "standIn", 1, function()
        if model.standIn then return end
        model.standIn = world.chat.StandIn("chat")
    end },
    { "standInOff", 2, function()
        if not model.standIn then return end
        world.DUI.API.Off(model.standIn)
        model.standIn = nil
    end },
    { "hookRefused", 1, function() world.refuse[({ "dress", "card", "pass" })[math.random(3)]] = true end },
    { "paintRefused", 1, function() world.refuse.paint = true end },
    { "backgroundRefused", 1, function() world.refuse.background = true end },
    { "inputRefused", 1, function() world.refuse.input = true end },
    { "float", 1, function()
        if world.floats >= M.FLOATS then return end
        world.floats = world.floats + 1
        W.NewWindow(2 + world.floats, math.random(2) == 1)
        world.CH.Chat.Pass()
    end },
    { "fieldTaken", 2, function()
        if model.otherInput then return end
        local h = world.input.ChatInput(world.inputFrame)
        if (h ~= nil) == (model.now.state == "taken" and model.now.field == true) then
            fail("another plugin's typing box " .. (h and "given while PenUltimate UI's field holds it" or "refused while free"))
        end
        model.otherInput = h
    end },
    { "fieldGiven", 2, function()
        if not model.otherInput then return end
        world.DUI.API.Off(model.otherInput)
        model.otherInput = nil
    end },

    -- A competing painter on the top line, which Daylight UI never resets (Box.lua 1528-1529).
    -- Each of its paints draws a new alpha, so a stale one given back shows.

    { "painterOn", 3, function()
        if model.painter then return end
        local n = 0
        model.painter = world.painter.Paint("chat", function(_, parts)
            if parts.boxTopLine then
                n = n % 40 + 1
                local a = (30 + n) / 100
                parts.boxTopLine:SetAlpha(a)
                model.painted = a
            end
        end, {})
    end },
    { "painterOff", 3, function()
        if not model.painter then return end
        world.DUI.API.Off(model.painter)
        model.painter = nil
    end },
    { "padOn", 2, function() if not model.pad then pad(true) end end },
    { "padOff", 3, function() if model.pad then pad(false) end end },

    -- A workspace control moved while a change is pending, inside Daylight UI's widget callback
    -- (Widgets.lua 4665, 4697): the icons' opacity, then the rail color picker.

    { "control", 2, function()
        local inst = world.ns.ChatPanel.Instance()
        if not inst then return end
        local v = model.iconsAlpha > 0 and 0 or 1
        within("a workspace control", function()
            world.ns.ChatPanel.Set("icons.alpha", v)
            world.ns.ChatPanel.Set("window.rail.color", inst.store["window.rail.color"])
        end)
        model.iconsAlpha = v
    end },
    { "pass", 3, function() W.Pass(world.CH) end },
    { "repaint", 2, function() world.DUI.NotifyStyleChanged() end },
}

local total = 0
for _, e in ipairs(M.EVENTS) do total = total + e[2] end

local function pick()
    local r = math.random(total)
    for _, e in ipairs(M.EVENTS) do
        r = r - e[2]
        if r <= 0 then return e end
    end
end

-- == Sequences ==

local function quiet()
    for k in pairs(world.refuse) do world.refuse[k] = nil end
    if world.hooked then world.hooker.Unhook(world.hooked) end
    world.hooked = nil
    if model.fight then
        W.LeaveFight()
        model.fight = false
    end
    for _, k in ipairs({ "foreign", "standIn", "otherInput", "painter" }) do
        if model[k] then world.DUI.API.Off(model[k]) end
        model[k] = nil
    end
    model.foreignOwner = nil
    if model.pad then pad(false) end
end

-- Back to a quiet start: no fight, nothing foreign, the switch off, the Daylight style.
local function wind(label)
    model.log[#model.log + 1] = label
    quiet()
    if model.player.style == "classic" then playerSets("style", "daylight") end
    world.DUI:Set("PenUltimateUI", "chat.enabled", false)
    model.switch = false
    stub.RunTimers()
    settle()
    check()
end

-- Logout, then a reload from the saved profile: every stored setting the player's, and the
-- chat switch as the model left it.
local function reload()
    model.log[#model.log + 1] = "reload"
    model.phase = "the reload"
    quiet()
    stub.RunTimers()
    stub.FireEvent("PLAYER_LOGOUT")
    local diffs = differ(filled(db(), world.defaults), filled(model.player, nil), nil, {})
    if #diffs > 0 then fail("logout: stored " .. table.concat(diffs, "; ")) end
    local saved = _G.DaylightUIDB
    setup(saved)
    model.painted, model.sticky, model.fieldBlock = nil, nil, nil
    model.drawn = true
    stub.RunTimers()
    settle()
    check()
    model.phase = nil
end

-- o: seed, runs, steps, reloads. Returns nil, or the failure { seed, step, what, log }.
function M.Run(o)
    world = {}
    local runs, steps, reloads = o.runs, o.steps or M.STEPS, o.reloads or 0
    local done = { steps = 0, reloads = 0 }
    local ok, err = pcall(function()
        setup()
        newModel()
        model.seed = o.seed
        model.log = { "login" }
        model.phase = "the login"
        settle()
        check()
        model.phase = nil
        for run = 1, runs do
            model.seed = o.seed + run
            math.randomseed(model.seed)
            model.log = { "on" }

            -- Each sequence starts with the switch on, so most steps meet a chat to keep.

            model.step = 0
            world.DUI:Set("PenUltimateUI", "chat.enabled", true)
            model.switch = true
            stub.RunTimers()
            settle()
            check()
            for s = 1, steps do
                model.step = s
                local e = pick()
                model.log[#model.log + 1] = e[1]
                e[3]()
                stub.RunTimers()
                settle()
                check()
                done.steps = done.steps + 1
            end
            if done.reloads < reloads and run % math.max(1, math.floor(runs / reloads)) == 0 then
                done.reloads = done.reloads + 1
                reload()
            end
            wind("settle")
        end
    end)
    if world.DUI then quiet() end
    if ok then return nil, done end
    if type(err) ~= "table" then err = { seed = model and model.seed, step = model and model.step, what = tostring(err), log = model and table.concat(model.log, ", ") or "" } end
    return err, done
end

-- == Mutations ==
--
-- Each mutation is a text change to one of PenUltimate UI's files, compiled in memory in place of
-- the file for the length of one run: { name, file, from, to }. from must occur once.

local function compiled()
    for i = 1, 60 do
        local n, v = debug.getupvalue(stub.LoadFiles, i)
        if n == nil then break end
        if n == "compiled" then return v end
    end
end

local function keyOf(cache, file)
    for k in pairs(cache) do
        if k:gsub("\\", "/"):find("PenUltimateUI/" .. file, 1, true) and not k:find("PenUltimateUI_Dev", 1, true) then return k end
    end
end

-- Runs o with mutation m applied. Returns the failure, or nil when the run passed.
function M.Mutant(m, o)
    local cache = assert(compiled(), "the fake game's compiled cache")
    if not keyOf(cache, m.file) then M.Run({ seed = 1, runs = 0 }) end
    local key = assert(keyOf(cache, m.file), "compiled " .. m.file)
    local fh = assert(io.open(key, "rb"))
    local text = fh:read("*a")
    fh:close()
    local a, b = text:find(m.from, 1, true)
    assert(a, m.name .. ": text not found in " .. m.file)
    assert(not text:find(m.from, b + 1, true), m.name .. ": text found twice in " .. m.file)
    local chunk = assert(load(text:sub(1, a - 1) .. m.to .. text:sub(b + 1), "@" .. key))
    local original = cache[key]
    cache[key] = chunk
    local okRun, failure = pcall(M.Run, o)
    cache[key] = original
    if not okRun then error(failure, 0) end
    return failure
end

M.MUTATIONS = {

    -- The review's five, which passed the round-three oracle.

    { name = "tab startup disabled", file = "Chat/ChatPanel.lua",
        from = "if not ns.ChatTabs.On() then ns.ChatTabs.Start() end", to = "" },
    { name = "Daylight UI's tabs left hidden after a release", file = "Chat/ChatTabs.lua",
        from = "    if not yielded then Daylight.Chat.HideTabs(false) end\n    yielded = false", to = "    yielded = false" },
    { name = "alpha restoration skipped", file = "Chat/ChatPanel.lua",
        from = "    showShells()\n    unhide()", to = "    showShells()\n    wipe(hidden)" },
    { name = "frameStyle.borderPx = 99 written", file = "Chat/ChatPanel.lua",
        from = "    -- The hooks.\n",
        to = "    do local m = DaylightUI:GetModule(\"Chat\"); if m and type(m.db.frameStyle) == \"table\" then m.db.frameStyle.borderPx = 99 end end\n    -- The hooks.\n" },
    { name = "wanted() forced false", file = "Chat/ChatPanel.lua",
        from = "local function wanted()\n", to = "local function wanted()\n    do return false end\n" },

    -- The three the round-three oracle caught.

    { name = "paint verification skipped", file = "Chat/ChatPanel.lua",
        from = "    if inst.paint and not Daylight.Alive(inst.paint) then item = \"paint\" end\n", to = "" },
    { name = "reconcile inside a callback", file = "Chat/ChatPanel.lua",
        from = "        if w.state ~= \"taken\" or dead or back then hideOwn() end\n    end\n    request()",
        to = "        if w.state ~= \"taken\" or dead or back then hideOwn() end\n    end\n    reconcile()" },
    { name = "panelShown kept on stand-down", file = "Chat/ChatPanel.lua",
        from = "    if inst.art then\n        for key, h in pairs(inst.art) do", to = "    if false then\n        for key, h in pairs(inst.art) do" },

    -- Pieces the review says escaped.

    { name = "icons left on", file = "Chat/ChatPanel.lua",
        from = "    if ns.ChatIcons then ns.ChatIcons.Off() end\n    ns.ChatTabs.Stop()", to = "    ns.ChatTabs.Stop()" },
    { name = "the menu hold kept", file = "Chat/ChatIcons.lua",
        from = "    if menu then\n        Daylight.Release(menu)\n        menu = nil\n    end\n    for _, pane in pairs(panes) do",
        to = "    for _, pane in pairs(panes) do" },
    { name = "a shell not shown again", file = "Chat/ChatPanel.lua",
        from = "    for s, was in pairs(shells) do s:SetShown(was) end",
        to = "    local first = true\n    for s, was in pairs(shells) do if first then first = false else s:SetShown(was) end end" },
    { name = "the typing box left on the hidden slot", file = "Chat/ChatField.lua",
        from = "    if f.input then Daylight.Release(f.input) end\n", to = "" },
    { name = "a foreign Classic hold dropped by a same-value write", file = "Chat/ChatPanel.lua",
        from = "    drawing = false\n    hideOwn()",
        to = "    drawing = false\n    if w.state == \"classic\" then Daylight.Chat.Set(\"style\", Daylight.Chat.Setting(\"style\")) end\n    hideOwn()" },
    { name = "sticky reasons cleared by any run", file = "Chat/ChatPanel.lua",
        from = "    if not on then sticky, fieldBlock = nil, nil end\n    noticeLosses(on)",
        to = "    if not on or sticky then sticky, fieldBlock = nil, nil end\n    noticeLosses(on)" },
    { name = "controller mode not listened for", file = "Chat/ChatPanel.lua",
        from = "    Daylight.OnPadChanged(seen)\n", to = "" },
    { name = "a workspace control runs the executor", file = "Chat/ChatPanel.lua",
        from = "    redraw()\n    ChatPanel.Follow()\nend", to = "    redraw()\n    if ChatPanel.Follow() then reconcile() end\nend" },
    { name = "a competing painter's alpha restored over", file = "Chat/ChatPanel.lua",
        from = "    if hidden[piece] == nil or not plain(a) or a ~= 0 then hidden[piece] = a end",
        to = "    if hidden[piece] == nil then hidden[piece] = a end" },

    -- Round five's review: Daylight UI's module callbacks and setting listeners.

    { name = "Request runs the executor at once the first time", file = "Chat/ChatPanel.lua",
        from = "function ChatPanel.Request() request() end",
        to = "local first = true\nfunction ChatPanel.Request()\n    if first then first = false return reconcile() end\n    request()\nend" },
    { name = "a hold and its release inside a module callback", file = "Chat/ChatPanel.lua",
        from = "function ChatPanel.Request() request() end",
        to = "function ChatPanel.Request()\n    local h = ns.me.Override(\"Chat\", \"copyButton\", Daylight.Chat.Setting(\"copyButton\"))\n    if h then ns.API.Off(h) end\n    request()\nend" },
    { name = "me.On inside a setting listener", file = "Chat/ChatPanel.lua",
        from = "local function onSetting(scope, path)\n",
        to = "local function onSetting(scope, path)\n    if scope == \"PenUltimateUI\" then ns.me.On(\"ChatWhispersChanged\", function() end) end\n" },

    -- Round five's review: the model's start and the switch across a reload.

    { name = "frameStyle.borderPx = 99 written in OnEnable", file = "Options.lua",
        from = "        ns.mod = mod\n",
        to = "        ns.mod = mod\n        do local m = DUI:GetModule(\"Chat\"); if m and type(m.db) == \"table\" and type(m.db.frameStyle) == \"table\" then m.db.frameStyle.borderPx = 99 end end\n" },
    { name = "the saved chat switch reset on load", file = "Options.lua",
        from = "        ns.mod = mod\n",
        to = "        ns.mod = mod\n        if type(mod.db.chat) == \"table\" then mod.db.chat.enabled = false end\n" },

    -- Round five's review: each icon and the exact set of holds.

    { name = "only the menu icon held", file = "Chat/ChatIcons.lua",
        from = "        if ChatIcons.OURS[row][key] and not lost and not pane.holds[key] and not pane.refused[key] then",
        to = "        if key == \"menu\" and not pane.holds[key] and not pane.refused[key] then" },
    { name = "an extra same-value topLine hold", file = "Chat/ChatPanel.lua",
        from = "ChatPanel.ART_HOLDS = { panelShown = true }",
        to = "ChatPanel.ART_HOLDS = { panelShown = true, topLine = true }" },
}

return M
