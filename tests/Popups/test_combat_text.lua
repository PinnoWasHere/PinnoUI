local stub = require("stub")
local PW = require("plates_world")

-- PenUltimate UI's combat text (CombatText.lua) beside the target's nameplate, which nothing may measure, and around the character.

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

local function hit(unit, action, flag, amount, school) stub.FireEvent("UNIT_COMBAT", unit, action, flag or "", amount or 0, school or 1) end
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
-- Your hits at the spot of their own.
local function spotted(L)
    local n = 0
    for _, s in pairs(L.Yours("hit").at) do n = n + #s.lines end
    return n
end
-- Where a line stands from what its lane hangs on, in px, then that and its side.
local function from(line)
    local _, lane, _, x, y = line.frame:GetPoint(1)
    local _, bar, side, x1, y1 = lane:GetPoint(1)
    return (x + x1) / line.unit, (y + y1) / line.unit, bar, side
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

T.test("combat text: a hit reported for a unit the game gives no nameplate for is left out, and raises no error", function()
    local _, ns, L = load()
    for _, foes in ipairs({ "target", "all", "spot" }) do
        ns.Daylight.SetOwn("combattext.foes", foes)
        for _, unit in ipairs({ "targettarget", "focustarget", "pettarget", "mouseovertarget", "party1target", "raid12target", "nameplate1target",
            "targettargettarget", "focus", "pet", "mouseover", "party1", "raid12", "boss1", "arena1" }) do hit(unit, "WOUND", "", 53) end
        T.eq(#lines(L), 0, foes)
    end
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 1, "the target's own hits still come")
    clean()
end)

T.test("combat text: off, nothing shows or is taken", function()
    local _, _, L = load({ on = false })
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 0)
    T.eq(cvars.floatingCombatTextCombatDamage_v2, "1")
    clean()
end)

for _, look in ipairs({ "ink", "tags", "basic" }) do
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
        for _ = 1, 140 do step(L, 1 / 60) end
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

T.test("combat text: a hit fades in, goes up its side, makes room for the next there and fades out", function()
    local _, _, L = load()
    hit("nameplate1", "WOUND", "", 412)
    local first = lines(L)[1]
    T.eq(first.frame:GetAlpha(), 0)
    local _, was = from(first)
    for _ = 1, 20 do
        step(L, 1 / 60)
        local _, y = from(first)
        T.truthy(y >= was)
        was = y
    end
    T.eq(first.frame:GetAlpha(), 1)
    hit("nameplate1", "WOUND", "", 7)
    hit("nameplate1", "WOUND", "", 8)
    local _, y = from(first)
    T.near(y, was, 1e-6, "it does not jump")
    step(L, 0.2)
    local same
    for _, l in ipairs(lines(L)) do
        if l ~= first and select(2, l.frame:GetPoint(1)) == select(2, first.frame:GetPoint(1)) then same = l end
    end
    local _, y0 = from(same)
    local _, y1 = from(first)
    T.truthy(y1 - y0 >= first.room * 0.95, "it makes room")
    for _ = 1, 90 do
        step(L, 1 / 60)
        if first.frame:GetAlpha() < 1 then break end
    end
    local a = first.frame:GetAlpha()
    T.truthy(a > 0 and a < 1, "on its way out: " .. a)
    clean()
end)

T.test("combat text: the plus and minus signs go with Daylight UI's own setting", function()
    local DUI, _, L = load()
    local function says(unit, action)
        L.Clear()
        hit(unit, action, "", 298)
        return said(lines(L)[1])
    end
    T.eq(says("player", "WOUND") .. " " .. says("player", "HEAL") .. " " .. says("nameplate1", "WOUND"), "-298 +298 298")
    DUI:Set("general", "sct.signs", false)
    T.eq(says("player", "WOUND") .. " " .. says("player", "HEAL"), "298 298")
    clean()
end)

