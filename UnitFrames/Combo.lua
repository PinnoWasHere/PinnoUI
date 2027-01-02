-- Combo points (Study 042-B C Engraved Register; docs/tasks/p2-combo.yaml): Daylight UI's own
-- target combo row, shown on PenUltimate UI's Target frame and dressed in C's look. It ships on behind
-- its own switch (combo.enabled) and works only while PenUltimate UI's Target stands in for Daylight
-- UI's.
--
-- Daylight UI's row is a child of its target frame, so the Target's stand-in hides it. A wrap on
-- Daylight UI's Combo.Layout (Daylight.Combo.Wrap) lays the row out on PenUltimate UI's frame instead:
-- Daylight UI's own layout parents it there and applies the attach point (target, player, or on
-- its own), side, alignment, offsets, stretch, size, height and gap. Daylight UI keeps the count,
-- its events, the full color, the sweep, the spark, the target swap and test mode. PenUltimate UI
-- reads no count; every lit layer follows the fill texture Daylight UI drives.
--
-- On its host the row clears the frame's own content: above it, the texts and the rail; below
-- it, the attached cast bar and swing timer. That room is the same on every target and on none,
-- and the row draws over the power bar. The Target's aura rows clear the row in turn. A row on
-- its own shows with PenUltimate UI's Target alone and fades and dims with it.
--
-- The row shows on a target you can attack (D25), as Daylight UI's nameplate row does. On any other
-- target it is at opacity 0, which works in a fight and moves nothing.
--
-- The C look on each pip: Daylight UI's shell and empty part hidden, PenUltimate UI's housing, edge and
-- drop, the fill moved to a track inside the edge with a hatch, and on a lit pip a pigment
-- stroke. No number is drawn (owner, 2026-12-18). The pigment is Daylight UI's combo color for
-- that pip. The ends are square while the look is on; Daylight UI's ends come back with it off.
--
-- Off, or the Target given back: the wrap ends, PenUltimate UI's pieces hide, Daylight UI's shell and
-- empty part show, and Daylight UI lays the row out on its own frame again. The give-back is owed
-- until every step of it has run, and waits for a layout in progress to unwind. The row may sit
-- on a protected frame, so every layout waits for the end of a fight.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Player, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Player, ns.Geometry

local C = {}
ns.Combo = C

local function get(key) return ns.Get("combo." .. key) end

local function plain(v)
    local f = rawget(_G, "issecretvalue")
    if f and f(v) then return false end
    return type(v) == "number" and v == v
end

local function num(key, fallback)
    local v = get(key)
    return plain(v) and v or fallback
end

local function rgb(key, fallback)
    local v = get(key)
    if type(v) == "table" and plain(v[1]) and plain(v[2]) and plain(v[3]) then return { v[1], v[2], v[3] } end
    return fallback
end

local wrap                                         -- the Combo.Layout wrap, while on
local on = false
local owed = false                                 -- a give-back that has not run to its end
local listening = false
local watcher                                      -- hears what changes whether you can attack the target
local samples = {}                                 -- the hooks on Daylight UI's test mode, while on
local painted = false                              -- the free holder takes the Target's fade
local lastWhere                                    -- the row's place and room at the last hosted layout
local pieces = setmetatable({}, { __mode = "k" }) -- pip -> Render.ComboPieces
local hooked = setmetatable({}, { __mode = "k" }) -- host frame -> true
local seen = setmetatable({}, { __mode = "k" })   -- host frame -> { head, foot, k, level } it was laid out with

-- PenUltimate UI's Target frame while it stands in for Daylight UI's, else nil.
local function targetFrame()
    local T = Player.Target
    if not (T and T.StoodIn() == true) then return nil end
    local f = T.Frame()
    return f and f.frame or nil
end

-- PenUltimate UI's player frame while it stands in for Daylight UI's, else nil.
local function playerFrame()
    if Player.StoodIn() ~= true then return nil end
    local f = Player.Frame()
    return f and f.frame or nil
end

function C.Wanted() return ns.ModuleOn("combo") and targetFrame() ~= nil end

function C.State() return on and "on" or "off" end

-- Why the look is not on, or nil.
function C.Why()
    if on then return nil end
    local ok, why = Daylight.Combo.Available()
    if not ok then return why end
    if not ns.ModuleOn("combo") then return "Combo points are off." end
    if not targetFrame() then return "PenUltimate UI's Target frame is not standing in for Daylight UI's." end
    return "The change waits for the end of the fight."
