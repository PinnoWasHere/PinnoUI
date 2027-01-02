local stub = require("stub")

-- The shared layout primitive (PenUltimateUI/Look/Layout.lua): instance settings by stable id, px at
-- a local scale, Daylight UI movers, and the watch that re-lays a component out.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true })
    return DUI, ns
end

T.test("layout: an instance's settings are kept by id, filled once, reset by group", function()
    local _, ns = load()
    local L = ns.Layout
    local s, new = L.Store("thing.a")
    T.truthy(new, "made")
    L.Fill(s, { w = 100, list = { 1, 2 } })
    s.w = 250
    local again, made = L.Store("thing.a")
    T.eq(again, s, "the same table")
    T.falsy(made)
    L.Fill(again, { w = 100, h = 50 })
    T.eq(again.w, 250, "filled keys stay")
    T.eq(again.h, 50, "missing keys are filled")
    again.list[1] = 9
    L.Reset(again, { w = 100, list = { 1, 2 } }, { "list" })
    T.eq(again.list[1], 1, "reset copies the default")
    T.eq(again.w, 250, "other groups untouched")
    T.truthy(ns.mod.db.instances["thing.a"] == again, "saved in the module's settings")
end)

T.test("layout: a peek returns an instance's saved settings, or nil, and creates nothing", function()
    local _, ns = load()
    local L = ns.Layout
    local before = ns.mod.db.instances
    T.isnil(L.Peek("thing.p"), "nothing saved: nil")
    T.isnil(ns.mod.db.instances and ns.mod.db.instances["thing.p"], "and no store made")
    T.truthy(ns.mod.db.instances == before, "the instances table is left as it was")
    local s = L.Store("thing.p")
    T.truthy(L.Peek("thing.p") == s, "the saved table itself")
    local mod = ns.mod
    ns.mod = {}
    T.isnil(L.Peek("thing.p"), "before PenUltimate UI's settings exist: nil")
    T.isnil(ns.mod.db, "and nothing made")
    ns.mod = mod
end)

-- == Touched values (ledger 1.9q) ==

local DEF = { w = 100, glow = 0.35, tone = 0.8, ink = { 0.9, 0.9, 0.9 } }
local FOLLOW = { keys = { "glow", "tone", "ink" }, filled = { glow = 0.35, tone = 0.8, ink = { 0.9, 0.9, 0.9 } } }

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deepCopy(x) end
    return t
end

T.test("layout: an untouched followed key is not stored and reads the current default", function()
    local _, ns = load()
    local L = ns.Layout
    local s = L.Fill(L.Store("thing.t"), DEF, FOLLOW)
    T.eq(s.w, 100, "other keys are filled as before")
    T.isnil(rawget(s, "glow"), "followed keys are not written")
    T.isnil(rawget(s, "ink"))
    T.eq(s.glow, 0.35, "read through the default")
    T.eq(s.ink[1], 0.9)
    T.falsy(L.Touched(s, "glow"))
    T.truthy(L.Follows(s, "glow"))
    T.falsy(L.Follows(s, "w"))
    T.eq(s.schema, L.SCHEMA, "a new store starts at the schema")
    local def = { w = 100, glow = 0.35, tone = 0.8, ink = { 0.9, 0.9, 0.9 } }
    local t = L.Fill(L.Store("thing.u"), def, FOLLOW)
    def.glow, def.ink = 0, { 1, 0, 0 }
    T.eq(t.glow, 0, "a changed default reaches an untouched key")
    T.eq(t.ink[2], 0, "a replaced table default too")
    t.ink[2] = 0.5
    T.eq(def.ink[2], 0, "a caller cannot change the code's default through the store")
end)

T.test("layout: a value the player sets is stored and read back, even the default's own", function()
    local _, ns = load()
    local L = ns.Layout
    local def = deepCopy(DEF)
    local s = L.Fill(L.Store("thing.v"), def, FOLLOW)
    s.glow = 0.5
    s.tone = 0.8
    T.eq(rawget(s, "glow"), 0.5, "stored")
    T.eq(s.glow, 0.5, "read back")
    T.truthy(L.Touched(s, "tone"), "a chosen value equal to the default is still touched")
    def.tone = 0.6
    T.eq(s.tone, 0.8, "a touched value keeps the player's value when the default changes")
    L.Fill(s, def, FOLLOW)
    T.eq(s.glow, 0.5, "a later fill keeps it")
    T.eq(s.tone, 0.8)
end)

