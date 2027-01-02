-- Retail's class resources (Holy Power, runes, chi, essence and the rest) on PenUltimate UI's Player: Daylight UI's own
-- rows, hung on PenUltimate UI's frame while it stands in for Daylight UI's. Each has a place (res.<id>.place): beside the
-- power bar in the empty space, under it at its width or the frame's, or above the frame. A row on its own or on the
-- personal display is left alone. Daylight UI keeps the rows' counts, fills, colors and other settings; PenUltimate UI draws the
-- line round each point and the light along its fill, and fades a row that has a fade of its own.
-- A row over the frame rides on the eye art. The extra mana bar is seen only while your mana is not full, unless it is
-- set to stay (res.mana.full).
-- Nothing runs on Forever, which has none of these rows.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Player, Combo, Passage = ns.Daylight, ns.Geometry, ns.Player, ns.Combo, ns.Passage
local Render, Style = ns.Render, ns.Style
local DR = Daylight.Resources

local R = {}
ns.Resources = R

-- == Settings ==

R.PLACES = { "beside", "power", "frame", "above" }

local function prop(id, name, default, spec) Player.Prop("content", nil, "res." .. id .. "." .. name, default, spec) end
for _, kind in ipairs(DR.Kinds()) do
    prop(kind.id, "place", "beside", R.PLACES)
    prop(kind.id, "match", true, "switch")
    if kind.id == "mana" then prop(kind.id, "full", false, "switch") end
end

-- The look every row on the frame wears: the line round each point, and the light on its fill. Forever has no rows and gets none of it.
R.LOOK = Daylight.Retail() and { { "look", true, "switch" }, { "line", Style.COMIC.ink, "color" }, { "lineAlpha", 1, { lo = 0, hi = 1 } },
    { "lineSize", 2, { lo = 0, hi = 6 } }, { "light", Style.COMIC.white, "color" }, { "lightAlpha", 0.4, { lo = 0, hi = 1 } },
    { "lightSize", 0.2, { lo = 0, hi = 1 } } } or {}
for _, p in ipairs(R.LOOK) do Player.Prop("content", nil, "res." .. p[1], p[2], p[3]) end

local function setting(id, name) return (Player.Production.Settings())["res." .. id .. "." .. name] end

-- == Places under the health ==

local GAP = Player.UNDER.gap / Player.REF          -- between a row and the power bar beside it, in units
local SPACE = 40 / Player.REF                      -- the least room a row takes beside the power bar
local CLEAR = Player.UNDER.swingGap / Player.REF   -- between a row and what is over it
local THIN = 0.8                                   -- a row under the power bar, as a share of its height

