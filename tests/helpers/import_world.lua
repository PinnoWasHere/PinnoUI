local stub = require("stub")
local ABW = require("abworld")

-- A Daylight UI profile import with PenUltimate UI installed and without it, on Daylight UI's own profile code
-- (test_import_stand_down.lua). Both start from one saved file.

local W = {}

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in next, v do t[k] = copy(x) end
    return t
end
W.copy = copy

W.LINE = "PenUltimate UI is off until you reload to finish the import."

local function mob(name, class, player)
    return { name = name, class = class, isPlayer = player, health = 640, maxHealth = 1000, pct = 64, mana = 300,
        maxMana = 500, power = 30, maxPower = 100, powerType = 0, powerToken = "MANA", level = 60, reaction = player and 5 or 2,
        guid = "Player-1-0000" .. name:upper() }
end

local MODULES = { "meter", "threat", "chat", "xp", "party", "raid", "minimap", "buffs", "totems", "plates", "combo", "actionbars",
    "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "portraits", "windows", "tooltips", "druidBars" }

function W.settle() for _ = 1, 3 do stub.RunTimers() end end

-- W.asShipped: with the parts a new player starts with. W.more: more of Daylight UI's modules, by their names in stub.Load.
local function opts(file)
    local o = { asShipped = W.asShipped, module = true, infopanel = true, chat = true, nameplates = true, buffs = true, actionbars = true,
        before = function()
            local clock = _G.GetTime
            ABW.world()
            _G.GetTime = clock
            require("panelworld").world()
            stub.TEMPLATES.SecureGroupHeaderTemplate = require("party_world").Header
            stub.partyOrder = {}
            stub.SetScreen(unpack(W.screen or { 2560, 1440, 0.64 }))
            stub.units.target = mob("Sapper", "WARRIOR", false)
            stub.units.targettarget = mob("Briscol", "SHAMAN", true)
            stub.units.focus = mob("Frost", "MAGE", true)
            stub.units.pet = mob("Dusk", "WARRIOR", false)
            if file then _G.DaylightUIDB = copy(file) end
        end }
    for name in pairs(W.more or {}) do o[name] = true end
    return o
end

-- PenUltimate UI and Daylight UI on a saved file.
function W.load(file)
    local DUI, ns = stub.LoadPlugin(opts(file))
    W.settle()
    return DUI, ns
end

-- Logs out. The saved file.
function W.logout()
    W.settle()
    stub.FireEvent("PLAYER_LOGOUT")
    return copy(_G.DaylightUIDB)
end

-- The player's saved file: a profile "Mine" with every PenUltimate UI module on, and settings of his own in Daylight UI
-- where PenUltimate UI holds others. Made once.
local FILE
function W.file()
    if FILE then return FILE end
    local DUI, ns = W.load()
    DUI:Set("InfoPanel", "meter.enabled", true)
    DUI:Set("InfoPanel", "threat.enabled", true)
    DUI:Set("InfoPanel", "map.shape", "round")
    DUI:Set("ActionBars", "look.border", 4)
    DUI:Set("general", "font", "Arial Narrow")
    for _, m in ipairs(MODULES) do ns.Daylight.SetOwn(m .. ".enabled", true) end
    W.settle()
    FILE = W.logout()
    FILE = W.without(function(D)
        D.Profiles.Create("Mine")
        D.Profiles.Assign("character", "Mine")
    end)
    return FILE
end

-- A profile to share, made from the player's (or file's): the values as saved, then edit(modules, profile).
function W.shared(edit, file)
    local DUI = stub.Load(opts(file or W.file()))
    local p = DUI.Profiles.Snapshot()
    if edit then edit(p.modules, p) end
    return p
end

-- Daylight UI brings shared into the profile in use, every part or the ones named in only.
function W.import(DUI, shared, only)
    local take = {}
    for _, part in ipairs(DUI.Profiles.Parts(shared)) do
        take[part.key] = part.key ~= DUI.Profiles.LAYOUT and (not only or only[part.key] == true) or nil
    end
    stub.Dismiss()
    T.truthy(DUI.Profiles.ImportInto(copy(shared), take), "fixture: imported")
    if stub.Asked() then stub.Answer(false) end
end

local function words(v)
    if type(v) ~= "table" then return type(v) == "number" and ("%.6g"):format(v) or tostring(v) end
    local out = {}
    for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. words(x) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

-- An empty table is the same as none: Daylight UI makes them as it reads.
local function none(v) return v == nil or type(v) == "table" and next(v) == nil end

-- PenUltimate UI's mark of its settings' step in each profile Daylight UI builds (Windows.Upgrade, Tooltips.Upgrade), and all it leaves in one.
local marked
function marked(at, k, v)
    if at:find("%.PenUltimateUI%.%a+%.$") then return k == "schema" end
    if not (k == "PenUltimateUI" or at:find("%.PenUltimateUI%.$")) or type(v) ~= "table" then return false end
    for key, x in next, v do if key ~= "schema" and not marked(at .. k .. ".", key, x) then return false end end
    return next(v) ~= nil
end

