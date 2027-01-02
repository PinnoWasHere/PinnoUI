-- The Party, Raid and Portraits pages' Settings Previews (docs/tasks/p3-preview-groups.yaml).
--
-- Party and Raid draw the frames' own tiles (Player.New on their descriptions) on fixtures, on a
-- plain host in the preview world: no events, no secure frame, no read of a live member, nothing
-- saved. Portraits draws the class art alone on General and the unit's own preview on the
-- Player, Target and Party sections, from the page's settings while the portraits are off too.

local _, ns = ...
if not ns.ready then return end

local Player, Party, Raid, Portrait = ns.Player, ns.Party, ns.Raid, ns.Portrait
local Layout, Geometry, Style = ns.Layout, ns.Geometry, ns.Style
local WPv, Workspace, UP, Controls = ns.WorkspacePreview, ns.Workspace, ns.WorkspaceUnitParts, ns.Controls
local REF = Player.REF

local GP = {}
ns.WorkspaceGroupPreview = GP

local floor, max, min = math.floor, math.max, math.min

-- == Fixtures ==

-- A tile's auras, as WorkspaceUnitParts lists them (icon, left, dur, count, dispel, mine, cure),
-- soonest to end first. A full tile carries as many as any count can ask for, a short one these.
-- heal: one of your class's heals and shields.
local BUFF = { renew = { icon = "renew", left = 8, dur = 15, mine = true, heal = true },
    shield = { icon = "shield", left = 12, dur = 30, mine = true, heal = true },
    fortitude = { icon = "fortitude", left = 540, dur = 1800 } }
-- What a full tile carries: the Player and Target sample's buffs, two in three a heal or shield of yours.
local FULL = { step = UP.BUFFS.step }
for i, a in ipairs(UP.BUFFS) do FULL[i] = setmetatable(i < 3 and { mine = true, heal = true } or {}, { __index = a }) end
local PRIVATE = { "shadowBolt", "frost", "sunder", "shadowBolt" }

-- A debuff of dispel type kind that you can dispel, the first to end.
local function debuff(kind) return { icon = "frost", left = 3, dur = 18, dispel = kind, cure = true } end

-- The player's class for "Your class". It never changes, so it is read here, as the addon loads,
-- and no preview reads a unit.
local ownName, ownToken = UnitClass("player")
if issecretvalue and (issecretvalue(ownName) or issecretvalue(ownToken)) then ownName, ownToken = nil, nil end
local function ownClass() return ownName, ownToken end

-- The state each of these colors shows on: setting -> the fixture's field and its value. A page
-- can show fewer tiles than it has states, so one tile always in sight takes the state whose color
-- changed last while no other tile in sight has it (fixture's takes, newGroup's read).
local SHOWN_ON = {}
for _, t in ipairs(Style.PARTY.dispel.types) do SHOWN_ON["dispel." .. t] = { "dispel", t } end
for _, state in ipairs(ns.PlayerTiming.STATES) do
    for i = 1, 3 do SHOWN_ON[ns.PlayerTiming.STATE_GROUP[state] .. ".color" .. i] = { "castState", state } end
end

local function sameColor(a, b)
    if a == b then return true end
    return type(a) == "table" and type(b) == "table" and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

-- Fixture fx's health calculator, its health out of 100.
local function calculator(fx, heals)
    local function health()
        local h = fx.UnitHealth
        if type(h) == "function" then return h() end
        return h
    end
    return WPv.HealCalculator(heals, health, function() return 100 end)
end

