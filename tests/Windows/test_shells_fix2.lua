local stub = require("stub")
local R = require("reach")
local W = require("tooltip_world")
require("former_look").Use()

-- The second review's findings on the look for every box (docs/tasks/global-shell.yaml, fix2), by number, on Daylight UI's own painters. One
-- rule: Daylight UI's resting border, its plain hairline and its accent take PinnoUI's color, any other color stays as Daylight UI set it.

local function load(opts, before)
    local o = { module = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        if before then before() end
    end }
    for k, v in pairs(opts or {}) do o[k] = v end
    local DUI, ns = stub.LoadPlugin(o)
    stub.RunTimers()
    return DUI, ns
end

local function motion()
    for _ = 1, 60 do
        local m = DaylightUI.Motion.Driver()
        if not (m and m:GetScript("OnUpdate")) then return end
        stub.RunOnUpdate(m, 1 / 60)
    end
end

-- Shell s's edge is color c at opacity a (c nil: the class color).
local function edge(ns, s, c, a, what)
    T.truthy(ns.Shells.On(s), what .. ": wears the look")
    local v = R.vc(ns.Shells.Box(s).top)
    R.near(v, c or R.classColor(ns), what .. ": its color")
    T.near(v[4], a, 1e-6, what .. ": its opacity")
end

-- Shell s's edge is what Daylight UI drew there itself.
local function native(ns, s, what)
    local v = R.vc(s.border.TOP)
    edge(ns, s, v, v[4], what)
    return v
end

local function bars(form)
    return load({ actionbars = true, skins = true }, function() require("abworld").newWorld({ forms = 3, form = form }) end)
end

T.test("shells fix2, 13: a stance lit in the color it rests in is drawn lit, with no color written", function()
    local DUI, ns = bars()
    DUI:Set("ActionBars", "look.borderColor", "accent")
    stub.RunTimers()
    R.set(ns, "enabled", true)
    R.set(ns, "borderAlpha", 0)
    local K = DUI:GetModule("ActionBars").ns.Skin
    local s = DUI.Style.GetShell(_G.StanceButton2)
    edge(ns, s, nil, 0, "at rest")
    local c = s.opts.borderColor
    stub.form = 2
    K.UpdateForms()
    T.eq(s.opts.borderColor, c, "fixture: Daylight UI writes no color")
    edge(ns, s, nil, 1, "the stance you are in")
    stub.form = 0
    K.UpdateForms()
    edge(ns, s, nil, 0, "at rest again")
    R.noErrors()
end)

T.test("shells fix3, 19: a stance lit in a custom color equal to its resting one is drawn lit", function()
    local DUI, ns = bars()
    for key, v in pairs({ borderColor = "custom", borderCustom = { 0, 0, 0 }, checked = "custom", checkedColor = { 0, 0, 0 } }) do
        DUI:Set("ActionBars", "look." .. key, v)
    end
    stub.RunTimers()
    R.set(ns, "borderAlpha", 0)
    R.set(ns, "enabled", true)
    local K = DUI:GetModule("ActionBars").ns.Skin
    local s = DUI.Style.GetShell(_G.StanceButton2)
    edge(ns, s, nil, 0, "at rest")
    stub.form = 2
    K.UpdateForms()
    motion()
    edge(ns, s, { 0, 0, 0 }, 1, "the stance you are in")
    stub.form = 0
    K.UpdateForms()
    motion()
    edge(ns, s, nil, 0, "at rest again")
    R.noErrors()
end)

T.test("shells fix2, 13 and 15: a skinned button's Border color is its rest, its hover the accent, its own colors stay", function()
    local DUI, ns = bars(1)
    local K = DUI:GetModule("ActionBars").ns.Skin
    for key, v in pairs({ borderColor = "custom", borderCustom = { 0.1, 0.8, 0.3 }, hoverBorder = true, checked = "custom",
        checkedColor = { 1, 0.5, 0.1 } }) do DUI:Set("ActionBars", "look." .. key, v) end
    stub.RunTimers()
    K.UpdateForms()
    motion()

    -- Painted before the look goes on.

    R.set(ns, "enabled", true)
    local one, two = DUI.Style.GetShell(_G.StanceButton1), DUI.Style.GetShell(_G.StanceButton2)
    edge(ns, two, nil, 1, "at rest")
    edge(ns, one, { 1, 0.5, 0.1 }, 1, "the stance you are in, in a color of its own")
    local b = _G.PetActionButton1
    local s, p = DUI.Style.GetShell(b), K.GetParts(b)
    b:GetScript("OnEnter")(b)
    edge(ns, s, nil, 1, "under the pointer, on its way")
    motion()
    edge(ns, s, nil, 1, "under the pointer")
    b:GetScript("OnLeave")(b)
    edge(ns, s, nil, 1, "left, on its way")
    motion()
    edge(ns, s, nil, 1, "left")
    p.proc = true
    K.PaintBorder(b, p)
    motion()
    native(ns, s, "a proc")
    R.noErrors()
end)