T.test("layout: migration of a store holding every filled default leaves nothing stored", function()
    local _, ns = load()
    local L = ns.Layout
    ns.mod.db.instances = { ["thing.m"] = { w = 240, glow = 0.35, tone = 0.8, ink = { 0.9, 0.9, 0.9 }, inherited = true } }
    local s = L.Fill(L.Store("thing.m"), DEF, FOLLOW)
    T.isnil(rawget(s, "glow"))
    T.isnil(rawget(s, "tone"))
    T.isnil(rawget(s, "ink"))
    T.eq(s.w, 240, "a key outside the followed set is untouched")
    T.eq(s.inherited, true)
    T.eq(s.schema, L.SCHEMA, "the schema is recorded")
    T.eq(s.glow, 0.35, "the same values read through the defaults")
    T.eq(s.ink[3], 0.9)
end)

T.test("layout: migration keeps every changed value exactly and drops only the filled ones", function()
    local _, ns = load()
    local L = ns.Layout
    ns.mod.db.instances = { ["thing.c"] = { w = 100, glow = 0.6, tone = 0.8, ink = { 0.9, 0.9, 0.8 } } }
    local s = L.Fill(L.Store("thing.c"), DEF, FOLLOW)
    T.eq(rawget(s, "glow"), 0.6, "changed number kept")
    T.isnil(rawget(s, "tone"), "filled number dropped")
    local ink = rawget(s, "ink")
    T.truthy(ink and ink[1] == 0.9 and ink[2] == 0.9 and ink[3] == 0.8, "changed color kept as it was")
    local extra = { w = 100, ink = { 0.9, 0.9, 0.9, 0.5 } }
    ns.mod.db.instances["thing.d"] = extra
    L.Fill(L.Store("thing.d"), DEF, FOLLOW)
    T.truthy(rawget(extra, "ink") and extra.ink[4] == 0.5, "a color with a part the filled one lacks is kept")
end)

T.test("layout: migration on a clean profile and on a missing store is safe", function()
    local _, ns = load()
    local L = ns.Layout
    ns.mod.db.instances = nil
    local s, new = L.Store("thing.n")
    T.truthy(new)
    L.Fill(s, DEF, FOLLOW)
    T.eq(s.schema, L.SCHEMA)
    T.eq(s.glow, 0.35)
    ns.mod.db = nil
    T.isnil(L.Store("thing.n"), "no module settings: no store")
end)

T.test("layout: a second migration is a no-op and never drops a value chosen after the first", function()
    local _, ns = load()
    local L = ns.Layout
    ns.mod.db.instances = { ["thing.r"] = { glow = 0.35, tone = 0.5 } }
    local s = L.Fill(L.Store("thing.r"), DEF, FOLLOW)
    T.isnil(rawget(s, "glow"))
    s.glow = 0.35
    L.Fill(L.Store("thing.r"), DEF, FOLLOW)
    L.Migrate(s, FOLLOW)
    T.eq(rawget(s, "glow"), 0.35, "chosen after the migration: kept")
    T.eq(rawget(s, "tone"), 0.5)
    T.eq(s.schema, L.SCHEMA)
end)

T.test("layout: a copied profile keeps the player's values and does not migrate again", function()
    local _, ns = load()
    local L = ns.Layout
    ns.mod.db.instances = { ["thing.p"] = { glow = 0.35, tone = 0.5 } }
    local s = L.Fill(L.Store("thing.p"), DEF, FOLLOW)
    s.glow = 0.35
    -- Daylight UI copies a profile key by key (DB.Copy): the metatable stays behind.
    local copied = deepCopy(ns.mod.db)
    T.isnil(getmetatable(copied.instances["thing.p"]))
    ns.mod.db = copied
    local c = L.Fill(L.Store("thing.p"), DEF, FOLLOW)
    T.truthy(c ~= s, "the copy's own store")
    T.eq(rawget(c, "glow"), 0.35, "a touched value equal to the default survives the copy")
    T.eq(rawget(c, "tone"), 0.5)
    T.isnil(rawget(c, "ink"))
    T.eq(c.ink[1], 0.9, "untouched keys follow the defaults in the copy too")
    -- A profile copied before it ever migrated migrates on its own when it is used.
    ns.mod.db = { instances = { ["thing.p"] = { glow = 0.35, tone = 0.8 } } }
    local old = L.Fill(L.Store("thing.p"), DEF, FOLLOW)
    T.isnil(rawget(old, "glow"))
    T.isnil(rawget(old, "tone"))
end)

