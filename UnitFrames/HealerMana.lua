-- Healer Mana (docs/tasks, owner approval 2026-12-29): a small stack of up to HM.MAX rows, one
-- per healer in the group, standing in for Daylight UI's own healer mana list while its switch is
-- on (Daylight.Take "healermana"). Each row is a single mana bar built from PenUltimate UI's own small-row
-- look (Look/Panel.lua's row list, the same reusable "name left, value right, leaning end" shape
-- TargetTarget's Secondary "B" recipe draws), with a low-mana overlay that fades in by a curve.
--
-- Rows keep the group's order. Other players' mana is secret in combat: it is read only through
-- UnitPower/UnitPowerMax/UnitPowerPercent (with curves for anything drawn from it, never a
-- subtraction, percentage or comparison written here) and handed straight to bar values, text and
-- a curve-driven alpha. A role or identity value that could be secret is discarded to nil first
-- (plain()) so the comparison after it is never on a secret value.
--
-- Daylight UI lists no stand-in for its healer mana, so Daylight.Take holds its switch through the public Override
-- API, as it does the PvP frames'. Daylight UI has the list on in retail and off in Forever. The page is
-- Settings/WorkspaceHealerMana.lua.

local _, ns = ...
if not ns.ready then return end

local Daylight, Layout, Render, Style, Panel, Media, Geometry =
    ns.Daylight, ns.Layout, ns.Render, ns.Style, ns.Panel, ns.Media, ns.Geometry

local HM = {}
ns.HealerMana = HM

HM.KEY = "healermana"
HM.MAX = 8                 -- the most healers listed, as Daylight UI's own HM.MAX
HM.EASE = 0.04              -- mana above the low mark over which the overlay fades in

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function plain(v) if secret(v) then return nil end return v end

local MANA = (rawget(_G, "Enum") and Enum.PowerType and Enum.PowerType.Mana) or 0

-- == Settings ==
--
-- healerMana.enabled (Options.lua DEFAULTS) is the switch. The rest is in instances.healermana (Layout.Store): each
-- key but the fade's follows its default until the player sets it.

HM.DEFAULTS = {
    width = 190, height = 18, spacing = 6, growUp = false, showIn = "both", onlyCombat = false,
    barColor = "class", barCustom = Style.COMIC.resources.MANA[1], barAlpha = 1,
    trackColor = Style.PANEL.track, trackAlpha = 0.8, low = 30, lowColor = Style.HARM, lowAlpha = 1,
    font = Media.NAME, textSize = 13, textColor = "auto", textCustom = Style.PANEL.text, textAlpha = 1,
    fade = { mode = "never", opacity = 1, alpha = 0, mouseover = true, target = false, targetEnemy = false, delay = 4.5 },
}
HM.FOLLOW = { keys = {}, filled = {}, since = {} }
for k in pairs(HM.DEFAULTS) do if k ~= "fade" then table.insert(HM.FOLLOW.keys, k) end end

local function fill(s) return Layout.Fill(s, HM.DEFAULTS, HM.FOLLOW) end
local draft = Layout.Drafts(fill)

-- The settings to draw with, which saves nothing. Then the saved table alone, or nil, and the table an edit goes into,
-- made when none is saved.
function HM.Settings() return draft(HM.KEY) end
function HM.Saved() return Layout.Peek(HM.KEY) end
function HM.Edit()
    local s = Layout.Store(HM.KEY)
    return s and fill(s)
end

-- == Colors ==
--
-- Style.Letters(ground) is the shared letters-on-a-color rule (docs/reference/components.md):
-- ink, or white where ink cannot be read on that ground. Both the name and the percent take it
-- for whichever ground they sit on, instead of a choice of their own.
--
-- A low mana share leaves the fill short, so the name and percent slide onto the dark empty
-- track for part of their width. Both split at the fill edge the way Party's and Raid's
-- "classdark" text does (Player.lua's I.TextInk, Style.DarkInk/Style.ClassTextColor): the class
-- color's own letters over the fill, the track's letters past it.

-- Text on ground c: the player's color, or the shared rule's.
local function inkOn(st, c) return st.textColor == "custom" and st.textCustom or Style.Letters(c) end

-- Sample rows for /dui test's checkbox and the Settings Preview, drawn at the live settings and
-- place, as Daylight UI's own healer mana list shows three while nobody heals (its HM.SAMPLES:
-- a name, a class and a mana share per row). Plain sample data, not Daylight UI's code or art.
HM.SAMPLES = {
    { name = "Lift", class = "PRIEST", mana = 0.82 },
    { name = "Rock", class = "DRUID", mana = 0.41 },
    { name = "Peet", class = "SHAMAN", mana = 0.12 },
}

-- == Curves ==
--
-- A client curve's answer on a secret mana value is handed straight to a setter, never read or
-- compared here (Player.lua's own curve idiom, ~3025-3071). scaleTo100 turns UnitPowerPercent's
-- 0..1 share into 0..100 for the "%.0f%%" text, in place of Daylight UI's own CurveConstants
-- (an unindexed global this session's wow-api check could not confirm for retail).

local curves = {}

local function linear(c)
    local E = rawget(_G, "Enum")
    if E and E.LuaCurveType and c.SetType then Daylight.Guarded(c.SetType, c, E.LuaCurveType.Linear) end
end

local function scaleTo100()
    if curves.scale ~= nil then return curves.scale or nil end
    curves.scale = false
    local CU = rawget(_G, "C_CurveUtil")
    if not (CU and CU.CreateCurve) then return nil end
    local ok, c = Daylight.Guarded(CU.CreateCurve)
    if not ok or not c then return nil end
    linear(c)
    c:AddPoint(0, 0)
    c:AddPoint(1, 100)
    curves.scale = c
    return c
end

-- A curve from under at and below the low mark low (0..1) to over by low + HM.EASE.
local function step(low, under, over)
    local CU = rawget(_G, "C_CurveUtil")
    if not (CU and CU.CreateCurve) then return nil end
    local ok, c = Daylight.Guarded(CU.CreateCurve)
    if not ok or not c then return nil end
    linear(c)
    local past = math.min(1, low + HM.EASE)
    c:AddPoint(0, under)
    c:AddPoint(low, under)
    c:AddPoint(past, over)
    if past < 1 then c:AddPoint(1, over) end
    return c
end

-- The opacity curves for low mark low: the overlay's, a at its most, and that of the class color's own end under
-- it. Rebuilt only when either changes.
local function lowCurves(low, a)
    if curves.low ~= low or curves.most ~= a then
        curves.low, curves.most, curves.overlay, curves.under = low, a, step(low, a, 0), step(low, 0, 1)
    end
    return curves.overlay, curves.under
end

local function lowMark(st) return math.max(0, math.min(100, tonumber(st.low) or HM.DEFAULTS.low)) / 100 end

-- == Rows (Look/Panel.lua's row list: a fixed pool, reused by index, never rebuilt) ==

local live              -- the list on the screen: { host, list }. The page's preview has one of its own
local units = {}
local fighting = false

-- Row i's low-mana overlay bar, a child of Panel.Row's own bar (so Panel.HideRowsFrom's fade
-- and Panel.PlaceRow's reposition, both r.bar's alone, carry it along for free).
local function overlayOf(r)
    if r.low then return r.low end
    r.low = Render.Bar(r.bar, "Flat")
    r.low:SetAllPoints(r.bar)
    r.low:SetFrameLevel(r.bar:GetFrameLevel() + 1)
    return r.low
end

local function word(r, text)
    r.bar:SetAlpha(0.35)
    r.low:SetAlpha(0)
    Render.BarEndFade(r.bar, 1)
    r.name:SetText("")
    r.value:SetText(text)
end

-- Paints row r of list l's bars and texts for unit u (a sample row when sample is given instead).
--
-- Panel.SetRow draws r.bar's fill, edge, leaning end and text colors, reading the player's own "Slanted bar ends" and
-- "Bar dots opacity" globals. The overlay (r.low) is this list's own layer, so it repeats only the leaning end here.
local function paint(l, r, u, sample, st)
    overlayOf(r)
    if not sample then
        if plain(UnitIsConnected(u)) == false then return word(r, PLAYER_OFFLINE or "Offline") end
        if plain(UnitIsDeadOrGhost(u)) == true then return word(r, DEAD or "Dead") end
    end
    local E = Style.COMIC.barEnd
    local class
    if sample then class = sample.class else class = select(2, UnitClass(u)) end
    local color = st.barColor == "custom" and st.barCustom or Style.ClassColor(class)
    local fillInk, trackInk = inkOn(st, color), inkOn(st, st.trackColor)

    -- A sample's mana is a plain number, so its low mark is checked here. A unit's can be secret, and goes to curves.

    local low = sample and sample.mana <= lowMark(st)
    if low and st.textColor ~= "custom" then fillInk = Style.COMIC.ink end
    local name, cur, max
    if sample then
        name, cur, max = sample.name, sample.mana, 1
    else
        name = Daylight.UnitName(u, "raid")
        if type(name) == "nil" then name = UnitName(u) end
        cur, max = UnitPower(u, MANA), UnitPowerMax(u, MANA)
    end
    Panel.SetRow(l, r.i, cur, max, name, sample and ("%.0f%%"):format(sample.mana * 100) or "", color, nil, fillInk, fillInk)
    Render.TextSplit(r.name, r.bar, trackInk, Panel.RowTextAlpha(l))
    Render.TextSplit(r.value, r.bar, trackInk, Panel.RowTextAlpha(l))
    r.low:SetMinMaxValues(0, max)
    r.low:SetValue(cur)
    Render.BarColors(r.low, st.lowColor, st.lowColor, 0)
    local over, under = low and st.lowAlpha or 0, low and 0 or 1
    if not sample then

        -- Secret in a fight, so each goes straight to its setter: the text's own format, and SetAlpha.

        local pct = UnitPowerPercent and UnitPowerPercent(u, MANA, false, scaleTo100())
        if type(pct) ~= "nil" then r.value:SetFormattedText("%.0f%%", pct) end
        r.bar:SetAlpha(1)
        local overlay, below = lowCurves(lowMark(st), st.lowAlpha)
        if UnitPowerPercent and overlay and below then
            over, under = UnitPowerPercent(u, MANA, false, overlay), UnitPowerPercent(u, MANA, false, below)
        end
    end
    r.low:SetAlpha(over)

    -- Render.BarEnd compares its opacity, so it gets a plain one. The overlay's fade is SetAlpha's.

    Render.BarEndFade(r.bar, under)
    Render.BarEnd(r.low, ns.Links.Global("panel.barEnd") and r.tall or nil, st.lowColor, sample and not low and 0 or 1, E.lean,
        ns.Links.Global("panel.barDots"), { color = Style.COMIC.ink, alpha = 1, size = E.line })
end

local EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_NAME_UPDATE" }

-- Watches unit on row i's bar (a real frame, so it can register unit events), none for nil. A
-- change repaints only this row, at the settings live when it fires.
local function watch(r, unit)
    if not r.watcher then
        r.watcher = true
        r.bar:SetScript("OnEvent", function() paint(live.list, r, r.unit, r.sample, HM.Settings()) end)
    end
    if r.watching == unit then return end
    r.watching = unit
    r.bar:UnregisterAllEvents()
    if not unit then return end
    for _, e in ipairs(EVENTS) do r.bar:RegisterUnitEvent(e, unit) end
end

-- == Who ==

local function healer(u)
    local there, role, me = UnitExists(u), UnitGroupRolesAssigned(u), UnitIsUnit(u, "player")
    if secret(there) or not there or secret(role) or role ~= "HEALER" then return false end
    return secret(me) or not me
end

-- The healers' unit tokens in the group's order, none while Healer Mana is not drawing or the
-- settings keep this group's size away. Never sorted or filtered by mana.
function HM.Healers(st)
    wipe(units)
    if st.onlyCombat and not fighting then return units end
    local raid = IsInRaid()
    if not raid and not IsInGroup() then return units end
    if st.showIn == "party" and raid or st.showIn == "raid" and not raid then return units end
    for i = 1, raid and 40 or 4 do
        local u = (raid and "raid" or "party") .. i
        if healer(u) then units[#units + 1] = u end
        if #units == HM.MAX then break end
    end
    return units
end

-- Whether the sample rows show now: unlocked, or /dui test with Healer mana's own box ticked
-- (Daylight.Previewing, the same reader TargetTarget's samples use).
local function sampling() return Daylight.Previewing(HM.KEY) end

-- == Drawing ==

HM.ROOM = 3             -- the rows the list's own box holds: it keeps its size and place as healers come and go

-- Draws list d ({ host, list }) for who, unit tokens or sample rows. More rows than the box holds run on past it.
local function draw(d, who, samples, st)
    local host, l, s = d.host, d.list, Layout.Scale(d.host)
    local w, h, gap = math.max(1, Layout.Px(st.width, s)), math.max(1, Layout.Px(st.height, s)), Layout.Px(st.spacing, s)
    local n = math.max(1, #who)
    local tall, room = n * h + (n - 1) * gap, HM.ROOM * h + (HM.ROOM - 1) * gap
    host:SetSize(Geometry.Px(host, w), Geometry.Px(host, room))
    local up = st.growUp == true
    Panel.PlaceList(l, 0, up and room - tall or 0, w, tall, { rowHeight = h, rowGap = gap, textSize = Layout.Px(st.textSize, s),
        font = st.font, numberFont = st.font, overallInk = true, textAlpha = st.textAlpha, barAlpha = st.barAlpha,
        trackColor = st.trackColor, trackAlpha = st.trackAlpha })
    for i, x in ipairs(who) do
        local r = Panel.RowAt(l, i, up and (n - i) * (h + gap) or nil)
        r.i, r.unit, r.sample = i, not samples and x or nil, samples and x or nil
        if d == live then watch(r, r.unit) end
        paint(l, r, r.unit, r.sample, st)
    end
    for i = #who + 1, #l.rows do if d == live then watch(l.rows[i], nil) end end
    Panel.HideRowsFrom(l, #who)
end

-- A list on parent for the page's preview, and its three samples drawn with the settings as they are.
function HM.NewSample(parent)
    local host = CreateFrame("Frame", nil, parent)
    host:SetPoint("TOPLEFT", parent, "TOPLEFT")
    return { host = host, list = Panel.List(host, { material = "Flat" }) }
end
function HM.DrawSample(d) Geometry.KeepUnits({}, draw, d, HM.SAMPLES, true, HM.Settings()) end

-- Draws the list for who heals now, in roster order.
function HM.Update()
    if not (live and Daylight.Holds(HM.KEY)) then return end
    local st = HM.Settings()
    local samples = sampling()
    draw(live, samples and HM.SAMPLES or HM.Healers(st), samples, st)
end

function HM.Rows() return live and live.list.rows or {} end

function HM.Set(key, value)
    local s = HM.Edit()
    if not s then return false end
    s[key] = value
    HM.Update()
end

-- == Position ==
--
-- PenUltimate UI's own mover. Until the player moves it, the list stands where Daylight UI's does: its saved spot, else the
-- one it starts at, 24 in from the screen's left and 170 under its middle.

HM.DAYLIGHT_MOVER = "unitframes.healermana"
HM.HOME = { left = 24, y = -170 }

local function home()
    local x, y = Daylight.Mover.Saved(HM.DAYLIGHT_MOVER)
    if not x then x, y = Daylight.Mover.Default(HM.DAYLIGHT_MOVER) end
    if x then return { x = x, y = y } end
    return { x = -UIParent:GetWidth() / 2 + HM.HOME.left + HM.DEFAULTS.width / 2, y = HM.HOME.y }
end

-- == Lifecycle ==

local watching

local function build()
    local host = CreateFrame("Frame", "PenUltimateUIHealerMana", UIParent)
    local at = home()
    host:SetPoint("CENTER", UIParent, "CENTER", at.x, at.y)
    host:SetSize(HM.DEFAULTS.width, HM.ROOM * HM.DEFAULTS.height)
    live = { host = host, list = Panel.List(host, { material = "Flat", rowFade = true }) }
    Layout.Mover(host, HM.KEY, "PenUltimate UI healer mana", home)

    -- The fade is the rows' frame's, so it never meets the box's own coming and going.

    Daylight.RegisterFade({ key = HM.KEY, scope = "PenUltimateUI", path = "instances." .. HM.KEY .. ".fade", float = false,
        frames = function() return Daylight.Holds(HM.KEY) and host:IsShown() and { live.list.frame } or {} end }, "UnitFrames.healermana")
end

local function stop()
    if not live then return end
    Panel.HideRowsFrom(live.list, 0)
    for _, r in ipairs(live.list.rows) do watch(r, nil) end
    Layout.Unwatch(watching)
    watching = nil
    Layout.Active(HM.KEY, false)
    ns.Passage.Frame(live.host, false)
end

-- The list's box and mover with the list off, so the page can place it.
function HM.Prepare()
    if live then return end
    build()
    Layout.Active(HM.KEY, false)
end

-- Shows PenUltimate UI's rows while the stand-in is held; off gives Daylight UI's list back at once. No
-- row shows when Daylight UI's healer mana was off, not taken, or the player took it back.
function HM.Apply()
    if not ns.IsOn("enabled") or not ns.IsOn("healerMana.enabled") then
        Daylight.Give(HM.KEY)
        return stop()
    end
    if not Daylight.Take(HM.KEY, stop) then return stop() end
    if not live then build() end
    if not HM.Edit() then return stop() end
    Layout.Active(HM.KEY, true)
    watching = watching or Layout.Watch(HM.KEY, HM.Update)
    ns.Passage.Frame(live.host, true)
    HM.Update()
end

function HM.StoodIn() return Daylight.Holds(HM.KEY) end

-- A filling raid sends GROUP_ROSTER_UPDATE by the dozen: once a frame is enough.
local waiting = false
local function later()
    if waiting then return end
    waiting = true
    C_Timer.After(0, function() waiting = false; HM.Apply() end)
end

local trigger = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED" }) do
    trigger:RegisterEvent(e)
end
trigger:RegisterEvent("PLAYER_REGEN_DISABLED")
trigger:RegisterEvent("PLAYER_REGEN_ENABLED")
trigger:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        fighting = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        fighting = false
    end
    later()
end)

if ns.me and ns.me.On then
    ns.me.On("SettingChanged", function(scope, path)
        if scope == "UnitFrames" and path == "healerMana.enabled" then later() end
    end)
    ns.me.On("TestModeChanged", function() HM.Update() end)
end

Daylight.RegisterTestPart(HM.KEY, "Healer mana", function() return HM.StoodIn() end)
