-- What the experience bar tells the player beyond its fill (docs/tasks/xp-feedback.yaml, D28): "+N" and a
-- flash on a gain, a light across the bar on a level up, the turn to a faction that gained reputation, and
-- the tooltip. The triggers, times and switches are Daylight UI's (DaylightUI_InfoPanel/XPGain.lua,
-- XPBar.lua); the pieces are the bar's own rectangles in its own colors (XPBar.Colors).
--
-- An fx draws on one face (XPBar.NewFace): the live bar's, or a Settings Preview's. It never touches the
-- bar's values, which stay the motion's (xp.md 4.6). Its driver is an OnUpdate on a frame shown only while
-- something moves.

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Geometry, Daylight, XPBar, Construct = ns.Layout, ns.Render, ns.Geometry, ns.Daylight, ns.XPBar, ns.Construct

local FX = {}
FX.__index = FX
ns.XPFeedback = FX

-- Seconds: the "+N"'s climb, the light over a reputation gain, and how long the bar stays turned.
FX.RISE, FX.REP_SWEEP, FX.REP_HOLD = 1.2, 0.6, 4
-- The "+N" starts LIFTOFF off the bar and climbs CLIMB, in Daylight UI's units.
FX.LIFTOFF, FX.CLIMB = 2, 10
-- The shares of its way the light takes to come in and to go.
FX.EDGE_IN, FX.EDGE_OUT = 0.15, 0.25

local max, min = math.max, math.min

local function clock() return GetTime() end

-- How far a run started at `at` and dur long is: 0 to 1. One held for a preview (FX:Pose) stands at hold.
local function along(at, dur, hold) return hold or dur > 0 and max(0, min((clock() - at) / dur, 1)) or 1 end

local function easeOut(p) return 1 - (1 - p) ^ 2 end

local function floats(b) return { b[1] / 255, b[2] / 255, b[3] / 255 } end

-- The switch "XP gain effects", Daylight UI's own, and its motion.
function FX.On()
    return Daylight.MotionOn() and Daylight.Setting("InfoPanel", "xpGain") ~= false
end

-- host: { store(), colors(), motion() (nil while there is none), up (true: "+N" always climbs) }.
function FX.New(face, host)
    local self = setmetatable({ face = face, host = host, turned = 0 }, FX)
    local level = face.view.layer:GetFrameLevel()

    -- The bar's effects lie over its fill and tags, the faction it turns to over those, and that one's
    -- light and the "+N" over everything. A face's texts in zones stand one level over its layer
    -- (Render.TextZones).

    local function over(n)
        local f = CreateFrame("Frame", nil, face.frame)
        f:SetAllPoints(face.frame)
        f:SetFrameLevel(level + n)
        f:EnableMouse(false)
        f:Hide()
        return f
    end
    self.under, self.rep, self.top = over(2), over(3), over(6)
    self.views = { under = Render.NewView(self.under, { id = "xpfx", on = self.under }),
        top = Render.NewView(self.top, { id = "xpfx", on = self.top }) }
    self.driver = over(0)
    self.driver:SetScript("OnUpdate", function() self:Step() end)
    return self
end

-- == What starts one ==

function FX:Drive() self.driver:Show() end

-- The bar took read d after read was. Another faction, or a switch between experience and reputation, is
-- no gain.
function FX:Gained(was, d)
    if not was or not FX.On() or (was.rep == true) ~= (d.rep == true) or (d.rep and was.label ~= d.label) then return end
    if not d.rep and d.level > was.level then

        -- The light ends as the old level's fill lands, just before the bar wraps.

        local m, dur = self.host.motion(), Daylight.Speed("SLOW")
        local wait = m and m.pending and max(0, Construct.XP_MOTION.phase1 * m.pending.ms / 1000 - dur) or 0
        self.flash = nil
        self:Sweep("under", dur, wait)
    elseif d.max == was.max and d.value > was.value then
        self.flash = { from = was.value / d.max, to = min(1, d.value / d.max) }
        self:Rise(d.value - was.value)
    end
end

-- A gain while the "+N" still shows is added on, and the climb starts again.
function FX:Rise(gain)
    if not self.text then
        self.text = Render.Text(self.top, nil, ns.Style.PANEL.text)
        self.text:SetJustifyH("CENTER")
    end
    self.rise = { total = (self.rise and self.rise.total or 0) + gain, at = clock() }
    self:DressText()
    self:Drive()
end

function FX:DressText()
    local st = self.host.store()
    Render.Font(self.text, st.font, max(4, Layout.Px(st.gainSize * Layout.PxPerUnit(), self.face.scale)), { outline = "OUTLINE" })
    self.text:SetText("+" .. BreakUpLargeNumbers(self.rise.total))
end

-- Shows the three pieces a gain from share `from` to share `to` of the bar draws, standing still at their full
-- strength, so a Settings Preview shows each setting as it changes.
function FX:Pose(from, to, gain)
    if self.repRead or self.driver:IsShown() then return end
    self.flash = { from = from, to = to, hold = 0 }
    self.sweep = { where = "under", at = 0, dur = 1, hold = FX.EDGE_IN }
    self.rise = nil
    self:Rise(gain)
    self.rise.hold = 0
    self:Step()
    self.driver:Hide()
