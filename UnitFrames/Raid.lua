-- The raid stand-in. One secure header per raid group, five members each, on the
-- shared group layer. Each slot has one plain unit-factory tile for the life of its
-- button (Study 032 A R1, Compact Bevel).
local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Layout, Player, Render, Style = ns.Daylight, ns.Geometry, ns.Layout, ns.Player, ns.Render,
    ns.Style
local RA, REF = Style.RAID, Player.REF
local Raid = { DEFAULTS = {}, SETTINGS = {} }
ns.Raid = Raid

local GROUPS, PER = RA.groups, RA.perGroup
Raid.GROUPS, Raid.PER_GROUP = GROUPS, PER

local follow = { keys = {}, inherits = {}, computed = {} }
local function prop(key, default, spec)
    Raid.DEFAULTS[key], Raid.SETTINGS[key] = default, spec
    follow.keys[#follow.keys + 1] = key
end
for _, p in ipairs(Style.RAID_PROPS) do prop(p[1], p[3], p[4]) end
Style.MemberTextFollow(follow.computed, "name")
Style.MemberTextFollow(follow.computed, "percent")
ns.GroupHeader.MemberProps(prop, Raid.DEFAULTS, Raid.SETTINGS, follow)

-- The debuff row started off until D28. A size whose saved count has no filter beside it was set before then (Raid.Set stores
-- the two together), so its row keeps the filter, time and place it had.
local HAD = { ["debuff.filter"] = "groups", ["debuff.timer"] = true, ["debuff.anchor"] = "tile", ["debuff.x"] = 0, ["debuff.size"] = 12 }
for key, had in pairs(HAD) do
    local now = Raid.DEFAULTS[key]
    follow.computed[key] = function(t)
        if rawget(t, "debuff.count") ~= nil and rawget(t, "debuff.filter") == nil then return had end
        return now
    end
end

local function secret(v) return issecretvalue and issecretvalue(v) end

-- Takes the filter a count brought with it (Raid.Set) from saved table s once the count is gone.
local function bare(s)
    if not s or rawget(s, "debuff.count") ~= nil then return end
    local filter = rawget(s, "debuff.filter")
    if not secret(filter) and filter == Raid.DEFAULTS["debuff.filter"] then s["debuff.filter"] = nil end
end

-- The value to store for key in saved table s. A first count brings the filter of its time with it (HAD), and a filter reset beside a
-- count is stored, for the same reason.
local function dated(s, key, value)
    local usual, counted = Raid.DEFAULTS["debuff.filter"], type(rawget(s, "debuff.count")) ~= "nil"
    if key == "debuff.count" and not counted and type(rawget(s, "debuff.filter")) == "nil" then s["debuff.filter"] = usual end
    if key == "debuff.filter" and counted and type(value) == "nil" then return usual end
    return value
end

local function allowed(key, value)
    if not Raid.SETTINGS[key] or secret(value) then return nil end
    local v = Player.Allowed(Raid.SETTINGS[key], value)
    if v and (key == "groups" or key == "buff.count" or key == "debuff.count" or key == "cc.count" or key == "private.count") then
        return math.floor(v)
    end
    if type(v) == "table" then
        for _, channel in ipairs(v) do if channel ~= channel then return nil end end
    end
    return v
end

-- == Raid sizes ==

-- Raid 10, 20 and 40 each keep every setting on the page, as Daylight UI's Raid 10, 20 and 40
-- pages do (UnitFrames Raid.lua 87-130). Raid 40's store is "raid", where the one set lived
-- before the sizes split. Each size has a mover of its own, its place and scale. The switch is shared.
Raid.SIZES = { 10, 20, 40 }
local STORE = { [10] = "raid10", [20] = "raid20", [40] = "raid" }
local MOVER = { [10] = "raid10", [20] = "raid20", [40] = "raid40" }
local EDITING = 20

local function size(n)
    if secret(n) or type(n) ~= "number" or not STORE[n] then return nil end
    return n
end

function Raid.StoreKey(n) return STORE[size(n)] end

-- Global appearance (Links.lua). Every size has the same links, so one stage serves the views of
-- all three; a size's own values and follow marks are in its own table.
local Links = ns.Links
Raid.FOLLOW = follow
follow.link, follow.linked = Links.Stage(STORE[40])
ns.GroupHeader.Sections({ STORE[10], STORE[20], STORE[40] }, Style.RAID_PROPS)

-- The one mover every size shared, and each size's own (full keys).
local SHARED, MOVERS, FULL, SIZE_OF = Layout.MoverKey("raid"), {}, {}, {}
for i, n in ipairs(Raid.SIZES) do
    MOVERS[i], FULL[i] = MOVER[n], Layout.MoverKey(MOVER[n])
    SIZE_OF[FULL[i]] = n
end
Raid.MOVERS = MOVERS

-- A place and scale saved while the sizes shared one mover go to each size (prepare, and an import before
-- Daylight UI fits it to the screen).
Daylight.Mover.HandOnImports(SHARED, FULL)

-- The mover size n takes its scale from: its own, or the shared one while its scale is not handed on.
function Raid.Mover(n)
    local own = MOVER[size(n)]
    if own and Daylight.Mover.SavedScale(SHARED) and not Daylight.Mover.SavedScale(Layout.MoverKey(own)) then
        return "raid"
    end
    return own
end

-- The size a group of n players runs: 10, 20 or 40 (UnitFrames Raid.SizeFor).
function Raid.SizeFor(n)
    if secret(n) or type(n) ~= "number" or n <= 10 then return 10 end
    return n <= 20 and 20 or 40
end

-- The size the Raid page edits and /dui test shows, saved per profile: 20 until the player picks.
-- Every row on the page reads it on each redraw, so it reads raid.size directly.
function Raid.Editing()
    local db = ns.mod and ns.mod.db
    local r = type(db) == "table" and db.raid
    return type(r) == "table" and size(r.size) or EDITING
end

-- The page's size pick. Its settings and samples follow at once, out of combat.
function Raid.SetEditing(n)
    local at = size(n)
    if not at then return false end
    return ns.Daylight.SetOwn("raid.size", at)
end

local group, using, fit
-- The size a raid of the group's own members runs now.
function Raid.LiveSize() return Raid.SizeFor(GetNumGroupMembers and GetNumGroupMembers()) end

-- The size on show: the page's pick while /dui test shows the raid's samples (Daylight UI's
-- Raid.ShownSize), else the live raid's size.
function Raid.ShownSize()
    if group and group.Testing() then return Raid.Editing() end
    return Raid.LiveSize()
end

-- An explicit size must be one of Raid.SIZES; only a missing one means the size on show. A
-- secret is tested before any compare.
local function pick(n)
    if secret(n) then return nil end
    if n == nil then return Raid.ShownSize() end
    return size(n)
end

local function copy(v)
    if type(v) ~= "table" or secret(v) then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

local function unsplit()
    local db = ns.mod and ns.mod.db
    if secret(db) or type(db) ~= "table" or secret(db.raidSizes) then return false end
    return db.raidSizes ~= 1
end

-- Whether a write to the stores of sizes ... may go ahead. The profile, its split mark and each
-- store it touches must be readable, and before the split so must the three the split reads and
-- seeds. An unavailable store refuses the write before anything changes, since reading it as
-- missing would reset or seed over the player's settings.
local function ready(...)
    local db = ns.mod and ns.mod.db
    if secret(db) or type(db) ~= "table" or secret(db.raidSizes) or secret(db.instances) then return false end
    local sizes = { ... }
    if db.raidSizes ~= 1 then
        sizes[#sizes + 1], sizes[#sizes + 2], sizes[#sizes + 3] = 10, 20, 40
    end
    for _, n in ipairs(sizes) do
        if select(2, Layout.Peek(STORE[n])) then return false end
    end
    return true
end

-- A profile saved before the split keeps its one set as Raid 40 and seeds Raid 10 and 20 with
-- the same values, once, on the first write. db.raidSizes marks a profile split. Until then
-- Raid 10 and 20 read Raid 40's set, so reading writes nothing.
local function saved(n)
    local s = Layout.Peek(STORE[n])
    if not s and n ~= 40 and unsplit() then s = Layout.Peek(STORE[40]) end
    return s
end

-- The saved table size n reads now: its own, or Raid 40's before the sizes split. The first write
-- swaps it, so a gesture across that write holds the size it edits (Workspace.Binder's storedId)
-- to know it is still on the same settings.
function Raid.Stored(n)
    local at = size(n)
    return at and saved(at) or nil
end

local function split()
    if not unsplit() then return end
    local old = Layout.Peek(STORE[40])
    if not old then return end
    for _, n in ipairs({ 10, 20 }) do
        if not Layout.Peek(STORE[n]) then
            local s = Layout.Store(STORE[n])
            if not s then return end
            for _, key in ipairs(follow.keys) do s[key] = copy(rawget(old, key)) end
            s[Links.FOLLOW_KEY] = copy(rawget(old, Links.FOLLOW_KEY))
        end
    end
    ns.mod.db.raidSizes = 1
end

local function marked()
    local db = ns.mod and ns.mod.db
    if type(db) == "table" then db.raidSizes = 1 end
end

-- Reading the page and drawing with defaults create no profile data. An invalid size reads nil.
local views = {}
function Raid.Settings(n)
    local at = pick(n)
    if not at then return nil end
    local s, c, db = saved(at), views[at], ns.mod and ns.mod.db
    if c and c.saved == s and c.db == db then return c.view end
    -- A view is built fresh from the saved values; it has nothing to migrate.
    local view = { schema = Layout.SCHEMA }
    views[at] = { saved = s, view = view, db = db }
    if s then
        for _, key in ipairs(follow.keys) do view[key] = allowed(key, rawget(s, key)) end
        view[Links.FOLLOW_KEY] = rawget(s, Links.FOLLOW_KEY)
    end
    return Layout.Fill(view, Raid.DEFAULTS, follow)
end

local function equal(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do
        if not equal(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

-- Settings a running tile's own roster swap draws in full (I.Swap through I.Colors): the
-- body's material, rim, bloom and shadow, the strip, the underline, the texts' ink and the
-- state wells. Any other setting needs the tile laid out again.
local PAINT = {}
for _, key in ipairs({ "fill.source", "fill.from", "fill.to", "fill.alpha", "fill.texture", "fill.grain", "stripe.color",
    "stripe.pitch", "well.color", "well.alpha", "rim.source", "rim.color", "rim.alpha", "underline.color",
    "underline.alpha", "bloom.source", "bloom.color", "bloom.alpha", "bloom.softness", "bloom.spread",
    "shadow.color", "shadow.alpha", "shadow.softness", "shadow.y", "name.color", "name.alpha", "percent.color",
    "percent.alpha", "strip.fill.source", "strip.fill.from", "strip.fill.to", "strip.fill.alpha", "strip.fill.texture",
    "strip.well.color", "strip.well.alpha", "state.color", "state.alpha", "state.fillAlpha", "state.dead.color",
    "state.dead.alpha", "state.ghost.color", "state.ghost.alpha", "state.offline.color", "state.offline.alpha" }) do
    PAINT[key] = true
end
Raid.PAINT = PAINT

-- How sizes a and b differ: nil when they hold the same settings, "paint" when only PAINT
-- settings differ, else "layout". A setting drawn by whether the player set it lays out again
-- when only one size has it set.
local function differs(a, b)
    local sa, sb = Raid.Settings(a), Raid.Settings(b)
    if sa == sb then return nil end
    for _, key in ipairs(ns.GroupHeader.CUE_TOUCHED) do
        if Layout.Touched(sa, key) ~= Layout.Touched(sb, key) then return "layout" end
    end
    local how
    for _, key in ipairs(follow.keys) do
        if not equal(sa[key], sb[key]) then
            if not PAINT[key] then return "layout" end
            how = "paint"
        end
    end
    return how
end

-- An edit to the live raid's size reapplies it. An edit to the size /dui test shows redraws
-- the samples only. Any other size waits until the raid takes it.
local function edited(n)
    if not ns.IsOn("raid.enabled") then return end
    if n == using or n == Raid.LiveSize() or not group.running then
        Raid.Apply()
    elseif group.Testing() and n == Raid.Editing() then
        group.Redraw()
    elseif Layout.Unlocked() and not InCombatLockdown() then
        fit(n)
    end
end

-- Size n's own saved table for a write, made when there is none, the sizes split first. Nil when a
-- write is refused.
function Raid.Own(n)
    local at = size(n)
    if not at or not ready(at) then return nil end
    split()
    local s = Layout.Store(STORE[at])
    if s then marked() end
    return s
end

-- Saves key for size n (the size on show when left out). An invalid n refuses.
function Raid.Set(key, value, n)
    if secret(key) or type(key) ~= "string" or not Raid.SETTINGS[key] or secret(value) then return false end
    local at = pick(n)
    if not at then return false end
    if type(value) ~= "nil" then
        value = allowed(key, value)
        if type(value) == "nil" then return false end
    end
    local s = Raid.Own(at)
    if not s then return false end

    s[key] = dated(s, key, value)
    Raid.Redraw(at)
    return true
end

-- Reads size n's saved settings again and draws them.
function Raid.Redraw(n)
    local at = size(n)
    if not at then return end
    bare(Layout.Peek(STORE[at]))
    views[at] = nil
    edited(at)
end

-- A global edit draws each size that follows it as a local edit of that size does.
for _, n in ipairs(Raid.SIZES) do
    local id = STORE[n]
    Links.REDRAW[id] = function(k)
        if not Links.Follows(id, Raid.Settings(n), k) then return end
        Raid.Redraw(n)
        return true
    end
end

-- Notes which sizes have saved tables, and the split mark. The function it returns takes back a
-- split and the tables made since (Layout.TrackAll), once each holds only what its size read at
-- the start (Raid 40's set before the split).
function Raid.Track()
    local db = ns.mod and ns.mod.db
    if secret(db) or type(db) ~= "table" or secret(db.raidSizes) then return nil end
    local mark, ids = db.raidSizes, {}
    for _, n in ipairs(Raid.SIZES) do ids[#ids + 1] = STORE[n] end
    local shared = mark ~= 1 and Layout.Peek(STORE[40]) ~= nil
    local drop = Layout.TrackAll(ids, function(s)
        local from = shared and Layout.Peek(STORE[40]) or nil
        local function untouched(key)
            local v, was = rawget(s, key), nil
            if from then was = rawget(from, key) end
            return not (secret(v) or secret(was)) and equal(v, was)
        end
        for _, key in ipairs(follow.keys) do
            if not untouched(key) then return false end
        end
        return untouched(Links.FOLLOW_KEY)
    end)
    return function()
        for _, id in ipairs(ids) do bare(Layout.Peek(id)) end
        if secret(db.raidSizes) or not drop() then return end
        db.raidSizes = mark
        for n in pairs(STORE) do views[n] = nil end
    end
end

-- Size to takes every setting size from has, saved or default.
function Raid.Copy(from, to)
    local a, b = size(from), size(to)
    if not a or not b or a == b or not ready(a, b) then return false end
    split()
    local src, dst = Layout.Peek(STORE[a]), Layout.Store(STORE[b])
    if not dst then return false end
    marked()
    for _, key in ipairs(follow.keys) do dst[key] = copy(src and rawget(src, key)) end
    dst[Links.FOLLOW_KEY] = copy(src and rawget(src, Links.FOLLOW_KEY))
    views[b] = nil
    edited(b)
    return true
end

-- Size n takes every default back.
function Raid.Reset(n)
    local at = size(n)
    if not at or not ready(at) then return false end
    split()
    marked()
    local s = Layout.Peek(STORE[at])
    if s then
        for _, key in ipairs(follow.keys) do s[key] = nil end
        s[Links.FOLLOW_KEY] = nil
    end
    views[at] = nil
    edited(at)
    return true
end

-- The forty instances share one snapshot in the factory's units, replaced
-- together with the button geometry, so a fight never mixes two sizes.
-- A snapshot never changes in place, so each followed default resolves once for all of them, and
-- so does each material read from it (reads, Style.MaterialRead).
-- /dui test's samples share their own snapshot the same way.
local active, preview, crossed
local function memo(snap)
    local mt = snap and getmetatable(snap)
    if mt and type(mt.__index) == "function" and mt.__index ~= mt.memo then
        local index, seen = mt.__index, {}
        mt.memo = function(t, k)
            local v = seen[k]
            if v == nil then
                v = index(t, k)
                seen[k] = v
            end
            return v
        end
        mt.__index, mt.reads = mt.memo, {}
    end
    return snap
end

-- The member count the live snapshot was last checked against. The first read after it
-- changes takes the new size's look before anything paints (crossed, below).
local counted
local function unitStore()
    local n = GetNumGroupMembers and GetNumGroupMembers()
    if not secret(n) and n ~= counted then
        counted = n + 0
        crossed()
    end
    return memo(active)
end
local function sampleStore() return memo(preview) end

-- The tile's text as baselines from the body's top in reference px, then whether the name and
-- the percent show. A text box spans its size from ascent over the baseline. With both on, the
-- name and the percent take their two lines, overlapping when the tile is short for them. One
-- line sits where the approved art puts a single line, inside the body.
function Raid.Baselines(s)
    local body = s.height - s.stripHeight
    local A, ns, ps = Style.UNIT.ascent, s["name.size"], s["percent.size"]
    local name, percent = s["name.on"] == true, s["percent.on"] == true
    if name and percent then
        local nb = math.min(math.max(RA.name.floor, body * RA.name.base, A * ns), body)
        return nb, math.max(0, body - RA.percent.base), true, true
    end
    local function single(share, size)
        return math.max(0, math.min(math.max(body * share, A * size), body - (1 - A) * size))
    end
    return single(RA.name.single, ns), single(RA.percent.single, ps), name, percent
end

-- Where a state word and the name sit while a state shows, whatever the percent does: the
-- name's baseline (nil without a name), the word's baseline and its size, always the set size.
-- The word takes the percent's line under the name at the approved spots when the boxes
-- clear, else both pack to the body's top and foot, overlapping on a short tile.
function Raid.StateBaselines(s)
    local body = s.height - s.stripHeight
    local A, ns, ws = Style.UNIT.ascent, s["name.size"], s["state.size"]
    if s["name.on"] ~= true then
        return nil, math.max(0, math.min(math.max(body * RA.percent.single, A * ws), body - (1 - A) * ws)), ws
    end
    local nb = math.min(math.max(RA.name.floor, body * RA.name.base, A * ns), body)
    local pb = math.max(0, body - RA.percent.base)
    if nb + (1 - A) * ns <= pb - A * ws then return nb, pb, ws end
    return A * ns, body - (1 - A) * ws, ws
end

-- The name's inset from both sides, clear of the dispel square at its set size.
function Raid.NameInset(s)
    return RA.dispel.x + s["dispel.size"] + 1
end

-- Daylight UI's raid setup for raid size n, the live raid's when left out (UnitFrames
-- Raid.KeyFor): "raid" for 10, else "raid20" or "raid40" once that size stops following Raid 10.
-- An invalid n has none.
function Raid.SetupKey(n)
    if secret(n) then return nil end
    local at = n == nil and Raid.LiveSize() or size(n)
    if not at then return nil end
    if at == 10 then return "raid" end
    local follow = Daylight.Setting("UnitFrames", "raid" .. at .. ".follow")
    if secret(follow) or follow ~= false then return "raid" end
    return "raid" .. at
end

local function appearance(s, n)
    local cut = math.min(s.bevel, s.height / 2)
    local outline = s["text.outline"] and "OUTLINE" or ""
    local power = s.stripHeight > 0
    local nameBase, percentBase, showName, showPercent = Raid.Baselines(s)
    local u = {
        architecture = "v2", w = s.width / REF, h = (s.height - s.stripHeight) / REF, arrangement = "stack",
        powerHeight = math.max(1, s.stripHeight) / REF, gap = 0, showPower = power, showPowerText = false,
        showName = showName, showClassLabel = false, showAmount = false, showLevel = false, nameLimitLen = 0,
        showLeader = false, showPvP = false, showPercent = showPercent, bigNumber = true, percentSign = true,
        ["health.source"] = s["fill.source"], ["health.mode"] = s["fill.source"] == "custom" and "chromatic" or "solid",
        ["health.custom"] = s["fill.from"], ["health.custom2"] = s["fill.to"], ["health.alpha"] = s["fill.alpha"],
        -- The body is the tile above the strip, so its angle is the part of the tile's above it.
        -- Leaning top, the cut starts at the body's top; leaning bottom, it spans the body only.
        tileCut = cut, ["health.cut"] = s.lean == "bottom" and cut * (s.height - s.stripHeight) / s.height or cut,
        ["health.saturation"] = 1, ["health.brightness"] = 1,
        ["missing.color"] = s["well.color"], ["missing.alpha"] = s["well.alpha"],
        -- The rim is the whole tile's (rim below), so the body draws none of its own.
        ["border.size"] = 0, ["border.alpha"] = 0, ["border.damageFlash"] = false,
        ["border.healFlash"] = false,
        ["ghost.on"] = false, ["glow.strength"] = 0, ["identity.kind"] = "none", ["texture.kind"] = "smooth",
        ["bloom.saturation"] = 1, ["shadow.spread"] = 0, ["shadow.y"] = -s["shadow.y"],
        underline = { size = s["underline.size"], alpha = s["underline.alpha"], color = s["underline.color"],
            bottom = RA.underline.bottom },
        ["rail.on"] = false, ["rail.height"] = 0,
        ["name.source"] = s["name.source"] == "classdark" and "classdark" or "custom",
        ["name.custom"] = s["name.color"], ["name.font"] = RA.font,
        ["name.size"] = s["name.size"] / REF, ["name.align"] = "CENTER", ["name.x"] = 0,
        ["name.y"] = -nameBase / REF, ["name.outline"] = outline, ["name.shadow"] = s["name.shadow"],
        ["percent.align"] = "CENTER", ["percent.font"] = RA.font, ["percent.outline"] = outline,
        ["percent.shadow"] = s["percent.shadow"],
        ["percent.source"] = s["percent.source"] == "classdark" and "classdark" or "custom",
        ["percent.custom"] = s["percent.color"],
        ["percent.size"] = s["percent.size"] / REF, ["percent.x"] = 0,
        -- A hair off the half pixel, which the preview's scale, a rounding error off the live one, puts on either side.
        ["percent.y"] = -(percentBase + 1e-6) / REF,
        ["name.inset"] = Raid.NameInset(s),
        ["power.look"] = "C", ["power.cut"] = 0, ["power.tail"] = 0, ["power.tone.alpha"] = 0, ["power.shine.alpha"] = 0,
        ["power.slant.alpha"] = 0, ["power.fade.alpha"] = 0,
        ["power.source"] = s["strip.fill.source"] == "custom" and "custom" or "power",
        ["power.mode"] = s["strip.fill.source"] == "custom" and "chromatic" or "solid",
        ["power.custom"] = s["strip.fill.from"], ["power.custom2"] = s["strip.fill.to"],
        ["power.fill.texture"] = s["strip.fill.texture"], ["power.alpha"] = s["strip.fill.alpha"], ["power.saturation"] = 1, ["power.brightness"] = 1,
        ["power.missing.color"] = s["strip.well.color"], ["power.missing.alpha"] = s["strip.well.alpha"],
        ["power.border.source"] = "custom", ["power.border.alpha"] = 0, ["power.border.size"] = 0,
        ["power.bloom.alpha"] = 0, ["power.shadow.alpha"] = 0,
        ["predict.source"] = "custom", ["predict.look"] = s["predict.look"], ["cast.on"] = false,
        -- No rail: the aura plan measures from the tile alone.
        railHeight = 0,
        -- A snapshot is built fresh from the settings; it has nothing to migrate.
        schema = Layout.SCHEMA,
    }
    local stateName, stateBase, stateSize = Raid.StateBaselines(s)
    u["state.y"], u["state.size"], u["state.name"] = -stateBase / REF, stateSize, stateName ~= nil
    u["state.nameY"] = stateName and -stateName / REF or nil
    -- The foot of the name's line from the tile's top, in reference px: the icons stand under it (FrameIcons.lua).
    u.nameFoot = showName and nameBase + (1 - Style.UNIT.ascent) * s["name.size"] or 0
    for _, key in ipairs(follow.keys) do
        if type(u[key]) == "nil" then u[key] = s[key] end
    end
    u.setup = Raid.SetupKey(n)
    ns.GroupHeader.Rows(u, s, u.setup)
    u.rows = ns.PlayerAuras.MemberPlan(u)
    u.cue = ns.GroupHeader.CueLook(s)
    u.auraLook = ns.GroupHeader.MemberLook(s, u)
    return u
end

-- The rim outlines the whole tile, the power strip included (032 A raidTile's polygon). It
-- stands over the body's and the strip's materials and under the text.
local function tileHousing(f, key, id, level)
    local host = f[key]
    if not host then
        host = CreateFrame("Frame", nil, f.frame)
        host:SetAllPoints(f.frame)
        host:EnableMouse(false)
        f[key] = host
    end
    host:SetFrameLevel(math.max(0, f.health:GetFrameLevel() + level))
    return Render.Housing(host, { id = id })
end

-- The tile's outline in px for the rim, the bloom and the aggro stroke.
local function tileShape(f, st)
    local g = f.px
    return { w = g.W, h = g.frameH, scale = g.k / REF, cut = st.tileCut, side = "right", lean = st.lean,
        tail = ns.GroupHeader.Tail(st.tileCut, st.lean) }
end

local function rim(f, st, r)
    local b, sh = r.bloom, r.shadow
    r.bloom = { alpha = 0, color = b.color, sigma = b.sigma, spread = b.spread }
    r.shadow = { alpha = 0, color = sh.color, sigma = sh.sigma, spread = sh.spread, x = sh.x, y = sh.y }
    if not (f and f.px and f.frame and f.health) then return end
    local shape = tileShape(f, st)
    shape.comic = { keyline = r.comic.keyline, plate = r.comic.plate }
    r.comic.keyline, r.comic.plate = nil, nil
    shape.border = { color = r.border.color, alpha = st["rim.alpha"], size = st["rim.size"] }
    Render.HousingPaint(tileHousing(f, "raidRim", "raidRim", Render.MATERIAL_LEVELS.overlay), shape)
    -- The bloom and the shadow grow from the whole tile, its strip included, at the body's
    -- own soft level. The body draws neither.
    local soft = tileShape(f, st)
    soft.glow = { color = b.color, alpha = b.alpha, sigma = b.sigma, spread = b.spread }
    soft.shadow = { color = sh.color, alpha = sh.alpha, sigma = sh.sigma, spread = sh.spread, x = sh.x, y = sh.y }
    Render.HousingPaint(tileHousing(f, "raidSoft", "raidSoft", Player.BODY_UNDER + 1), soft)
end
Raid.Rim = function(f) return f and f.raidRim and f.raidRim.housing end
Raid.Soft = function(f) return f and f.raidSoft and f.raidSoft.housing end

-- The shared material, then the tile's own rim and bloom.
local function material(r, st, token, state, _, f)
    ns.GroupHeader.Material(r, st, token, state)
    rim(f, st, r)
end

-- The whole tile's outline as GroupHeader.Stroke takes it.
local function tileBox(f, st)
    local s = tileShape(f, st)
    local cut = st.tileCut * s.scale
    return { w = s.w, h = s.h, cut = cut, scale = s.scale,
        shape = { lean = st.lean == "bottom" and "bottom" or nil, tail = ns.GroupHeader.Tail(cut, st.lean) } }
end

-- 032 A: the aggro stroke follows the whole tile, 3 px inside its outline by default.
local function aggro(f, st)
    if f.px then ns.GroupHeader.Aggro(f, st, tileBox(f, st)) end
end

-- Leaning bottom, the slant's foot stands cut px in from the right. The strip in the tile's
-- foot stops there, so its square end stays inside the rim.
local function powerFit(pg, st, g)
    if st.lean ~= "bottom" or pg.free then return end
    pg.W = math.max(1, pg.W - math.ceil(st.tileCut * g.k / REF - 0.01))
end

local T = Player.TEXT_V2
-- The name keeps clear of the dispel square at the top left on both sides.
Raid.NAME_INSET = RA.dispel.x + RA.dispel.size + 1
Player.UNITS.raid = Player.Describe({
    name = "raid", key = "raid", member = true, player = false, mirror = true, ownAmount = true,
    piece = "raid", enabled = "raid.enabled", swap = "GROUP_ROSTER_UPDATE", material = material, aggro = aggro,
    range = true, rangeShared = true, powerFit = powerFit, auraRules = "party", markBox = tileBox,
    textV2 = { name = { inset = Raid.NAME_INSET, base = 0, size = RA.name.size, fit = true }, amount = T.amount,
        powerText = T.powerText, percent = { base = 0, inset = 0 } },
    draws = { swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
        pvpTimer = false },
    events = { "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED",
        "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED",
        "UNIT_FLAGS", "UNIT_CONNECTION" },
})

-- In a raid; with Daylight UI's "raid frames in a party", in a party too.
local IN_RAID = "[@raid1,exists] show; hide"
local IN_GROUP = "[@raid1,exists] show; [@party1,exists][group:party] show; hide"
local holder, layout
local headers = {}

-- Each size's spot is a plain frame on that size's mover, as large as every group it shows, so a saved place
-- is the center of them all. The holder, as large, hangs on the spot of the size in use (UnitFrames
-- Raid.PlaceHolder). The unlock handle covers only the groups the size can have.
local spots, fitted = {}, {}
-- The handles start on one place, so each name takes its own line.
local LABEL_ROW = { [10] = 14, [20] = 0, [40] = -14 }
local function label(n) return "PenUltimate UI raid " .. n end
local attribute = ns.GroupHeader.Attribute

local function memberUnit(unit)
    if secret(unit) or type(unit) ~= "string" then return nil end
    if unit == "player" or unit:match("^party[1-4]$") or unit:match("^raid%d%d?$") then return unit end
end

-- 032 A puts the square at the tile's top left on either lean.
local cues = ns.GroupHeader.Auras({
    unit = memberUnit, cue = { x = RA.dispel.x, y = RA.dispel.y, follow = false },
    live = function() return group.running and ns.IsOn("enabled") and ns.IsOn("raid.enabled") end,
    pending = function() return group.Pending() end,
})
Player.UNITS.raid.groupAuras = cues

-- Daylight UI's raid takes a party only where its party frames step aside for it
-- (UnitFrames Party.lua hides for Raid.InParty). Its own party reads the raid switch
-- the stand-in turned off, so it stays up. Ours takes the party only while Daylight
-- UI's party is off: stood in for by PenUltimate UI's Party, which steps aside, or off.
local function inParty()
    local v = Daylight.Setting("UnitFrames", "raid.showInParty")
    local party = Daylight.Setting("UnitFrames", "party.enabled")
    return not secret(v) and v == true and not secret(party) and party == false
end

function Raid.Header(i) return headers[i or 1] end
function Raid.Holder() return holder end
function Raid.Spot(n) return spots[size(n)] end
-- Slot (group - 1) * 5 + member, in each header's display order.
function Raid.Tile(i) return group.tiles[i] end
function Raid.StoodIn() return group.StoodIn() end
function Raid.Pending() return group.Pending() end
function Raid.Why() return group.Why() end
function Raid.Layout() return layout end
-- Whether PenUltimate UI's raid is up and also shows in a party.
function Raid.Running() return group.running == true and group.driving == IN_GROUP end

local function build(i, b, art, unit)
    local tile = Player.New({ key = "raid" .. i, description = Player.UNITS.raid, unit = unit, button = b,
        store = unitStore, auras = true })
    tile.Build(art)
    cues.Watch(tile, b, function() return group.running and group.buttons[i] == b end)
    return tile
end

-- Builds what is missing. A failed build resumes at the first missing header on the next apply.
local function create()
    if not holder then
        local frame = CreateFrame("Frame", "PenUltimateUIRaidHolder", UIParent)
        local w = Geometry.SizePx(UIParent)
        local home = { x = w and -Geometry.Px(UIParent, w * 0.3) or -400, y = 160 }
        frame:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
        frame:SetSize(GROUPS * (RA.tile.w + RA.groupSpacing) / REF, PER * (RA.tile.h + RA.spacing) / REF)
        -- Cooldown groups attach to a mover's frame by its key, so the shared mover stays on the
        -- holder, suspended: it places nothing and has no handle.
        Layout.Mover(frame, "raid", "PenUltimate UI raid", home)
        Layout.Active("raid", false)
        -- The smallest comes last, so its handle lies on top of the larger ones.
        for i = #Raid.SIZES, 1, -1 do
            local n = Raid.SIZES[i]
            local spot = CreateFrame("Frame", nil, UIParent)
            spot:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
            spot:SetSize(frame:GetSize())
            Layout.Mover(spot, MOVER[n], label(n), home)
            spots[n] = spot
        end
        holder = frame
    end
    for i = #headers + 1, GROUPS do
        local h = CreateFrame("Frame", "PenUltimateUIRaidGroup" .. i .. "Header", holder, "SecureGroupHeaderTemplate")
        h:Hide()
        h:SetAttribute("template", "SecureUnitButtonTemplate, PingableUnitFrameTemplate")
        h:SetAttribute("showPlayer", true)
        h:SetAttribute("showSolo", false)
        h:SetAttribute("groupFilter", tostring(i))
        h:SetAttribute("maxColumns", 1)
        h:SetAttribute("unitsPerColumn", PER)
        h:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
        headers[i] = h
        group.Adopt(h)
    end
end

-- FrameXML can set a child attribute without firing OnAttributeChanged.
local function sameButtons()
    for gi, h in ipairs(headers) do
        for j = 1, PER do
            if group.buttons[(gi - 1) * PER + j] ~= attribute(h, "child" .. j) then return false end
        end
    end
    return true
end

local SHAPE = { "w", "h", "gap", "across", "groups", "rows", "up", "left", "sort", "party" }
local function same(a, b)
    if not a then return false end
    for _, key in ipairs(SHAPE) do
        if a[key] ~= b[key] then return false end
    end
    return true
end

-- Where group gi's member j sits from the holder's starting corner, in px.
function Raid.Offset(l, gi, j)
    local along, over = (j - 1) * ((l.rows and l.w or l.h) + l.gap), (gi - 1) * ((l.rows and l.h or l.w) + l.across)
    local x, y = l.rows and along or over, l.rows and over or along
    return l.left and -x or x, l.up and y or -y
end

-- The grid settings s and their snapshot u draw at frame at's scale (the holder's when left out),
-- in px of its units.
local function shape(s, u, at)
    local holder = at or holder
    local k = Layout.PxPerUnit() * Layout.Scale(holder)
    local g = Player.Geometry(u, k, true)
    local l = {
        w = Geometry.Px(holder, g.W), h = Geometry.Px(holder, g.frameH),
        gap = Geometry.Px(holder, Layout.Px(s.spacing, k / REF)),
        across = Geometry.Px(holder, Layout.Px(s.groupSpacing, k / REF)),
        groups = s.groups, rows = s.direction == "rows", up = s.growV == "up", left = s.growH == "left",
        sort = s.sortBy, party = inParty(),
    }
    l.corner = (l.up and "BOTTOM" or "TOP") .. (l.left and "RIGHT" or "LEFT")
    return l
end

-- The size of a grid of the first groups, every group shown when left out.
local function extent(l, groups)
    groups = groups or l.groups
    local long = PER * (l.rows and l.w or l.h) + (PER - 1) * l.gap
    local wide = groups * (l.rows and l.h or l.w) + (groups - 1) * l.across
    return l.rows and long or wide, l.rows and wide or long
end

-- How many of the groups shown size n can have.
local function used(l, n) return math.min(l.groups, n / PER) end

-- Sizes size n's spot to its whole grid, trims its handle to the groups it can have, and returns the grid.
-- u is a snapshot just taken; without one the last grid holds until the size's settings or scale change.
-- Out of combat only.
fit = function(n, u)
    local spot, s, f = spots[n], Raid.Settings(n), fitted[n]
    local scale = Layout.Scale(spot)
    local k = Layout.PxPerUnit() * scale
    if f and not u and f.s == s and f.k == k and f.scale == scale then return f.grid end
    local l = shape(s, u or appearance(s, n), spot)
    fitted[n] = { s = s, k = k, scale = scale, grid = l }
    local w, h = extent(l)
    local usedW, usedH = extent(l, used(l, n))
    spot:SetSize(w, h)
    Daylight.Mover.Trim(Layout.MoverKey(MOVER[n]), { scale = scale, label = Layout.HandleLabel(label(n)), dy = LABEL_ROW[n],
        left = l.left and w - usedW or 0, right = l.left and 0 or w - usedW,
        top = l.up and h - usedH or 0, bottom = l.up and 0 or h - usedH })
    return l
end

-- Hangs the holder on size n's spot, at its scale. Out of combat only.
local function stand(n)
    local spot = spots[n]
    if holder:GetScale() ~= spot:GetScale() then holder:SetScale(spot:GetScale()) end
    holder:SetPoint("CENTER", spot, "CENTER", 0, 0)
end

-- The last group shown with someone in it.
local function lastGroup()
    local n, last = GetNumGroupMembers(), 0
    if secret(n) then return last end
    for i = 1, n do
        local _, _, at = GetRaidRosterInfo(i)
        if not secret(at) and type(at) == "number" and at <= layout.groups then last = math.max(last, at) end
    end
    return last
end

-- PenUltimate UI's raid while it runs, for the pets beside it (Daylight.GroupPets.Raid). edge is a frame over the groups its
-- size can have and any with someone in it, as the holder has room for every group shown. FitEdge sizes it, out of combat only.
local beside = {}
function Raid.Beside()
    return group.running and beside.edge and beside or nil
end
function Raid.FitEdge()
    if not (group.running and layout) then return end
    local edge = beside.edge or CreateFrame("Frame", nil, holder)
    edge:ClearAllPoints()
    edge:SetPoint(layout.corner, holder, layout.corner)
    edge:SetSize(extent(layout, math.max(used(layout, using), lastGroup())))
    beside.edge, beside.holder, beside.grid, beside.visibility = edge, holder, layout, group.driving
end

-- The live raid always takes its own size's settings (using, set by the group's settings
-- below). /dui test's samples never reconfigure its secure headers.
local function prepare(s)
    active = appearance(s, using)
    Daylight.Mover.HandOn(SHARED, FULL)
    if #headers < GROUPS then create() end
    for _, key in ipairs(MOVERS) do Layout.Active(key, true) end
    local l = fit(using, active)
    stand(using)
    for _, n in ipairs(Raid.SIZES) do
        if n ~= using then fit(n) end
    end
    -- Repainting ink and materials must not hide the members or reset their
    -- secure anchors. Compare the snapped button dimensions at the live scale.
    if group.driving and same(layout, l) and sameButtons() then return true end
    group.Pause()
    layout = l
    holder:SetSize(extent(l))
    for gi, h in ipairs(headers) do
        local x, y = Raid.Offset(l, gi, 1)
        h:ClearAllPoints()
        h:SetPoint(l.corner, holder, l.corner, x, y)
        if l.rows then
            h:SetAttribute("point", l.left and "RIGHT" or "LEFT")
            h:SetAttribute("xOffset", l.left and -l.gap or l.gap)
            h:SetAttribute("yOffset", 0)
            h:SetAttribute("columnAnchorPoint", l.up and "BOTTOM" or "TOP")
        else
            h:SetAttribute("point", l.up and "BOTTOM" or "TOP")
            h:SetAttribute("xOffset", 0)
            h:SetAttribute("yOffset", l.up and l.gap or -l.gap)
            h:SetAttribute("columnAnchorPoint", l.left and "RIGHT" or "LEFT")
        end
        -- A group past the shown count lists nobody. In a party every member is
        -- in group one, so only that header takes the party.
        h:SetAttribute("showRaid", gi <= l.groups)
        h:SetAttribute("showParty", gi == 1 and l.party)
        h:SetAttribute("groupBy", l.sort == "role" and "ASSIGNEDROLE" or nil)
        h:SetAttribute("sortMethod", l.sort == "name" and "NAME" or "INDEX")
        group.Fill(h, PER)
    end
    for gi, h in ipairs(headers) do
        for j = 1, PER do
            local b = attribute(h, "child" .. j)
            if not b then return false end
            b:ClearAllPoints()
            b:SetSize(l.w, l.h)
            local i = (gi - 1) * PER + j
            if group.buttons[i] ~= b then group.Slot(i, b, build) end
        end
    end
    return true
end

local function visibility()
    return inParty() and IN_GROUP or IN_RAID, nil
end

-- The raid's list selections read Daylight UI's rows for the raid's size; its holders follow
-- spell edits.
local function preference(scope, path)
    if scope ~= "UnitFrames" then return false end
    return path == "raid.showInParty" or path == "party.enabled" or path:match("^raid%d+%.follow$") ~= nil
        or path:match("^raid%d*%.pets%.show$") ~= nil or ns.GroupHeader.RowSetting("raid%d*", path)
end

-- /dui test: as many samples as the page's size (10, 20 or 40) in the groups shown.
-- The player comes first with the real name, class and level. The rest are plain fixtures of
-- mixed classes and roles: one dead, one ghost, one offline, one out of range, one tanking,
-- one debuff the player could dispel, one private debuff, an incoming heal and a shield.
local ROSTER = {
    { "Briscol", "SHAMAN", 86 }, { "Dawnguard", "PALADIN", 53, "HEALER" }, { "Ironfell", "WARRIOR", 31 },
    { "Quickblade", "ROGUE", 96 }, { "Pinno", "DRUID", 82 }, { "Frostweaver", "MAGE", 100 },
    { "Soulbinder", "WARLOCK", 67 }, { "Dawnwhisper", "PRIEST", 44, "HEALER" }, { "Wildstrider", "HUNTER", 91 },
    { "Ashen", "MAGE", 75 }, { "Kestrel", "ROGUE", 100 }, { "Valen", "PRIEST", 29, "HEALER" },
    { "Ember", "WARLOCK", 94 }, { "Hollow", "PALADIN", 68, "TANK" }, { "Morrow", "HUNTER", 12 },
    { "Sable", "DRUID", 87, "HEALER" }, { "Riven", "WARRIOR", 62, "TANK" }, { "Nyx", "SHAMAN", 100, "HEALER" },
    { "Cinder", "MAGE", 36 }, { "Vale", "ROGUE", 78 },
    { "Thorne", "WARRIOR", 88, "TANK" }, { "Lumen", "PRIEST", 72, "HEALER" }, { "Grimble", "WARLOCK", 58 },
    { "Rook", "HUNTER", 97 }, { "Saffi", "MAGE", 64 }, { "Bramble", "DRUID", 100, "HEALER" },
    { "Shade", "ROGUE", 41 }, { "Tidewell", "SHAMAN", 83, "HEALER" }, { "Corvin", "PALADIN", 90 },
    { "Wren", "HUNTER", 55 }, { "Halden", "WARRIOR", 77 }, { "Mirela", "PRIEST", 100 },
    { "Fenwick", "MAGE", 69 }, { "Ossian", "WARLOCK", 93 }, { "Ivy", "DRUID", 48 },
    { "Calder", "SHAMAN", 81 }, { "Brea", "ROGUE", 66 }, { "Tamsin", "PALADIN", 100, "HEALER" },
    { "Osric", "HUNTER", 73 }, { "Elow", "MAGE", 95 },
}
Raid.SAMPLES = #ROSTER
local LAST = { "Ashford", "Hale", "Stonehand", "Vane", "Marrow", "Brightwater", "Thorn" }
local POWER = { WARRIOR = { 1, "RAGE" }, ROGUE = { 3, "ENERGY" } }
local specimens = {}
for i, r in ipairs(ROSTER) do
    local class, power = r[2], POWER[r[2]] or { 0, "MANA" }
    specimens[i] = {
        index = i, role = r[4] or "DAMAGER", unit = "raid" .. i, UnitIsPlayer = true, UnitName = r[1],
        UnitLastName = LAST[(i - 1) % #LAST + 1], UnitLevel = 60,
        UnitClass = function() return class, class end,
        UnitHealth = r[3], UnitHealthMax = 100, UnitHealthPercent = r[3],
        UnitPower = (i * 37 + 68) % 101, UnitPowerMax = 100, UnitPowerType = function() return power[1], power[2] end,
        UnitIsConnected = true, UnitIsDead = false, inRange = true,
    }
end
-- Use the factory's normal name, level and class safeguards for the player.
local own = specimens[1]
own.role, own.unit, own.UnitName, own.UnitClass, own.UnitLevel = nil, "player", function() return Daylight.UnitName("player", "raid") end, UnitClass, UnitLevel
specimens[2].debuff = { { icon = "frost", time = "6s", dispel = "Magic" } }
specimens[6].debuff = { { icon = "sunder", time = "14s", count = "2" }, { icon = "shadowBolt", time = "20s", dispel = "Curse" } }
specimens[9].cc = { { icon = "polymorph", time = "4s" } }
specimens[5].targeted = true
specimens[3].UnitIsDead, specimens[3].UnitHealth, specimens[3].UnitHealthPercent = true, 0, 0
specimens[8].UnitIsGhost, specimens[8].UnitHealth, specimens[8].UnitHealthPercent = true, 0, 0
specimens[12].UnitIsConnected = false
specimens[14].UnitThreatSituation = 3
specimens[15].inRange = false
specimens[17].private = "shadowBolt"
specimens[1].icons, specimens[7].icons = { marker = 8, leader = true }, { marker = 2 }
specimens[4].UnitGetIncomingHeals, specimens[9].UnitGetTotalAbsorbs = 12, 8

-- The samples' size, its snapshot (preview, above) and its grid. The live raid's own size
-- lends them the live snapshot and grid.
local shown, sampleLayout
function Raid.SampleLayout() return sampleLayout end

local ROLE = { TANK = 1, HEALER = 2, DAMAGER = 3 }

-- Sorts a list of fixtures, one group's, by the page's sort.
function Raid.Order(list, sort)
    table.sort(list, function(a, b)
        if sort == "name" then return a.UnitName < b.UnitName end
        if sort == "role" and a.role ~= b.role then return ROLE[a.role] < ROLE[b.role] end
        return a.index < b.index
    end)
    return list
end

-- For the Settings Preview: copies of the first n test fixtures, the snapshot a tile draws size
-- n's settings from, and the grid they draw on frame at.
function Raid.Specimens(n)
    local out = {}
    for i = 1, n do
        out[i] = {}
        for k, v in pairs(specimens[i]) do
            if k ~= "tile" then out[i][k] = v end
        end
    end
    return out
end
function Raid.Look(s, n) return memo(appearance(s, n)) end
Raid.Shape = shape

-- How many samples show: the page's size, in the groups shown (UnitFrames Raid.Room).
local function sampleCount()
    return math.min(shown, sampleLayout.groups * PER)
end

local sampleHost, cover, samples, order
function Raid.Sample(i) return samples and samples[i] end
-- The fixture shown in sample slot i.
function Raid.Fixture(i) return order and order[i] end
-- The frame that keeps clicks off the live raid while the samples show.
function Raid.Cover() return cover end

local function hideSamples()
    if not samples then return end
    sampleHost:Hide()
    cover:Hide()
    for _, art in ipairs(group.art) do art:Show() end
    samples, order = nil, nil
    for _, fx in ipairs(specimens) do
        if fx.tile then fx.tile.SetUnit(nil) end
    end
end

local function showSamples()
    shown = Raid.Editing()
    if shown == using then
        preview, sampleLayout = active, layout
    else
        local s = Raid.Settings(shown)
        preview = appearance(s, shown)
        sampleLayout = fit(shown, preview)
    end
    if not sampleHost then
        sampleHost = CreateFrame("Frame", nil, spots[shown])
        sampleHost:Hide()
        sampleHost:EnableMouse(true)
        -- A button with hidden art still accepts clicks. Cover the whole live raid without touching any
        -- bindings. A header's child is up only while the raid is, wherever the holder goes.
        cover = CreateFrame("Frame", nil, headers[1])
        cover:SetAllPoints(holder)
        cover:EnableMouse(true)
    end
    if sampleHost:GetParent() ~= spots[shown] then sampleHost:SetParent(spots[shown]) end
    sampleHost:ClearAllPoints()
    sampleHost:SetPoint(sampleLayout.corner, spots[shown], sampleLayout.corner)
    sampleHost:SetSize(extent(sampleLayout, used(sampleLayout, shown)))
    local level = headers[1]:GetFrameLevel()
    for _, b in ipairs(group.buttons) do level = math.max(level, b:GetFrameLevel()) end
    sampleHost:SetFrameLevel(level + 1)
    cover:SetFrameLevel(level + 1)
    local n = sampleCount()
    -- Each group of five sorts on its own, as its header would. The player keeps the first slot.
    samples, order = {}, {}
    for first = 1, n, PER do
        local list = {}
        for i = first, math.min(n, first + PER - 1) do
            if specimens[i] ~= own then list[#list + 1] = specimens[i] end
        end
        Raid.Order(list, sampleLayout.sort)
        if first == 1 then table.insert(list, 1, own) end
        for _, fx in ipairs(list) do order[#order + 1] = fx end
    end
    for i, fx in ipairs(order) do
        local tile = fx.tile
        if not tile then
            tile = Player.New({ key = "raid.sample" .. fx.index, description = Player.UNITS.raid, fixture = fx,
                store = sampleStore, events = false, auras = true })
            tile.Build(sampleHost)
            fx.tile = tile
        end
        samples[i] = tile
        local frame = tile.Frame().frame
        local x, y = Raid.Offset(sampleLayout, math.floor((i - 1) / PER) + 1, (i - 1) % PER + 1)
        frame:ClearAllPoints()
        frame:SetPoint(sampleLayout.corner, sampleHost, sampleLayout.corner, x, y)
        tile.SetUnit(fx.unit, true)
    end
    -- A started tile shows its frame, so a sample past the count stops instead.
    for i = n + 1, #specimens do
        local tile = specimens[i].tile
        if tile then
            tile.SetUnit(nil)
            tile.Frame().frame:Hide()
        end
    end
    for _, art in ipairs(group.art) do art:Hide() end
    cover:Show()
    sampleHost:Show()
end

-- A size's mover was placed or scaled (key), or every layout may have changed (nil).
local function placed(key)
    local n = SIZE_OF[key]
    if not n or n == using then return group.Placed(key) end
    local was = fitted[n] and fitted[n].k
    fit(n)
    if fitted[n].k ~= was and samples and shown == n then group.Redraw() end
end

-- Size n back to its first spot; its scale stays. False in a fight or while its handle is locked. Before the raid is
-- built its saved spot goes, and a spot saved for every size is handed to each first, so the others keep it.
function Raid.CanPlace(n)
    return MOVER[size(n)] ~= nil and not InCombatLockdown()
        and Daylight.Mover.Locked(Layout.MoverKey(MOVER[n])) == false
end
function Raid.ResetPosition(n)
    if not Raid.CanPlace(n) then return false end
    if not Raid.Spot(n) then Daylight.Mover.HandOn(SHARED, FULL) end
    return Daylight.Mover.ResetPosition(Layout.MoverKey(MOVER[n]))
end

-- Party's step-aside reads Raid.Running(). Tell it when that answer changes.
local shownInParty = false
local function changed()
    ns.GroupPets.Raid()
    local now = Raid.Running()
    if now == shownInParty then return end
    shownInParty = now
    if ns.Party and ns.IsOn("party.enabled") then ns.Party.Apply() end
end

group = ns.GroupHeader.New({
    key = "raid", piece = "raid", switch = "raid.enabled", label = "PenUltimate UI raid",
    reasons = {
        master = "PenUltimate UI is turned off (Enabled, on PenUltimate UI's page in Daylight UI's options).",
        off = "The raid is off.",
        refused = "Daylight UI's raid is off or another owner controls it.",
        slots = "The raid headers could not prepare all forty buttons.",
        cast = "Click-casting is unavailable.",
        preferences = "Daylight UI's raid preferences are unavailable.",
        start = "The raid could not start.",
    },
    unit = memberUnit, prepare = prepare,
    settings = function()
        using = Raid.LiveSize()
        return Raid.Settings(using)
    end, visibility = visibility,
    preference = preference, changed = changed, movers = MOVERS, placed = placed,
    holder = function() return holder end,
    release = function(tile) cues.SyncPrivate(cues.Set(tile)) end,
    -- Forever's state driver and every roster update assign all forty children again.
    keepUnit = true,
    sample = { show = showSamples, hide = hideSamples,
        shown = function() return samples ~= nil and shown == Raid.Editing() and #samples == sampleCount() end },
})
Raid.Apply = group.Apply

-- The page's size pick redraws /dui test's samples. The live raid keeps its own size.
function Raid.Picked() group.Redraw() end

local roster = CreateFrame("Frame")

-- A raid that crosses ten or twenty players takes that size's settings, Daylight UI's setup
-- and its lists, each applied only as far as the two sizes differ:
--   * the same settings and setup share the snapshot and the grid; nothing is reapplied;
--   * PAINT settings alone take the new size's snapshot out of combat, before any tile
--     paints. Every running tile swaps on the same roster update and draws it once, and
--     nothing is laid out again;
--   * anything else applies: the grid only when its shape changed, each tile laid out once.
-- The holder goes to the new size's spot with it. In combat the tiles and headers keep the old size
-- and place until the fight ends. Sizes that look the same wait without holding up the group's other work.
-- Returns whether the crossing needs no apply now.
crossed = function()
    if not (group.running and active) then return true end
    local n = Raid.LiveSize()
    if n == using then return true end
    if Raid.SetupKey(n) ~= active.setup then return false end
    local how = differs(n, using)
    if how == "layout" or spots[n]:GetScale() ~= spots[using]:GetScale() then return false end
    if InCombatLockdown() then
        if how == "paint" then return false end
        roster:RegisterEvent("PLAYER_REGEN_ENABLED")
        return true
    end
    if how == "paint" then active = appearance(Raid.Settings(n), n) end
    using = n
    fit(n, active)
    stand(n)
    return true
end

roster:RegisterEvent("GROUP_ROSTER_UPDATE")
roster:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent(event)
        return Raid.Apply()
    end
    if not (group.running and active) then return end
    if Raid.SetupKey(Raid.LiveSize()) ~= active.setup then return Raid.Apply() end
    if not crossed() then Raid.Apply() end
end)
