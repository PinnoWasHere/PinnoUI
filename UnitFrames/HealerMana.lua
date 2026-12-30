-- Healer Mana (docs/tasks, owner approval 2026-12-29): a small stack of up to HM.MAX rows, one
-- per healer in the group, standing in for Daylight UI's own healer mana list while its switch is
-- on (Daylight.Take "healermana"). Each row is a single mana bar built from PinnoUI's own small-row
-- look (Look/Panel.lua's row list, the same reusable "name left, value right, leaning end" shape
-- TargetTarget's Secondary "B" recipe draws), with a low-mana overlay that fades in by a curve.
--
-- Rows keep the group's order. Other players' mana is secret in combat: it is read only through
-- UnitPower/UnitPowerMax/UnitPowerPercent (with curves for anything drawn from it, never a
-- subtraction, percentage or comparison written here) and handed straight to bar values, text and
-- a curve-driven alpha. A role or identity value that could be secret is discarded to nil first
-- (plain()) so the comparison after it is never on a secret value.
--
-- Daylight UI 3.4 lists Healer Mana nowhere in its STAND_INS table, the same way its PvP frames
-- are not listed (API.lua ~3296-3312; confirmed by reading it this session). Daylight.Take holds
-- its switch through the public Override API instead (Daylight.lua's "arena" fallback, now shared
-- with "healermana"). Healer Mana's own default is DUI.ForGame(false, true): off on Forever, on on
-- retail, so this skin is scoped to retail, matching PINNOUI_GAME here.

local _, ns = ...
if not ns.ready then return end

local Daylight, Layout, Render, Style, Panel, Media = ns.Daylight, ns.Layout, ns.Render, ns.Style, ns.Panel, ns.Media

local HM = {}
ns.HealerMana = HM

HM.KEY = "healermana"
HM.MAX = 8                 -- the most healers listed, as Daylight UI's own HM.MAX
HM.EASE = 0.04              -- mana above the low mark over which the overlay fades in

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function plain(v) if secret(v) then return nil end return v end

local MANA = (rawget(_G, "Enum") and Enum.PowerType and Enum.PowerType.Mana) or 0

-- == Settings (PinnoUI's own, parallel to targettarget/focustarget) ==
--
-- healerMana.enabled (Options.lua DEFAULTS) is the opt-in switch, read through ns.IsOn, the same
-- way every other piece's "<key>.enabled" is. The geometry and thresholds below live in
-- instances.healermana (Layout.Store), the same store targettarget, focustarget and raid10 use.

HM.DEFAULTS = {
    width = 190, height = 18, spacing = 6, textSize = 13, low = 30,
    growUp = false, showIn = "both", onlyCombat = false,
}

-- The live settings table, its defaults filled in once (Layout.Fill). nil while the profile is
-- not readable. No key here follows another yet, so Layout.Fill takes no follow table.
function HM.Settings()
    local s = Layout.Store("healermana")
    if not s then return nil end
    return Layout.Fill(s, HM.DEFAULTS)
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

local LOW_COLOR = Style.HARM
local FONT = Media and Media.DISPLAY or nil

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

-- The opacity curves for low mark low: the overlay's, and that of the class color's own end under
-- it. Rebuilt only when low changes.
local function lowCurves(low)
    if curves.low ~= low then
        curves.low, curves.overlay, curves.under = low, step(low, 1, 0), step(low, 0, 1)
    end
    return curves.overlay, curves.under
end

local function lowMark(st) return math.max(0, math.min(100, tonumber(st.low) or 30)) / 100 end

-- == Rows (Look/Panel.lua's row list: a fixed pool, reused by index, never rebuilt) ==

local holder, list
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

-- Paints row i's bars and texts for unit u (a sample row when sample is given instead).
--
-- Panel.SetRow already draws r.bar's fill, edge, leaning end and text colors, reading the
-- player's own "Slanted bar ends" and "Bar dots opacity" globals (Panel.lua's row look). The
-- overlay (r.low) is this component's own layer, outside Panel.SetRow's reach, so it repeats
-- only the leaning end here, at the same two globals, instead of a fixed look of its own.
local function paint(r, u, sample, st)
    overlayOf(r)
    local E = Style.COMIC.barEnd
    local slant = ns.Links.Global("panel.barEnd") and r.tall or nil
    local dots = ns.Links.Global("panel.barDots")
    local ink = { color = Style.COMIC.ink, alpha = 1, size = E.line }
    if sample then
        local class = sample.class
        local low = sample.mana <= lowMark(st)
        -- The sample's own mana is a plain Lua number, so this low check is safe here; the real
        -- unit branch below has no such check, since its mana can be secret in combat.
        local fillInk = low and Style.COMIC.ink or Style.Letters(Style.ClassColor(class))
        local trackInk = Style.Letters(Style.PANEL.track)
        Panel.SetRow(list, r.i, sample.mana, 1, sample.name, ("%.0f%%"):format(sample.mana * 100),
            Style.ClassColor(class), nil, fillInk, fillInk)
        Render.TextSplit(r.name, r.bar, trackInk, Panel.RowTextAlpha(list))
        Render.TextSplit(r.value, r.bar, trackInk, Panel.RowTextAlpha(list))
        r.low:SetMinMaxValues(0, 1)
        r.low:SetValue(sample.mana)
        r.low:SetAlpha(low and 1 or 0)
        Render.BarEndFade(r.bar, low and 0 or 1)
        Render.BarColors(r.low, LOW_COLOR, LOW_COLOR, 0)
        Render.BarEnd(r.low, slant, LOW_COLOR, low and 1 or 0, E.lean, dots, ink)
        return
    end
    if plain(UnitIsConnected(u)) == false then return word(r, PLAYER_OFFLINE or "Offline") end
    if plain(UnitIsDeadOrGhost(u)) == true then return word(r, DEAD or "Dead") end
    local class = select(2, UnitClass(u))
    local name = Daylight.UnitName(u, "raid")
    if type(name) == "nil" then name = UnitName(u) end
    local cur, max = UnitPower(u, MANA), UnitPowerMax(u, MANA)
    -- A fight can make this secret: handed straight to the text's own setter, never to Lua's
    -- plain string.format, which cannot take a secret value.
    local pct = UnitPowerPercent and UnitPowerPercent(u, MANA, false, scaleTo100())
    local fillInk, trackInk = Style.Letters(Style.ClassColor(class)), Style.Letters(Style.PANEL.track)
    Panel.SetRow(list, r.i, cur, max, name, "", Style.ClassColor(class), nil, fillInk, fillInk)
    Render.TextSplit(r.name, r.bar, trackInk, Panel.RowTextAlpha(list))
    Render.TextSplit(r.value, r.bar, trackInk, Panel.RowTextAlpha(list))
    if type(pct) ~= "nil" then r.value:SetFormattedText("%.0f%%", pct) end
    r.bar:SetAlpha(1)
    r.low:SetMinMaxValues(0, max)
    r.low:SetValue(cur)
    Render.BarColors(r.low, LOW_COLOR, LOW_COLOR, 0)
    -- The curve's alpha goes straight to SetAlpha, which is safe with a secret value.
    -- Render.BarEnd itself compares its alpha to 0, so it always gets the same plain 1 the fill
    -- bar's own call does; the fade is SetAlpha's job. The name and percent already read on the
    -- class color through the split above, and Style.Letters reads just as well on this overlay's
    -- red, so the overlay's own alpha never has to touch their color.
    local overlay, under = lowCurves(lowMark(st))
    if UnitPowerPercent and overlay and under then
        r.low:SetAlpha(UnitPowerPercent(u, MANA, false, overlay))
        Render.BarEndFade(r.bar, UnitPowerPercent(u, MANA, false, under))
    else
        r.low:SetAlpha(0)
        Render.BarEndFade(r.bar, 1)
    end
    Render.BarEnd(r.low, slant, LOW_COLOR, 1, E.lean, dots, ink)
end

local EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_NAME_UPDATE" }

-- Watches unit on row i's bar (a real frame, so it can register unit events), none for nil. A
-- change repaints only this row, at the settings live when it fires.
local function watch(r, unit)
    if not r.watcher then
        r.watcher = true
        r.bar:SetScript("OnEvent", function() paint(r, r.unit, r.sample, HM.Settings() or HM.DEFAULTS) end)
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

-- Lays every row out for who heals now, in roster order.
function HM.Update()
    if not (holder and list and Daylight.Holds(HM.KEY)) then return end
    local st = HM.Settings()
    if not st then return end
    local samples = sampling() and HM.SAMPLES or nil
    local units2 = samples or HM.Healers(st)
    local h, gap = tonumber(st.height) or 18, tonumber(st.spacing) or 0
    Panel.PlaceList(list, 0, 0, holder:GetWidth(), math.max(1, #units2) * h + math.max(0, #units2 - 1) * gap,
        { rowHeight = h, rowGap = gap, textSize = st.textSize })
    for i = 1, math.max(#units2, #list.rows) do
        local who = units2[i]
        if who then
            local r = Panel.Row(list, i)
            r.i = i
            local unit, sample = not samples and who or nil, samples and who or nil
            r.unit, r.sample = unit, sample
            watch(r, unit)
            paint(r, unit, sample, st)
        end
    end
    Panel.HideRowsFrom(list, #units2)
    holder:SetHeight(math.max(1, #units2) * h + math.max(0, #units2 - 1) * gap)
end

function HM.Rows() return list and list.rows or {} end

-- == Position ==
--
-- PinnoUI's own mover "healermana" (instances.healermana.x/y), first set from Daylight UI's own
-- captured "unitframes.healermana" spot (Preset.lua), the same inherit-once read TargetTarget and
-- the player frame use (Player.lua ~1636-1637). This does not yet reach PinnoUI's unlock-mode
-- drag handles (Player.New-specific plumbing this pass did not trace); it only places the frame
-- at the position its settings hold, which the player can move by editing instances.healermana.x/y
-- today, and by an unlock-mode handle once that follow-up lands.
HM.DAYLIGHT_MOVER = "unitframes.healermana"

local function home(st)
    if type(st.x) == "number" and type(st.y) == "number" then return st.x, st.y end
    local x, y = Daylight.Mover.Saved(HM.DAYLIGHT_MOVER)
    if not x then x, y = Daylight.Mover.Default(HM.DAYLIGHT_MOVER) end
    return x or 0, y or 0
end

local function place()
    local st = HM.Settings()
    if not (holder and st) then return end
    local x, y = home(st)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "CENTER", x, y)
    holder:SetWidth(tonumber(st.width) or 190)
end

-- == Lifecycle ==

local function build()
    holder = CreateFrame("Frame", "PinnoUIHealerMana", UIParent)
    holder:SetSize(190, 90)
    list = Panel.List(holder, { rowHeight = (HM.Settings() or HM.DEFAULTS).height, rowGap = (HM.Settings() or HM.DEFAULTS).spacing,
        textSize = (HM.Settings() or HM.DEFAULTS).textSize, font = FONT, numberFont = FONT, material = "Flat", rowFade = true })
    HM.holder, HM.list = holder, list
end

local function stop()
    if not holder then return end
    if list then Panel.HideRowsFrom(list, 0) end
    for _, r in ipairs(list and list.rows or {}) do watch(r, nil) end
    ns.Passage.Frame(holder, false)
end

-- Shows PinnoUI's rows while the stand-in is held; off gives Daylight UI's list back at once. No
-- row shows when Daylight UI's healer mana was off, not taken, or the player took it back.
function HM.Apply()
    if not ns.IsOn("enabled") or not ns.IsOn("healerMana.enabled") then
        Daylight.Give(HM.KEY)
        return stop()
    end
    if not Daylight.Take(HM.KEY, stop) then return stop() end
    if not holder then build() end
    ns.Passage.Frame(holder, true)
    place()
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
