-- The combat text page: PenUltimate UI's own text (CombatText.lua), its look, what it shows and where, its size and time and each layer's color, made
-- from Style.COMBAT_TEXT. Then what is left to Daylight UI: its other messages, and the game's own numbers. A setting of theirs that does
-- nothing while PenUltimate UI shows the same has no row meanwhile. Another addon that shows the same numbers is
-- named, and its settings are never changed. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Geometry, Style, Text = ns.Workspace, ns.Controls, ns.Daylight, ns.Geometry, ns.Style, ns.CombatText
local DC, S, get = Daylight.CombatText, Style.COMBAT_TEXT, Text.Get

local function changed() Workspace.Refresh() end

local function own(key)
    local path, default = "combattext." .. key, ns.DEFAULTS.combattext[key]
    local function set(v)
        Daylight.SetOwn(path, v)
        changed()
    end
    return set, Workspace.OwnReset(default, function() return get(key) end, set), Workspace.OwnKeep(path, changed)
end

-- == Another addon's combat text ==

local ESSENTIALS = "Glowey's Essentials' Nameplate Damage"

local function joined(list)
    if #list < 2 then return list[1] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- What the player is told of the others, or nil while there are none.
local function others()
    local theirs, list, out = DC.Essentials(), DC.Others(), {}
    if theirs then
        local shows = { "your hits on enemies" }
        if theirs.hurt then shows[#shows + 1] = "the damage you take" end
        if theirs.heal then shows[#shows + 1] = "your healing" end
        out[1] = ("%s is on and shows %s. PenUltimate UI leaves those out, so no number shows twice. To have them in PenUltimate UI's look, turn it off in /dui, "
            .. "Plugins, Glowey's Essentials, Nameplate Damage."):format(ESSENTIALS, joined(shows))
    end
    if list[1] then
        out[#out + 1] = ("%s also shows combat text. Turn off either one, or numbers may show twice."):format(joined(list))
    end
    return out[1] and table.concat(out, " ") or nil
end

local function warning(parent)
    local note
    return Controls.Host(parent, { hidden = function() return others() == nil end,
        build = function(frame) note = Controls.Note(frame, { text = others() or "", color = Style.SHELL.text }) end,
        fit = function(frame, c)
            note:SetText(others() or "")
            note.font = c.font
            return Geometry.Px(frame, note:Layout(0, 0, c.w, c.s))
        end })
end

-- Why the row of what id ("foe", "hurt" or "heal") rests, or nil.
local function taken(id) return Text.Waits()[id] and ESSENTIALS .. " shows these now." or nil end

-- == Rows ==

local function switch(parent)
    local set, reset = own("enabled")
    return Controls.Check(parent, { label = "PenUltimate UI combat text",
        desc = "Your hits beside your target's nameplate, and the damage and healing you take scrolling around your character, in a comic look. Daylight UI's combat text "
            .. "leaves those out meanwhile and keeps its other messages. Off gives them back at once.",
        get = function() return get("enabled") end, set = function(v) set(v == true) end, reset = reset })
end

local function pick(key, label, choices, desc, id)
    return function(parent)
        local set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, choices = function() return choices end, desc = desc,
            disabled = id and function() return taken(id) ~= nil end, reason = id and function() return taken(id) end,
            get = function() return get(key) end, set = set, reset = reset })
    end
end

local function check(key, label, desc, id)
    return function(parent)
        local set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc,
            disabled = id and function() return taken(id) ~= nil end, reason = id and function() return taken(id) end,
            get = function() return get(key) end, set = function(v) set(v == true) end, reset = reset })
    end
end

-- A slider over range, each step shown k times as large.
local function amount(key, label, range, k, step, unit, desc, why)
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = range[1] * k, max = range[2] * k, step = step, unit = unit, desc = desc,
            disabled = why and function() return why() ~= nil end, reason = why,
            get = function() return get(key) * k end, set = function(v) set(v / k) end, keep = keep, reset = reset })
    end