T.test("shells fix2, 14: a roll's icon in a quality of the empty slot's own color stays that color", function()
    local DUI, ns = load({ skins = true })
    R.set(ns, "enabled", true)
    local card = stub.skins.RollCard.New(UIParent)
    local Kit = stub.skins.Kit
    local s = Kit.ShellOf(card.icon)
    Kit.Paint(s, nil)
    local empty = native(ns, s, "no item")
    R.near(empty, Kit.EMPTY_ITEM_BORDER, "Daylight UI's own gray")
    Kit.Paint(s, { empty[1], empty[2], empty[3] })
    native(ns, s, "a quality of the same color")
    Kit.Paint(s, { 0.64, 0.21, 0.93 })
    edge(ns, s, { 0.64, 0.21, 0.93 }, 1, "an epic")
    Kit.Paint(s, nil)
    native(ns, s, "no item again")
    R.noErrors()
end)

T.test("shells fix2, 15: an OPie slice and a Hekili icon rest in the shared border, whatever the bars' Border color", function()
    local make
    local DUI, ns = load({ skins = true, actionbars = true }, function()
        stub.installedAddOns.OPie, stub.loadedAddOns.OPie = true, true
        _G.OPie = { UI = { RegisterIndicatorConstructor = function(_, _, info) make = info.CreateIndicator return true end } }
        require("hekiliworld").Install({ main = "classic" })
    end)
    R.set(ns, "enabled", true)
    local slice = make(nil, UIParent, 48)
    slice:Show()
    local boxes = { OPie = DUI.Style.GetShell(slice), Hekili = DUI.Style.GetShell(_G.Hekili_main_B1) }
    DUI:Set("ActionBars", "look.borderCustom", { 0.1, 0.8, 0.3 })
    for _, mode in ipairs({ "custom", "class", "accent", "shell", "custom" }) do
        DUI:Set("ActionBars", "look.borderColor", mode)
        stub.RunTimers()
        for name, s in pairs(boxes) do edge(ns, s, nil, 1, name .. ", " .. mode) end
    end
    R.set(ns, "otherOn", false)
    DUI:Set("ActionBars", "look.border", 4)
    stub.RunTimers()
    R.set(ns, "otherOn", true)
    for name, s in pairs(boxes) do edge(ns, s, nil, 1, name .. ", painted before the look went on") end
    _G.OPie = nil
    R.noErrors()
end)

T.test("shells fix2, 16: a chat bubble's own hairline is a resting border, a color set on it later is not", function()
    local DUI, ns = load({ chat = true })
    local function bubble(text)
        local outer = CreateFrame("Frame", nil, UIParent)
        local art = CreateFrame("Frame", nil, outer)
        art.String = art:CreateFontString()
        art.String:SetFont("GameFont", 12, "")
        art.String:SetText(text)
        art.String:SetTextColor(1, 1, 0.5)
        return outer
    end
    local before, after = bubble("Before"), bubble("After")
    local B = DUI:GetModule("Chat").ns.Bubbles
    stub.SetBubbles({ before })
    B.DressAll()
    R.set(ns, "enabled", true)
    stub.SetBubbles({ before, after })
    B.DressAll()
    stub.RunTimers()
    local function line(s, c, what)
        T.truthy(ns.Shells.On(s), what .. ": wears the look")
        for _, t in pairs(ns.Shells.Bubble(s).line) do R.near(R.vc(t), c, what .. ": its color") end
    end
    for what, outer in pairs({ before = before, after = after }) do
        local s = DUI.Style.GetShell(B.OverlayOf(outer))
        line(s, R.classColor(ns), what)
        DUI.Style.SetShellColors(s, { 1, 0.5, 1 })
        line(s, { 1, 0.5, 1 }, what .. ", a whisper's color")
    end
    R.noErrors()
end)

T.test("shells fix2, 14 and 17: an empty slot is as quiet as Daylight UI draws it", function()
    local DUI, ns = load({ bags = true }, require("bagworld").world({}))
    R.set(ns, "enabled", true)
    R.set(ns, "rarityColor", { 1, 0, 0 })
    local Slots = DUI:GetModule("Character").ns.Slots
    local h = Slots.Make(UIParent, "Head", "left", nil, {})
    Slots.Paint(h, { empty = true, key = "Head", label = "Head" }, {})
    R.near(native(ns, h.edge.shell, "another player's empty slot"), Slots.EMPTY_EDGE, "Daylight UI's own gray")
    Slots.Paint(h, { key = "Head", name = "Helm", quality = 4 }, {})
    native(ns, h.edge.shell, "with an item")
    local f, Items = CreateFrame("Frame", nil, UIParent), DUI:GetModule("Bags").ns.Items
    f:SetSize(30, 30)
    local s = DUI.Style.Shell(f, {})
    DUI.Style.SetShellColors(s, Items.EMPTY, Items.EMPTY)
    R.near(native(ns, s, "an empty bag"), Items.EMPTY, "Daylight UI's own brown")
    R.noErrors()
end)