end

function FX:Sweep(where, dur, wait)
    self.sweep = { where = where, at = clock() + (wait or 0), dur = dur }
    self:Drive()
end

-- == The turn to a faction ==

-- Turns the face to reputation read d, or back with nil. With motion it fades.
function FX:Turn(d)
    if d then
        self.repRead = d
        if not self.repFace then self.repFace = XPBar.NewFace(self.rep) end
        self:DressRep()
    elseif not self.repRead then return end
    local to = d and 1 or 0
    if not Daylight.MotionOn() then
        self.turn = nil
        return self:Turned(to)
    end
    self.turn = { from = self.turned, to = to, at = clock(), dur = Daylight.Speed(d and "NORMAL" or "SLOW") }
    self:Drive()
end

-- The two faces cross: the bar's own goes as the faction's comes, so a clear background shows one of them.
function FX:Turned(a)
    self.turned = a
    self.rep:SetShown(a > 0)
    self.rep:SetAlpha(a)
    self.face.view.layer:SetAlpha(1 - a)
    self.face.soft.under:SetAlpha(1 - a)
    if a == 0 and not (self.turn and self.turn.to > 0) then self.repRead = nil end
end

-- A gain with the faction: the face turns to it, with a light, and back after a while.
function FX:Show(d)
    self:Turn(d)
    if Daylight.MotionOn() then self:Sweep("top", FX.REP_SWEEP) end
    self.till = clock() + FX.REP_HOLD
    C_Timer.After(FX.REP_HOLD, function() self:Unturn() end)
end

-- Turns back once no newer gain holds the turn and the pointer is off the bar.
function FX:Unturn()
    if self.hover or clock() < (self.till or 0) - 0.05 then return end
    self:Turn(nil)
end

function FX:DressRep()
    local st, d, r = self.host.store(), self.repRead, self.repFace
    r.w, r.h, r.dock, r.sample = self.face.w, self.face.h, self.face.dock, self.face.sample
    XPBar.LayFace(r, st, self.face.scale)
    local c = XPBar.Colors(d, st)
    self.repSweep = c.sweep
    XPBar.DrawFace(r, { e = d.value, r = 0, q = 0, max = d.max, level = d.level, known = false, rep = true }, d, st, c,
        XPBar.Palette(c, st))
end

-- == Drawing ==

-- The light fades to nothing behind its leading edge.
local TRAIL = { "HORIZONTAL", 1, 1, 0, 1 }

local function item(key, x, y, w, h, alpha, grad)
    return { key = key, host = "xpfx", x = x, y = y, w = w, h = h, alpha = alpha, tint = { a = key }, grad = grad }
end

