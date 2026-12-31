local stub = require("stub")
local PW = require("plates_world")

-- PinnoUI's combat text (CombatText.lua) over the game's nameplates, which nothing may measure, and beside the player frame.

stub.onReset = stub.onReset or {}
table.insert(stub.onReset, function() _G.C_CVar = nil end)
local cvars, group, instance

local function load(o)
    o = o or {}
    cvars = { floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextPetMeleeDamage_v2 = "1", floatingCombatTextPetSpellDamage_v2 = "0" }
    group, instance = false, false
    PW.measureErrors = 0
    local DUI, ns = PW.load({ on = false, module = true, units = { nameplate1 = PW.mob(), nameplate2 = PW.mob("Second") }, before = function()
        _G.IsInGroup = function() return group end
        _G.C_CVar = { GetCVar = function(k) return cvars[k] end, SetCVar = function(k, v) cvars[k] = v end }
        _G.IsInInstance = function() return instance end
        if o.before then o.before() end
    end })
    _G.IsInInstance = function() return instance end
    ns.Passage.Seconds = function() return 0.2 end
    if not o.fresh then ns.Daylight.SetOwn("combattext.enabled", o.on ~= false) end
    for k, v in pairs(o.set or {}) do ns.Daylight.SetOwn("combattext." .. k, v) end
    stub.RunTimers()
    return DUI, ns, ns.CombatText
end

local function hit(unit, action, flag, amount) stub.FireEvent("UNIT_COMBAT", unit, action, flag or "", amount or 0, 1) end
local function fire(...)
    stub.FireEvent(...)
    stub.RunTimers()
end
local function turn(ns, on)
    ns.Daylight.SetOwn("combattext.enabled", on)
    stub.RunTimers()
end
local function step(L, dt) stub.RunOnUpdate(L.View().clock, dt) end
local function lines(L)
    local out = {}
    for _, s in ipairs(L.View().streams) do for _, l in ipairs(s.lines) do out[#out + 1] = l end end
    return out
end
local function said(line) return tostring(stub.Plain(stub.Text(line.text))) end
-- Glowey's Essentials as loaded, with theirs as its settings. Returns what takes it away again.
local function essentials(ns, theirs)
    local setting, loaded = ns.Daylight.Setting, C_AddOns.IsAddOnLoaded
    C_AddOns.IsAddOnLoaded = function(n) return n == "DaylightEssentials" or loaded(n) end
    ns.Daylight.Setting = function(scope, path)
        if scope == "DaylightEssentials" then return theirs[path] end
        return setting(scope, path)
    end
    return function() C_AddOns.IsAddOnLoaded = loaded end
end
local function clean()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    T.eq(PW.measureErrors, 0, "nothing on a nameplate is measured")
end

T.test("combat text: it is on from the start, for a profile from before too", function()
    local _, ns, L = load({ fresh = true })
    T.eq(ns.DEFAULTS.combattext.enabled, true)
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 1)
    local before = { player = { enabled = true } }
    ns.Former.Keep(before)
    T.eq(rawget(before, "combattext"), nil, "nothing holds it off")
    clean()
end)

T.test("combat text: off, nothing shows or is taken", function()
    local _, _, L = load({ on = false })
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 0)
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "1")
    clean()
end)

