-- The Text banners page (D21, docs/tasks/text-banners.yaml): the switch, what all share, then a section a banner, its controls made
-- from its layers in Style.BANNERS. Fonts, colors and times Daylight UI has settings for are those settings (Workspace.Consumed). Every
-- other control is one of PenUltimate UI's own banners settings, with its reset mark. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style, Media = ns.Workspace, ns.Controls, ns.Daylight, ns.Style, ns.Media
local get, BP = ns.Banners.Get, ns.WorkspaceBannersPreview

local function changed() Workspace.Refresh() end

local function own(key)
    local path, default = "banners." .. key, ns.DEFAULTS.banners[key]
    local function set(v)
        Daylight.SetOwn(path, v)
        changed()
    end
    return set, Workspace.OwnReset(default, function() return get(key) end, set), Workspace.OwnKeep(path, changed)
end

-- parts: the parts of the look the switch turns on (Daylight.Fit).
local function check(key, label, desc, parts)
    local function why() return ns.Compat.Why(unpack(parts)) end
    return function(parent)
        local set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc, disabled = function() return why() ~= nil end, reason = why, get = function() return get(key) end,
            set = function(v) set(v == true) end, reset = reset })
    end
end

local function slider(key, label, lo, hi)
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = 1, get = function() return get(key) end,
            set = set, keep = keep, reset = reset })
    end
end

local function dropdown(key, label, choices, desc)
    return function(parent)
        local set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, choices = choices, desc = desc, get = function() return get(key) end, set = set, reset = reset })
    end
end

-- == A layer's color ==

local FOLLOWS = { class = "Follows your class until you pick a color.", daylight = "Daylight UI's until you pick a color." }

-- The color banner b's layer l is drawn in now.
local function shown(b, l)
    local v = Style.BannerValues(get, b, ns.WorkspacePreview.OwnClass())[l[1]]
    return v.theirs and Daylight.Banners.StandingColor() or v.color
end

-- Reads, picks and resets a layer's color, its source with it.
local function tint(b, l)
    local key = b[1] .. l[1]
    local setColor, resetColor, keepColor = own(key .. "Color")
    local setSource, resetSource, keepSource
    if l.from then setSource, resetSource, keepSource = own(key .. "Source") end
    return {
        get = function() return { unpack(shown(b, l)) } end,
        set = function(v)
            setColor({ v[1], v[2], v[3] })
            if setSource and get(key .. "Source") ~= "custom" then setSource("custom") end
        end,
        keep = function()
            local c, s = keepColor(), keepSource and keepSource()
            if not c or (keepSource and not s) then return nil end
            return { undo = function()
                local ok = c.undo()
                if s then ok = s.undo() and ok end
                return ok
            end }
        end,
    }, {
        isDefault = function() return (resetSource or resetColor).isDefault() end,
        run = function()
            resetColor.run()
            if resetSource then resetSource.run() end
        end,
    }
end

-- One row: the color's square where the color is PenUltimate UI's, and on a banner of its own the opacity where the layer has one.
local function paint(b, l)
    return function(parent)
        local color, resetColor, desc
        if not l.setting then
            color, resetColor = tint(b, l)
            desc = FOLLOWS[l.from]
        end
        if not (b.own and l[4]) then
            return Controls.Swatch(parent, { label = l[2] .. " color", desc = desc, get = color.get, set = color.set, keep = color.keep, reset = resetColor })
        end
        local key = b[1] .. l[1] .. "Alpha"
        local set, resetAlpha, keep = own(key)
        return Controls.Slider(parent, { label = l[2] .. " (%)", min = 0, max = 100, step = 1, desc = desc, tint = color,
            get = function() return get(key) * 100 end, set = function(v) set(v / 100) end, keep = keep,
            reset = not color and resetAlpha or {
                isDefault = function() return resetAlpha.isDefault() and resetColor.isDefault() end,
                run = function()
                    resetAlpha.run()
                    resetColor.run()
                end,
            } })
    end
end

-- == The sections ==

