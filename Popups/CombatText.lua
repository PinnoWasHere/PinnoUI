-- The combat text: your hits over your target's nameplate, and what you take and are healed scrolling around your character, in one of three
-- looks (Study 090).
--
-- The game reports each hit on a unit it shows (UNIT_COMBAT). It says what happened and whether it was critical. The amount is hidden from
-- addons, so it goes whole to the game's own number formatting and to the text, and nothing here measures a line that holds one. Tags and
-- bursts hang on the text's own edges instead.
--
-- The report does not say who hit. So in a group or an instance the game's own numbers, which are only yours, show on enemies in place of
-- these (hand).
--
-- A view draws lines on any frame, so the settings' preview is the same code (WorkspaceCombatTextPreview.lua). Its one timer runs only while
-- a line is up. Lines and their parts are used again.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Layout, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Layout, ns.Passage
local DC, S, ART = Daylight.CombatText, Style.COMBAT_TEXT, Media.COMIC.slam
local M, SLAM, ARC = S.move, S.slam, S.arc

local Text = {}
ns.CombatText = Text

local DEFAULTS = Style.CombatTextDefaults()

-- A combattext setting, plain, or its default.
local function get(key) return Style.BannerPlain(ns.Get("combattext." .. key), DEFAULTS[key]) end
Text.Get = get

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local function span(t, from, to) return math.max(0, math.min(1, (t - from) / (to - from))) end
local function out(q) return 1 - (1 - q) * (1 - q) end

-- How much faster than drawn a line comes and goes, by Daylight UI's speed.
local function pace() return M.normal / Passage.Seconds() end

-- == How a line looks ==

local function color(key) return get(key .. "Color") end

local function face(line, kind, px, c)
    local look = S.drawn[line.look]
    Render.Font(line.text, S.face, px, { outline = (kind == "plain" or line.crit and look.heavy) and "" or look.outline })
    Render.TextColor(line.text, c)
end

-- Hangs region r on the line's text, past px wide of each side and high px tall.
local function hang(line, r, past, high)
    local u = line.unit
    r:ClearAllPoints()
    r:SetPoint("LEFT", line.text, "LEFT", -past * u, 0)
    r:SetPoint("RIGHT", line.text, "RIGHT", past * u, 0)
    r:SetHeight(high * u)
    r:Show()
end

-- A picture of line's, made once.
local function picture(line, key, sub, file)
    local t = line.art[key]
    if not t then
        t = Render.Solid(line.frame, "ARTWORK", sub)
        t:SetTexture(file)
        line.art[key] = t
    end
    return t
end

local LOOKS = {}
local INKS = { hit = "Hit", heal = "Heal", hurt = "Hurt", miss = "Miss" }

local function letters(line)
    local c = color(line.crit and line.kind == "hit" and "Crit" or INKS[line.kind])
    face(line, "outlined", line.z, c)
end

LOOKS.ink = letters

-- A leaning paper tag behind the letters.
function LOOKS.tags(line)
    local kind, d, k = line.kind, S.drawn.tags, line.k
    local add = line.crit and d.critTag or d.tag
    local high = Geometry.Even(line.z + add[2] * k)
    local lean = high * S.lines.lean
    local paper = kind == "heal" and "Heal" or kind == "hurt" and "HurtTag" or kind == "miss" and "MissTag" or line.crit and "Crit" or "HitTag"
    face(line, "plain", line.z, color(kind == "hurt" and "HurtText" or kind == "miss" and "MissText" or "Ink"))
    local card = line.card
    if not card then
        card = Render.Placard(line.frame, "ARTWORK", 0)
        line.card = card
    end
    local past = add[1] * k + lean / 2
    hang(line, card.box, past, high)

    -- Its corners hang on the box's near sides, so any width far over the lean lays them right.

    Render.PlacardPaint(card, 8 * high, high, lean, lean, { color = color(paper), alpha = 1 }, S.lines)
end

