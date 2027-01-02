local stub = require("stub")
local W = require("target_world")

-- The aura rows and combo points of the Player and Target Settings Previews
-- (docs/tasks/p3-preview-unit-parts.yaml): private samples that read no unit and write nothing. That
-- they draw what the live frames draw is test_parity_*.lua's.

-- o.cat: a druid in cat form as the game starts. o.before(): runs before the addon loads.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = o.cat and "DRUID" or o.class or "MAGE", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, mana = 300, maxMana = 500, powerType = o.cat and 3 or 0, powerToken = o.cat and "ENERGY" or "MANA",
            level = 60, guid = "Player-1-0000TEST" }, target = W.mob(o.mob) })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    ns.mod.db.player.enabled = o.on ~= false
    ns.mod.db.target.enabled = o.on ~= false
    ns.Player.Apply()
    ns.Player.Target.Apply()
    stub.RunTimers()
    return DUI, ns
end

local function section(ns, name)
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        if b.text:GetText() == name then b:GetScript("OnClick")(b) end
    end
    stub.RunTimers()
end

local function open(ns, id, tab)
    ns.Workspace.Open(id)
    stub.RunTimers()
    if tab then section(ns, tab) end
    return ns.Workspace.PreviewOf().instance()
end

local function inst(ns, id) return id == "player" and ns.Player.Production or ns.Player.Target end
local function sample(p) return p.opts.auras.Set() end

-- Sets key on unit id's frame as its page does, the preview redrawn with it.
local function set(ns, id, key, v)
    inst(ns, id).Set(key, v)
    ns.Workspace.Refresh()
    stub.RunTimers()
end