T.test("layout: step 9 removes retired keys from a store at schema 8, whatever they hold, and only them", function()
    local _, ns = load()
    local L = ns.Layout
    local follow = { keys = { "glow" }, retired = { "spine", "pad" } }
    local s = { schema = 8, w = 300, spine = 999, pad = 16, glow = 0.35 }
    L.Migrate(s, follow)
    T.isnil(rawget(s, "spine"), "a retired key at another value is removed")
    T.isnil(rawget(s, "pad"), "and one at the old default")
    T.eq(s.w, 300, "an unretired key stays")
    T.eq(s.glow, 0.35, "a stored followed key stays: step 1 has run")
    T.eq(s.schema, L.SCHEMA)
    s.pad = 20
    L.Migrate(s, follow)
    T.eq(s.pad, 20, "a store at the schema is not migrated again")
end)

T.test("layout: step 10 removes retired keys from a store at schema 9, whatever they hold, and only them", function()
    local _, ns = load()
    local L = ns.Layout
    T.eq(L.SCHEMA, 13)
    local follow = { keys = { "font" }, retired = { "textSize" } }
    local s = { schema = 9, w = 300, h = 12, textSize = 11, font = "Pinline450", home = { x = 5, y = -200 } }
    L.Migrate(s, follow)
    T.isnil(rawget(s, "textSize"), "the retired key is removed")
    T.eq(table.concat({ s.w, s.h, s.font, s.home.x, s.home.y }, ","), "300,12,Pinline450,5,-200", "the rest stays")
    T.eq(s.schema, L.SCHEMA)
    s.textSize = 14
    L.Migrate(s, follow)
    T.eq(s.textSize, 14, "a store at the schema is not migrated again")
end)

T.test("layout: the Settings window's store at first use saves none of the framework internals", function()
    local _, ns = load()
    local L, W = ns.Layout, ns.Workspace
    local s = L.Fill(L.Store(W.KEY), W.DEFAULTS, W.FOLLOW)
    for _, k in ipairs({ "spine", "title", "tabs", "specimen", "footer", "pad", "font" }) do
        T.isnil(rawget(s, k), k .. " is not saved")
        T.isnil(s[k], k .. " is not read through the store either")
    end
    T.eq(s.w .. "x" .. s.h, "1289x912")
    T.eq(s.schema, L.SCHEMA)
end)

T.test("layout: a meter store at schema 8 keeps every key through steps 9 and 10", function()
    local _, ns = load()
    local L = ns.Layout
    local saved = { schema = 8, w = 318, h = 227, rowHeight = 30, rowGap = 4, material = "Flat", font = "Pinline450",
        titleFont = "general", textSize = 15, rank = false, background = 0.5 }
    local s = deepCopy(saved)
    L.Fill(s, ns.Meter.DEFAULTS, ns.Meter.FOLLOW)
    for k, v in pairs(saved) do
        if k ~= "schema" then T.eq(rawget(s, k), v, k .. " kept") end
    end
    T.eq(s.schema, L.SCHEMA, "only the schema mark moves")
end)

T.test("layout: a reset of a followed key clears the stored value so it follows the default", function()
    local _, ns = load()
    local L = ns.Layout
    local def = deepCopy(DEF)
    local s = L.Fill(L.Store("thing.z"), def, FOLLOW)
    s.glow, s.w = 0.9, 300
    L.Reset(s, def, { "glow", "w" })
    T.isnil(rawget(s, "glow"), "cleared")
    T.falsy(L.Touched(s, "glow"))
    T.eq(s.w, 100, "an unfollowed key is set back to its default as before")
    def.glow = 0.1
    T.eq(s.glow, 0.1, "and it follows a later default")
end)

T.test("layout: px at a local scale are whole and computed from the stored value", function()
    local _, ns = load()
    local L = ns.Layout
    T.eq(L.Px(18, 1), 18)
    T.eq(L.Px(18, 1.25), 23)
    T.eq(L.Px(2, 0.7), 1)
    T.eq(L.Px(0, 2), 0)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetScale(1.5)
    T.eq(L.Scale(f), 1.5, "the frame's scale over UIParent's")
end)

