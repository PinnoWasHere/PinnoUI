local stub = require("stub")
local R = require("reach")
require("former_look").Use()

-- Daylight UI's unit frames that PenUltimate UI has none of its own for wear the shared window look (PenUltimateUI/Windows/Shells.lua;
-- docs/tasks/lane-final-carriers.yaml), on Daylight UI's real frames in a fake game.

local LONE = { "DaylightUIFrame_focustarget", "DaylightUIFrame_arena1", "DaylightUIFrame_arena2" }

local function units()
    stub.units.focus = { name = "Gnasher", class = "WARRIOR", enemy = true, reaction = 2, health = 50, maxHealth = 100 }
    stub.units.focustarget = { name = "Aldric", class = "MAGE", isPlayer = true, reaction = 5, health = 70, maxHealth = 100 }
    for i, name in ipairs({ "Dalinar", "Vivenna" }) do
        stub.units["arena" .. i] = { name = name, class = "DRUID", isPlayer = true, enemy = true, reaction = 2, health = 40, maxHealth = 100 }
    end
end

local function load(before)
    local DUI, ns = R.load(before or units)
    ns.Daylight.SetOwn("focustarget.enabled", false)       -- Daylight UI's own focus target is one of these
    return DUI, ns, DUI:GetModule("UnitFrames").ns
end

local function appear()
    stub.UnitWatch()
    for i = 1, 2 do stub.FireEvent("ARENA_OPPONENT_UPDATE", "arena" .. i, "seen") end
    stub.RunTimers()
end

local function wears(DUI, ns, f, what, c)
    local s = DUI.Style.GetShell(f)
    T.truthy(f:IsVisible(), what .. " shows")
    T.truthy(ns.Shells.On(s), what .. " wears the look")
    T.falsy(s.bg:IsShown() or s.border.TOP:IsShown() or s.band.TOP:IsShown(), what .. ": Daylight UI's border and background hidden")
    local b = ns.Shells.Box(s)
    T.truthy(b.back:IsShown() and b.top:IsShown() and b.bottom:IsShown(), what .. ": PenUltimate UI's stand in their place")
    R.near(R.vc(b.top), c or R.classColor(ns), what .. ": the border's color")
    return b, s
end

-- The height of box b's top edge in px, a row it covers in part as that part.
local function thick(ns, b)
    local px = ns.Geometry.Px(b.s, 1)
    local n = (select(5, b.top:GetPoint(1)) - select(5, b.top:GetPoint(2))) / px
    for _, k in ipairs({ "topbefore", "topafter" }) do
        local t = b.soft[k]
        if t and t:IsShown() then n = n + R.vc(t)[4] / R.vc(b.top)[4] end
    end
    return n
end

T.test("lone unit frames: Focus Target and the carriers wear the border, with PenUltimate UI's Focus off and on", function()
    local DUI, ns = load()
    appear()
    R.set(ns, "enabled", true)
    for _, on in ipairs({ false, true, false }) do
        ns.Daylight.SetOwn("focus.enabled", on)
        stub.RunTimers()
        appear()
        for _, name in ipairs(LONE) do wears(DUI, ns, _G[name], name .. (on and ", Focus on" or ", Focus off")) end
        wears(DUI, ns, DaylightUIFrame_arena1.tab, "a carrier's name tab")
    end
    local why = ns.Shells.Why(DUI.Style.GetShell(DaylightUIFrame_focus))
    T.eq(why and why.id, "units", "Daylight UI's own Focus keeps its look")
    T.eq(ns.Shells.Why(DUI.Style.GetShell(DaylightUIFrame_pettarget)), nil, "Pet Target takes it once it is turned on")
    R.noErrors()
end)

T.test("lone unit frames: the border is a box's, not a button's, and follows the windows' settings", function()
    local DUI, ns = load()
    appear()
    R.set(ns, "enabled", true)
    R.set(ns, "buttonEdgeSize", 1)
    R.set(ns, "borderSize", 3)
    for _, name in ipairs(LONE) do
        T.near(thick(ns, (wears(DUI, ns, _G[name], name))), 3, 1e-6, name .. ": the window border's size")
    end
    R.set(ns, "borderSource", "custom")
    R.set(ns, "borderColor", { 0.2, 0.9, 0.4 })
    for _, name in ipairs(LONE) do wears(DUI, ns, _G[name], name, { 0.2, 0.9, 0.4 }) end
    R.noErrors()
end)