T.test("combat text: hits are in their school's color once the player asks for it, critical ones never", function()
    for _, look in ipairs({ "ink", "tags", "basic" }) do
        local _, ns, L = load({ set = { look = look } })
        local function inks(...)
            L.Clear()
            hit(...)
            local l = lines(L)[1]
            local r, g, b = l.text:GetTextColor()
            return table.concat({ r, g, b }, " "), l.school
        end
        local plain = inks("nameplate1", "WOUND", "", stub.Secret(5), 4)
        T.eq(plain, (inks("nameplate1", "WOUND", "", stub.Secret(5), 1)), "off, one color: " .. look)
        ns.Daylight.SetOwn("combattext.schools", true)
        for bits, key in pairs({ [2] = "Holy", [4] = "Fire", [8] = "Nature", [16] = "Frost", [32] = "Shadow", [64] = "Arcane", [36] = "Fire" }) do
            for _, unit in ipairs({ "nameplate1", "player" }) do
                local ink, school = inks(unit, "WOUND", "", stub.Secret(5), bits)
                T.eq(school, key, unit .. " " .. bits)
                local want = look == "tags" and L.Get("InkColor") or L.Get(key .. "Color")
                T.eq(ink, table.concat(want, " ", 1, 3), look .. " " .. key)
            end
        end
        for _, bits in ipairs({ 1, stub.Secret(4) }) do
            local ink, school = inks("nameplate1", "WOUND", "", 5, bits)
            T.eq(ink, plain)
            T.eq(school, nil)
        end
        T.eq(select(2, inks("nameplate1", "WOUND", "CRITICAL", 5, 4)), nil)
        T.eq(select(2, inks("player", "HEAL", "", 5, 2)), nil, "a heal is a heal")
        clean()
    end
end)

local function inked(tx) return table.concat({ tx:GetVertexColor() }, " ", 1, 3) end
local function colored(L, key) return table.concat(L.Get(key .. "Color"), " ", 1, 3) end
local function up(kept)
    local n = 0
    for _, t in pairs(kept or {}) do if t:IsShown() then n = n + 1 end end
    return n
end

T.test("combat text: a miss is on a dark burst that keeps still, in every look and on both sides", function()
    for _, look in ipairs({ "ink", "tags", "basic" }) do
        local _, ns, L = load({ set = { look = look } })
        for _, unit in ipairs({ "nameplate1", "player" }) do
            L.Clear()
            hit(unit, "PARRY")
            local l = lines(L)[1]
            T.truthy(l.pow.on and l.pow.art[2]:IsShown(), look)
            T.eq(inked(l.pow.art[2]), colored(L, "MissTag"))
            for _, t in pairs(l.pow.copies) do T.eq(t:GetText(), l.text:GetText()) end
            for _, g in pairs(l.moves) do T.falsy(g:IsPlaying(), "it keeps still") end
            L.Clear()
            hit(unit, "WOUND", "", 5)
            T.falsy(lines(L)[1].pow.on, "a plain hit has none")
        end
        ns.Pow.Speaks = function() return false end
        L.Clear()
        hit("nameplate1", "PARRY")
        T.falsy(lines(L)[1].pow.on, "letters alone where a burst's cannot write the language")
        clean()
    end
end)

T.test("combat text: a critical one of Paper tags is a torn tag over a red one, green for a heal, in whole with a hidden amount", function()
    local _, _, L = load({ set = { look = "tags" } })
    for _, e in ipairs({ { "PowBurst", "nameplate1", "WOUND" }, { "HurtTag", "player", "WOUND" }, { "Heal", "player", "HEAL" } }) do
        L.Clear()
        hit(e[2], e[3], "CRITICAL", stub.Secret(1386))
        local l = lines(L)[1]
        T.eq(up(l.torn), 14, "four layers of three parts, and the small tag with its word")
        for part = 1, 3 do
            T.eq(inked(l.torn[6 + part]), colored(L, e[1]), e[1])
            T.eq(inked(l.torn[12 + part]), colored(L, "Crit"))
        end
        T.eq(l.torn.words:GetText(), "CRIT!")
        for _, fs in ipairs({ l.text, l.torn.words }) do T.eq((select(3, fs:GetFont())), "SLUG", "turned letters are drawn from their outlines") end
        T.truthy(l.moves.land:IsPlaying())
        T.falsy(l.pow and l.pow.on)
    end
    L.Clear()
    hit("player", "WOUND", "", 5)
    local l = lines(L)[1]
    T.eq(up(l.torn), 0, "a plain hit has none of it")
    clean()
end)