end

-- The pieces made so far (pip -> pieces). Read only.
function C.Pieces() return pieces end

-- == The look ==

-- The setting names of each look: the Target's, and the nameplate row's plate* set.

local LAYERS = { "housingColor", "housingAlpha", "edgeColor", "edgeAlpha", "edgeSize", "shadowColor",
    "shadowAlpha", "shadowSpread", "shadowDrop", "track", "trackAlpha", "hatch", "hatchColor", "hatchAlpha",
    "hatchPitch", "glowSource", "glowColor", "glowAlpha", "glowSize" }
local TARGET_KEYS, PLATE_KEYS = {}, {}
for _, k in ipairs(LAYERS) do
    TARGET_KEYS[k] = k
    PLATE_KEYS[k] = "plate" .. k:sub(1, 1):upper() .. k:sub(2)
end
C.PLATE_KEYS = PLATE_KEYS

-- What every pip of a row looks like, read once a row: all but the stroke. plate: the nameplate
-- row's own look.
local function rowLook(plate)
    local S = plate and Style.COMBO_PLATE or Style.COMBO
    local K = plate and PLATE_KEYS or TARGET_KEYS
    return {
        housing = { color = rgb(K.housingColor, S.housing), alpha = num(K.housingAlpha, S.housingAlpha) },
        edge = { color = rgb(K.edgeColor, S.edge), alpha = num(K.edgeAlpha, S.edgeAlpha), size = num(K.edgeSize, S.edgeSize) },
        shadow = { color = rgb(K.shadowColor, S.shadow), alpha = num(K.shadowAlpha, S.shadowAlpha),
            spread = num(K.shadowSpread, S.shadowSpread), drop = num(K.shadowDrop, S.shadowDrop) },
        track = { ratio = num(K.track, S.track), alpha = num(K.trackAlpha, S.trackAlpha) },
        hatch = { on = ns.Switch("combo." .. K.hatch, true), color = rgb(K.hatchColor, S.hatch),
            alpha = num(K.hatchAlpha, S.hatchAlpha), pitch = num(K.hatchPitch, S.hatchPitch) },
        stroke = { pigment = S.pigment, custom = get(K.glowSource) == "custom", color = rgb(K.glowColor),
            alpha = num(K.glowAlpha, S.glowAlpha), size = num(K.glowSize, S.glowSize) },
    }
end

-- A pip's look: its row's, with the stroke in the pip's own color.
local function look(pip, r)
    local s = r.stroke
    local pigment = Daylight.Combo.PipColor(pip) or s.pigment
    return {
        housing = r.housing, edge = r.edge, shadow = r.shadow, track = r.track, hatch = r.hatch,
        glow = { color = s.custom and s.color or pigment, alpha = s.alpha, size = s.size,
            full = not s.custom and Daylight.Combo.FullColor(pip) or nil },
    }
end

