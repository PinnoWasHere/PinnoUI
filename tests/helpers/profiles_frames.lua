local stub = require("stub")
local W = require("profiles_world")
local Party, Raid, Plates, Client = require("party_world"), require("raid_world"), require("plates_world"), require("aura_client")

-- A look moves, resizes, shows and hides nothing (PenUltimateUI/Settings/Profiles.lua carries): every setting of every module is set
-- to another value in a profile, its look is used, and everything on the screen is compared with before: each frame,
-- bar, icon, texture and text, by its place, size, scale and whether it is seen. One round for each file, so each stays
-- inside its time.

local F = {}

local SIDE = { LEFT = 0, RIGHT = 1 }
local LEVEL = { BOTTOM = 0, TOP = 1 }

-- Where point is across and up a region, each 0 to 1 (0.5 in the middle).
local function part(point)
    point = tostring(point or "CENTER")
    return SIDE[point:match("LEFT$") or point:match("RIGHT$")] or 0.5, LEVEL[point:match("^BOTTOM") or point:match("^TOP")] or 0.5
end

-- Region f's left, bottom, right and top on the screen from its anchors, as the client lays it out. It is empty while
-- what it hangs from hangs from it.
local function rect(f, known)
    if known[f] then return unpack(known[f], 1, 4) end
    known[f] = {}
    local ui = _G.UIParent
    if f == ui then
        known[f] = { 0, 0, ui.__w * ui.__scale, ui.__h * ui.__scale }
        return unpack(known[f], 1, 4)
    end
    local parent, scale = rawget(f, "__parent"), f:GetEffectiveScale()
    local points = rawget(f, "__points") or {}

    -- A bar's fill has no anchor of its own, and the client places a group header's buttons.

    if not points[1] then points = { parent and parent.__type == "StatusBar" and { "ALL", parent } or { "BOTTOMLEFT", parent, "BOTTOMLEFT" } } end
    local text = f.__type == "FontString"
    local w = stub.Plain(rawget(f, "__w")) or text and stub.Plain(f:GetStringWidth()) or 0
    local h = stub.Plain(rawget(f, "__h")) or text and 10 or 0
    local at = { {}, {} }                    -- for each axis: the share of the region -> where it is
    for _, p in ipairs(points) do
        local to = type(p[2]) == "table" and p[2] or parent or ui
        local l, b, r, t = rect(to, known)
        if p[1] == "ALL" then
            at = { { [0] = l, [1] = r }, { [0] = b, [1] = t } }
        else
            local x, y = part(p[1])
            local rx, ry = part(type(p[3]) == "string" and p[3] or p[1])
            if l and r then at[1][x] = l + (r - l) * rx + (tonumber(p[4]) or 0) * scale end
            if b and t then at[2][y] = b + (t - b) * ry + (tonumber(p[5]) or 0) * scale end
        end
    end
    local out = {}
    for axis, size in ipairs({ w, h }) do
        local pos = at[axis]
        local share = next(pos)
        if pos[0] and pos[1] then
            out[axis], out[axis + 2] = pos[0], pos[1]
        elseif share then
            out[axis] = pos[share] - size * scale * share
            out[axis + 2] = out[axis] + size * scale
        end
    end
    known[f] = out
    return unpack(out, 1, 4)
end

local function clear(f)
    if stub.Plain(rawget(f, "__alpha")) == 0 then return true end
    if f.__type == "FontString" then return (stub.Plain(f:GetText()) or "") == "" end
    return f.__type == "Texture" and stub.Plain((select(4, f:GetVertexColor()))) == 0
end

local DRAWN = { FontString = true, Texture = true, StatusBar = true, Button = true, Cooldown = true }

-- Everything seen on the screen but the Settings window: each named frame, bar, icon, texture and text, by where it is.
-- Two pieces of one kind in one place are one.
local function seen()
    local out, shown, home, known, band = {}, {}, {}, {}, {}

    -- A panel's title bar and the band along a bar's foot are paint, which a look's color preset brings: no piece of their own.

    local foot = _G.PenUltimateUI.Style.PRESET.foot
    for _, f in ipairs(stub.frames) do
        local dots = rawget(f, "titleDots")
        if dots then band[f], band[dots] = true, true end
        if f.__type == "Texture" then
            local r, g, b = f:GetVertexColor()
            r, g, b = stub.Plain(r), stub.Plain(g), stub.Plain(b)
            if r == foot[1] and g == foot[2] and b == foot[3] then band[f] = true end
        end
    end

    -- A text can hang on a frame made after it.

    local function seeable(f)
        if shown[f] == nil then
            local parent = rawget(f, "__parent")
            shown[f] = stub.Plain(f.__shown) ~= false and not clear(f) and (parent == nil or seeable(parent))
        end
        return shown[f]
    end
    for _, f in ipairs(stub.frames) do
        local parent, own = rawget(f, "__parent"), rawget(f, "__name")
        home[f] = own or home[parent] or ""
        if not band[f] and seeable(f) and (DRAWN[f.__type] or own) and not home[f]:find("orkspace") then
            local what = f.__type
            if what == "FontString" then

                -- The look may color a text: its color is no place, size or presence.

                local text = stub.Plain(f:GetText())
                if type(text) == "string" then text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
                what = what .. " " .. (type(text) == "table" and "secret" or tostring(text))
            end
            local l, b, r, t = rect(f, known)
            out[("%s %s at %.1f %.1f %.1f %.1f"):format(own or "", what, l or -1, b or -1, r or -1, t or -1)] = true
        end
    end
    return out
