local stub = require("stub")
local W = require("raid_world")

-- Every unit frame follows Global appearance (docs/tasks/global-links-units.yaml; D13, D26): each
-- link of the Player, Target, Target of Target, Focus, Pet, Party and the three raid sizes, against
-- the defaults and a stored global value; the live frames; the pages' source tags, Follow global and
-- Reset section; and the raid sizes' and profiles' follow marks. The cast bars' links are
-- test_global_links_casts.lua's.

local SINGLE = { player = "Production", target = "Target", targettarget = "TargetTarget", focus = "Focus", focustarget = "FocusTarget", pet = "Pet", arena = "Arena" }
local RAID = { raid10 = 10, raid20 = 20, raid = 40 }
local IDS = { "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid10", "raid20", "raid" }

local function unit(name, class, isPlayer)
    return { name = name, class = class, isPlayer = isPlayer, health = 64, maxHealth = 100, pct = 64, power = 30, maxPower = 100,
        powerType = 0, powerToken = "MANA", level = 60, reaction = 5, classification = "normal", guid = "Creature-0-" .. name }
end

-- The world with n raid members (none: a party of three), and the single units of o.on running.
local function load(o)
    o = o or {}
    local DUI, ns = W.Load({ raid = o.raid, party = o.party, on = o.raid ~= nil, saved = o.saved })
    stub.units.target, stub.units.focus = unit("Sapper", "WARRIOR", false), unit("Frost", "MAGE", true)
    stub.units.targettarget, stub.units.pet = unit("Briscol", "SHAMAN", true), unit("Dusk", "WARRIOR", false)
    for _, id in ipairs(o.on or {}) do
        ns.Daylight.SetOwn(id .. ".enabled", true)
        ns.Player[SINGLE[id]].Apply()
    end
    return DUI, ns
end

local function read(ns, id)
    if SINGLE[id] then return (ns.Player[SINGLE[id]].Settings()) end
    if id == "party" then return ns.Party.Settings() end
    return ns.Raid.Settings(RAID[id])
end

local function put(ns, id, k, v)
    if SINGLE[id] then return ns.Player[SINGLE[id]].Set(k, v) end
    if id == "party" then return ns.Party.Set(k, v) end
    return ns.Raid.Set(k, v, RAID[id])
end

-- What the page's Use global edits: the store itself.
local function own(ns, id)
    if SINGLE[id] then return (ns.Player[SINGLE[id]].Store()) end
    if id == "party" then return ns.Party.Own() end
    return ns.Raid.Own(RAID[id])
end

local function text(v)
    if type(v) == "table" then return ("%.4f %.4f %.4f"):format(v[1], v[2], v[3]) end
    return type(v) == "number" and ("%.4f"):format(v) or tostring(v)
end

local function setGlobal(ns, g, v)
    T.truthy(ns.Links.SetGlobal(g, v), g)
    ns.Links.Changed(g)
end

-- A value of global key g that is no module's default, and another one.
local function values(ns, g)
    local spec = ns.Links.GLOBAL[g].spec
    if spec == "color" then return { 0.9, 0.1, 0.2 }, { 0.2, 0.8, 0.1 } end
    if spec == "switch" then return false, true end
    if spec.lo then return 0.35 * spec.hi, 0 end
    return "smooth", "grain"
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "", "no Lua error") end

local function each(ns, fn)
    for _, id in ipairs(IDS) do
        for k in pairs(ns.Links.MAP[id]) do
            local g = ns.Links.Of(id, k)
            if g:find("^unit%.") then fn(id, k, g, id .. " " .. k) end
        end
    end
end

local function eachGlobal(ns, fn)
    for g, def in pairs(ns.Links.GLOBAL) do
        if g:find("^unit%.") then fn(g, def) end
    end
end

-- == The table ==

T.test("global links: every unit frame links every global key it draws", function()
    local _, ns = load()
    for _, id in ipairs(IDS) do
        local has = {}
        for k in pairs(ns.Links.MAP[id]) do has[(ns.Links.Of(id, k))] = k end
        eachGlobal(ns, function(g)
            local tile = id == "party" or RAID[id]
            local flash = g:find("[Ff]lash$") or g:find("hitColor$") or g:find("healColor$")
            local none = flash and (tile or id:find("target$") and id ~= "target") or tile and g == "unit.texture"
            T.eq(has[g] == nil, none and true or false, id .. " " .. g)
        end)
    end
end)

