-- PenUltimate UI's own profiles (docs/tasks/p3-settings-profiles.yaml, D20): several looks kept side by side, a switch
-- between them at the click, and a way back from the last switch. /puui and its words are here too.
--
-- They live in PenUltimate UI's settings, so each Daylight UI profile has its own list:
--   db.profiles = { id, active = id, saved = { [id] = { name, kind = "look" | "full", settings, places, once } } }
-- settings is an exact copy of PenUltimate UI's settings, places of what Daylight UI saves for its movers. Both are
-- written when the profile is left, whatever its kind; the one in use holds neither. once = true on the one in use says
-- that its look alone is used, and it then holds its own setup for the next time.
--
-- What the last switch replaced is one character's, in Daylight UI's record of it (KEY), outside every profile:
--   { guid, back = { daylight, list, id, entry, settings, places } }
-- It is for the Daylight UI profile of that name with that list in it (db.profiles.id), and entry is the profile that was in use.
--
-- A switch turns PenUltimate UI off (Daylight.StandDown), puts every setting in place at once and asks for a reload.
-- PenUltimate UI stays off until then, so no module runs on settings that were replaced under it.

local _, ns = ...
if not ns.ready then return end

local Daylight = ns.Daylight

local Profiles = {}
ns.Profiles = Profiles

Profiles.FIRST = "Default"
Profiles.MAX_NAME = 48       -- characters

-- Profiles in one list, checked only when the player adds one. Daylight UI refuses a shared profile of its own over
-- 100000 keys and values (DaylightUI/Profiles.lua 142-168), and a full setup with every setting changed is about 7000.
Profiles.MAX = 12

local KEY = "pinlineProfile"
local WINDOW = "workspace"       -- the Settings window's store (Workspace.KEY), which no profile holds
local MOVERS = Daylight.Mover.MINE

local secret = rawget(_G, "issecretvalue") or function() return false end

local function refuse(why) error({ why = why }, 0) end

local FAILED = "That did not work. Your settings and profiles are as they were."

-- f(...)'s result, or nil and the sentence it refused with. Any other error is reported, and the sentence is FAILED.
local function tried(f, ...)
    local args, n, why = { ... }, select("#", ...), nil
    local ok, out = xpcall(function() return f(unpack(args, 1, n)) end, function(e) why = e end)
    if ok then return out end
    if type(why) == "table" and why.why then return nil, why.why end
    Daylight.Run(error, why, 0)
    return nil, FAILED
end

-- == Copies ==

local function copy(v)
    if secret(v) then refuse("A setting cannot be read now, so nothing was saved.") end
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in next, v do t[k] = copy(x) end
    return t
end

local function tableOr(v) return type(v) == "table" and v or {} end

