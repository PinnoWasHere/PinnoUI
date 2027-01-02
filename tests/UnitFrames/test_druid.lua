local stub = require("stub")
require("former_look").Use()

-- PenUltimate UI's druid form bars (PenUltimateUI/UnitFrames/Druid.lua, Study 042-B A; docs/tasks/p2-druid.yaml) on
-- Daylight UI's real druid form bars: the switch, the dressing of every shown row after each of
-- Daylight UI's layouts, the model left whole (rows, values, Furor's part, texts, secret Energy),
-- every layout, and the restore.

local function furor(rank)
    _G.C_ClassTalents = { GetActiveConfigID = function() return 7 end }
    _G.C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 1 } } end,
        GetTreeNodes = function() return { 100, 101 } end,
        GetNodeInfo = function(_, id) return { entryIDs = { id }, activeRank = id == 101 and rank or 1 } end,
        GetEntryInfo = function(_, id) return { definitionID = id } end,
        GetDefinitionInfo = function(id) return { spellID = id == 101 and 17056 or 5570 } end,
    }
end

-- A druid with Daylight UI's form bars on, in caster form unless powerType says otherwise.
local function load(opts)
    opts = opts or {}
    local DUI, ns, UF = stub.LoadPlugin({ module = true, before = function()
        stub.SetScreen(2560, 1440, 0.64)
        stub.units.player = { name = "Leafy", isPlayer = true, class = "DRUID",
            powerType = opts.powerType or 0, powerToken = opts.powerToken or "MANA",
            mana = 800, maxMana = 1000, power = opts.power or 0, maxPower = 100 }
        stub.knownSpells[5487] = true
        stub.knownSpells[768] = true
        furor(opts.furor or 2)
    end })
    stub.RunTimers()
    DUI:Set("UnitFrames", "druid.enabled", true)
    -- Over the frame's right half the rows have their own size; hung under it their width comes
    -- from anchors, which this fake game does not resolve.
    DUI:Set("UnitFrames", "druid.layout", opts.layout or "over")
    stub.RunTimers()
    -- druidBars ships on; a test builds its own fixture starting undressed, unless it asks to see
    -- the real default (opts.natural).
    if not opts.natural then
        ns.mod.db.druidBars.enabled = false
        ns.Druid.Apply()
        stub.RunTimers()
    end
    return DUI, ns, UF
end

local function errors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function set(ns, key, v)
    ns.mod.db.druidBars[key] = v
    ns.Druid.Apply()
    stub.RunTimers()
end

local function shift(token)
    local ids = { MANA = 0, RAGE = 1, ENERGY = 3 }
    stub.units.player.powerType, stub.units.player.powerToken = ids[token], token
    stub.FireEvent("UPDATE_SHAPESHIFT_FORM")
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    stub.RunTimers()
end

local function rows(UF) return UF.DruidBars.Rows() end

local function row(UF, key)
    for _, r in ipairs(rows(UF)) do if r.power.key == key then return r end end
end

local function shellShown(DUI, r) return DUI.Style.GetShell(r):IsShown() end

-- What Daylight UI's model shows on a row: on, values, Furor's part, texts, the secret pieces.
local function model(r)
    local m = { on = r.on, value = r.bar:GetValue(), min = select(1, r.bar:GetMinMaxValues()),
        max = select(2, r.bar:GetMinMaxValues()), faint = r.faint:IsShown(), faintValue = r.faint:GetValue(),
        label = r.label:GetText(), text = r.value:GetText(), reverse = r.bar:GetReverseFill() }
    if r.secret then m.secret = r.secret:IsShown() end
    return m
end

local function models(UF)
    local out = {}
    for _, r in ipairs(rows(UF)) do out[r.power.key] = model(r) end
    return out
end

-- Daylight UI's own look on a row: the shell, the empty part, the fill's alpha and color.
local function look(DUI, r)
    local fill = r.bar:GetStatusBarTexture()
    local back = DUI.Style.BarBack(r.bar)
    return { shell = shellShown(DUI, r), back = back:IsShown(), fillAlpha = fill:GetAlpha(),
        fill = { r.bar:GetStatusBarColor() }, backColor = { back:GetVertexColor() } }
end

-- The shell row r stands in: the one its stack's head row draws.
local function shellOf(ns, r)
    local cells = ns.Druid.Cells()
    return cells[cells[r].group.head].stack
end

local function dressed(ns, r)
    local c = ns.Druid.Cells()[r]
    return c ~= nil and c.shown == true and c.frame:IsShown() and c.bar.face:IsShown()
end

