-- Shared layout for every PenUltimate UI production component: per-instance settings by stable id,
-- size and content sizes in physical px, local scale, position and scale through Daylight
-- UI's unlock workflow, and a resize grip that shows only while unlocked.
--
-- Sizes are stored in px at local scale 1. A component draws them at round(px * s), where s
-- is its local scale (Daylight UI's piece scale, applied as SetScale), so content grows with
-- the scale while every edge stays on a whole physical pixel. Nothing is ever derived from a
-- previous drawn size, so repeated changes cannot drift.

local _, ns = ...
if not ns.ready then return end

local Geometry, Render, Daylight = ns.Geometry, ns.Render, ns.Daylight

local Layout = {}
ns.Layout = Layout

local floor = math.floor

local secret = rawget(_G, "issecretvalue") or function() return false end

-- == Instance settings ==

-- A secret table is kept as it is, never walked.
local function copy(v)
    if type(v) ~= "table" or secret(v) then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

-- The saved settings of instance id (a stable key such as "meter.main"), and whether they
-- were just made. Nil before PenUltimate UI's module settings exist, and while the settings, their
-- container or the instance's own are secret: a secret table is never indexed or replaced.
function Layout.Store(id)
    local db = ns.mod and ns.mod.db
    if type(db) ~= "table" then return nil end
    local all = db.instances
    if secret(all) then return nil end
    if type(all) ~= "table" then
        all = {}
        db.instances = all
    end
    local s = all[id]
    if secret(s) then return nil end
    if type(s) == "table" then

        -- One the ready-made profile began (Preset.lua) holds a value or two, and is still to be set up.

        local begun = rawget(s, "begun") == true
        if begun then rawset(s, "begun", nil) end
        return s, begun
    end
    s = {}
    db.instances[id] = s
    return s, true
end

-- The saved settings of instance id, or nil when none are saved. Creates nothing. A second
-- value, true, says they are unavailable because their container or the instance's own store is
-- secret. A caller that writes refuses then, since reading them as missing would mean defaults.
function Layout.Peek(id)
    local db = ns.mod and ns.mod.db
    local all = type(db) == "table" and db.instances
    if type(all) ~= "table" then return nil end
    if secret(all) then return nil, true end
    local s = all[id]
    if type(s) ~= "table" then return nil end
    if secret(s) then return nil, true end
    return s
end

-- Gives a function draft(id, ...) that reads instance id's settings while no component holds them:
-- what the component would draw with once on. It gives the saved table itself once a component has
-- filled it this session, else a copy that saves nothing: fill(copy, new, ...) does to it what first
-- use does to the store, new when none is saved. The copy stays the same table, so a held
-- slider's value can be drawn into it, until a store is saved, or the profile, a Daylight UI
-- setting or the screen's px change.
function Layout.Drafts(fill)
    local kept = {}
    return function(id, ...)
        local s, db = Layout.Peek(id), ns.mod and ns.mod.db
        if s and getmetatable(s) then return s end
        local changes, unit = Daylight.Changes(), Layout.PxPerUnit()
        local d = kept[id]
        if not (d and d.saved == s and d.db == db and d.changes == changes and d.unit == unit) then
            local view = s and copy(s) or {}
            local begun = view.begun == true     -- as Layout.Store
            view.begun = nil
            fill(view, s == nil or begun, ...)
            d = { saved = s, db = db, changes = changes, unit = unit, view = view }
            kept[id] = d
        end
        return d.view
    end
end

-- Forgets instance id's saved settings: it reads as never saved.
function Layout.Drop(id)
    if Layout.Peek(id) then ns.mod.db.instances[id] = nil end
end

-- Notes which instances of ids have saved settings now. The function it returns drops the
-- settings made since, once untouched(s) says each holds nothing the player set; one that does
-- keeps them all. An instances table made since goes too while it is empty. True when nothing
-- made since is left; false in another profile.
function Layout.TrackAll(ids, untouched)
    local db = ns.mod and ns.mod.db
    local bare = type(db) == "table" and type(db.instances) == "nil"
    local new = {}
    for _, id in ipairs(ids) do
        local had, locked = Layout.Peek(id)
        if not had and not locked then new[#new + 1] = id end
    end
    return function()
        if not db or ns.mod.db ~= db then return false end
        for _, id in ipairs(new) do
            local s = Layout.Peek(id)
            if s and not untouched(s) then return false end
        end
        for _, id in ipairs(new) do Layout.Drop(id) end
        local all = db.instances
        if bare and type(all) == "table" and not secret(all) and next(all) == nil then db.instances = nil end
        return true
    end
end

-- Layout.TrackAll for one instance: untouched settings hold only the schema mark and filled
-- defaults.
function Layout.Track(id, defaults)
    return Layout.TrackAll({ id }, function(s)
        for k, v in pairs(s) do
            if k ~= "schema" and (secret(v) or not defaults or Layout.Follows(s, k) or not Layout.Same(v, defaults[k])) then
                return false
            end
        end
        return true
    end)
end

-- == Touched values ==

-- A store's schema, each step run once in order. 1: followed keys hold only values the player
-- set (ledger 1.9q). 2: retired keys (follow.retired) are gone, set or not. 3 to 5: keys
-- followed from that step (follow.since: the row sizes at 3, the material at 4, the corner
-- legs at 5, the header height at 6, chat's construction at 7, the fonts that follow PenUltimate UI's
-- General font at 8) hold only values the player set. 9 and 10: retired keys are gone again, for
-- keys retired after step 2 ran (9: the Settings window's construction; 10: the experience
-- bar's text size). 11: split keys (follow.split) hand their stored value to each new key.
-- 12 and 13: keys followed from that step (12: the Settings window's width; 13: the meter's and the
-- threat window's title size) hold only values the player set.
Layout.SCHEMA = 13

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end
Layout.Same = same

-- Layout.Same for a value read back from the saved settings beside one that is not: the game writes a number
-- with 16 digits, so 64/255 comes back a little off.
local function alike(a, b)
    if type(a) == "number" and type(b) == "number" then return a == b or ("%.16g"):format(a) == ("%.16g"):format(b) end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not alike(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
Layout.Alike = alike

-- Drops each followed key that starts to follow at schema step n (follow.since, 1 when not
-- named) while it still holds the value earlier builds filled in (follow.filled).
local function dropFilled(store, follow, n)
    local filled, since = follow.filled or {}, follow.since or {}
    for _, k in ipairs(follow.keys) do
        local was = filled[k]
        if (since[k] or 1) == n and was ~= nil and same(rawget(store, k), was) then store[k] = nil end
    end
end

-- Removes each key in follow.retired, whatever it holds.
local function dropRetired(store, follow)
    for _, k in ipairs(follow.retired or {}) do store[k] = nil end
end

-- Hands each split key's stored value (follow.split: old key to its list of new keys) to each
-- new key the store does not hold, then removes the old key. A secret value is dropped unread.
local function splitKeys(store, follow)
    for old, news in pairs(follow.split or {}) do
        local v = rawget(store, old)
        if type(v) ~= "nil" and not secret(v) then
            for _, k in ipairs(news) do
                if type(rawget(store, k)) == "nil" then rawset(store, k, copy(v)) end
            end
        end
        rawset(store, old, nil)
    end
end

-- Brings a store up to Layout.SCHEMA, each step once. Steps 1, 3 to 8, 12 and 13: a followed key still
-- holding its filled value is dropped, so it follows the default; any other value is the
-- player's and stays exactly. Step 11 splits keys (splitKeys). Steps 2, 9 and 10: each key in follow.retired is removed, whatever
-- it holds; no control writes a retired key, so a stored one is never the player's. Steps 9 and
-- 10 reach stores that ran the earlier steps before their keys were retired. The schema mark is
-- saved with the store, so a copied profile carries it and a second run changes nothing.
function Layout.Migrate(store, follow)
    local v = rawget(store, "schema")
    v = type(v) == "number" and v or 0
    if v >= Layout.SCHEMA then return end
    if v < 1 then dropFilled(store, follow, 1) end
    if v < 2 then dropRetired(store, follow) end
    if v < 3 then dropFilled(store, follow, 3) end
    if v < 4 then dropFilled(store, follow, 4) end
    if v < 5 then dropFilled(store, follow, 5) end
    if v < 6 then dropFilled(store, follow, 6) end
    if v < 7 then dropFilled(store, follow, 7) end
    if v < 8 then dropFilled(store, follow, 8) end
    if v < 9 then dropRetired(store, follow) end
    if v < 10 then dropRetired(store, follow) end
    if v < 11 then splitKeys(store, follow) end
    if v < 12 then dropFilled(store, follow, 12) end
    if v < 13 then dropFilled(store, follow, 13) end
    store.schema = Layout.SCHEMA
end

-- Followed keys read the current default while the store has no value of their own. An
-- inheriting key (inherits[k] = other) reads the other key's stored value first, then, with no link of
-- its own, the global value that one follows, so an untouched value size follows a stored text size.
-- A styled key ({ key, values }) reads the default of
-- the style the store names, so untouched row sizes follow the row style. A computed key
-- (computed[k] = fn) reads fn(store), a default that depends on other settings. An over
-- function (over(store, k)) answers before all of them when it returns a value. A link function
-- (link(store, k), Links.Stage) answers first for a key in linked: the global value it follows. Table
-- defaults are handed out as copies, so a caller can never change the code's own.
local function followDefaults(store, defaults, keys, styled, inherits, computed, over, link, linked)
    local copies = {}
    setmetatable(store, { follows = keys, link = link, __index = function(t, k)
        if not keys[k] then return nil end
        if linked and linked[k] ~= nil then
            local v = link(t, k)
            if v ~= nil then return v end
        end
        if over then
            local v = over(t, k)
            if v ~= nil then return v end
        end
        local fn = computed and computed[k]
        if fn then return fn(t) end
        local from = inherits and inherits[k]
        if from then
            local v = rawget(t, from)
            if v == nil and linked and linked[from] ~= nil and linked[k] == nil then v = link(t, from) end
            if v ~= nil then return v end
        end
        local set = styled and k ~= styled.key and styled.values[t[styled.key]]
        if set and set[k] ~= nil then return ns.Palette.Of(set[k]) end
        local d = ns.Palette.Of(defaults[k])
        if type(d) ~= "table" then return d end
        local c = copies[k]
        if not c or c.from ~= d then
            c = { from = d, value = copy(d) }
            copies[k] = c
        end
        return c.value
    end })
end

-- Whether key k of store follows its default (touched-value storage).
function Layout.Follows(store, k)
    local mt = getmetatable(store)
    return type(mt) == "table" and type(mt.follows) == "table" and mt.follows[k] == true
end

-- Whether the player set key k: a stored value, even one equal to the default.
function Layout.Touched(store, k)
    return type(rawget(store, k)) ~= "nil"
end

-- The global value linked key k of store follows now (Links.Stage), or nil: none stored, no
-- link, or a value of the store's own.
function Layout.Linked(store, k)
    local mt = getmetatable(store)
    if type(mt) ~= "table" or type(mt.link) ~= "function" or type(rawget(store, k)) ~= "nil" then return nil end
    return mt.link(store, k)
end

-- Fills every key of defaults the store does not have yet. follow = { keys, filled, since,
-- retired, styled, inherits, computed, over, link, linked } names the keys that are never filled: they follow
-- the default until the player sets one (Migrate runs first on an older store).
function Layout.Fill(store, defaults, follow)
    local skip = {}
    if follow then
        for _, k in ipairs(follow.keys) do skip[k] = true end
        Layout.Migrate(store, follow)
    end
    for k, v in pairs(defaults) do
        if not skip[k] and rawget(store, k) == nil then store[k] = copy(v) end
    end
    if follow then
        followDefaults(store, defaults, skip, follow.styled, follow.inherits, follow.computed, follow.over,
            follow.link, follow.link and follow.linked)
    end
    return store
end

-- Puts keys back to their defaults (a reset of one group of settings). A followed key loses
-- its stored value and follows the default again.
function Layout.Reset(store, defaults, keys)
    for _, k in ipairs(keys) do
        if Layout.Follows(store, k) then store[k] = nil else store[k] = copy(defaults[k]) end
    end
end

-- The value key k takes at its default: a followed key's current default (row style, inherited
-- and computed defaults included), else defaults[k], a copy for a table.
function Layout.Default(store, defaults, k)
    if Layout.Follows(store, k) then return getmetatable(store).__index(store, k) end
    return copy(defaults[k])
end

-- Whether key k shows its default value now (a reset mark is drawn only while it does not).
function Layout.IsDefault(store, defaults, k)
    return same(store[k], Layout.Default(store, defaults, k))
end

-- == Scale and px ==

-- The frame's local scale: its effective scale over UIParent's, at rest while it or a parent grows or shrinks (Geometry.Share).
local staged
function Layout.Scale(frame)
    local es, ps = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(es) ~= "number" or type(ps) ~= "number" or ps <= 0 then return 1 end
    local s = es / ps / Geometry.ShareOf(frame)
    if staged and math.abs(s - staged) < staged * 1e-6 then return staged end
    return s
end

-- While a preview draws (s, else nil): its frames read scale s as it is. Read through the preview's zoom it is a hair off, another
-- one at each zoom, and a size that ends on half a px would round both ways.
function Layout.Staged(s) staged = s end

-- n px at local scale s, whole. A half rounds up, also when s is a product of scales that reads a hair under what it
-- is, so a preview rounds as its live frame does.
local HAIR = 1e-6
function Layout.Px(n, s)
    return floor((n or 0) * (s or 1) + 0.5 + HAIR)
end

-- Physical px per UI unit for UIParent now (1.2 at 1440 high and 0.64 scale).
function Layout.PxPerUnit()
    return 1 / Geometry.Px(UIParent, 1)
end

-- Frame's scale, spot and size on the screen, and the screen's px, as one text: two alike draw alike. Nil when it can't be read.
function Layout.Stand(frame)
    local left, bottom, w, h = frame:GetRect()
    if not (Geometry.Readable(left) and Geometry.Readable(bottom) and Geometry.Readable(w) and Geometry.Readable(h)) then return nil end
    return ("%.4f %.4f %.4f %.4f %.6f %.6f"):format(left, bottom, w, h, Layout.Scale(frame), Layout.PxPerUnit())
end

-- == Position and scale: Daylight UI's movers ==

local movers = {}

-- A mover's name on its handle, without PenUltimate UI's: "PenUltimate UI player frame" is "Player".
function Layout.HandleLabel(label) return (label:gsub("^PenUltimate UI ", ""):gsub(" frame$", ""):gsub("^%l", string.upper)) end

-- Registers frame as a mover "plugin.PenUltimateUI.<key>". home = { x, y }, a CENTER offset in
-- UIParent units, is where it goes until the player moves it and after a position reset.
-- home may be a function returning that table: the mover then reads it each time it places the
-- frame (Movers.Apply takes a default function; API.md documents only the table).
--
-- When Daylight UI rejects the function, the mover registers with a table of home() now. Daylight
-- UI keeps that table (Movers.Register stores it), so Layout.Rehome writes a new home into it.
-- The handle shows Layout.HandleLabel(label).
function Layout.Mover(frame, key, label, home)
    if movers[key] then return movers[key].ok end
    label = Layout.HandleLabel(label)
    local me = ns.me
    local function point(h) return { "CENTER", "UIParent", "CENTER", h and h.x or 0, h and h.y or 0 } end
    local function register(default)
        return me and type(me.RegisterMover) == "function" and me.RegisterMover(frame, key, label, default) == true
    end
    local default = point(type(home) ~= "function" and home or nil)
    if type(home) == "function" then default = function() return point(home()) end end
    local ok, kept = register(default), nil
    if not ok and type(home) == "function" then
        kept = point(home())
        ok = register(kept)
    end
    movers[key] = { frame = frame, ok = ok, active = true, home = ok and kept and home, kept = ok and kept }
    -- Daylight UI makes handles as unlock mode opens, so a mover registered during it asks for its own.
    if ok then Daylight.Mover.Recheck(Layout.MoverKey(key)) end
    return ok
end

-- Writes a function home's value into the table its mover registered with in its place. A mover
-- that took the function reads it itself.
function Layout.Rehome(key)
    local m = movers[key]
    if not (m and m.kept) then return end
    local h = m.home()
    m.kept[4], m.kept[5] = h and h.x or 0, h and h.y or 0
end

-- Takes the mover's handle out of unlock mode while its frame is off, closed or gone, and
-- brings it back on its saved spot (public me.SuspendMover).
function Layout.Active(key, on)
    local m = movers[key]
    on = on == true
    if not (m and m.ok) or m.active == on then return end
    local me = ns.me
    if not (me and type(me.SuspendMover) == "function") then return end
    m.active = on
    if not on then Daylight.Mover.EndMove(Layout.MoverKey(key)) end
    me.SuspendMover(key, not on)
end

-- A window's mover handle and layout watcher (fn) only while the window is open (the
-- workspace, the details window).
function Layout.WhileShown(frame, key, fn)
    local watch
    local function open(on)
        Layout.Active(key, on)
        if on and not watch then watch = Layout.Watch(key, fn) end
        if not on and watch then
            Layout.Unwatch(watch)
            watch = nil
        end
    end
    open(frame:IsShown())
    frame:HookScript("OnShow", function() open(true) end)
    frame:HookScript("OnHide", function() open(false) end)
end

function Layout.MoverKey(key) return Daylight.Mover.MINE .. key end

-- The scale the frame of mover key has on the screen: Daylight UI's General scale times the mover's own.
function Layout.MoverScale(key) return Daylight.Mover.Scale(Layout.MoverKey(key)) end

-- == Watching what changes a layout ==

-- The list is replaced, never changed in place, so a watcher may unwatch while it runs.
local watchers, watching, handles = {}, nil, nil

local function changed(key)
    for _, w in ipairs(watchers) do
        if w.keys then
            if key == nil or w.keys[key] then w.fn(key) end
        elseif w.key == nil or key == nil or w.key == key then
            w.fn()
        end
    end
end

-- Each handle is kept as soon as it is made; a listen cut short by an error finishes on the next.
local function listen()
    if handles and handles.whole then return end
    if not watching then
        watching = CreateFrame("Frame")
        watching:SetScript("OnEvent", function() changed(nil) end)
    end
    watching:RegisterEvent("UI_SCALE_CHANGED")
    watching:RegisterEvent("DISPLAY_SIZE_CHANGED")
    handles = handles or {}
    if ns.me and ns.me.On then
        handles.placed = handles.placed or ns.me.On("FramePlaced", function(placed) changed(placed) end)
        handles.unlock = handles.unlock or ns.me.On("UnlockChanged", function() changed(nil) end)
        handles.attached = handles.attached or Daylight.Mover.OnAttachedScale(changed)
    end
    handles.whole = true
end

local function unlisten()
    if not handles then return end
    local hs = handles
    handles = nil
    watching:UnregisterAllEvents()
    Daylight.Release(hs.placed)
    Daylight.Release(hs.unlock)
    Daylight.Unhook(hs.attached)
end

-- Calls fn when the component's mover is placed or scaled (key), the UI scale or the screen
-- changes, or unlock mode turns on or off. Returns a handle for Unwatch. A watch is whole or
-- none: when listening fails (reported once) it raises to its caller, adds no watcher, and with
-- no other watcher lets go of what it did register.
--
-- key may be a list of movers: one watcher for them all, whose fn hears the full key of the one placed,
-- nil for a change to every layout.
function Layout.Watch(key, fn)
    local w = { fn = fn }
    if type(key) == "table" then
        w.keys = {}
        for _, k in ipairs(key) do w.keys[Layout.MoverKey(k)] = true end
    else
        w.key = key and Layout.MoverKey(key)
    end
    if not Daylight.Run(listen) then
        if #watchers == 0 then unlisten() end
        error("PenUltimate UI: a layout watch could not listen (its error is reported above)", 0)
    end
    local list = {}
    for i, x in ipairs(watchers) do list[i] = x end
    list[#list + 1] = w
    watchers = list
    return w
end

-- Stops a watcher. The last one gone lets go of the game events and Daylight UI's handles.
function Layout.Unwatch(w)
    if not w then return end
    local list = {}
    for _, x in ipairs(watchers) do
        if x ~= w then list[#list + 1] = x end
    end
    watchers = list
    if #watchers == 0 then unlisten() end
end

-- Calls fn when mover key takes another scale (unlock mode, General's scale), for a part on a mover of its own that lays
-- itself out in whole px. w is what the last call returned: on starts the watch, else it ends. Returns
-- the watch while it lasts.
function Layout.WatchScale(w, key, on, fn)
    if not on then
        Layout.Unwatch(w)
        return nil
    end
    if w then return w end
    local last = Layout.MoverScale(key)
    return Layout.Watch(key, function()
        local now = Layout.MoverScale(key)
        if now == last then return end
        last = now
        fn()
    end)
end

-- Whether the shared watch listens now, and how many watchers it has (tests, developer tools).
function Layout.Listening() return handles ~= nil, #watchers end

function Layout.Unlocked() return Daylight.Unlocked() end

-- == Resize grip ==

-- The grip's side, px at scale 1.
Layout.GRIP = 16

-- A grip on frame's bottom right corner, shown only while unlocked. o.bounds() returns
-- minW, minH, maxW, maxH in px at scale 1; o.onResize(w, h) gets the new size the same way on
-- release; o.sizing(on), when given, hears a drag start and end; o.live(w, h), when given, gets
-- the size as it changes during the drag, so the window lays out live. Sizing re-anchors the
-- frame, so its mover (o.mover, a Layout key) saves the new spot.
function Layout.Grip(frame, o)
    local g = CreateFrame("Button", nil, frame)
    local dragging, busy = false, false

    -- The frame's size now, px at local scale 1.
    local function size()
        local s, unit = Layout.Scale(frame), Geometry.Px(frame, 1)
        return floor(frame:GetWidth() / unit / s + 0.5), floor(frame:GetHeight() / unit / s + 0.5)
    end

    if o.live then
        frame:HookScript("OnSizeChanged", function()
            if not dragging or busy then return end
            busy = true
            o.live(size())
            busy = false
        end)
    end

    -- Above Daylight UI's unlock handles, which cover the whole window (its own meter grip
    -- does the same, DaylightUI_InfoPanel/Panel.lua:228).

    g:SetFrameStrata("FULLSCREEN")
    Render.Grip(g)
    g:Hide()
    frame:SetResizable(true)
    g:SetScript("OnMouseDown", function()
        local s = Layout.Scale(frame)
        local minW, minH, maxW, maxH = o.bounds()
        frame:SetResizeBounds(Geometry.Px(frame, Layout.Px(minW, s)), Geometry.Px(frame, Layout.Px(minH, s)),
            Geometry.Px(frame, Layout.Px(maxW, s)), Geometry.Px(frame, Layout.Px(maxH, s)))
        frame:StartSizing("BOTTOMRIGHT")
        dragging = true
        if o.sizing then o.sizing(true) end
    end)
    local function stop()
        frame:StopMovingOrSizing()
        dragging = false
        if o.sizing then o.sizing(false) end
    end

    -- A hidden grip never hears the release: its drag ends there and stores nothing.

    g:SetScript("OnHide", function() if dragging then stop() end end)
    g:SetScript("OnMouseUp", function()
        if not dragging then return end
        stop()

        -- The new size is read and stored before the mover saves: the save fires FramePlaced,
        -- whose redraw would size the frame from the stored settings.

        o.onResize(size())
        if o.mover then Daylight.Mover.Save(Layout.MoverKey(o.mover)) end
    end)
    function g.Place()
        local px = Layout.Px(Layout.GRIP, Layout.Scale(frame))
        g:ClearAllPoints()
        g:SetSize(Geometry.Px(frame, px), Geometry.Px(frame, px))
        g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        g:SetShown(Layout.Unlocked())
    end
    g.Place()
    return g
end