T.test("global links: a link is calibrated exactly while the module's default differs from the global one", function()
    local _, ns = load()
    local looks = { "C", "E", "A", "B", "D", "porcelain" }
    local n = 0
    for _, look in ipairs(looks) do
        for id in pairs(SINGLE) do T.truthy(put(ns, id, "power.look", look), id) end
        each(ns, function(id, k, g, what)
            local st = read(ns, id)
            local differs = text(st[k]) ~= text(ns.Links.Global(g))
            T.eq(ns.Links.Calibrated(id, st, k), differs, what .. " under " .. look)
            n = n + 1
        end)
    end
    T.eq(n, #looks * (5 * 12 + 2 * 8 + 4 * 7), "every link looked at")
end)

T.test("global links: with no global stored, and with each stored at its default, every setting reads as with no links", function()
    local _, ns = load()
    local function all()
        local out = {}
        for _, id in ipairs(IDS) do
            local st, defaults = read(ns, id), nil
            if SINGLE[id] then
                defaults = ns.Player.Tables(ns.Player[SINGLE[id]].description).defaults
            else
                defaults = id == "party" and ns.Party.DEFAULTS or ns.Raid.DEFAULTS
            end
            for k in pairs(defaults) do
                local v = st[k]
                out[id .. " " .. k] = type(v) == "table" and type(v[1]) == "number" and text(v) or type(v) ~= "table" and text(v) or nil
            end
        end
        return out
    end
    local function same(a, b, what)
        for k in pairs(a) do if a[k] ~= b[k] then error(what .. ": " .. k .. " " .. a[k] .. " | " .. tostring(b[k])) end end
    end
    local now = all()
    local maps = {}
    for id, map in pairs(ns.Links.MAP) do
        maps[id] = {}
        for k, e in pairs(map) do maps[id][k] = e end
        for k in pairs(maps[id]) do map[k] = nil end
    end
    local without = all()
    for id, map in pairs(maps) do for k, e in pairs(map) do ns.Links.MAP[id][k] = e end end
    same(without, now, "no global stored")
    eachGlobal(ns, function(g) setGlobal(ns, g, ns.Links.Global(g)) end)
    same(without, all(), "each at its default")
end)

-- == A stored global value ==

T.test("global links: a shared key follows, a calibrated one waits for Use global, a local value wins, false and 0 too", function()
    local _, ns = load()
    local L = ns.Links
    for id in pairs(SINGLE) do put(ns, id, "power.look", "E") end
    local before = {}
    each(ns, function(id, k, _, what) before[what] = text(read(ns, id)[k]) end)
    eachGlobal(ns, function(g) setGlobal(ns, g, (values(ns, g))) end)
    each(ns, function(id, k, g, what)
        local v, other = values(ns, g)
        local st = read(ns, id)
        if L.Calibrated(id, st, k) then
            T.eq(text(st[k]), before[what], what .. " keeps its own default")
            T.eq(L.Source(id, st, k), "local", what)
        else
            T.eq(text(st[k]), text(v), what .. " follows")
            T.eq(L.Source(id, st, k), "global", what)
        end
        T.isnil(rawget(st, k), what .. " has nothing of its own")

        T.truthy(put(ns, id, k, other), what)
        T.eq(text(read(ns, id)[k]), text(other), what .. " keeps its own value")
        T.eq(L.Source(id, read(ns, id), k), "local", what)

        T.truthy(L.UseGlobal(id, own(ns, id), k, function(key) return put(ns, id, key, nil) end), what)
        T.eq(text(read(ns, id)[k]), text(v), what .. " follows after Use global")
        T.eq(L.Source(id, read(ns, id), k), "global", what)
    end)
    clean()
end)

T.test("global links: a group's state fills follow its well's global value until set", function()
    local _, ns = load()
    local red, green = { 0.9, 0.1, 0.1 }, { 0.1, 0.9, 0.1 }
    setGlobal(ns, "unit.healthWell", red)
    for _, id in ipairs({ "party", "raid10", "raid20", "raid" }) do
        T.eq(text(read(ns, id)["state.dead.color"]), text(red), id .. " the dead fill is the well")
        put(ns, id, "state.dead.color", green)
        T.eq(text(read(ns, id)["state.dead.color"]), text(green), id .. " its own")
        T.eq(text(read(ns, id)["state.ghost.color"]), text(red), id .. " the ghost fill still follows")
    end
end)

T.test("global links: a border as thick as the global one can be is each group page's own to set", function()
    local _, ns = load()
    local hi = ns.Links.GLOBAL["unit.healthBorderWidth"].spec.hi
    for _, id in ipairs({ "party", "raid10", "raid20", "raid" }) do
        put(ns, id, "rim.size", hi)
        T.eq(read(ns, id)["rim.size"], hi, id)
    end
end)

-- == The live frames ==

local function bloom(f)
    local m = f.health.material
    if not (m.bloom.on and m.bloom.pool[1]:IsShown()) then return 0 end
    return select(4, m.bloom.pool[1]:GetVertexColor())
end

T.test("global links: a global edit repaints every running single frame at once, in a fight too", function()
    local _, ns = load({ on = { "player", "target", "targettarget", "focus", "focustarget", "pet", "arena" } })
    local reset = {}
    if os.getenv("PENULTIMATEUI_GAME") == "retail" then SINGLE.arena = nil end      -- Daylight UI's arena frames stay on retail
    for id, name in pairs(SINGLE) do
        T.truthy(ns.Player[name].Running(), id .. " runs")
        reset[id] = function(k) return ns.Player[name].Reset(k) end
        T.truthy(ns.Links.UseGlobal(id, own(ns, id), "bloom.alpha", reset[id]))
    end
    for _, fight in ipairs({ false, true }) do
        if fight then stub.EnterCombat() end
        for _, v in ipairs({ 0.2, 0.9 }) do
            setGlobal(ns, "unit.bloom", v)
            for id, name in pairs(SINGLE) do
                T.near(bloom(ns.Player[name].Frame()), v, 1e-6, id .. (fight and " in a fight" or ""))
            end
        end
    end
    stub.LeaveCombat()
    ns.Player.Focus.Set("bloom.alpha", 0.4)
    setGlobal(ns, "unit.bloom", 0.6)
    T.near(bloom(ns.Player.Focus.Frame()), 0.4, 1e-6, "its own value stays")
    clean()
end)

T.test("global links: a global edit draws the party at once and, in a fight, when it ends", function()
    local _, ns = load({ party = true })
    local tile = ns.Party.Tile(1)
    T.near(bloom(tile.Frame()), ns.Party.DEFAULTS["bloom.alpha"], 1e-6)
    setGlobal(ns, "unit.bloom", 0.2)
    T.near(bloom(tile.Frame()), 0.2, 1e-6, "at once")
    stub.EnterCombat()
    setGlobal(ns, "unit.bloom", 0.8)
    T.near(bloom(tile.Frame()), 0.2, 1e-6, "the party's own rule: it waits")
    stub.LeaveCombat()
    T.near(bloom(tile.Frame()), 0.8, 1e-6, "the fight over")
    ns.Party.Set("bloom.alpha", 0.3)
    local applied, was = 0, ns.Party.Apply
    ns.Party.Apply = function() applied = applied + 1 end
    setGlobal(ns, "unit.bloom", 0.5)
    ns.Party.Apply = was
    T.eq(applied, 0, "a value of its own: nothing to draw")
    clean()
end)

T.test("global links: a party percent that follows has the shared value color on every class, a light fill's too", function()
    local _, ns = load({ party = true })
    local blue = { 0.1, 0.2, 0.9 }
    stub.units.party1 = W.Member("Briscol", "MAGE", 95)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    setGlobal(ns, "text.value", blue)
    T.truthy(ns.Links.UseGlobal("party", ns.Party.Own(), "percent.color", function(k) return ns.Party.Set(k, nil) end))
    for i = 1, 2 do T.eq(text({ ns.Party.Tile(i).Frame().text.percent:GetTextColor() }), text(blue), "member " .. i) end
    clean()
end)

T.test("global links: a global edit draws the live raid's size, and no other size", function()
    local _, ns = load({ raid = 15 })
    local R = ns.Raid
    local live = R.LiveSize()
    local other = live == 10 and 40 or 10
    local function well(i) return R.Tile(i).Frame().material.well end
    setGlobal(ns, "unit.healthWell", { 0.9, 0.1, 0.1 })
    T.eq(text(well(1)), text({ 0.9, 0.1, 0.1 }))
    R.Set("well.color", { 0.1, 0.1, 0.9 }, live)
    setGlobal(ns, "unit.healthWell", { 0.1, 0.9, 0.1 })
    T.eq(text(well(1)), text({ 0.1, 0.1, 0.9 }), "the live size has its own")
    T.eq(text(R.Settings(other)["well.color"]), text({ 0.1, 0.9, 0.1 }), "another size follows")
    clean()
end)

-- == The pages ==

local PAGES = { { "target", 2 }, { "targettarget", 4 }, { "focus", 5 }, { "pet", 3 }, { "party", 5 }, { "raid", 4 } }

local function controls(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do if type(c) == "table" and c.o then out[#out + 1] = c end end
    end
    return out
end

-- The rows with a source tag, but those of the body a single frame does not draw.
local function linkedRows(win)
    local out = {}
    for _, c in ipairs(controls(win)) do
        local o = c.o
        local other = o.disabled and o.disabled() and o.reason and (o.reason() or ""):find("Porcelain body", 1, true)
        if o.source and o.source.state() and not other then out[#out + 1] = c end
    end
    return out
end

local function press(b) b.hit:GetScript("OnClick")(b.hit) end

T.test("global links: Reset section leaves every row of its tab at the default, Follow global only the linked ones", function()
    local _, ns = load()
    ns.Raid.SetEditing(20)
    for _, p in ipairs(PAGES) do
        local id, tabs = p[1], 0
        ns.Workspace.Open(id)
        local win = ns.Workspace.Window()
        for i = 1, #T.sections(win) do
            ns.Workspace.SelectTab(i)
            local acts = win.pageTab.actions
            if acts then
                tabs = tabs + 1
                local what = id .. " " .. win.pageTab.label
                local store = id == "raid" and "raid20" or id
                local settings = SINGLE[id] and ns.Player.Tables(ns.Player[SINGLE[id]].description).settings
                    or id == "party" and ns.Party.SETTINGS or ns.Raid.SETTINGS
                local tables = own(ns, store)
                for k, spec in pairs(settings) do
                    local v
                    if spec == "switch" then v = read(ns, store)[k] ~= true
                    elseif spec == "color" then v = { 0.3, 0.6, 0.1 }
                    elseif type(spec) == "table" and spec.lo then v = spec.lo + (spec.hi - spec.lo) * 0.3 end
                    if v ~= nil and k ~= "architecture" then rawset(tables, k, v) end
                end
                if not SINGLE[id] then (id == "party" and ns.Party.Redraw or ns.Raid.Redraw)(20) end
                T.truthy(win.actions.follow.frame:IsShown() and win.actions.reset.frame:IsShown(), what .. ": both in the footer")

                local tagged = 0
                press(win.actions.follow)
                stub.RunTimers()
                for _, c in ipairs(linkedRows(win)) do
                    tagged = tagged + 1
                    T.eq(c.o.source.state(), "global", what .. ": " .. tostring(c.o.label))
                    local rests = c.o.disabled and c.o.disabled() or c.o.hidden and c.o.hidden()
                    T.truthy(c.src and (rests or c.src.frame:IsShown()), what .. ": its tag, " .. tostring(c.o.label))
                end
                T.truthy(tagged > 0, what .. " has linked rows")
                press(win.actions.reset)

                -- The Target's Appearance page has colors no section holds, and a Cast bar page the bar's fade and
                -- Daylight UI's own settings.

                local cast = win.pageTab.id == "cast"
                for _, c in ipairs((id ~= "target" or cast) and controls(win) or {}) do
                    local r = c.o.reset
                    if type(r) == "table" and c.o.label ~= "Raid size" and not c.o.fade and not c.o.daylight then T.truthy(r.isDefault(), what .. ": " .. tostring(c.o.label)) end
                end
                for _, sec in ipairs(ns.Links.Sections(store, cast and "cast" or { "health", "rail", "power", "text" })) do
                    for _, k in ipairs(id == "target" and sec.keys or {}) do T.isnil(rawget(own(ns, store), k), what .. " " .. k) end
                end
                for k in pairs(rawget(own(ns, store), ns.Links.FOLLOW_KEY) or {}) do
                    T.falsy(cast or not k:find("^cast"), what .. ": a mark left, " .. k)
                end
                T.truthy(rawget(own(ns, store), SINGLE[id] and "w" or "width") ~= nil, what .. ": another tab's setting stays")
            end
        end
        T.eq(tabs, p[2], id .. ": tabs with the two actions")
        ns.Workspace.Close()
    end
    clean()
end)

T.test("global links: every linked key of a page has one tagged row; Use global on it follows", function()
    local _, ns = load()
    ns.Raid.SetEditing(40)
    setGlobal(ns, "unit.bloom", 0.35)
    for _, p in ipairs(PAGES) do
        local id, tagged, bloomed = p[1], 0, nil
        ns.Workspace.Open(id)
        local win = ns.Workspace.Window()
        for i = 1, #T.sections(win) do
            ns.Workspace.SelectTab(i)
            for _, c in ipairs(win.pageTab.id ~= "cast" and linkedRows(win) or {}) do
                tagged = tagged + 1
                if tostring(c.o.label):find("^Bloom opacity") then
                    put(ns, id, "bloom.alpha", 0.8)
                    ns.Workspace.Refresh()
                    T.eq(c.o.source.state(), "local", id)
                    c.src.frame:GetScript("OnClick")(c.src.frame)
                    T.eq(c.o.source.state(), "global", id)
                    bloomed = read(ns, id)["bloom.alpha"]
                end
            end
        end
        local n = 0
        each(ns, function(of) if of == id then n = n + 1 end end)

        -- A text's rows too. The Target's page shows one bar text's at a time.

        for k in pairs(ns.Links.MAP[id]) do
            local bar = id == "target" and k:match("^(%w+)%.")
            local shown = not bar or bar == "rail" or bar == "name"
            if ns.Links.Of(id, k):find("^text%.") and shown then n = n + 1 end
        end
        T.eq(tagged, n, id .. ": a tag for each link")
        T.eq(bloomed, 0.35, id .. ": the bloom follows")
        ns.Workspace.Close()
    end
    clean()
end)

T.test("global links: opening the pages stores nothing", function()
    local _, ns = load()
    local function count()
        local n = 0
        for id in pairs(ns.mod.db.instances or {}) do if id ~= "workspace" then n = n + 1 end end
        return n
    end
    local before = count()
    for _, p in ipairs(PAGES) do
        ns.Workspace.Open(p[1])
        for i = 1, #T.sections(ns.Workspace.Window()) do ns.Workspace.SelectTab(i) end
    end
    ns.Workspace.Close()
    T.eq(count(), before)
end)

-- == Raid sizes and profiles ==

local function follow(ns, n, k)
    local id = ns.Raid.StoreKey(n)
    T.truthy(ns.Links.UseGlobal(id, ns.Raid.Own(n), k, function(key) return ns.Raid.Set(key, nil, n) end))
end

T.test("global links: a raid size's follow marks go with Copy from, end with Reset this size, and touch no other size", function()
    local _, ns = load()
    local R = ns.Raid
    setGlobal(ns, "unit.healthBorderWidth", 6)
    local d = R.DEFAULTS["rim.size"]
    follow(ns, 10, "rim.size")
    T.eq(R.Settings(10)["rim.size"], 6)
    T.eq(R.Settings(20)["rim.size"], d)
    T.eq(R.Settings(40)["rim.size"], d)
    T.truthy(R.Copy(10, 40))
    T.eq(R.Settings(40)["rim.size"], 6, "copied")
    T.truthy(R.Reset(10))
    T.eq(R.Settings(10)["rim.size"], d, "reset")
    T.eq(R.Settings(40)["rim.size"], 6, "the copy is its own")
end)

T.test("global links: the first write that splits the raid sizes hands on the follow marks", function()
    local _, ns = load()
    local R = ns.Raid
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.raid = { ["bloom.softness"] = 3, globalFollow = { ["rim.size"] = true } }
    ns.mod.db.raidSizes = nil
    setGlobal(ns, "unit.healthBorderWidth", 6)
    for _, n in ipairs(R.SIZES) do T.eq(R.Settings(n)["rim.size"], 6, "before, " .. n) end
    R.Set("width", 80, 20)
    for _, n in ipairs(R.SIZES) do
        T.eq(R.Settings(n)["rim.size"], 6, "after, " .. n)
        T.truthy(R.Own(n).globalFollow["rim.size"], "its own mark, " .. n)
    end
    T.truthy(R.Own(10).globalFollow ~= R.Own(40).globalFollow, "no table shared")
end)

T.test("global links: a switch of profile reads the other profile's global values", function()
    local _, ns = load()
    setGlobal(ns, "unit.healthWell", { 0.9, 0.1, 0.1 })
    local party, raid = ns.Party.Settings(), ns.Raid.Settings(20)
    local other = {}
    for k, v in pairs(ns.mod.db) do other[k] = v end
    other.instances = {}
    ns.mod.db = other
    T.truthy(ns.Party.Settings() ~= party and ns.Raid.Settings(20) ~= raid, "new views, so a preview draws again")
    T.eq(text(ns.Party.Settings()["well.color"]), text(ns.Party.DEFAULTS["well.color"]))
end)

T.test("global links: a protected follow set or global value is never compared; the group keeps its own defaults", function()
    local _, ns = load()
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.raid20 = { globalFollow = stub.Secret({ ["rim.size"] = true }) }
    ns.mod.db.raidSizes = 1
    setGlobal(ns, "unit.healthBorderWidth", 6)
    T.eq(ns.Raid.Settings(20)["rim.size"], ns.Raid.DEFAULTS["rim.size"])
    T.falsy(ns.Links.UseGlobal("raid20", ns.Raid.Own(20), "rim.size", function(k) return ns.Raid.Set(k, nil, 20) end), "refused")
    ns.mod.db.instances.general["unit.healthWell"] = stub.Secret({ 1, 0, 0 })
    T.eq(text(ns.Party.Settings()["well.color"]), text(ns.Party.DEFAULTS["well.color"]))
    clean()
end)

T.test("global links: a profile's look brings its global values and follow marks to every frame", function()
    local PW = require("profiles_world")
    local DUI, ns = PW.fresh()
    ns.Profiles.Copy(PW.id(ns, "Default"), "Look")
    local settings = select(2, PW.id(ns, "Look")).settings
    settings.instances.general = settings.instances.general or {}
    settings.instances.general["unit.healthWell"], settings.instances.general["text.value"] = { 0.9, 0.1, 0.1 }, { 0.1, 0.1, 0.9 }
    settings.instances.raid20 = { globalFollow = { ["percent.color"] = true } }
    DUI, ns = PW.use(DUI, ns, "Look")
    for _, id in ipairs(IDS) do
        local k = SINGLE[id] and "missing.color" or "well.color"
        T.eq(text(read(ns, id)[k]), text({ 0.9, 0.1, 0.1 }), id)
        T.isnil(rawget(read(ns, id), k), id .. ": nothing written down")
    end
    T.eq(text(ns.Raid.Settings(20)["percent.color"]), text({ 0.1, 0.1, 0.9 }), "the marked size follows")
    T.eq(text(ns.Raid.Settings(10)["percent.color"]), text(ns.Raid.DEFAULTS["percent.color"]), "an unmarked one keeps its own")
    clean()
end)

T.test("global links: the Party and Raid previews draw a global value changed while their frames are off", function()
    local _, ns = load()
    for i, v in ipairs({ { 0.9, 0.1, 0.1 }, { 0.1, 0.9, 0.1 } }) do
        setGlobal(ns, "unit.healthWell", v)
        for _, id in ipairs({ "party", "raid" }) do
            ns.Workspace.Open(id)
            local g = ns.Workspace.PreviewOf().group
            T.eq(text(g.Subject().Frame().material.well), text(v), id .. " " .. i)
            ns.Workspace.Close()
        end
    end
    clean()
end)