T.test("druid bars: on by default; off dresses nothing", function()
    local DUI, ns, UF = load({ natural = true })
    T.eq(ns.DEFAULTS.druidBars.enabled, true, "on by default")
    set(ns, "enabled", false)
    stub.RunTimers()
    T.eq(ns.Druid.State(), "off")
    -- druidBars ships on, so login's own cell (from load({natural=true})) still sits in the
    -- table, released rather than gone; nothing in it may be dressed.
    for _, c in pairs(ns.Druid.Cells()) do T.falsy(c.shown, "no cell dressed") end
    for _, r in ipairs(rows(UF)) do
        if r.on then T.truthy(shellShown(DUI, r), r.power.key .. ": Daylight UI's shell") end
    end
    errors()
end)

T.test("druid bars: a never-chosen profile picks up the new default; an explicit off from before stays off", function()
    local _, ns = load({ natural = true })
    T.truthy(ns.IsOn("druidBars.enabled"), "a profile that never wrote the key reads the new default")
    T.eq(ns.Druid.State(), "on")

    local _, ns2 = load({ natural = true })
    ns2.mod.db.druidBars.enabled = false
    ns2.Druid.Apply()
    T.falsy(ns2.IsOn("druidBars.enabled"), "an explicit earlier off is not overridden")
    T.eq(ns2.Druid.State(), "off")
end)

T.test("druid bars: on dresses every shown row, in one leaning shell, the faces on the fill", function()
    local DUI, ns, UF = load()
    T.truthy(row(UF, "rage").on and row(UF, "energy").on, "fixture: a caster's rage and energy rows")
    local S = ns.Style.DRUID
    ns.mod.db.druidBars.edgeSize = S.edgeSize
    local function low() return select(5, row(UF, "energy"):GetPoint(1)) + _G.DaylightUIDruidBars:GetHeight() end
    local was = low()
    set(ns, "enabled", true)
    T.eq(ns.Druid.State(), "on")
    local n, shellsSeen = 0, {}
    for _, r in ipairs(rows(UF)) do
        if r.on then
            n = n + 1
            T.truthy(dressed(ns, r), r.power.key .. " dressed")
            T.falsy(shellShown(DUI, r), "Daylight UI's shell hidden")
            T.falsy(DUI.Style.BarBack(r.bar):IsShown(), "Daylight UI's empty part hidden")
            T.eq(r.bar:GetStatusBarTexture():GetAlpha(), 0, "Daylight UI's fill under the face")
            local c = ns.Druid.Cells()[r]
            local face = c.bar.face
            local p1, rel1 = face:GetPoint(1)
            local p2, rel2 = face:GetPoint(2)
            T.eq(rel1, r.bar:GetStatusBarTexture(), "the face follows the fill: " .. tostring(p1))
            T.eq(rel2, r.bar:GetStatusBarTexture(), tostring(p2))
            T.truthy(c.bar.hatch:IsShown(), "the engraved texture")
            local hc = { c.bar.hatch:GetVertexColor() }
            T.near(hc[4], ns.DEFAULTS.druidBars.hatchAlpha, 1e-6)
            T.eq(c.frame:GetParent(), r, "the shell fades and hides with the row")
            shellsSeen[shellOf(ns, r)] = true
        end
    end
    T.eq(n, 2)
    local shell = next(shellsSeen)
    T.isnil(next(shellsSeen, shell), "one shell round both rows")
    T.truthy(shell.box:IsShown() and shell.seams[1]:IsShown(), "with a seam between them")
    local span = ns.Druid.Cells()[row(UF, "energy")].span
    T.eq(span[1] - ns.Druid.Cells()[row(UF, "rage")].span[2], ns.Geometry.Snap(2 / ns.Geometry.Px(row(UF, "rage"), 1)), "as wide as Daylight UI's spacing")
    T.near(low(), was, 1, "the lowest row stays on the frame")
    T.near(shell.housing.last.cut / shell.housing.last.h, S.lean, 1e-6, "its end leaning")
    T.near(shell.housing.last.tail.cut, shell.housing.last.cut, 1e-6, "and the other as far")
    errors()
end)

T.test("druid bars: every form and the model stay Daylight UI's, value for value", function()
    local DUI, ns, UF = load({ furor = 2 })
    local before = {}
    for _, token in ipairs({ "ENERGY", "RAGE", "MANA" }) do
        shift(token)
        before[token] = models(UF)
    end
    set(ns, "enabled", true)
    for _, token in ipairs({ "ENERGY", "RAGE", "MANA" }) do
        shift(token)
        T.deq(models(UF), before[token], token .. ": the same rows, values, Furor's part and texts")
        for _, r in ipairs(rows(UF)) do
            if r.on then T.truthy(dressed(ns, r), token .. ": " .. r.power.key .. " dressed after the shift") end
        end
    end
    shift("ENERGY")
    T.truthy(row(UF, "mana").on, "a cat: mana in a form")
    T.truthy(dressed(ns, row(UF, "mana")), "the mana row dressed")
    errors()
end)

