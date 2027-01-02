-- The Minimap page (docs/tasks/p1-minimap.yaml): the switch, then every layer PenUltimate UI draws
-- round Daylight UI's map, each with its color, opacity and size. The rows of the strip under it are made
-- here too (WM.StripRows) and stand on the Data texts page: nothing set there changes the map, or the other
-- way round. Every control is one of PenUltimate UI's own minimap settings through
-- Daylight.SetOwn, with its reset mark. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style, Media = ns.Workspace, ns.Controls, ns.Daylight, ns.Style, ns.Media
local MM = ns.Minimap

local max = math.max

local function changed() Workspace.Refresh() end

local B = Workspace.ModuleBinder("minimap", changed, MM.Migrate)

-- One minimap setting: get, set, its reset mark back to the shipped default, its undo, and the source tag of one
-- Global appearance has.
local function own(key)
    if ns.Links.Of("minimap", key) then return B.key(key) end
    local path = "minimap." .. key
    local function set(v) Daylight.SetOwn(path, v); changed() end
    local function get() return ns.Get(path) end
    return get, set, Workspace.OwnReset(ns.DEFAULTS.minimap[key], get, set), Workspace.OwnKeep(path, changed)
end

local function unavailable() return not Daylight.Minimap.Available() end

local function reason()
    return "Daylight UI's info panel and its minimap must be on (Info Panel > Minimap)."
end

-- Daylight UI's own strip is under the map, with its own rows on the Data texts page, while PenUltimate UI's minimap is off.
local function away() return not Daylight.Minimap.Held() end

local function switch(parent)
    local get, set, reset = own("enabled")
    local function desc()
        if MM.State() == "refused" then
            local r = MM.Refused() or {}
            if r.path and r.by then
                local what = r.scope == "Quests" and ("the quest list's " .. r.path) or r.path
                return "Daylight UI refused: " .. r.by .. " already holds " .. what .. "."
            end
            return "Daylight UI refused: another plugin already holds the map's size, shape or data strip."
        end
        return "Daylight UI's map as a square of the size below with a class border, and its data texts on a strip below. "
            .. "Changing the map's size, shape or data strip in Daylight UI, or turning this off, gives yours back."
    end
    return Controls.Check(parent, { label = "PenUltimate UI minimap", desc = desc,
        get = function() return get() == true end, set = function(v) set(v == true) end,
        disabled = unavailable, reason = reason, reset = reset })
end

-- == The quest list, and the window it can be one of with the map (Column.lua) ==

local Column = ns.Column
local function joined() return MM.Joined() end
local function apart() return unavailable() or not joined() end
local function apartReason()
    return unavailable() and reason() or "Set Quest log to \"Joined under the map\" first."
end

-- The quest-list part of the hold, one of three. A player's change in Daylight UI turns it off; the map stays on.
local function questRow(parent)
    local function get()
        if not ns.IsOn("minimap.questList") then return "own" end
        return ns.IsOn("minimap.joined") and "joined" or "wide"
    end
    local function set(v)
        if v ~= "own" then MM.HangQuests() end
        Daylight.SetOwn("minimap.questList", v ~= "own")
        Daylight.SetOwn("minimap.joined", v == "joined")
        changed()
    end
    local function desc()
        local r = MM.QuestsRefused()
        if r and r.path and r.by then
            return "Daylight UI refused: " .. r.by .. " already holds the quest list's " .. r.path .. ". The map stays on."
        end
        return "Joined makes the map, its data texts and Daylight UI's quest list one window, and the damage meter too if you like. "
            .. "While the list is joined or as wide as the map, PenUltimate UI holds its width, and joined also its height limit and box. "
            .. "Changing one of them in Daylight UI makes the list separate and keeps yours. "
            .. "Picking either puts a list you moved back under the map; moving a joined list takes it out."
    end
    return Controls.Dropdown(parent, { label = "Quest log", desc = desc,
        choices = function() return { { "own", "Separate" }, { "wide", "As wide as the map" }, { "joined", "Joined under the map" } } end,
        get = get, set = set, disabled = unavailable, reason = reason,
        reset = { isDefault = function() return get() == "wide" end, run = function() set("wide") end } })
end

local function meterRow(parent)
    local get, set, reset = own("meterPlace")
    return Controls.Dropdown(parent, { label = "Damage meter", desc = "At the bottom, the meter keeps its height and the quest log takes the "
            .. "room above it. In a drawer, it slides down from under the log when you click the tab there. Its own place and size are kept for later.",
        choices = function() return { { "anchor", "At the bottom" }, { "drawer", "In a drawer under the log" }, { "own", "Separate" } } end,
        get = get, set = set, disabled = apart, reason = apartReason, reset = reset })
