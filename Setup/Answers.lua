-- The first-time setup's answers (Study 093): the color preset, which modules PenUltimate UI draws, the style of each, and where the
-- frames sit. What each pick changes is written here once; Setup.lua draws the questions.
--
-- A pick is only a pick until Answers.Finish. Answers.Show puts the picks on the screen and takes them off again through the same
-- setters the settings pages use, and a logout takes them off, so a preview is never saved.
--
-- settings.setup in PenUltimate UI's settings says how far this profile is: "ask" (new to PenUltimate UI: it draws nothing until the player answers),
-- "pack" (it began as the ready-made profile, so it is on already), "arrived" (the setup made it, before its first login), "done"; nil on
-- a profile from before the setup, which is never asked.

local _, ns = ...
if not ns.ready then return end

local Daylight, Layout, Player, Threat, Links, Palette = ns.Daylight, ns.Layout, ns.Player, ns.Threat, ns.Links, ns.Palette

local PRESET = "color.preset"            -- the global key of the color preset

local Answers = {}
ns.Answers = Answers

-- == What a pick changes ==

-- { id, name, what it holds, switches, the names Daylight.Clashes gives what another addon draws instead }
Answers.MODULES = {
    { id = "frames", label = "Your frames", desc = "You, your target, focus and pet",
        keys = { "player", "target", "targettarget", "focus", "focustarget", "pet", "boss", "combo", "personal" }, theirs = "frames" },
    { id = "group", label = "Party and raid", desc = "Every group frame", keys = { "party", "raid", "arena", "healerMana" }, theirs = "group" },
    { id = "plates", label = "Nameplates", desc = "Over enemies and friends", keys = { "plates" }, theirs = "plates" },
    { id = "bars", label = "Action bars", desc = "Buttons and cooldowns", keys = { "actionbars" }, theirs = "bars" },
    { id = "buffs", label = "Buffs and debuffs", desc = "Yours, with timers", keys = { "buffs", "totems", "druidBars" }, theirs = "buffs" },
    { id = "chat", label = "Chat and meters", desc = "Chat, damage and threat", keys = { "chat", "meter", "threat" }, theirs = "chat" },
    { id = "map", label = "Map and info bars", desc = "Map, quests, experience", keys = { "minimap", "xp", "databar" }, theirs = "map" },
    { id = "windows", label = "Windows and popups", desc = "Bags, talents, alerts, tooltips",
        keys = { "windows", "tooltips", "banners", "afk", "bubbles", "combattext" }, theirs = "windows" },
}