T.test("druid bars: under, over, pills, detached, reversed and grown up are all dressed", function()
    local DUI, ns, UF = load()
    set(ns, "enabled", true)
    local cases = {
        { "druid.layout", "over" }, { "druid.layout", "pills" }, { "druid.layout", "under" },
        { "druid.attach", false }, { "druid.reverseFill", true }, { "druid.growUp", true },
    }
    for _, case in ipairs(cases) do
        DUI:Set("UnitFrames", case[1], case[2])
        stub.RunTimers()
        local seen = 0
        for _, r in ipairs(rows(UF)) do
            if r.on then
                seen = seen + 1
                T.truthy(dressed(ns, r), case[1] .. "=" .. tostring(case[2]) .. ": " .. r.power.key)
                local c = ns.Druid.Cells()[r]
                T.truthy(c.group and c.span, "it has a place in a shell")
            end
        end
        T.truthy(seen > 0, case[1])
    end
    errors()
end)

T.test("druid bars: secret Energy in a fight is dressed with no math on a secret", function()
    local DUI, ns, UF = load({ powerType = 3, powerToken = "ENERGY", power = 50, furor = 3 })
    set(ns, "enabled", true)
    stub.EnterCombat()
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    shift("MANA")
    local r = row(UF, "energy")
    T.truthy(r.secret:IsShown(), "fixture: drawn from the secret")
    local c = ns.Druid.Cells()[r]
    T.truthy(c.sbase and c.sbase.face:IsShown(), "the secret base dressed")
    T.eq(r.sbase:GetStatusBarTexture():GetAlpha(), 0)
    local p = ns.Druid.Pair("energy")
    -- The fake game keeps a color texture's color as __color.
    local g = rawget(r.sgain, "__color")
    T.near(g[1], p[2][1], 1e-6, "the time's gain in the pair's end color")
    stub.Advance(1)
    stub.RunTickers()
    errors()
end)

T.test("druid bars: settings repaint; Custom edge and colors reach the rows", function()
    local DUI, ns, UF = load()
    set(ns, "enabled", true)
    local r = row(UF, "rage")
    local c = ns.Druid.Cells()[r]
    local function last() return shellOf(ns, r).housing.last end
    T.deq(last().border.color, ns.Druid.Pair(c.group.head.power.key)[1], "the edge in the start color of the shell's top row")
    set(ns, "edgeSource", "custom")
    set(ns, "edgeColor", { 0.1, 0.2, 0.3 })
    T.deq(last().border.color, { 0.1, 0.2, 0.3 })
    set(ns, "rageStart", { 0.5, 0.6, 0.7 })
    T.deq(ns.Druid.Pair("rage")[1], { 0.5, 0.6, 0.7 })
    set(ns, "lean", 0)
    T.eq(last().cut, 0, "upright")
    set(ns, "glowAlpha", 0.5)
    T.eq(last().glow.alpha, 0.5)
    errors()
end)

T.test("druid bars: off gives every row back exactly as Daylight UI drew it", function()
    local DUI, ns, UF = load()
    local function looks()
        local out = {}
        for _, r in ipairs(rows(UF)) do if r.on then out[r.power.key] = look(DUI, r) end end
        return out
    end
    local before, beforeModel = looks(), models(UF)
    set(ns, "enabled", true)
    set(ns, "enabled", false)
    T.eq(ns.Druid.State(), "off")
    T.deq(looks(), before, "shell, empty part and fill as before")
    T.deq(models(UF), beforeModel)
    for r, c in pairs(ns.Druid.Cells()) do
        T.falsy(c.frame:IsShown(), r.power.key .. ": the housing hidden")
        T.falsy(c.bar.face:IsShown(), "the face hidden")
    end
    -- PenUltimate UI off as a whole does the same.
    set(ns, "enabled", true)
    ns.mod.db.enabled = false
    ns.Druid.Apply()
    stub.RunTimers()
    T.deq(looks(), before)
    errors()
end)

