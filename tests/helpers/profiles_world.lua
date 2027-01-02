local stub = require("stub")

-- PenUltimate UI with every module on beside Daylight UI, reloads on the settings as the game saves them, and a
-- change to every setting (docs/tasks/p3-settings-profiles.yaml).

local W = {}

local function deep(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in next, v do t[k] = deep(x) end
    return t
end
W.deep = deep

-- A value as text, its keys in order: two settings with one text are the same, byte for byte.
local function text(v)
    if type(v) == "number" then return ("%.17g"):format(v) end
    if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
    local out = {}
    for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. text(x) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end
W.text = text

-- The keys that differ between a and b, as "path: was -> is".
function W.changes(a, b, path, out)
    path, out = path or "", out or {}
    for k, v in next, a do
        local at, w = path .. tostring(k), rawget(b, k)
        if type(v) == "table" and type(w) == "table" then
            W.changes(v, w, at .. ".", out)
        elseif v ~= w then
            out[#out + 1] = at .. ": " .. text(v) .. " -> " .. text(w)
        end
    end
    for k, w in next, b do
        if rawget(a, k) == nil then out[#out + 1] = path .. tostring(k) .. ": nothing -> " .. text(w) end
    end
    table.sort(out)
    return out
end

local function mob(name, class, player)
    return { name = name, class = class, isPlayer = player, health = 640, maxHealth = 1000, pct = 64, mana = 300,
        maxMana = 500, power = 30, maxPower = 100, powerType = 0, powerToken = "MANA", level = 60, reaction = player and 5 or 2,
        guid = (player and "Player-1-0000" or "Creature-0-1-1-1-1-0000") .. name:upper() }
end

W.MODULES = { "meter", "threat", "chat", "xp", "party", "raid", "minimap", "buffs", "totems", "plates", "combo", "actionbars",
    "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "portraits", "windows", "tooltips", "druidBars" }

-- The addon loaded on saved settings. o.before(DUI) runs with Daylight UI's settings there and PenUltimate UI not
-- up yet; o.screen is { w, h, scale }; o.tooltip loads Daylight UI's Tooltip module too.
function W.load(saved, o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, chat = true, nameplates = true, buffs = true,
        actionbars = true, tooltip = o.tooltip, before = function()
            local s = o.screen or { 2560, 1440, 0.64 }
            stub.SetScreen(s[1], s[2], s[3])
            stub.units.target = mob("Sapper", "WARRIOR", false)
            stub.units.targettarget = mob("Briscol", "SHAMAN", true)
            stub.units.focus = mob("Frost", "MAGE", true)
            stub.units.pet = mob("Dusk", "WARRIOR", false)
            if saved then _G.DaylightUIDB = deep(saved) end
            if o.before then o.before() end
        end })
    for _ = 1, 3 do stub.RunTimers() end
    return DUI, ns
end

-- Every module switched on, for a first load.
function W.fresh(o)
    local DUI, ns = W.load(nil, o)
    DUI:Set("InfoPanel", "meter.enabled", true)
    DUI:Set("InfoPanel", "threat.enabled", true)
    for _, m in ipairs(W.MODULES) do ns.Daylight.SetOwn(m .. ".enabled", true) end
    for _ = 1, 3 do stub.RunTimers() end
    return DUI, ns
end

-- The settings as the game writes them at a logout or a reload. Daylight UI takes its defaults out of them then, and nothing runs after
-- it in the game. A test may go on, so its session keeps the tables it had.
function W.logout(DUI)
    local live = _G.DaylightUIDB
    _G.DaylightUIDB = deep(live)
    DUI.DB.OnLogout()
    local saved = _G.DaylightUIDB
    _G.DaylightUIDB = live
    return saved
end

function W.reload(DUI, o) return W.load(W.logout(DUI), o) end

-- Everything a profile may hold, as it stands: PenUltimate UI's settings but the profiles, and its frames' places
-- scales, corners, groups and locks.
function W.state(DUI, ns)
    local out = deep(ns.mod.db)
    out.profiles = nil
    local general = DUI.DB.General()
    out.places, out.scales, out.corners, out.groups, out.locks = {}, {}, {}, {}, {}
    for name, t in pairs({ places = DUI.DB.Positions(), scales = general.frameScales, corners = general.frameAnchors,
        groups = general.frameGroups, locks = general.frameLocks }) do
        for k, v in pairs(t) do if k:find("^plugin%.PenUltimateUI%.") then out[name][k] = deep(v) end end
    end
    return out
end

-- The rest of Daylight UI's saved settings: no profile may touch it.
function W.daylight(DUI)
    local out = deep(_G.DaylightUIDB)
    for _, p in pairs(out.profileData) do
        p.modules.PenUltimateUI = nil
        for k in pairs(p.positions or {}) do if k:find("^plugin%.PenUltimateUI%.") then p.positions[k] = nil end end
        for _, name in ipairs({ "frameScales", "frameAnchors", "frameGroups", "frameLocks" }) do
            local t = p.general and p.general[name]
            for k in pairs(t or {}) do if k:find("^plugin%.PenUltimateUI%.") then t[k] = nil end end
            if t and not next(t) then p.general[name] = nil end
        end
        if p.positions and not next(p.positions) then p.positions = nil end
    end
    return out
end

local function new(o, n, nth)
    if o.kind == "check" then return o.o.get() ~= true end
    if o.kind == "swatch" then return { 0.1 + (n % 7) / 10, 0.25, 0.5 } end
    if o.kind == "slider" or o.kind == "stepper" then
        local lo, hi, step = o.o.min, o.o.max, o.o.step or 1
        local v = lo + math.floor((hi - lo) * (0.2 + ((n + nth - 1) % 4) / 10) / step) * step
        if v == o.o.get() then v = v + step end
        return v
    end
    local list = o.o.choices
    if type(list) == "function" then list = list() end
    local now = o.o.get()
    local others = {}
    for _, c in ipairs(list or {}) do if c[1] ~= now then others[#others + 1] = c[1] end end
    return others[(nth - 1) % math.max(1, #others) + 1]
end

local SETS = { check = true, swatch = true, slider = true, stepper = true, dropdown = true, seal = true }

-- Changes every setting of every page (the Profiles page has none) through its control's own setter but the module switches, and every
-- setting no control reached. nth picks another of a choice's values. Returns how many controls were set.
function W.changeAll(ns, nth)
    nth = nth or 1
    local n = 0
    ns.Workspace.Open("general")
    local modules = ns.Workspace.Window().search.o.modules()
    ns.Workspace.Close()

    -- The page's own redraw after each change is not what is tested here.
    local refresh = ns.Workspace.Refresh
    ns.Workspace.Refresh = function() end

    -- A module draws again after each change while it is on. The meter, the threat window and the chat take a
    -- change only then.
    local on = {}
    for _, m in ipairs(W.MODULES) do
        if m ~= "meter" and m ~= "threat" and m ~= "chat" then
            on[m] = ns.IsOn(m .. ".enabled")
            ns.Daylight.SetOwn(m .. ".enabled", false)
        end
    end
    for _, m in ipairs(modules) do
        for _, tab in ipairs(m.id == "profiles" and {} or m.tabs) do
            local rows = ns.Controls.Describe(function() end, tab.rows, {})
            for _, row in ipairs(rows) do
                for _, c in ipairs(row.controls or {}) do
                    if c and SETS[c.kind] and c.o.set and c.o.get and not (c.o.disabled and c.o.disabled()) then
                        local v = new(c, n, nth)
                        if v ~= nil then
                            c.o.set(v)
                            n = n + 1
                        end
                    end
                end
            end
        end
    end
    stub.RunTimers()
    local db = ns.mod.db
    for family, d in pairs(ns.DEFAULTS) do
        if type(d) == "table" then
            for k, v in pairs(d) do
                if k ~= "enabled" and ns.Layout.Same(db[family][k], v) and family ~= "raid" then
                    if type(v) == "boolean" then
                        db[family][k] = not v
                    elseif type(v) == "number" then
                        db[family][k] = v == 1 and 0.5 or v + 1
                    elseif type(v) == "table" then
                        db[family][k] = { 0.3, 0.6, 0.9 }
                    end
                end
            end
        end
    end
    -- Frames moved and scaled by hand.
    local i = 0
    for _, key in ipairs({ "player", "target", "focus", "focustarget", "pet", "xp", "threat", "meter.main", "player.cast" }) do
        i = i + 1
        local full = ns.Layout.MoverKey(key)
        ns.Daylight.Mover.SetSpot(full, 40 * i, -20 * i)
        ns.Daylight.Mover.SetPieceScale(full, 0.5 + i * 0.1)
    end
    for m, was in pairs(on) do ns.Daylight.SetOwn(m .. ".enabled", was) end
    ns.Workspace.Refresh = refresh
    stub.RunTimers()
    return n
end

-- The id of the profile called name, and its entry in the saved list.
function W.id(ns, name)
    local entry
    for _, e in pairs(ns.mod.db.profiles and ns.mod.db.profiles.saved or {}) do if e.name == name then entry = e end end
    for _, p in ipairs(ns.Profiles.List()) do if p.name == name then return p.id or name, entry end end
    error("no profile " .. tostring(name), 2)
end

-- PenUltimate UI's saved settings, also while it is down.
function W.db(ns) return ns.Daylight.Import.module and ns.Daylight.Import.module.db or ns.mod.db end

-- This character's record in Daylight UI's settings, where what the last switch replaced is kept.
function W.mine(DUI) return DUI.DB.Character() end

-- The client's codec, for Daylight UI's profile text: a table goes to its number and comes back itself.
function W.codec()
    local kept = {}
    _G.C_EncodingUtil = {
        SerializeCBOR = function(t) kept[#kept + 1] = t return "#" .. #kept end,
        DeserializeCBOR = function(s) return kept[tonumber(s:match("^#(%d+)$"))] end,
        CompressString = function(s) return s end, DecompressString = function(s) return s end,
        EncodeBase64 = function(s) return s end, DecodeBase64 = function(s) return s end,
    }
end

-- A profile used, through the reload. Returns DUI and ns of the new session.
function W.use(DUI, ns, name, how, o)
    local ok, why = ns.Profiles.Use(W.id(ns, name), how)
    if not ok then error(why or "refused", 0) end
    return W.reload(DUI, o)
end

return W
