-- Raid settings, one set per raid size. The switch and the size the page edits live in the
-- module defaults.
local _, ns = ...
if not ns.ready then return end

local Raid, Workspace, Controls = ns.Raid, ns.Workspace, ns.Controls
local B = Workspace.Binder({
    store = function() return Raid.Settings(Raid.Editing()) end,
    set = function(key, value) return Raid.Set(key, value, Raid.Editing()) end,
    redraw = function() Raid.Redraw(Raid.Editing()) end, track = Raid.Track,
    stored = function() return Raid.Stored(Raid.Editing()) end, storedId = Raid.Editing,
    own = function() return Raid.Own(Raid.Editing()) end, link = function() return Raid.StoreKey(Raid.Editing()) end,
    defaults = Raid.DEFAULTS, missing = function() return false end, changed = Workspace.Refresh })

local SIZES = {}
for _, n in ipairs(Raid.SIZES) do SIZES[#SIZES + 1] = { n, "Raid " .. n } end

-- Why PenUltimate UI's raid is not up, or nil while it is. /dui test then shows no PenUltimate UI samples.
local function stopped()
    local why = Raid.Why()
    if type(why) ~= "string" then return nil end
    return "PenUltimate UI’s raid is not showing, so /dui test shows none of its samples. " .. why
end

-- Which size every row on the page edits. /dui test shows that size.
local function sizePick(parent)
    local function set(n)
        Raid.SetEditing(n)
        Workspace.Refresh()
    end
    return Controls.Dropdown(parent, { label = "Raid size", get = Raid.Editing, set = set,
        choices = function() return SIZES end,
        desc = function()
            return stopped() or "Raid 10, Raid 20 and Raid 40 keep their own settings and place. Every row on this page "
                .. "edits the size picked here, and /dui test shows it. A real raid uses the settings for its size."
        end,
        reset = { isDefault = function() return Raid.Editing() == 20 end, run = function() set(20) end } })
end

-- The two sizes other than each size, for Copy from.
local OTHERS = {}
for _, n in ipairs(Raid.SIZES) do
    OTHERS[n] = {}
    for _, ch in ipairs(SIZES) do
        if ch[1] ~= n then OTHERS[n][#OTHERS[n] + 1] = ch end
    end
end

-- Copies another size's settings onto the size being edited.
local function copyFrom(parent)
    local function others() return OTHERS[Raid.Editing()] end
    return Controls.Dropdown(parent, { label = "Copy from", get = function() return "Pick a size" end,
        set = function(n)
            B.edited()
            Raid.Copy(n, Raid.Editing())
            Workspace.Refresh()
        end,
        choices = others, desc = "Gives the size being edited every setting of the size you pick." })
end

-- A second click within three seconds resets the size the first click armed. A click after
-- the page moved to another size arms that size instead.
local function resetSize(parent)
    local c, armed, token
    local function label(text)
        if c and c.text then c.text:SetText(text) end
    end
    c = Controls.Action(parent, { label = "Reset this size", alignBelowLabel = true, run = function()
        local n = Raid.Editing()
        if armed == n then
            armed = nil
            label("Reset this size")
            B.edited()
            Raid.Reset(n)
            Workspace.Refresh()
            return
        end
        armed = n
        label("Click again to reset")
        local mine = {}
        token = mine
        C_Timer.After(3, function()
            if token == mine and armed then
                armed = nil
                label("Reset this size")
            end
        end)
    end })
    return c
end

-- The picked size back to its first spot. /puui unlock has a handle for each size.
local function resetPosition(parent)
    return Controls.Action(parent, { label = "Reset position", alignBelowLabel = true,
        desc = "Puts the size being edited back on its first spot. The other sizes stay. /puui unlock has a handle for each size.",
        disabled = function() return not Raid.CanPlace(Raid.Editing()) end,
        run = function()
            Raid.ResetPosition(Raid.Editing())
            Workspace.Refresh()
        end })
end

-- Daylight UI's own switch for raid goes with PenUltimate UI's, from this click alone
-- (Daylight.SyncNativeSwitch; see WorkspaceSecondary.lua's WS.Switch for the full reasoning).
local function switch(parent)
    local function on() return ns.IsOn("raid.enabled") end
    local function set(v)
        v = v == true
        if v then ns.Daylight.SyncNativeSwitch("raid", true) end
        ns.Daylight.SetOwn("raid.enabled", v)
        if not v then ns.Daylight.SyncNativeSwitch("raid", false) end
        Workspace.Refresh()
    end
    return Controls.Check(parent, { label = "PenUltimate UI raid", get = on, set = set,
        reset = { isDefault = function() return not on() end, run = function() set(false) end } })
end

local labels = { paper = "Paper tags", quiet = "Plain icons", daylight = "Daylight UI's look", flat = "Flat", glow = "Glow tip", flow = "Flow", general = "Follow Daylight UI", [""] = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick outline", class = "Class", custom = "Custom", auto = "Automatic", resource = "Resource", role = "Role",
    index = "Roster order", name = "Name", left = "Left", right = "Right", up = "Up", down = "Down",
    columns = "Groups as columns", rows = "Groups as rows", top = "\\  Top cut", bottom = "/  Bottom cut",
    daylight = "Follow Daylight UI", heals = "Heals and shields", mine = "Only yours", all = "All", dispel = "Only ones you can dispel",
    groups = "Yours, dispellable, others", line = "On one line", stack = "On two lines", raid = "Ones that matter in a fight",
    tile = "Tile edge", center = "Tile center", corner = "Bottom right corner", debuff = "Follow debuffs", classdark = "Class (dark)" }

-- The preview: the page's own tiles on fixtures (WorkspaceGroupPreview.lua). States and Icons give them
-- states of their own.
local GP, Theirs = ns.WorkspaceGroupPreview, ns.WorkspaceTheirs
local group = GP.Raid("raid.preview")

-- A held slider stores each value it passes (D15); a change to the secure layout waits for
-- combat to end (Raid.Set).
local function field(key, label, off)
    local spec = Raid.SETTINGS[key]
    local percent = type(spec) == "table" and spec.hi == 1
    local scale = percent and 100 or nil
    local get, set = B.bind(key, scale)
    -- A field left or a color picked later writes to the size it was opened on.
    local function hold()
        local n = Raid.Editing()
        return {
            get = function() local v = Raid.Settings(n)[key]; return scale and v * scale or v end,
            set = function(v)
                B.edited(key)
                Raid.Set(key, scale and v / scale or v, n)
                local source = GP.InkSource(Raid.SETTINGS, key)
                if source and Raid.Settings(n)[source] ~= "custom" then Raid.Set(source, "custom", n) end
                Workspace.Changed(key, Workspace.Refresh)
            end,
        }
    end
    return Workspace.ShownWhen(function() return Workspace.Draws(Raid.SETTINGS, B.store(), key) end, function(parent)
        local o = { key = key, label = label, get = get, set = set, reset = B.reset(key), hold = hold, keep = B.keep(key),
            source = B.source(key), disabled = off }
        if spec == "switch" then return Controls.Check(parent, o) end
        if spec == "color" then return GP.Swatch(parent, o, B, Raid.SETTINGS, group) end
        if spec.lo then
            o.min, o.max = spec.lo, percent and 100 or spec.hi
            local fine = (o.max <= 8 or key == "aggro.offset" or key == "mark.offset") and not key:find("count$") and key ~= "groups"
            o.step = key == "fill.grain" and 0.5 or fine and 0.25 or 1
            if percent then o.label = label .. " (%)" end
            return Controls.Slider(parent, o)
        end
        if spec == "list" then
            o.choices = key:find("texture$") and ns.Media.BarChoices or function() return ns.Media.FontChoices() end
            return Controls.Dropdown(parent, o)
        end
        local choices = {}
        for _, choice in ipairs(spec) do choices[#choices + 1] = { choice, labels[choice] } end
        o.choices = function() return choices end
        -- The fill's color source is a Transfer Seal (plan 2.4).
        if key == "fill.source" then return Controls.Seal(parent, o) end
        return Controls.Dropdown(parent, o)
    end)
end

local function layer(key, name, size, off)
    return { field(key .. ".color", name .. " color", off), field(key .. ".alpha", name .. " opacity", off),
        size and field(key .. ".size", name .. " " .. size, off) }
end

-- Whether the aura icons wear a look other than the one a control belongs to, so it rests.
local function resting(look)
    return function()
        local s = B.store()
        return not s["auraLook.on"] or s["auraLook.style"] ~= look
    end
end
local notPaper, notQuiet = resting("paper"), resting("quiet")

-- Buffs behind the debuffs on one line start past the last of them, so their gap to the tile rests.
local function onLine() return ns.PlayerAuras.Joined(B.store()) end

-- A text's drop shadow (docs/tasks/text-shadow.yaml): its switch, color, opacity and offset.
local function shadow(key, name)
    return { field(key .. ".shadow", name .. " shadow"), field(key .. ".shadowColor", name .. " shadow color"),
        field(key .. ".shadowAlpha", name .. " shadow opacity") }
end

-- A text's color source, Class (dark) or its own color, and Class (dark)'s darkness.
local function ink(key, name)
    return { field(key .. ".source", name .. " text color"), field(key .. ".dark", name .. " darkness") }
end

local function offset(key, name)
    return { field(key .. ".shadowX", name .. " shadow X"), field(key .. ".shadowY", name .. " shadow Y") }
end

local function outline(key, name)
    return { field(key .. ".source", "Color source"), field(key .. ".color", "Custom color"),
        field(key .. ".alpha", name .. " opacity") }
end

local function gradient(key)
    return { field(key .. ".source", "Color source"), field(key .. ".from", "Custom start"),
        field(key .. ".to", "Custom end") }
end

local general = B.rows({
    { sizePick, copyFrom },
    { resetPosition, resetSize },
    { field("sortBy", "Sort in group"), field("groups", "Groups shown") },
    { field("direction", "Layout"), field("growV", "Grow vertically"), field("growH", "Grow horizontally") },
    "Tile size (changes wait for combat to end)",
    { field("width", "Width"), field("height", "Height"), field("bevel", "Right angle cut") },
    { field("spacing", "Member spacing"), field("groupSpacing", "Group spacing") },
})

local body = B.rows({
    { field("fillFrom", "Health fills from"), field("lean", "Right end") },
    "Remaining health", gradient("fill"), { field("fill.alpha", "Fill opacity"), field("fill.texture", "Bar texture") },
    "Diagonal stripes",
    { field("stripe.color", "Color"), field("fill.grain", "Stripe opacity"), field("stripe.pitch", "Stripe spacing") },
    "Printed dots",
    { field("tone.source", "Dots color"), field("tone.custom", "Custom dots color"), field("tone.alpha", "Dots opacity") },
    { field("tone.pitch", "Dots spacing"), field("fade.alpha", "Lost health dots opacity"), field("fade.width", "Lost health dots width") },
    "Shine", layer("shine", "Shine", "size"), { field("shine.y", "Distance from the top") },
    "End line", layer("slant", "Line", "thickness"),
    "Missing health", layer("well", "Background"),
    "Underline", layer("underline", "Line", "thickness"),
})

local edges = B.rows({
    "Tile outline", outline("rim", "Rim"), { field("rim.size", "Thickness") },
    "Outer line", layer("keyline", "Line", "thickness"),
    "Offset print", layer("plate", "Print"), { field("plate.x", "X offset"), field("plate.y", "Y offset") },
    "Bloom", outline("bloom", "Bloom"),
    { field("bloom.softness", "Bloom softness"), field("bloom.spread", "Spread") },
    "Shadow",
    { field("shadow.color", "Color"), field("shadow.alpha", "Shadow opacity"), field("shadow.softness", "Shadow softness") },
    { field("shadow.y", "Drop") },
})

local text = B.rows({
    { field("text.outline", "Dark outline") },
    "Name", { field("name.on", "Show name") }, ink("name", "Name"), layer("name", "Name", "size"), shadow("name", "Name"),
    offset("name", "Name"),
    "Health percent", { field("percent.on", "Show percent") }, ink("percent", "Percent"),
    layer("percent", "Percent", "size"), shadow("percent", "Percent"), offset("percent", "Percent"),
})

-- Daylight UI's setup for the size the page edits.
local function setup() return Raid.SetupKey(Raid.Editing()) end

local states = B.rows({
    "Dead, ghost and offline", layer("state", "Word", "size"),
    { field("state.fillAlpha", "Power fill opacity") },
    "Bar of the dead, ghosts and offline",
    layer("state.dead", "Dead fill"),
    layer("state.ghost", "Ghost fill"),
    layer("state.offline", "Offline fill"),
    "Aggro outline (negative distance draws inside the tile)", layer("aggro", "Line", "thickness"),
    { field("aggro.offset", "Distance from edge") },
    "Target outline",
    ns.WorkspaceIcons.Controls("raid", setup, { { "targetMark", "Target outline", "toggle" },
        { "targetMarkColor", "Target outline color", "dropdown" }, { "targetMarkCustom", "Custom target outline color", "color" } }),
    { field("mark.alpha", "Outline opacity"), field("mark.size", "Outline thickness"), field("mark.offset", "Outline distance") },
})

local predictions = { { field("predictHeals", "Incoming heals"), field("predictAbsorbs", "Absorbs") },
    { field("predict.look", "Incoming heal look") } }
local layerName = { heals = "Incoming heals", ownHeals = "Your heals", absorbs = "Absorbs",
    overshield = "Overshield", healAbsorbs = "Heal absorbs" }
for _, name in ipairs(ns.Player.PREDICT_LAYERS) do
    predictions[#predictions + 1] = layerName[name]
    predictions[#predictions + 1] = { field("predict." .. name, "Color"),
        field("predict." .. name .. "Alpha", layerName[name] .. " opacity") }
end

local function position(kind)
    return { field(kind .. ".anchor", "Anchor"), field(kind .. ".x", "X offset"), field(kind .. ".y", "Y offset") }
end

local auras = { { note = "Tile edge uses the chosen side. Tile center grows from the middle, and bottom right corner starts with an icon in the corner." },
    { note = "Positive X moves right and positive Y moves up." },
    { field("auras.join", "Buffs and debuffs") },
    { note = "On one line the debuffs come first. It takes both rows at the tile's edge, on one side." } }
for _, kind in ipairs({ "buff", "debuff" }) do
    local buff = kind == "buff"
    local function part(key, text, off) return field(kind .. "." .. key, text, off) end
    auras[#auras + 1] = buff and "Buffs" or "Debuffs"
    auras[#auras + 1] = { part("filter", buff and "Buffs shown" or "Debuffs shown"), not buff and part("timer", "Show time") or nil }
    auras[#auras + 1] = { note = buff and "Heals and shields are your class's own. A class with none shows no buff."
        or "With yours, dispellable and others the count is for each of the three." }
    auras[#auras + 1] = { part("count", buff and "Buff count" or "Debuff count"),
        part("size", "Icon size"), part("alpha", "Row opacity") }
    auras[#auras + 1] = position(kind)
    auras[#auras + 1] = { part("side", "Side of tile"), part("grow", "Grow toward"), part("gap", "Gap", buff and onLine or nil) }
    auras[#auras + 1] = { part("color", "Background color"), part("wellAlpha", "Background opacity") }
end
auras[#auras + 1] = "Crowd control"
auras[#auras + 1] = { note = "Stuns, fears, roots and the like, in the middle. While it shows, the debuffs leave them out, but for yours, dispellable and others." }
auras[#auras + 1] = { field("cc.count", "Icon count"), field("cc.size", "Icon size"), field("cc.alpha", "Icon opacity") }
auras[#auras + 1] = { field("cc.timer", "Show time"), field("cc.swipe", "Clock sweep"), field("cc.grow", "Grow toward") }
auras[#auras + 1] = { field("cc.x", "X offset"), field("cc.y", "Y offset") }
auras[#auras + 1] = { note = "Set count to zero to hide a row. Lists follow Daylight UI’s raid settings." }
auras[#auras + 1] = "Icon look"
auras[#auras + 1] = { note = "Debuff edges keep the game's dispel colors." }
auras[#auras + 1] = { field("auraLook.on", "PenUltimate UI icon look"), field("auraLook.style", "Icon look", function() return not B.store()["auraLook.on"] end) }
auras[#auras + 1] = "Paper tags"
auras[#auras + 1] = { note = "Sizes are shares of the icon, so they follow its size. An icon inside the tile shows its time over its foot." }
auras[#auras + 1] = { field("auraPaper.color", "Tag color", notPaper), field("auraPaper.alpha", "Tag opacity", notPaper), field("auraPaper.tag", "Tag height", notPaper) }
auras[#auras + 1] = { field("auraPaper.text", "Tag text color", notPaper), field("auraPaper.ink", "Icon outline color", notPaper), field("auraPaper.line", "Icon outline", notPaper) }
auras[#auras + 1] = { field("auraPaper.rim", "Icon rim", notPaper), field("auraPaper.countColor", "Stack plate color", notPaper), field("auraPaper.count", "Stack plate", notPaper) }
auras[#auras + 1] = { field("auraPaper.drain", "Time shade color", notPaper), field("auraPaper.drainAlpha", "Time shade opacity", notPaper),
    field("auraPaper.ease", "Drop in time (ms)", notPaper) }
auras[#auras + 1] = "Plain icons"
auras[#auras + 1] = layer("auraEdge", "Buff outline", "size", notQuiet)
auras[#auras + 1] = layer("auraBack", "Backing", "size", notQuiet)
auras[#auras + 1] = layer("auraShadow", "Shadow", "spread", notQuiet)
auras[#auras + 1] = { field("auraShadow.drop", "Shadow drop", notQuiet) }
auras[#auras + 1] = layer("auraInk", "Time and stack text", nil, notQuiet)
auras[#auras + 1] = { field("auraInk.buffTime", "Buff time size", notQuiet), field("auraInk.debuffTime", "Debuff time size", notQuiet),
    field("auraInk.count", "Stack size", notQuiet) }
auras[#auras + 1] = { field("auraInk.font", "Aura font", notQuiet), field("auraInk.outline", "Aura font outline", notQuiet) }
auras[#auras + 1] = { note = "Both follow the General font and Daylight UI's outline until you pick one. The game draws private aura text, so these settings do not reach it." }
auras[#auras + 1] = "Private auras"
auras[#auras + 1] = { field("private.count", "Icon count"), field("private.size", "Icon size"),
    field("private.alpha", "Row opacity") }
auras[#auras + 1] = position("private")
auras[#auras + 1] = { field("private.side", "Side of tile"), field("private.grow", "Grow toward"),
    field("private.gap", "Gap after rows") }
auras[#auras + 1] = { field("private.spacing", "Icon spacing"), field("private.color", "Background color"),
    field("private.wellAlpha", "Background opacity") }
auras[#auras + 1] = { note = "The game draws live icons. Test mode shows one on Riven." }

local dispel = B.rows({
    "Debuffs you can dispel",
    { field("dispel.size", "Square size"), field("dispel.alpha", "Square opacity") },
    { field("dispel.Magic", "Magic"), field("dispel.Curse", "Curse"), field("dispel.Disease", "Disease") },
    { field("dispel.Poison", "Poison"), field("dispel.Bleed", "Bleed"), field("dispel.Enrage", "Enrage") },
    { field("dispel.None", "Other") },
    "Square outline", layer("dispelRim", "Rim", "thickness"),
    "Health highlight",
    { field("dispelTint.on", "Show highlight"), field("dispelTint.size", "Height") },
    { field("dispelTint.color", "Override type color"), field("dispelTint.alpha", "Highlight opacity") },
})

local power = B.rows({
    "Power bar (changes wait for combat to end)", { field("stripHeight", "Power height") },
    "Remaining power", gradient("strip.fill"),
    { field("strip.fill.alpha", "Fill opacity"), field("strip.fill.texture", "Power bar texture") },
    "Missing power", layer("strip.well", "Background"),
})

-- Every tab but General opens on the size it edits, in one card with the rows before its first
-- title.
local function sized(rows)
    return function(page)
        local out = B.rows({ { sizePick } })(page)
        for _, row in ipairs(rows(page)) do
            if not row.loose then out[#out + 1] = row end
        end
        return out
    end
end
body, edges, text, states, dispel, power = sized(body), sized(edges), sized(text), sized(states), sized(dispel),
    sized(power)

local SUBTITLE = 'Raid 10, Raid 20 and Raid 40 keep their own settings and place. PenUltimate UI’s raid also shows in a '
    .. 'party with Daylight UI’s “Show raid frames in party”.'

-- Daylight UI's cards of the size the page edits: each size has a page of its own there, as Raid 10's while it follows that.
local function sizes(...)
    local out = {}
    for _, key in ipairs({ "raid", "raid20", "raid40" }) do
        local entry = { "UnitFrames." .. key, ... }
        entry.shown = function() return setup() == key end
        out[#out + 1] = entry
    end
    return out
end

-- The lists of spells the raid's auras hide or keep to.
local listed = sizes("Debuffs", "Crowd control", "Buffs", "Big defensives")
for _, entry in ipairs(listed) do GP.Lists("raid", B, entry) end

local tabs = GP.Tabs(group, GP.RAID, {
    { id = "general", label = "General", rows = Theirs.Rows(general, { GP.InParty() }) },
    { id = "body", label = "Health", rows = body, actions = B.actions("health") },
    { id = "edges", label = "Edges", rows = edges, actions = B.actions("edges") },
    { id = "text", label = "Text", rows = text, actions = B.actions("text") },
    { id = "power", label = "Power", rows = power, actions = B.actions("power") },
    { id = "states", label = "States", rows = states },
    { id = "prediction", label = "Prediction", rows = sized(B.rows(predictions)) },
    { id = "auras", label = "Auras", rows = Theirs.Rows(sized(B.rows(auras)), listed) },
    { id = "dispel", label = "Dispel", rows = dispel },
    { id = "icons", label = "Icons", rows = sized(B.rows(ns.WorkspaceIcons.Rows("raid", setup))) },
}, { "states", "icons" })
local petsDraw, petsHeight, petsWhole = Theirs.Sample("UnitFrames.raid", 200, 420)
tabs[#tabs + 1] = { id = "pets", label = "Pets", rows = Theirs.Rows(sized(function() return {} end), sizes("Pets")), specimen = petsDraw,
    specimenHeight = petsHeight, preview = { note = "theirs", parts = { ns.WorkspaceReveal.Part("raid", "pets", "Pets", petsWhole) } } }

Workspace.AddModule({
    id = "raid", label = "Raid",
    enabled = "raid.enabled", switch = switch,
    subtitle = function() return stopped() or SUBTITLE end,
    tabs = tabs,
})