-- A value control c can take that differs from its current one.
local function another(c)
    local o = c.o
    local v = o.get and o.get()
    if o.choices then
        for _, ch in ipairs(o.choices()) do if ch[1] ~= v then return ch[1] end end
        return nil
    end
    if type(v) == "boolean" then return not v end
    if type(v) == "table" then return { 0.25, 0.5, 0.75 } end
    if type(v) == "number" and o.min and o.max then return v == o.max and o.min or o.max end
    return nil
end

T.test("druid bars: with PenUltimate UI's Player off, the page's Look section writes each druidBars key, repaints and resets", function()
    local DUI, ns, UF = load()
    set(ns, "enabled", true)                        -- off, the section shows Daylight UI's own rows
    ns.Workspace.Open("druidbars")
    local win = ns.Workspace.Window()
    local function offered(label)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.o and c.o.label == label and c.o.hidden then return not c.o.hidden() end
            end
        end
    end
    local tab
    for i, b in ipairs(T.sections(win)) do if b.text:GetText() == "Look" then tab = b end end
    T.truthy(tab, "the page is there with the Player off")
    tab:GetScript("OnClick")(tab)
    win = ns.Workspace.Window()
    for _, layer in ipairs({ { "hatchAlpha", "Texture color" }, { "glowAlpha", "Glow softness" }, { "shadowAlpha", "Shadow color" } }) do
        set(ns, layer[1], 0)
        T.eq(offered(layer[2]), false, layer[2] .. " waits for its layer")
        set(ns, layer[1], 0.5)
        T.eq(offered(layer[2]), true, layer[2] .. " comes with it")
    end
    ns.Workspace.Refresh()
    stub.RunTimers()
    local before = {}
    for k, v in pairs(ns.mod.db.druidBars) do before[k] = v end
    local tried, keys = 0, {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local o = type(c) == "table" and c.o
            if o and c.frame:IsVisible() and o.reset and o.set and o.get and not (o.label or ""):find("faint part") then
                if o.disabled and o.disabled() then
                    ns.mod.db.druidBars.edgeSource = "custom"
                end
                local v = another(c)
                if v ~= nil and not (o.disabled and o.disabled()) then
                    local was = {}
                    for k, x in pairs(ns.mod.db.druidBars) do was[k] = x end
                    ns.Controls.Set(c, v)
                    stub.RunTimers()
                    local changed
                    for k, x in pairs(ns.mod.db.druidBars) do
                        if type(x) == "table" and type(was[k]) == "table" then
                            if x[1] ~= was[k][1] or x[2] ~= was[k][2] or x[3] ~= was[k][3] then changed = k end
                        elseif x ~= was[k] then
                            changed = k
                        end
                    end
                    T.truthy(changed, "a control wrote a druidBars key")
                    keys[changed] = true
                    T.falsy(o.reset.isDefault(), changed .. " shows its reset")
                    o.reset.run()
                    stub.RunTimers()
                    T.truthy(o.reset.isDefault(), changed .. " reset")
                    tried = tried + 1
                end
                ns.mod.db.druidBars.edgeSource = before.edgeSource
                for _, key in ipairs({ "hatchAlpha", "glowAlpha", "shadowAlpha" }) do ns.mod.db.druidBars[key] = before[key] end
                ns.Workspace.Refresh()
            end
        end
    end
    ns.Workspace.Close()
    local n = 0
    for _ in pairs(keys) do n = n + 1 end
    T.truthy(n >= 24, "controls tried: " .. tried .. ", keys " .. n)
    for k, v in pairs(ns.DEFAULTS.druidBars) do
        if k ~= "enabled" then T.truthy(keys[k], "a control for " .. k) end
    end
    errors()
end)

T.test("druid bars: Daylight UI's bars off, or another class, leaves nothing to dress", function()
    local DUI, ns, UF = load()
    set(ns, "enabled", true)
    DUI:Set("UnitFrames", "druid.enabled", false)
    stub.RunTimers()
    T.falsy(_G.DaylightUIDruidBars:IsShown())
    DUI:Set("UnitFrames", "druid.enabled", true)
    stub.RunTimers()
    T.truthy(dressed(ns, row(UF, "rage")), "dressed again when they come back")
    errors()
end)

-- The Player's nested mana (Player.Nested) and Daylight UI's mana row: the strip stands down while
-- the row shows (Bars.ShowsMana, the signal Daylight UI's own thin strip follows) and comes back,
-- at the same split, when the row goes. PenUltimate UI's dressing on or off makes no difference.

local function withPlayer(opts)
    local DUI, ns, UF = load(opts)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    stub.RunTimers()
    return DUI, ns, UF, ns.Player.Frame()
end

-- The power strip's place and size, the split's top, the track and the material's height.
local function region(f)
    local out = { f.power:GetHeight(), f.power:GetWidth(), f.powerTop, tostring(f.track:IsShown()),
        f.powerMat and f.powerMat.h or "-" }
    for i = 1, f.power:GetNumPoints() do
        local p, rel, rp, x, y = f.power:GetPoint(i)
        out[#out + 1] = table.concat({ p, tostring(rel), rp, x, y }, ",")
    end
    return table.concat(out, "|")
end

local function mana(DUI, on)
    DUI:Set("UnitFrames", "druid.showMana", on)
    stub.RunTimers()
end

local function nestedCase(dressing)
    local DUI, ns, UF, f = withPlayer()
    if dressing then set(ns, "enabled", true) end
    mana(DUI, false)
    shift("RAGE")
    T.falsy(UF.DruidBars.ShowsMana(), "fixture: no mana row")
    T.truthy(f.mana:IsShown(), "bear form, no mana row: the nested mana")
    T.eq(f.powerTop, (ns.Player.Nested(f.pg.P)), "the strip above the nested mana")
    local nested = region(f)

    mana(DUI, true)
    T.truthy(UF.DruidBars.ShowsMana(), "fixture: Daylight UI's mana row shows")
    T.falsy(f.mana:IsShown(), "the nested mana stands down for the mana row")
    T.eq(f.powerTop, f.pg.P, "the strip whole")
    local whole = region(f)

    mana(DUI, false)
    T.truthy(f.mana:IsShown(), "the row gone: the nested mana back")
    T.eq(region(f), nested, "the split exactly as before")
    mana(DUI, true)
    T.eq(region(f), whole, "the whole strip exactly as before")

    DUI:Set("UnitFrames", "druid.enabled", false)
    stub.RunTimers()
    T.truthy(f.mana:IsShown(), "Daylight UI's bars off: the nested mana back")
    T.eq(region(f), nested)
    DUI:Set("UnitFrames", "druid.enabled", true)
    stub.RunTimers()
    T.falsy(f.mana:IsShown(), "bars on again: it stands down")

    shift("MANA")
    T.falsy(f.mana:IsShown(), "caster form: no nested mana")
    T.eq(f.powerTop, f.pg.P)
    shift("ENERGY")
    T.falsy(f.mana:IsShown(), "cat form with the mana row: none")
    errors()
end

T.test("druid bars: the Player's nested mana stands down while Daylight UI's mana row shows", function()
    nestedCase(false)
end)

T.test("druid bars: the nested mana follows the mana row with PenUltimate UI's dressing on too", function()
    nestedCase(true)
end)

T.test("druid bars: the nested mana follows Daylight UI's own layout, with no event of PenUltimate UI's", function()
    local DUI, _, UF, f = withPlayer()
    shift("RAGE")
    T.falsy(f.mana:IsShown(), "fixture: stood down for the mana row")
    local cfg = DUI:Get("UnitFrames", "druid")
    cfg.showMana = false
    UF.DruidBars.Update()
    T.falsy(UF.DruidBars.ShowsMana(), "fixture: Daylight UI laid the row away")
    T.truthy(f.mana:IsShown(), "the nested mana back after Daylight UI's layout alone")
    cfg.showMana = true
    UF.DruidBars.Update()
    T.falsy(f.mana:IsShown(), "and away again with the row")
    errors()
end)

T.test("druid bars: in a fight a shift into a form with the mana row shows no nested mana", function()
    local _, _, UF, f = withPlayer()
    stub.EnterCombat()
    shift("ENERGY")
    T.truthy(UF.DruidBars.ShowsMana(), "fixture: the mana row in cat form")
    T.falsy(f.mana:IsShown(), "no nested mana under the mana row")
    T.eq(f.powerTop, f.pg.P, "the strip whole")
    stub.LeaveCombat()
    errors()
end)

T.test("druid bars: without Daylight UI's ShowsMana the nested mana works as before", function()
    local _, ns, UF, f = withPlayer()
    shift("RAGE")
    T.falsy(f.mana:IsShown(), "fixture: stood down for the mana row")
    local keep = UF.DruidBars.ShowsMana
    UF.DruidBars.ShowsMana = nil
    T.falsy(ns.Daylight.DruidBars.ShowsMana(), "absent reads as no mana row")
    T.truthy(ns.Player.Set("druidMana", false) and ns.Player.Set("druidMana", true))
    T.truthy(f.mana:IsShown(), "the nested mana as before")
    T.eq(f.powerTop, (ns.Player.Nested(f.pg.P)))
    UF.DruidBars.ShowsMana = keep
    errors()
end)

-- Round 1 review (temp/reviews/p2-druid-round1.md): B1, B2, C1, C2, C3.

-- The shown textures (not masks) on a bar that are neither its fill, its empty part nor
-- PenUltimate UI's pieces.
local function nativeLayers(DUI, ns, r, bar)
    local mine = {}
    local c = ns.Druid.Cells()[r]
    for _, t in ipairs(c and { c.bar, c.faint, c.sbase } or {}) do
        for _, v in pairs(t) do if type(v) == "table" then mine[v] = true end end
    end
    local fill, back = bar:GetStatusBarTexture(), DUI.Style.BarBack(bar)
    local n = 0
    for _, t in ipairs({ bar:GetRegions() }) do
        if t ~= fill and t ~= back and not mine[t] and t:GetObjectType() == "Texture" and t:IsShown()
            and t:GetAlpha() > 0 then
            n = n + 1
        end
    end
    return n
end

local function threeStops(DUI)
    DUI:Set("UnitFrames", "colors.power", "customGradient")
    DUI:Set("UnitFrames", "colors.powerGradient", { count = 3, c1 = { 1, 0, 0 }, c2 = { 0, 1, 0 }, c3 = { 0, 0, 1 } })
    stub.RunTimers()
end

T.test("druid bars: Daylight UI's many-color pieces hide under the face and come back on release", function()
    local DUI, ns, UF = load({ powerType = 3, powerToken = "ENERGY", power = 50, furor = 3 })
    threeStops(DUI)
    local r = row(UF, "energy")
    stub.EnterCombat()
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    shift("MANA")
    T.truthy(r.secret:IsShown(), "fixture: the secret base")
    local rage = row(UF, "rage")
    T.truthy(DUI.Style.FillStops(rage.bar:GetStatusBarTexture()), "fixture: three colors")
    local before = { rage = nativeLayers(DUI, ns, rage, rage.bar), sbase = nativeLayers(DUI, ns, r, r.sbase) }
    T.truthy(before.rage > 0 and before.sbase > 0, "fixture: Daylight UI's pieces shown")
    local faintAlpha = rage.faint:GetStatusBarTexture():GetAlpha()
    local faintLayers = nativeLayers(DUI, ns, rage, rage.faint)
    set(ns, "enabled", true)
    T.eq(nativeLayers(DUI, ns, rage, rage.bar), 0, "no Daylight UI color over the rage face")
    T.eq(nativeLayers(DUI, ns, r, r.sbase), 0, "none over the secret base's face")
    T.eq(nativeLayers(DUI, ns, rage, rage.faint), 0, "none over Furor's faint part")
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "RAGE")
    stub.RunTimers()
    T.eq(nativeLayers(DUI, ns, rage, rage.bar), 0, "still none after a value pass")
    set(ns, "enabled", false)
    T.eq(nativeLayers(DUI, ns, rage, rage.bar), before.rage, "Daylight UI's pieces back on the bar")
    T.eq(nativeLayers(DUI, ns, r, r.sbase), before.sbase, "and on the secret base")
    T.eq(nativeLayers(DUI, ns, rage, rage.faint), faintLayers, "and on the faint part")
    T.eq(rage.faint:GetStatusBarTexture():GetAlpha(), faintAlpha, "at Daylight UI's own faint opacity")
    stub.LeaveCombat()
    errors()
end)

-- The bar's anchors in its row, by point: { x, y }.
local function insets(r)
    local out = {}
    for i = 1, r.bar:GetNumPoints() do
        local p, rel, _, x, y = r.bar:GetPoint(i)
        T.eq(rel, r, "the bar anchored in its row")
        out[p] = { x, y }
    end
    return out
end

-- The Player's own angle at lean, which sets a hung row's angled end (DruidBars.lua:571-590).
local function playerAngle(DUI, lean)
    DUI:Set("UnitFrames", "player.ownAngle", lean ~= nil)
    DUI:Set("UnitFrames", "player.lean", lean)
    stub.RunTimers()
end

T.test("druid bars: hung under the frame, a full fill reaches the shell's far end", function()
    local DUI, ns, UF = load({ layout = "under" })
    ns.mod.db.druidBars.lean = 0
    local r = row(UF, "rage")
    local default = insets(r)
    playerAngle(DUI, 0.4)
    local native = insets(r)
    local T0 = -native.TOPLEFT[2]
    T.truthy(T0 > 0, "fixture: a border inset")
    T.truthy(math.abs(native.BOTTOMRIGHT[1] - default.BOTTOMRIGHT[1]) > 1,
        "fixture: the Player's 40% lean changes Daylight UI's inset")
    T.truthy(-native.BOTTOMRIGHT[1] > T0 + 1, "fixture: Daylight UI's angled end shortens the fill")
    set(ns, "enabled", true)
    local dressed = insets(r)
    T.near(dressed.TOPLEFT[1], T0, 1e-6, "the fill starts at the housing's border")
    T.near(dressed.BOTTOMRIGHT[1], -T0, 1e-6, "and ends at its far border")
    T.near(dressed.TOPLEFT[2], -T0, 1e-6)
    T.near(dressed.BOTTOMRIGHT[2], T0, 1e-6)
    set(ns, "enabled", false)
    T.deq(insets(r), native, "release gives Daylight UI's inset back at once")
    errors()
end)

-- A caster with Energy saved from the secret, shifting to Cat outside combat: the energy row
-- fades out. Hung under the frame at the Player's 40% lean, in a row 160 wide whose bar's width
-- follows its anchors (this fake game does not resolve them).
local function energyLeaving(dress)
    local DUI, ns, UF = load({ layout = "under", powerType = 3, powerToken = "ENERGY", power = 50, furor = 3 })
    playerAngle(DUI, 0.4)
    local r = row(UF, "energy")
    rawset(r.bar, "GetWidth", function(self)
        local _, _, _, l = self:GetPoint(1)
        local _, _, _, rt = self:GetPoint(2)
        if select(1, self:GetPoint(1)) ~= "TOPLEFT" then l, rt = rt, l end
        return 160 - l + rt
    end)
    rawset(r, "GetWidth", function() return 160 end)
    ns.mod.db.druidBars.lean = 0
    if dress then set(ns, "enabled", true) end
    stub.EnterCombat()
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    shift("MANA")
    T.truthy(r.secret:IsShown(), "fixture: drawn from the secret")
    stub.LeaveCombat()
    stub.units.player.powerType, stub.units.player.powerToken = 3, "ENERGY"
    stub.FireEvent("UPDATE_SHAPESHIFT_FORM")
    T.truthy(r.leaving and r:IsShown(), "fixture: the energy row fading out")
    return DUI, ns, UF, r
end

T.test("druid bars: switched off while a hung row fades out, its anchors and secret widths are Daylight UI's", function()
    local _, _, _, plain = energyLeaving(false)
    local native = insets(plain)
    local clip, gain = plain.sclip:GetWidth(), plain.sgain:GetWidth()
    stub.RunTimers()
    local _, ns, _, r = energyLeaving(true)
    local T0 = -native.TOPLEFT[2]
    T.truthy(-native.BOTTOMRIGHT[1] > T0 + 1, "fixture: Daylight UI's angled end shortens the fill")
    T.near(insets(r).BOTTOMRIGHT[1], -T0, 1e-6, "fixture: dressed to the far border")
    T.truthy(r.sclip:GetWidth() > clip, "fixture: the secret clip sized from the full width")
    ns.mod.db.druidBars.enabled = false
    ns.Druid.Apply()
    T.truthy(r.leaving and r:IsShown(), "fixture: still fading")
    T.deq(insets(r), native, "Daylight UI's anchors back at once")
    T.near(r.sclip:GetWidth(), clip, 1e-6, "the secret clip at Daylight UI's width")
    T.near(r.sgain:GetWidth(), gain, 1e-6, "the gain too")
    stub.RunTimers()
    errors()
end)

T.test("druid bars: reversed, the secret base's colors run its own way into the gain", function()
    local DUI, ns, UF = load({ powerType = 3, powerToken = "ENERGY", power = 50, furor = 3 })
    DUI:Set("UnitFrames", "druid.attach", false)
    DUI:Set("UnitFrames", "druid.reverseFill", true)
    stub.RunTimers()
    set(ns, "enabled", true)
    stub.EnterCombat()
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    shift("MANA")
    local r = row(UF, "energy")
    T.truthy(r.secret:IsShown(), "fixture: drawn from the secret")
    T.truthy(r.bar:GetReverseFill() and not r.sbase:GetReverseFill(), "fixture: the base fills left to right")
    local p = ns.Druid.Pair("energy")
    local g = rawget(ns.Druid.Cells()[r].sbase.face, "__gradient")
    T.near(g[2].r, p[1][1], 1e-6, "the base starts in the start color at its left origin")
    T.near(g[3].r, p[2][1], 1e-6, "and ends in the end color where the gain begins")
    T.near(rawget(r.sgain, "__color")[1], p[2][1], 1e-6, "the gain in the end color")
    stub.LeaveCombat()
    errors()
end)

T.test("druid bars: switched off while a row fades out, its gain is Daylight UI's again", function()
    local DUI, ns, UF = load({ powerType = 3, powerToken = "ENERGY", power = 50, furor = 3 })
    set(ns, "enabled", true)
    stub.EnterCombat()
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    shift("MANA")
    local r = row(UF, "energy")
    T.truthy(r.secret:IsShown(), "fixture: drawn from the secret")
    stub.LeaveCombat()
    stub.units.player.powerType, stub.units.player.powerToken = 3, "ENERGY"
    stub.FireEvent("UPDATE_SHAPESHIFT_FORM")
    T.truthy(r.leaving and r:IsShown(), "fixture: the energy row fading out")
    ns.mod.db.druidBars.enabled = false
    ns.Druid.Apply()
    T.truthy(r.leaving and r:IsShown(), "fixture: still fading")
    local cr, cg, cb = DUI.Style.PowerColor("ENERGY")
    T.deq(rawget(r.sgain, "__color"), { cr, cg, cb, 1 }, "the gain in Daylight UI's color at once")
    stub.RunTimers()
    errors()
end)

T.test("druid bars: a row without its power key is left Daylight UI's; the rows after it are dressed", function()
    local DUI, ns, UF = load()
    local rage = row(UF, "rage")
    local p = {}
    for k, v in pairs(rage.power) do if k ~= "key" then p[k] = v end end
    rage.power = p
    set(ns, "enabled", true)
    T.truthy(shellShown(DUI, rage), "the keyless row keeps Daylight UI's shell")
    T.falsy(dressed(ns, rage), "no cell on it")
    T.truthy(dressed(ns, row(UF, "energy")), "the energy row after it dressed")
    errors()
end)

-- Round 2 review (temp/reviews/p2-druid-round2.md): C7, A3.

T.test("druid bars: a row that loses its secret pieces' fields is still given back whole", function()
    local DUI, ns, UF = load()
    local r = row(UF, "energy")
    T.truthy(r.on and r.sgain and r.sbase, "fixture: the energy row with its secret pieces")
    set(ns, "enabled", true)
    local c = ns.Druid.Cells()[r]
    T.truthy(c and c.gain and c.sbase, "fixture: dressed with them")
    local sbase, sgain = r.sbase, r.sgain
    r.sbase, r.sgain = nil, nil
    set(ns, "enabled", false)
    T.eq(ns.Druid.State(), "off")
    T.truthy(shellShown(DUI, r), "Daylight UI's shell back")
    T.truthy(DUI.Style.BarBack(r.bar):IsShown(), "its empty part back")
    T.eq(r.bar:GetStatusBarTexture():GetAlpha(), 1, "its fill back")
    T.eq(sbase:GetStatusBarTexture():GetAlpha(), 1, "the secret base's fill back")
    T.falsy(c.frame:IsShown() or c.bar.face:IsShown() or c.sbase.face:IsShown(), "PenUltimate UI's pieces away")
    local cr, cg, cb = DUI.Style.PowerColor("ENERGY")
    T.deq(rawget(sgain, "__color"), { cr, cg, cb, 1 }, "the gain in Daylight UI's color")
    r.sbase, r.sgain = sbase, sgain
    errors()
end)

T.test("druid bars: many colors that cannot be taken off leave the row Daylight UI's", function()
    local DUI, ns, UF = load()
    local DB = ns.Daylight.DruidBars
    local rage = row(UF, "rage")
    T.eq(DB.HasStops(rage.bar), false, "fixture: two colors")
    threeStops(DUI)
    T.eq(DB.HasStops(rage.bar), true, "fixture: three colors")
    local keep = DB.CanClearStops
    DB.CanClearStops = function() return false end
    local before = nativeLayers(DUI, ns, rage, rage.bar)
    set(ns, "enabled", true)
    T.truthy(shellShown(DUI, rage), "Daylight UI's shell kept")
    T.falsy(dressed(ns, rage), "the row not dressed")
    T.eq(rage.bar:GetStatusBarTexture():GetAlpha(), 1, "its fill as drawn")
    T.eq(nativeLayers(DUI, ns, rage, rage.bar), before, "its colors as drawn")
    DUI:Set("UnitFrames", "colors.power", nil)
    DUI:Set("UnitFrames", "colors.powerGradient", nil)
    stub.RunTimers()
    T.eq(DB.HasStops(rage.bar), false, "fixture: two colors again")
    ns.Druid.Apply()
    stub.RunTimers()
    T.truthy(dressed(ns, rage), "two colors dress without the call")
    DB.CanClearStops = keep
    errors()
end)
