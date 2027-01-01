local stub = require("stub")

-- The V2 bar texts' color (D9): Solid by default (Player.SolidInk: the percent white, the name and the
-- amount in the comic look's text ink, the class label in 027's highlight),
-- the same at every health on any fill; a picked Solid color; Gradient from the bar's pair or
-- the player's two colors, drawn by a twin string over the text (Render.TextGradient); stored
-- "neutral", "custom" and "class" keeping their meaning, and an "auto" from the withdrawn
-- automatic ink reading as Solid; Porcelain unchanged.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "SHAMAN", isPlayer = true, health = o.health or 3900,
        maxHealth = o.maxHealth or 3900, pct = o.pct or 100, mana = 500, maxMana = 500, powerType = 0,
        powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if o.arch then ns.Player.Set("architecture", o.arch) end
    if o.set then
        for k, v in pairs(o.set) do ns.Player.Set(k, v) end
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function near3(a, b)
    for i = 1, 3 do if math.abs(stub.Plain(a[i]) - b[i]) > 1e-6 then return false end end
    return true
end

local function ink(fs) return { fs:GetTextColor() } end

local function health(pct)
    stub.units.player.pct = pct
    stub.units.player.health = math.floor(3900 * pct / 100)
    stub.FireEvent("UNIT_HEALTH", "player")
end

local BAR = { "name", "amount", "percent" }

-- Every text defaults to Solid. Class (dark) (docs/tasks/text-classdark.yaml) is a choice.
local DEFAULT_SOURCE = { name = "neutral", amount = "neutral", percent = "neutral", classLabel = "neutral" }

