local stub = require("stub")
local R = require("reach")
local W = require("tooltip_world")
require("former_look").Use()

-- The shared window look on every box Daylight UI draws (PenUltimateUI/Windows/Shells.lua, D19 part 1; docs/tasks/global-shell.yaml), on
-- Daylight UI's real Style.Shell, windows and API.Skin in a fake game.

local function load(on, before)
    local DUI, ns = R.load(before or function() end)
    if on ~= false then R.set(ns, "enabled", true) end
    return DUI, ns
end

-- A frame of w by h with a shell of Daylight UI's, under a parent of that name.
local function box(DUI, opts, name, w, h)
    local up = name and CreateFrame("Frame", name, UIParent) or UIParent
    local f = CreateFrame("Frame", nil, up)
    f:SetSize(w or 200, h or 100)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return f, DUI.Style.Shell(f, opts or {})
end

local SETS = { "border", "fillet", "slantFill", "lineSlant", "band", "bandCap", "bandSlant", "shadow" }

-- How many of Daylight UI's own pieces show on shell s.
local function theirs(s)
    local n = 0
    for _, t in ipairs({ s.bg, s.lit, s.bevelTop, s.bevelBottom }) do if t:IsShown() then n = n + 1 end end
    for _, set in ipairs(SETS) do
        for _, t in pairs(s[set] or {}) do if t:IsShown() then n = n + 1 end end
    end
    return n
end

-- Shell s wears the look: Daylight UI's pieces hidden, PenUltimate UI's edge in color c at alpha a.
local function wears(ns, s, what, c, a)
    T.truthy(ns.Shells.On(s), what .. ": on")
    T.eq(theirs(s), 0, what .. ": Daylight UI's pieces hidden")
    local b = ns.Shells.Box(s)
    R.near(R.vc(b.top), c or R.classColor(ns), what .. ": the edge's color")
    T.near(R.vc(b.top)[4], a or 1, 1e-6, what .. ": the edge's opacity")
    return b
end