-- What an eye style of the settings page sets, on the Player and the Target, with the round portrait on each one's outer side or none.
local function face(style, round)
    local out = { { "portraits.player", round }, { "portraits.target", round } }
    if round then
        for _, s in ipairs({ { "playerSide", "left" }, { "playerAlign", "center" }, { "targetSide", "right" }, { "targetAlign", "center" } }) do
            out[#out + 1] = { "portraits." .. s[1], s[2] }
        end
    end
    for _, s in ipairs(Player.EYE_STYLES) do
        if s.id == style then
            for key, v in pairs(s.values) do
                out[#out + 1] = { "player/" .. key, v }
                out[#out + 1] = { "target/" .. key, v }
            end
        end
    end
    return out
end

local function group(collection, shape)
    return { { "portraits.party", true }, { "portraits.collection", collection }, { "portraits.shape", shape } }
end

local function map(quests, joined, meter)
    return { { "minimap.questList", quests }, { "minimap.joined", joined }, { "minimap.meterPlace", meter } }
end

-- Each topic's options, the preset's first. module: what draws it; the topic rests while that is not picked.
Answers.STYLE = {
    { id = "face", label = "Portraits", module = "frames", options = {
        { id = "eyes", label = "Eyes", desc = "Over your health bar", sets = face("cut", false) },
        { id = "fight", label = "Figure in a fight", desc = "Leaps out in combat", sets = face("breakout", false) },
        { id = "always", label = "Figure always", desc = "Stands at the bar's end", sets = face("splash", false) },
        { id = "round", label = "Round", desc = "A round portrait beside the unit frame", sets = face("none", true) },
        { id = "bar", label = "Just the bar", desc = "No art at all", sets = face("none", false) } } },
    { id = "group", label = "Group portraits", module = "group", options = {
        { id = "round", label = "Round figures", desc = "Each one's class", sets = group("Figure", "round") },
        { id = "eyes", label = "Round eyes", desc = "Each class's eyes", sets = group("Eyes", "round") },
        { id = "square", label = "Square figures", desc = "In a comic panel", sets = group("Figure", "square") },
        { id = "none", label = "Just the bars", desc = "No art at all", sets = { { "portraits.party", false } } } } },
    { id = "map", label = "Map, quests, meter", module = "map", options = {
        { id = "apart", label = "Apart", desc = "Three windows", sets = map(true, false, "anchor") },
        { id = "quests", label = "Quests joined", desc = "Two windows", sets = map(true, true, "own") },
        { id = "all", label = "All joined", desc = "One window", sets = map(true, true, "anchor") },
        { id = "drawer", label = "Meter in a drawer", desc = "One window, meter slides out", sets = map(true, true, "drawer") } } },
    { id = "quests", label = "Quest list", module = "map", with = "map", options = {
        { id = "roomy", label = "Roomy", sets = { { "windows.trackerTight", false } } },
        { id = "compact", label = "Compact", sets = { { "windows.trackerTight", true } } } } },
    { id = "threat", label = "Threat window", module = "chat", options = {
        { id = "left", label = "Docked left", desc = "Slides out of the meter", sets = { { "threat/dock", "left" } } },
        { id = "right", label = "Docked right", desc = "Slides out of the meter", sets = { { "threat/dock", "right" } } },
        { id = "below", label = "Docked below", desc = "Under the meter", sets = { { "threat/dock", "below" } } },
        { id = "free", label = "On its own", desc = "Anywhere you put it", sets = { { "threat/dock", "free" } } } } },
    { id = "text", label = "Combat text", module = "windows", theirs = "text", options = {
        { id = "ink", label = "Ink letters", desc = "Lettered like a comic", sets = { { "combattext.look", "ink" } } },
        { id = "tags", label = "Paper tags", desc = "On a slip of paper", sets = { { "combattext.look", "tags" } } },
        { id = "basic", label = "Basic", desc = "Letters, no art", sets = { { "combattext.look", "basic" } } } } },
    { id = "buttons", label = "Action bars", module = "bars", options = {
        { id = "lean", label = "Leaning keys", desc = "Slanted, with a tag", sets = { { "actionbars.style", "lean" } } },
        { id = "page", label = "Comic page", desc = "Panels on a page", sets = { { "actionbars.style", "page" } } },
        { id = "cut", label = "Cut corners", desc = "One corner cut off", sets = { { "actionbars.style", "cut" } } },
        { id = "plain", label = "Plain", desc = "Ink border, paper tag", sets = { { "actionbars.style", "plain" } } } } },
}

local function byId(list, id)
    for _, e in ipairs(list) do if e.id == id then return e end end
end
function Answers.Module(id) return byId(Answers.MODULES, id) end
function Answers.Topic(id) return byId(Answers.STYLE, id) end
function Answers.Option(topic, id) return byId(Answers.Topic(topic).options, id) end

-- == One setting ==
--
-- "family.key" is one of PenUltimate UI's module settings, "store/key" one of a module's own store.

local STORES = {
    player = { get = function() return Player.Store() end, set = function(k, v) return Player.Set(k, v) end },
    target = { get = function() return Player.Target.Store() end, set = function(k, v) return Player.Target.Set(k, v) end },
    threat = { get = Threat.Settings, set = function(k, v)
        local store = Threat.Edit()
        if store then store[k] = v end
        Threat.Redraw()
        return store ~= nil
    end },
}

local function split(path) return path:match("^(%a+)/(.+)$") end

-- A setting's value as it is drawn.
local function get(path)
    local id, key = split(path)
    if id then return STORES[id].get()[key] end
    return ns.Get(path)
end

-- What has to be written to have it back: its value, or nil for a store's key that follows its default.
local function saved(path)
    local id, key = split(path)
    if not id then return ns.Get(path) end
    local all = ns.mod and rawget(ns.mod.db, "instances")
    local store = type(all) == "table" and all[id]
    if type(store) == "table" then return rawget(store, key) end
end

-- A part's store before the part first runs. begun: the part still fills in the rest of it (Layout.Store).
local function raw(settings, id, key, v)
    settings.instances = type(settings.instances) == "table" and settings.instances or {}
    local store = settings.instances[id]
    if type(store) ~= "table" then
        store = { begun = true }
        settings.instances[id] = store
    end
    store[key] = v
end

local function set(path, v)
    local id, key = split(path)
    if not id then return Daylight.SetOwn(path, v) end
    if not STORES[id].set(key, v) then raw(ns.mod.db, id, key, v) end
end

-- == The answers ==

local picks                     -- { color = preset, modules = { id = bool }, style = { topic = option }, places = "mine" or "ours" }
local first                     -- the picks the setup opened with
local shown                     -- { { path, what was saved } ... } while the picks are on the screen
local undo                      -- the same after Finish, until the setup closes
local undoColors                -- the colors a Finish replaced, by global key, or nil

local function shipped(key) return ns.DEFAULTS[key].enabled and true or false end
local function on(key) return ns.IsOn(key .. ".enabled") end

-- How far this profile is, see the top.
function Answers.State()
    local v = ns.mod and rawget(ns.mod.db, "setup")
    return type(v) == "string" and v or nil
end
local function mark(state) if ns.mod then rawset(ns.mod.db, "setup", state) end end

-- The addon that draws a module or a topic now, by its name, or nil.
function Answers.Theirs(e) return e.theirs and Daylight.Clashes()[e.theirs] or nil end

local function same(topic, option)
    for _, s in ipairs(option.sets) do
        if not Layout.Alike(get(s[1]), s[2]) then return false end
    end
    return true
end

-- The answers as the settings have them. A part another addon draws starts unpicked for a player PenUltimate UI never drew it for. A topic no
-- option matches has none picked, and is left alone.
local function read()
    local new, out = Answers.State() == "ask" or Answers.State() == "pack", { color = Palette.Chosen(), modules = {}, style = {}, places = "mine" }
    for _, e in ipairs(Answers.MODULES) do
        local any = false
        for _, key in ipairs(e.keys) do any = any or on(key) end
        out.modules[e.id] = any and not (new and Answers.Theirs(e) ~= nil)
    end
    for _, topic in ipairs(Answers.STYLE) do
        for _, option in ipairs(topic.options) do
            if not out.style[topic.id] and same(topic, option) then out.style[topic.id] = option.id end
        end
    end
    return out
end

local function copy(p)
    local out = { color = p.color, modules = {}, style = {}, places = p.places }
    for k, v in pairs(p.modules) do out.modules[k] = v end
    for k, v in pairs(p.style) do out.style[k] = v end
    return out
end

function Answers.Begin()
    Answers.Show(false)
    picks, undo, undoColors = read(), nil, nil
    first = copy(picks)
end

function Answers.Color() return picks.color end
function Answers.Has(id) return picks.modules[id] == true end
function Answers.Style(topic) return picks.style[topic] end
function Answers.Places() return picks.places end

-- Modules picked, of how many.
function Answers.Count()
    local n = 0
    for _, e in ipairs(Answers.MODULES) do if picks.modules[e.id] then n = n + 1 end end
    return n, #Answers.MODULES
end

-- Whether the topic's pick is another than the preset's, its first option.
function Answers.Changed(topic) return picks.style[topic] ~= Answers.Topic(topic).options[1].id end

function Answers.Changes()
    local n = 0
    for _, t in ipairs(Answers.STYLE) do if Answers.Changed(t.id) then n = n + 1 end end
    return n
end

-- Why a topic rests, in a few words, or nil.
function Answers.Rests(topic)
    local e = Answers.Module(topic.module)
    if not picks.modules[e.id] then
        local who = Answers.Theirs(e)
        return who and who .. " draws these" or "Not picked"
    end
    local who = Answers.Theirs(topic)
    return who and who .. " draws these" or nil
end

function Answers.SetColor(id) picks.color = id end
function Answers.SetModule(id, yes) picks.modules[id] = yes == true end
function Answers.SetStyle(topic, option) picks.style[topic] = option end
function Answers.SetPlaces(where) picks.places = where end
function Answers.Preset()
    for _, t in ipairs(Answers.STYLE) do picks.style[t.id] = t.options[1].id end
end

-- Whether the setup can move this player onto PenUltimate UI's own places: the ready-made profile is there, and is not what they are on.
function Answers.CanMove() return Daylight.PackWaits() end

-- What the picks set, as { path, value }, in the order it is set: PenUltimate UI itself last, so it comes up once with everything in place. whole:
-- for settings that hold nothing yet, else only what differs from what is drawn now.
local function writes(whole)
    local out = {}
    local function put(path, v)
        if whole or not Layout.Alike(get(path), v) then out[#out + 1] = { path, v } end
    end
    for _, e in ipairs(Answers.MODULES) do
        local any = false
        for _, key in ipairs(e.keys) do any = any or on(key) end
        for _, key in ipairs(e.keys) do
            if not picks.modules[e.id] then put(key .. ".enabled", false)
            elseif whole then put(key .. ".enabled", any and on(key) or not any and shipped(key))
            elseif not any then put(key .. ".enabled", shipped(key)) end
        end
    end
    for _, topic in ipairs(Answers.STYLE) do
        local id = picks.style[topic.id]
        if id and (whole or id ~= first.style[topic.id]) then
            for _, s in ipairs(Answers.Option(topic.id, id).sets) do put(s[1], s[2]) end
        end
    end
    put("enabled", true)
    return out
end

local function apply(list)
    local was = {}
    Daylight.Together(function()
        for i, w in ipairs(list) do
            was[i] = { w[1], saved(w[1]) }
            set(w[1], w[2])
        end
    end)
    return was
end

-- Puts back what apply replaced, the last first.
local function back(was)
    Daylight.Together(function()
        for i = #was, 1, -1 do set(was[i][1], was[i][2]) end
    end)
end

-- The preset and the colors the player set over it, by global key; false: not set.
local function colors()
    local out = {}
    for g in pairs(Links.GLOBAL) do
        if g == PRESET or Palette.Holds(g) then out[g] = Links.Stored(g) or false end
    end
    return out
end

-- The picks on the screen, or the screen as it was. A preset not picked here is left alone, with the player's own colors on it.
function Answers.Show(yes)
    if (shown ~= nil) == (yes == true) then return end
    if yes then
        shown = apply(writes())
        if picks.color ~= first.color then
            Palette.Preview(picks.color)
            Palette.Draw()
        end
    else
        local was = shown
        shown = nil
        Palette.Back()
        Palette.Draw()
        back(was)
    end
end

-- Saves the picks. True when a reload has to follow: PenUltimate UI's places come as a new profile, and the one in use stays as it was.
function Answers.Finish()
    Answers.Show(false)
    if picks.places == "ours" and Answers.CanMove() then
        local list, sum = writes(true), Answers.Summary()
        return Daylight.UsePack(function(settings, from)
            for _, w in ipairs(list) do
                local id, key = split(w[1])
                if id then
                    raw(settings, id, key, w[2])
                else
                    local family, k = w[1]:match("^(%a+)%.(.+)$")
                    local t = settings
                    if family then
                        settings[family] = type(settings[family]) == "table" and settings[family] or {}
                        t = settings[family]
                    end
                    t[k or w[1]] = w[2]
                end
            end
            raw(settings, Links.STORE, PRESET, picks.color)
            settings.setup, settings.setupFrom, settings.setupSays = "arrived", from, sum
        end)
    end
    undo = apply(writes())
    if picks.color ~= first.color then
        undoColors = colors()
        Palette.Choose(picks.color)
        Palette.Draw()
    end
    Daylight.KeepProfile()
    mark("done")
    return false
end

-- "Not now": what is on the screen stays, and the setup does not open by itself again.
function Answers.Leave()
    Answers.Show(false)
    if Answers.State() then
        Daylight.KeepProfile()
        mark("done")
    end
end

-- Puts back what the player had before the last Finish. True when a reload has to follow: the setup made this profile, and the player's own
-- is the one before it.
function Answers.Undo()
    if undo then
        back(undo)
        if undoColors then
            for g, v in pairs(undoColors) do Links.SetGlobal(g, v or nil) end
            Palette.Draw()
        end
        undo, undoColors, picks = nil, nil, copy(first)
        return false
    end
    local from = ns.mod and rawget(ns.mod.db, "setupFrom")
    return type(from) == "string" and Daylight.UseProfile(from)
end

-- The answers in a few words each, for the last page: { { question, answer } ... }.
function Answers.Summary()
    local said = ns.mod and rawget(ns.mod.db, "setupSays")
    if type(said) == "table" and Answers.State() == "arrived" then return said end
    local n, of = Answers.Count()
    local text, bars = ("%d of %d"):format(n, of), Answers.Module("bars")
    local who = not Answers.Has("bars") and Answers.Theirs(bars)
    if who then text = text .. ", " .. who .. " keeps the bars" end
    local changes = Answers.Changes()
    local color
    for _, c in ipairs(Palette.Choices()) do if c[1] == picks.color then color = c[2] end end
    return { { "Colors", color }, { "Modules", text },
        { "Style", changes == 0 and "PenUltimate UI's own" or changes == 1 and "Yours, 1 change" or ("Yours, %d changes"):format(changes) },
        { "Places", picks.places == "ours" and "PenUltimate UI's layout" or "Where you had them" } }
end

-- == A profile's first login ==

-- Called as PenUltimate UI's module comes up, before the settings are marked as seen (Former.Bring): a player new to PenUltimate UI is asked before
-- anything is drawn. Only a build with the ready-made profile asks.
function Answers.Greet(settings)
    if Daylight.PackName() and rawget(settings, "setup") == nil and rawget(settings, "start") == nil and not ns.Former.earlier then
        rawset(settings, "setup", "ask")
        rawset(settings, "enabled", false)
    end
end

-- The setup has shown the new profile's last page.
function Answers.Arrived() if Answers.State() == "arrived" then mark("done") end end

local bye = CreateFrame("Frame")
bye:RegisterEvent("PLAYER_LOGOUT")
bye:SetScript("OnEvent", function() if shown then Answers.Show(false) end end)
