local stub = require("stub")
local W = require("target_world")
local box = require("anchor_box")

-- PenUltimate UI's focus target (PenUltimateUI/UnitFrames/FocusTarget.lua; docs/DECISIONS.md D34), on Daylight UI's real unit frames in a fake game.

local REF = 1.2
local MINE, THEIRS = "plugin.PenUltimateUI.focustarget", "unitframes.focustarget"

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- PenUltimate UI with a focus and who it targets. o.on: the frames of PenUltimate UI's that are on (the focus target alone when nil);
-- o.natural leaves focustarget's switch at whatever the profile's default gives it, instead of
-- driving it from o.on; o.focus and o.who: false for none; o.before runs before the login.
local function load(o)
    o = o or {}
    local DUI, ns = W.load({ on = false, before = function()
        if o.focus ~= false then stub.units.focus = W.mob({ name = "Gnasher" }) end
        if o.who ~= false then stub.units.focustarget = o.who or W.ally() end
        if o.before then o.before() end
    end })
    local want = {}
    for _, key in ipairs(o.on or { "focustarget" }) do want[key] = true end
    -- focustarget ships on by default now, so its state is driven here on every call, not left
    -- to the default, to keep this helper's own contract ("o.on: the frames that are on").
    if not o.natural then ns.Daylight.SetOwn("focustarget.enabled", want.focustarget == true) end
    for key in pairs(want) do
        if key ~= "focustarget" then ns.Daylight.SetOwn(key .. ".enabled", true) end
    end
    stub.UnitWatch()
    stub.RunTimers()
    return DUI, ns, ns.Player.FocusTarget
end

local function poll(inst, n)
    for _ = 1, n or 1 do stub.RunOnUpdate(inst.Frame().pollDriver, 0.1) end
end

T.test("focus target: on by default, takes Daylight UI's, off gives it back", function()
    local DUI, ns = load({ natural = true })
    T.eq(ns.DEFAULTS.focustarget.enabled, true, "on by default")
    T.eq(W.setting(DUI, "focustarget.enabled"), false, "Daylight UI's steps aside")
    T.truthy(DUI.APIReport.StoodIn("focustarget"))
    T.falsy(DaylightUIFrame_focustarget:IsShown(), "and leaves the screen")
    T.truthy(PenUltimateUIFocusTargetFrame:IsShown())
    ns.Daylight.SetOwn("focustarget.enabled", false)
    stub.UnitWatch()
    T.eq(W.setting(DUI, "focustarget.enabled"), true)
    T.truthy(DaylightUIFrame_focustarget:IsShown(), "theirs is back")
    T.falsy(PenUltimateUIFocusTargetFrame:IsShown(), "and PenUltimate UI's gone")
    noErrors()
end)

T.test("focus target: a never-chosen profile picks up the new default; an explicit off from before stays off", function()
    local _, ns = load({ natural = true })
    T.truthy(ns.IsOn("focustarget.enabled"), "a profile that never wrote the key reads the new default")
    T.truthy(ns.Player.FocusTarget.StoodIn())

    local _, ns2 = load({ natural = true })
    ns2.mod.db.focustarget.enabled = false
    ns2.Player.FocusTarget.Apply()
    T.falsy(ns2.IsOn("focustarget.enabled"), "an explicit earlier off is not overridden")
    T.falsy(ns2.Player.FocusTarget.StoodIn())
end)

-- The focus target page's own checkbox, exactly as WS.Switch wires it (WorkspaceSecondary.lua):
-- the pair of calls a real click on "Focus target" makes, not just PenUltimate UI's own setting.
local function clickFocusTargetSwitch(ns, on)
    if on then ns.Daylight.SyncNativeSwitch("focustarget", true) end
    ns.Daylight.SetOwn("focustarget.enabled", on)
    if not on then ns.Daylight.SyncNativeSwitch("focustarget", false) end
end

T.test("focus target: Daylight UI's own switch starts off (as it ships): turning PenUltimate UI's on turns it on too, off puts it back off", function()
    local DUI, ns = load({ on = {} })
    DUI:Set("UnitFrames", "focustarget.enabled", false)
    T.eq(W.setting(DUI, "focustarget.enabled"), false, "as Daylight UI ships it")
    clickFocusTargetSwitch(ns, true)
    stub.UnitWatch()
    T.truthy(DUI.APIReport.StoodIn("focustarget"), "PenUltimate UI could take it: the switch was turned on for it")
    T.truthy(PenUltimateUIFocusTargetFrame:IsShown())
    clickFocusTargetSwitch(ns, false)
    stub.UnitWatch()
    T.eq(W.setting(DUI, "focustarget.enabled"), false, "Daylight UI's own switch is exactly how the player had it")
    T.falsy(PenUltimateUIFocusTargetFrame:IsShown())
    noErrors()
end)