end

local function auras()
    local out = {}
    for i = 1, 6 do
        for _, harmful in ipairs({ false, true }) do
            out[#out + 1] = { id = (harmful and 100 or 0) + i, icon = 136000 + i, left = 20 + i, dur = 30, spellId = 900000 + i,
                count = i, harmful = harmful, mine = i % 2 == 0, boss = i == 3, iCanDispel = i == 4, purge = false }
        end
    end
    return { auras = out, canAssist = true }
end

-- A fight's screen: a target with a plate and a quest mob beside it, both on the player, casts, an instant spell, buffs and
-- debuffs, heals and shields under way, action bar panels, and a party or a raid.
local function screen(raid)
    return { before = function()
        Client.Install()
        stub.HealCalc()
        stub.comboPoints = 0
        Plates.gamePlates()
        stub.units.player = Party.Member("Pinno", "ROGUE", 95)
        _G.C_TooltipInfo = { GetUnit = function()
            local L = Enum.TooltipDataLineType
            return { lines = { { type = L.QuestTitle, leftText = "Wild Eyes" }, { type = L.QuestPlayer, leftText = "Pinno" },
                { type = L.QuestObjective, leftText = "Murloc Eye: 1/3" } } }
        end }
        stub.units.nameplate1, stub.units.nameplate2 = Plates.mob(nil, { threat = 3 }), Plates.mob("Murloc", { threat = 3 })
        stub.units.target = stub.units.nameplate1
        stub.units.party1, stub.units.party2 = Party.Member("Briscol", "SHAMAN", 86), Party.Member("Dawnguard", "PALADIN", 53)
        for _, unit in ipairs({ "player", "party1", "party2", "target" }) do
            local u = stub.units[unit]
            u.incoming, u.incomingMine, u.absorbs, u.healAbsorbs = 20, 10, 15, 5
        end
        stub.partyOrder, stub.inGroup = { "party1", "party2", "player" }, true
        stub.secure = true
        stub.TEMPLATES.SecureGroupHeaderTemplate = raid and Raid.Template or Party.Header
    end }
end

local function load(saved, raid)
    local DUI, ns = W.load(saved, screen(raid))
    if raid then Raid.Raid(20) end
    Plates.show("nameplate1")
    Plates.show("nameplate2")
    Plates.target("nameplate1")
    stub.comboPoints = 3
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
    for _ = 1, 3 do stub.RunTimers() end

    -- The nameplates' debuffs are dressed forty a frame, in any order (PlateAuras.lua), and here a plate grows as the target meanwhile.
    -- Dressed once more, all are drawn for the size their plate has now.

    ns.PlateAuras.Apply()
    for _ = 1, 25 do stub.RunTimers() end

    -- Daylight UI makes room for the points under a plate when it next lays its cast bar out, sooner or later.
    stub.nameplates.Cast.Layout(stub.nameplates.Manager.byUnit.nameplate1)
    return DUI, ns
end

local function client()
    local units = {}
    for unit in pairs(stub.units) do if not unit:find("nameplate") then units[unit] = auras() end end
    Client.Update(units)
end

-- A second of what moves by itself: a bar that slides in, a cast bar that opens.
local function moving()
    for _ = 1, 20 do
        for i = 1, #stub.frames do
            local f = stub.frames[i]
            if f.__scripts and f.__scripts.OnUpdate and f:IsVisible() then stub.RunOnUpdate(f, 0.05) end
        end
        stub.RunTimers()
    end
end