end

local function noFoes() return taken("foe") or get("foes") == "off" and "Your hits are off." or nil end

local function try(parent)
    return Controls.Action(parent, { label = "Show some numbers", run = Text.Try,
        desc = "Plays made-up numbers where the real ones come. Target an enemy with a nameplate to see your hits beside it." })
end

-- Shows the handles of what PenUltimate UI draws, those of these texts too.
local function move(label, desc)
    return function(parent)
        return Controls.Action(parent, { label = label, desc = desc .. " Click again when you are done.", run = function() ns.Unlock.Toggle() end })
    end
end

-- A layer's color. It rests while nothing drawn has such a part.
local function layer(l)
    local key = l[1] .. "Color"
    local function idle()
        if l.source then return get(l.source) ~= "custom" and "Short messages are in your class color." or nil end
        local w = l.when
        if w and get(w[1]) ~= w[2] and not (" " .. (w.but or "") .. " "):find(" " .. Text.Look() .. " ", 1, true) then return "Nothing is drawn that way now." end
        return not (" " .. l[4] .. " "):find(" " .. Text.Look() .. " ", 1, true) and "This look has no such part." or nil
    end
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = l[2] .. " color", disabled = function() return idle() ~= nil end, reason = idle,
            get = function() return { unpack(get(key)) } end, set = function(v) set({ v[1], v[2], v[3] }) end, keep = keep, reset = reset })
    end
end

-- The cards' names, which the preview marks the places by.
local CARD = { all = "All numbers", crit = "Critical hits", foe = "Your hits", you = "Around your character", notes = "Warnings, procs and other messages",
    shields = "Shields and power gained", above = "Look of the messages above you", right = "Look of the messages right of you",
    left = "Look of the messages left of you" }

local text = {
    CARD.all,
    { warning },
    { pick("look", "Combat text look", S.looks, "Ink letters: outlined letters. Paper tags: each number on a leaning paper tag. Basic: letters "
            .. "alone, for less on the screen. A dodge, a parry and the like stand on a small dark burst in each."),
        pick("numbers", "Combat text amounts", S.numbers) },
    { amount("size", "Combat text size", S.size, 100, 5, "%", "Of every number, beside a nameplate and around your character."),
        amount("time", "Combat text time on screen", S.time, 1, 0.05, "s", "How long a number stays, and so how fast it moves on.") },
    { amount("alpha", "Combat text opacity", { 0, 1 }, 100, 1, "%"),
        check("misses", "Show misses", "Dodges, parries, blocks and the like, on you and on enemies.") },
    { Workspace.Consumed("general", "damage.sctFont", { name = "Combat text font", kind = "dropdown", fonts = true,
            desc = "Of every number and short message. Automatic is PenUltimate UI's comic letters. Words and numbers on a burst keep the burst's own." }),
        Workspace.Consumed("general", "sct.signs", { name = "Plus and minus signs", kind = "toggle",
            desc = "A - before the damage you take and a + before healing." }) },
    { check("schools", "Color hits by magic school", "Fire, Frost, Shadow and the others each have a color, on what you deal and what you take. "
            .. "The Colors tab has them. Critical hits keep theirs."), try },
    CARD.crit,
    { pick("crits", "Critical hit look", S.crits, "The look's own: on a beating burst in Ink letters, on a ripped tag in Paper tags, and larger with a few strokes in "
            .. "Basic. Slam: it drops in huge and shakes, in the look of your other numbers."),
        amount("critSize", "Critical hit size", S.critSize, 100, 5, "%", "How large a critical hit or heal is, on top of the size of every number.") },
    { amount("critTime", "Critical hit time on screen", S.critTime, 1, 0.05, "s", "Beside a nameplate one critical hit shows at a time, so the next one "
            .. "knocks it out sooner.") },
    CARD.foe,
    { pick("foes", "Where your hits show", S.foes, "The game does not tell addons who dealt a hit. So in a group or an instance its own "
            .. "numbers show instead, which are only yours. The change waits for the end of a fight.", "foe"),
        pick("beside", "Way your hits go", S.beside, "Left and right in turn: up both sides of the nameplate, and a critical hit over it. Out to the right: they fly "
            .. "off in a bow. A list at the right: they stand in a column, newest at its foot, and a critical hit at the left.", "foe") },
    { amount("over", "Height of your hits", S.over, 1, 1, "px", nil, noFoes) },
    CARD.you,
    { check("hurt", "Show the damage you take", "On the left of your character.", "hurt"),
        check("heal", "Show your healing", "The healing you get, on the right of your character.", "heal") },
    { move("Move the numbers", "Shows a handle for the damage you take and one for your healing. Drag them where you want them, or scale them there.") },
}