T.test("v2 color: the bar texts keep their default ink at every health, on a light and a dark fill", function()
    do
        for _, class in ipairs({ "PRIEST", "SHAMAN" }) do
            local _, ns = load({ unit = { class = class } })
            local P, f, R, S = ns.Player, ns.Player.Frame(), ns.Style.R1, ns.Style
            local want = { name = S.COMIC.text, amount = S.COMIC.white, percent = S.COMIC.white }
            P.Set("showClassLabel", true)
            for _, name in ipairs({ "name", "amount", "percent", "classLabel" }) do
                T.eq(P.Settings()[name .. ".source"], DEFAULT_SOURCE[name], class .. ": " .. name .. "'s default")
            end
            for _, pct in ipairs({ 100, 50, 10 }) do
                health(pct)
                for _, name in ipairs(BAR) do
                    T.truthy(near3(ink(f.text[name]), want[name]), class .. " " .. pct .. ": " .. name .. "'s ink")
                    T.falsy(ns.Render.TextGradientState(f.text[name]).on, name .. ": no gradient")
                end
                T.truthy(near3(ink(f.text.classLabel), R.highlight[class]), class .. " " .. pct .. ": the label's highlight")
            end
            T.eq(#stub.errors, 0)
        end
    end
end)

T.test("v2 color: a picked Solid color wins, and its reset gives the default", function()
    local _, ns = load({ unit = { class = "PRIEST" } })
    local P, f, C = ns.Player, ns.Player.Frame(), ns.Style.COMIC
    T.truthy(P.Set("percent.custom", { 1, 0, 0 }))
    T.truthy(P.Set("percent.source", "custom"))
    T.truthy(near3(ink(f.text.percent), { 1, 0, 0 }), "the picked color")
    health(20)
    T.truthy(near3(ink(f.text.percent), { 1, 0, 0 }), "at any health")
    P.Reset("percent.source")
    T.truthy(near3(ink(f.text.percent), C.white), "reset: white")
    local S = ns.Style
    T.truthy(P.Set("percent.source", "classdark"))
    T.truthy(near3(ink(f.text.percent), S.DarkInk(S.M028.classes.PRIEST[2], S.TEXT_DARK.darkness)), "Class (dark), a choice")
    T.truthy(P.Set("name.custom", { 1, 0, 0 }))
    T.truthy(P.Set("name.source", "custom"))
    P.Reset("name.source")
    T.truthy(near3(ink(f.text.name), C.text), "the name's reset: the text ink")
end)

T.test("v2 color: stored neutral, custom and class keep their meaning; a stored auto reads as Solid", function()
    local _, ns = load({ unit = { class = "MAGE" }, set = { ["name.source"] = "neutral", ["amount.source"] = "custom",
        ["amount.custom"] = { 0, 1, 0 }, ["percent.source"] = "class" } })
    local f, R, M = ns.Player.Frame(), ns.Style.R1, ns.Style.M028
    T.truthy(near3(ink(f.text.name), ns.Style.COMIC.text), "neutral: Solid at its default")
    T.falsy(ns.Player.Set("name.source", "auto"), "auto is no longer a choice")
    ns.Player.Settings()["classLabel.source"] = "auto"
    ns.Player.Set("showClassLabel", true)
    T.truthy(near3(ink(f.text.classLabel), R.highlight.MAGE), "a stored auto: Solid at the default")
    T.truthy(near3(ink(f.text.amount), { 0, 1, 0 }), "custom: Solid at the stored color")
    local s = ns.Render.TextGradientState(f.text.percent)
    T.truthy(s.on, "class: Gradient")
    T.truthy(near3(ink(f.text.percent), M.classes.MAGE[2]), "the text in the pair's end")
    T.truthy(near3(ink(s.top), M.classes.MAGE[1]), "its twin in the pair's start")
end)

T.test("v2 color: Gradient follows the class pair, the player's own pair, then its own two colors", function()
    local _, ns = load({ unit = { class = "DRUID" }, set = { ["rail.on"] = false, showName = true } })
    local P, f, M = ns.Player, ns.Player.Frame(), ns.Style.M028
    T.truthy(P.Set("name.source", "class"))
    local fs = f.text.name
    local top = ns.Render.TextGradientState(fs).top
    T.truthy(near3(ink(top), M.classes.DRUID[1]) and near3(ink(fs), M.classes.DRUID[2]), "the class pair, start to end")
    T.truthy(top:IsShown(), "the twin shows")
    T.truthy(P.Set("health.source", "custom"))
    T.truthy(P.Set("health.custom", { 0.2, 0.4, 0.6 }))
    T.truthy(P.Set("health.custom2", { 0.6, 0.4, 0.2 }))
    T.truthy(near3(ink(top), { 0.2, 0.4, 0.6 }) and near3(ink(fs), { 0.6, 0.4, 0.2 }), "the player's own pair")
    T.truthy(P.Set("name.from", { 1, 0, 0 }))
    T.truthy(P.Set("name.to", { 0, 0, 1 }))
    T.truthy(near3(ink(top), { 1, 0, 0 }) and near3(ink(fs), { 0, 0, 1 }), "its own two colors")
    P.Reset("name.from")
    T.truthy(near3(ink(top), { 0.2, 0.4, 0.6 }), "the start reset follows the pair again")
    P.Reset("name.to")
    T.truthy(near3(ink(fs), { 0.6, 0.4, 0.2 }), "the end too")
    P.Reset("name.source")
    T.falsy(top:IsShown(), "Solid again: the twin hides")
    T.truthy(near3(ink(fs), ns.Style.COMIC.text), "the text ink")
    T.eq(#stub.errors, 0)
end)

-- The twin takes every call that shapes the text, so both draw the same glyphs in one place.
local function inStep(ns, fs, what)
    local top = ns.Render.TextGradientState(fs).top
    T.eq(stub.Text(top), stub.Text(fs), what .. ": the same text")
    local _, a = fs:GetFont()
    local _, b = top:GetFont()
    T.eq(stub.Plain(a), stub.Plain(b), what .. ": the same size")
    local p1, r1, q1, x1, y1 = fs:GetPoint(1)
    local p2, r2, q2, x2, y2 = top:GetPoint(1)
    local P = stub.Plain
    T.eq(table.concat({ p1, q1, P(x1), P(y1) }, ","), table.concat({ p2, q2, P(x2), P(y2) }, ","), what .. ": the same point")
    T.truthy(r1 == r2, what .. ": on the same frame")
    T.eq(fs:GetJustifyH(), top:GetJustifyH(), what .. ": the same justification")
    T.eq(fs:IsShown(), top:IsShown(), what .. ": shown together")
    T.eq((top.__shadowOffset or { 0 })[1], 0, what .. ": the twin casts no shadow")
end

T.test("v2 color: the twin stays in step through font, size, place, alignment and visibility", function()
    local _, ns = load({ unit = { class = "HUNTER" } })
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("percent.shadow", true))
    for _, name in ipairs(BAR) do T.truthy(P.Set(name .. ".source", "class")) end
    for _, name in ipairs(BAR) do inStep(ns, f.text[name], name) end
    T.truthy(f.text.percent.__shadowOffset[1] ~= 0, "the percent keeps its shadow")
    T.truthy(P.Set("amount.size", 14))
    T.truthy(P.Set("amount.align", "LEFT"))
    T.truthy(P.Set("amount.x", 12))
    T.truthy(P.Set("amount.y", -4))
    T.truthy(P.Set("amount.outline", "OUTLINE"))
    T.truthy(P.Set("name.font", P.Settings()["percent.font"]))
    for _, name in ipairs(BAR) do inStep(ns, f.text[name], name .. " after changes") end
    T.truthy(P.Set("showPercent", false))
    T.falsy(ns.Render.TextGradientState(f.text.percent).top:IsShown(), "a hidden percent hides its twin")
    T.truthy(P.Set("showName", false))
    T.falsy(ns.Render.TextGradientState(f.text.name).top:IsShown(), "a hidden name too")
    T.eq(#stub.errors, 0)
end)

T.test("v2 color: the class label's twin hides when the label runs into the amount", function()
    local _, ns = load({ unit = { class = "WARLOCK", name = "Pinnochiopinnochio" } })
    local P, f = ns.Player, ns.Player.Frame()
    f.text.amount.GetText = function(self) return stub.Text(self) end
    T.truthy(P.Set("showClassLabel", true))
    T.truthy(P.Set("classLabel.source", "class"))
    local fs = f.text.classLabel
    inStep(ns, fs, "the label")
    T.truthy(P.Set("classLabel.x", 200))
    T.falsy(fs:IsShown(), "hidden where it meets the amount")
    T.falsy(ns.Render.TextGradientState(fs).top:IsShown(), "its twin too")
end)

T.test("v2 color: opacity and hide at full health reach the twin", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local _, ns = load({ unit = { class = "MAGE" } })
        local P, f = ns.Player, ns.Player.Frame()
        T.truthy(P.Set("percent.source", "class"))
        T.truthy(P.Set("percent.alpha", 0.5))
        stub.FireEvent("UNIT_HEALTH", "player")
        local top = ns.Render.TextGradientState(f.text.percent).top
        T.near(stub.Plain(top:GetAlpha()), 0.5, 1e-6, "the twin at the percent's opacity")
        T.truthy(P.Set("hideFullHealth", true))
        stub.FireEvent("UNIT_HEALTH", "player")
        T.eq(stub.Plain(f.text.percent:GetAlpha()), stub.Plain(top:GetAlpha()), "hidden at full with it")
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

-- The fade counts characters: a plain text as set, a secret one over its widest form.
T.test("v2 color: a secret amount and percent take the gradient without being read", function()
    local _, ns = load({ unit = { class = "PALADIN" } })
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("healthText", "fullmax"))
    T.truthy(P.Set("amount.source", "class"))
    T.truthy(P.Set("percent.source", "class"))
    local a, p = ns.Render.TextGradientState(f.text.amount), ns.Render.TextGradientState(f.text.percent)
    T.eq(stub.Text(f.text.amount), "3,900 / 3,900")
    T.eq(a.n, 13, "a plain amount fades over its 13 characters")
    T.eq(p.n, 4, "a plain 100% over 4")
    stub.EnterCombat()
    stub.units.player.health = stub.Secret(1950)
    stub.units.player.pct = stub.Secret(50)
    stub.FireEvent("UNIT_HEALTH", "player")
    a, p = ns.Render.TextGradientState(f.text.amount), ns.Render.TextGradientState(f.text.percent)
    T.eq(type(f.text.amount.__text), "table", "the amount's string is secret")
    T.eq(stub.Text(a.top), stub.Text(f.text.amount), "the twin shows the same secret text")
    T.eq(stub.Text(p.top), stub.Text(f.text.percent), "and the percent's")
    T.eq(a.count, nil, "the secret text is not counted")
    T.truthy(issecretvalue(UnitHealthMax("player")), "the fake game hides maximum health in a fight")
    T.eq(a.n, 13, "the amount fades over its widest form, the last plain maximum health in full")
    T.eq(p.n, 4, "the percent over 100%")
    T.eq(stub.secretArgErrors or 0, 0, "no secret refused")
    T.eq(#stub.errors, 0)
    stub.LeaveCombat()
    T.truthy(P.Set("percentSign", false))
    T.eq(ns.Render.TextGradientState(f.text.percent).span, 3, "without the sign: 100")
end)

T.test("v2 color: Porcelain keeps its sources and colors, with no twin shown", function()
    local _, ns = load({ unit = { class = "MAGE" }, arch = "porcelain" })
    local P, f, S = ns.Player, ns.Player.Frame(), ns.Style
    T.eq(P.Settings()["percent.source"], "neutral")
    T.eq(P.Settings()["classLabel.source"], "class")
    T.truthy(P.Set("percent.source", "class"))
    T.truthy(near3(ink(f.text.percent), S.ClassTextColor("MAGE")), "Class color is the class text color")
    T.falsy(ns.Render.TextGradientState(f.text.percent).on, "no gradient")
    T.truthy(P.Set("amount.source", "neutral"))
    T.truthy(near3(ink(f.text.amount), S.READOUT.muted), "the amount stays muted")
end)

-- == The settings page ==

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function find(ns, label)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    stub.RunTimers()
    win = ns.Workspace.Window()
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

T.test("v2 color page: Solid and Gradient, with the pickers each choice needs", function()
    local _, ns = load({ unit = { class = "ROGUE" } })
    local P, C, M, WP = ns.Player, ns.Style.COMIC, ns.Style.M028, ns.WorkspacePlayer
    WP.SelectText("percent")
    local drop = find(ns, "Text color")
    T.truthy(drop, "the dropdown")
    local labels = {}
    for _, c in ipairs(drop.o.choices()) do labels[#labels + 1] = c[2] end
    T.eq(table.concat(labels, ","), "Solid color,Gradient,Class (dark)", "three, in this order")
    T.eq(drop.o.get(), "custom", "an untouched percent shows Solid")
    drop.o.set("classdark")
    T.eq(drop.o.get(), "classdark", "Class (dark) picked")
    drop.o.set("custom")
    T.eq(P.Settings()["percent.source"], "neutral", "Solid at its default")
    T.eq(drop.o.get(), "custom", "shown as Solid")
    local solid = find(ns, "Solid color")
    T.truthy(solid, "the Solid picker")
    T.truthy(near3(solid.o.get(), C.white), "its default is white")
    T.truthy(solid.o.reset.isDefault(), "at its default")
    T.truthy(solid.o.disabled and not solid.o.disabled(), "live")
    local fin = find(ns, "Gradient end")
    T.truthy(fin.o.disabled(), "the end picker is off under Solid")

    ns.Controls.Set(solid, { 0.5, 0.25, 1 })
    T.eq(P.Settings()["percent.source"], "custom", "a picked color stores custom")
    T.truthy(near3(ns.Player.Frame().text.percent:GetTextColor() and { ns.Player.Frame().text.percent:GetTextColor() },
        { 0.5, 0.25, 1 }), "and wins")
    T.eq(drop.o.get(), "custom", "still Solid")
    solid.o.reset.run()
    T.eq(rawget(P.Settings(), "percent.source"), nil, "reset: untouched")
    T.truthy(near3(solid.o.get(), C.white), "back to white")

    drop.o.set("class")
    local start = find(ns, "Gradient start")
    T.truthy(start, "Gradient shows its start")
    fin = find(ns, "Gradient end")
    T.falsy(fin.o.disabled(), "and its end")
    T.truthy(near3(start.o.get(), M.classes.ROGUE[1]) and near3(fin.o.get(), M.classes.ROGUE[2]), "following the pair")
    ns.Controls.Set(start, { 1, 0, 0 })
    ns.Controls.Set(fin, { 0, 0, 1 })
    T.falsy(start.o.reset.isDefault() or fin.o.reset.isDefault(), "both show a reset")
    start.o.reset.run()
    fin.o.reset.run()
    T.truthy(start.o.reset.isDefault() and fin.o.reset.isDefault(), "both reset")
    T.truthy(near3(start.o.get(), M.classes.ROGUE[1]), "back to the pair")

    drop.o.set("custom")
    T.eq(P.Settings()["percent.source"], "neutral", "Solid with no picked color: its default")
    T.truthy(P.Set("percent.custom", { 0, 1, 0 }))
    drop.o.set("class")
    drop.o.set("custom")
    T.eq(P.Settings()["percent.source"], "custom", "Solid with a picked color: that color")
    T.eq(type(drop.o.desc), "function", "the dropdown explains the choices")
    T.truthy(drop.o.desc():find("Gradient"), "under V2")

    P.Set("architecture", "porcelain")
    labels = {}
    for _, c in ipairs(drop.o.choices()) do labels[#labels + 1] = c[2] end
    T.eq(table.concat(labels, ","), "Default,Class color,Custom color", "Porcelain keeps its choices")
    T.truthy(find(ns, "Custom text color"), "and its picker")
    ns.Workspace.Close()
end)
