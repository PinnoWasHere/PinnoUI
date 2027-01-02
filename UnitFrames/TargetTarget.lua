-- PenUltimate UI's target of target (Study 068's small frame; docs/tasks/p2-secondary.yaml): the unit
-- factory on unit "targettarget", standing in for Daylight UI's target of target while its switch is
-- on. It draws a small slanted body unmirrored (the fill grows from Daylight UI's own end, the right
-- unless reversed), the name inside its left end and the percent inside its right end. Power only
-- where Daylight UI's target of target shows it; no cast bar, auras or status icons. The name rail
-- over the body and a caption above it are choices on its page, off.
--
-- The game sends no unit events for "targettarget", so the factory polls it (D.poll), as
-- Daylight UI's own target of target does (Units.lua ns.SPECS poll, UF.EnablePolling). The
-- target picking a new target (UNIT_TARGET on "target") or the player picking a new target
-- (PLAYER_TARGET_CHANGED) swaps the unit; the game's unit watch hides the frame with no target
-- of target.
--
-- TT.Frame builds one such frame beside another. The focus's target (FocusTarget.lua) is the second.
--
-- Its spot is its own mover. At first use it stands at 029's dock B, x 380 and y 3 reference px
-- from the Target frame's top left (042-A keeps it there); X and Y on its page read and move it
-- relative to the Target's spot.

local _, ns = ...
if not ns.ready then return end

local Player, Layout, Daylight, Style = ns.Player, ns.Layout, ns.Daylight, ns.Style
local REF = Player.REF

local TT = {}
ns.TargetTarget = TT

-- Study 068's target of target in reference px, its height as drawn there. It is 25 shorter than the
-- study's 185, so a frame saved by its center at the former 136 stays clear of the Target.
TT.SIZE = { w = 160, h = 23 }

-- The study's texts. The name keeps the room of the percent's widest text and a gap of 4 px
-- (TV.name.gap), so the two never meet. The caption stands above the body.
TT.TEXT = {
    name = { inset = 14, fraction = 0.7, size = 13, fit = true, gap = 4 },
    percent = { inset = 11, fraction = 0.74, size = 17, font = ns.Media.DISPLAY, outline = "THICKOUTLINE" },
    caption = { inset = 0, base = -5, size = 8 },
    amount = Player.TEXT_V2.amount, powerText = Player.TEXT_V2.powerText,
}