-- The settings as one string, less the window's own saved view.
local function dump(v)
    if type(v) ~= "table" then return tostring(v) end
    local out = {}
    for k, x in next, v do
        if k ~= "workspace" then out[#out + 1] = tostring(k) .. "=" .. dump(x) end
    end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- == Aura rows ==

T.test("unit parts: both previews show their aura rows, as many icons as the live rows may show", function()
    local _, ns = load()
    for _, id in ipairs({ "player", "target" }) do
        local p = open(ns, id)
        for _, kind in ipairs({ "buff", "debuff" }) do
            local row, n = sample(p)[kind], 0
            T.truthy(row:IsVisible(), id .. " " .. kind .. ": seen")
            for _, btn in ipairs(row.placed) do if btn:IsVisible() then n = n + 1 end end
            T.eq(n, sample(p).plan[kind].count, id .. " " .. kind .. ": the row's most")
            T.truthy(n > 0, id .. " " .. kind)
        end
        local n = #sample(p).buff.placed
        set(ns, id, "auras.maxBuffs", 1)
        T.truthy(n > 1 and #sample(p).buff.placed == 1, id .. ": Most buffs reaches the row at once")
    end
    noErrors()
end)

T.test("unit parts: a preview draws in a fight, when the live rows wait for its end", function()
    local _, ns = load()
    local p = open(ns, "player")
    stub.EnterCombat()
    set(ns, "player", "auras.maxDebuffs", 3)
    T.eq(#sample(p).debuff.placed, 3)
    stub.LeaveCombat()
    noErrors()
end)

-- The unit reads made while fn runs ("UnitClass player").
local function reads(fn)
    local out, kept = {}, {}
    for k, f in pairs(_G) do
        if type(k) == "string" and (k:find("^Unit") or k == "GetComboPoints") and type(f) == "function" then kept[k] = f end
    end
    for k, f in pairs(kept) do
        _G[k] = function(u, ...)
            out[#out + 1] = k .. " " .. tostring(u)
            return f(u, ...)
        end
    end
    local ok, err = pcall(fn)
    for k, f in pairs(kept) do _G[k] = f end
    if not ok then error(err, 0) end
    return out
end

T.test("unit parts: class colors come from the fixture, never from the live player", function()
    local _, ns = load({ class = "WARRIOR" })
    local function color(token) return table.concat({ DaylightUI.API.ClassColor(token) }, " ") end
    local function hex(c) return table.concat({ c[1], c[2], c[3] }, " ") end
    for _, id in ipairs({ "player", "target" }) do
        local p = open(ns, id)
        set(ns, id, "auras.look", "daylight")
        set(ns, id, "auras.glowPart", "neon")
        set(ns, id, "auras.glowColor", "class")
        local S = sample(p)
        local function drawn(border, note)
            inst(ns, id).Set("auras.borderBuff", border)
            local st = inst(ns, id).Settings()
            T.eq(table.concat(reads(function() p.opts.auras.Apply(S.frame, st) end), ", "), "", id .. " " .. border .. note)
            return S.buff.look
        end
        local function check(edge, glow, note)
            T.eq(hex(drawn("class", note).edge), color(edge), id .. " border" .. note)
            T.eq(hex(drawn("plain", note).lit[1]), color(glow), id .. " glow" .. note)
        end

        -- The accent, Daylight UI's class pair as it ships, is worked out for the class too.

        set(ns, id, "auras.glowColor", "accent")
        drawn("accent", "")
        drawn("plain", " with an accent glow")
        set(ns, id, "auras.glowColor", "class")
        if id == "player" then
            check("WARRIOR", "WARRIOR", " on Your class")
            ns.WorkspacePreview.SetClass("SHAMAN")
            stub.RunTimers()
            check("SHAMAN", "SHAMAN", " on a picked class")
        else
            check("MAGE", "WARRIOR", "")
        end
    end
    noErrors()
end)

T.test("unit parts: a class glow never resolves the accent, which reads the live player's class", function()
    local _, ns = load()
    local asked, accent = 0, ns.Style.Color
    ns.Style.Color = function(key, ...)
        if key == "accent" then asked = asked + 1 end
        return accent(key, ...)
    end
    ns.Style.GlowEnds("class", nil, nil, {}, function() return "MAGE" end)
    ns.Style.GlowEnds("custom", { 1, 0, 0 }, nil, {})
    T.eq(asked, 0)
    ns.Style.GlowEnds("accent", nil, nil, {})
    T.truthy(asked > 0)
    ns.Style.Color = accent
end)

T.test("unit parts: the sample icons are loaded before Settings first shows", function()
    local _, ns = load()
    ns.Warm.Finish()
    local held = ns.Warm.State().held
    for key, file in pairs(ns.Media.AURA_SAMPLE) do T.truthy(held[file], key) end
end)

-- == Combo points ==

local function combo(ns) return ns.WorkspacePlayer.Target.ComboPreview() end

-- The sample row beside a preview's frame.
local function rowOf(p)
    for _, c in ipairs(p.opts.beside) do
        if c.pips then return c end
    end
end

T.test("unit parts: the Combo points section shows the points on any class, dimmed while they are off", function()
    local DUI, ns = load()
    T.isnil(DUI:GetModule("UnitFrames").ns.combo, "fixture: a mage has no row")
    ns.mod.db.combo.enabled = false
    T.isnil(rowOf(open(ns, "target")), "no points in the other sections")
    local p = open(ns, "target", "Combo points")
    T.eq(p, combo(ns))
    local row = rowOf(p)
    T.truthy(row and row:IsVisible())
    T.near(row:GetAlpha(), ns.Workspace.OFF.alpha, 1e-6)
    ns.mod.db.combo.enabled = true
    ns.Workspace.Refresh()
    T.near(row:GetAlpha(), 1, 1e-6)
    for i, pip in ipairs(row.pips) do
        local lo = pip.bar:GetMinMaxValues()
        T.eq(pip.bar.__value > lo, i <= ns.WorkspaceUnitParts.POINTS, "pip " .. i .. " lit")
        T.isnil(DaylightUI.Style.GetShell(pip), "no Daylight UI shell on pip " .. i)
        T.isnil(DaylightUI.Style.BarBack(pip.bar), "nor an empty part")
    end
    T.falsy(next(row.__events or {}) or next(row.__unitEvents or {}), "no event")
    noErrors()
end)

T.test("unit parts: a rogue with combo points on sees them in every Target section", function()
    local _, ns = load({ class = "ROGUE" })
    ns.mod.db.combo.enabled = false
    local p = open(ns, "target")
    T.isnil(rowOf(p), "off: none, as in the game")
    ns.mod.db.combo.enabled = true
    ns.Workspace.Refresh()
    T.truthy(rowOf(p) and rowOf(p):IsVisible())
    ns.mod.db.combo.enabled = false
    ns.Workspace.Refresh()
    T.falsy(rowOf(p):IsVisible())
    noErrors()
end)

-- == Whole when shown, and private ==

T.test("unit parts: a preview made ahead keeps its scale once its page shows", function()
    local _, ns = load()
    for _, case in ipairs({ { "target", "Combo points" } }) do
        ns.Workspace.Open(case[1])
        for _ = 1, 20 do
            ns.Workspace.StepAhead()
            stub.RunTimers()
        end
        ns.Workspace.Open(case[1])
        if case[2] then
            for _, b in ipairs(T.sections(ns.Workspace.Window())) do
                if b.text:GetText() == case[2] then b:GetScript("OnClick")(b) end
            end
        end
        local w = ns.Workspace.Window().world
        T.truthy(w.ready, case[1] .. ": measured before it shows")
        local scale, x = w.scale, w.at[ns.Workspace.PreviewOf().instance().stage.host][1]
        stub.RunTimers()
        T.eq(w.scale, scale)
        T.eq(w.at[ns.Workspace.PreviewOf().instance().stage.host][1], x)
    end
end)

T.test("unit parts: the Target's previews ask nothing of the live target, a Hit and its range included", function()
    local DUI, ns = load({ mob = { spellRange = false, level = 60 } })
    DUI:Set("UnitFrames", "range.enabled", true)
    DUI:Set("UnitFrames", "range.spell", "116")
    ns.Workspace.Open("general")
    stub.RunTimers()
    local asked = reads(function()
        for _, tab in ipairs({ "General", "Combo points" }) do
            local p = open(ns, "target", tab)
            ns.WorkspacePreview.Hit()
            ns.WorkspacePreview.Heal()
            p.Range()
            T.near(p.Frame().frame:GetAlpha(), 1, 1e-6, tab .. ": never dimmed by the live target")
            T.isnil(p.Frame().rangeDriver, tab .. ": no range is read")
        end
    end)
    local live = {}
    for _, r in ipairs(asked) do
        if r:find(" target$") then live[#live + 1] = r end
    end
    T.eq(table.concat(live, ", "), "")
    noErrors()
end)

-- The events the frames PenUltimate UI made hear, as "event" -> true. made: every frame, in a list.
local function hearing(made)
    local out = {}
    for _, f in ipairs(made) do
        for _, list in ipairs({ rawget(f, "__events") or {}, rawget(f, "__unitEvents") or {} }) do
            for e, on in pairs(list) do if on then out[e] = true end end
        end
    end
    return out
end

T.test("unit parts: with Settings closed nothing hears a druid's form; open, its previews ask nothing of it", function()
    local made, was = {}, nil
    local _, ns = load({ cat = true, on = false, before = function()
        was = _G.CreateFrame
        _G.CreateFrame = function(...)
            local f = was(...)
            if debug.getinfo(2, "S").source:find("PenUltimateUI/%u[%w/]+%.lua$") then made[#made + 1] = f end
            return f
        end
    end })
    _G.CreateFrame = was
    if ns.Player.Boss then ns.Daylight.SetOwn("boss.enabled", false) end       -- its frames hear their own bosses' power
    T.truthy(#made > 5, "the addon's frames are counted")
    T.falsy(hearing(made).UNIT_DISPLAYPOWER, "closed, before it ever opened")
    open(ns, "player")
    T.eq(ns.WorkspacePreview.OwnForm(), "cat")
    local asked = reads(function()
        for _, id in ipairs({ "player", "target" }) do
            open(ns, id)
            for _, h in ipairs({ "full", "low" }) do ns.WorkspacePreview.SetHealth(h) end
        end
    end)
    for _, r in ipairs(asked) do T.falsy(r:find("^UnitPowerType"), "a draw asks " .. r) end
    stub.units.player.powerType, stub.units.player.powerToken = 0, "MANA"
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    T.eq(ns.WorkspacePreview.OwnForm(), "caster", "open: followed")
    ns.Workspace.Close()
    T.falsy(hearing(made).UNIT_DISPLAYPOWER, "closed again")
    stub.units.player.powerType, stub.units.player.powerToken = 1, "RAGE"
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    open(ns, "player")
    T.eq(ns.WorkspacePreview.OwnForm(), "bear", "read again as it opens")
    noErrors()
end)

T.test("unit parts: a preview joins no live list: no Daylight UI listener, druid watch, fight or portrait change", function()
    local _, ns = load({ cat = true })
    ns.Daylight.SetOwn("portraits.enabled", true)
    stub.RunTimers()
    local heard, On, Watch = {}, ns.me.On, ns.Daylight.DruidBars.Watch
    ns.Workspace.Open("general")
    ns.me.On = function(e, ...) heard[#heard + 1] = e; return On(e, ...) end
    ns.Daylight.DruidBars.Watch = function(...) heard[#heard + 1] = "druid"; return Watch(...) end
    local previews = {}
    for _, at in ipairs({ { "player" }, { "target" }, { "target", "Combo points" }, { "portraits", "Player" }, { "portraits", "Target" } }) do
        previews[#previews + 1] = open(ns, at[1], at[2])
    end
    ns.me.On, ns.Daylight.DruidBars.Watch = On, Watch
    T.eq(table.concat(heard, " "), "")
    ns.Workspace.Close()
    local drawn = 0
    for _, p in ipairs(previews) do
        local place = p.PlaceStatus
        p.PlaceStatus = function(...) drawn = drawn + 1; return place(...) end
    end
    ns.Player.Fighting(true)
    ns.Daylight.SetOwn("portraits.playerSize", 50)
    stub.RunTimers()
    T.eq(drawn, 0, "a closed window's previews stand still")
    noErrors()
end)

T.test("unit parts: no unit is asked, no event heard, no secure or aura container made, nothing stored", function()
    local _, ns = load({ class = "ROGUE" })
    local UP, DC = ns.WorkspaceUnitParts, ns.Daylight.Combo
    ns.mod.db.combo.enabled = true
    DaylightUI:Set("UnitFrames", "combo.colorMode", "class")
    DaylightUI:Set("general", "borderColor", "class")
    stub.RunTimers()
    local made, was = {}, _G.CreateFrame
    local asked, kept, watching = {}, {}, 0
    _G.CreateFrame = function(kind, name, parent, template, ...)
        if watching > 0 then made[#made + 1] = { kind, template } end
        return was(kind, name, parent, template, ...)
    end
    for k, fn in pairs(_G) do
        if type(k) == "string" and (k:find("^Unit") or k == "GetComboPoints") and type(fn) == "function" then
            kept[k] = fn
            _G[k] = function(u, ...)
                if watching > 0 then asked[#asked + 1] = k .. " " .. tostring(u) end
                return fn(u, ...)
            end
        end
    end
    local wrapped = {}
    local function watch(t, name)
        local fn = t[name]
        wrapped[#wrapped + 1] = function() t[name] = fn end
        t[name] = function(...)
            watching = watching + 1
            local out = { fn(...) }
            watching = watching - 1
            return unpack(out)
        end
    end
    watch(DC, "SampleRow"); watch(DC, "SampleLayout"); watch(ns.Combo, "Dress")
    local auras = UP.Auras
    UP.Auras = function(...)
        local api = auras(...)
        watch(api, "Apply")
        return api
    end
    local live = {}
    for _, I in ipairs({ ns.Player.Production, ns.Player.Target }) do
        for _, name in ipairs({ "Layout", "Colors", "Refresh", "AuraRoom", "SetGuest" }) do
            local fn = I[name]
            wrapped[#wrapped + 1] = function() I[name] = fn end
            I[name] = function(...)
                live[#live + 1] = I.key .. "." .. name
                return fn(...)
            end
        end
    end
    local before = dump(ns.mod.db)
    local classReads, OwnClass = 0, ns.Player.OwnClass
    ns.Player.OwnClass = function() classReads = classReads + 1 return OwnClass() end
    local cold = reads(function() open(ns, "player") end)
    ns.Player.OwnClass = OwnClass
    T.eq(classReads, 0, "the player's class is known before any preview is made")
    for _, r in ipairs(cold) do T.falsy(r == "GetComboPoints player" or r:find(" target$"), "a cold preview asks " .. r) end
    local heard, On = {}, ns.me.On
    ns.me.On = function(e, ...)
        heard[#heard + 1] = e
        return On(e, ...)
    end
    open(ns, "target"); open(ns, "target", "Combo points")
    ns.me.On = On
    T.eq(table.concat(heard, " "), "", "a sealed preview and its points listen for nothing")
    for _, h in ipairs({ "full", "low", "combat" }) do ns.WorkspacePreview.SetHealth(h) end
    ns.WorkspacePreview.Hit()
    for _, back in ipairs(wrapped) do back() end
    for k, fn in pairs(kept) do _G[k] = fn end
    _G.CreateFrame, UP.Auras = was, auras
    T.eq(table.concat(asked, " "), "")
    T.truthy(#made > 100, "the parts were made under watch: " .. #made)
    for _, m in ipairs(made) do
        T.truthy(m[1] == "Frame" or m[1] == "Cooldown" or m[1] == "StatusBar", tostring(m[1]))
        T.truthy(m[2] == nil or m[2] == "CooldownFrameTemplate", tostring(m[2]))
    end
    T.eq(table.concat(live, " "), "", "the live frames")
    T.eq(dump(ns.mod.db), before, "no setting written")
    noErrors()
end)