T.test("layout: a mover registers once with Daylight UI and its placement re-lays out", function()
    local _, ns = load()
    local L = ns.Layout
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(10, 10)
    T.truthy(L.Mover(f, "thing.b", "Thing", { x = 10, y = -20 }), "registered")
    T.truthy(L.Mover(f, "thing.b", "Thing"), "a second call is a no-op")
    local n = 0
    L.Watch("thing.b", function() n = n + 1 end)
    ns.DUI.Fire("MoverApplied", L.MoverKey("thing.b"))
    ns.DUI.Fire("MoverApplied", L.MoverKey("other"))
    T.eq(n, 1, "only its own key")
    stub.FireEvent("UI_SCALE_CHANGED")
    T.eq(n, 2, "a UI scale change re-lays out every component")
end)

T.test("layout: M2 after opt-out a placed mover runs no component layout", function()
    local DUI, ns = load()
    -- Daylight UI's info panel with its XP bar on, for the stand-in.
    local xp = { ["xp.enabled"] = true }
    local info, getModule, get, set, setting = { enabled = true, db = {}, ns = {} }, DUI.GetModule, DUI.Get, DUI.Set, DUI.API.GetSetting
    DUI.GetModule = function(self, name) if name == "InfoPanel" then return info end return getModule(self, name) end
    DUI.Get = function(self, scope, path) if scope == "InfoPanel" then return xp[path] end return get(self, scope, path) end
    DUI.API.GetSetting = function(scope, path) if scope == "InfoPanel" then return xp[path] end return setting(scope, path) end
    DUI.Set = function(self, scope, path, value)
        if scope ~= "InfoPanel" then return set(self, scope, path, value) end
        xp[path] = value
        DUI.Fire("SettingChanged", scope, path, value)
        return true
    end
    ns.XPBar.Apply()
    T.truthy(ns.XPBar.StoodIn(), "the XP bar is on")
    local n = 0
    local layout = ns.XPBar.Layout
    ns.XPBar.Layout = function(...) n = n + 1; return layout(...) end
    local key = ns.Layout.MoverKey(ns.XPBar.KEY)
    DUI.Fire("MoverApplied", key)
    T.eq(n, 1, "on: its placement lays it out")
    DUI:Set("PenUltimateUI", "xp.enabled", false)
    n = 0
    DUI.Fire("MoverApplied", key)
    stub.FireEvent("UI_SCALE_CHANGED")
    DUI.Fire("UnlockChanged", true)
    T.eq(n, 0, "off: nothing lays it out")
    DUI:Set("PenUltimateUI", "xp.enabled", true)
    n = 0
    DUI.Fire("MoverApplied", key)
    T.eq(n, 1, "on again: watched again")
    ns.XPBar.Layout = layout
end)