T.test("shells fix2: a color that stays has the opacity Daylight UI drew it at", function()
    local DUI, ns = load()
    R.set(ns, "enabled", true)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(100, 40)
    local s = DUI.Style.Shell(f, { borderAlpha = 0.4 })
    DUI.Style.SetShellColors(s, { 0.64, 0.21, 0.93 })
    edge(ns, s, { 0.64, 0.21, 0.93 }, 0.4, "a faint box's quality")
    R.noErrors()
end)

T.test("shells fix2, 18: a line another plugin holds is never written: on, at a repaint, off in a fight", function()
    local DUI, ns = load()
    DUI:Set("general", "accent", "gradient")
    DUI.API.For("Peer").Paint("window", function(_, parts)
        parts.topLine:SetVertexColor(0, 1, 0, 0.8)
        parts.rule:SetVertexColor(1, 0, 0, 0.7)
    end, { owns = { "topLine", "rule" } })
    local win = DUI.Win.New({ name = "DaylightUISomeWindow", w = 300, h = 200 })
    DUI.Win.Lines(win, 40)
    DUI.Win.Repaint(win)
    win:Show()
    stub.RunTimers()
    local function held(what)
        R.near(R.vc(win.topLine), { 0, 1, 0 }, what .. ": the top line")
        R.near(R.vc(win.rule), { 1, 0, 0 }, what .. ": the rule")
    end
    held("fixture")
    local paint, mine = ns.Daylight.Windows.PaintAccent, 0
    ns.Daylight.Windows.PaintAccent = function(...) mine = mine + 1 return paint(...) end
    R.set(ns, "enabled", true)
    DUI.Win.Repaint(win)
    held("on")
    T.eq(mine, 0, "the accent is not painted over it")
    stub.EnterCombat()
    ns.Daylight.SetOwn("windows.otherOn", false)
    held("off in a fight")
    stub.LeaveCombat()
    stub.RunTimers()
    ns.Daylight.Windows.PaintAccent = paint
    R.noErrors()
end)

T.test("shells fix2, 12: a module's switch asks only the boxes its rows can leave out, and draws no unchanged line", function()
    local DUI, ns = load({ actionbars = true, chat = true, infopanel = true }, require("panelworld").world)
    R.set(ns, "enabled", true)
    DUI:Set("ActionBars", "look.back", true)
    local win = DUI.Win.New({ name = "DaylightUISomeWindow", w = 300, h = 200 })
    DUI.Win.Lines(win, 40)
    DUI.Win.Repaint(win)
    win:Show()
    stub.RunTimers()
    local asked, drawn = {}, 0
    local why, redraw, paint = ns.Shells.Why, ns.Render.Redraw, ns.Render.Paint
    ns.Shells.Why = function(s) asked[s] = true return why(s) end
    ns.Render.Paint = function(r, ...)
        if r == win.topLine or r == win.rule then drawn = drawn + 1 end
        return paint(r, ...)
    end
    ns.Render.Redraw = function(...) drawn = drawn + 1 return redraw(...) end
    ns.Daylight.SetOwn("druidBars.enabled", true)
    stub.RunTimers()
    T.eq(next(asked), nil, "druid bars: no box asked")
    ns.Shells.Stale("actionbars")
    stub.RunTimers()
    T.truthy(next(asked), "action bars: some asked")
    for s in pairs(asked) do T.truthy(ns.Daylight.Shells.BarPanel(s:GetParent()), "only a bar's background") end
    T.eq(drawn, 0, "no line drawn or put back")
    R.set(ns, "bodyAlpha", 0.5)
    T.eq(drawn, 0, "nor for a setting of another layer")
    R.set(ns, "ruleAlpha", 0.9)
    T.truthy(drawn > 0, "the rule's own setting draws it")
    ns.Shells.Why, ns.Render.Paint, ns.Render.Redraw = why, paint, redraw
    print(("    %d boxes, an unrelated module's switch: the boxes' share %d Lua instructions"):format(#ns.Daylight.Shells.All(), (W.cost(function()
        ns.Shells.Stale("druidBars")
        stub.RunTimers()
    end))))
    R.noErrors()
end)