end

-- One height of the joined window, stored under key: get reads what is drawn, to turns a value set here into the key's.
local function heightRow(label, desc, key, range, get, to, off)
    return function(parent)
        local _, _, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = range.min, max = range.max, step = range.step,
            desc = desc .. " In Daylight UI's units, as the map's size. Applies out of combat.",
            disabled = off or apart, reason = apartReason, get = get, keep = keep,
            set = function(v) Daylight.SetOwn("minimap." .. key, to and to(v) or v); changed() end, reset = reset })
    end
end

local function noMeter() return apart() or Column.Place() == "own" end

-- More list is less meter under it, or a taller window with none there.
local function logHeight(parent)
    local function key() return Column.Place() == "anchor" and "meterHeight" or "columnHeight" end
    local function set(v)
        local d = v - Column.LogHeight()
        Daylight.SetOwn("minimap." .. key(), key() == "meterHeight" and max(Column.PART.min, Column.MeterHeight() - d) or Column.Height() + d)
        changed()
    end
    return Controls.Slider(parent, { label = "Quest log height", min = Column.PART.min, max = Column.PART.max, step = Column.PART.step,
        desc = "The most the log takes; a longer one scrolls. With the meter at the bottom, more log is less meter.",
        disabled = apart, reason = apartReason, get = Column.LogHeight, set = set,
        keep = function() return select(4, own(key()))() end })
end

local function check(label, key, off, why, desc, hidden)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc, hidden = hidden, get = function() return get() ~= false end,
            set = function(v) set(v == true) end, disabled = off, reason = why, reset = reset })
    end
end

local function swatch(label, key, fallback, off, why, hidden)
    return function(parent)
        local get, set, reset, keep, source = own(key)
        return Controls.Swatch(parent, { label = label, source = source,
            get = function() local c = get() or fallback; return { c[1], c[2], c[3] } end,
            set = function(v) set({ v[1], v[2], v[3] }) end,
            disabled = off, reason = why, hidden = hidden, keep = keep, reset = reset })
    end
end

local function percent(label, key, off, why, hidden)
    return function(parent)
        local get, set, reset, keep, source = own(key)
        return Controls.Slider(parent, { label = label, min = 0, max = 100, step = 5, unit = "%", source = source, disabled = off, reason = why,
            hidden = hidden, get = function() return (get() or 0) * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
    end
end

local function px(label, key, lo, hi, step, off, why, hidden)
    return function(parent)
        local get, set, reset, keep, source = own(key)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step or 1, unit = "px", source = source,
            disabled = off, reason = why, hidden = hidden, get = function() return get() or lo end, set = set, keep = keep, reset = reset })
    end
end

local PIGMENTS = function() return { { "class", "Class pigment" }, { "custom", "Custom" } } end

local function borderRows(title, prefix, off, why, hidden)
    local function color(parent)
        local get, set, reset, _, source = own(prefix .. "Color")
        return Controls.Seal(parent, { label = title .. " color", choices = PIGMENTS, get = get, set = set, source = source,
            disabled = off, reason = why, hidden = hidden, reset = reset })
    end
    local function notCustom() return off and off() or ns.Get("minimap." .. prefix .. "Color") ~= "custom" end
    return { color, swatch(title .. " custom color", prefix .. "Custom", Style.GRAPHITE, notCustom, why, hidden) },
        { percent(title .. " opacity (%)", prefix .. "Alpha", off, why, hidden),
          px(title .. " thickness (px)", prefix .. "Size", 0, 10, 0.25, off, why, hidden) }
end