T.test("focus target: a player who already had Daylight UI's own switch on keeps it on after PenUltimate UI gives up its own", function()
    local DUI, ns = load({ on = { "focustarget" } })
    T.eq(W.setting(DUI, "focustarget.enabled"), false, "Daylight UI's steps aside while PenUltimate UI holds it")
    clickFocusTargetSwitch(ns, false)
    stub.UnitWatch()
    T.eq(W.setting(DUI, "focustarget.enabled"), true, "PenUltimate UI's own flip did not touch the player's switch")
    noErrors()
end)

T.test("focus target: a switch replayed at login (a saved setting, not a click) never touches Daylight UI's own switch", function()
    local DUI, ns = load({ on = {} })
    DUI:Set("UnitFrames", "focustarget.enabled", false)
    ns.Daylight.SetOwn("focustarget.enabled", true)
    stub.UnitWatch()
    T.falsy(DUI.APIReport.StoodIn("focustarget"), "nothing to stand in: Daylight UI's own switch is still off")
    T.eq(W.setting(DUI, "focustarget.enabled"), false, "untouched by the replay")
    noErrors()
end)

T.test("focus target: a secure button on the unit, watched by the game, with Daylight UI's clicks", function()
    local DUI = load()
    local b = PenUltimateUIFocusTargetFrame
    T.eq(b:GetAttribute("unit"), "focustarget")
    T.eq(b:GetAttribute("*type1"), "target")
    T.eq(b:GetAttribute("*type2"), "togglemenu")
    T.truthy(DUI:GetModule("UnitFrames").ns.ClickCast.extra[b], "click-casting reaches it")
    stub.units.focustarget = nil
    stub.UnitWatch()
    T.falsy(b:IsShown(), "no target, no frame")
end)

T.test("focus target: built as the target of target: same size, look and parts, its fill from Daylight UI's own end", function()
    local _, ns, inst = load()
    local a, b = ns.Player.UNITS.focustarget, ns.Player.UNITS.targettarget
    for k, v in pairs(b.defaults) do
        if k ~= "home" then T.truthy(ns.Layout.Same(a.defaults[k], v), "default " .. k) end
    end
    for _, k in ipairs({ "poll", "watch", "range", "mirror", "railLayout", "textV2" }) do T.eq(a[k], b[k], k) end
    local f = inst.Frame()
    T.eq(stub.Text(f.text.name), "Briscol")
    T.falsy(f.power and f.power:IsShown(), "no power lane, as Daylight UI ships it")
end)

T.test("focus target: Daylight UI's own choices for the frame hold until the player picks here", function()
    local DUI, _, inst = load()
    for path, key in pairs({ showPower = "showPower", showName = "showName", predictHeals = "predictHeals", hideFullHealth = "hideFullHealth" }) do
        local v = not W.setting(DUI, "focustarget." .. path)
        DUI:Set("UnitFrames", "focustarget." .. path, v)
        T.eq(inst.Settings()[key], v, path)
    end
    inst.Set("showPower", false)
    DUI:Set("UnitFrames", "focustarget.showPower", false)
    DUI:Set("UnitFrames", "focustarget.showPower", true)
    T.eq(inst.Settings().showPower, false, "the player's own wins")
    noErrors()
end)

T.test("focus target: it is read ten times a second, and at once as the focus or its target changes", function()
    local _, _, inst = load()
    local name = inst.Frame().text.name
    stub.units.focustarget = W.ally({ name = "Vivenna", class = "DRUID" })
    stub.FireEvent("UNIT_TARGET", "target")
    T.eq(stub.Text(name), "Briscol", "the target's own change is not its")
    stub.FireEvent("UNIT_TARGET", "focus")
    T.eq(stub.Text(name), "Vivenna")
    T.eq(inst.ClassToken(), "DRUID")
    stub.units.focustarget = W.ally({ name = "Kelsier", class = "ROGUE" })
    stub.FireEvent("PLAYER_FOCUS_CHANGED")
    T.eq(stub.Text(name), "Kelsier")
    stub.units.focustarget.name = "Vin"
    poll(inst, 12)
    T.eq(stub.Text(name), "Vin", "a change no event tells of")
end)