local function differs(got, want, at, out)
    for k, v in next, got do
        local w = rawget(want, k)
        if marked(at, k, v) and (w == nil or type(v) ~= "table") then
            w = v
        end
        if type(v) == "table" and type(w) == "table" then differs(v, w, at .. tostring(k) .. ".", out)
        elseif v ~= w and not (none(v) and none(w)) then out[#out + 1] = at .. tostring(k) .. " = " .. words(v) .. ", without PenUltimate UI " .. words(w) end
    end
    for k, w in next, want do
        if rawget(got, k) == nil and not none(w) then out[#out + 1] = at .. tostring(k) .. " is gone, without PenUltimate UI " .. words(w) end
    end
    return out
end

-- The same saved file with PenUltimate UI not installed: run(DUI), then a logout. Daylight UI repaints once in between, as it
-- does when a hold on its font ends: its Buffs module fills its lists of defaults then.
function W.without(run, file)
    local DUI = stub.Load(opts(file or W.file()))
    W.settle()
    run(DUI)
    DUI.NotifyStyleChanged()
    return W.logout()
end

-- Logs out, and every saved profile is the one run(DUI) saves with PenUltimate UI not installed. The saved file.
function W.same(run, file)
    local got = W.logout()
    local errors = table.concat(stub.errors, "\n")
    local want = W.without(run, file)
    local out = differs(got.profileData, want.profileData, "", {})
    table.sort(out)
    T.eq(table.concat(out, "\n"), "", "saved as without PenUltimate UI")
    T.isnil(got.pluginHolds, "no hold is left on record")
    T.eq(errors, "", "no Lua error")
    return got
end

-- Setting path of a module ("general" for General) in a saved file's profile "Mine", nil at its default.
function W.saved(file, scope, path)
    local p = file.profileData[W.name or "Mine"]
    local t = scope == "general" and p.general or p.modules[scope]
    for part in path:gmatch("[^%.]+") do
        if type(t) ~= "table" then return nil end
        t = t[part]
    end
    return t
end

-- Nothing of PenUltimate UI's is up.
function W.down(ns)
    T.falsy(ns.IsOn("enabled"), "PenUltimate UI is off")
    T.falsy(ns.Workspace.IsOpen(), "its settings window is closed")
    T.falsy(ns.Controls.Gesturing(), "no gesture runs")
    for _, what in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid", "threat", "meter:main", "xpbar" }) do
        T.falsy(ns.Daylight.Holds(what), what .. " is given back")
    end
    T.falsy(ns.Player.Frame() and ns.Player.Frame().frame:IsShown(), "its player frame is away")
    T.falsy(ns.Meter.Instance("main") and ns.Meter.Instance("main").p.frame:IsShown(), "its meter is away")
    T.falsy(ns.ChatPanel.Wants(), "its chat is away")
end

-- How often a line was said since the last call.
local heard = 0
function W.said(line)
    local n = 0
    for i = math.min(heard, #stub.chat) + 1, #stub.chat do
        if tostring(stub.chat[i]):find(line or W.LINE, 1, true) then n = n + 1 end
    end
    heard = #stub.chat
    return n
end

-- The resize grip of the frame named name (Layout.Grip).
function W.grip(name)
    for _, f in ipairs(stub.frames) do
        local down = rawget(f, "Place") and f.GetScript and f:GetScript("OnMouseDown")
        if down and debug.getinfo(down, "S").source:find("Look/Layout.lua", 1, true) and f:GetParent():GetName() == name then
            return { button = f, frame = f:GetParent() }
        end
    end
    error("no grip " .. name)
end

function W.grab(g, w, h)
    g.button:GetScript("OnMouseDown")(g.button)
    g.frame:SetSize(w, h)
end
function W.release(g) g.button:GetScript("OnMouseUp")(g.button) end

-- The control labeled label on tab i of module's page.
function W.control(ns, module, i, label)
    ns.Workspace.Open(module)
    ns.Workspace.SelectTab(i)
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o and c.o.label == label then return c end
        end
    end
    error("no control " .. label)
end

-- Slider c held on value v. Returns the release.
function W.hold(c, v)
    local o, down, was = c.o, true, rawget(_G, "IsMouseButtonDown")
    c.hit.GetLeft, c.hit.GetWidth = function() return 100 end, function() return 200 end
    _G.IsMouseButtonDown = function() return down end
    stub.cursorPos = { (100 + (v - o.min) / (o.max - o.min) * 200) * c.hit:GetEffectiveScale(), 500 }
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    return function()
        local step = c.hit:GetScript("OnUpdate")
        if step then step(c.hit, 1 / 60) end
        down = false
        c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
        _G.IsMouseButtonDown = was
    end
end

-- The saved file with a second meter window added in Daylight UI. The file and the window's id.
local TWO, ID
function W.twoMeters()
    if TWO then return TWO, ID end
    local _, ns = W.load(W.file())
    ID = ns.Daylight.Meter.AddWindow(ns.Daylight.Meter.Presets()[1][1])
    W.settle()
    T.truthy(ns.Meter.Instance(ID), "fixture: the added window is drawn")
    TWO = W.logout()
    return TWO, ID
end

-- shared is imported while PenUltimate UI runs on file, with during(DUI, ns, brought) round it: brought() imports.
function W.imports(shared, only, during, file)
    local DUI, ns = W.load(file or W.file())
    T.truthy(ns.Daylight.Holds("player") and ns.Daylight.Holds("meter:main"), "fixture: PenUltimate UI holds its pieces")
    W.said()
    local function brought()
        W.import(DUI, shared, only)
        T.eq(W.said(), 1, "the line, once")
        W.down(ns)
    end
    if during then during(DUI, ns, brought) else brought() end
    W.settle()
    W.down(ns)
    return W.same(function(D) W.import(D, shared, only) end, file)
end

return W