local function ours(key) return type(key) == "string" and key:sub(1, #MOVERS) == MOVERS and key ~= MOVERS .. WINDOW end

-- What an earlier build turned off in Daylight UI and has to give back (Daylight.Meter.RestorePrior). That is about
-- Daylight UI's settings as they are now, so no profile holds it: settings loses its own and takes live's, if given.
local RECORDS = { "meterPrior", "priorReport" }
local function records(settings, live)
    local function put(t, from)
        for _, k in ipairs(RECORDS) do t[k] = copy(tableOr(from)[k]) end
    end
    for _, store in next, tableOr(settings.instances) do put(tableOr(store)) end
    put(tableOr(settings.meter), live and live.meter)
    for id, store in next, tableOr(live and live.instances) do
        if type(store) == "table" and store.meterPrior ~= nil then
            settings.instances = tableOr(settings.instances)
            settings.instances[id] = tableOr(settings.instances[id])
            put(settings.instances[id], store)
        end
    end
end

-- What a profile saves, as it stands: every setting but the profiles and the Settings window's own, and what each
-- table of Daylight UI's holds for each of PenUltimate UI's movers.
local function take(db)
    local settings, places = {}, {}
    for k, v in next, db do
        if k ~= "profiles" then settings[k] = copy(v) end
    end
    tableOr(settings.instances)[WINDOW] = nil
    records(settings)
    for name, t in pairs((Daylight.Mover.Tables())) do
        for key, v in next, t do
            if ours(key) then
                places[name] = places[name] or {}
                places[name][key] = copy(v)
            end
        end
    end
    return { settings = settings, places = places }
end

-- The writes ({ table, key, value }) that put a copy in place of the live settings db and of the places.
-- A list can come in with a stranger's Daylight UI profile, so places go to PenUltimate UI's own movers alone, in the
-- tables Daylight UI has for them.
local function putting(db, settings, places)
    local writes, new = {}, copy(settings)
    records(new, db)
    local window = tableOr(rawget(db, "instances"))[WINDOW]
    if window ~= nil then
        new.instances = tableOr(new.instances)
        new.instances[WINDOW] = window
    end
    new.profiles = nil
    for k in next, db do
        if new[k] == nil and k ~= "profiles" then writes[#writes + 1] = { db, k, nil } end
    end
    for k, v in next, new do writes[#writes + 1] = { db, k, v } end

    local tables, missing, general = Daylight.Mover.Tables()
    for name in pairs(missing) do
        if type(places[name]) == "table" then
            tables[name] = {}
            writes[#writes + 1] = { general, name, tables[name] }
        end
    end
    for name, t in pairs(tables) do
        local held = tableOr(places[name])
        for key in next, t do
            if ours(key) and held[key] == nil then writes[#writes + 1] = { t, key, nil } end
        end
        for key, v in next, held do
            if ours(key) then writes[#writes + 1] = { t, key, copy(v) } end
        end
    end
    return writes
end

-- Makes every write, or none.
local function commit(writes)
    local was = {}
    for i, w in ipairs(writes) do was[i] = rawget(w[1], w[2]) end
    local ok = Daylight.Run(function()
        for _, w in ipairs(writes) do rawset(w[1], w[2], w[3]) end
    end)
    if ok then return end
    for i, w in ipairs(writes) do rawset(w[1], w[2], was[i]) end
    error("the settings were put back as they were", 0)
end

-- == A look on its own ==

-- A look carries colors and where they come from, textures, fonts with their outline and shadow, and the choices in
-- STYLES. Every other setting stays the player's, each opacity too: one at 0 hides its piece. The kind is told by the
-- setting's declared values, else by its default, else by the last word of its name, never by the value a profile has.
-- tests/helpers/profiles_frames.lua sets every setting, uses the look and fails when anything moves, resizes, shows or hides.
local function set(list)
    local t = {}
    for k in list:gmatch("%S+") do t[k] = true end
    return t
end
local WORDS = set("color source texture material font outline brightness saturation ceiling intensity dark")

-- What the name cannot tell: "store:key" or, for every store, "key", and its values where its module declares none.
local STYLES = { preset = true, ["color.preset"] = true, ["auras.borderBuff"] = true, ["auras.borderNoType"] = true, ["icons.hover"] = true, ["castTime.stateInk"] = true, barStops = "stops", unreadFont = "list",
    ["portraits:collection"] = ns.Media.PORTRAIT_COLLECTIONS, ["actionbars:panelColor"] = "color", ["actionbars:tagColor"] = "color", ["actionbars:pageColor"] = "color",
    ["actionbars:style"] = { "lean", "page", "cut", "plain" } }

-- Each of these shows a piece, or brings another opacity.
local NOT = set("plates:targetOutline plates:questSource buffs:edgeSource predict.source unit.texture")
local KINDS = { string = "list", boolean = "switch" }

-- v as spec allows it, or nil.
local function allowed(spec, v)
    if spec ~= "stops" then return ns.Player.Allowed(spec == "name" and "list" or spec, v) end
    local n = type(v) == "table" and type(v.colors) == "table" and ns.Player.Allowed({ lo = 2, hi = 5 }, v.count)
    if not n then return nil end
    local out = { count = n, colors = {} }
    for i = 1, 5 do
        out.colors[i] = ns.Player.Allowed("color", v.colors[i])
        if i <= n and not out.colors[i] then return nil end
    end
    return out
end

-- Whether a look carries setting key of store id, and its value v as the setting takes it. d: its default, spec: its
-- declared values. A value it cannot take is not carried: a list can come from a stranger.
local function carried(id, key, v, d, spec)
    if type(key) ~= "string" or NOT[key] or NOT[id .. ":" .. key] then return false end
    local style = STYLES[key] or STYLES[id .. ":" .. key]
    spec = spec or type(style) ~= "boolean" and style or ns.Player.Allowed("color", d) and "color" or KINDS[type(d)]
    local word = (key:match("(%u?%l+)%d*$") or ""):lower()
    if not spec or not (style or spec == "color" or WORDS[word] or key:find("%.shadow[XY]?$")) then return false end
    if v == nil or v == d then return true, v end
    v = allowed(spec, v)
    return v ~= nil, v
end

-- Store id's defaults, the keys that follow one and the values it declares. Nil for no store PenUltimate UI has.
local function kindOf(id)
    local module = ({ party = ns.Party, raid = ns.Raid, raid10 = ns.Raid, raid20 = ns.Raid, [ns.XPBar.KEY] = ns.XPBar,
        [ns.Threat.KEY] = ns.Threat, [ns.ChatPanel.KEY] = ns.ChatPanel, [ns.MeterDetails.KEY] = ns.MeterDetails })[id]
    if module then return module.DEFAULTS, module.FOLLOW, module.SETTINGS end
    local unit = ns.Player.UNITS[id]
    if unit then
        local t = ns.Player.Tables(unit)
        return t.defaults, t.follow, t.settings
    end
    if type(id) == "string" and id:find(ns.Meter.Key(""), 1, true) == 1 then return ns.Meter.DEFAULTS, ns.Meter.FOLLOW end
    if id == ns.Media.GENERAL_KEY then return ns.Media.GENERAL_DEFAULTS, ns.Media.GENERAL_FOLLOW end
end

-- The stores a module reads as its defaults until the player sets something, so none is one like any other. Another
-- module makes its store at its first use, from what it finds then.
local PLAIN = set("party raid raid10 raid20 " .. ns.Media.GENERAL_KEY)

-- A copy of held's settings, its stores brought up to date by the modules' own steps.
local function upgrade(held)
    local settings = copy(held.settings)
    ns.Former.Keep(settings)
    ns.Former.Bring(settings)
    local whole = { modules = { PenUltimateUI = settings } }
    ns.Windows.Upgrade(whole)
    ns.Tooltips.Upgrade(whole)
    if type(settings.minimap) == "table" then ns.Minimap.Migrate(settings.minimap) end
    if type(settings.druidBars) == "table" then ns.Druid.Migrate(settings.druidBars) end
    settings.instances = tableOr(settings.instances)
    local stores = settings.instances
    if settings.raidSizes ~= 1 and stores.raid then
        stores.raid10, stores.raid20 = stores.raid10 or copy(stores.raid), stores.raid20 or copy(stores.raid)
    end
    settings.raidSizes = 1
    for id, store in next, stores do
        local _, follow = kindOf(id)
        if id == ns.Player.KEY then ns.Player.SizeRule(store) end
        if id == ns.MeterDetails.KEY then ns.MeterDetails.DropCopies(store) end
        if id == ns.Threat.KEY then ns.Threat.DockRule(store, tableOr(held.places.positions)[ns.Layout.MoverKey(id)] ~= nil) end
        if follow then ns.Layout.Migrate(store, follow) end
    end
    return settings
end

-- The settings and places of held in the one form two copies are compared in, whichever build saved each: brought
-- up to date, without what only a filled default put there, so what is left is what the player set.
local function touched(held)
    local settings = upgrade(held)
    settings.comic, settings.start, settings.healers = nil, nil, nil
    local function bare(t, defaults, kept)
        for k, d in pairs(defaults) do
            if not kept(k) and ns.Layout.Alike(t[k], d) then t[k] = nil end
        end
    end
    for family, defaults in pairs(ns.DEFAULTS) do
        local t = settings[family]
        if type(defaults) ~= "table" then
            if t == defaults then settings[family] = nil end
        elseif type(t) == "table" then
            bare(t, defaults, function(k) return ns.Links.Of(family, k) ~= nil end)
            t.schema = nil
            if next(t) == nil then settings[family] = nil end
        end
    end
    for id, store in next, settings.instances do
        local defaults, follow = kindOf(id)
        if defaults then
            local follows = {}
            for _, k in ipairs(follow and follow.keys or {}) do follows[k] = true end
            bare(store, defaults, function(k) return follows[k] end)
            store.schema = nil
            if next(store) == nil then settings.instances[id] = nil end
        end
    end
    return { settings, held.places }
end

-- base with look's look. read(store, side) gives a store as its module reads it, from the settings of side (1 base's, 2
-- the new ones). A setting that stays is written down where it would read differently under the look: its default can
-- come from a setting the look carries.
local function merged(id, base, look, defaults, read, specs)
    local mark = ns.Links.FOLLOW_KEY
    local new, keys, comes = copy(base), {}, {}
    local mine, theirs, marks = tableOr(base[mark]), tableOr(look[mark]), copy(tableOr(base[mark]))
    for _, t in ipairs({ base, look, defaults }) do for k in next, t do keys[k] = true end end
    for k in next, keys do
        local yes, v = carried(id, k, look[k], defaults[k], specs and specs[k])
        if yes then comes[k], new[k], marks[k] = true, copy(v), theirs[k] == true or nil end
    end
    new[mark] = marks
    local was, is = read(copy(base), 1), read(copy(new), 2)
    for k in pairs(defaults) do
        if not comes[k] and not ns.Layout.Same(was[k], is[k]) then new[k], marks[k] = copy(was[k]), mine[k] end
    end
    if next(marks) == nil then new[mark] = nil end
    return new
end

-- The settings of base with the look of look, each { settings, places }.
local function laid(base, look)
    base, look = upgrade(base), upgrade(look)
    local new = copy(base)

    -- A linked setting reads the general store of the settings in use, so each side is read while it is that.

    local mod, sides = ns.mod, { { db = base }, { db = new } }
    local function families()
        for family, defaults in pairs(ns.DEFAULTS) do
            if type(defaults) == "table" then
                local function read(t, side)
                    ns.mod = sides[side]
                    local seen, values = ns.Links.View(family, t, defaults), {}
                    for k in pairs(defaults) do values[k] = seen[k] end
                    return values
                end
                new[family] = merged(family, tableOr(base[family]), tableOr(look[family]), defaults, read)
            end
        end
        for _, name in ipairs(ns.Plates.SETS) do
            local under = { base.plates, new.plates }
            local function read(t, side)
                ns.mod = sides[side]
                return setmetatable(t, { __index = function(_, k)
                    local v = ns.Plates.Linked(t, k, name)
                    if v == nil then v = tableOr(under[side])[k] end
                    return v
                end })
            end
            local store = merged("plates", tableOr(tableOr(base.plates)[name]), tableOr(tableOr(look.plates)[name]), ns.DEFAULTS.plates, read)
            new.plates[name] = next(store) ~= nil and store or nil
        end
    end
    local function store(id)
        local defaults, follow, specs = kindOf(id)
        local from, its = base.instances[id] or PLAIN[id] and {}, look.instances[id]
        if not defaults then return end
        if not from then
            new.instances[id] = copy(its)
            return
        end
        local out = merged(id, from, tableOr(its), defaults, function(t, side)
            ns.mod = sides[side]
            local seen, values = ns.Layout.Fill(t, defaults, follow), {}
            for k in pairs(defaults) do values[k] = seen[k] end
            return values
        end, specs)
        new.instances[id] = (base.instances[id] or next(out) ~= nil) and out or nil
    end
    local general, ids = ns.Media.GENERAL_KEY, {}
    for _, t in ipairs({ base.instances, look.instances }) do for id in next, t do ids[id] = id ~= general or nil end end
    local ok, why = tried(function()
        store(general)
        families()
        for id in next, ids do store(id) end
        return true
    end)
    ns.mod = mod
    if not ok then refuse(why) end
    return new
end

-- == The list ==

-- Whether name can be a profile's, or false and why in a sentence.
function Profiles.ValidName(name)
    if secret(name) or type(name) ~= "string" or name:match("^%s*$") then return false, "Type a name for the profile." end
    if name ~= name:match("^%s*(.-)%s*$") then return false, "A name cannot start or end with a space." end
    if name:find("[%c|]") then return false, "A name cannot hold the | sign." end
    if select(2, name:gsub("[^\128-\191]", "")) > Profiles.MAX_NAME then return false, "A name can have 48 letters at most." end
    return true
end

local function newId() return ("%x.%x"):format(time(), math.random(0, 2147483646)) end

local function named(list, name)
    for id, e in next, list.saved do if e.name == name then return id, e end end
end

-- first, or "first (2)" and on: a name no profile has.
local function freeName(list, first)
    local name, i = first, 2
    while named(list, name) do name, i = first .. " (" .. i .. ")", i + 1 end
    return name
end

-- The saved profiles in a new list, so an edit goes in whole or not at all. The one in use always has an entry. A
-- list that came with a Daylight UI profile can hold a name twice: the later one is shown and saved under another.
local function read(db)
    local p = tableOr(rawget(db, "profiles"))
    local list, ids, seen = { id = p.id or newId(), active = p.active, saved = {} }, {}, {}
    for id, e in next, tableOr(p.saved) do
        if type(e) == "table" and type(e.name) == "string" and (type(e.settings) == "table" or id == p.active) then
            local whole = type(e.settings) == "table"
            list.saved[id] = { name = e.name, kind = e.kind == "full" and "full" or "look", settings = whole and e.settings or nil,
                places = whole and tableOr(e.places) or nil, once = id == p.active and whole and e.once == true or nil }
            ids[#ids + 1] = id
        end
    end
    table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
    for _, id in ipairs(ids) do
        local e = list.saved[id]
        if seen[e.name] then e.name = freeName(list, e.name) end
        seen[e.name] = true
    end
    if list.active == nil or not list.saved[list.active] then

        -- Each read gives the one that is not saved yet the same id.

        list.active = "first"
        while list.saved[list.active] do list.active = list.active .. "." end
        list.saved[list.active] = { name = freeName(list, Profiles.FIRST), kind = "look" }
    end
    return list
end

local function count(list)
    local n = 0
    for _ in next, list.saved do n = n + 1 end
    return n
end

local function live() return ns.mod and type(ns.mod.db) == "table" and ns.mod.db or nil end

-- What this character's last switch replaced, the Daylight UI profile in use, Daylight UI's record of the character and
-- the character's own id. No other shares the id: Daylight UI gives a character with the same first name a copy of the
-- record (DB.AdoptOldKeys).
local function record()
    local me, daylight = Daylight.Character()
    local guid = UnitGUID("player")
    if not me or secret(guid) or guid == nil then return nil end
    local rec = rawget(me, KEY)
    return type(rec) == "table" and rec.guid == guid and rec.back or nil, daylight, me, guid
end

-- back while it is from a switch in this list, else nil.
local function kept(list, back, daylight)
    if type(back) == "table" and back.daylight == daylight and back.list == list.id then return back end
end

-- Entry e as it is saved when it is left with the settings and places of now. When its look alone was used, that goes
-- into its own setup.
local function left(e, now)
    local settings, places = now.settings, now.places
    if e.once then settings, places = laid(e, now), e.places end
    return { name = e.name, kind = e.kind, settings = settings, places = places }
end

-- Where going back puts its settings: the id and name of the profile they were, while it is as it was left. When it was
-- changed since it stays as it is, and they go to a new one: no id, the name free for it, and true.
local function returning(list, back, now)
    local e = list.saved[back.id]
    if e then
        local is, was = back.id == list.active and left(e, now) or e, left(back.entry, back)
        if ns.Layout.Alike(touched(is), touched(was)) then return back.id, e.name end
    end
    return nil, freeName(list, e and e.name or back.entry.name), e ~= nil
end

local GONE = "That profile is gone."
local LOADING = "PenUltimate UI's settings are not ready yet."

-- Runs change(list), which refuses or edits the list and can give more writes, and saves it all.
local function save(db, change)
    local list = read(db)
    local writes = change(list) or {}
    if not Daylight.KeepProfile() then refuse("Close Daylight UI's setup guide first.") end
    writes[#writes + 1] = { db, "profiles", list }
    commit(writes)
    return true
end

-- An edit of the list: true, or false and why. While PenUltimate UI is down nothing is saved, and Daylight.StoodDown says why.
local function edit(change)
    if Daylight.StoodDown() then return false end
    local db = live()
    if not db then return false, LOADING end
    local ok, why = tried(save, db, change)
    return ok or false, why
end

local function found(list, id)
    return list.saved[id] or refuse(GONE)
end

local function free(list, name)
    local ok, why = Profiles.ValidName(name)
    if not ok then refuse(why) end
    if named(list, name) then refuse("There is already a profile with that name.") end
end

-- Adds e to list, and gives its id.
local function add(list, e)
    if count(list) >= Profiles.MAX then refuse("There are " .. Profiles.MAX .. " profiles already. Delete one first.") end
    local id = newId()
    list.saved[id] = e
    return id
end

-- The profiles in name order: { id, name, kind, active, once }. once: a full setup in use by its look alone. Reads only.
function Profiles.List()
    local db = live()
    if not db then return {} end
    local out, list = {}, read(db)
    for id, e in next, list.saved do
        out[#out + 1] = { id = id, name = e.name, kind = e.kind, active = id == list.active, once = e.once }
    end
    table.sort(out, function(a, b)
        local x, y = a.name:lower(), b.name:lower()
        if x ~= y then return x < y end
        return a.name < b.name
    end)
    return out
end

function Profiles.Active()
    for _, p in ipairs(Profiles.List()) do if p.active then return p.name end end
    return Profiles.FIRST
end

-- A new profile with the default look, and the modules and places of now. True and its id, or false and why.
function Profiles.Create(name, kind)
    local id
    local ok, why = edit(function(list)
        free(list, name)
        local now = take(live())
        id = add(list, { name = name, kind = kind == "full" and "full" or "look", places = now.places,
            settings = laid(now, { settings = {}, places = {} }) })
    end)
    return ok, ok and id or why
end

-- A copy of profile from under name. True and its id, or false and why.
function Profiles.Copy(from, name)
    local id
    local ok, why = edit(function(list)
        local e = found(list, from)
        free(list, name)
        e = from == list.active and left(e, take(live())) or e
        id = add(list, { name = name, kind = e.kind, settings = e.settings, places = e.places })
    end)
    return ok, ok and id or why
end

function Profiles.Rename(id, name)
    return edit(function(list)
        local e = found(list, id)
        if e.name ~= name then free(list, name) end
        e.name = name
    end)
end

function Profiles.CanDelete(id)
    local db = live()
    if not db then return false, LOADING end
    local list = read(db)
    if not list.saved[id] then return false, GONE end
    if count(list) == 1 then return false, "The last profile cannot be deleted." end
    if id == list.active then return false, "This profile is in use. Use another one first." end
    return true
end

function Profiles.Delete(id)
    local ok, why = Profiles.CanDelete(id)
    if not ok then return false, why end
    return edit(function(list) list.saved[id] = nil end)
end

-- Changes what using a profile puts in place. What it holds stays.
function Profiles.SetKind(id, kind)
    return edit(function(list) found(list, id).kind = kind == "full" and "full" or "look" end)
end

-- How many modules are on in profile id.
function Profiles.ModulesOn(id)
    local db = live()
    local e = db and read(db).saved[id]
    local settings, n = e and (e.settings or db) or {}, 0
    for family, d in pairs(ns.DEFAULTS) do
        local on = type(d) == "table" and type(settings[family]) == "table" and settings[family].enabled
        if not secret(on) and on == true then n = n + 1 end
    end
    return n
end

-- == Switching ==

-- Turns PenUltimate UI off, saves what is in use into its profile and puts in place what to(list, now, back) gives:
-- the settings, the places, the id of the profile in use then and its entry. Every new table is whole before the first
-- write. PenUltimate UI stays off until the reload, or is back on the next frame when nothing was changed.
local function switch(to)
    if Daylight.StoodDown() then return false end
    if InCombatLockdown() then return false, "You can switch profiles after the fight." end
    if not live() then return false, LOADING end
    local name
    local ok, why = tried(Daylight.StandDown, "switch profiles", function(db)
        return save(db, function(list)
            local back, daylight, me, guid = record()
            if not me then refuse("Your character is not known yet. Try again in a moment.") end
            local now, id = take(db), list.active
            local was = list.saved[id]
            local settings, places, active, e = to(list, now, kept(list, back, daylight))
            list.saved[id] = left(was, now)
            name, list.active, list.saved[active] = e.name, active, e
            local writes = putting(db, settings, places)
            writes[#writes + 1] = { me, KEY, { guid = guid, back = { daylight = daylight, list = list.id, id = id, entry = was,
                settings = now.settings, places = now.places } } }
            return writes
        end)
    end)
    if ok then Daylight.AskReload("PenUltimate UI uses " .. name .. " after a reload. Reload now?") end
    return ok or false, why
end

-- Uses profile id. how "look" takes a full setup's look alone, this once.
function Profiles.Use(id, how)
    local db = live()
    if db and read(db).active == id then return true end
    return switch(function(list, now)
        local e = found(list, id)
        local full = e.kind == "full"
        local once = full and how == "look" or nil
        local entry = { name = e.name, kind = e.kind, once = once, settings = once and e.settings, places = once and e.places }
        if full and not once then return e.settings, e.places, id, entry end
        return laid(now, e), now.places, id, entry
    end)
end

function Profiles.GoBack()
    return switch(function(list, now, back)
        if not back then refuse("There is no switch to go back from.") end
        local id, name = returning(list, back, now)
        local was = back.entry
        return back.settings, back.places, id or newId(), { name = name, kind = id and list.saved[id].kind or was.kind, once = was.once,
            settings = was.settings, places = was.places }
    end)
end

-- Whether there is a switch to go back from.
function Profiles.HasBack()
    local db = live()
    return db ~= nil and kept(read(db), record()) ~= nil
end

-- What going back does, in a few sentences, or nil with nothing to go back to.
function Profiles.BackSays()
    local db = live()
    local list = db and read(db)
    local back = list and kept(list, record())
    if not back then return nil end
    local says, why = tried(function()
        local id, name, changed = returning(list, back, take(db))
        local out = "Go back puts everything as it was just before your last switch, when you used " .. (id and name or back.entry.name) .. "."
        if changed then
            out = out .. " " .. list.saved[back.id].name .. " was changed since. It stays as it is now, and what comes back is saved as " .. name .. "."
        elseif not id then
            out = out .. " That profile is gone, so it is made again as " .. name .. "."
        end
        if back.id ~= list.active then out = out .. " " .. list.saved[list.active].name .. " keeps what you changed in it." end
        return out
    end)
    return says or why
end

-- == /puui, and the addon's names as commands: the settings window, back, or unlock and test mode (Unlock.lua) ==

SLASH_PENULTIMATEUI1 = "/puui"
SLASH_PENULTIMATEUI2 = "/pui"
SLASH_PENULTIMATEUI3 = "/penultimate"
SLASH_PENULTIMATEUI4 = "/pinno"
SLASH_PENULTIMATEUI5 = "/pinnoui"
SLASH_PENULTIMATEUI6 = "/pinline"
SlashCmdList.PENULTIMATEUI = function(text)
    local words = (text or ""):lower():match("^%s*(.-)%s*$"):gsub("%s+", " ")
    if words == "" then return ns.Workspace.Toggle() end
    if words == "setup" then return ns.Setup.Open() end
    if words ~= "back" then return ns.Unlock.Command(words) end
    local says = not Daylight.Import.module and Profiles.BackSays()
    local ok, why = Profiles.GoBack()
    if ok then why = says end
    if why then ns.Say(why, not ok and "warn" or nil) end
end
