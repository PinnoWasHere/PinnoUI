local stub = require("stub")
local PW = require("plates_world")

-- PinnoUI's combat text (CombatText.lua) over the target's nameplate, which nothing may measure, and around the character.

stub.onReset = stub.onReset or {}
table.insert(stub.onReset, function() _G.C_CVar = nil end)
local cvars, group, instance, target

local function load(o)
    o = o or {}
    cvars = { floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextPetMeleeDamage_v2 = "1", floatingCombatTextPetSpellDamage_v2 = "0" }
    group, instance, target = false, false, "nameplate1"
    PW.measureErrors = 0
    local DUI, ns = PW.load({ on = false, module = true, units = { nameplate1 = PW.mob(), nameplate2 = PW.mob("Second") }, before = function()
        _G.IsInGroup = function() return group end
        _G.C_CVar = { GetCVar = function(k) return cvars[k] end, SetCVar = function(k, v) cvars[k] = v end }
        _G.IsInInstance = function() return instance end
        if o.before then o.before() end
    end })
    _G.IsInInstance = function() return instance end
    local plate, attack = C_NamePlate.GetNamePlateForUnit, UnitCanAttack
    C_NamePlate.GetNamePlateForUnit = function(unit)
        if unit == "target" then return target and target ~= "far" and plate(target) or nil end
        return plate(unit)
    end
    _G.UnitCanAttack = function(who, unit) return unit == "target" and target ~= nil or attack(who, unit) end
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
        for _ = 1, 120 do step(L, 1 / 60) end
        T.eq(#lines(L), 0)
        T.eq(L.View().bursts, 0)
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
    T.falsy(l.bursting)
    step(L, 2)
    T.eq(#lines(L), 0)
    clean()
end)

T.test("combat text: a stream holds six lines and at most six bursts up", function()
    local _, _, L = load()
    for i = 1, 12 do hit("nameplate1", "WOUND", "CRITICAL", i) end
    T.eq(L.View().bursts, 6)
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
    T.eq(#L.View().streams, 5, "three around you, the old one and the new")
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

-- == Where the lines come up ==

local function at(line)
    local _, to, _, x, y = line.frame:GetPoint(1)
    return to, x, y
end

T.test("combat text: your hits come over your target's nameplate, once each", function()
    local _, ns, L = load()
    hit("nameplate1", "WOUND", "", 412)
    hit("target", "WOUND", "", 412)
    T.eq(#lines(L), 1, "the game tells of it twice")
    local _, plate = select(1, at(lines(L)[1])):GetPoint(1)
    T.eq(plate, C_NamePlate.GetNamePlateForUnit("nameplate1"))
    hit("nameplate2", "WOUND", "", 7)
    T.eq(#lines(L), 1, "not another enemy's")
    ns.Daylight.SetOwn("combattext.foes", "all")
    hit("nameplate2", "WOUND", "", 7)
    T.eq(#lines(L), 2)
    clean()
end)

T.test("combat text: a target with no nameplate has your hits over your character", function()
    local _, _, L = load()
    target = "far"
    hit("target", "WOUND", "CRITICAL", stub.Secret(412))
    T.eq(#L.Yours("hit").lines, 1)
    hit("target", "HEAL", "", 412)
    T.eq(#L.Yours("hit").lines, 1)
    clean()
end)

T.test("combat text: around your character, every hit on your target goes there, and its mover is there to move it", function()
    local _, ns, L = load({ set = { foes = "around" } })
    hit("nameplate1", "WOUND", "", 412)
    hit("target", "WOUND", "", 412)
    hit("nameplate2", "WOUND", "", 412)
    T.eq(#L.Yours("hit").lines, 1)
    T.eq(#lines(L), 1)
    clean()
end)

T.test("combat text: what you take goes up the left of your character and your healing up the right, both bowed out", function()
    local _, _, L = load({ set = { time = 2 } })
    hit("player", "WOUND", "", stub.Secret(298))
    hit("player", "HEAL", "", stub.Secret(240))
    local hurt, heal = L.Yours("hurt").lines[1], L.Yours("heal").lines[1]
    local _, x0, y0 = at(hurt)
    for _ = 1, 60 do step(L, 1 / 60) end
    local _, x1, y1 = at(hurt)
    local _, x2 = at(heal)
    T.truthy(x1 < x0 - 10, "out to the left by its middle")
    T.near(x2, -x1, 1e-6, "the other side is its mirror")
    T.truthy(y0 < 0 and y1 > y0 + 40, "from under the middle and up")
    for _ = 1, 50 do step(L, 1 / 60) end
    local _, x3, y3 = at(hurt)
    T.truthy(x3 > x1 and y3 > 0, "and back in over it")
    clean()
end)

-- == Every look, setting and kind of report ==

local REPORTS = { { "WOUND", "", 412 }, { "WOUND", "CRITICAL", 1386 }, { "WOUND", "ABSORB", 20 }, { "WOUND", "BLOCK", 0 }, { "HEAL", "", 240 },
    { "HEAL", "CRITICAL", 1918 } }
for _, word in ipairs({ "MISS", "DODGE", "PARRY", "BLOCK", "RESIST", "IMMUNE", "EVADE", "ABSORB", "DEFLECT", "REFLECT" }) do
    REPORTS[#REPORTS + 1] = { word, "", 0 }
end

for _, look in ipairs({ "ink", "tags", "bursts" }) do
    T.test("combat text: each report, place and setting in " .. look .. ", alone, in a group and in an instance", function()
        local _, ns, L = load({ set = { look = look } })
        local function walk(where)
            for _, hidden in ipairs({ false, true }) do
                for _, e in ipairs(REPORTS) do
                    for _, unit in ipairs({ "nameplate1", "target", "player" }) do
                        for _, s in ipairs(L.View().streams) do L.View():Clear(s) end
                        hit(unit, e[1], e[2], hidden and stub.Secret(e[3]) or e[3])
                        local heal = e[1] == "HEAL"
                        local want = 1
                        if unit ~= "player" and (L.Handed() or where == "off" or heal or unit == "target") then want = 0 end
                        T.eq(#lines(L), want, table.concat({ look, where, unit, e[1], e[2], tostring(hidden) }, " "))
                        for _ = 1, 3 do step(L, 0.1) end
                    end
                end
            end
        end
        for _, where in ipairs({ "target", "all", "around", "off" }) do
            ns.Daylight.SetOwn("combattext.foes", where)
            stub.RunTimers()
            walk(where)
        end
        ns.Daylight.SetOwn("combattext.foes", "target")
        ns.Daylight.SetOwn("combattext.numbers", "short")
        for key, v in pairs({ size = 2, time = 4, alpha = 0.5, over = 200 }) do ns.Daylight.SetOwn("combattext." .. key, v) end
        walk("target")
        group = true
        fire("GROUP_ROSTER_UPDATE")
        T.truthy(L.Handed())
        walk("target")
        group, instance = false, true
        fire("PLAYER_ENTERING_WORLD")
        T.truthy(L.Handed())
        walk("target")
        clean()
    end)
end

-- == The settings page ==

local function preview(ns)
    ns.Workspace.Open("combattext")
    stub.RunTimers()
    return ns.WorkspaceCombatTextPreview.View()
end
local function played(view)
    local out = {}
    for _, s in ipairs(view.streams) do for _, l in ipairs(s.lines) do out[#out + 1] = l end end
    return out
end
local function run(view, seconds, each)
    for _ = 1, math.floor(seconds * 30) do
        for _, f in ipairs({ view.host:GetChildren() }) do if f:GetScript("OnUpdate") then stub.RunOnUpdate(f, 1 / 30) end end
        if each then each() end
    end
end

T.test("combat text: the preview plays every kind over and over, and is never empty", function()
    local _, ns = load()
    local view = preview(ns)
    local seen, least = {}, 99
    run(view, 6, function()
        local all = played(view)
        least = math.min(least, #all)
        for _, l in ipairs(all) do seen[l.kind .. (l.crit and " critical" or "")] = true end
    end)
    for _, kind in ipairs({ "hit", "hit critical", "hurt", "hurt critical", "heal", "heal critical", "miss" }) do T.truthy(seen[kind], kind) end
    T.truthy(least >= 2, "at its emptiest it shows " .. least)
    ns.Workspace.Close()
    clean()
end)

T.test("combat text: a changed setting shows on every line of the preview at once", function()
    local _, ns = load()
    local view = preview(ns)
    local function set(key, v)
        ns.Daylight.SetOwn("combattext." .. key, v)
        ns.Workspace.Refresh()
        stub.RunTimers()
        local all = played(view)
        T.truthy(#all > 0, key)
        return all
    end
    for _, l in ipairs(set("look", "tags")) do T.eq(l.look, "tags") end
    local was = {}
    for i, l in ipairs(played(view)) do was[i] = l.z end
    for i, l in ipairs(set("size", 2)) do T.truthy(l.z > was[i] * 1.8) end
    set("alpha", 0.5)
    for _, l in ipairs(played(view)) do T.truthy(l.frame:GetAlpha() <= 0.5) end
    for _, l in ipairs(set("misses", false)) do T.truthy(l.kind ~= "miss") end
    for _, l in ipairs(set("heal", false)) do T.truthy(l.kind ~= "heal") end
    set("heal", true)
    for _, l in ipairs(set("foes", "off")) do T.truthy(l.kind ~= "hit") end
    ns.Workspace.Close()
    clean()
end)

T.test("combat text: Daylight UI's settings that do nothing meanwhile have no row, and are back with PinnoUI's off", function()
    local DUI, ns = load()
    local function shown()
        local out = {}
        ns.Workspace.Open("combattext")
        for tab = 3, #ns.Workspace.TabLabels("combattext") do
            ns.Workspace.SelectTab(tab)
            stub.RunTimers()
            for _, row in ipairs(ns.Workspace.Window().page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if type(c) == "table" and c.o and c.o.label and not (c.o.hidden and c.o.hidden()) then out[c.o.label] = true end
                end
            end
        end
        ns.Workspace.Close()
        return out
    end
    local on = shown()
    for _, name in ipairs({ "Procs you can use", "Absorb shields gained", "Combat text font", "Right stream text size", "Top stream text size",
        "Damage number font" }) do T.truthy(on[name], name) end
    for _, name in ipairs({ "Melee and ranged hits", "Heals", "Combat text preset", "Crit style", "Left stream text size" }) do T.falsy(on[name], name) end
    DUI:Set("general", "sct.kinds.shield.stream", "hits")
    T.truthy(shown()["Left stream text size"], "a message sent to it brings its rows back")
    turn(ns, false)
    local off = shown()
    for _, name in ipairs({ "Melee and ranged hits", "Heals", "Combat text preset", "Crit style", "Left stream text size" }) do T.truthy(off[name], name) end
    clean()
end)

T.test("combat text: the sample of Daylight UI's messages has no gap for a kind that is off", function()
    local _, ns = load()
    local root = CreateFrame("Frame", nil, UIParent)
    local frame, lay = ns.Daylight.CombatText.NewSample(root)
    lay(560, 220)
    local got = {}
    ns.Daylight.CombatText.Paint(function(_, _, info) if info then got[#got + 1] = info.kind end end)
    local clock
    for _, f in ipairs({ frame:GetChildren() }) do if f:GetScript("OnUpdate") then clock = f end end
    for i = 1, 12 do
        local before = #got
        stub.RunOnUpdate(clock, 0.5)
        T.truthy(#got > before, "message " .. i)
        T.falsy(got[#got] == "hit" or got[#got] == "heal", "PinnoUI's own are not in it")
    end
    clean()
end)

-- == The slam of a critical hit ==

for _, look in ipairs({ "ink", "tags", "bursts" }) do
    T.test("combat text: a critical one slams in " .. look .. ": larger, a burst as it lands, a shake, a hold and then the rise", function()
        local _, _, L = load({ set = { look = look } })
        hit("nameplate1", "WOUND", "CRITICAL", stub.Secret(1386))
        local l = lines(L)[1]
        T.truthy(l.z >= 1.8 * 20 * l.k, "larger")
        T.falsy(l.bits[1], "no burst before it lands")
        step(L, 0.08)
        local _, x0, y0 = at(l)
        for _ = 1, 3 do step(L, 0.02) end
        T.eq(#l.bits, 3)
        T.truthy(l.bits[1]:IsShown())
        local _, x1 = at(l)
        T.truthy(math.abs(x1 - x0) > 0.5, "it shakes")
        step(L, 0.15)
        local _, _, y2 = at(l)
        T.near(y2, y0, 2, "it holds, but for the end of the shake")
        for _ = 1, 20 do step(L, 0.02) end
        local _, _, y3 = at(l)
        T.truthy(y3 > y2 + 2, "then it rises")
        T.falsy(l.bits[1]:IsShown(), "the burst is gone")
        T.eq(L.View().bursts, 0)
        T.eq(#l.copies, look == "ink" and 8 or 0)
        clean()
    end)
end