-- A critical hit bursts, a miss stands in a bubble and the rest are letters.
function LOOKS.bursts(line)
    local d = S.drawn.bursts
    if line.kind == "miss" then
        local b, k = d.bubble, line.k
        face(line, "plain", line.z, color("Ink"))
        local ink, fill = picture(line, "bubbleInk", 0, Media.DISC[64]), picture(line, "bubble", 1, Media.DISC[64])
        hang(line, ink, (b[1] + b.ink) * k, 2 * (b[2] + b.ink) * k)
        hang(line, fill, b[1] * k, 2 * b[2] * k)
        Render.Paint(ink, color("Ink"))
        Render.Paint(fill, color("Heart"))
        return
    end
    if not line.crit then return letters(line) end
    face(line, "plain", line.z, color("Ink"))
    local star = Media.COMIC.star
    local edge, fill, heart = picture(line, "starInk", 0, star.fill), picture(line, "star", 1, star.fill), picture(line, "heart", 2, star.fill)
    hang(line, edge, (d.star[1] + d.star.ink * star.wide) * line.z, 2 * (d.star[2] + d.star.ink * star.high) * line.z)
    hang(line, fill, d.star[1] * line.z, 2 * d.star[2] * line.z)
    hang(line, heart, d.heart[1] * line.z, 2 * d.heart[2] * line.z)
    Render.Paint(edge, color("Ink"))
    Render.Paint(fill, color(line.kind == "heal" and "Heal" or line.kind == "hurt" and "HurtTag" or "Crit"))
    Render.Paint(heart, color("Heart"))
end

-- == The burst a critical hit knocks out as it lands ==

-- Its three drawings, back to front: { cell, the color of a hit's, a heal's and a hit on you }. Ink is the tags' own line color.
local BURST = { { ART.ink }, { ART.fill, "CritBurst", "Heal", "HurtTag" }, { ART.heart, "CritHeart", "Heart", "Heart" } }

local function unburst(line)
    if not line.bursting then return end
    line.bursting = false
    line.view.bursts = line.view.bursts - 1
    for _, t in ipairs(line.bits) do t:Hide() end
end

-- Draws it t s after the line came, t by the drawing's pace.
local function burst(line, t)
    t = t - SLAM.lands
    if t < 0 then return end
    local g, away = out(span(t, 0, SLAM.opens)), span(t, SLAM.goes[1], SLAM.goes[2])
    if away >= 1 then return unburst(line) end
    local d = S.drawn[line.look].burst
    local r = 2 * (line.wide * d[1] + line.z * d[2]) * (SLAM.from + (1 - SLAM.from) * g + SLAM.swell * away) * line.unit
    for i, b in ipairs(BURST) do
        local tx = line.bits[i]
        if not tx then
            tx = Render.Unsnapped(Render.Solid(line.frame, "BACKGROUND", i))
            tx:SetTexture(ART.file)
            local col, row = (b[1] - 1) % ART.cols, math.floor((b[1] - 1) / ART.cols)
            tx:SetTexCoord(col / ART.cols, (col + 1) / ART.cols, row / ART.rows, (row + 1) / ART.rows)
            tx:SetPoint("CENTER", line.frame)
            line.bits[i] = tx
        end
        local key = b[line.kind == "heal" and 3 or line.kind == "hurt" and 4 or 2]
        tx:SetSize(2 * r * ART.wide, 2 * r * ART.high)
        Render.Paint(tx, key and color(key) or S.lines.inkColor, 1 - away)
        tx:Show()
    end
end

-- == The heavy line round a critical hit's letters ==
--
-- The client's own outlines are 1 or 2 px at any size. So copies of the text stand in a ring under it. They take its words as it does, hidden
-- ones too, so Burst.Letters, which reads them, is no use here.

local COPIES = 8

local function heavy(line, form, ...)
    local share = line.crit and S.drawn[line.look].heavy
    if not share then return end
    local far = share * line.z * line.unit
    for i = 1, COPIES do
        local t = line.copies[i]
        if not t then
            t = Render.Text(line.frame, nil, nil, "ARTWORK")
            t:SetWordWrap(false)
            line.copies[i] = t
        end
        Render.Font(t, S.face, line.z, { outline = "" })
        Render.TextColor(t, S.lines.inkColor)
        t:SetFormattedText(form, ...)
        local a = i * 2 * math.pi / COPIES
        t:ClearAllPoints()
        t:SetPoint("CENTER", line.text, "CENTER", math.cos(a) * far, math.sin(a) * far)
    end
end

-- == A view ==

local View = {}
View.__index = View

local LEVELS = 40                   -- the frame levels lines take in turn, so a newer one stands over the older, and a critical one over both