local messages = {
    "All messages",
    { check("notes", "Comic short messages", "Words such as a spell that is ready, an interrupt or low health, in comic letters that pop up. Off, they are in "
            .. "Daylight UI's own letters."),
        pick("noteSource", "Short messages color", { { "class", "Class color" }, { "custom", "One color" } }, "Warnings and ready abilities have colors of their own.") },
    { pick("words", "Ready ability look", S.words, "The name of an ability you can use now, such as Overpower. It leaves as you use it, or after a few seconds.") },
    { move("Move the messages", "Shows a handle for each place messages come at. Drag it where you want them.") },
}

local colors, row = { "Colors" }, nil
for i, l in ipairs(S.layers) do
    if i % 2 == 1 then
        row = {}
        colors[#colors + 1] = row
    end
    row[#row + 1] = layer(l)
end

-- == The page ==

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end, changed = changed, set = function() end,
    defaults = {} }).rows
local Theirs, CP = ns.WorkspaceTheirs, ns.WorkspaceCombatTextPreview
local draw, REST = CP.Draw, Theirs.REST

-- Whether PenUltimate UI's text is on, so Daylight UI leaves out your hits, the damage you take and your healing.
local function ours() return ns.ModuleOn("combattext") end

-- == What of Daylight UI's own settings does something meanwhile ==

-- Its places, by its name for each: where that is, and what PenUltimate UI calls the settings of one there.
local PLACES = { notes = { card = CARD.above, "above you" }, heals = { card = CARD.right, "right of you" }, hits = { card = CARD.left, "left of you" } }
local NAMES = { on = "Show messages", motion = "Movement", size = "Text size", critSize = "Ready spell size", align = "Alignment",
    life = "Time on screen", dist = "Travel distance", lines = "Most at once" }
local labels = {}
for id, at in pairs(PLACES) do
    for key, name in pairs(NAMES) do labels["sct.streams." .. id .. "." .. key] = name .. " " .. at[1] end
end
labels["sct.enabled"], labels["sct.numbers"] = "Show messages", "Message amounts"
labels["sct.outline"], labels["sct.shadow"] = "Message outline", "Message shadow"
labels["sct.tick"], labels["sct.healerNames"] = "Message slanted mark", "Names of who shields you"

local function says(id, kind)
    for _, one in ipairs(DC.Kinds(id)) do if one == kind then return true end end
    return false
end
local function anywhere(...)
    for id in pairs(PLACES) do
        for _, kind in ipairs({ ... }) do if says(id, kind) then return true end end
    end
    return false
end