-- The rows PenUltimate UI places on frame at k px per unit: id -> { x, y, w, h, lean, unit, cfg }, px from the frame's top left.
-- Then the px the rows under the power bar take, the px all of them take past its foot, and the lowest one's foot.
local function plan(frame, st, k)
    local g, spots = Player.Geometry(st, k), {}
    local function snap(u) return math.floor(u * k + 0.5) end
    local P = g.P
    local lean = st["power.cut"] / Player.REF * k / P
    local stacked = st.arrangement == "stack"
    local px, pw = g.x2 or 0, g.PW or g.W
    local inRow = g.power and not g.free
    local strip = inRow and g.y2 + P or g.H
    local castBeside = st.arrangement == "row" and st["cast.on"] ~= false and st["cast.at"] ~= "free"

    -- Each row's ends go on along the power bar's angle, which leans out to the left on the way down.

    local function out(y) return math.floor((y - g.y2) * lean + 0.5) end
    local left = -math.floor((g.y2 - g.H + P) * lean + 0.5)
    local inset = st.arrangement == "under" and snap(Player.UNDER.inset / Player.REF) or 0
    local right = inRow and px + math.floor(P * lean + 0.5) - snap(GAP) or g.W - inset
    local open = not stacked and not castBeside and right - left >= snap(SPACE)
    local side, foot = g.y2, strip
    local unit = Geometry.Px(frame, 1)
    if stacked then foot = g.frameH + math.floor(select(2, Player.Production.Room()) / unit + 0.5) end
    local top = foot
    for _, row in ipairs(DR.Rows()) do
        local place, cfg = setting(row.id, "place"), row.cfg
        if place ~= "above" then
            local beside = place == "beside" and open
            local h = setting(row.id, "match") and math.max(1, beside and P or math.floor(P * THIN + 0.5))
                or math.max(1, math.floor((tonumber(cfg.height) or 8) / unit + 0.5))
            local s = { h = h, lean = lean, unit = unit, cfg = cfg }
            if beside then
                s.y = side
                if row.mine then side = side + h + snap(CLEAR) end
                s.x, s.w = left - out(s.y), right - left
            else
                s.y = foot + snap(CLEAR)
                if row.mine then foot = s.y + h end
                local x0 = place == "frame" and left or px
                s.x = x0 - out(s.y)
                s.w = px + pw - x0
            end
            if cfg.stretch == false then
                local w = math.max(1, math.floor((tonumber(cfg.width) or 200) / unit + 0.5))
                s.x = s.x + (cfg.align == "inner" and s.w - w or cfg.align == "outer" and 0 or math.floor((s.w - w) / 2))
                s.w = w
            end
            spots[row.id] = s
        end
    end
    local bottom = math.max(foot, side - snap(CLEAR))
    return spots, foot - top, math.max(0, bottom - strip), bottom
end

local wrapped, listening = false, false
local seen                                         -- the frame's room and width at the last layout
local hooked = setmetatable({}, { __mode = "k" })

-- PenUltimate UI's Player while it stands in for Daylight UI's, else nil.
local function frameOf()
    local f = Player.StoodIn() == true and Player.Frame()
    return f and f.frame or nil
end

local function room()
    local I = Player.Production
    local head, foot = I.Room()
    return math.max(head, I.RailTop()), foot
end

local spotsNow, underNow, deepNow, bottomNow = {}, 0, 0, 0   -- plan's answers for the layout under way

local function measure()
    local f = Player.Frame()
    local k = f and f.px and f.px.k
    if not (k and frameOf()) then return {}, 0, 0, 0 end
    return plan(f.frame, Player.Production.Settings(), k)
end

local function start() spotsNow, underNow, deepNow, bottomNow = measure() end