T.test("combat text: a critical one of Basic is large letters with strokes at both sides in their color, and keeps still once it is down", function()
    local _, _, L = load({ set = { look = "basic" } })
    hit("nameplate1", "WOUND", "", 5)
    local small = lines(L)[1].z
    L.Clear()
    hit("nameplate1", "WOUND", "CRITICAL", stub.Secret(1386))
    local l = lines(L)[1]
    T.truthy(l.z > 1.8 * small)
    T.eq(up(l.strokes), 4)
    for _, side in ipairs({ -2, 2 }) do T.eq(inked(l.strokes[side]), colored(L, "Crit")) end
    T.eq(#l.copies, 8, "a heavy line round the letters")
    l.moves.land:Stop()
    l.moves.land:GetScript("OnFinished")(l.moves.land)
    T.falsy(l.moves.beat and l.moves.beat:IsPlaying())
    L.Clear()
    hit("player", "HEAL", "", 5)
    T.eq(up(lines(L)[1].strokes), 0)
    clean()
end)

T.test("combat text: a player who had Bursts has Ink letters", function()
    local _, _, L = load({ set = { look = "bursts" } })
    hit("nameplate1", "WOUND", "", 5)
    T.eq(lines(L)[1].look, "ink")
    clean()
end)

T.test("combat text: each school's color is its own in every color preset, not one of the shared colors", function()
    local _, ns = load()
    local seen = {}
    for _, one in ipairs({ "Hurt", "Warn", "Heal", "Crit" }) do seen[ns.Style.ToHex(ns.DEFAULTS.combattext[one .. "Color"])] = one end
    for _, one in ipairs(ns.Style.COMBAT_TEXT.schools) do
        local hex = ns.Style.ToHex(ns.DEFAULTS.combattext[one[2] .. "Color"])
        T.eq(seen[hex], nil, one[2] .. " is " .. hex)
        seen[hex] = one[2]
    end
end)

T.test("combat text: a font the player picks is on the numbers and the short messages, and a wide one gets more room", function()
    local DUI, ns, L = load()
    local face
    local font = ns.Render.Font
    ns.Render.Font = function(fs, key, ...)
        face = key
        return font(fs, key, ...)
    end
    local function file(kind)
        L.Clear()
        face = nil
        hit("nameplate1", "WOUND", kind or "", stub.Secret(412))
        return face and ns.Media.FontFile(face) or (lines(L)[1].text:GetFont()), lines(L)[1]
    end
    local comic, burst = ns.Media.FontFile(ns.Style.COMBAT_TEXT.face), file("CRITICAL")
    T.eq((file()), comic, "automatic is the comic letters")
    T.eq(L.Fits(), ns.Style.COMBAT_TEXT.fits)
    DUI:Set("general", "damage.sctFont", "lsm:Pinno Test")
    local fontFile, wide = ns.Media.FontFile, "Interface\\Fonts\\Wide.ttf"
    ns.Media.FontFile = function(key) return key == "lsm:Pinno Test" and wide or fontFile(key) end
    local text = ns.Render.Text
    ns.Render.Text = function(...)
        local fs = text(...)
        local width = fs.GetStringWidth
        fs.GetStringWidth = function() return width(fs) * (fs:GetFont() == wide and 2 or 1) end
        return fs
    end
    local got, line = file()
    T.eq(got, wide)
    T.near(L.Fits(), 2 * ns.Style.COMBAT_TEXT.fits, 1e-6)
    T.near(line.wide, L.Fits() * line.z, 1e-6)
    T.eq((file("CRITICAL")), burst, "a beating burst keeps its own")
    local fs = ns.Render.Text(CreateFrame("Frame", nil, UIParent))
    ns.ShortMessages.Letters(fs, 20)
    T.eq((fs:GetFont()), wide)
    clean()
end)

T.test("combat text: with motion off a line comes and goes whole", function()
    local _, ns, L = load()
    ns.Passage.Moves = function() return false end
    hit("nameplate1", "WOUND", "CRITICAL", 412)
    local l = lines(L)[1]
    T.eq(l.frame:GetAlpha(), 1)
    T.falsy(l.bursting)
    for _, g in pairs(l.moves) do T.falsy(g:IsPlaying()) end
    step(L, 3)
    T.eq(#lines(L), 0)
    clean()
end)

T.test("combat text: a place around you holds six lines and at most six bursts up", function()
    local _, _, L = load()
    for i = 1, 12 do hit("player", "WOUND", "CRITICAL", i) end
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
    T.eq(#lines(L), 2)
    step(L, 0.1)
    T.truthy(lines(L)[1].frame:GetAlpha() > 0)
    step(L, 0.2)
    T.eq(#lines(L), 1)
    step(L, 3)
    T.eq(#L.View().streams, 2, "a lane goes with its last line")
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

T.test("combat text: Daylight UI leaves out what PenUltimate UI shows, and has it back after", function()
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
-- off, it puts them back. Its handler runs before PenUltimate UI's.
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

    -- It is on as PenUltimate UI's comes up, as at a login.

    glowey(true)
    turn(ns, true)
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 0, "its number alone")
    T.eq(cvars[NAME], "0")
    glowey(false)
    hit("nameplate1", "WOUND", "", 412)
    T.eq(#lines(L), 1, "PenUltimate UI's alone")
    T.eq(cvars[NAME], "0")
    glowey(true)
    T.eq(cvars[NAME], "0", "PenUltimate UI does not put the game's back under it")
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

T.test("combat text: where Glowey's Essentials leaves you to Daylight UI's text, PenUltimate UI shows you", function()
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

T.test("combat text: your hits come at your target's nameplate, once each", function()
    local _, ns, L = load()
    hit("nameplate1", "WOUND", "", 412)
    hit("target", "WOUND", "", 412)
    T.eq(#lines(L), 1, "the game tells of it twice")
    local _, _, bar = from(lines(L)[1])
    T.eq(bar, ns.Daylight.Plates.Bar(C_NamePlate.GetNamePlateForUnit("nameplate1")) or C_NamePlate.GetNamePlateForUnit("nameplate1"))
    hit("nameplate2", "WOUND", "", 7)
    T.eq(#lines(L), 1, "not another enemy's")
    ns.Daylight.SetOwn("combattext.foes", "all")
    hit("nameplate2", "WOUND", "", 7)
    T.eq(#lines(L), 2)
    clean()
end)

T.test("combat text: your hits go left and right in turn, all to the right, or stand in a list", function()
    local _, ns, L = load()
    local function sides(n)
        local out = {}
        L.Clear()
        for _ = 1, n do hit("nameplate1", "WOUND", "", stub.Secret(412)) end
        for _ = 1, 30 do step(L, 1 / 60) end
        for _, l in ipairs(lines(L)) do out[#out + 1] = select(4, from(l)) end
        table.sort(out)
        return table.concat(out, " ")
    end
    local plate = ns.Daylight.Plates.Bar(C_NamePlate.GetNamePlateForUnit("nameplate1"))
    if plate then
        T.eq(sides(4), "LEFT LEFT RIGHT RIGHT")
        ns.Daylight.SetOwn("combattext.beside", "right")
        T.eq(sides(3), "RIGHT RIGHT RIGHT")
    end
    ns.Daylight.SetOwn("combattext.beside", "list")
    L.Clear()
    for i = 1, 4 do
        hit("nameplate1", "WOUND", "", i)
        step(L, 0.3)
    end
    local last
    for _, l in ipairs(lines(L)) do
        local _, y = from(l)
        T.truthy(not last or last - y >= l.room * 0.95, "the newest at the foot, a line apart")
        last = y
    end
    clean()
end)

T.test("combat text: one critical hit at a time has a place of its own by the nameplate, and the next one knocks it out", function()
    for _, way in ipairs({ "sides", "right", "list" }) do
        local _, _, L = load({ set = { beside = way } })
        hit("nameplate1", "WOUND", "CRITICAL", stub.Secret(1386))
        local first = lines(L)[1]
        for _ = 1, 30 do step(L, 1 / 60) end
        local x, y = from(first)
        T.eq(first.frame:GetAlpha(), 1)
        for i = 1, 8 do hit("nameplate1", "WOUND", "", i) end
        for _ = 1, 30 do step(L, 1 / 60) end
        local x1, y1 = from(first)
        T.eq(x1, x, "no hit moves it")
        T.eq(y1, y)
        for _, l in ipairs(lines(L)) do
            if not l.crit then
                local hx, hy = from(l)
                T.truthy(math.abs(hx - x) > l.wide / 2 or math.abs(hy - y) > l.room / 2, way .. ": no hit stands on it")
            end
        end
        hit("nameplate1", "WOUND", "CRITICAL", stub.Secret(99))
        T.eq(first.going, true, "on its way at once")
        step(L, 0.2)
        local crits = 0
        for _, l in ipairs(lines(L)) do crits = crits + (l.crit and 1 or 0) end
        T.eq(crits, 1)
        clean()
    end
end)

T.test("combat text: a critical hit stays longer than the others, each for the time set", function()
    local _, ns, L = load()
    hit("nameplate1", "WOUND", "", 5)
    hit("nameplate1", "WOUND", "CRITICAL", 5)
    T.near(lines(L)[1].lasts, 1.8, 1e-6)
    T.near(lines(L)[2].lasts, 2.6, 1e-6)
    ns.Daylight.SetOwn("combattext.critTime", 5)
    hit("nameplate1", "WOUND", "CRITICAL", 5)
    for _ = 1, 45 do step(L, 0.1) end
    T.eq(#lines(L), 1)
    step(L, 0.6)
    T.eq(#lines(L), 0)
    clean()
end)

T.test("combat text: a target with no nameplate has your hits at the spot of their own", function()
    local _, _, L = load()
    target = "far"
    hit("target", "WOUND", "CRITICAL", stub.Secret(412))
    T.eq(spotted(L), 1)
    hit("target", "HEAL", "", 412)
    T.eq(spotted(L), 1)
    clean()
end)

T.test("combat text: with your hits at one spot, every hit on your target goes there", function()
    local _, _, L = load({ set = { foes = "spot" } })
    hit("nameplate1", "WOUND", "", 412)
    hit("target", "WOUND", "", 412)
    hit("nameplate2", "WOUND", "", 412)
    T.eq(spotted(L), 1)
    T.eq(#lines(L), 1)
    clean()
end)

T.test("combat text: a place that is no longer a choice is the usual one", function()
    local _, _, L = load({ set = { foes = "around" } })
    hit("nameplate1", "WOUND", "", 412)
    T.eq(spotted(L), 0)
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

for _, look in ipairs({ "ink", "tags", "basic" }) do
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
        for _, where in ipairs({ "target", "all", "spot", "off" }) do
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

T.test("combat text: in a window too small for the preview, a number that comes later is as large as those that were up", function()
    local _, ns = load()
    local view = preview(ns)
    local unit = played(view)[1].unit
    local world = ns.WorkspaceCombatTextPreview.Shown("numbers").host:GetParent():GetParent():GetParent()
    world:SetScale(world:GetScale() / 2)
    local n = 0
    run(view, 6, function()
        for _, l in ipairs(played(view)) do
            T.truthy(math.abs(l.unit - unit) < 1e-6, l.unit .. " for " .. unit)
            n = n + 1
        end
    end)
    T.truthy(n > 0)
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

T.test("combat text: Daylight UI's settings that do nothing meanwhile have no row, and are back with PenUltimate UI's off", function()
    local DUI, ns = load()
    local function shown()
        local out = {}
        ns.Workspace.Open("combattext")
        for tab = 3, #ns.Workspace.TabLabels("combattext") do                      -- Messages, Game's numbers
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
    for _, name in ipairs({ "Procs you can use", "Absorb shields gained", "Text size right of you", "Text size above you", "Ready spell size above you",
        "Message amounts", "Names of who shields you", "Damage number font" }) do T.truthy(on[name], name) end
    for name in pairs(on) do T.falsy(name:lower():find("stream", 1, true), name) end
    for _, name in ipairs({ "Melee and ranged hits", "Heals", "Combat text preset", "Crit style", "Text size left of you", "Message outline",
        "Message shadow", "Message slanted mark", "Plus and minus signs", "Ready spell size right of you", "Travel distance above you" }) do T.falsy(on[name], name) end
    ns.Daylight.SetOwn("combattext.notes", false)
    local plain = shown()
    for _, name in ipairs({ "Message outline", "Message shadow", "Message slanted mark", "Crit style" }) do T.truthy(plain[name], name) end
    ns.Daylight.SetOwn("combattext.notes", true)
    DUI:Set("general", "sct.kinds.shield.on", false)
    local bare = shown()
    for _, name in ipairs({ "Text size right of you", "Message amounts", "Names of who shields you" }) do T.falsy(bare[name], name) end
    DUI:Set("general", "sct.kinds.shield.on", true)
    DUI:Set("general", "sct.kinds.shield.stream", "hits")
    T.truthy(shown()["Text size left of you"], "a message sent to it brings its rows back")
    turn(ns, false)
    local off = shown()
    for _, name in ipairs({ "Melee and ranged hits", "Heals", "Combat text preset", "Crit style", "Text size left of you" }) do T.truthy(off[name], name) end
    clean()
end)

T.test("combat text: the sample of Daylight UI's messages has no gap for a kind that is off", function()
    local _, ns = load()
    local root = CreateFrame("Frame", nil, UIParent)
    local sample = ns.Daylight.CombatText.NewSample(root)
    local got = {}
    ns.Daylight.CombatText.Paint(function(_, _, info) if info then got[#got + 1] = info.kind end end)
    for i = 1, 12 do
        local before = #got
        sample.Next()
        T.truthy(#got > before, "message " .. i)
        T.falsy(got[#got] == "hit" or got[#got] == "heal", "PenUltimate UI's own are not in it")
    end
    clean()
end)

-- The preview of tab, drawn, and its clock.
local function stage(ns, tab, what)
    ns.Workspace.Open("combattext")
    ns.Workspace.SelectTab(tab)
    stub.RunTimers()
    return ns.WorkspaceCombatTextPreview.Shown(what)
end

T.test("combat text: a short message in the previews grows about its own middle", function()
    local _, ns = load()
    for tab, what in pairs({ [1] = "numbers", [3] = "messages" }) do
        local p, sizes = stage(ns, tab, what), {}
        for _ = 1, 30 * 12 do
            stub.RunOnUpdate(p.clock, 1 / 30)
            local root = p.sample and p.sample.anchors.notes:GetParent()
            if root and root:GetScript("OnUpdate") then stub.RunOnUpdate(root, 1 / 30) end
            local _, _, _, x, y = p.says[2]:GetPoint(1)
            sizes[p.says[2]:GetScale()] = true

            -- An offset counts in the message's own scale, so it would carry the message about as it grows.

            T.eq((x or 0) == 0 and (y or 0) == 0, true, what .. ": it stays on its spot")
        end
        local n = 0
        for _ in pairs(sizes) do n = n + 1 end
        T.truthy(n > 2, what .. ": it grew and shrank")
    end
    ns.Workspace.Close()
end)

T.test("combat text: the messages' preview has them over and beside you, clear of each other, and the warning alone", function()
    local DUI, ns = load()
    local p = stage(ns, 3, "messages")
    T.truthy(p.areas.notes:IsShown() and p.areas.heals:IsShown(), "over you and right of you")
    T.falsy(p.areas.hits and p.areas.hits:IsShown(), "nothing comes on the left")
    local warned, most = false, 0
    for _ = 1, 30 * 20 do
        stub.RunOnUpdate(p.clock, 1 / 30)
        for _, id in ipairs({ "notes", "heals" }) do most = math.max(most, p.sample.Up(id)) end
        if ns.Passage.Shown(p.says[2]) then
            warned = true
            T.eq(p.sample.Up("notes"), 0, "no message under the warning")
        end
        local root = p.sample.anchors.notes:GetParent()
        if root:GetScript("OnUpdate") then stub.RunOnUpdate(root, 1 / 30) end
    end
    T.truthy(most > 0 and warned, "both came")
    DUI:Set("general", "sct.kinds.shield.stream", "hits")
    ns.Workspace.Refresh()
    stub.RunTimers()
    T.truthy(p.areas.hits:IsShown() and not p.areas.heals:IsShown(), "a message sent to the left shows there")
    for _, motion in ipairs({ "slant", "rise", "fall", "arc", "fountain", "stack" }) do
        for _, align in ipairs({ "LEFT", "CENTER", "RIGHT" }) do
            for _, id in ipairs({ "notes", "hits" }) do
                DUI:Set("general", "sct.streams." .. id .. ".motion", motion)
                DUI:Set("general", "sct.streams." .. id .. ".align", align)
                DUI:Set("general", "sct.streams." .. id .. ".dist", 200)
            end
            ns.Workspace.Refresh()
            stub.RunTimers()
        end
    end
    ns.Workspace.Close()
    clean()
end)

T.test("combat text: the game's numbers have the same enemy and figure in their preview", function()
    local _, ns = load()
    local p = stage(ns, 4, "game")
    T.truthy(p.game and p.enemy:IsShown() and p.figure.frame:IsShown())
    ns.Workspace.Close()
    clean()
end)

T.test("combat text: the preview has your character and a dummy the game knows, and your class's figure until yours is there", function()
    local _, ns = load()
    local asked, units, make, goal, fade = {}, {}, CreateFrame, {}, ns.Daylight.Fade
    ns.Daylight.Fade = function(f, to, ...) goal[f] = to return fade(f, to, ...) end
    CreateFrame = function(kind, ...)
        local f = make(kind, ...)
        if kind == "PlayerModel" then
            f.SetCreature = function(_, id) asked[#asked + 1] = id end
            f.SetUnit = function(_, unit) units[#units + 1] = unit end
        end
        return f
    end
    local p = stage(ns, 1, "numbers")
    CreateFrame = make
    local function wait(s) for _ = 1, s * 30 do stub.RunOnUpdate(p.clock, 1 / 30) end end
    T.eq(units[1], "player")
    T.eq(p.body:GetAlpha(), 0, "nothing to see before it is loaded")
    T.truthy(p.figure.frame:GetAlpha() > 0, "the figure stands in")
    p.body:GetScript("OnModelLoaded")(p.body)
    p.dummy.id = #asked
    wait(2)
    T.eq(#asked, p.dummy.id + 1, "the first dummy never came, so the next one is asked for")
    p.dummy:GetScript("OnModelLoaded")(p.dummy)
    local last = #asked
    wait(6)
    T.eq(#asked, last, "a dummy that came stays")
    T.eq(goal[p.body], 1)
    T.eq(goal[p.dummy], 1)
    T.eq(goal[p.figure.frame], 0, "the figure goes")
    ns.Daylight.Fade = fade
    T.truthy(select(5, p.enemy:GetPoint()) - p.plate:GetHeight() / 2 > p.dummy:GetHeight(), "the nameplate is over the dummy's head")
    ns.Workspace.Close()
    clean()
end)

T.test("combat text: the pointer on a card has a line round the place it changes", function()
    local _, ns = load()
    local p = stage(ns, 1, "numbers")
    local win = ns.Workspace.Window()
    local over
    for _, row in ipairs(win.page.rows) do
        local c = row.section
        if c then c.frame.IsMouseOver = function() return c.heading:GetText() == over end end
    end
    win.scroll.IsMouseOver = function() return true end
    local lit = {}
    local fade = ns.Daylight.Fade
    ns.Daylight.Fade = function(f, to) lit[f] = to end
    for title, id in pairs({ ["Your hits"] = "foe", ["Around your character"] = "you" }) do
        over = title
        stub.RunOnUpdate(p.clock, 1 / 30)
        for one, r in pairs(p.rings) do T.eq(lit[r.frame] or 0, one == id and 1 or 0, title .. " " .. one) end
    end
    ns.Daylight.Fade = fade
    ns.Workspace.Close()
    clean()
end)

T.test("combat text: a critical hit has a size of its own", function()
    local _, ns, L = load()
    hit("nameplate1", "WOUND", "CRITICAL", 1386)
    local was = lines(L)[1].z
    ns.Daylight.SetOwn("combattext.critSize", 1.5)
    hit("nameplate1", "WOUND", "CRITICAL", 1386)
    hit("nameplate1", "WOUND", "", 412)
    local now = lines(L)
    T.near(now[2].z, was * 1.5, 2)
    T.truthy(now[3].z < was)
    clean()
end)

-- == The two looks of a critical hit ==

T.test("combat text: a critical one is on a beating burst, red for a hit and green for a heal, whose words the game may hide", function()
    local _, ns, L = load()
    hit("nameplate1", "WOUND", "CRITICAL", stub.Secret(1386))
    hit("player", "HEAL", "CRITICAL", stub.Secret(1918))
    local POW = ns.Style.POW
    for _, l in ipairs(lines(L)) do
        T.eq(l.own, "pow")
        for _, key in ipairs({ "span", "ink", "shine" }) do T.eq(tostring(stub.Plain(stub.Text(l.pow.copies[key]))), said(l), key) end
        local r, g = l.pow.art[2]:GetVertexColor()
        local want = l.kind == "heal" and ns.CombatText.Get("HealColor") or POW.red
        T.near(r, want[1], 1e-3, l.kind)
        T.near(g, want[2], 1e-3, l.kind)
        T.truthy(l.moves.land:IsPlaying())
        T.eq(#l.copies, 0, "no slam")
    end

    -- A line used again for a plain hit has none of it.

    for _ = 1, 40 do step(L, 0.1) end
    for i = 1, 3 do hit("nameplate1", "WOUND", "", i) end
    for _, l in ipairs(lines(L)) do T.falsy(l.pow and (l.pow.on or l.pow.art[1]:IsShown())) end
    clean()
end)

T.test("combat text: a beating burst beats while it stays, stops before it goes and snaps shut", function()
    local _, ns, L = load()
    hit("nameplate1", "WOUND", "CRITICAL", stub.Secret(1386))
    local l = lines(L)[1]
    l.moves.land:Stop()
    l.moves.land:GetScript("OnFinished")(l.moves.land)
    T.truthy(l.moves.beat:IsPlaying())
    for _ = 1, 20 do step(L, 0.1) end
    l.moves.beat:GetScript("OnLoop")(l.moves.beat)
    T.falsy(l.moves.beat:IsPlaying(), "no whole beat is left")
    for _ = 1, 52 do step(L, 0.01) end
    T.truthy(l.moves.go and l.moves.go:IsPlaying())
    step(L, 0.2)
    T.eq(#lines(L), 0)
    for _, g in pairs(l.moves) do T.falsy(g:IsPlaying(), "nothing moves at rest") end
    clean()
end)

T.test("combat text: where the burst's letters cannot write the language, a critical one of Ink letters has strokes", function()
    local _, ns, L = load()
    ns.Pow.Speaks = function() return false end
    hit("nameplate1", "WOUND", "CRITICAL", 5)
    T.eq(lines(L)[1].own, "strokes")
    clean()
end)

for _, look in ipairs({ "ink", "tags", "basic" }) do
    T.test("combat text: a critical one slams in " .. look .. ": larger, a burst as it lands, a shake, a hold and then the rise", function()
        local _, _, L = load({ set = { look = look, crits = "slam" } })
        hit("player", "WOUND", "CRITICAL", stub.Secret(1386))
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
        T.eq(#l.copies, look == "tags" and 0 or 8)
        clean()
    end)
end
