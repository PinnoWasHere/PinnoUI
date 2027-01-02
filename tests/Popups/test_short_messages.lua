local stub = require("stub")
local PW = require("plates_world")

-- The short messages of Daylight UI's combat text in PenUltimate UI's letters (ShortMessages.lua), as "Maelstrom Ready!" on a Shaman.

local said                          -- what the game reports next: { words, amount }

-- The words stand in letters unless a test asks for the burst, so what every message has is read on all of them.
local function load(set)
    set = set or {}
    set.words = set.words or "plain"
    local DUI, ns = PW.load({ on = false, module = true })
    _G.C_CombatText = _G.C_CombatText or {}
    _G.COMBAT_TEXT_INTERRUPT = "Interrupt"
    C_CombatText.GetCurrentEventInfo = function() return said[1], said[2] end
    ns.Passage.Seconds = function() return 0.2 end
    for k, v in pairs(set) do ns.Daylight.SetOwn("combattext." .. k, v) end
    stub.RunTimers()
    return DUI, ns, DUI.CombatText.Stage()
end

local function say(stage, kind, words, amount)
    said = { words, amount }
    stub.FireEvent("COMBAT_TEXT_UPDATE", kind)
    local live = stage.streams.notes.live
    return live[#live]
end

local function face(fs) return (select(1, fs:GetFont())), (select(3, fs:GetFont())) end
local function near(fs, c, what)
    local r, g, b = fs:GetTextColor()
    T.near(r, c[1], 1e-3, what)
    T.near(g, c[2], 1e-3, what)
    T.near(b, c[3], 1e-3, what)
end
-- The low health warning, a text of the stage's own.
local function warning(stage)
    for _, r in ipairs({ stage.root:GetRegions() }) do
        if r:GetObjectType() == "FontString" and r:GetText() == (_G.HEALTH_LOW or "Low health") then return r end
    end
end
local function letters(ns) return ns.Media.FontFile(ns.Style.COMBAT_TEXT.face) end
local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

T.test("short messages: a ready spell and an interrupt are in comic letters in your class color, with no line or glow", function()
    local _, ns, stage = load()
    for _, m in ipairs({ { "SPELL_CAST", stub.Secret("Maelstrom Ready!") }, { "SPELL_ACTIVE", "Overpower" }, { "INTERRUPT", "Interrupted" } }) do
        local line = say(stage, m[1], m[2])
        T.eq((face(line.fs)), letters(ns), m[1])
        near(line.fs, ns.Style.Accent(), m[1])
        for _, part in ipairs({ "tick", "rule", "flare" }) do T.falsy(line[part]:IsShown(), m[1] .. " " .. part) end
    end
    clean()
end)

T.test("short messages: a shield pops up in the color it has, and power gained keeps still", function()
    local DUI, ns, stage = load()
    DUI:Set("general", "sct.kinds.power.on", true)
    local moved = {}
    local whole = ns.Passage.Whole
    ns.Passage.Whole = function(f, ...) moved[f] = true return whole(f, ...) end
    local function last(kind, words, amount)
        said = { words, amount }
        stub.FireEvent("COMBAT_TEXT_UPDATE", kind)
        local live = stage.streams.heals.live
        return live[#live]
    end
    local shield = last("ABSORB_ADDED", "Power Word: Shield", 120)
    T.truthy(moved[shield.frame], "the shield pops")
    local r, g, b = shield.fs:GetTextColor()
    local mine = ns.Style.Accent()
    T.truthy(math.abs(r - mine[1]) + math.abs(g - mine[2]) + math.abs(b - mine[3]) > 0.05, "in its own color")
    local power = last("ENERGIZE", 20)
    T.truthy(power ~= shield and not moved[power.frame], "power keeps still")
    ns.Passage.Whole = whole
    clean()
end)

T.test("short messages: a color of your own, and red for warnings", function()
    local DUI, ns, stage = load({ noteSource = "custom", NoteColor = { 0.2, 0.9, 0.4 } })
    near(say(stage, "SPELL_CAST", "Maelstrom Ready!").fs, { 0.2, 0.9, 0.4 })
    local low = warning(stage)
    near(low, ns.Style.CombatTextDefaults().WarnColor)
    T.eq((face(low)), letters(ns))
    ns.Daylight.SetOwn("combattext.notes", false)
    T.truthy(face(low) ~= letters(ns), "its own font back")
    near(low, DUI:Get("general", "sct.kinds.low.color"), "and its own color")
    clean()
end)

T.test("short messages: a setting of the numbers leaves the lines on the screen alone, and each of their own draws them again", function()
    local _, ns, stage = load({ noteSource = "custom" })
    local off, times = ns.API.Off, 0
    ns.API.Off = function(...) times = times + 1 return off(...) end
    local function after(key, v)
        times = 0
        ns.Daylight.SetOwn("combattext." .. key, v)
        return times
    end
    for key, v in pairs({ size = 1.4, critSize = 1.5, alpha = 0.6, time = 2, critTime = 2 }) do
        T.truthy(ns.DEFAULTS.combattext[key] ~= nil, key)
        T.eq(after(key, v), 0, key)
    end
    for _, key in ipairs({ "NoteColor", "WarnColor", "CritColor", "WordBurstColor" }) do T.eq(after(key, { 0.1, 0.8, 0.3 }), 1, key) end
    T.eq(after("words", "pow"), 1)
    T.eq(after("notes", false), 1)
    ns.API.Off = off
    T.truthy(stage)
    clean()
end)

T.test("short messages: in a language the letters cannot draw, a line keeps its font and takes the color", function()
    local _, ns, stage = load()
    local was = GetLocale
    _G.GetLocale = function() return "koKR" end
    local line = say(stage, "SPELL_CAST", "Maelstrom Ready!")
    _G.GetLocale = was
    T.truthy(face(line.fs) ~= letters(ns))
    near(line.fs, ns.Style.Accent())
    clean()
end)

T.test("short messages: one pops up, stands at its size and swells as it goes", function()
    local _, ns = load()
    local share = ns.ShortMessages.Share
    T.near(share(0, 2.4, 1), 0.35, 1e-6)
    T.near(share(0.096, 2.4, 1), 1.1, 1e-6)
    T.eq(share(0.16, 2.4, 1), 1)
    T.eq(share(2, 2.4, 1), 1)
    T.near(share(2.4 - 0.18 + 0.108, 2.4, 1), 1.1, 1e-6)
    T.near(share(2.4, 2.4, 1), 0.6, 1e-6)
    clean()
end)

T.test("short messages: a line moves as one piece and is at rest after", function()
    local _, ns, stage = load()
    local line = say(stage, "SPELL_CAST", stub.Secret("Maelstrom Ready!"))
    local small, moving = ns.Passage.Share(line.frame)
    T.truthy(moving and small < 0.5, "it comes small")
    ns.Passage.Settle(line.frame)
    T.eq(line.frame:GetScale(), 1)
    clean()
end)

T.test("short messages: with motion off none moves", function()
    local _, ns, stage = load()
    ns.Passage.Moves = function() return false end
    T.falsy(select(2, ns.Passage.Share(say(stage, "SPELL_CAST", "Maelstrom Ready!").frame)))
    clean()
end)

for _, off in ipairs({ "notes", "enabled" }) do
    T.test("short messages: with " .. off .. " off Daylight UI has its own letters back, on a line used before too", function()
        local DUI, ns, stage = load()
        local line = say(stage, "SPELL_CAST", "Maelstrom Ready!")
        T.eq((face(line.fs)), letters(ns))
        ns.Daylight.SetOwn("combattext." .. off, false)
        local file, outline = face(line.fs)
        T.truthy(file ~= letters(ns), "its own font")
        T.eq(outline, DUI:Get("general", "sct.outline"))
        ns.Daylight.SetOwn("combattext." .. off, true)
        T.eq((face(say(stage, "SPELL_CAST", "Maelstrom Ready!").fs)), letters(ns), "and PenUltimate UI's again")
        clean()
    end)
end

T.test("short messages: the player's size and time in Daylight UI hold", function()
    local DUI, ns, stage = load()
    DUI:Set("general", "sct.streams.notes.size", 40)
    local size, lasts = ns.Daylight.CombatText.Line("notes", false)
    local line = say(stage, "SPELL_CAST", "Maelstrom Ready!")
    T.eq(size, line.size)
    T.eq(lasts, line.life)
    local _, critLasts = ns.Daylight.CombatText.Line("notes", true)
    T.near(critLasts, say(stage, "SPELL_ACTIVE", "Overpower").life, 1e-6)
    clean()
end)

T.test("short messages: the settings preview shows them, and not while they are off", function()
    local _, ns = load()
    ns.Workspace.Open("combattext")
    stub.RunTimers()
    local notes = ns.WorkspaceCombatTextPreview.Notes()
    T.eq(#notes, 2)
    near(notes[1], ns.Style.Accent())
    T.truthy(notes[1]:IsShown())
    ns.Daylight.SetOwn("combattext.notes", false)
    ns.Workspace.Refresh()
    stub.RunTimers()
    T.falsy(notes[1]:IsShown())
    ns.Workspace.Close()
    clean()
end)

T.test("short messages: a ready ability and a spell called out stand on a blue beating burst, and an interrupt does not", function()
    local _, ns, stage = load({ words = "pow" })
    local POW = ns.Style.POW
    for _, m in ipairs({ { "SPELL_ACTIVE", stub.Secret("Overpower") }, { "SPELL_CAST", stub.Secret("Maelstrom Ready!") } }) do
        local line = say(stage, m[1], m[2])
        T.eq((face(line.fs)), ns.Media.POW.face, m[1])
        near(line.fs, ns.Style.CombatTextDefaults().CritColor, m[1])
        T.truthy(line.room > 2 * line.size, "it has room for its burst")
        T.falsy(select(2, ns.Passage.Share(line.frame)), "no other movement")
        local blue
        for _, r in ipairs({ line.frame:GetRegions() }) do
            if r:GetObjectType() == "Texture" and r:IsShown() then
                local c = { r:GetVertexColor() }
                blue = blue or math.abs(c[1] - POW.blue[1]) < 1e-3 and math.abs(c[3] - POW.blue[3]) < 1e-3
            end
        end
        T.truthy(blue, m[1])
    end
    T.eq((face(say(stage, "INTERRUPT", "Interrupted").fs)), letters(ns))
    clean()
end)

T.test("short messages: a line that had a burst has none for its next message, or with the messages off", function()
    local _, ns, stage = load({ words = "pow" })
    local line = say(stage, "SPELL_ACTIVE", "Overpower")
    ns.Daylight.SetOwn("combattext.words", "plain")
    for _, r in ipairs({ line.frame:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r ~= line.tick and r ~= line.rule and r ~= line.flare then T.falsy(r:IsShown()) end
    end
    T.truthy(face(line.fs) ~= ns.Media.POW.face)
    T.eq((face(say(stage, "SPELL_ACTIVE", "Overpower").fs)), letters(ns))
    ns.Daylight.SetOwn("combattext.words", "pow")
    ns.Daylight.SetOwn("combattext.notes", false)
    T.truthy(face(say(stage, "SPELL_ACTIVE", "Overpower").fs) ~= ns.Media.POW.face)
    clean()
end)