local function key(frame)
    local head, foot = room()
    local out = { head, foot, frame:GetWidth(), frame:GetEffectiveScale(), tostring(setting("mana", "full")) }
    local st = Player.Production.Settings()
    for _, p in ipairs(R.LOOK) do
        local v = st["res." .. p[1]]
        out[#out + 1] = type(v) == "table" and table.concat(v, ",") or tostring(v)
    end
    local at = measure()
    for _, kind in ipairs(DR.Kinds()) do
        local s = at[kind.id]
        out[#out + 1] = s and table.concat({ s.x, s.y, s.w, s.h, s.lean }, ",") or "-"
    end
    return table.concat(out, "/")
end

-- What Daylight UI lays a row out with in place of its own settings, for spot s.
local function dressed(s, cfg)
    local u = s.unit
    local own = cfg.ownAngle == true and tonumber(cfg.lean)
    local lean = own and own > 0 and own or s.lean

    -- Two points' angled ends face each other, so their boxes overlap by the angle and the gap between them is the set one.

    local cut = (cfg.slant ~= false and cfg.slantOuter == true) and s.h * u * lean or 0
    return { side = "below", stretch = false, width = s.w * u, height = s.h * u, ownAngle = true, lean = lean,
        gap = (tonumber(cfg.gap) or 0) - cut }
end

local function host(id)
    local frame = frameOf()
    if not frame then return nil end
    seen = key(frame)
    local s = spotsNow[id]
    if s then return frame, 0, 0, dressed(s, s.cfg) end

    -- Daylight UI lets the row overlap what is above the frame by one pixel.

    local head, foot = room()
    return frame, head > 0 and head + Geometry.Px(frame, 1) or 0, foot
end

-- == The look ==

local lines = setmetatable({}, { __mode = "k" })   -- pip -> Render.PipLine

-- The corners of a pip W by H px whose ends lean cut px, by Daylight UI's four switches for them.
local function corners(cfg, W, H, cut)
    local l, r = cfg.slantOuter == true and cut or 0, cfg.slant ~= false and cut or 0
    local lu, ru = cfg.slantUnderOuter == true, cfg.slantUnder == true
    return { { lu and l or 0, 0 }, { W - (ru and r or 0), 0 }, { W - (ru and 0 or r), H }, { lu and 0 or l, H } }
end

-- Daylight UI's own look back on row.
local function undress(row)
    for _, pip in ipairs(row.all) do
        local t = lines[pip]
        if t and t.on then
            t.on = false
            Render.PipLineAway(t)
            DR.Shell(pip, true)
            DR.Cut(pip, t.light, 0)
        end
    end
end

-- A row laid out on PenUltimate UI's frame, in its line. A border the player gave the row in Daylight UI's settings stays in place
-- of the line.
local function dress(row)
    local st, cfg = Player.Production.Settings(), row.cfg
    if not st["res.look"] then return undress(row) end
    local own = type(cfg.shell) == "table" and cfg.shell.own == true
    local look = { light = { color = st["res.light"], alpha = st["res.lightAlpha"], size = st["res.lightSize"] },
        line = not own and { color = st["res.line"], alpha = st["res.lineAlpha"], size = st["res.lineSize"] } or nil }
    local inset = own and tonumber(cfg.shell.borderPx) or 1
    local moves = row.kind.shape == "bar" and cfg.slant ~= false and cfg.slantUnder ~= true
    for _, pip in ipairs(row.pips) do
        local t = lines[pip] or Render.PipLine(pip, pip.bar)
        lines[pip], t.on = t, true
        local px = Geometry.Px(pip, 1)
        local W, H, cut = Geometry.Snap(pip:GetWidth() / px), Geometry.Snap(pip:GetHeight() / px), row.cut or 0
        DR.Shell(pip, own)
        DR.Cut(pip, t.light, moves and cut * (H - 2 * inset) / H or 0)
        Render.PipLinePaint(t, W, H, corners(cfg, W, H, cut / px), look)
    end
end

-- == A row's own fade ==
--
-- Daylight UI fades a row by itself only while it stands on its own. On PenUltimate UI's frame a row with its own fade hangs from
-- a frame beside PenUltimate UI's instead of on it, and that one fades. The row's own opacity stays Daylight UI's and the mana rule's.

local holders = {}                                 -- row id -> { frame, row, since, ends }

local function plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end

-- "Fade when empty" and "Fade when full": the faded opacity while the amount rests at that end, else nil. An amount the
-- client hides waits for its events to go quiet, and the game picks the opacity (paint).
local function cap(h)
    local fade, _, _, own = DR.Fade(h.row.id)
    local empty, full, power = fade.empty == true, fade.full == true, h.row.kind.power
    h.ends = nil
    if not (own and power and (empty or full)) or h.row.test then
        h.since = nil
        return nil
    end
    local alpha = math.min(plain(fade.opacity) and fade.opacity or 1, plain(fade.alpha) and fade.alpha or 0)
    local delay, now = plain(fade.delay) and fade.delay or 0, GetTime()
    local v, max = UnitPower("player", power), UnitPowerMax("player", power)
    if plain(v) and plain(max) then
        if not (empty and v <= 0 or full and max > 0 and v >= max) then
            h.since = nil
            return nil
        end
        h.since = h.since or now
        return now - h.since >= delay and alpha or nil
    end
    h.since = nil
    if now - (h.row.heard or 0) < delay then return nil end
    h.ends = { empty = empty, full = full }
    return alpha
end

local function paint(h, a)
    if h.ends then
        local fade, path = DR.Fade(h.row.id)
        local hi = Daylight.FadeOpacity(path, fade, "UnitFrames")
        local c = a < hi and Player.EndsCurve(a, hi, h.ends.empty, h.ends.full)
        if c then
            local ok, picked = Daylight.Guarded(UnitPowerPercent, "player", h.row.kind.power, false, c)
            if ok and type(picked) ~= "nil" and Daylight.Guarded(h.frame.SetAlpha, h.frame, picked) then return end
        end
    end
    h.frame:SetAlpha(a)
end

local function holderOf(row)
    local h = holders[row.id]
    if h then return h end
    h = { frame = CreateFrame("Frame", nil, UIParent), row = row }
    h.frame:EnableMouse(false)
    holders[row.id] = h
    local _, path = DR.Fade(row.id)
    local list = { row }
    Daylight.RegisterFade({ key = "resource." .. row.id, scope = "UnitFrames", path = path, float = false,
        frames = function() return list end, cap = function() return cap(h) end, paint = function(_, a) paint(h, a) end },
        "UnitFrames.player")
    return h
end

-- Whether row hangs on PenUltimate UI's frame, by itself or by its holder.
local function hosted(row)
    local at, h = row:GetParent(), holders[row.id]
    return at ~= nil and (at == frameOf() or h ~= nil and at == h.frame)
end

local function follow(frame)
    for _, h in pairs(holders) do h.frame:SetShown(frame:IsShown()) end
end

-- Hangs a row with its own fade on its holder, over frame.
local function hang(row)
    local _, _, alone = DR.Fade(row.id)
    if not alone then return end
    local frame, h = frameOf(), holderOf(row)
    h.frame:SetParent(frame:GetParent())
    h.frame:SetScale(frame:GetScale())
    h.frame:SetFrameStrata(frame:GetFrameStrata())
    h.frame:SetFrameLevel(frame:GetFrameLevel())
    h.frame:SetAllPoints(frame)
    h.frame:SetShown(frame:IsShown())
    row:SetParent(h.frame)
end

-- == Riding on the eye art ==

local art = 0                                      -- how far it reaches over the frame's top, in its units
local spots = setmetatable({}, { __mode = "k" })   -- row -> the point it has with no art, for a row over the frame

local function ride()
    local up = math.max(0, art - (room()))
    for row, s in pairs(spots) do
        if hosted(row) then row:SetPoint(s[1], s[2], s[3], s[4], s[5] + up) end
    end
end

-- The room the extra mana bar, the topmost row, takes above the frame: now, and in the layout under way.
local manaRoom, manaTakes = 0, 0

-- A row PenUltimate UI places: at its spot, moved by the player's own left / right and up / down.
local function stand(row, s)
    local frame, cfg = frameOf(), row.cfg
    local x = s.x * s.unit
    local spare = s.w * s.unit - row:GetWidth()
    if cfg.align == "inner" then x = x + spare elseif cfg.align ~= "outer" then x = x + Geometry.Px(frame, math.floor(spare / s.unit / 2)) end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", x + (tonumber(cfg.x) or 0), -s.y * s.unit + (tonumber(cfg.y) or 0))
end

local function raise(row, takes)
    hang(row)
    dress(row)
    if not takes then
        spots[row] = nil
        Player.HoldLevel(row, Combo.LevelOn(Player.Production))
        return stand(row, spotsNow[row.id])
    end
    if row.id == "mana" then manaTakes = takes end
    Player.HoldLevel(row, Combo.LevelOn(Player.Production))
    local s = { row:GetPoint(1) }
    spots[row] = s[1]:find("^BOTTOM") and s or nil
    ride()
end

-- == The extra mana bar ==

local MANA = 0                                     -- Enum.PowerType.Mana
local FULL_BY = 0.95                               -- in a fight, the share of mana the bar has all its opacity at
local curves = {}

local function secret(v) return issecretvalue and issecretvalue(v) == true end

-- Opacity by the share of mana: a with some used, 0 when full. The client reads it, so a hidden amount works too.
local function curve(a)
    if not curves[a] and C_CurveUtil then
        local c = C_CurveUtil.CreateCurve()
        c:SetType(Enum.LuaCurveType.Linear)
        c:AddPoint(0, a)
        c:AddPoint(FULL_BY, a)
        c:AddPoint(1, 0)
        curves[a] = c
    end
    return curves[a]
end

-- The aura rows come down into the bar's room while it is out of sight. In a fight its amount can be hidden, so the
-- room stays.
local manaRow, used                                -- used: false at full mana, nil while the client hides it
local ROOM = {}                                    -- the room's light (Passage.Light)

local function roomy() return used ~= false or InCombatLockdown() end
local function settle() Passage.Light(ROOM, roomy(), function() Player.Production.LiftAgain() end) end

-- Daylight UI has just given the row its own opacity, which is lower while you are dead.
local function drawn(row)
    if row.id ~= "mana" or row.test then return end
    if setting("mana", "full") then
        manaRow, used = row, true
        return Passage.Forget(row)
    end
    manaRow, used = row, nil
    if not hosted(row) then return Passage.Forget(row) end
    local own = row:GetAlpha()
    local c = curve(own)
    if not c then return end
    local ok, a = Daylight.Guarded(UnitPowerPercent, "player", MANA, false, c)
    if not ok or type(a) == "nil" then return end
    if secret(a) then
        Passage.Forget(row)
        return row:SetAlpha(a)
    end
    used = a > 0
    Passage.Light(row, used, function(r, share) r:SetAlpha(share * own) end)
    row:SetAlpha(Passage.Lit(row) * own)
    settle()
end

-- The aura rows take the resources' room, and give it back.
local lastUp, lastDown = 0, 0
local shifted = "0/0"                              -- the room under the strip the frame was last laid out with
local function laid()
    manaRoom, manaTakes = manaTakes, 0
    local foot = frameOf() and select(2, Player.Production.Room()) or 0
    local f = Player.Frame()
    if deepNow > 0 then DR.down = math.max(0, Geometry.Px(f.frame, bottomNow - f.px.frameH) - foot) end
    local now = underNow .. "/" .. deepNow
    if now ~= shifted then
        shifted = now
        Player.Production.Layout()
    end
    if DR.up == lastUp and DR.down == lastDown then return end
    lastUp, lastDown = DR.up, DR.down
    Player.Production.AuraRoom()
end

local function moved()
    local frame = frameOf()
    if frame and seen and seen ~= key(frame) then
        seen = nil
        DR.Relayout()
    end
end

local guest = {
    room = function(head, foot)
        if not frameOf() then return 0, 0 end
        local top, bottom = room()
        return DR.up > 0 and DR.up + math.max(0, top - head) or 0, DR.down > 0 and DR.down + math.max(0, bottom - foot) or 0
    end,
    moved = moved,
    lift = function(h)
        art = h
        ride()
        if manaRoom <= 0 then return DR.up end
        if manaRow and used == nil and not InCombatLockdown() then drawn(manaRow) end
        settle()
        return DR.up - manaRoom * (1 - Passage.Lit(ROOM))
    end,
    full = function() return frameOf() and DR.up or 0 end,
    kids = function() return {} end,
}

function R.Apply()
    if not DR.Available() then return end
    if not listening then

        -- The frame is built a moment after it stands in.

        listening = Daylight.OnStandIn(function() C_Timer.After(0, R.Apply) end)
    end
    if not wrapped then
        if not frameOf() then return end
        wrapped = DR.Wrap(start, host, raise, laid, drawn, undress)
        if not wrapped then return end
        Player.Production.rowRoom = function() return frameOf() and { under = underNow, deep = deepNow } or nil end
    end
    local frame = frameOf()
    Player.Production.SetGuest(frame and guest or nil, "resources")
    if frame and not hooked[frame] then
        hooked[frame] = true
        frame:HookScript("OnSizeChanged", moved)
        frame:HookScript("OnShow", follow)
        frame:HookScript("OnHide", follow)
    end
    DR.Relayout()
end