-- What is on the screen: at rest, after an instant spell, while casting, and unlocked with every sample.
local function scenes(DUI)
    local out = {}
    client()
    out.rest = seen()
    local C = C_Spell
    local was = { C.GetSpellCooldown, C.GetSpellCooldownDuration, C.IsAutoRepeatSpell }
    C_Spell.GetSpellCooldown = function() return { isActive = true, isEnabled = true } end
    C_Spell.GetSpellCooldownDuration = function() return stub.Duration(1.5) end
    C_Spell.IsAutoRepeatSpell = function() return false end
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1953)
    out.instant = seen()
    C.GetSpellCooldown, C.GetSpellCooldownDuration, C.IsAutoRepeatSpell = was[1], was[2], was[3]
    for _, unit in ipairs({ "player", "target", "party1", "raid2" }) do
        if stub.units[unit] then
            stub.units[unit].cast = { name = "Frostbolt", texture = 1, spellID = 116, duration = stub.Duration(2) }
            stub.FireEvent("UNIT_SPELLCAST_START", unit, "Cast-" .. unit, 116)
        end
    end
    moving()
    out.casting = seen()
    SlashCmdList.PENULTIMATEUI("unlock")
    T.truthy(DUI.Movers.unlocked, "fixture: unlocked")
    for _ = 1, 3 do stub.RunTimers() end
    moving()
    out.unlocked = seen()
    return out
end