-- One tile's fixture: its plain values, the ones the column's Class and Health inputs drive
-- while it is the subject, and what each lineup changes ("states", "cast" and "icons", the sections
-- of those names; "all" everywhere else). o.buffs and o.debuff are its auras, with every other one on a
-- full tile; o.control gives it as many crowd control effects as can show; o.yours marks the player's own. takes makes it the tile that takes the state last edited
-- (group.shows), and holds the one it shows before any edit. group is its tile set.
local HERE = { control = true, lineups = true, heals = true, takes = true, full = true, buffs = true, debuff = true, yours = true }
local function fixture(group, base, o)
    local fx = { index = base.index, role = base.role, unit = base.unit, lineups = o.lineups or {} }
    for _, k in ipairs({ "index", "role", "unit", "buff", "debuff", "cc", "targeted" }) do base[k] = nil end
    for k, v in pairs(o) do
        if not HERE[k] then base[k] = v end
    end
    local bound = WPv.Bind(WPv.Copy(base), { class = true, other = not o.yours })
    -- The value field this tile holds of its own, and the one it takes.

    local holds = { dispel = o.debuff and o.debuff.dispel, castState = o.lineups and o.lineups.cast and o.lineups.cast.castState }
    function fx.Holds(field) return holds[field] end
    local function taken(field)
        if not o.takes then return nil end
        local v = group.shows[field]
        for _, other in ipairs(group.order) do
            if v and other.Holds(field) == v then v = nil end
        end
        return v or o.takes[field]
    end

    -- Its auras, and the containers that show them.

    local buffs, debuffs, boxes = {}, {}, {}
    for i, name in ipairs(o.buffs or {}) do buffs[i] = BUFF[name] end
    if o.full then buffs = UP.Carried(FULL) end
    local bare = o.debuff or o.takes and { icon = "frost", left = 3, dur = 18 }
    debuffs[1] = bare or nil
    if o.full then
        for _, a in ipairs(UP.Carried(UP.DEBUFFS)) do debuffs[#debuffs + 1] = a end
    end
    for i = 1, o.control and 4 or 0 do debuffs[#debuffs + 1] = { icon = "polymorph", left = 4.5 + i, dur = 10, control = true } end
    table.sort(debuffs, function(a, b) return a.left < b.left end)
    local function auras(harmful) return harmful and debuffs or buffs end
    fx.Auras, fx.data, fx.heals, fx.yours, fx.takes = auras, base, o.heals, o.yours, o.takes

    -- The type of the first debuff, after an edit of a type's color.

    function fx.Retype()
        local kind = taken("dispel")
        if not o.takes or debuffs[1].dispel == kind then return end
        debuffs[1] = kind and debuff(kind) or bare
        UP.Reread(boxes)
    end

    function fx.auraRow(parent, unit, opts) return UP.MemberRow(parent, opts, auras, boxes, group.Player) end
    function fx.auraBox(parent) return UP.MemberBox(parent, auras, boxes) end

    setmetatable(fx, { __index = function(_, k)
        if k == "castState" and group.lineup == "cast" and taken(k) then return taken(k) end
        local lineup = fx.lineups[group.lineup]
        if lineup and lineup[k] ~= nil then return lineup[k] end
        return (group.subject == fx and bound or base)[k]
    end })
    base.UnitGetIncomingHeals = o.heals and (o.heals.mine or 0) + (o.heals.others or 0) or nil
    base.UnitGetTotalAbsorbs = o.heals and o.heals.shield or nil
    bound.UnitGetIncomingHeals, bound.UnitGetTotalAbsorbs = base.UnitGetIncomingHeals, base.UnitGetTotalAbsorbs
    if o.heals then
        local calc = calculator(fx, o.heals)
        base.healCalculator, bound.healCalculator = calc, calc
    end
    return fx
end

local OFFLINE, DEAD = { UnitIsConnected = false }, { UnitIsDead = true, UnitHealth = 0, UnitHealthPercent = 0 }
local GHOST = { UnitIsGhost = true, UnitHealth = 0, UnitHealthPercent = 0 }

-- == Tiles ==

-- What a held slider's key changes on a tile. "paint" keys are colors and opacities
-- (Raid.PAINT); any key not named here lays the tile out in full, the dispel square's size with
-- them, since a raid tile's name keeps clear of it.
local function kindOf(key)
    if key == "spacing" or key == "groupSpacing" or key == "groups" then return "place" end
    if Raid.PAINT[key] then return "paint" end
    if key:find("^predict") then return "predict" end
    if key:find("^aggro%.") then return "aggro" end
    if key:find("^mark%.") then return "mark" end
    if key == "cast.height" or key == "cast.gap" then return "full" end     -- the rows under the body share its layout
    if key:find("^cast") then return "cast" end
    if key == "dispel.size" then return "full" end
    if key:find("^buff%.") or key:find("^debuff%.") or key:find("^cc%.") or key:find("^private%.") or key:find("^aura")
        or key:find("^dispel") then return "auras" end
    return "full"
end

local function eachPart(tile, fn)
    for _, p in ipairs(tile.Parts() or {}) do fn(p) end
end

local function portraitPart(p)
    if p.Spot then p.Layout() end
end
local function castPart(p)
    if p.cast then p.Layout() end
end

local DRAW = {
    place = function() end,
    paint = function(tile)
        tile.Colors()
        tile.Refresh()
    end,
    predict = function(tile, _, key) tile.Redraw(key) end,
    -- A size or opacity of 0 leaves no stroke, so whether it shows is read again with it.
    aggro = function(tile, look, _, fx)
        if fx.UnitThreatSituation ~= 3 then return end
        tile.description.aggro(tile.Frame(), look)
        tile.Threat()
    end,
    mark = function(tile) tile.mark.Layout() end,
    cast = function(tile) eachPart(tile, castPart) end,
    auras = function(tile) tile.AuraRoom() end,
    icons = function(tile)
        tile.icons.Layout()
        tile.Rail()
    end,
    portrait = function(tile)
        eachPart(tile, portraitPart)
        tile.AuraRoom()
    end,
}

-- Drawing a whole group again takes longer than a frame has. While a slider is held the subject
-- takes each value at once and the others follow in turn, one a frame, each with the newest value
-- (draw(item, how, key)). The gesture's end draws them all.
local function newTurns(draw)
    local t, queue, waiting = {}, {}, {}
    local host, held

    function t.Settle()
        for i = #queue, 1, -1 do waiting[queue[i]], queue[i] = nil, nil end
        if host then host:SetScript("OnUpdate", nil) end
    end

    local function follow()
        local item = table.remove(queue, 1)
        if not item then return t.Settle() end
        local how = waiting[item]
        waiting[item] = nil
        draw(item, how, held)
    end

    -- item's turn comes at on's next frames. One waiting to be drawn in full still is.
    function t.Later(on, item, how, key)
        host, held = on, key
        if not waiting[item] then queue[#queue + 1] = item end
        if waiting[item] ~= "full" then waiting[item] = how end
        host:SetScript("OnUpdate", follow)
    end

    function t.Waiting() return #queue end
    return t
end

-- What a draw is for, from the one asking for it. last is the preview's own note of its last draw.
--   "key"    a held slider moved, and its key
--   "fit"    a measure moved that slider's last draw to another scale
--   "input"  one of the column's inputs changed
--   "whole"  anything else: a page opened, a setting changed elsewhere, a slider let go. What
--            changed since the last draw is unknown, so everything is drawn.
local function purpose(last)
    local key, cause = Workspace.HeldKey(), Workspace.Cause()
    local why = key and "key" or cause == "fit" and last.held and "fit" or cause == "input" and "input" or "whole"
    last.held = why == "key" or why == "fit"
    return why, key
end

-- A set of tiles. o: key, description, look() (the page's settings as the tiles' snapshot, the
-- same table while nothing changed), plan(look, k, host) (the grid at k px per unit: w and h
-- px, order (the fixtures shown), place(frame, i)), mover (the live group's; a function that answers it when
-- movers lists the several it can be), subject(group) (the fixture the inputs
-- drive), portraits (Portrait.New). o.fixtures(group) makes the fixtures.
local function newGroup(o)
    local g = { lineup = "all", tiles = {}, shows = {}, order = {} }
    g.fixtures = o.fixtures(g)
    local movers = o.movers or { o.mover }
    local last, stage = {}, WPv.NewStage(movers)

    -- The stage draws at the first mover's scale: the one the page edits goes first.
    local function aim()
        local key = o.movers and o.mover() or movers[1]
        for i, k in ipairs(movers) do
            if k == key then movers[1], movers[i] = key, movers[1] end
        end
        return key
    end
    local function store() return g.look end

    -- The class yourself is shown as, nil for your own: Daylight UI's borders on every member's icons may take it.
    function g.Player() return g.subject and g.subject.yours and WPv.Picked() or nil end

    local function tileOf(fx)
        local tile = g.tiles[fx]
        if not tile then
            local portraits = o.portraits and function() return g.portraits end
            tile = Player.New({ key = o.key .. fx.index, description = o.description, fixture = fx, store = store,
                events = false, sealed = true, auras = true, sample = true, portraits = portraits })
            tile.Build(stage.frame)
            g.tiles[fx] = tile
        end
        return tile
    end

    -- Places fixture fx's tile, made on first use, where the grid now drawn has it.
    local function put(fx)
        local frame = tileOf(fx).Frame().frame
        frame:ClearAllPoints()
        g.place(frame, g.spots[fx])
    end

    -- How much of each tile this draw needs, and the held key when the tiles take it in turn.
    -- last.k is the live scale they were laid out at.
    local function amount(k, names)
        local why, key = purpose(last)
        if last.lineup ~= g.lineup or last.subject ~= g.subject then return "full" end
        if last.order ~= names and why ~= "key" then return "full" end
        local as = last.k and math.abs(last.k - k) < 1e-6 * k   -- the live scale it was laid out at
        if why == "fit" and as then return "place" end
        local same = last.look == g.look and (last.stamp == WPv.ClassStamp() or not g.subject.yours)
        if why == "input" and as and same then return "subject" end

        -- A slider held on the Icons section writes one of Daylight UI's settings for them, which has no key here.

        if why == "whole" and as and same and g.lineup == "icons" and Controls.Dragging() then return "icons", "icons" end
        if why ~= "key" then return "full" end
        local how = o.how or kindOf(key)
        if how == "place" and as then return how, key end

        -- An aura on the rail can widen it.

        local was, now = last.look.railLayout, g.look.railLayout
        if not as or how == "auras" and was and was.inset ~= now.inset then how = "full" end
        return how, key
    end

    -- Draws fixture fx's tile again: how much of it, and the held key. One that waited may have left the
    -- group, or not be made yet.
    local function redraw(fx, how, key)
        if not g.spots[fx] then return end
        if not g.tiles[fx] then
            if how ~= "full" then return end
            stage.At(put, fx)
        end
        if how == "full" then return stage.At(g.tiles[fx].SetUnit, fx.unit, true) end
        stage.At(DRAW[how], g.tiles[fx], g.look, key, fx)
    end
    local turns = newTurns(redraw)
    g.Waiting = turns.Waiting

    -- The page's settings now, and the states of the colors that changed (SHOWN_ON).
    local function read()
        if o.portraits then g.portraits = o.portraits() end
        local look, was = o.look(g.portraits), g.look
        if was and was ~= look then
            for key, on in pairs(SHOWN_ON) do
                if not sameColor(was[key], look[key]) then g.shows[on[1]] = on[2] end
            end
        end
        g.look = look
    end

    -- Reads the page for a draw into world: the live scale (px per unit) and the grid.
    local function plot(world)
        aim()
        stage.Show(world)
        g.host, g.stage = stage.host, stage.frame
        local pv = Workspace.PreviewOf()
        g.lineup = pv and pv.group == g and pv.lineup or "all"
        if not (g.look and WPv.Refit()) then read() end
        g.subject = o.subject(g)
        local k, plan = stage.At(function()
            local k = Layout.PxPerUnit() * Layout.Scale(stage.frame)
            return k, o.plan(g, k, stage.frame)
        end)
        g.order, g.place, g.spots = plan.order, plan.place, {}
        for i, fx in ipairs(plan.order) do g.spots[fx] = i end
        for _, fx in ipairs(g.fixtures) do fx.Retype() end

        -- Yourself with a picked class came or left: every icon's border is another class's.

        if last.player ~= g.Player() then
            last.player = g.Player()
            WPv.Reclass()
        end
        return k, plan
    end

    -- Makes the next tile not made yet, ahead of the page (Workspace.StepAhead). False with none left.
    function g.Build(world)
        local _, plan = plot(world)
        for _, fx in ipairs(plan.order) do
            if not g.tiles[fx] then
                redraw(fx, "full")
                return true
            end
        end
        return false
    end

    function g.Draw(world)
        local k, plan = plot(world)
        local names = {}
        for i, fx in ipairs(plan.order) do names[i] = fx.index end
        names = table.concat(names, " ")
        stage.Place(plan.w, plan.h)
        if WPv.FitAgain() then return end

        local how, key = amount(k, names)
        if how == "full" and not key then turns.Settle() end
        stage.At(function()
            for _, fx in ipairs(plan.order) do
                if g.tiles[fx] or how == "full" and not key then put(fx) end
            end
        end)
        for _, fx in ipairs(plan.order) do
            local tile = g.tiles[fx]
            if key and fx ~= g.subject then

                -- One a held slider brings in is drawn whole in its turn; the rest take the key's change.

                local new = not (tile and tile.Running())
                if new or how ~= "place" then turns.Later(stage.host, fx, new and "full" or how, key) end
            elseif how ~= "subject" then
                redraw(fx, how, key)
            elseif fx == g.subject then
                redraw(fx, "full")
            end
        end
        for fx, tile in pairs(g.tiles) do
            if not g.spots[fx] and tile.Running() then tile.SetUnit(nil) end
        end
        if how == "full" then last.k, last.stamp = k, WPv.ClassStamp() end
        last.lineup, last.subject, last.look, last.order = g.lineup, g.subject, g.look, names
    end

    -- The world's height (px) at local scale s that holds the tiles at their own size.
    function g.Height(s)
        read()
        local live = Layout.MoverScale(aim())
        local plan = o.plan(g, Layout.PxPerUnit() * live, UIParent, live)
        return plan.h + 2 * Layout.Px(WPv.COLUMN.inset, s) + 2 * Layout.Px(GP.BLEED, s)
    end

    -- The Class (dark) ink of text name on the tile the inputs drive, which need not be drawn yet.
    local readers = {}
    function g.DarkInk(name)
        g.subject = o.subject(g)
        local fx = g.subject
        readers[fx] = readers[fx] or Player.New({ key = o.key .. ".ink" .. fx.index, unit = fx.unit, description = o.description,
            fixture = fx, store = store, events = false, sealed = true, sample = true })
        return (select(4, readers[fx].TextColors(name, o.look(g.portraits))))
    end

    -- fn(tile) for every tile in the preview.
    function g.Each(fn)
        for fx, tile in pairs(g.tiles) do
            if g.spots[fx] then fn(tile) end
        end
    end

    -- The tile the inputs drive, for the column's Hit and Heal.
    function g.Subject() return g.subject and g.tiles[g.subject] end
    return g
end

-- Room left above and below the tiles for what they draw past themselves, px at scale 1.
GP.BLEED = 8

-- The tabs' inputs for group g: Class, the health states, Hit and Heal act on one tile.
local function inputs(g, places)
    return { class = true, states = true, note = GP.NOTE, instance = g.Subject, group = g,
        parts = ns.WorkspaceReveal.Unit(g.Each, places) }
end
GP.NOTE = "A sample out of combat and in range. Private icons stand in, spell lists are left out."

-- The source of member text color key ("name.color"), nil for any other.
function GP.InkSource(settings, key)
    local text = key:match("^(%w+)%.color$")
    return text and settings[text .. ".dark"] and text .. ".source" or nil
end

local CUSTOM = { color = true, custom = true, from = true, to = true }

-- The swatch of color o.key on group g's page, whose settings are B's. A custom color rests while its source is
-- another. A member text's shows the ink g draws while it is Class (dark), and a pick makes it the text's own.
function GP.Swatch(parent, o, B, settings, g)
    local part, last = o.key:match("^(.*)%.(%w+)$")
    local source = part .. ".source"
    if not (CUSTOM[last] and settings[source]) then return Controls.Swatch(parent, o) end
    local function custom() return B.store()[source] == "custom" end
    if not GP.InkSource(settings, o.key) then
        o.disabled = function() return not custom() end
        return Controls.Swatch(parent, o)
    end
    local get, set = o.get, o.set
    function o.get() return custom() and get() or g.DarkInk(part) end
    function o.set(v)
        set(v)
        if custom() then return end
        B.write(source, "custom")
        Workspace.Refresh()
    end
    o.keep = B.gesture(function() return { { o.key }, { source, "custom" } } end)
    return Controls.Swatch(parent, o)
end

-- What each part of a member opens (WorkspaceReveal.lua).
GP.PARTY = {
    health = { page = "party", section = "body", row = "Remaining health" },
    power = { page = "party", section = "power", row = "Remaining power" },
    rail = { page = "party", section = "rail", row = "Name" },
    cast = { page = "party", section = "cast", row = "Ivory Pulse" },
    buffs = { page = "party", section = "auras", row = "Buffs" },
    debuffs = { page = "party", section = "auras", row = "Debuffs" },
    control = { page = "party", section = "auras", row = "Crowd control" },
    portrait = { page = "portraits", section = "party" },
}
ns.WorkspaceIcons.Places("party", GP.PARTY)
GP.RAID = {
    health = { page = "raid", section = "body", row = "Remaining health" },
    power = { page = "raid", section = "power", row = "Remaining power" },
    name = { page = "raid", section = "text", row = "Name" },
    buffs = { page = "raid", section = "auras", row = "Buffs" },
    debuffs = { page = "raid", section = "auras", row = "Debuffs" },
    control = { page = "raid", section = "auras", row = "Crowd control" },
}
ns.WorkspaceIcons.Places("raid", GP.RAID)

-- entry (WorkspaceTheirs.Rows) with Daylight UI's lists of spells that scope's auras, "party" or "raid", hide or keep to. PenUltimate UI's rows
-- follow the lists, so while PenUltimate UI draws the group they show as they would with Daylight UI's frames on and as many icons as here.
function GP.Lists(scope, B, entry)
    local of = {}
    entry.only = {}
    for _, name in ipairs({ "debuffs", "cc", "buffs", "defensives" }) do
        local row = scope .. ".auras." .. name
        entry.only[row .. ".hide"], entry.only[row .. ".only"] = true, true
    end
    for kind, name in pairs(ns.PlayerAuras.ROWS) do
        local row = scope .. ".auras." .. name
        of[row .. ".hide"], of[row .. ".only"] = { kind, row .. ".show" }, { kind, row .. ".show" }
    end
    function entry.as(row)
        local at = of[row.item.key]
        if not at or not ns.Daylight.Holds(scope) then return nil end
        return { [scope .. ".enabled"] = true, [at[2]] = (B.store()[at[1] .. ".count"] or 0) > 0 }
    end
    return entry
end

-- An entry with Daylight UI's switch for its raid frames in a party, which PenUltimate UI's raid follows too.
function GP.InParty()
    return { "UnitFrames.raid", "Frame", only = { ["raid.showInParty"] = true },
        as = function() return ns.Daylight.Holds("raid") and { ["raid.enabled"] = true } or nil end }
end

-- Gives a page's tabs group g's preview, whose parts open places. lineups names the sections with states of their own.
function GP.Tabs(g, places, tabs, lineups)
    -- Not raised: a cast's state label (Kicked by/Interrupted) draws past the member row's own
    -- height, unmeasured by plot()'s plan.h, and overflows the box's bottom edge once this grows
    -- past native size (owner, 2026-12-31; group-previews.lua "who interrupted it"). Party and
    -- Raid stay at native size until that measurement is fixed.
    for _, t in ipairs(tabs) do
        t.specimen, t.build, t.specimenHeight, t.preview, t.keeps = g.Draw, g.Build, g.Height, inputs(g, places), true
        for _, id in ipairs(lineups or {}) do
            if t.id == id then t.preview.lineup = id end
        end
    end
    return tabs
end

-- == Party ==

-- A lineup's icons (FrameIcons.lua). A rez is on a dead member.
local function icons(t)
    local out = { icons = t }
    for k, v in pairs(t.rez and DEAD or {}) do out[k] = v end
    return out
end

-- Makes specimen s the character being played.
local function beMe(s)
    local me = ns.WorkspacePreview.Me()
    s.UnitName, s.UnitLastName, s.UnitLevel, s.UnitClass = me.first, me.last, me.level, function() return ownClass() end
end

-- The five specimens of /dui test, everyone alive: a state each on States, a cast each on Cast, icons each on Icons.
-- Ironfell has aggro and takes the inputs while the page hides yourself.
local function partyFixtures(g)
    local S = Party.Specimens()
    for _, s in ipairs(S) do s.UnitIsConnected, s.UnitIsDead, s.UnitThreatSituation, s.inRange = true, false, 0, true end

    -- The roster order differs from the names' and the roles', so each sort shows its own.

    S[1].index, S[1].unit, S[4].index, S[4].unit = 4, "party4", 1, "party1"
    local self_ = S[5]
    beMe(self_)
    return {
        fixture(g, S[1], { buffs = { "fortitude" }, debuff = debuff("Curse"),
            lineups = { states = OFFLINE, cast = { cast = "Lightning Bolt", castState = "interrupted" },
                icons = icons({ marker = 3, ready = "notready", summon = 1 }) } }),
        fixture(g, S[2], { buffs = { "shield", "fortitude" }, debuff = debuff("Magic"), heals = { absorb = 15 },
            lineups = { states = DEAD, cast = { cast = "Holy Light", castState = "protected" },
                icons = icons({ ready = "waiting", rez = "cast" }) } }),
        fixture(g, S[3], { full = true, takes = { dispel = "Bleed" }, UnitThreatSituation = 3, private = PRIVATE,
            heals = { mine = 12, others = 10, shield = 10 },
            lineups = { icons = icons({ marker = 8, leader = true, pvp = true, faction = "Horde", ready = "ready" }) } }),
        fixture(g, S[4], { buffs = { "renew" }, debuff = debuff("Poison"), control = true, heals = { shield = 15 },
            lineups = { states = setmetatable({ targeted = true }, { __index = GHOST }), cast = { cast = "First Aid", castState = "channel" },
                icons = icons({ pvp = true, faction = "Alliance", rez = "offer", summon = 2 }) } }),
        fixture(g, S[5], { yours = true, buffs = { "renew", "shield" }, debuff = debuff("Disease"), heals = { mine = 6, others = 6, shield = 8 },
            lineups = { cast = { cast = "Hearthstone", castState = "completed" }, icons = icons({ ready = "ready", summon = 3 }) } }),
    }
end

-- The page's settings as a snapshot, kept while neither they nor the portrait's room changed. set: the
-- portraits' settings, read now. The live frames' wait for a fight's end (Portrait.Apply), a preview does not.
local function partyLook()
    local from, reach, side, look
    return function(set)
        local s = Party.Settings()
        local r, d = Portrait.With(set, Portrait.Reach, "party")
        if from ~= s or reach ~= r or side ~= d then
            from, reach, side = s, r, d
            look = Portrait.With(set, Party.Look, s)
        end
        return look
    end
end

local function partyPlan(g, k, host)
    local s, u = Party.Settings(), g.look
    local at = Player.Geometry(u, k, true)
    local rail, gap = Player.TagRoom(Layout.Px(s.railHeight, k / REF)), Layout.Px(s.spacing, k / REF)
    local foot = at.frameH - at.bodyH
    local order = {}
    for i = 1, 4 do order[i] = g.fixtures[i] end
    Party.Order(order, s.sortBy)
    if s.showPlayer then table.insert(order, 1, g.fixtures[5]) end
    local pitch = at.bodyH + rail + gap
    return { w = at.W, h = #order * pitch - gap + foot, order = order,
        place = function(frame, i)
            frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -Geometry.Px(host, (i - 1) * pitch + rail))
        end }
end

-- portraits: the Portraits page's settings and nothing else for a held slider to change.
function GP.Party(key, portraits)
    local how = portraits and "portrait"
    portraits = portraits or function()
        local t = Portrait.Read()
        t.master = true
        return t
    end
    return newGroup({ how = how, key = key, mover = "party", description = Player.UNITS.party, fixtures = partyFixtures, portraits = portraits,
        look = partyLook(), plan = partyPlan,
        subject = function(g) return g.fixtures[Party.Settings().showPlayer and 5 or 3] end })
end

-- == Raid ==

-- The roster's first two groups, or its first alone while the page shows one: enough for the
-- space between groups. The player leads the first and takes the inputs.
GP.GROUPS = 2

local function raidFixtures(g)
    local PER = Raid.PER_GROUP
    local S = Raid.Specimens(GP.GROUPS * PER)
    for _, s in ipairs(S) do
        s.UnitIsDead, s.UnitIsGhost, s.UnitThreatSituation = false, nil, nil
        s.UnitGetIncomingHeals, s.UnitGetTotalAbsorbs = nil, nil
    end
    beMe(S[1])
    S[1].role, S[3].UnitHealth, S[3].UnitHealthPercent, S[3].role = "DAMAGER", 31, 31, "TANK"
    S[8].UnitHealth, S[8].UnitHealthPercent = 44, 44
    local more = {
        { yours = true, full = true, heals = { mine = 6, others = 6, shield = 8 },
            lineups = { states = { targeted = true }, icons = icons({ marker = 8, leader = true }) } },
        { full = true, debuff = debuff("Magic"), private = PRIVATE, heals = { absorb = 15 },
            lineups = { states = DEAD, icons = icons({ rez = "cast" }) } },
        { full = true, takes = {}, UnitThreatSituation = 3, heals = { mine = 12, others = 10, shield = 10 },
            lineups = { icons = icons({ ready = "ready" }) } },
        { full = true, debuff = debuff("Poison"), control = true, heals = { shield = 15 },
            lineups = { states = OFFLINE, icons = icons({ ready = "notready" }) } },
        { full = true, debuff = debuff("Curse"), lineups = { states = GHOST, icons = icons({ rez = "offer" }) } },
        { debuff = debuff("Bleed"), lineups = { icons = icons({ ready = "waiting" }) } },
        { heals = { others = 15 }, lineups = { icons = icons({ marker = 2 }) } },
        { debuff = debuff("Disease"), heals = { mine = 20 }, lineups = { icons = icons({ summon = 1 }) } },
        { debuff = debuff("Enrage"), lineups = { icons = icons({ summon = 2 }) } },
        { debuff = debuff("None"), lineups = { icons = icons({ summon = 3 }) } },
    }
    local out = {}
    for i, s in ipairs(S) do out[i] = fixture(g, s, more[i]) end
    return out
end

local function raidLook()
    local from, size, look
    return function()
        local n = Raid.Editing()
        local s = Raid.Settings(n)
        if from ~= s or size ~= n then from, size, look = s, n, Raid.Look(s, n) end
        return look
    end
end

local function raidPlan(g, k, host, s)
    local PER = Raid.PER_GROUP
    local settings = Raid.Settings(Raid.Editing())
    local l, unit
    if s then

        -- No frame has the scale asked for, so the grid comes from the geometry alone.

        local at = Player.Geometry(g.look, k, true)
        l, unit = { w = at.W, h = at.frameH, gap = Layout.Px(settings.spacing, k / REF),
            across = Layout.Px(settings.groupSpacing, k / REF), rows = settings.direction == "rows" }, 1
    else
        l, unit = Raid.Shape(settings, g.look, host), Geometry.Px(host, 1)
    end
    local groups = min(GP.GROUPS, settings.groups)
    local long = PER * (l.rows and l.w or l.h) + (PER - 1) * l.gap
    local wide = groups * (l.rows and l.h or l.w) + (groups - 1) * l.across
    local order = {}
    for group = 1, groups do
        local list = {}
        for i = (group - 1) * PER + 1, group * PER do list[#list + 1] = g.fixtures[i] end
        Raid.Order(list, settings.sortBy)
        for _, fx in ipairs(list) do order[#order + 1] = fx end
    end
    return { w = floor((l.rows and long or wide) / unit + 0.5), h = floor((l.rows and wide or long) / unit + 0.5),
        order = order, place = function(frame, i)
            local x, y = Raid.Offset(l, floor((i - 1) / PER) + 1, (i - 1) % PER + 1)
            frame:SetPoint(l.corner, host, l.corner, x, y)
        end }
end

function GP.Raid(key)
    return newGroup({ key = key, movers = { "raid", unpack(Raid.MOVERS) }, mover = function() return Raid.Mover(Raid.Editing()) end,
        description = Player.UNITS.raid, fixtures = raidFixtures, look = raidLook(),
        plan = raidPlan, subject = function(g) return g.fixtures[1] end })
end

-- == Portraits ==

-- The page's settings with the portraits on, whatever PenUltimate UI's and the page's switches say:
-- the window dims the preview of a module that is off. over replaces some of them.
local function portraitSettings(over)
    local t = Portrait.Read()
    t.master, t.enabled = true, true
    for k, v in pairs(over or {}) do t[k] = v end
    return t
end
function GP.PortraitSettings() return portraitSettings() end

-- General: 058-C-R2's four classes, the first two on the left of their frame (the bevel's
-- mirror), then a creature, which has no class art. Each stands alone, a part of the unit
-- factory on a bare instance (Portrait.New), at the player's portrait size.
GP.ART = { { "SHAMAN", "left" }, { "PALADIN", "left" }, { "WARRIOR", "right" }, { "ROGUE", "right" }, { nil, "right" } }
GP.ART_GAP = 14

-- The creature's reaction to you, the Target sample's: hostile.
GP.REACTION = 2

local art

local function artTile(i, host)
    local class, side = GP.ART[i][1], GP.ART[i][2]
    local frame = CreateFrame("Frame", nil, host)
    local body = CreateFrame("Frame", nil, frame)
    local f = { frame = frame, health = body, px = { k = 1, H = 1 } }
    local I = { key = "portraits.art" .. i, description = Player.UNITS.player,
        Frame = function() return f end, Present = function() return true end,
        IsPlayer = function() return class ~= nil end, ClassToken = function() return class end,
        BodyPair = function() return Style.UnitPair(Style.ReactionKey(GP.REACTION)) end }
    local over = { player = true, playerSide = side, playerAlign = "center", playerGap = 0, playerX = 0, playerY = 0,
        playerAlpha = 1, playerTint = Style.TINT_WHITE }
    local t = { frame = frame, body = body, f = f, side = side }

    -- Its settings are read once a draw, since the part asks for them several times.

    function t.Draw()
        t.set = portraitSettings(over)
        t.part.Start()
    end
    t.part = Portrait.New(I, { fixture = { portraitClass = class, portraitFace = ns.Media.CREATURE_FACE },
        sealed = true, portraits = function() return t.set end })
    return t
end

local artStage = WPv.NewStage({ Player.KEY })
local artTurns = newTurns(function(t) artStage.At(t.Draw) end)
local artLast = {}

-- The row's frame in world, the player frame's scale (px per unit), and the art's size and gap in px.
local function plotArt(world)
    artStage.Show(world)
    art = art or { host = artStage.host }
    local k = Layout.PxPerUnit() * Layout.MoverScale(Player.KEY)
    return artStage.frame, k, Portrait.With(portraitSettings(), Portrait.Plan, "player", k / REF).size, Layout.Px(GP.ART_GAP, k / REF)
end

-- Places art i, made on first use, and gives it back.
local function placeArt(i, host, k, size, gap)
    local t = art[i]
    if not t then
        t = artTile(i, host)
        art[i] = t
    end
    local function u(n) return Geometry.Px(host, n) end
    t.frame:ClearAllPoints()
    t.frame:SetPoint("TOPLEFT", host, "TOPLEFT", u((i - 1) * (size + gap)), 0)
    t.frame:SetSize(u(size), u(size))

    -- The body the portrait stands beside: a line along the cell's far edge.

    t.body:ClearAllPoints()
    local far = t.side == "left"
    t.body:SetPoint(far and "TOPLEFT" or "TOPRIGHT", t.frame, far and "TOPRIGHT" or "TOPLEFT", 0, 0)
    t.body:SetSize(u(1), u(size))
    t.f.px.k, t.f.px.H = k, size
    return t
end

-- Makes the next art not made yet, ahead of the page (Workspace.StepAhead). False with none left.
function GP.BuildArt(world)
    local host, k, size, gap = plotArt(world)
    if #art == #GP.ART then return false end
    artStage.At(function() placeArt(#art + 1, host, k, size, gap).Draw() end)
    return true
end

function GP.DrawArt(world)
    local host, k, size, gap = plotArt(world)
    local n = #GP.ART
    artStage.Place(n * size + (n - 1) * gap, size)
    if WPv.FitAgain() then return end
    local made = #art == n
    local why = purpose(artLast)
    local held = made and (why == "key" or why == "fit")
    if not held then artTurns.Settle() end
    for i = 1, n do
        local t = artStage.At(placeArt, i, host, k, size, gap)
        if held and i > 1 then artTurns.Later(artStage.host, t, "full") else artStage.At(t.Draw) end
    end
end
function GP.Art() return art end

-- What a click on the art opens (WorkspaceReveal.lua).
GP.ART_PARTS = { ns.WorkspaceReveal.Part("portraits", "general", "Artwork", function(add)
    for i = 1, art and #art or 0 do add(art[i].frame) end
end) }

-- A unit's own preview with its portrait: its page's whole preview (WorkspacePlayer's PreviewOf), drawn
-- with this page's settings.
-- o: class, type, rank, note (the page's own).
local function unitPreview(page, o)
    local draw, get = page.PreviewOf(".portraits", { portraits = GP.PortraitSettings })
    return draw, { class = o.class, type = o.type, rank = o.rank, states = true, instance = get, note = o.note,
        parts = ns.WorkspaceReveal.Unit(ns.WorkspaceReveal.One(get), page.PLACES) }
end

function GP.PortraitPlayer() return unitPreview(ns.WorkspacePlayer, { class = true, note = "player" }) end
function GP.PortraitTarget()
    return unitPreview(ns.WorkspacePlayer.Target, { class = true, type = "npc", rank = true, note = "frame" })
end