T.test("focus target: secret values reach only the calls that take them, and a hidden class is not guessed", function()
    local S = stub.Secret
    local _, _, inst = load({ who = { name = S("Briscol"), class = S("SHAMAN"), isPlayer = true, health = S(400), maxHealth = S(1000), pct = S(40),
        power = S(30), maxPower = S(100), level = S(60), guid = S("Player-1-X"), reaction = S(2) } })
    poll(inst, 12)
    stub.FireEvent("UNIT_TARGET", S("focus"))
    stub.FireEvent("PLAYER_FOCUS_CHANGED")
    T.truthy(inst.ClassHidden())
    noErrors()
end)

T.test("focus target: one who turns up in a fight shows with no protected call; a switch in a fight waits", function()
    local DUI, ns, inst = load({ who = false })
    stub.EnterCombat()
    local calls, b = {}, PenUltimateUIFocusTargetFrame
    for _, m in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetParent", "SetScale", "SetAttribute", "Show", "Hide",
        "SetFrameLevel" }) do
        local old = b[m]
        b[m] = function(...)
            if not stub.watching then calls[#calls + 1] = m end
            return old(...)
        end
    end
    stub.units.focustarget = W.ally()
    stub.watching = true
    stub.UnitWatch()
    stub.watching = nil
    stub.FireEvent("UNIT_TARGET", "focus")
    poll(inst, 12)
    T.truthy(b:IsShown())
    T.eq(stub.Text(inst.Frame().text.name), "Briscol")
    ns.Daylight.SetOwn("focustarget.enabled", false)
    T.eq(table.concat(calls, " "), "", "nothing protected is touched")
    T.eq(W.setting(DUI, "focustarget.enabled"), false, "and Daylight UI's waits too")
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(W.setting(DUI, "focustarget.enabled"), true, "given back after the fight")
end)

-- == Its place ==

-- How far the frame's left edge is from the right one of a frame with center x, y and size w, h (UIParent's units), and its
-- top under that one's, in reference px, from its mover's home.
local function beside(inst, x, y, w, h)
    local home, f = inst.Store().home, inst.Frame().frame
    return (home.x - f:GetWidth() / 2 - x - w / 2) * REF, (y + h / 2 - home.y - f:GetHeight() / 2) * REF
end

local function besideFocus(ns)
    local home, f = ns.Player.Focus.Store().home, PenUltimateUIFocusFrame
    return beside(ns.Player.FocusTarget, home.x, home.y, f:GetWidth(), f:GetHeight())
end

T.test("focus target: it starts beside PenUltimate UI's focus as the target of target does beside the Target", function()
    local _, ns = load({ on = { "focus", "focustarget" } })
    local x, y = besideFocus(ns)
    T.near(x, 380 - 348, 1e-3, "the gap")
    T.near(y, 3, 1e-3, "its top")
    local ox, oy = ns.FocusTarget.Offset()
    T.near(ox, ns.FocusTarget.At().x, 1e-3)
    T.near(oy, 3, 1e-3)
end)

T.test("focus target: beside Daylight UI's focus while PenUltimate UI's is off", function()
    local _, ns, inst = load({ on = {} })
    local W0, H0 = UIParent:GetWidth(), UIParent:GetHeight()

    -- The client's layout: Daylight UI's focus with its center 300, -100 from the screen's, 160 x 40.
    -- Daylight UI's own focus frame doesn't exist until login, so this comes after load(), and the
    -- reset below throws away the spot login's own pick (focustarget ships on) cached before the mock.

    for f, r in pairs({ [UIParent] = { 0, W0, H0, 0 }, [DaylightUIFrame_focus] = { W0 / 2 + 220, W0 / 2 + 380, H0 / 2 - 80, H0 / 2 - 120 } }) do
        local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        for i, m in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do f[m] = function() return r[i] / s end end
    end
    ns.Daylight.SetOwn("focustarget.enabled", true)
    T.truthy(inst.ResetPart("position"))
    local x, y = beside(inst, 300, -100, 160, 40)
    T.near(x, 32, 1e-3)
    T.near(y, 3, 1e-3)
end)