-- Another value for setting key, now at now: one its spec allows, else one of its kind by its name. A word that is no
-- choice of the setting's must never come through.
local function other(key, now, spec, nth)
    if type(now) == "boolean" then return not now end
    if spec == "color" or type(now) == "table" and type(now[1]) == "number" then return { 0.3, 0.6, 0.9 } end
    if type(spec) == "table" and spec.lo then return now == spec.lo and spec.hi or spec.lo end
    if type(spec) == "table" and #spec > 1 then
        local others = {}
        for _, c in ipairs(spec) do if c ~= now then others[#others + 1] = c end end
        return others[(nth - 1) % #others + 1]
    end
    if type(now) == "number" then return key:lower():find("alpha") and 0.37 or now + 3 end
    if type(now) == "table" then return now.x and { x = 99, y = 99 } or now.colors and { count = 2, colors = { { 1, 0, 0 }, { 0, 0, 1 } } } or { mode = "always" } end
    if key:lower():find("font$") then return "AsapCondensed" .. 400 + nth * 100 end
    if key:lower():find("texture$") or key:lower():find("material$") then return now == "Flat" and "Porcelain" or "Flat" end
    if key:lower():find("source$") or key:find("%.hover$") then return "custom" end
    return "no such choice"
end

-- The nameplates' choices, which each set of plates has for itself.
local PLATES = { body = { "D", "C" }, threatLook = { "off", "fill", "all" }, ghostStyle = { "drain", "fade" },
    questSource = { "daylight", "pair", "custom" }, edgeSource = { "pair", "custom" }, bloomSource = { "edge", "custom" },
    faceSource = { "pair", "custom" }, levelSource = { "daylight", "difficulty", "custom" } }

-- The first body, power strip and cast bar: no page sets these, and a profile that holds one gives it up (Former.lua).
local RETIRED = { architecture = true, ["cast.look"] = true, ["power.look"] = true }

-- Gives each setting no control changed another value too.
local function rest(ns, look, base, nth)
    local n = 0
    for _, name in ipairs(ns.Plates.SETS) do
        local store = look.plates[name] or {}
        look.plates[name] = store
        for key, choices in pairs(PLATES) do store[key] = other(key, base.plates[key], choices, nth) end
    end
    local function each(id, defaults, settings)
        local store = look.instances[id] or {}
        look.instances[id] = store
        for key, d in pairs(defaults) do
            local now = rawget(store, key)
            if not RETIRED[key] and ns.Layout.Same(now, rawget(base.instances[id] or {}, key)) then
                if now == nil then now = d end
                store[key], n = other(key, now, (settings or {})[key], nth), n + 1
            end
        end
    end
    for id, unit in pairs(ns.Player.UNITS) do
        local t = ns.Player.Tables(unit)
        each(id, t.defaults, t.settings)
    end
    each("party", ns.Party.DEFAULTS, ns.Party.SETTINGS)
    for _, id in ipairs({ "raid", "raid10", "raid20" }) do each(id, ns.Raid.DEFAULTS, ns.Raid.SETTINGS) end
    for id, m in pairs({ meter_main = ns.Meter, chat = ns.ChatPanel, threat = ns.Threat, xp = ns.XPBar, meterDetails = ns.MeterDetails }) do
        if base.instances[id] then each(id, m.DEFAULTS, m.SETTINGS) end
    end
    look.combo.plateGlowSource = "custom"
    return n
end

-- The kind of store id's key by its name, "opacity" or "source", or nil.
local function kind(key)
    if type(key) ~= "string" then return nil end
    local word = (key:match("(%u?%l+)%d*$") or ""):lower()
    return (word == "alpha" or word == "opacity") and "opacity" or word == "source" and "source" or nil
end

-- Every opacity of every module at 0 and every source on the player's own color.
local function hideAll(ns)
    local db = ns.mod.db
    local function each(store, defaults, settings)
        for key in pairs(defaults) do
            local is, spec = kind(key), settings and settings[key]
            local own = spec == nil
            for _, c in ipairs(type(spec) == "table" and spec or {}) do own = own or c == "custom" end
            if is == "opacity" then store[key] = 0 elseif is == "source" and own then store[key] = "custom" end
        end
    end
    for family, d in pairs(ns.DEFAULTS) do if type(d) == "table" then each(db[family], d) end end
    db.actionbars.panelAlpha = 0
    for id, unit in pairs(ns.Player.UNITS) do
        local t = ns.Player.Tables(unit)
        if db.instances[id] then each(db.instances[id], t.defaults, t.settings) end
    end
    db.instances.party = db.instances.party or {}
    each(db.instances.party, ns.Party.DEFAULTS, ns.Party.SETTINGS)
end

-- Registers the round: nth picks the other values (W.changeAll), 0 for a default look over a screen with every opacity
-- at 0. free starts from every bar on its own and the older body, raid is in a raid.
function F.round(nth, free, raid)
    T.test("profiles: a look with every setting changed moves, resizes, shows and hides nothing, round " .. nth .. (free and ", bars free" or "") .. (raid and ", in a raid" or ""), function()
        local _, ns = W.fresh(screen(raid))
        local db = ns.mod.db
        db.plates.threatLook = nth % 2 == 0 and "all" or "off"
        ns.DUI:Set("ActionBars", "look.back", true)
        for _, key in ipairs({ "threat", "threatBar", "threatBorder", "threatGlow", "threatPulse", "questBar" }) do ns.DUI:Set("Nameplates", key, true) end
        if nth == 0 then hideAll(ns) end
        if free then
            local s = db.instances.player
            s.powerAt, s["cast.at"], s["cast.from"], s["swing.attach"], s["swingMain.detach"] = "free", "free", "power", false, true
            db.instances.threat.dock = "free"
            s.architecture, db.instances.target.architecture = "porcelain", "porcelain"
        end
        for i, key in ipairs({ "player", "target", "focus", "pet", "xp", "meter.main", "party" }) do
            ns.DUI.DB.Positions()[ns.Layout.MoverKey(key)] = { 13 * i, -17 * i }
        end
        local saved = W.logout(ns.DUI)
        local DUI
        DUI, ns = load(saved, raid)
        local base = W.deep(ns.mod.db)
        local was = scenes(DUI)
        for _, id in ipairs({ "PenUltimateUIPlayerFrame", "PenUltimateUIThreatPanel", "PenUltimateUIPlayerSwing", "PenUltimateUIPlayerCastBar",
            raid and "PenUltimateUIRaidGroup1HeaderUnit2" or "PenUltimateUIPartyHeader" }) do
            local there = id == "PenUltimateUIPlayerSwing" and DUI.IS_RETAIL     -- there is none
            for _, scene in pairs(was) do for at in pairs(scene) do there = there or at:find(id .. " ", 1, true) end end
            T.truthy(there, "fixture: " .. id)
        end
        local plate = stub.nameplates.Manager.byUnit.nameplate2
        T.truthy(plate.threatNow and plate.questUnit and ns.Plates.States()[plate], "fixture: a quest mob on the player")
        T.truthy(#W.changes(was.instant, was.casting) > 10, "fixture: cast bars")

        _, ns = load(saved, raid)
        local look = { instances = {} }
        if nth > 0 then
            T.truthy(W.changeAll(ns, nth) > 1000, "every control set")
            local copied, why = ns.Profiles.Copy(W.id(ns, "Default"), "Look")
            T.truthy(copied, tostring(why) .. table.concat(stub.errors, "\n"))
            look = select(2, W.id(ns, "Look")).settings
            T.truthy(rest(ns, look, base, nth) > 100, "and the settings no control reached")

            -- The button look is a style a look brings on purpose, and each draws a key's art inside its own line.

            look.actionbars.style = base.actionbars and base.actionbars.style

            -- A cast bar in one color draws its strip in one piece, and one in three colors in a piece each side of the middle one.

            for _, id in ipairs({ "player", "target" }) do (look.instances[id] or {})["castFill.source"] = nil end
        end

        _, ns = W.load(saved, screen(raid))
        ns.Profiles.Create("Look")
        select(2, W.id(ns, "Look")).settings = look
        T.truthy(ns.Profiles.Use(W.id(ns, "Look")), table.concat(stub.errors, "\n"))
        DUI, ns = load(W.logout(ns.DUI), raid)
        T.eq(ns.Profiles.Active(), "Look")
        T.truthy(#W.changes(base, ns.mod.db) > (nth > 0 and 300 or 50), "fixture: the look came")
        local now = scenes(DUI)
        for _, scene in ipairs({ "rest", "instant", "casting", "unlocked" }) do
            T.eq(table.concat(W.changes(was[scene], now[scene]), "\n"), "", scene)
        end
        T.eq(table.concat(stub.errors, "\n"), "", "no Lua error")
    end)
end

return F