-- Slams line down: it drops in huge, hits, goes flat, springs back and settles. The client's own animation does it.
local function land(line)
    local g = line.pop
    if not g then
        g = line.frame:CreateAnimationGroup()
        for i, st in ipairs(SLAM.steps) do
            local a = g:CreateAnimation("Scale")
            a:SetOrder(i)
            a:SetScaleFrom(st[1], st[1])
            a:SetScaleTo(st[2], st[2])
            a:SetSmoothing(st[4])
            g[i] = a
        end
        line.pop = g
    end
    for i, st in ipairs(SLAM.steps) do g[i]:SetDuration(st[3] / pace()) end
    g:Play()
end

-- How far line shakes right and up t s after it came.
local function shaken(line, t)
    local x, y, lasts, speed = unpack(SLAM.shake)
    t = t - SLAM.lands
    if t <= 0 or t >= lasts then return 0, 0 end
    local a = math.sin(t * speed) * (1 - t / lasts) * line.k
    return x * a, y * a
end

local function rest(view, line)
    unburst(line)
    if line.pop then line.pop:Stop() end
    line.frame:Hide()
    line.text:SetText("")

    -- A line that still hung on a nameplate could not be measured for its next text.

    line.frame:ClearAllPoints()
    line.text:ClearAllPoints()
    Render.PlacardAway(line.card)
    for _, t in pairs(line.art) do t:Hide() end
    for _, t in ipairs(line.copies) do t:SetText("") end
    view.free[#view.free + 1] = line
end

local function newLine(view)
    local line = { view = view, frame = CreateFrame("Frame", nil, view.host), art = {}, bits = {}, copies = {} }
    line.frame:EnableMouse(false)
    line.text = Render.Text(line.frame)
    line.text:SetWordWrap(false)
    return line
end

-- How far right of its stream's middle, and how far over it, a line stands that has come y px up, k times as large as drawn. A stream on
-- one side of the character bows out around it, half its way under its middle and half over.
local function path(s, y, k)
    local side = s.side
    if not side then return y * s.lean, y end
    return side * ARC.bow * k * math.sin(math.pi * math.min(1, y / (ARC.high * k))), y - ARC.high * k / 2
end

-- Places and fades every line of stream s, newest at its foot. Drops those whose time is over.
local function lay(view, s)
    local moves, u = Passage.Moves(), nil
    local speed = moves and pace() or 1
    local foot, list = 0, s.lines           -- the least height the next older line has under it
    for i = #list, 1, -1 do
        local line = list[i]
        u = u or Geometry.Px(line.frame, 1)
        local t = line.t
        local a, come, rise = 1, 1, 0
        if moves then
            local later = list[i + M.most]
            come = out(span(t * speed, 0, M.push))
            local on = math.max(0, t - line.holds)
            rise = (s.side and ARC.high * on / (line.lasts - line.holds) or M.rise * out(span(on, 0, M.risen)) + M.climb * on) * line.k
            a = math.min(1, span(t * speed, 0, line.crit and SLAM.come or M.come), (line.lasts - t) * speed / M.fade)
            if later then a = math.min(a, 1 - later.t * speed / M.fade) end
        elseif list[i + M.most] then
            a = 0
        end
        if t >= line.lasts or a <= 0 and t > 0 then
            table.remove(list, i)
            rest(view, line)
        else
            local y = math.max(line.y, line.room / 2 + math.max(foot, rise))      -- one under it that goes first leaves it where it is
            local x, over = path(s, y, line.k)
            line.y, foot = y, y + line.room * (come - 0.5)
            if moves and line.crit then
                local dx, dy = shaken(line, t * speed)
                x, over = x + dx, over + dy
            end
            line.frame:SetPoint("CENTER", s.frame, "CENTER", x * u, over * u)
            line.frame:SetAlpha(math.max(0, a) * view.alpha)
            if line.bursting then burst(line, t * speed) end
        end
    end
end

local function step(view, dt)
    local any = false
    for i = #view.streams, 1, -1 do
        local s = view.streams[i]
        for _, line in ipairs(s.lines) do line.t = line.t + dt end
        lay(view, s)
        if #s.lines > 0 then
            any = true
        elseif s.once then
            table.remove(view.streams, i)
            s.once(s)
        end
    end
    return any
end

-- A view on frame host. bursts: the critical hits whose burst is up now.
function Text.New(host)
    local view = setmetatable({ host = host, streams = {}, free = {}, bursts = 0, said = 0, alpha = 1 }, View)
    view.clock = CreateFrame("Frame", nil, host)
    view.clock:Hide()
    view.clock:SetScript("OnUpdate", function(clock, dt)
        local ok, any = Daylight.Run(step, view, dt)
        if not (ok and any) then clock:Hide() end
    end)
    return view
end

-- A stream of lines that rise at the middle of frame, as Style.COMBAT_TEXT.streams.<id> says. scale: what its frame is scaled by.
-- once(s) runs as its last line goes, and the view forgets it then.
function View:Stream(id, frame, scale, once)
    local d = S.streams[id]
    local s = { id = id, frame = frame, lines = {}, lean = d.lean, side = d.side, scale = scale, once = once }
    self.streams[#self.streams + 1] = s
    return s
end

-- A px of the study on this screen at the player's size.
local function share() return Geometry.ScreenPx(1000) / 1000 * get("size") end
Text.Share = share

-- Writes a line at the foot of stream s. kind: "hit", "heal", "hurt" or "miss". crit: whether it was critical. The rest goes to the text as
-- SetFormattedText takes it, hidden amounts too. word: the whole text when it is not hidden, for its width.
function View:Say(s, kind, crit, word, form, ...)
    local line = table.remove(self.free) or newLine(self)
    local f = line.frame
    line.kind, line.crit, line.look, line.t, line.y = kind, crit == true, self.look or get("look"), 0, 0
    line.k = share() * (s.scale and s.scale() or 1)
    line.unit = Geometry.Px(f, 1)
    f:SetSize(line.unit, line.unit)
    self.said = (self.said + 1) % LEVELS
    f:SetFrameLevel(self.host:GetFrameLevel() + 1 + self.said + (line.crit and LEVELS or 0))
    local d = S.drawn[line.look]
    local at = line.crit and d.crit or kind == "miss" and d.miss or d.hit
    line.z, line.room = Geometry.Even(at[1] * line.k), at[2] * line.k
    line.holds = line.crit and Passage.Moves() and SLAM.holds or 0
    line.lasts = get("time") * (line.crit and M.late or 1) + line.holds
    self.alpha = get("alpha")
    LOOKS[line.look](line)
    line.text:SetFormattedText(form, ...)
    heavy(line, form, ...)
    line.wide = S.fits * line.z
    if word then
        local w = line.text:GetStringWidth()
        if not secret(w) then line.wide = w / line.unit end
    end
    line.text:ClearAllPoints()
    line.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    s.lines[#s.lines + 1] = line
    f:ClearAllPoints()
    f:Show()
    if Passage.Moves() and line.crit then
        land(line)
        if self.bursts < M.bursts then
            line.bursting, self.bursts = true, self.bursts + 1
        end
    end
    lay(self, s)
    if not self.still then self.clock:Show() end
    return line
end

-- Takes every line of stream s away at once: what it hung on is gone, or its settings changed.
function View:Clear(s)
    for i = #s.lines, 1, -1 do rest(self, table.remove(s.lines, i)) end
end

-- Has every line of stream s fade out from now.
function View:Leave(s)
    local out = M.fade / pace()
    for _, line in ipairs(s.lines) do line.lasts = math.min(line.lasts, line.t + out) end
end

-- Stands stream s still with its lines ages s old, oldest first (the settings' preview).
function View:Pose(s, ages)
    for i, line in ipairs(s.lines) do
        line.t = ages[i]
        if line.pop then line.pop:Stop() end
    end
    lay(self, s)
end

-- == What a report says ==

local AVOIDED = { MISS = true, DODGE = true, PARRY = true, BLOCK = true, RESIST = true, IMMUNE = true, EVADE = true, ABSORB = true, DEFLECT = true,
    REFLECT = true }
local PARTLY = { ABSORB = true, BLOCK = true, RESIST = true }

-- The game's word for what kept a hit off.
local function word(action)
    local w = _G["COMBAT_TEXT_" .. action] or _G[action]
    return type(w) == "string" and w ~= "" and w or action:sub(1, 1) .. action:sub(2):lower()
end

-- An amount as the game writes it, hidden where it came hidden.
local function written(amount)
    if get("numbers") == "short" then return AbbreviateNumbers(amount) end
    return BreakUpLargeNumbers(amount)
end

-- Writes one report into stream s, whose hits are kind ("hit" or "hurt").
local function report(view, s, kind, action, flag, amount)
    if secret(action) or type(action) ~= "string" then return end
    local how = not secret(flag) and flag or ""
    if AVOIDED[action] then
        if get("misses") then view:Say(s, "miss", false, true, "%s", word(action)) end
        return
    end
    local heal = action == "HEAL"
    if not heal and action ~= "WOUND" or type(amount) == "nil" then return end
    if not secret(amount) and amount == 0 then
        if not heal and get("misses") then view:Say(s, "miss", false, true, "%s", word(PARTLY[how] and how or "MISS")) end
        return
    end

    -- A hit partly kept off may be a hidden 0, so it says what kept it off too.

    local shown = not secret(amount)
    if not heal and PARTLY[how] and not shown then return view:Say(s, kind, false, false, "%s %s", written(amount), word(how)) end
    local form = heal and "+%s" or kind == "hurt" and "-%s" or "%s"
    view:Say(s, heal and "heal" or kind, how == "CRITICAL", shown, form, written(amount))
end

-- == The live text ==

local view, watcher
local yours = {}                    -- "hit", "hurt" and "heal" -> their stream around the character
local plates, spare = {}, {}        -- nameplate -> its stream; the frames of streams that ended
local waits = {}                    -- what another addon shows in its place: foe, hurt and heal
local handed = false                -- whether the game's own numbers stand on enemies now

function Text.View() return view end
function Text.Yours(id) return yours[id] end

-- Whether the game's numbers have the enemies.
function Text.Handed() return handed end

-- What waits for Glowey's Essentials now: { foe, hurt, heal }.
function Text.Waits() return waits end

local function plateOf(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if type(plate) ~= "table" or plate:IsForbidden() then return nil end
    return plate
end

local function ended(s)
    if plates[s.plate] == s then plates[s.plate] = nil end
    spare[#spare + 1] = s.frame
end

-- The stream over plate.
local function over(plate)
    local s = plates[plate]
    if s then return s end
    local f = table.remove(spare) or CreateFrame("Frame", nil, view.host)
    local px = Geometry.Px(f, 1)
    f:SetSize(px, px)
    f:ClearAllPoints()
    f:SetPoint("BOTTOM", plate, "CENTER", 0, get("over") * Geometry.ScreenPx(1000) / 1000 * px)
    s = view:Stream("foe", f, nil, ended)
    s.plate, plates[plate] = plate, s
    return s
end

-- The game takes the plate and gives it to the next enemy, and nothing hung on a plate can be measured. So its last numbers fade out now.
local function gone(unit)
    local plate = not secret(unit) and plateOf(unit)
    local s = plate and plates[plate]
    if not s then return end
    plates[plate] = nil
    view:Leave(s)
end

local function heard(unit, action, flag, amount)
    if secret(unit) or type(unit) ~= "string" then return end
    if unit == "player" then
        local id = not secret(action) and action == "HEAL" and "heal" or "hurt"
        if get(id) and not waits[id] then report(view, yours[id], "hurt", action, flag, amount) end
        return
    end
    local where = get("foes")
    if handed or waits.foe or where == "off" then return end
    if secret(action) or action == "HEAL" then return end

    -- A hit on the target comes for its nameplate, and once more as the target. The second one counts only while it has no nameplate, and
    -- then stands over the character.

    local plate = plateOf(unit)
    if unit == "target" then
        if plate then return end
    elseif unit:sub(1, 9) ~= "nameplate" or not plate or where ~= "all" and plateOf("target") ~= plate then
        return
    end
    local can = UnitCanAttack("player", unit)
    if not secret(can) and not can then return end
    report(view, plate and where ~= "around" and over(plate) or yours.hit, "hit", action, flag, amount)
end

-- The game's numbers show on enemies in a group or an instance, and stay out of sight while these do. Its switches change out of a fight only,
-- so these go on until then.
--
-- Glowey's Essentials sets the same switches while its Nameplate Damage is on, and puts back what it found as that goes off. So they are left
-- to it meanwhile, and PinnoUI's turn comes a frame after its own.
local hand
local function settle()
    if InCombatLockdown() then return hand() end
    if DC.Essentials() then
        handed = false
        return
    end
    local want
    if ns.ModuleOn("combattext") and get("foes") ~= "off" then want = (IsInGroup() or IsInInstance()) and "1" or "0" end
    DC.Numbers(want)
    handed = want == "1"
end

function hand()
    Daylight.AfterCombat(function() C_Timer.After(0, function() Daylight.Run(settle) end) end, "combattext")
end

local EVENTS = { "UNIT_COMBAT", "NAME_PLATE_UNIT_REMOVED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }

local function onEvent(_, event, ...)
    if event == "UNIT_COMBAT" then
        heard(...)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        gone(...)
    elseif event == "PLAYER_LOGOUT" then
        DC.Numbers(nil)
    else
        hand()
    end
end

local function build()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetAllPoints(UIParent)
    host:EnableMouse(false)
    view = Text.New(host)
    for id, label in pairs({ hit = "PinnoUI your hits", hurt = "PinnoUI damage you take", heal = "PinnoUI healing on you" }) do
        local key, f = "combattext." .. id, CreateFrame("Frame", nil, host)
        local px, k = Geometry.Px(f, 1), Geometry.ScreenPx(1000) / 1000
        f:SetSize(S.box[1] * k * px, S.box[2] * k * px)
        local home = S.streams[id].home
        f:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
        Layout.Mover(f, key, label, home)
        yours[id] = view:Stream(id, f, function() return Layout.MoverScale(key) end)
    end
    watcher = CreateFrame("Frame")
    watcher:SetScript("OnEvent", onEvent)
end

function Text.Apply()
    local on = ns.ModuleOn("combattext")
    if on and not view then build() end
    if not view then return end
    local theirs = on and DC.Essentials()
    waits = { foe = theirs and true, hurt = theirs and theirs.hurt, heal = theirs and theirs.heal }
    for _, e in ipairs(EVENTS) do
        if on then watcher:RegisterEvent(e) else watcher:UnregisterEvent(e) end
    end
    for _, id in ipairs({ "hurt", "heal" }) do Layout.Active("combattext." .. id, on and get(id)) end
    Layout.Active("combattext.hit", on and get("foes") == "around")
    DC.Hold(on)
    hand()
    if not on then
        for _, s in ipairs(view.streams) do view:Clear(s) end
    end
end

-- == Trying it out ==

-- Made-up reports, every kind of line, in the order they come over EVERY s: { at, stream, action, amount, critical }.
local SHOW = { { 0, "foe", "WOUND", 412 }, { 0.15, "hurt", "WOUND", 298 }, { 0.5, "heal", "HEAL", 240 }, { 0.7, "foe", "WOUND", 13860, true },
    { 1, "hurt", "DODGE" }, { 1.2, "foe", "PARRY" }, { 1.4, "heal", "HEAL", 19180, true }, { 1.6, "hurt", "WOUND", 11200, true },
    { 1.8, "foe", "WOUND", 388 } }
Text.SHOW, Text.EVERY = SHOW, 2.2

-- The stream the player's settings send e to, one of those: "foe" over a nameplate, "hit", "hurt" or "heal" around the character. Nil when
-- they leave it out.
function Text.Where(e)
    local id = e[2]
    if id ~= "foe" then return get(id) == true and id or nil end
    local where = get("foes")
    return where == "around" and "hit" or where ~= "off" and "foe" or nil
end

-- Writes e into stream s as its report would be. Nothing for a miss while those are off.
function View:Play(s, e) report(self, s, e[2] == "foe" and "hit" or "hurt", e[3], e[5] and "CRITICAL" or "", e[4] or 0) end

-- Plays them where the live text stands, with the text off too.
function Text.Try()
    if not view then
        build()
        Text.Apply()
    end
    for _, e in ipairs(SHOW) do
        C_Timer.After(e[1], function()
            local id = Text.Where(e)
            if not id then return end
            local plate = id == "foe" and plateOf("target")
            view:Play(yours[id] or plate and over(plate) or yours.hit, e)
        end)
    end
end

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PinnoUI" and type(path) == "string" and (path == "enabled" or path:find("^combattext%.")) then Text.Apply() end
end)
DC.OnEssentials(function() Text.Apply() end)
ns.me.On("Login", Text.Apply)