T.test("focus target: where the player put Daylight UI's comes first, and a reset goes beside the focus", function()
    -- The same reason: the player's own saved spot for Daylight UI's focus target has to be
    -- written before login's one first-position pick, or login never sees it.
    stub.pluginLoaded = function(ns) ns.DUI.DB.Positions()[THEIRS] = { 120, -80 } end
    local DUI, ns, inst = load({ on = { "focus" } })
    stub.pluginLoaded = nil
    ns.Daylight.SetOwn("focustarget.enabled", true)
    local home = inst.Store().home
    T.near(home.x, 120, 1e-6)
    T.near(home.y, -80, 1e-6)
    T.truthy(inst.ResetPart("position"))
    T.near((besideFocus(ns)), 32, 1e-3)
    T.deq(DUI.DB.Positions()[THEIRS], { 120, -80 }, "Daylight UI's own spot is not touched")
end)

T.test("focus target: X and Y move it from the focus and save the spot; in a fight nothing moves", function()
    local DUI, ns, inst = load({ on = { "focus", "focustarget" } })
    T.truthy(ns.FocusTarget.SetOffset(300, -12))
    local x, y = ns.FocusTarget.Offset()
    T.near(x, 300, 1)
    T.near(y, -12, 1)
    T.truthy(DUI.DB.Positions()[MINE])
    T.isnil(DUI.DB.Positions()["plugin.PenUltimateUI.focus"], "the focus's spot untouched")
    stub.EnterCombat()
    T.falsy(ns.FocusTarget.SetOffset(10, 10), "refused in a fight")
    stub.LeaveCombat()
    T.truthy(ns.FocusTarget.ResetAxis(1))
    T.near((ns.FocusTarget.Offset()), ns.FocusTarget.At().x, 1)
    T.truthy(inst.ResetPart("position"))
    T.isnil(DUI.DB.Positions()[MINE])
end)

-- == With the rest ==

T.test("focus target: the page holds what the target of target's does", function()
    local _, ns = load()
    local function labels(id)
        local out = {}
        ns.Workspace.Open(id)
        local win = ns.Workspace.Window()
        for _, b in ipairs(T.sections(win)) do
            b:GetScript("OnClick")(b)
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if c and c.o.label then
                        out[#out + 1] = b.text:GetText() .. "/" .. c.o.label:gsub("focus target", "target of target"):gsub("from focus", "from target")
                            :gsub("focus's", "target's")
                    end
                end
            end
        end
        ns.Workspace.Close()
        return table.concat(out, "\n")
    end
    T.eq(labels("focustarget"), labels("targettarget"))
    noErrors()
end)

T.test("focus target: /dui test shows its preview's unit on the live frame until a real one comes", function()
    local DUI, ns = load({ who = false, focus = false })
    DUI.SetTestMode(true)
    stub.RunTimers()
    local s = ns.UnitSamples.Sample("focustarget")
    T.truthy(s and s.Frame().frame:IsVisible())
    T.eq(stub.Text(s.Frame().text.name), require("party_world").Named("Shallan Davar"))
    local at, live = box(s.Frame().frame, PenUltimateUIFocusTargetFrame), box(PenUltimateUIFocusTargetFrame, PenUltimateUIFocusTargetFrame)
    for _, k in ipairs({ "l", "r", "t", "b" }) do T.near(at[k], live[k], 0.6, k) end
    stub.units.focustarget = W.ally()
    stub.UnitWatch()
    T.isnil(ns.UnitSamples.Sample("focustarget"))
    DUI.SetTestMode(false)
    noErrors()
end)

T.test("focus target: the windows dress Daylight UI's only while it shows", function()
    local DUI, ns = load({ on = { "windows" } })
    local s = DUI.Style.GetShell(DaylightUIFrame_focustarget)
    T.truthy(ns.Shells.On(s), "dressed while PenUltimate UI's is off")
    ns.Daylight.SetOwn("focustarget.enabled", true)
    stub.RunTimers()
    T.falsy(ns.Shells.On(s), "left alone while it is on")
    T.eq(ns.Shells.Why(s).id, "focustarget")
    ns.Daylight.SetOwn("focustarget.enabled", false)
    stub.RunTimers()
    T.truthy(ns.Shells.On(s), "dressed again")
    noErrors()
end)