T.test("lone unit frames: portrait, bars, name and size stay, and off gives back what Daylight UI drew", function()
    local DUI, ns = load()
    appear()
    local function look(f)
        local p, h = f.portrait, f.health
        local s = DUI.Style.GetShell(f)
        local out = { f:GetWidth(), f:GetHeight(), f:GetFrameLevel(), h:GetWidth(), h:GetHeight(), h:IsShown(), f.nameText:IsVisible(), p:IsShown(),
            p:GetWidth(), f:GetNumPoints(), f:GetAttribute("unit"), f:GetAttribute("*type2") or "none" }
        for _, t in ipairs({ p.ring, s.join and s.join.outline, s.join and s.join.band, f.socket and f.socket.gap }) do
            local c = R.vc(t)
            for _, v in ipairs({ t:IsShown(), t:GetWidth(), c[1], c[2], c[3], c[4] }) do out[#out + 1] = v end
        end
        for i, v in ipairs(out) do out[i] = tostring(v) end
        return table.concat(out, " ")
    end
    local was, snaps = {}, {}
    for _, name in ipairs(LONE) do was[name], snaps[name] = look(_G[name]), R.snap(_G[name]) end
    T.truthy(DUI.Style.GetShell(DaylightUIFrame_arena1).join.band:IsShown(), "a carrier has its portrait's ring")
    R.set(ns, "enabled", true)
    for _, name in ipairs(LONE) do
        wears(DUI, ns, _G[name], name)
        T.eq(look(_G[name]), was[name], name .. ": its own pieces as they were")
    end
    R.set(ns, "enabled", false)
    for _, name in ipairs(LONE) do R.sameSnap(snaps[name], R.snap(_G[name]), name .. " given back") end
    R.noErrors()
end)

T.test("lone unit frames: a border color that says something stays", function()
    local DUI, ns = load()
    appear()
    R.set(ns, "enabled", true)
    local f, red = DaylightUIFrame_arena1, { 0.9, 0.1, 0.1 }
    local s = DUI.Style.GetShell(f)
    DUI.Style.SetShellColors(s, red)
    wears(DUI, ns, f, "a team's color", red)
    DUI.Style.SetShellColors(s, nil)
    wears(DUI, ns, f, "at rest")
    R.noErrors()
end)

T.test("lone unit frames: one that first shows in a fight is dressed with no call on the secure button", function()
    local DUI, ns = load(function() end)
    stub.UnitWatch()
    R.set(ns, "enabled", true)
    local calls = {}
    for _, name in ipairs(LONE) do
        local f = _G[name]
        T.falsy(f:IsVisible() or ns.Shells.On(DUI.Style.GetShell(f)), name .. " waits")
    end
    units()
    stub.EnterCombat()
    for _, name in ipairs(LONE) do
        local f = _G[name]
        for _, m in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetFrameLevel", "SetFrameStrata", "SetParent", "SetScale",
            "SetScript", "HookScript", "EnableMouse" }) do
            local old = f[m]
            f[m] = function(...) calls[#calls + 1] = name .. ":" .. m return old(...) end
        end
    end
    appear()
    for _, name in ipairs(LONE) do wears(DUI, ns, _G[name], name .. " in a fight") end
    ns.mod.db.windows.otherOn = false
    ns.Shells.Apply()
    for _, name in ipairs(LONE) do
        local s = DUI.Style.GetShell(_G[name])
        T.truthy(not ns.Shells.On(s) and s.border.TOP:IsShown(), name .. " given back in a fight")
    end
    T.eq(table.concat(calls, " "), "", "no call on the frames")
    stub.LeaveCombat()
    stub.RunTimers()
    R.noErrors()
end)

T.test("lone unit frames: the personal display's bars wear it, its combo points do not", function()
    local DUI, ns, UF = load(function() stub.units.player = { name = "Viewer", class = "ROGUE", health = 100, maxHealth = 100 } end)
    DUI:Set("UnitFrames", "personal.enabled", true)
    stub.RunTimers()
    R.set(ns, "enabled", true)
    local h = UF.Personal.frame
    T.eq(ns.Shells.Why(DUI.Style.GetShell(h.body)).id, "personal", "PenUltimate UI draws its bars")
    ns.Daylight.SetOwn("personal.enabled", false)
    stub.RunTimers()
    T.eq(ns.Shells.Why(DUI.Style.GetShell(h.body)), nil, "its bars, given back")
    T.truthy(h.combo and h.combo.pips[1], "a rogue has its points")
    T.eq(ns.Shells.Why(DUI.Style.GetShell(h.combo.pips[1])).id, "units", "a point")
    R.noErrors()
end)
