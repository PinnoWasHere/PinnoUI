-- The icons on PenUltimate UI's Target, Focus, PvP frames, Party and Raid (docs/tasks/frame-icons.yaml): raid marker, leader crown, role, PvP
-- flag, ready check, summon and rez, when Daylight UI shows them on its own frames. Daylight.UnitIcons draws them
-- at the player's Daylight UI settings; this file says where each stands on PenUltimate UI's art.
--
-- "With the name or portrait" is the member's portrait while one shows, else the room after the name on the rail, which grows by
-- it (f.railTrail). The marker always stays with the name. A spot is Daylight UI's own, on the health body, on a raid tile the
-- whole tile. A spot still at Daylight UI's default that would cover a tile's texts or dispel cue moves clear of them (free).

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Player, Render, Style = ns.Daylight, ns.Geometry, ns.Player, ns.Render, ns.Style
local UnitIcons, REF, floor, min = Daylight.UnitIcons, Player.REF, math.floor, math.min

local FrameIcons = {}
ns.FrameIcons = FrameIcons

-- The icons of each frame, by its description's name, in their order on the rail.
FrameIcons.KINDS = {
    target = { "marker" },
    focus = { "marker", "leader", "pvp" },
    arena = { "marker", "leader", "pvp" },
    party = { "marker", "leader", "role", "pvp", "ready", "summon", "rez" },
    raid = { "marker", "leader", "role", "ready", "summon", "rez" },
    -- A boss can wear a raid target marker (Study 078's skull); never a leader crown or PvP flag.
    boss = { "marker" },
}

local SHOW = { marker = "showMarker", leader = "showLeader", role = "showRole", pvp = "showPvP", ready = "showReady", summon = "showSummon",
    rez = "showRez" }
local SIZE = { marker = "markerSize", leader = "leaderPx", role = "roleSize", ready = "readySize", summon = "summonSize", rez = "rezSize" }
-- What a missing or broken number reads as.
local NUMBER = { markerSize = 13, leaderPx = 11, roleSize = 11, readySize = 14, summonSize = 18, rezSize = 18, leaderSize = 1, pvpSize = 1 }

-- At home an icon is FIT of the rail's height, GAP units past what stands before it. A size still at AUTO, Daylight UI's default,
-- fits its place; any other is drawn as set (UF.PickedSize). RING: a role's share of the portrait's half side (UF.ROLE_SIZE).
local FIT, GAP, AUTO, RING = 0.9, 2, { marker = 13, leader = 11, role = 11 }, 0.62

-- How far over the top Daylight UI's corner crown stands, in units.
local CROWN_LIFT = 4.5

-- The row of the frame's right side each spot stands on.
local ROW = { topright = "top", right = "middle", bottomright = "bottom" }

-- The spots Daylight UI starts with, and where each stands on a raid tile instead (free).
local FIRST = { role = "bottomleft", rez = "left", summon = "center", marker = "bottomright", ready = "right", leader = "topleft" }
local TILE = { role = "bottomleft", rez = "bottomleft", summon = "bottomleft", marker = "bottomright", ready = "bottomright" }

local function secret(v) return issecretvalue and issecretvalue(v) end

-- == Settings ==

-- The settings Daylight UI has for frame name's icons. A party or raid icon can leave the name, so it has a place of its own, and
-- the crown a size in px. Only the raid's crown has no share of the ring.
function FrameIcons.Keys(name)
    local out, member = {}, name == "party" or name == "raid"
    local function add(...) for _, key in ipairs({ ... }) do out[#out + 1] = key end end
    for _, kind in ipairs(FrameIcons.KINDS[name]) do
        add(SHOW[kind])
        if kind == "pvp" then add("pvpSize") elseif member or kind ~= "leader" then add(SIZE[kind]) end
        if kind == "leader" and name ~= "raid" then add("leaderSize") end
        if member and kind ~= "pvp" then add(kind .. "Pos", kind .. "X", kind .. "Y") end
        if member and kind == "leader" then add("leaderHideInCombat") end
        if kind == "role" then add("roleHideDamage", "roleHideInCombat") end
    end
    return out
end

local KEYS, MINE = {}, {}
for name in pairs(FrameIcons.KINDS) do
    KEYS[name] = FrameIcons.Keys(name)
    for _, key in ipairs(KEYS[name]) do MINE[key] = true end
end

local read = {}

-- Daylight UI's icon settings of frame scope ("target", "focus", "party", "raid", "raid20", "raid40"), read once for all the
-- tiles one frame of the game draws.
function FrameIcons.Settings(scope)
    local now, db = GetTime(), ns.mod and ns.mod.db
    if read.at ~= now or read.db ~= db then read = { at = now, db = db, by = {} } end
    local c = read.by[scope]
    if c then return c end
    c = {}
    for _, key in ipairs(KEYS[scope:match("^%a+")]) do
        local v = Daylight.Setting("UnitFrames", scope .. "." .. key)
        if not secret(v) then c[key] = v end
    end
    for key, usual in pairs(NUMBER) do
        if type(c[key]) ~= "number" then c[key] = usual end
    end
    read.by[scope] = c
    return c
end

-- == The part ==

-- live: the parts events reach. drawn: every part but a Settings Preview's, which its page draws.
local live, drawn = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local listen

-- The icons as a part of instance I. A fixture's come from its icons, { marker, leader, role, pvp, faction, ready, summon, rez } or a
-- function that gives them.
function FrameIcons.New(I, o)
    local D = I.description
    local name = D.name
    local kinds = FrameIcons.KINDS[name]
    local P = {}
    if not kinds then return P end
    I.icons, P.kinds = P, kinds
    local member, raid = D.member == true, name == "raid"

    -- st and cfg: PenUltimate UI's settings and Daylight UI's, as last laid out. home: the icons that stay with the name or portrait.
    -- placed: the rail's room they were last placed in.
    local host, made, st, cfg, placed
    local shown, home = {}, {}

    function P.Host() return host end
    function P.Of(kind) return made and host[UnitIcons.FIELD[kind]] or nil end
    function P.Shows(kind) return shown[kind] == true end

    local function scope() return raid and st.setup or name end

    local function sample()
        local fx = o.fixture
        if not fx then return nil end
        local out, icons = {}, fx.icons
        if type(icons) == "function" then icons = icons() end
        for k, v in pairs(icons or {}) do out[k] = v end
        out.role = out.role or fx.role
        return out
    end

    local function build(f)
        if not host then
            host = CreateFrame("Frame", nil, f.frame)
            host:EnableMouse(false)
            host:SetAllPoints(f.frame)
        end
        made = made or UnitIcons.Make(host, kinds)
        return made
    end

    -- Units an icon stands in from the right side on a row, clear of the slanted end.
    local function inset(row)
        local slanted = row == "middle" or row == (st.lean == "bottom" and "bottom" or "top")
        return 1 + (slanted and (st.tileCut or st["health.cut"] or 0) / REF or 0)
    end

    -- Icon kind z units square.
    local function size(kind, z)
        local t = P.Of(kind)
        t:SetSize(z, z)
        UnitIcons.Wear(t)
        return t
    end

    -- Where icon kind, z units, stands while its spot is Daylight UI's default: a spot and the units in from it. Nil keeps the spot.
    --
    -- A raid tile holds the name over the percent and the dispel cue at its top left. The crown sits on the top right corner, past
    -- the name. Every other icon stands in a bottom corner, under the name's line, and hangs out of the tile when it is taller than
    -- the room there. A party body holds the percent, or a state's word, at one end and the dispel cue at its left.
    local function free(kind, z)
        local f = I.Frame()
        local k = f.px.k
        if raid then
            if kind == "leader" then return "topright", (st["name.inset"] or 0) / REF - z, -CROWN_LIFT end
            local spot = TILE[kind]
            return spot, ROW[spot] and inset(ROW[spot]) or 1, min(1, f.px.frameH / k - st.nameFoot / REF - z)
        end
        if kind == (st.fillFrom == "left" and "ready" or "rez") then
            return FIRST[kind], I.PercentRoom(st, k) / k + math.abs(st["percent.x"] or 0), 0
        elseif kind == "rez" then
            return "left", (Style.PARTY.dispel.x + (st["dispel.size"] or 0) + 1) / REF, 0
        end
        return nil
    end

    -- == With the name or portrait ==

    -- The size of icon kind on a rail h units tall, or on a portrait of half side R.
    local function homeSize(kind, h, R)
        local ring = R and Style.STATUS.portrait.size
        if kind == "pvp" then return (ring and R * ring.pvp or h * FIT) * cfg.pvpSize end
        local v = cfg[SIZE[kind]]
        local z = v ~= AUTO[kind] and v or R and R * (ring[kind] or RING) or h * FIT
        return kind == "leader" and z * cfg.leaderSize or z
    end

    local function nudge(kind) return tonumber(cfg[kind .. "X"]) or 0, tonumber(cfg[kind .. "Y"]) or 0 end

    local function put(kind, z, point, rel, to, x, y)
        local t, nx, ny = size(kind, z), nudge(kind)
        t:ClearAllPoints()
        t:SetPoint(point, rel, to, x + nx, y + ny)
    end

    -- On the portrait, where Daylight UI's ride on its ring: the crown on top, the role on the shoulder toward the body, the flag
    -- on the hip away from it.
    local function onPortrait(spot, f)
        local SP = Style.STATUS.portrait
        local R = Geometry.Px(f.frame, spot.size) / 2
        local out = spot.side == "right" and 1 or -1
        for kind, at in pairs({ leader = { 0, SP.crown }, role = { -out * SP.shoulder, SP.shoulder }, pvp = { out * SP.hip, -SP.hip } }) do
            if home[kind] then put(kind, homeSize(kind, 0, R), "CENTER", spot.box, "CENTER", at[1] * R, at[2] * R) end
        end
    end

    -- The icons that stand on the rail now, each { kind, units }, and the px they take there.
    local function onRail(f, spot)
        local list, wide = {}, 0
        local h = (st.railHeight or st["rail.height"] or 0) / REF
        for _, kind in ipairs(kinds) do
            if home[kind] and shown[kind] and (kind == "marker" or not spot) then
                local z = homeSize(kind, h)
                list[#list + 1] = { kind, z }
                wide = wide + z + GAP
            end
        end
        return list, #list > 0 and floor(wide * f.px.k + 0.5) or nil
    end

    -- With no room on the rail (a registered private aura holds its width in a match) they stand at the foot of the body's far
    -- end; with no rail at all, over the body's near end.
    local function away(list, f)
        local x = 0
        for _, it in ipairs(list) do
            if f.railBox then
                put(it[1], it[2], "BOTTOMRIGHT", f.health, "BOTTOMRIGHT", -x - inset("bottom"), 1)
            else
                put(it[1], it[2], "BOTTOMLEFT", f.health, "TOPLEFT", x, GAP)
            end
            x = x + it[2] + GAP
        end
    end

    local function portrait() return member and I.PortraitSpot() or nil end

    -- Places the icons that stay with the name. The rail is laid out again first when they need another width; quiet leaves that
    -- to the layout under way.
    local function settle(quiet)
        local f = I.Frame()
        local spot = portrait()
        if spot then onPortrait(spot, f) end
        local list, wide = onRail(f, spot)
        placed = nil
        if f.railTrail ~= wide then
            f.railTrail, f.railDirty = wide, true
            if not quiet then return I.Rail() end
        end
        if not quiet then P.Rail(list) end
    end

    -- The rail was laid out: its icons follow the name's end.
    function P.Rail(list)
        local f = I.Frame()
        if not (made and cfg and f and f.px) then return end
        local trail = f.railBox and f.rail.trail or false
        if placed == trail then return end
        placed = trail
        list = list or onRail(f, portrait())
        if not trail then return away(list, f) end

        -- From the tag's end, which may hang on a hidden name's.

        local x, y = (trail.l - f.rail.face.w) / f.px.k, -f.rail.face.h / f.px.k / 2
        for _, it in ipairs(list) do
            put(it[1], it[2], "CENTER", f.rail.body, "TOPRIGHT", x + GAP + it[2] / 2, y)
            x = x + GAP + it[2]
        end
    end

    -- The portrait came or went.
    function P.Moved() if made and cfg then settle() end end

    -- == Draws ==

    -- Another member may stand here now. A rez offered to the one before is not the new one's.
    local function whose()
        local now = UnitGUID(I.unit)
        if secret(now) or now == host.member then return end
        host.member, host.rezCast, host.rezUntil = now, nil, nil
    end

    -- Draws the icons of only again, every one when nil. quiet: a layout is under way.
    function P.Update(only, quiet)
        if not (made and cfg) then return end
        host.unitToken = I.unit
        if member and not o.fixture and (not only or only.rez) then whose() end
        local fx, moved = sample(), false
        for _, kind in ipairs(kinds) do
            if not only or only[kind] then
                local on = UnitIcons.Draw(host, kind, fx) == true
                if shown[kind] ~= on then shown[kind], moved = on, moved or home[kind] end
            end
        end
        if moved and not quiet then settle() end
    end

    -- Reads the settings, sizes and places every icon and draws it.
    function P.Layout()
        local f = I.Frame()
        if not (f and f.px and f.health and build(f)) then return end
        st = I.Settings()
        cfg = FrameIcons.Settings(scope())
        drawn[P] = not I.alone or nil
        host:SetFrameLevel(f.health:GetFrameLevel() + Render.MATERIAL_LEVELS.flash + 12)
        host.health = raid and host or f.health
        for _, kind in ipairs(kinds) do host[SHOW[kind]] = cfg[SHOW[kind]] ~= false end

        -- A sample hears no fight.

        host.hideLeaderFight = cfg.leaderHideInCombat == true and not o.fixture
        host.roleHideFight = cfg.roleHideInCombat == true and not o.fixture
        host.roleHideDamage = cfg.roleHideDamage == true
        for _, kind in ipairs(kinds) do
            local pos = cfg[kind .. "Pos"]
            home[kind] = kind == "pvp" or not member or pos == "home"
            if not home[kind] then
                local z = cfg[SIZE[kind]]
                size(kind, z)
                local spot, x, y
                if pos == FIRST[kind] and (raid or kind == "ready" or kind == "rez") then spot, x, y = free(kind, z) end
                if not spot then
                    spot, x, y = pos, ROW[pos] and inset(ROW[pos]) or 1, 1
                    if kind == "leader" and pos == "topleft" then y = -CROWN_LIFT end
                end
                UnitIcons.Place(host, kind, spot, x, y, nudge(kind))
            end
        end
        P.Update(nil, true)
        settle(true)
    end

    function P.Start()
        if o.events == false then return end
        live[P] = true
        listen()
    end

    function P.Swap() P.Update() end

    -- A death or a return to life ends a rez offer.
    function P.MemberState() if member then P.Update({ rez = true }) end end

    function P.Stop()
        live[P], drawn[P] = nil, nil
        listen()
    end

    -- Daylight UI's settings of frame changed.
    function P.Changed(frame)
        if not cfg or scope() ~= frame then return end
        P.Layout()
        I.Rail()
    end
    return P
end

-- == Events ==
--
-- One frame hears for every tile. An event's work runs once, on the next frame: a raid's answers come one by one, and Daylight UI's
-- own handler has set the check's state by then.

local events, waiting, queued, hearing = CreateFrame("Frame"), {}, false, false

local function flush()
    local what = waiting
    queued, waiting = false, {}
    for P in pairs(live) do Daylight.Run(P.Update, what) end
end

local function later(kinds)
    for _, kind in ipairs(kinds) do waiting[kind] = true end
    if queued then return end
    queued = true
    C_Timer.After(0, flush)
end

local READY, FIGHT = { "ready" }, { "leader", "role" }
FrameIcons.EVENTS = {
    RAID_TARGET_UPDATE = { "marker" }, PLAYER_ROLES_ASSIGNED = { "role" }, PARTY_LEADER_CHANGED = { "leader" },
    GROUP_ROSTER_UPDATE = { "leader" }, UNIT_FACTION = { "pvp" }, PLAYER_REGEN_DISABLED = FIGHT, PLAYER_REGEN_ENABLED = FIGHT,
    READY_CHECK = READY, READY_CHECK_CONFIRM = READY, READY_CHECK_FINISHED = READY,
    INCOMING_SUMMON_CHANGED = { "summon" }, INCOMING_RESURRECT_CHANGED = { "rez" },
}

-- Whether unit is one PenUltimate UI draws a flag on. A unit the client hides may be.
local function flagged(unit)
    if secret(unit) or type(unit) ~= "string" then return true end
    return unit == "focus" or unit == "player" or unit:match("^party%d$") ~= nil or unit:match("^arena%d$") ~= nil
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_FACTION" and not flagged(unit) then return end
    later(FrameIcons.EVENTS[event])

    -- Daylight UI forgets the check this long after it ends, and the answers go then.

    if event == "READY_CHECK_FINISHED" then C_Timer.After(UnitIcons.ReadyHold() + 0.1, function() later(READY) end) end
end)

listen = function()
    local on = next(live) ~= nil
    if on == hearing then return end
    hearing = on
    if not on then return events:UnregisterAllEvents() end
    for event in pairs(FrameIcons.EVENTS) do events:RegisterEvent(event) end
end

ns.me.On("SettingChanged", function(scope, path)
    if secret(scope) or secret(path) or scope ~= "UnitFrames" or type(path) ~= "string" then return end
    local frame, key = path:match("^(%a+%d*)%.(%a+)$")
    if not MINE[key] then return end
    read.at = nil
    for P in pairs(drawn) do Daylight.Run(P.Changed, frame) end
end)

-- Boss is retail only and has no description on Forever (Boss.lua returns before Player.Describe
-- runs there).
for name in pairs(FrameIcons.KINDS) do
    local D = Player.UNITS[name]
    if D then
        local parts = { unpack(D.parts or {}) }
        parts[#parts + 1] = FrameIcons
        D.parts = parts
    end
end