T.test("layout: M2 the last released watcher lets go of the game events and Daylight UI's handles", function()
    local DUI, ns = load()
    local L = ns.Layout
    DUI:Set("PenUltimateUI", "xp.enabled", false)
    DUI:Set("PenUltimateUI", "healerMana.enabled", false)
    ns.Daylight.SetOwn("focustarget.enabled", false)
    if ns.Player.Boss then ns.Daylight.SetOwn("boss.enabled", false) end
    local live, released = {}, {}
    local on, off = ns.me.On, ns.API.Off
    ns.me.On = function(event, fn)
        local h = on(event, fn)
        live[#live + 1] = h
        return h
    end
    ns.API.Off = function(h)
        for _, x in ipairs(live) do if x == h then released[#released + 1] = h end end
        return off(h)
    end
    local a, b = 0, 0
    local ha = L.Watch("thing.a", function() a = a + 1 end)
    local hb = L.Watch("thing.b", function() b = b + 1 end)
    T.truthy(L.Listening(), "listening while watched")
    L.Unwatch(ha)
    stub.FireEvent("UI_SCALE_CHANGED")
    T.eq(a, 0, "a released watcher runs no more")
    T.eq(b, 1, "the other still runs")
    T.eq(#released, 0, "one watcher left keeps the handles")
    L.Unwatch(hb)
    T.falsy(L.Listening(), "no watcher left: no game events")
    T.eq(#released, #live, "and every Daylight UI handle is given back")
    T.truthy(#live > 0, "it had taken some")
    stub.FireEvent("UI_SCALE_CHANGED")
    T.eq(b, 1)
    L.Watch("thing.b", function() b = b + 1 end)
    T.truthy(L.Listening(), "a new watcher listens again")
    stub.FireEvent("UI_SCALE_CHANGED")
    T.eq(b, 2)
    ns.me.On, ns.API.Off = on, off
end)

T.test("layout: a mover's piece scale is set by number, on Daylight UI's steps and bounds", function()
    local DUI, ns = load()
    local L, M = ns.Layout, ns.Daylight.Mover
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(10, 10)
    T.truthy(L.Mover(f, "thing.s", "Thing"), "registered")
    local key = L.MoverKey("thing.s")
    local function near(a, b) return math.abs(a - b) < 1e-6 end
    M.SetPieceScale(key, 1.37)
    T.truthy(near(M.PieceScale(key), 1.35), "to Daylight UI's step: " .. M.PieceScale(key))
    T.truthy(near(DUI.DB.General().frameScales[key], 1.35), "kept in its mover store")
    T.truthy(near(f:GetScale(), DUI.Movers.Scale(key)), "and drawn at once")
    M.SetPieceScale(key, 5)
    T.truthy(near(M.PieceScale(key), 2), "clamped")
    M.SetPieceScale(key, 1)
    T.eq(DUI.DB.General().frameScales[key], nil, "1 is stored as nothing")
    local other = L.MoverKey("never.registered")
    M.SetPieceScale(other, 1.5)
    T.eq(DUI.DB.General().frameScales[other], 1.5, "one whose frame is not made yet keeps it for then")
    local later = CreateFrame("Frame", nil, UIParent)
    later:SetSize(10, 10)
    T.truthy(L.Mover(later, "never.registered", "Later"), "registered later")
    T.truthy(near(later:GetScale(), DUI.Movers.Scale(other)), "and takes it")
    M.SetPieceScale("somebody.else", 1.5)
    T.eq(DUI.DB.General().frameScales["somebody.else"], nil, "another's mover is left alone")
end)

T.test("layout: a grip resize keeps the new size when the mover's save redraws the frame", function()
    local _, ns = load()
    local L, G = ns.Layout, ns.Geometry
    local f = CreateFrame("Frame", nil, UIParent)
    local store = { w = 200, h = 100 }
    local function draw() f:SetSize(G.Px(f, store.w), G.Px(f, store.h)) end
    draw()
    -- Daylight UI's save fires FramePlaced; the component's watch redraws from its store.
    local save = ns.Daylight.Mover.Save
    ns.Daylight.Mover.Save = function() draw() end
    local g = L.Grip(f, { mover = "thing.grip", bounds = function() return 50, 50, 2000, 2000 end,
        onResize = function(w, h) store.w, store.h = w, h; draw() end })
    g:GetScript("OnMouseDown")(g)
    f:SetSize(G.Px(f, 320), G.Px(f, 180))   -- the drag
    g:GetScript("OnMouseUp")(g)
    ns.Daylight.Mover.Save = save
    T.eq(store.w, 320, "the dragged width is kept")
    T.eq(store.h, 180)
    T.eq(math.floor(f:GetWidth() / G.Px(f, 1) + 0.5), 320, "and drawn")
end)

T.test("layout: step 11 hands a split key's value to each new key it lacks, then removes it, once", function()
    local _, ns = load()
    local L = ns.Layout
    local follow = { keys = { "a", "b" }, split = { old = { "a", "b" } } }
    for _, v in ipairs({ true, false }) do
        local s = { schema = 10, old = v }
        L.Migrate(s, follow)
        T.isnil(rawget(s, "old"), tostring(v) .. ": the old key is gone")
        T.eq(rawget(s, "a"), v)
        T.eq(rawget(s, "b"), v)
        T.eq(s.schema, L.SCHEMA)
    end
    local s = { schema = 10, old = false, b = true }
    L.Migrate(s, follow)
    T.eq(rawget(s, "a"), false, "the unset new key takes the old value")
    T.eq(rawget(s, "b"), true, "a new key already set keeps its own")
    local none = { schema = 10 }
    L.Migrate(none, follow)
    T.isnil(rawget(none, "a"), "no old key: nothing written")
    local done = { schema = 11, old = true }
    L.Migrate(done, follow)
    T.eq(rawget(done, "old"), true, "a store at the schema is not migrated again")
    T.isnil(rawget(done, "a"))
end)

T.test("layout: a half px rounds the same at a scale that reads a hair under what it is", function()
    local _, ns = load()
    T.eq(ns.Layout.Px(2.5, 1), 3)
    T.eq(ns.Layout.Px(2.5, 1 - 1e-12), 3, "a preview's product of scales")
    T.eq(ns.Layout.Px(2.49, 1), 2)
end)
