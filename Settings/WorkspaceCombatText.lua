-- The combat text page: PinnoUI's own text (CombatText.lua), its look, what it shows and where, its size and time and each layer's color, made
-- from Style.COMBAT_TEXT. Then what is left to Daylight UI: its other messages, and the game's own numbers. A setting of theirs that does
-- nothing while PinnoUI shows the same has no row meanwhile. Another addon that shows the same numbers is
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
    local function isDefault()
        local v = get(key)
        if type(v) ~= "table" then return v == default end
        return v[1] == default[1] and v[2] == default[2] and v[3] == default[3]
    end
    return set, { isDefault = isDefault, run = function() set(type(default) == "table" and { unpack(default) } or default) end },
        Workspace.OwnKeep(path, changed)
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
        out[1] = ("%s is on and shows %s. PinnoUI leaves those out, so no number shows twice. To have them in PinnoUI's look, turn it off in /dui, "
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
    return Controls.Check(parent, { label = "PinnoUI combat text",
        desc = "Your hits over your target's nameplate, and the damage and healing you take scrolling around your character, in a comic look. Daylight UI's combat text "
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

local function noFoes() return taken("foe") or get("foes") == "off" and "Your hits are off." or get("foes") == "around" and "Your hits come up around your character." or nil end

local function try(parent)
    return Controls.Action(parent, { label = "Show some numbers", run = Text.Try,
        desc = "Plays made-up numbers where the real ones come. Target an enemy with a nameplate to see your hits over it." })
end

-- A layer's color. It rests in a look that has no such part.
local function layer(l)
    local key = l[1] .. "Color"
    local function idle()
        if l.source then return get(l.source) ~= "custom" and "Short messages are in your class color." or nil end
        return not (" " .. l[4] .. " "):find(" " .. get("look") .. " ", 1, true) and "This look has no such part." or nil
    end
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = l[2] .. " color", disabled = function() return idle() ~= nil end, reason = idle,
            get = function() return { unpack(get(key)) } end, set = function(v) set({ v[1], v[2], v[3] }) end, keep = keep, reset = reset })
    end
end

local text = {
    "Look",
    { warning },
    { pick("look", "Combat text look", S.looks, "Ink letters: outlined letters, and a critical hit lands with a burst of ink. Paper tags: each number on a "
            .. "leaning paper tag. Bursts: a critical hit bursts and a miss stands in a bubble."),
        pick("numbers", "Combat text amounts", S.numbers) },
    { amount("size", "Combat text size", S.size, 100, 5, "%"), amount("alpha", "Combat text opacity", { 0, 1 }, 100, 1, "%"),
        amount("time", "Combat text time on screen", S.time, 1, 0.05, "s", "How long a number stays. A critical one stays a little longer.") },
    "On enemies",
    { pick("foes", "Your hits", S.foes, "Where they come up. Move those around your character with /pui unlock. The game does not tell addons who dealt a hit. So in a group or an instance its own "
            .. "numbers show instead, which are only yours. The change waits for the end of a fight.", "foe"),
        amount("over", "Height over the nameplate", S.over, 1, 1, "px", nil, noFoes) },
    "On you",
    { check("hurt", "Show the damage you take", "On the left of your character. Move it with /pui unlock.", "hurt"),
        check("heal", "Show your healing", "The healing you get, on the right of your character. Move it with /pui unlock.", "heal") },
    { check("misses", "Show misses", "Dodges, parries, blocks and the like, on you and on enemies."), try },
    "Short messages",
    { check("notes", "Comic short messages", "Words such as a spell that is ready, an interrupt or low health, in comic letters that pop up. Daylight UI "
            .. "still says them: pick which under Messages, and their size and time under Message look."),
        pick("noteSource", "Short messages color", { { "class", "Class color" }, { "custom", "One color" } }, "Warnings have a color of their own.") },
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
local Theirs, draw = ns.WorkspaceTheirs, ns.WorkspaceCombatTextPreview.Draw
local REST = Theirs.REST

-- Whether PinnoUI's text is on, so Daylight UI leaves out your hits, the damage you take and your healing.
local function ours() return ns.ModuleOn("combattext") end

-- The rows of Daylight UI's look that do something meanwhile, by key or by label where they have none.
local IDLE = { ["Combat text preset"] = true, ["sct.schoolColors"] = true }
local CRITS = { ["sct.crit"] = true, ["sct.glow"] = true, ["sct.underline"] = true, ["sct.critMark"] = true }
local function works(row)
    local key = row.item.key or row.item.label
    if not ours() then return true end
    if CRITS[key] then return not get("notes") end
    local id = type(key) == "string" and key:match("^sct%.streams%.(%a+)%.")
    if id then return DC.Says(id) end
    return not IDLE[key]
end

-- The game's switches for what you hit are PinnoUI's while it shows that, or has the game show it in a group.
local GAMES = { ["Damage you deal"] = true, ["Your pet's damage"] = true }
local function free(row) return not (GAMES[row.item.label] and ours() and get("foes") ~= "off" and not taken("foe")) end

-- A section of Daylight UI's cards.
local function theirs(id, label, specimen, height, entry)
    return { id = id, label = label, rows = Theirs.Rows(nil, { entry }), specimen = specimen, specimenHeight = height, preview = { note = "theirs" } }
end

local said, saidHeight = Theirs.Preview({}, function() return 1 end, 220, function(root)
    local frame, lay = DC.NewSample(root)
    if not frame then return nil end
    frame:SetPoint("TOPLEFT", root, "TOPLEFT")
    return function() return lay(560, 220) end
end)
local games, gamesHeight = Theirs.Sample("damage", 220, 420)

Workspace.AddModule({
    id = "combattext", label = "Combat text", subtitle = "Your hits, and the damage and healing you take, as numbers that come up and fade",
    enabled = "combattext.enabled", switch = switch,
    tabs = {
        { id = "text", label = "PinnoUI's text", rows = rows(text), specimen = draw },
        { id = "colors", label = "Colors", rows = rows(colors), specimen = draw },
        theirs("messages", "Messages", said, saidHeight, { "combattext", "Notices", "Healing and power", "Hits on you",
            notes = { Notices = "Daylight UI's other messages. Your hits, damage and healing are under PinnoUI's text." } }),
        theirs("look", "Message look", said, saidHeight, { "combattext", "Look", "Top stream", "Right stream", "Left stream", "Crits", "Numbers", REST,
            shown = works, notes = { Look = "How Daylight UI's other messages look, the ones under Messages." } }),
        theirs("damage", "Game's numbers", games, gamesHeight, { "damage", REST, shown = free,
            notes = { Style = "The game's own numbers over what you hit. While PinnoUI's text is on, you see them in a group or an instance only." } }),
    },
    preview = { note = "combattext" },
})