for _, look in ipairs({ "ink", "tags", "bursts" }) do
    T.test("combat text: every kind of line in " .. look .. ", with hidden amounts", function()
        local _, _, L = load({ set = { look = look } })
        for _, unit in ipairs({ "nameplate1", "player" }) do
            hit(unit, "WOUND", "", stub.Secret(412))
            hit(unit, "WOUND", "CRITICAL", stub.Secret(1386))
            hit(unit, "DODGE")
        end
        hit("player", "HEAL", "CRITICAL", stub.Secret(1918))
        local all = lines(L)
        T.eq(#all, 7)
        for _, l in ipairs(all) do T.eq(l.look, look) end
        for _ = 1, 30 do step(L, 1 / 60) end
        for _, l in ipairs(all) do T.truthy(l.frame:GetAlpha() > 0.9, l.kind .. " can be read") end
        for _ = 1, 100 do step(L, 1 / 60) end
        T.eq(#lines(L), 0)
        T.eq(L.View().rings, 0)
        T.falsy(L.View().clock:IsShown(), "no timer at rest")

        -- The next ones use the same lines again.

        local free = #L.View().free
        hit("nameplate1", "WOUND", "", stub.Secret(5))
        T.eq(#L.View().free, free - 1)
        clean()
    end)
end

T.test("combat text: signs, words and what is left out", function()
    local _, ns, L = load()
    hit("player", "WOUND", "", 298)
    hit("player", "HEAL", "", 240)
    hit("nameplate1", "WOUND", "", 412)
    hit("nameplate1", "HEAL", "", 99)
    local got = {}
    for _, l in ipairs(lines(L)) do got[l.kind] = said(l) end
    T.truthy(got.hurt:find("298") and got.hurt:find("^%-"), got.hurt)
    T.truthy(got.heal:find("240") and got.heal:find("^%+"), got.heal)
    T.eq(got.hit, "412")
    T.eq(#lines(L), 3, "an enemy's healing is not yours")
    ns.Daylight.SetOwn("combattext.misses", false)
    hit("nameplate1", "PARRY")
    ns.Daylight.SetOwn("combattext.foes", "off")
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 3)
    clean()
end)

T.test("combat text: a line fades in, rises, makes room for the next and fades out", function()
    local _, _, L = load()
    hit("nameplate1", "WOUND", "", 412)
    local first = lines(L)[1]
    T.eq(first.frame:GetAlpha(), 0)
    local was = 0
    for _ = 1, 20 do
        step(L, 1 / 60)
        T.truthy(first.y >= was)
        was = first.y
    end
    T.eq(first.frame:GetAlpha(), 1)
    hit("nameplate1", "WOUND", "", 7)
    T.eq(first.y, was, "it does not jump")
    step(L, 0.2)
    T.truthy(first.y > was + first.room / 2, "it makes room")
    for _ = 1, 47 do step(L, 1 / 60) end
    local a = first.frame:GetAlpha()
    T.truthy(a > 0 and a < 1, "on its way out: " .. a)
    clean()
end)

T.test("combat text: with motion off a line comes and goes whole", function()
    local _, ns, L = load()
    ns.Passage.Moves = function() return false end
    hit("nameplate1", "WOUND", "CRITICAL", 412)
    local l = lines(L)[1]
    T.eq(l.frame:GetAlpha(), 1)
    T.falsy(l.ringed)
    step(L, 2)
    T.eq(#lines(L), 0)
    clean()
end)

T.test("combat text: a stream holds six lines and at most six outlines open", function()
    local _, _, L = load()
    for i = 1, 12 do hit("nameplate1", "WOUND", "CRITICAL", i) end
    T.eq(L.View().rings, 6)
    step(L, 0.3)
    T.eq(#lines(L), 6)
    clean()
end)

T.test("combat text: a nameplate that goes lets its numbers fade, and the next enemy starts anew", function()
    local _, _, L = load()
    hit("nameplate1", "WOUND", "", 412)
    step(L, 0.2)
    stub.FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    hit("nameplate1", "WOUND", "", 7)
    T.eq(#L.View().streams, 4, "two of yours, the old one and the new")
    step(L, 0.1)
    T.truthy(lines(L)[1].frame:GetAlpha() > 0)
    step(L, 0.2)
    T.eq(#lines(L), 1)
    clean()
end)

T.test("combat text: the game's own numbers are out of sight alone, and stand in for these in a group or an instance", function()
    local _, ns, L = load()
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "0")
    group = true
    fire("GROUP_ROSTER_UPDATE")
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "1")
    T.eq(cvars.floatingCombatTextPetSpellDamage_v2, "1")
    T.truthy(L.Handed())
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 0)
    hit("player", "WOUND", "", 298)
    T.eq(#lines(L), 1, "yours go on")
    group = false
    fire("GROUP_ROSTER_UPDATE")
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "0")
    instance = true
    fire("PLAYER_ENTERING_WORLD")
    T.truthy(L.Handed())
    turn(ns, false)
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "1", "given back")
    T.eq(cvars.floatingCombatTextPetSpellDamage_v2, "0", "as it was")
    T.eq(#lines(L), 0)
    clean()
end)

T.test("combat text: at logout the game's switches are as they were", function()
    load()
    stub.FireEvent("PLAYER_LOGOUT")
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "1")
    T.eq(cvars.floatingCombatTextPetSpellDamage_v2, "0")
end)

T.test("combat text: Daylight UI leaves out what PinnoUI shows, and has it back after", function()
    local DUI, ns = load()
    local function read(kind) return DUI.API.GetSetting("general", "sct.kinds." .. kind .. ".on") end
    T.eq(read("hit"), false)
    T.eq(read("heal"), false)
    T.eq(read("proc"), true, "its other messages go on")
    ns.Daylight.SetOwn("combattext.enabled", false)
    T.eq(read("hit"), true)
    clean()
end)

T.test("combat text: what Glowey's Essentials shows is left to it, and none of its settings change", function()
    local theirs = { ["plateText.enabled"] = true, ["plateText.selfHeal"] = false }
    local _, ns, L = load({ on = false })
    local leave = essentials(ns, theirs)
    ns.Daylight.SetOwn("combattext.enabled", true)
    hit("nameplate1", "WOUND", "", 412)
    hit("player", "WOUND", "", 298)
    T.eq(#lines(L), 0, "none shows twice")
    hit("player", "HEAL", "", 240)
    T.eq(#lines(L), 1, "none is missing")
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "1", "the game's switches are left alone")

    -- The page's first row tells the player, and goes when nothing else shows numbers.

    ns.Workspace.Open("combattext")
    local note
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do note = note or type(c) == "table" and c.kind == "host" and c or nil end
    end
    T.falsy(note.o.hidden(), "the page names it")
    theirs["plateText.enabled"] = false
    T.truthy(note.o.hidden())
    ns.Workspace.Close()
    leave()
    clean()
end)

-- Glowey's Essentials as NameplateText.lua ApplyReplace works: on, it keeps what the game's switches said and turns them off (on in a group),
-- off, it puts them back. Its handler runs before PinnoUI's.
T.test("combat text: Glowey's Essentials going on and off never leaves the game's numbers doubled or gone", function()
    local NAME = "floatingCombatTextCombatDamage_v2"
    local theirs, saved = {}, nil
    local DUI, ns, L = load({ on = false })
    local leave = essentials(ns, theirs)
    local function glowey(on)
        theirs["plateText.enabled"] = on
        if on then
            saved = saved or cvars[NAME]
            cvars[NAME] = group and "1" or "0"
        elseif saved then
            cvars[NAME], saved = saved, nil
        end
        DUI.Fire("SettingChanged", "DaylightEssentials", "plateText.enabled", on)
        stub.RunTimers()
    end

    -- It is on as PinnoUI's comes up, as at a login.

    glowey(true)
    turn(ns, true)
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 0, "its number alone")
    T.eq(cvars[NAME], "0")
    glowey(false)
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 1, "PinnoUI's alone")
    T.eq(cvars[NAME], "0")
    glowey(true)
    T.eq(cvars[NAME], "0", "PinnoUI does not put the game's back under it")
    glowey(false)
    T.eq(cvars[NAME], "0")
    glowey(true)
    group = true
    fire("GROUP_ROSTER_UPDATE")
    T.eq(cvars[NAME], "0", "in a group the switches stay its own")
    group = false
    turn(ns, false)
    T.eq(cvars[NAME], "0", "nor as its own goes off")
    glowey(false)
    T.eq(cvars[NAME], "1", "with both off the game's are back")
    leave()
    clean()
end)

T.test("combat text: where Glowey's Essentials leaves you to Daylight UI's text, PinnoUI shows you", function()
    local theirs = { ["plateText.enabled"] = true, ["plateText.replace"] = false }
    local DUI, ns, L = load()
    local leave = essentials(ns, theirs)
    DUI:Set("general", "sct.enabled", false)
    hit("player", "WOUND", "", 298)
    T.eq(#lines(L), 0, "it shows you while Daylight UI's text is off")
    DUI:Set("general", "sct.enabled", true)
    hit("player", "WOUND", "", 298)
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 1, "you, and not the enemy")
    leave()
    clean()
end)

T.test("combat text: trying it out plays made-up numbers in your streams", function()
    local _, _, L = load()
    L.Try()
    stub.RunTimers()
    T.truthy(#L.Yours("hurt").lines >= 2)
    clean()
end)

T.test("combat text: its switch redraws the open settings page once, though it holds six of Daylight UI's settings", function()
    local DUI, ns = load({ on = false })
    ns.Workspace.Open("combattext")
    stub.RunTimers()
    local held, drawn, refresh = 0, 0, ns.Workspace.Refresh
    ns.Workspace.Refresh = function(...) drawn = drawn + 1; return refresh(...) end
    ns.me.On("SettingChanged", function(scope) if scope == "general" then held = held + 1 end end)
    ns.Daylight.SetOwn("combattext.enabled", true)
    T.eq(held, 6, "Daylight UI tells of each")
    T.eq(drawn, 1, "one redraw")
    DUI:Set("general", "sct.enabled", DUI:Get("general", "sct.enabled") ~= true)
    T.eq(drawn, 2, "a change of its own is drawn at once")
    ns.Workspace.Close()
    clean()
end)