local function consumed(scope, path, label, kind, desc)
    return Workspace.Consumed(scope, path, { label = label, kind = kind or "slider", fonts = path:find("Font$") ~= nil, desc = desc,
        reason = function() return not Daylight.SettingInfo(scope, path) and "That module of Daylight UI's is off." or nil end })
end

-- A layer's controls. Without an opacity, one whose color is Daylight UI's setting has none.
local function layerRows(b, l)
    local key, out = b[1] .. l[1], {}
    if b.own or not (l.setting or l.color) then out[1] = paint(b, l) end
    if l[3] == "bar" then out[#out + 1] = dropdown(key .. "Texture", "Bar texture", Media.BarChoices) end
    if b.own and l[5] then
        out[#out + 1] = slider(key .. "Size", l[2] .. " text size", 6, l[6])
    elseif key == "pullLast" then
        out[#out + 1] = slider(key, "Last seconds: how many", 0, 10)
    end
    return out
end

-- A zone title layer's color: which one, and the one picked.
local function zoneColor(l)
    local kept = l[1] == "Sub" and "One color shows as it is, and Same as the name shows the zone's PvP color when the name does."
        or "The zone's PvP color and One color show as they are."
    return { consumed("QoL", l.setting, l[2] .. " color", "dropdown", l[1] ~= "Pvp" and kept .. " The others are PenUltimate UI's." or nil), consumed("QoL", l.setting .. "Custom", "Custom " .. l[2]:lower() .. " color", "color") }
end

-- The size of Daylight UI's talking head. Its public API finds no row that has a get of its own, so this is the row of its page.
local function headSize(parent)
    for _, card in ipairs(Daylight.Rows.Cards("QoL.qol") or {}) do
        for _, row in ipairs(card.rows) do
            if row.item.key == "talkingHeadSize" then return Workspace.Row(row)(parent) end
        end
    end
end
Workspace.Presented["QoL.talkingHeadSize"] = true

-- What Daylight UI has settings for beside the sizes and colors: a setting, or the maker of its control.
local THEIRS = {
    level = { { "QoL", "levelUp", "Level-up animation", "toggle" } },
    rep = { { "QoL", "repBanner", "Reputation banner", "toggle" } },
    death = { { "QoL", "lastLight", "Last light", "toggle" } },
    pull = { { "UnitFrames", "pull.enabled", "Pull timer", "toggle" } },
    zone = { { "QoL", "zoneTitleFont", "Zone title font", "dropdown" }, { "QoL", "zoneTitleHold", "Zone title duration" } },
    quest = { { "Quests", "progress", "Quest progress pop-up", "toggle" }, { "Quests", "progressHold", "How long a line stays" }, { "Quests", "progressScale", "Quest progress size" } },
    flight = { { "QoL", "flightWelcome", "Welcome on landing", "toggle" }, { "QoL", "flightFont", "Flight timer font", "dropdown" } },
    head = { { "QoL", "hideTalkingHead", "Hide talking heads", "toggle" }, { "QoL", "muteTalkingHead", "Mute their voices", "toggle" },
        headSize },
    timeline = { { "general", "bossTimeline.enabled", "Show the boss timeline", "toggle" }, { "general", "bossTimeline.dir", "Timeline direction", "dropdown" },
        { "general", "bossTimeline.length", "Timeline length" }, { "general", "bossTimeline.thick", "Timeline thickness" },
        { "general", "bossTimeline.icon", "Timeline icon size" } },
}

-- The crowd control alert's own sizes. Its text sizes change only its texts.
local SIZES = { cc = { slider("ccIconSize", "Icon size", 8, 120), slider("ccBarHeight", "Bar height", 6, 80), slider("ccBarWidth", "Bar width", 60, 600) } }

local function section(b)
    local id = b[1]
    local rows = { { id == "boss" and check("bossOn", "Boss down", "K.O.! with the boss's name after a dungeon or raid boss dies, in place of the game's banner. "
        .. "The game's list of who got what stays.", {})
        or check(id .. "On", "PenUltimate UI's look", "PenUltimate UI's font, cards and colors on this banner. Off gives Daylight UI's back at once.", { "banner." .. id }) } }
    if SIZES[id] then
        rows[#rows + 1] = "Size"
        rows[#rows + 1] = SIZES[id]
    end
    for _, part in ipairs({ { "Words", { name = true, words = true } }, { "Card and colors", { card = true, tag = true, burst = true, pow = true, bar = true, tint = true } } }) do
        rows[#rows + 1] = part[1]
        for _, l in ipairs(b[3]) do
            if part[2][l[3]] then
                local row = layerRows(b, l)
                if row[1] then rows[#rows + 1] = row end
                if id == "zone" and l.setting then rows[#rows + 1] = zoneColor(l) end
            end
        end
    end
    if THEIRS[id] then
        rows[#rows + 1] = "Daylight UI's banner"
        local row = {}
        for _, t in ipairs(THEIRS[id]) do row[#row + 1] = type(t) == "function" and t or consumed(unpack(t)) end
        rows[#rows + 1] = row
    end
    return rows
end

local shadow = { "", "", { { "shadow", "Shadow", "words", 1 } }, own = true }

-- The size every banner but those of its own takes.
local function size(parent)
    local set, reset, keep = own("size")
    return Controls.Slider(parent, { label = "Size", min = 50, max = 200, step = 1, unit = "%",
        desc = "How big the words and their cards are, on every banner. What shows in a fight has sizes of its own.",
        get = function() return get("size") * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
end

local function fonts() return Media.FontChoices() end
local function headingFonts() return Media.FontChoices("heading") end
local function outlines() return Style.OUTLINES end

local shared = {
    "Text",
    { dropdown("font", "Names and numbers font", headingFonts), dropdown("words", "Words font", fonts) },
    { size, dropdown("outline", "Outline", outlines) },
    { paint(shadow, shadow[3][1]) },
}

local function rows(list)
    return Workspace.Binder({ store = function() return {} end, missing = function() return false end, changed = changed, set = function() end,
        defaults = {} }).rows(list)
end

local IDS = {}
for _, b in ipairs(Style.BANNERS.banners) do if b[1] ~= "boss" then IDS[#IDS + 1] = "banner." .. b[1] end end

local Theirs, NOTE = ns.WorkspaceTheirs, "banner"

-- Daylight UI's cards on a banner's section. The level up and the reputation banner share one.
local SHARED = "Level up, zone and reputation"
local CARDS = {
    zone = { { "QoL.zone", Theirs.REST } },
    level = { { "QoL.qol", SHARED, without = { ["Preview the reputation banner"] = true } } },
    rep = { { "QoL.qol", SHARED, without = { ["Preview the level-up animation"] = true } } },
}
local draw, height = BP.Of("level")
local tabs = { { id = "general", label = "All banners", rows = rows(shared), specimen = draw, specimenHeight = height,
    preview = { note = NOTE, parts = BP.Parts("level", { "banners", "general", "Text" }) } } }
for _, b in ipairs(Style.BANNERS.banners) do
    if b[1] ~= "flight" or Daylight.Flight.Here() then
        draw, height = BP.Of(b[1])
        tabs[#tabs + 1] = { id = b[1], label = b[2], rows = Theirs.Rows(rows(section(b)), CARDS[b[1]] or {}), specimen = draw, specimenHeight = height,
            preview = { note = NOTE, parts = BP.Parts(b[1]) } }
    end
end

Workspace.AddModule({
    id = "banners", label = "Text banners",
    enabled = "banners.enabled",
    switch = check("enabled", "PenUltimate UI text banners", "Daylight UI's level up, zone title, quest progress, pull timer, reputation, death and landing "
        .. "banners and its crowd control alert on PenUltimate UI's cards, in its font and colors. When they show, where and how they move stay Daylight UI's. "
        .. "Off gives Daylight UI's look back at once.", IDS),
    subtitle = "Daylight UI's banners on PenUltimate UI's cards",
    tabs = tabs,
})