T.test("shells: made before or after, by a plugin or a window, each wears the look, and nothing is moved", function()
    local DUI, ns = load(false)
    local _, early = box(DUI)
    local f = early:GetParent()
    local was = { f:GetFrameLevel(), early:GetFrameLevel(), f:GetWidth(), f:GetHeight(), f:GetNumPoints(), #{ f:GetChildren() } }
    T.eq(ns.DEFAULTS.windows.otherOn, true, "on by default")
    T.falsy(ns.Shells.On(early), "the windows off: Daylight UI's look")
    R.set(ns, "enabled", true)
    local b = wears(ns, early, "made before")
    R.near(R.vc(b.back), ns.Style.Hex("161819"), "the shared background")
    T.near(R.vc(b.back)[4], 0.75, 1e-6, "its opacity")
    T.truthy(b.shade.top:IsShown(), "the inner shadow")
    T.eq(b.back:GetParent(), early, "PenUltimate UI's pieces are the shell's own")
    for i, v in ipairs({ f:GetFrameLevel(), early:GetFrameLevel(), f:GetWidth(), f:GetHeight(), f:GetNumPoints(), #{ f:GetChildren() } }) do
        T.eq(v, was[i], "the frame's " .. i)
    end

    wears(ns, select(2, box(DUI)), "made after")
    local p = CreateFrame("Frame", "SomePlugin", UIParent)
    p:SetSize(100, 40)
    wears(ns, ns.API.Skin(p, { borderPx = 3 }), "a plugin's, through API.Skin")
    local win = DUI.Win.New({ name = "DaylightUISomeWindow", w = 300, h = 200 })
    DUI.Win.Repaint(win)
    wears(ns, DUI.Style.GetShell(win), "another window")
    R.near(R.vc(win.rule), R.classColor(ns), "its header rule")
    T.near(R.vc(win.rule)[4], 0.40, 1e-6, "the rule's opacity")
    T.near(R.vc(win.topLine)[4], 0, 1e-6, "no accent line along its top")
    R.noErrors()
end)

T.test("shells: off gives back what Daylight UI drew, by the switch, the windows, a lost version, and after its settings changed", function()
    local DUI, ns = load(false)
    local f, s = box(DUI, { window = true })
    local g, t = box(DUI)
    DUI.Style.Slant(g, "right", 12)
    local win = DUI.Win.New({ name = "DaylightUISomeWindow", w = 300, h = 200 })
    DUI.Win.Repaint(win)
    win:Show()
    local all = { f, g, win }
    local function snaps() local o = {} for i, r in ipairs(all) do o[i] = R.snap(r) end return o end
    local before = snaps()
    local function native(what)
        T.falsy(ns.Shells.On(s) or ns.Shells.On(t), what)
        for i, was in ipairs(before) do R.sameSnap(was, R.snap(all[i]), what .. " " .. i) end
    end
    R.set(ns, "enabled", true)
    wears(ns, t, "angled")
    R.set(ns, "otherOn", false)
    native("its switch off")
    T.eq(ns.Windows.State(), "on", "the windows stay on")
    R.set(ns, "otherOn", true)
    wears(ns, s, "on again")
    ns.Shells.Stale("threat")
    R.set(ns, "enabled", false)
    native("the windows off")

    -- A color of Daylight UI's own changed while the look is on: Daylight UI's of now comes back.
    DUI.Style.SetShellColors(s, { 0.9, 0.1, 0.1 })
    before = snaps()
    DUI.Style.SetShellColors(s, nil)
    R.set(ns, "enabled", true)
    DUI.Style.SetShellColors(s, { 0.9, 0.1, 0.1 })
    R.set(ns, "enabled", false)
    native("recolored meanwhile")

    R.set(ns, "enabled", true)
    local v = DUI.API.minor
    DUI.API.minor = 31
    DUI.Style.LayoutShell(s)
    T.eq(ns.Shells.State(), "off", "a lost version check")
    T.truthy(theirs(t) > 0 and not ns.Shells.Box(t).back:IsShown(), "gives the pieces back")
    DUI.API.minor = v
    R.noErrors()
end)

T.test("shells: a color with a meaning stays, Daylight UI's accent and hairline become the class color", function()
    local DUI, ns = load()
    local S = DUI.Style
    local _, s = box(DUI, { borderPx = 3, flat = true })
    local purple = { 0.64, 0.21, 0.93 }
    S.SetShellColors(s, purple)
    wears(ns, s, "an epic", purple, 1)
    S.LayoutShell(s)
    wears(ns, s, "after a layout", purple, 1)
    S.LightShell(s)
    wears(ns, s, "lit", nil, 1)
    S.SetShellColors(s, S.BAND_LIT)
    wears(ns, s, "a plain hairline")
    S.SetShellColors(s, nil)
    wears(ns, s, "at rest")

    local _, heavy = box(DUI)
    S.SetShellColors(heavy, nil, purple)
    wears(ns, heavy, "a heavy border's band", purple, 1)

    local secret = { stub.Secret(1), stub.Secret(0.2), stub.Secret(0.2) }
    s.opts.borderColor = secret
    S.PaintShellColors(s)
    T.eq(ns.Daylight.Shells.Signal(s), secret, "a secret color is handed on")
    R.noErrors()
end)

T.test("shells: what Daylight UI does not draw stays away, and a box keeps the opacity its maker asked for", function()
    local DUI, ns = load()
    local function of(opts) return ns.Shells.Box(select(2, box(DUI, opts))) end
    T.falsy(of({ noBorder = true }).top:IsShown(), "no border")
    T.falsy(of({ borderPx = 0 }).top:IsShown(), "a border 0 px thick")
    T.falsy(of({ borderAlpha = 0 }).top:IsShown(), "a clear border")
    local b = of({ noBackground = true })
    T.falsy(b.back:IsShown() or b.shade.top and b.shade.top:IsShown(), "no background")
    T.near(R.vc(of({ bgAlpha = 1 }).back)[4], 1, 1e-6, "a solid popup")
    T.near(R.vc(of({ bgAlpha = 0.3 }).back)[4], 0.3, 1e-6, "a faint handle")
    local small = ns.Shells.Box(select(2, box(DUI, {}, nil, 16, 16)))
    T.falsy(small.shade.top and small.shade.top:IsShown(), "no inner shadow deeper than half a small box")
    R.noErrors()
end)

T.test("shells: a box PenUltimate UI cannot draw goes back to Daylight UI's look", function()
    local DUI, ns = load()
    local lay = ns.Render.BoxLay
    ns.Render.BoxLay = function() error("refused") end
    local _, s = box(DUI)
    T.falsy(ns.Shells.On(s), "not dressed")
    T.truthy(theirs(s) > 0, "Daylight UI's pieces show")
    ns.Render.BoxLay = lay
    DUI.Style.LayoutShell(s)
    wears(ns, s, "its next layout tries again")
    T.eq(#stub.errors, 1, "the error is reported once")
    stub.errors[1] = nil
end)

T.test("shells: an angled end keeps its slant, a cut corner its cut", function()
    local DUI, ns = load()
    local f, s = box(DUI)
    DUI.Style.Slant(f, "both", 12, nil, "left")
    local b = wears(ns, s, "leaning")
    T.falsy(b.left:IsShown() or b.right:IsShown(), "no straight sides")
    T.truthy(b.ends.left:IsShown() and b.ends.right:IsShown(), "a line along each end")
    T.falsy(b.shade.top and b.shade.top:IsShown(), "no square inner shadow")
    DUI.Style.Slant(f, nil, 0)
    wears(ns, s, "straight again")
    T.truthy(b.left:IsShown() and not b.ends.left:IsShown(), "its sides are back")

    local g, t = box(DUI)
    DUI.Style.CutShell(g, 10)
    T.truthy(ns.Shells.Box(t).ends.corner:IsShown(), "a line along the cut")
    T.falsy(t.cutEdge.outline:IsShown() or t.cutEdge.band:IsShown(), "Daylight UI's hidden")
    R.noErrors()
end)

T.test("shells: one table says what is left out and why; each row leaves its shell as Daylight UI drew it", function()
    local DUI, ns = load()
    local seen = {}
    for _, row in ipairs(ns.Shells.LEFT_OUT) do
        T.falsy(seen[row.id], row.id .. " once")
        T.truthy(type(row.why) == "string" and #row.why > 20, row.id .. " has a reason")
        T.truthy(row.names or row.test or row.early, row.id .. " can match")
        seen[row.id] = row
    end
    local function why(name, opts, id)
        local _, s = box(DUI, opts, name)
        local row = ns.Shells.Why(s)
        T.eq(row and row.id, id, (name or "") .. " is left out by")
        T.eq(ns.Shells.On(s), id == nil, (name or "") .. " wears the look")
        if id then T.truthy(theirs(s) > 0, name .. ": Daylight UI's pieces show") end
        return s
    end
    why("DaylightUIQuestTracker", nil, "window")
    why("PenUltimateUIWorkspaceSample", nil, "own")
    why("AnyTooltip", { look = "Tooltip" }, "tooltip")
    why("AThemeCard", { look = DUI.Style.LookDefaults({}) }, "sample")
    why("DaylightUIOptions", nil, "options")
    local window = CreateFrame("Frame", "DaylightUIInstaller", UIParent)
    window:SetSize(300, 200)
    wears(ns, DUI.Style.Shell(window, {}), "Daylight UI's own settings and setup windows")
    why("DaylightUIFrame_player", nil, "units")
    why("DaylightUICastBar_target", nil, "units")
    why("NamePlate12", nil, "plates")
    why("EssentialCooldownViewer", nil, "icons")
    why("ATotem", { lean = true }, "icons")
    why("DaylightUIBar1Button3", nil, "actions")
    why("PetActionButton1", nil, nil)
    why("DaylightUIBarKeys", nil, nil)
    why("CharacterMicroButton", nil, nil)
    local char = DUI:GetModule("Character").ns.window
    if char then T.eq(ns.Shells.Why(DUI.Style.GetShell(char)).id, "window", "the Character window is Windows.lua's") end
    R.noErrors()
end)

T.test("shells: a shared setting reaches them at once; a setting of another layer draws nothing again", function()
    local DUI, ns = load()
    local _, s = box(DUI)
    local b = ns.Shells.Box(s)
    R.set(ns, "bodyAlpha", 0.4)
    T.near(R.vc(b.back)[4], 0.4, 1e-6, "background")
    R.set(ns, "borderAlpha", 0.5)
    T.near(R.vc(b.top)[4], 0.5, 1e-6, "border")
    R.set(ns, "borderSource", "custom")
    R.set(ns, "borderColor", { 0.2, 0.9, 0.4 })
    R.near(R.vc(b.top), { 0.2, 0.9, 0.4 }, "border color")
    R.set(ns, "borderSize", 3)
    T.near(select(5, b.top:GetPoint(1)) - select(5, b.top:GetPoint(2)), ns.Geometry.Px(s, 2), 1e-6, "3 px: two rows whole")
    T.near(R.vc(b.soft.topbefore)[4], 0.25, 1e-6, "and half of the row on either side, at half opacity")
    R.set(ns, "borderSize", 0)
    T.falsy(b.top:IsShown(), "size 0 draws none")
    R.set(ns, "shadowAlpha", 0)
    T.falsy(b.shade.top:IsShown(), "inner shadow")
    local paint, n = ns.Render.BoxFill, 0
    ns.Render.BoxFill = function(...) n = n + 1 return paint(...) end
    R.set(ns, "searchAlpha", 0.5)
    T.eq(n, 0, "the search background is not theirs")
    ns.Render.BoxFill = paint

    -- A hidden box follows as it shows.
    s:GetParent():Hide()
    R.set(ns, "bodyAlpha", 0.6)
    T.near(R.vc(b.back)[4], 0.4, 1e-6, "hidden: not drawn again yet")
    s:GetParent():Show()
    s:GetScript("OnShow")(s)
    T.near(R.vc(b.back)[4], 0.6, 1e-6, "drawn as it shows")
    R.noErrors()
end)

T.test("shells: in a fight a box is painted, made and given back with no frame laid out, whatever its size", function()
    local DUI, ns = load()
    local f, s = box(DUI)
    f.IsProtected = function() return true, true end
    f.GetWidth = function() return stub.Secret(200) end
    s.GetWidth, s.GetHeight = f.GetWidth, f.GetWidth
    stub.EnterCombat()
    local calls = {}
    for _, r in ipairs({ f, s }) do
        for _, m in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetFrameLevel", "SetParent", "SetScale", "SetScript",
            "HookScript" }) do
            local was = r[m]
            r[m] = function(...) calls[#calls + 1] = m return was(...) end
        end
    end
    DUI.Style.SetShellColors(s, { 0.64, 0.21, 0.93 })
    wears(ns, s, "recolored in a fight", { 0.64, 0.21, 0.93 }, 1)
    DUI.Style.LayoutShell(s)
    wears(ns, s, "laid out in a fight", { 0.64, 0.21, 0.93 }, 1)
    wears(ns, select(2, box(DUI)), "made in a fight")
    ns.mod.db.windows.otherOn = false
    ns.Shells.Apply()
    T.falsy(ns.Shells.On(s), "given back in a fight")
    T.truthy(theirs(s) > 0, "Daylight UI's pieces show")
    T.eq(table.concat(calls, " "), "", "no frame call")
    stub.LeaveCombat()
    stub.RunTimers()
    R.noErrors()
end)

T.test("shells: an addon Daylight UI's Skins dress, a roll card and a skinned window are reached with no name of theirs here", function()
    local BWW = require("bigwigsworld")
    local world
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        world = BWW.Install(stub)
    end })
    stub.RunTimers()
    BWW.LoadPlugins(stub)
    stub.RunTimers()
    R.set(ns, "enabled", true)
    local bar = BWW.Start(world, "Big Slam", nil)
    local s = DUI.Style.GetShell(stub.skins.BigWigsSkin.holders[bar])
    local b = wears(ns, s, "BigWigs' bar")
    T.eq(b.ends.right ~= nil and b.ends.right:IsShown(), s.geo.angled.right == true, "its angled end as Daylight UI has it")

    local f = CreateFrame("Frame", "SomeAddonWindow", UIParent)
    f:SetSize(300, 200)
    wears(ns, stub.skins.Kit.Shell(f, "window"), "an addon's window through the Skins")
    local card = stub.skins.RollCard.New(UIParent)
    wears(ns, DUI.Style.GetShell(card), "a need and greed card")
    _G.BigWigs, _G.BigWigsAPI = nil, nil
    R.noErrors()
end)

T.test("shells: a plugin's shell style steps aside and comes back", function()
    local DUI, ns = load(false)
    ns.me.AddShellStyle("plain", { label = "Plain", hide = { "border", "band" }, layout = function() end })
    DUI:Set("general", "shellStyle", "PenUltimateUI:plain")
    stub.RunTimers()
    local _, s = box(DUI)
    T.truthy(s.styleLayer and s.styleLayer:IsShown(), "the style draws")
    R.set(ns, "enabled", true)
    wears(ns, s, "over a style")
    T.falsy(s.styleLayer:IsShown(), "its layer hidden")
    R.set(ns, "enabled", false)
    T.truthy(s.styleLayer:IsShown() and s.bg:IsShown() and not s.border.TOP:IsShown(), "the style draws again")
    R.noErrors()
end)

T.test("shells: the cost of a repaint of all of them, a recolor and a first show", function()
    local DUI, ns = load(false)
    local list = {}
    for i = 1, 100 do list[i] = select(2, box(DUI, i % 3 == 0 and { window = true } or {})) end
    local S = DUI.Style
    local function repaint() for _, s in ipairs(list) do S.LayoutShell(s) end end
    local function recolor()
        for i, s in ipairs(list) do S.SetShellColors(s, { 0.6, 0.2, i / 100 }) end
        for _, s in ipairs(list) do S.SetShellColors(s, nil) end
    end
    local function first() for _ = 1, 100 do box(DUI) end end
    local off = { (W.cost(repaint)), (W.cost(recolor)), (W.cost(first)) }
    ns.mod.db.windows.enabled = true
    ns.Windows.Apply()
    print(("    turned on over %d boxes: %d Lua instructions"):format(#ns.Daylight.Shells.All(), (W.cost(ns.Shells.Apply))))
    local on = { (W.cost(repaint)), (W.cost(recolor)), (W.cost(first)) }
    for i, what in ipairs({ "repaint of 100", "200 recolors", "100 made" }) do
        print(("    %s: %d Lua instructions without the look, %d with it"):format(what, off[i], on[i]))
        T.truthy(on[i] < off[i] * 2, what .. " costs less than twice as much")
    end
    R.noErrors()
end)