local function font(parent)
    local get, set, reset = own("textFont")
    local function choices()
        local out = { { Media.GENERAL, "General font" } }
        for _, k in ipairs(Media.FONT_ORDER) do out[#out + 1] = { k, Media.FONT_NAMES[k] or k } end
        return out
    end
    return Controls.Dropdown(parent, { label = "Text font", choices = choices, hidden = away, get = get, set = set, reset = reset })
end

-- == Size, scale and place ==
--
-- Map size is PenUltimate UI's held map.size, held again live with each change. Scale, X and Y are
-- Daylight UI's own info panel mover (its piece scale and saved spot), so they read what /dui
-- unlock's handle shows and sets. Moving or scaling the panel takes everything on it along.

local PANEL_NOTE = "Moves or scales Daylight UI's whole info panel: its meter while docked in the panel, "
    .. "the experience bar while attached to it, the fold tab, and the threat meter while it sits on its "
    .. "default spot beside the panel."

local function offState() return unavailable() end

local function mapSizeRow(parent)
    local _, _, reset, keep = own("size")
    return Controls.Slider(parent, { label = "Map size", min = MM.SIZE.min, max = MM.SIZE.max, step = MM.SIZE.step,
        desc = "In Daylight UI's units, as its own Minimap size row (250 draws 300 px at UI scale 0.64). "
            .. "Drawn at this size times the panel's scale. Applies out of combat.",
        get = function() return MM.MapSize() end, keep = keep,
        set = function(v)
            Daylight.SetOwn("minimap.size", v)
            MM.Apply()
            changed()
        end,
        reset = { isDefault = reset.isDefault, run = function() reset.run(); MM.Apply(); changed() end } })
end

-- The undo note() gives, with the page redrawn after it.
local function keeping(note)
    return function()
        local g = note()
        return g and { undo = function()
            local ok = g.undo()
            changed()
            return ok
        end }
    end
end

local function scaleRow(parent)
    return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5,
        desc = "Daylight UI's info panel scale, the one its handle's mouse wheel sets in /puui unlock. " .. PANEL_NOTE,
        disabled = function() return offState() or InCombatLockdown() end,
        get = function() return MM.Scale() * 100 end,
        set = function(v) MM.SetScale(v / 100); changed() end, keep = keeping(MM.KeepScale),
        reset = { isDefault = function() return math.abs(MM.Scale() - 1) < 1e-6 end,
            run = function() MM.SetScale(1); changed() end } })
end

-- Moving waits for the fight's end, and a panel locked in unlock mode stays where it is.
local function fixed() return offState() or not MM.Movable() end

-- X (i 1) or Y (i 2) of the panel's center from the screen's center, as /puui unlock's editor.
local function axis(label, i)
    return function(parent)
        local function get()
            local v = select(i, MM.Position())
            return v and math.floor(v + 0.5) or 0
        end
        return Controls.Slider(parent, { label = label, min = i == 1 and -2560 or -1440, max = i == 1 and 2560 or 1440,
            step = 1, desc = "The info panel's center from the screen's center, as /puui unlock's X and Y. " .. PANEL_NOTE,
            disabled = fixed, get = get, keep = keeping(MM.KeepSpot),
            set = function(v)
                local x, y = MM.Position()
                if not x then return end
                if i == 1 then x = v else y = v end
                MM.SetPosition(x, y)
                changed()
            end })
    end
end

local function resetPosition(parent)
    return Controls.Action(parent, { label = "Reset position", alignBelowLabel = true, disabled = fixed,
        run = function() MM.ResetPosition(); changed() end })
end

-- One of Daylight UI's own settings of a text it writes on the map.
local function onMap(path, name, kind)
    return Workspace.Consumed("InfoPanel", "map." .. path, { name = name, kind = kind or "slider",
        reason = function() return unavailable() and reason() or nil end })
end

-- The text in slot i of the strip, the pick its Shift+right-click menu saves.
local function stripText(i)
    local function set(v) Daylight.Minimap.Pick(MM.PANEL, i, v) end
    local function get() return Daylight.Minimap.Picked(MM.PANEL, MM.SPEC, i) end
    return function(parent)
        return Controls.Dropdown(parent, { label = "Data text " .. i, choices = Daylight.Minimap.Picks, get = get, set = set,
            desc = "From left to right. Shift+right-click a text under the map picks it too.", hidden = away,
            reset = { isDefault = function() return get() == MM.SPEC.slots[i] end, run = function() set(nil) end } })
    end
end

local mapColor, mapSize = borderRows("Map border", "mapBorder")

-- What the joined window decides for the strip in it.
local function whyJoined()
    return "The data texts are one window with the map now, in the map's border. Set Quest log to \"Separate\" on the Minimap page first."
end
local stripColor, stripSize = borderRows("Border", "stripBorder", joined, whyJoined, away)

local Rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows

local rows = Rows({
    "Joined window",
    { questRow, meterRow },
    { heightRow("Window height", "The map, texts, log and meter together.", "columnHeight", Column.HEIGHT, Column.Height),
      heightRow("Damage meter height", "More meter is less log above it.", "meterHeight", Column.PART, Column.MeterHeight, nil, noMeter) },
    { logHeight, check("Drag the lines between the parts", "columnLines", apart, apartReason,
        "Point at the line under the map, over the meter or at the window's foot and drag it. Out of combat.") },
    { percent("Joined window's shadow (%)", "columnShadow", apart, apartReason),
      note = "A joined window wears the map border, below, and the data texts' background." },
    "Map size, scale and place (out of combat; scale and place move Daylight UI's whole info panel)",
    { mapSizeRow, scaleRow },
    { axis("Panel X", 1), axis("Panel Y", 2), resetPosition },
    "Map border",
    mapColor, mapSize,
    "Map texts (over the map, in Daylight UI's own font)",
    { onMap("location.enabled", "Show zone name", "toggle"), onMap("location.textSize", "Zone name size") },
    { onMap("location.colorBy", "Zone name color", "dropdown"), onMap("location.color", "Zone name custom color", "color") },
    { onMap("coords.enabled", "Show coordinates", "toggle"), onMap("coords.textSize", "Coordinates size"),
        onMap("coords.color", "Coordinates color", "color") },
    { onMap("clock.enabled", "Show clock", "toggle"), onMap("clock.textSize", "Clock size"), onMap("clock.color", "Clock color", "color") },
    { onMap("fps.enabled", "Show framerate", "toggle"), onMap("fps.textSize", "Framerate size"), onMap("fps.color", "Framerate color", "color") },
    "Mail icon",
    { swatch("Mail icon color", "mailColor", Style.MINIMAP.mail), percent("Mail icon opacity (%)", "mailAlpha"),
      px("Mail icon size (px)", "mailSize", Media.MAIL.min, Media.MAIL.max, Media.MAIL.step) },
    "Button icons (calendar, tracking and drawer)",
    { swatch("Button icon color", "buttonColor", Style.MINIMAP.text) },
    "Shadow (map, mail icon and buttons)",
    { swatch("Shadow color", "shadowColor", Style.MINIMAP.shadow), percent("Shadow opacity (%)", "shadowAlpha"),
      px("Shadow softness (px)", "shadowSize", 0, 12) },
})

local WM = { StripActions = B.actions(MM.SECTIONS.strip) }
ns.WorkspaceMinimap = WM

-- The Data texts page's own rows: the strip under PenUltimate UI's minimap.
WM.StripRows = Rows({
    "Data texts",
    { check("Show the data texts", "strip", nil, nil, nil, away) },
    { stripText(1), stripText(2) }, { stripText(3), stripText(4) },
    "Text",
    { font, px("Text size (px)", "textSize", 6, 32, 0.5, nil, nil, away) },
    { swatch("Text color", "textColor", Style.MINIMAP.text, nil, nil, away), percent("Text opacity (%)", "textAlpha", nil, nil, away) },
    "Background",
    { swatch("Background color", "wellColor", Style.MINIMAP.well, nil, nil, away), percent("Background opacity (%)", "wellAlpha", nil, nil, away) },
    { px("Height (px)", "height", 12, 60, nil, nil, nil, away), px("Gap under the map (px)", "gap", 0, 40, nil, joined, whyJoined, away) },
    "Border",
    stripColor, stripSize,
    "Shadow",
    { swatch("Shadow color", "stripShadowColor", Style.MINIMAP.shadow, joined, whyJoined, away),
      percent("Shadow opacity (%)", "stripShadowAlpha", joined, whyJoined, away),
      px("Shadow softness (px)", "stripShadowSize", 0, 12, nil, joined, whyJoined, away) },
    "Dividers",
    { swatch("Divider color", "dividerColor", Style.MINIMAP.divider, nil, nil, away), percent("Divider opacity (%)", "dividerAlpha", nil, nil, away) },
    { px("Divider width (px)", "dividerSize", 0, 4, nil, nil, nil, away), px("Divider inset (px)", "dividerInset", 0, 12, nil, nil, nil, away) },
})

local Theirs, MAP = ns.WorkspaceTheirs, "InfoPanel.map"
local function section(id, label, own, cards, actions)
    return { id = id, label = label, rows = Theirs.Rows(own, cards), specimen = ns.WorkspaceMinimapPreview.Draw,
        specimenHeight = ns.WorkspaceMinimapPreview.Height, actions = actions }
end

Workspace.AddModule({
    id = "minimap", label = "Minimap",
    enabled = "minimap.enabled", switch = switch,
    subtitle = "Daylight UI's map as a square, with its data texts under it",
    tabs = { section("general", "General", rows, { { MAP, "Borders and background" } }, B.actions(MM.SECTIONS.map)),
        section("buttons", "Buttons and tracking", nil, { { MAP, "Minimap", "Minimap box", Theirs.REST } }),
        section("clock", "Clock and texts", nil, { { MAP, "Clock", "Framerate", "Location", "Coordinates" } }) },
    preview = { note = "map", parts = ns.WorkspaceMinimapPreview.PARTS },
})