-- By key, or by label where a row has none: whether it does something while PenUltimate UI shows the numbers. One not named here does.
local function never() return false end
local function plain() return not (get("notes") and ns.Render.Speaks(Text.Face())) end          -- in Daylight UI's own letters
local function readied() return not get("notes") and anywhere("proc") end                   -- a ready spell comes as its critical ones do
local WORKS = {
    ["Combat text preset"] = never, ["Move the text streams"] = never, ["sct.schoolColors"] = never, ["sct.critMark"] = never,
    ["sct.outline"] = plain, ["sct.shadow"] = plain, ["sct.tick"] = function() return not get("notes") end,
    ["sct.crit"] = readied, ["sct.glow"] = readied, ["sct.underline"] = readied,
    ["sct.numbers"] = function() return anywhere("shield", "power", "powerTick") end,
    ["sct.healerNames"] = function() return anywhere("shield") end,
}
local function works(row)
    if not ours() then return true end
    local key = row.item.key or row.item.label
    local id, what = tostring(key):match("^sct%.streams%.(%a+)%.(%a+)$")
    if not id then return not WORKS[key] or WORKS[key]() end
    if what == "critSize" then return says(id, "proc") end
    if what == "dist" and Daylight.Setting("general", "sct.streams." .. id .. ".motion") == "stack" then return false end
    return DC.Says(id)
end

-- What comes at place id now, under its card's name.
local function comes(id)
    return function()
        local _, names = DC.Kinds(id)
        return names[1] and "Now: " .. table.concat(names, ". ") .. "." or nil
    end
end

-- The game's switches for what you hit are PenUltimate UI's while it shows that, or has the game show it in a group.
local GAMES = { ["Damage you deal"] = true, ["Your pet's damage"] = true }
local function free(row) return not (GAMES[row.item.label] and ours() and get("foes") ~= "off" and not taken("foe")) end

-- == The places in the preview ==

CP.Marks(CARD.crit, "foe", "you")
CP.Marks(CARD.foe, "foe")
CP.Marks(CARD.you, "you")
CP.Marks(CARD.notes, "notes")
CP.Marks(CARD.shields, "heals")
CP.Marks(CARD.above, "notes")
CP.Marks(CARD.right, "heals")
CP.Marks(CARD.left, "hits")

local function part(what, id, section, card) return CP.Part(what, id, { page = "combattext", section = section, row = card }) end
local numberParts = { part("numbers", "foe", "text", CARD.foe), part("numbers", "you", "text", CARD.you) }
local messageParts = { part("messages", "notes", "messages", CARD.above), part("messages", "heals", "messages", CARD.right),
    part("messages", "hits", "messages", CARD.left) }

Workspace.AddModule({
    id = "combattext", label = "Combat text", subtitle = "Your hits, and the damage and healing you take, as numbers that come up and fade",
    enabled = "combattext.enabled", switch = switch,
    tabs = {
        { id = "text", label = "Numbers", rows = rows(text), specimen = draw.numbers, specimenHeight = CP.Px },
        { id = "colors", label = "Colors", rows = rows(colors), specimen = draw.numbers, specimenHeight = CP.Px },
        { id = "messages", label = "Messages", specimen = draw.messages, specimenHeight = CP.Px, preview = { note = "combatmessages", parts = messageParts },
            rows = Theirs.Rows(rows(messages), { { "combattext", "Notices", "Healing and power", "Top stream", "Right stream", "Left stream", "Hits on you",
                "Look", "Crits", "Numbers", REST, shown = works, labels = labels,
                titles = { Notices = CARD.notes, ["Healing and power"] = function() return ours() and CARD.shields or "Healing and power" end,
                    ["Top stream"] = CARD.above, ["Right stream"] = CARD.right, ["Left stream"] = CARD.left, Look = "Letters", Crits = "Ready spells",
                    Numbers = "Amounts" },
                notes = { ["Top stream"] = comes("notes"), ["Right stream"] = comes("heals"), ["Left stream"] = comes("hits") } } }) },
        { id = "damage", label = "Game's numbers", specimen = draw.game, specimenHeight = CP.Px, preview = { note = "combatgame" },
            rows = Theirs.Rows(nil, { { "damage", REST, shown = free, notes = { Style = "The game's own numbers over what you hit. While PenUltimate UI's text is on, "
                .. "you see them in a group or an instance only." } } }) },
    },
    preview = { note = "combattext", parts = numberParts },
})