-- Every pip of row in the C look, after its layout. made: pip -> its pieces. bare: the pips have no
-- Daylight UI shell or slant to take off (a preview's sample row).
function C.Dress(row, made, bare)
    local r = rowLook()
    for _, pip in ipairs(row.pips) do
        local t = made[pip]
        if not t then
            t = Render.ComboPieces(pip, pip.bar, pip.full)
            made[pip] = t
        end
        if not bare then
            Daylight.Combo.Native(pip, false)
            Daylight.Combo.Square(pip)
        end
        local w, h = pip:GetWidth(), pip:GetHeight()
        if plain(w) and plain(h) and w > 0 and h > 0 then Render.ComboPaint(t, look(pip, r), h, w) end
    end
end

local function dress(row)
    if on then C.Dress(row, pieces) end
end

-- Daylight UI's own pips back: PenUltimate UI's pieces hidden, its shell and empty part shown. Each
-- pip on its own, so one that fails leaves the rest done. True when every pip came back.
local function undress()
    local ok = true
    for pip, t in pairs(pieces) do
        if not Daylight.Run(Render.ComboAway, t) then ok = false end
        if not Daylight.Run(Daylight.Combo.Native, pip, true) then ok = false end
    end
    return ok
end

-- == Only on a target you can attack ==

local secret = rawget(_G, "issecretvalue") or function() return false end

-- The game's aura code reads a unit's side again on these (Blizzard_AuraContainerUtil.lua 41-49).
local SIDE_EVENTS = { "UNIT_FACTION", "UNIT_FLAGS" }

-- What you can attack changes on these with no event on the unit, and the answer can lag, so it is
-- read again a second later (Daylight UI's nameplates, Manager.lua 682-692, 1064).
local LATE_EVENTS = { "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }
local LATE = 1

-- Whether there is a target and the client says plainly that you cannot attack it.
local function friendly()
    local there, attack = UnitExists("target"), Player.Attackable("target")
    if secret(there) or secret(attack) then return false end
    return there == true and attack == false
end

local function veil(row, share) row:SetAlpha(1 - share) end

-- The hosted row fades to opacity 0 on a target you cannot attack, else to 1. Test mode always shows it.
local function reveal()
    local row = Daylight.Combo.Row()
    if row then ns.Passage.Light(row, on and not Daylight.Combo.Sampling(row) and friendly(), veil, not on) end
end

local function revealLate()
    reveal()
    C_Timer.After(LATE, reveal)
end

local function watch()
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:SetScript("OnEvent", function(self, event) self.on[event]() end)
        watcher.on = { PLAYER_TARGET_CHANGED = reveal, UNIT_TARGETABLE_CHANGED = revealLate }
        for _, e in ipairs(SIDE_EVENTS) do watcher.on[e] = reveal end
        for _, e in ipairs(LATE_EVENTS) do watcher.on[e] = revealLate end
    end
    watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
    watcher:RegisterUnitEvent("UNIT_TARGETABLE_CHANGED", "target")
    for _, e in ipairs(SIDE_EVENTS) do watcher:RegisterUnitEvent(e, "player", "target") end
    for _, e in ipairs(LATE_EVENTS) do watcher:RegisterEvent(e) end
    if #samples == 0 then samples = Daylight.Combo.OnSample(reveal) end
end

local function unwatch()
    if watcher then watcher:UnregisterAllEvents() end
    for _, h in ipairs(samples) do Daylight.Unhook(h) end
    samples = {}
    reveal()
end

-- == The row's place, room and fade ==

local function relayout() Daylight.AfterCombat(Daylight.Combo.Relayout, "combo") end

-- The PenUltimate UI instance whose frame is frame, or nil.
local function owner(frame)
    if frame == targetFrame() then return Player.Target end
    if frame == playerFrame() then return Player.Production end
    return nil
end

local function scaleOf(region)
    local s = region and region:GetEffectiveScale()
    return plain(s) and s > 0 and s or 1
end

-- Frame's own room above and below it, in its units: the texts, the rails where their offsets
-- put them, the attached cast bar and swing timer. Then k, the row's units per frame unit.
local function clearance(frame, row)
    local I = owner(frame)
    local head, foot = 0, 0
    if I and I.Room then head, foot = I.Room() end
    if I and I.RailTop then head = math.max(head, I.RailTop()) end
    return head, foot, scaleOf(frame) / scaleOf(row or Daylight.Combo.Row())
end

-- The level of a row on instance I's frame: over its power bar, attached or on its own, and the
-- texts on it.
local function levelOn(I)
    local f = I.Frame()
    return math.max(f.text.layer:GetFrameLevel(), f.powerLayer and f.powerLayer:GetFrameLevel() or 0) + 1
end

C.LevelOn = levelOn

-- Stands row at level, each pip one over it with its parts at their own distances, then the row's
-- lights. Every level is set from the row's, since a new parent can level the row alone.
local function raise(row, level)
    row:SetFrameLevel(level)
    for _, pip in ipairs(row.pips) do Player.HoldLevel(pip, level + 1) end
    local lights = Daylight.Combo.Lights(row)
    if lights then lights:SetFrameLevel(row.pips[#row.pips].full:GetFrameLevel() + 1) end
end

-- A preview's row leveled as the live one on instance I's frame.
function C.Raise(row, I) raise(row, levelOn(I)) end

-- What Daylight UI's layout reads to clear frame's own content (Combo.lua 147-151), in the row's
-- units: a region as tall as the room above the frame, and the room below it.
local function room(frame, row)
    local head, foot, k = clearance(frame, row)
    seen[frame] = { head, foot, k, levelOn(owner(frame)) }
    local tab
    if head > 0 then
        local h = head * k + Geometry.Px(frame, 1)
        tab = { IsShown = function() return true end, GetHeight = function() return h end }
    end
    return { tab = tab, foot = foot * k }
end

-- The frames to lay the row on while the look is on, and their room.
local function hosts()
    if not on then return nil end
    local t = targetFrame()
    if not t then return nil end
    return t, playerFrame(), room
end

local NONE = {}

-- The free row's holder, while it fades with PenUltimate UI's Target.
local function holderKids()
    if not (on and Daylight.Combo.At() == "free") then return NONE end
    local h = Daylight.Combo.Holder()
    return h and { h } or NONE
end

-- A row's room up and down (its units) in the frame's units past its own head and foot, with what the
-- row clears beyond them (a rail moved up). s: the clearance it was laid out with { head, foot, k }.
function C.Past(up, down, s, head, foot)
    local k = s[3]
    if up > 0 then up = up / k + math.max(0, s[1] - (head or s[1])) end
    if down > 0 then down = down / k + math.max(0, s[2] - (foot or s[2])) end
    return up, down
end

-- Whether host frame has another room, scale or level than the row was laid out with. The row takes the Target's
-- scale on either host, so a change of one frame can be the other's.
local function stale(frame)
    local s = frame and seen[frame]
    if not s then return false end
    local head, foot, k = clearance(frame)
    return s[1] ~= head or s[2] ~= foot or s[3] ~= k or s[4] ~= levelOn(owner(frame))
end

-- The guest each host instance keeps (Player I.SetGuest): the row's room for that frame's aura
-- rows while the row sits on it, a new layout when the frame's room or scale moves, and the free
-- holder in the Target's fade.
local function guest(I, isTarget)
    local at = isTarget and "target" or "player"
    local function frameOf()
        local f = I.Frame and I.Frame()
        return f and f.frame or nil
    end
    return {

        room = function(head, foot)
            if not on then return 0, 0 end
            local up, down = Daylight.Combo.Room(at)
            local s = seen[frameOf() or NONE]
            if not s or (up <= 0 and down <= 0) then return 0, 0 end
            return C.Past(up, down, s, head, foot)
        end,
        moved = function()
            if on and (stale(targetFrame()) or stale(playerFrame())) then relayout() end
        end,
        kids = function() return isTarget and holderKids() or NONE end,
    }
end

local guests = {}

local function guestOn(I, isTarget)
    if not (I and I.SetGuest) then return end
    guests[I] = guests[I] or guest(I, isTarget)
    I.SetGuest(guests[I])
end

-- While the row is on its own, the holder has one fade and range owner, PenUltimate UI's Target: it
-- leaves Daylight UI's target pieces and joins the Target's fade area, mouseover included, on the
-- Target's layer unless the player picked one. Otherwise it goes back to Daylight UI's target, its
-- layer and its fade.
local function settleFade()
    local T = Player.Target
    local h = Daylight.Combo.Holder()
    if on and Daylight.Combo.At() == "free" then
        painted = true
        Daylight.Combo.Adopt(true)
        Daylight.Combo.Stratify(targetFrame())
        if T.GuestPaint then T.GuestPaint() end
    elseif painted then
        painted = false
        if h and T.FadeForget then T.FadeForget(h) end
        Daylight.Combo.Adopt(false)
        Daylight.Combo.Stratify()
        Daylight.Combo.FadeBack()
    end
end

-- Both hosts' aura rows placed again: the row's old host gives its room back, the new one takes
-- it.
local function reflow()
    for _, I in ipairs({ Player.Target, Player.Production }) do
        if I and I.AuraRoom then I.AuraRoom() end
    end
end

-- The row's place and room, and each host's clearance, as one string.
local function where()
    local up, down = Daylight.Combo.Room(Daylight.Combo.At())
    local parts = { tostring(Daylight.Combo.At()), up, down }
    for _, frame in ipairs({ targetFrame() or false, playerFrame() or false }) do
        local s = frame and seen[frame]
        if s then parts[#parts + 1] = s[1] .. "/" .. s[2] .. "/" .. s[3] end
    end
    return table.concat(parts, "|")
end

-- The level of the live row: over its host's power bar and texts. A row on its own keeps Daylight
-- UI's level when that is higher, and a row on Daylight UI's own player frame always does.
local function liveLevel()
    local at = Daylight.Combo.At()
    local host = at ~= "player" and targetFrame() or playerFrame()
    if not host then return Daylight.Combo.Level() end
    local level = seen[host][4]
    return at == "free" and math.max(level, Daylight.Combo.Level()) or level
end

-- After each hosted layout: the row's level, the look, the holder's layer and fade, and both
-- hosts' aura rows when the row's place or room changed.
local function after(row)
    raise(row, liveLevel())
    dress(row)
    settleFade()
    local now = where()
    if now ~= lastWhere then
        lastWhere = now
        reflow()
    end
end

-- A row on its own shows and hides with PenUltimate UI's Target alone, and a stretched row follows a
-- frame that changes width.
local function hook(frame)
    if not frame or hooked[frame] then return end
    hooked[frame] = true
    frame:HookScript("OnShow", function(self) if on and self == targetFrame() then Daylight.Combo.Follow(true) end end)
    frame:HookScript("OnHide", function(self) if on and self == targetFrame() then Daylight.Combo.Follow(false) end end)
    frame:HookScript("OnSizeChanged", function() if on then relayout() end end)
end

-- The Target's /dui test sample stands for it (shown), so a row on its own shows with it.
function C.Sampled(shown)
    if on and Daylight.Combo.At() == "free" then Daylight.Combo.Follow(shown) end
end

-- A stand-in taken or given back (the Target's or the player's) settles a frame later, when the
-- frame is built.
local function listen()
    if listening then return end
    listening = Daylight.OnStandIn(function()
        if C_Timer and C_Timer.After then C_Timer.After(0, function() C.Apply() end) else C.Apply() end
    end)
end

-- The give-back's last steps, out of combat: the pips undressed, then Daylight UI's layout on its
-- own frame at its own levels. Owed again until all run to their end.
local function giveBack()
    if on then return end
    local ok = undress()
    if not Daylight.Combo.Relayout() then return end
    raise(Daylight.Combo.Row(), Daylight.Combo.Level())
    if ok then owed = false end
end

-- Takes the row onto PenUltimate UI's Target in the C look, or gives it back.
function C.Apply()
    listen()
    C.PlateApply()
    if C.Wanted() and Daylight.Combo.Available() then
        if not wrap then wrap = Daylight.Combo.Wrap(hosts, after) end
        if not wrap then
            on = false
            return
        end
        on, owed = true, false
        watch()
        reveal()
        guestOn(Player.Target, true)
        if playerFrame() then guestOn(Player.Production, false) end
        hook(targetFrame())
        hook(playerFrame())
        relayout()
        return
    end
    if not (on or wrap or owed) then return end
    on, owed = false, true
    unwatch()

    -- A layout in progress keeps PenUltimate UI's frames in Daylight UI's fields until it unwinds.

    Daylight.Combo.Settled(function()
        if on then return end
        if wrap then
            Daylight.Unhook(wrap)
            wrap = nil
        end
        for I in pairs(guests) do I.SetGuest(nil) end
        lastWhere = nil
        settleFade()
        reflow()
        Daylight.AfterCombat(giveBack, "combo")
    end)
end

-- Every pip painted again after a look setting changed.
function C.Repaint()
    C.PlateApply()
    if not on then return end
    local row = Daylight.Combo.Row()
    if row then dress(row) end
end

-- == On the nameplate ==
--
-- Daylight UI's nameplate combo row, on the target's plate, in PenUltimate UI's look on every plate it
-- skins: one look, with no switch of its own (owner, 2026-12-28). The row has its own look values
-- (the plate* settings, Style.COMBO_PLATE), sized for its small pip: a lit pip is mostly pigment.
-- Its shadow is drawn at its set spread and drop, over the next pip, the bar or the cast bar when
-- it reaches them (D14). Daylight UI keeps the count, the height, the gap, the colors, the lights
-- and whether the row shows.
--
-- PenUltimate UI follows its Place, Paint and LayoutRow, gives the row its seat and dresses each pip. The
-- seat: centered under the body's black border and as wide as it, times plateWidth, moved by plateX
-- and plateY. Each pip leans as the body's ends do. The row keeps Daylight UI's gap from the bar,
-- or stands 1 px clear of a wider outer line. Nothing on the row is measured, since the plate hangs
-- off a restricted region.
--
-- The row is dressed only after a completed Place or LayoutRow, on the plate that placement left
-- it on. Daylight UI's Place paints the row before it lays it out, so a Paint on a plate not yet
-- placed waits for the Place to end. A Paint on the placed plate dresses a dressed row again for
-- its colors. A placement that keeps the plate and the pip shape leaves the dress as it is.
--
-- With PenUltimate UI's plates off, or with the row on a plate PenUltimate UI does not draw, the pieces hide, Daylight UI's border
-- and empty part show, and Daylight UI lays the pips out and paints them again. Nothing is called
-- on a plate, the row, a pip region or a piece of PenUltimate UI's the client refuses. The full-row
-- callbacks stop the moment the give-back begins. The give-back stays owed until every step of it
-- runs to its end, and runs again at the next placement, plate draw or setting change. A dress
-- that fails is given back and not tried again on that plate. With any of the three hooks
-- refused, the look stands down.

local PC = Daylight.PlateCombo
local platePieces = setmetatable({}, { __mode = "k" }) -- nameplate pip -> Render.ComboPieces
local plateOn = false                                  -- the row is dressed
local plateAt                                          -- the plate it was dressed on
local plateShape = {}                                  -- Daylight UI's pip shape it was dressed at
local plateShaped = false                              -- that shape was plain and is held
local plateOwed = false                                -- a give-back that has not run to its end
local plateBusy = false                                -- Daylight UI's relayout after a give-back
local plateRefused                                     -- the plate a dress failed on
local placedOn                                         -- the plate the last completed placement left the row on
local following = false                                -- Place, Paint and LayoutRow all hooked
local hookTried = false                                -- the hooks were asked for since the last setting change
local seating = false                                  -- Daylight UI's layout under way for PenUltimate UI's seat
local seat = {}                                        -- { x, y, w, slope } the row was last given
local standing                                         -- the plate it showed dressed on after the last placement

function C.PlateWanted() return ns.ModuleOn("plates") end

function C.PlateState() return plateOn and "on" or "off" end

-- Why the nameplate look is not on, or nil.
function C.PlateWhy()
    if plateOn then return nil end
    local ok, why = PC.Available()
    if not ok then return why end
    if not ns.ModuleOn("plates") then return "PenUltimate UI's nameplates are off." end
    if hookTried and not following then return "Daylight UI refused a hook PenUltimate UI needs for its nameplate combo points." end
    return "Your target's plate is not one PenUltimate UI draws."
end

-- The nameplate pieces made so far (pip -> pieces). Read only.
function C.PlatePieces() return platePieces end

-- Whether PenUltimate UI draws plate p now, by Daylight UI's own usable test.
local function skinned(p)
    local P = ns.Plates
    return p ~= nil and P ~= nil and P.Drawn(p) == true and Daylight.Plates.Usable(p) == true
end

-- Whether pip and the pieces made on it answer.
local function pipAnswers(pip)
    if not PC.Answers(pip) then return false end
    local t = platePieces[pip]
    return t == nil or not Render.ComboAny(t, PC.Refused)
end

-- Whether every region a dress or give-back reaches answers: the row, each of its pips and their
-- regions, and every pip PenUltimate UI made pieces on.
local function answers(row)
    if PC.Refused(row) then return false end
    for _, pip in ipairs(row.pips) do
        if not pipAnswers(pip) then return false end
    end
    for pip in pairs(platePieces) do
        if not pipAnswers(pip) then return false end
    end
    return true
end

-- Daylight UI's three calls hooked, asked for once per setting change (retry). The row's place
-- now is a completed placement, since no Place was under way while unhooked.
local function follow(retry)
    if following or (hookTried and not retry) then return following end
    hookTried = true
    following = PC.Hook(C.PlateFollow) == true
    if following then
        local row = PC.Row()
        placedOn = row and PC.Plate(row)
    end
    return following
end

-- The seat of a row of h unit tall pips on plate p, drawn by skin s: the bar it hangs from, how far
-- right of the bar's left and past its bottom (above: its top) it starts, its width, the lean of its
-- ends, and whether it stands over the bar. nil when s draws nothing.
local function seatOf(p, s, pip, h)
    local gap, above = PC.Room(p)
    local bar, x, w, out, T, slope = ns.Plates.Border(s, above)
    if not bar then return nil end
    local lean, wide = slope * h, w * num("plateWidth", 1)
    local y = math.max(T + gap, out + Geometry.Px(pip, 1))
    local up = Geometry.Px(pip, num("plateY", 0))
    x = x + (w - wide - lean) / 2 + Geometry.Px(pip, num("plateX", 0))
    return bar, x, above and y + up or y - up, wide + lean, slope, above
end

-- Whether the row has the seat it would be given now, at the shape it was dressed at.
local function seatHeld(row, p)
    if not (plateShaped and PC.SameShape(row, plateShape)) then return false end
    local _, h = PC.Size(row)
    local bar, x, y, w, slope = seatOf(p, ns.Plates.States()[p], row.pips[1], h)
    return bar ~= nil and seat.x == x and seat.y == y and seat.w == w and seat.slope == slope
end

local function plateDress(row, w, h, pieces, slope)
    local r = rowLook(true)
    for _, pip in ipairs(row.pips) do
        local t = pieces[pip]
        if not (t and t.built) then
            t = t or {}
            pieces[pip] = t
            Render.ComboPieces(pip, pip.bar, pip.full, t)
        end
        PC.Native(pip, false)
        PC.Square(pip, Render.ComboPaint(t, look(pip, r), h, w, slope))
    end
end

-- The row seated on plate p, drawn by skin s, and dressed: true, or nil when s draws nothing. Raises when Daylight UI's layout fails.
local function plateLay(row, p, s, made)
    local _, h = PC.Size(row)
    local bar, x, y, w, slope, above = seatOf(p, s, row.pips[1], h)
    if not bar then return end
    seating = true
    local laid = PC.Seat(row, p, bar, x, y, w, above)
    seating = false
    if not laid then error("Daylight UI's combo row layout failed", 0) end
    if made == platePieces then seat.x, seat.y, seat.w, seat.slope = x, y, w, slope end
    local pw, ph = PC.Size(row)
    plateDress(row, pw, ph, made, slope)
    return true
end

local function keep(err) return err end

-- Daylight UI's own pips back, each step on its own guard, then its layout and paint. Nothing
-- runs while the row's plate or a pip is refused. Owed until every step runs to its end.
local function plateUndress(row)
    plateOn, plateOwed, standing = false, true, nil

    -- The full-row callbacks stop now, even when the rest waits.

    for _, t in pairs(platePieces) do t.dressed = false end
    local p = PC.Plate(row)
    if p and Daylight.Plates.Usable(p) ~= true then return end
    if not answers(row) then return end
    local ok = true
    for pip, t in pairs(platePieces) do
        if not Daylight.Run(Render.ComboAway, t) then ok = false end
        if not Daylight.Run(PC.Native, pip, true) then ok = false end
    end

    -- The guard is released even when the error handler raises in turn.

    plateBusy = true
    local ran, done, laid = xpcall(Daylight.Run, keep, PC.Relayout)
    plateBusy = false
    if ok and ran and done and laid == true then plateOwed, plateAt = false, nil end
end

-- The row seated and dressed while it sits on a plate PenUltimate UI draws, else given back. force does it
-- again on the same plate and seat (a layout of Daylight UI's, a paint or a look setting) and asks
-- for refused hooks again. paintOnly redresses a dressed row and never gives it back.
local function plateSync(force, paintOnly)
    if plateBusy then return end
    local want = C.PlateWanted()
    if not (want or plateOn or plateOwed) then return end
    want = want and follow(force)
    local row = PC.Row()
    if not row then return end
    local p = PC.Plate(row)
    if plateRefused ~= p then plateRefused = nil end
    if want and skinned(p) and plateRefused == nil then

        -- A Place under way, or a row Daylight UI has not laid out yet, waits for the layout.

        if p ~= placedOn then return end
        if not PC.Size(row) then return end
        if plateOn and plateAt == p and not force and seatHeld(row, p) then return end
        if paintOnly and not plateOn then return end
        local reach = answers(row)
        if reach and Daylight.Run(plateLay, row, p, ns.Plates.States()[p], platePieces) then
            local came = plateAt ~= p
            plateOn, plateOwed, plateAt = true, false, p
            plateShaped = PC.Shape(row, plateShape)
            if came then ns.Passage.In(row) end
            return
        end

        -- A refused pip, or a dress that failed part way and is given back whole.

        plateRefused = p
        if reach then plateOn = true end
    end
    if paintOnly then return end
    if plateOn or plateOwed then plateUndress(row) end
end

-- == The row leaving a plate ==
--
-- Daylight UI has one row and hides or moves it in one step. A second row, the twin, takes its place on the plate it left,
-- shows what it showed and fades out there. When the client takes the plate itself, the row goes with it.

local twin                  -- the second row, once one was needed
local twinPieces = {}       -- its pip -> Render.ComboPieces
local held = {}             -- what the row's bars showed at the last placement

-- share: how far the twin has faded out.
local function fadeTwin(row, share)
    veil(row, share)
    if share >= 1 then row:Hide() end
end

local function twinGone() ns.Passage.Light(twin, true, fadeTwin, true) end

-- The twin fades out on plate p, where the row stood.
local function leave(row, p)
    if not (ns.Passage.Moves() and PC.HearsLeave() and skinned(p) and PC.Size(row) and answers(row)) then return end
    if not twin then
        twin = PC.Twin()
        if not twin then return end
        twin:SetScript("OnHide", twinGone)
    end
    twinGone()
    if not PC.Match(twin, row, p, held) then return end
    plateLay(twin, p, ns.Plates.States()[p], twinPieces)
    ns.Passage.Light(twin, false, fadeTwin, true)
    twin:Show()
    ns.Passage.Light(twin, true, fadeTwin, false, "NORMAL")
end

-- Notes where the row stands dressed after a placement, and what it shows.
local function stands(row)
    standing = plateOn and row:IsShown() and PC.Plate(row) or nil
    if standing then PC.Values(row, held) end
end

-- After Daylight UI's Place, Paint, LayoutRow or Leave. A Place or LayoutRow of the row is a completed
-- placement; a Paint only refreshes a dressed row on the plate already placed.
function C.PlateFollow(kind, a)
    if not following or seating then return end
    if kind == "Leave" then
        if standing == a then standing = nil end
        return
    end

    -- An inactive row with nothing owed is left alone; a setting that turns the plates on reads
    -- the row's plate then (C.PlateApply).

    if not (plateOn or plateOwed or C.PlateWanted()) then return end
    local row = PC.Row()
    if not row then return end
    if kind == "Paint" then
        if a == row and plateOn and PC.Plate(row) == placedOn then plateSync(true, true) end
        return
    end
    if kind == "LayoutRow" and a ~= row then return end
    placedOn = PC.Plate(row)

    -- A Place that only read the count left the row where it was.

    if kind == "Place" and a and plateOn and plateAt == placedOn and plateShaped and PC.SameShape(row, plateShape) then return stands(row) end
    if kind == "Place" and standing and standing ~= placedOn then Daylight.Run(leave, row, standing) end
    plateSync(true)
    if kind == "Place" then stands(row) end
end

-- A preview's row (Daylight.Plates.SampleRow) on its plate p, seated and dressed as the live one once
-- its skin s is drawn. made: the preview's own pieces, by pip. True when s seats it.
function C.PlateSample(row, p, s, made)
    local seated = false
    if PC.Size(row) then Daylight.Run(function() seated = plateLay(row, p, s, made) == true end) end
    return seated
end

-- PenUltimate UI drew or gave back plate p: the row follows when it sits there. This runs on every
-- plate draw, so with the plates off and nothing owed it stops at the first test.
function C.PlateSeen(p)
    if not (plateOn or plateOwed or C.PlateWanted()) or plateBusy then return end
    local row = PC.Row()
    if not row then return end

    -- A plate that is the target no more is about to lose the row.

    if PC.Plate(row) == p and not Daylight.Plates.IsTarget(p) and plateOn then return end
    if PC.Plate(row) == p or plateAt == p then plateSync(false) end
end

-- PenUltimate UI's plates or a look setting changed: tried again, a refused plate and
-- refused hooks included.
function C.PlateApply()
    plateRefused = nil
    if following and not (plateOn or plateOwed) then
        local row = PC.Row()
        placedOn = row and PC.Plate(row)
    end
    plateSync(true)
end