function FX:PaintFlash(list, st)
    local f = self.flash
    if not f then return end

    -- While the bar still fills the old level, the piece is not on it yet.

    local m = self.host.motion()
    if m and m.pending then return end
    f.at = f.at or clock()
    local p = along(f.at, Daylight.Speed("SLOW"), f.hold)
    if p >= 1 then
        self.flash = nil
        return
    end
    local W, H = self.face.w, self.face.h
    local x = math.floor(W * f.from + 0.5)
    local h = max(1, math.floor(H * st.flashSize + 0.5))
    list[#list + 1] = item("flash", x, math.floor((H - h) / 2), max(1, math.floor(W * f.to + 0.5) - x), h, st.flashAlpha * (1 - easeOut(p)))
end

function FX:PaintSweep(lists, st)
    local s = self.sweep
    if not s or clock() < s.at then return end
    local p = along(s.at, s.dur, s.hold)
    if p >= 1 then
        self.sweep = nil
        return
    end
    local W, list = self.face.w, lists[s.where]
    local w = max(1, math.floor(W * st.sweepSize + 0.5))
    local edge = p < FX.EDGE_IN and p / FX.EDGE_IN or min(1, (1 - p) / FX.EDGE_OUT)
    list[#list + 1] = item("sweep", math.floor((W - w) * easeOut(p) + 0.5), 0, w, self.face.h, st.sweepAlpha * edge,
        TRAIL)
end

-- Up off the bar, or down from one in the screen's top half, where up would leave the screen.
function FX:PaintRise(st, c)
    local r, fs = self.rise, self.text
    if not r then return end
    local p = along(r.at, FX.RISE, r.hold)
    if p >= 1 then
        self.rise = nil
        fs:Hide()
        return
    end
    local f = self.face.frame
    local _, _, top = Geometry.ScreenRect(f)
    local _, _, high = Geometry.ScreenRect(UIParent)
    local dir = not self.host.up and top and high and top > high / 2 and -1 or 1
    local off = (dir == 1 and self.face.over or 0) + Layout.Px((FX.LIFTOFF + FX.CLIMB * easeOut(p)) * Layout.PxPerUnit(), self.face.scale)
    fs:ClearAllPoints()
    fs:SetPoint(dir == 1 and "BOTTOM" or "TOP", f, dir == 1 and "TOP" or "BOTTOM", 0, dir * Geometry.Px(f, off))
    Render.TextColor(fs, floats(c.gain))
    fs:SetAlpha(st.gainAlpha * (1 - p * p))
    fs:Show()
end

-- Draws list on the frame of that name, leaning with a bar in the comic look.
function FX:Draw(name, list)
    local comic = self.face.comic and self.face.comic.on
    if comic then
        ns.XPComic.Lights(self[name], list, self.face)
    else
        ns.XPComic.LightsAway(self[name])
    end
    Render.Execute(self.views[name], comic and { mode = "owner", colors = {} } or list, self.face.origin)
end

function FX:Step()
    local st, c, t = self.host.store(), self.host.colors(), self.turn
    if t then
        local p = along(t.at, t.dur)
        if p >= 1 then self.turn = nil end
        self:Turned(t.from + (t.to - t.from) * easeOut(p))
    end
    local lists = { under = { mode = "owner", colors = { flash = floats(c.flash), sweep = floats(c.sweep) } },
        top = { mode = "owner", colors = { sweep = floats(self.repSweep or c.sweep) } } }
    self:PaintFlash(lists.under, st)
    self:PaintSweep(lists, st)
    self:PaintRise(st, c)
    for name, list in pairs(lists) do self:Draw(name, list) end
    self.under:SetShown(#lists.under > 0)
    self.top:SetShown(#lists.top > 0 or self.rise ~= nil)
    if not (self.turn or self.flash or self.sweep or self.rise) then self.driver:Hide() end
end

-- Motion turned off: what moves ends where it was going.
function FX:Still()
    self.flash, self.sweep = nil, nil
    if self.rise then
        self.rise = nil
        self.text:Hide()
    end
    local t = self.turn
    if t then
        self.turn = nil
        self:Turned(t.to)
    end
    self.under:Hide()
    self.top:Hide()
    self.driver:Hide()
end

-- The bar went away or has nothing to show: nothing is left to draw or to compare a gain with.
function FX:Drop()
    self:Still()
    self:Turned(0)
    self.hover, self.till, self.seen = nil, nil, nil
end

-- A setting or the bar's size changed.
function FX:Restyle()
    if self.repRead then self:DressRep() end
    if self.rise then self:DressText() end
end

-- == The live bar ==

-- Daylight UI's separate reputation bar shows the watched faction and its gains itself.
local function turns(bar)
    return bar.last ~= nil and not bar.last.rep and Daylight.Setting("InfoPanel", "rep.enabled") ~= true
end

-- The watched faction may have changed. heard: UPDATE_FACTION said so; otherwise it is only remembered.
function FX.Faction(bar, heard)
    local fx, d = bar.fx, XPBar.ReadRep(bar.last and bar.last.level)
    local was = fx.seen
    fx.seen = d
    if not (heard and was and d and was.label == d.label and turns(bar)) then return end
    if d.reaction > was.reaction or (d.reaction == was.reaction and d.value > was.value) then fx:Show(d) end
end

-- The tooltip's lines for read d, with the faction rep below the cap: { { "title" | "line" | "gap", left, right,
-- color }, ... }, as Daylight UI's bar words them. Rested and finished quests wear the bar's colors c.
function FX.TipLines(d, rep, c)
    local T, big = Daylight.Text, BreakUpLargeNumbers
    local function amount(r) return ("%s / %s  (%d%%)"):format(big(r.value), big(r.max), math.floor(r.value / r.max * 100)) end
    local out = { { "title", d.rep and d.label or T("Experience") }, { "line", T("This level"), amount(d) } }
    if d.banked > 0 then
        out[#out + 1] = { "line", T("%d quests to turn in"):format(d.quests or 0), big(d.banked), floats(c.banked) }
    end
    if d.rested > 0 then out[#out + 1] = { "line", T("Rested"), big(d.rested), floats(c.rested) } end
    if rep then
        out[#out + 1] = { "gap" }
        out[#out + 1] = { "title", rep.label, nil, rep.color }
        out[#out + 1] = { "line", T("Standing"), amount(rep) }
    end
    return out
end

-- The pointer on the bar shows the tooltip and, below the cap, the watched faction. Clicks pass through.
function FX.Hover(bar)
    local f = bar.frame
    f:SetScript("OnEnter", function()
        local d = bar.last and XPBar.Read()
        if not d then return end
        local rep = turns(bar) and XPBar.ReadRep(d.level) or nil
        bar.fx.hover = true
        if rep then bar.fx:Turn(rep) end
        Daylight.XPTip.Show(f, FX.TipLines(d, rep, bar.colors))
    end)
    f:SetScript("OnLeave", function()
        Daylight.XPTip.Hide(f)
        bar.fx.hover = nil
        bar.fx:Unturn()
    end)

    -- Set after the scripts, which turn clicks on.

    f:SetMouseMotionEnabled(true)
    f:SetMouseClickEnabled(false)
end