local A = "appearance"
local SHARE = { lo = 0, hi = 1 }
local OFFSET = { lo = -600, hi = 600 }
local PROPS = {
    { A, "caption", "caption.show", false, "switch" },
    { A, "caption", "caption.font", Style.IDENTITY_RAIL.font, "list" },
    { A, "caption", "caption.size", TT.TEXT.caption.size / REF, { lo = 0, hi = 100 } },
    { A, "caption", "caption.outline", "", { "", "OUTLINE", "THICKOUTLINE" } },
    { A, "caption", "caption.shadow", false, "switch" },
    { A, "caption", "caption.alpha", 1, SHARE },
    { A, "caption", "caption.color", Style.RANKS.normal.ink, "color" },
    { A, "caption", "caption.align", "LEFT", { "LEFT", "CENTER", "RIGHT" } },
    { A, "caption", "caption.x", 0, OFFSET },
    { A, "caption", "caption.y", 0, OFFSET },
}
for _, p in ipairs(ns.Secondary.PROPS) do PROPS[#PROPS + 1] = p end

-- Sizes and offsets in UIParent units follow Daylight UI's master scale: a frame draws at the
-- master scale times its piece scale (Daylight.Mover.Scale), and a reference px from the Target
-- spans the master scale's units over REF. So the dock and X and Y read the same at every scale.

local scaleOf = Daylight.Mover.Scale

local function master() return Daylight.Mover.Scale(nil) end

-- The size in UIParent units a frame with settings st on mover key draws at: its physical px
-- at the drawn scale (Player.Geometry), as the factory sizes it.
local function sized(st, key, mirror)
    local p = Layout.PxPerUnit()
    local g = Player.Geometry(st, p * scaleOf(key), mirror)
    return g.W / p, g.frameH / p
end

-- An instance's frame size as drawn, in UIParent units, once it is built and sized; nil before.
-- The frame snaps its size to physical pixels, so this is the size the reference size rounds to.
local function drawnSize(inst)
    local f = inst.Frame()
    local frame = f and f.frame
    if not frame then return nil end
    local w, h, s = frame:GetWidth(), frame:GetHeight(), Layout.Scale(frame)
    if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return nil end
    return w * s, h * s
end

-- One such frame, standing beside another (the host), with its place: { inst, At, HostSpot, Home, Offset, SetOffset, KeepSpot,
-- ResetAxis, Locked }. o:
--   key            its unit, its store and Daylight UI's name for the frame it stands in for
--   host()         the instance it stands beside
--   at             its dock: its top left from the host's in reference px, or at(w), w the host's width as drawn
--   elsewhere()    where the host is while it is not PenUltimate UI's (center x, y and size in UIParent units), or nil
--   first(s)       a first spot of its own for store s, or nil
--   carry          Secondary.RailName's options
--   describe       the rest of its description (Player.Describe)
function TT.Frame(o)
    local F, key = {}, Layout.MoverKey(o.key)

    -- The host's spot (a CENTER offset in UIParent units) and its frame's drawn size in units:
    -- its saved mover spot, else its store's home, else the spot its first use would take. Reads
    -- only; nothing is written.
    function F.HostSpot()
        if o.elsewhere then
            local x, y, w, h = o.elsewhere()
            if x then return x, y, w, h end
        end
        local H = o.host()
        local hostKey = Layout.MoverKey(H.key)
        local st = H.Settings()
        local x, y = Daylight.Mover.Saved(hostKey)
        if not x then
            if Layout.Peek(H.key) then
                x, y = st.home.x, st.home.y
            else
                local scratch = {}
                Player.InheritSpot(scratch, H.description)
                x, y = scratch.home.x, scratch.home.y
            end
        end
        local w, h = drawnSize(H)
        if not w then w, h = sized(st, hostKey, H.description.mirror) end
        return x, y, w, h
    end

    -- The dock, in reference px from the host's top left.
    function F.At()
        if type(o.at) ~= "function" then return o.at end
        local _, _, w = F.HostSpot()
        return o.at(w * REF / master())
    end

    -- The center that puts a w x h frame's top left at ox, oy reference px from the host's top left.
    local function centerAt(ox, oy, w, h)
        local tx, ty, tw, th = F.HostSpot()
        local u = master() / REF
        return tx - tw / 2 + ox * u + w / 2, ty + th / 2 - oy * u - h / 2
    end

    -- The spot of store s at its first use and after a reset: o.first's, else its top left at the
    -- dock from where the host stands now.
    function F.Home(s)
        local x, y
        if o.first then x, y = o.first(s) end
        if x then return { x = x, y = y } end
        local scratch = {}
        for k, v in pairs(s) do scratch[k] = v end
        local t = Player.Tables(Player.UNITS[o.key])
        local w, h
        if F.inst then w, h = drawnSize(F.inst) end
        if not w then w, h = sized(Layout.Fill(scratch, t.defaults, t.follow), key) end
        local at = F.At()
        x, y = centerAt(at.x, at.y, w, h)
        return { x = x, y = y }
    end

    local function own()
        local inst = F.inst
        local st = inst.Settings()
        local x, y = Daylight.Mover.Saved(key)
        if not x then
            local home = Layout.Peek(inst.key) and st.home or F.Home(st)
            x, y = home.x, home.y
        end
        local w, h = drawnSize(inst)
        if not w then w, h = sized(st, key) end
        return x, y, w, h
    end

    -- Where the frame stands from the host's top left, in reference px: x right, y down.
    function F.Offset()
        local tx, ty, tw, th = F.HostSpot()
        local x, y, w, h = own()
        local u = REF / master()
        return ((x - w / 2) - (tx - tw / 2)) * u, ((ty + th / 2) - (y + h / 2)) * u
    end

    -- Moves the frame to x, y reference px from the host's top left and saves the spot, out of
    -- combat and unlocked only. False when it did not move.
    function F.SetOffset(ox, oy)
        if type(ox) ~= "number" or type(oy) ~= "number" then return false end
        local _, _, w, h = own()
        local ok = Daylight.Mover.SetSpot(key, centerAt(ox, oy, w, h))
        if ok then F.inst.Layout() end
        return ok
    end

    -- The undo of a move (Controls o.keep): the spot saved as the gesture starts, none included.
    function F.KeepSpot()
        local back = Daylight.Mover.KeepSpot(key)
        return back and { undo = function()
            local ok = back()
            if ok then F.inst.Layout() end
            return ok
        end } or nil
    end

    -- Puts one axis back on the dock (i 1: X, 2: Y) from where the host stands now; the other
    -- axis stays. False when it did not move.
    function F.ResetAxis(i)
        local x, y = F.Offset()
        local at = F.At()
        if i == 1 then x = at.x else y = at.y end
        return F.SetOffset(x, y)
    end

    -- Whether its mover is locked in unlock mode (nothing moves it by hand then).
    function F.Locked() return Daylight.Mover.Locked(key) == true end

    -- The rail's own look stays filled in for a player who turns the rail on.
    local defaults = ns.Secondary.Defaults("B", TT.SIZE.w, TT.SIZE.h)
    defaults["rail.on"] = false
    defaults["name.size"], defaults["percent.size"] = TT.TEXT.name.size / REF, TT.TEXT.percent.size / REF
    defaults["ghost.on"] = false

    -- Daylight UI's own choices for the frame win while PenUltimate UI's store holds none.
    local computed, follows = ns.Secondary.Follow(o.key, defaults)
    ns.Secondary.RailName(computed, defaults, o.carry)

    local D = {
        name = o.key, unit = o.key, player = false, key = o.key, piece = o.key, enabled = o.key .. ".enabled",
        poll = 0.1, watch = true, mirror = false, ownAmount = true, range = true, textV2 = TT.TEXT,
        near = function(s) return F.Home(s) end, daylightMover = "unitframes." .. o.key,
        railLayout = ns.Secondary.RAIL, material = ns.Secondary.Material, follows = follows, healthText = true,
        draws = { cast = false, swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
            pvpTimer = false },
        unitEvents = {},
        props = PROPS,
        defaults = defaults,
        computed = computed,
    }
    for k, v in pairs(o.describe) do D[k] = v end
    Player.UNITS[o.key] = Player.Describe(D)

    -- It ships off; <key>.enabled turns it on (Options.lua).
    F.inst = Player.New({ unit = o.key, key = o.key, standIn = true, mover = true, secure = true, spot = true, fade = true })
    return F
end

-- The production target of target, at 029's dock B from the Target's body. A profile's 029-B name values (showName, name.*)
-- carry to the rail name until its own are set; its gradient's saved ends too (railCarry, Player.TextPair).
for k, v in pairs(TT.Frame({
    key = "targettarget", host = function() return Player.Target end, at = { x = 380, y = 3 }, carry = { carry = true },
    describe = {
        label = "PenUltimate UI target of target", frameName = "PenUltimateUITargetTargetFrame",
        powerName = "PenUltimateUITargetTargetPowerBar", powerLabel = "PenUltimate UI target of target power bar",
        noun = "target of target", swap = "PLAYER_TARGET_CHANGED", swapOn = { UNIT_TARGET = "target" },
        caption = "TARGET OF TARGET", railCarry = "name", fill = ns.Secondary.FillFrom("targettarget", "left"),
        events = { "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "LOADING_SCREEN_DISABLED" },
    },
})) do TT[k] = v end
Player.TargetTarget = TT.inst
