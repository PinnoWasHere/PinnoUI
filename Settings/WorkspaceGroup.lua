-- Party settings. Only the on/off switch lives in the module defaults.
local _, ns = ...
if not ns.ready then return end

local Party, Workspace, Controls = ns.Party, ns.Workspace, ns.Controls
local B = Workspace.Binder({ store = Party.Settings, set = Party.Set, defaults = Party.DEFAULTS,
    redraw = Party.Redraw, track = function() return ns.Layout.Track("party") end,
    stored = function() return ns.Layout.Peek("party") end, own = Party.Own, link = "party",
    missing = function() return false end, changed = Workspace.Refresh })

-- Daylight UI's own switch for party goes with PenUltimate UI's, from this click alone
-- (Daylight.SyncNativeSwitch; see WorkspaceSecondary.lua's WS.Switch for the full reasoning).
local function switch(parent)
    local function on() return ns.IsOn("party.enabled") end
    local function set(v)
        v = v == true
        if v then ns.Daylight.SyncNativeSwitch("party", true) end
        ns.Daylight.SetOwn("party.enabled", v)
        if not v then ns.Daylight.SyncNativeSwitch("party", false) end
        Workspace.Refresh()
    end
    return Controls.Check(parent, { label = "PenUltimate UI party", get = on, set = set,
        reset = { isDefault = function() return not on() end, run = function() set(false) end } })
end

local labels = { paper = "Paper tags", quiet = "Plain icons", daylight = "Daylight UI's look", flat = "Flat", glow = "Glow tip", flow = "Flow", general = "Follow Daylight UI", [""] = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick outline", class = "Class", custom = "Custom", auto = "Automatic", resource = "Resource", role = "Role",
    index = "Roster order", name = "Name", left = "Left", right = "Right", debuff = "Follow debuffs",
    daylight = "Follow Daylight UI", heals = "Heals and shields", mine = "Only yours", all = "All", dispel = "Only ones you can dispel", line = "On one line", stack = "On two lines",
    groups = "Yours, dispellable, others", raid = "Ones that matter in a fight",
    top = "\\  Top cut", bottom = "/  Bottom cut", tile = "Tile edge", state = "Cast state", classdark = "Class (dark)" }

-- The preview: the page's own tiles on fixtures (WorkspaceGroupPreview.lua). States, Cast and Icons
-- each give them states of their own.
local GP, Theirs = ns.WorkspaceGroupPreview, ns.WorkspaceTheirs
local group = GP.Party("party.preview")

-- Use the same property for validation, reset marks and control bounds. A held slider stores
-- each value it passes (D15); a change to the secure layout waits for combat to end (Party.Set).
local function field(key, label, off)
    local spec = Party.SETTINGS[key]
    local percent = type(spec) == "table" and spec.hi == 1
    local get, set = B.bind(key, percent and 100 or nil)
    return Workspace.ShownWhen(function() return Workspace.Draws(Party.SETTINGS, B.store(), key) end, function(parent)
        local o = { key = key, label = label, get = get, set = set, reset = B.reset(key), keep = B.keep(key),
            source = B.source(key), disabled = off }
        if spec == "switch" then return Controls.Check(parent, o) end
        if spec == "color" then return GP.Swatch(parent, o, B, Party.SETTINGS, group) end
        if spec.lo then
            o.min, o.max = spec.lo, percent and 100 or spec.hi
            local fine = o.max <= 8 and not key:find("count$") or key == "aggro.offset" or key == "mark.offset" or key:find("^castShape%.")
            o.step = key == "castCompleted.hold" and 0.1 or key == "fill.grain" and 0.5 or fine and 0.25 or 1
            if percent then o.label = label .. " (%)" end
            return Controls.Slider(parent, o)
        end
        if spec == "list" then
            o.choices = key:find("texture$") and ns.Media.BarChoices or function() return ns.Media.FontChoices() end
            return Controls.Dropdown(parent, o)
        end
        local choices = {}
        for _, choice in ipairs(spec) do
            local after = choice == "name" and key:find("%.anchor$")
            choices[#choices + 1] = { choice, after and "After name" or labels[choice] }
        end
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

local function outline(key, name)
    return { field(key .. ".source", "Color source"), field(key .. ".color", "Custom color"),
        field(key .. ".alpha", name .. " opacity") }
end

local function gradient(key)
    return { field(key .. ".source", "Color source"), field(key .. ".from", "Custom start"),
        field(key .. ".to", "Custom end") }
end

local general = B.rows({
    { field("showPlayer", "Show yourself"), field("sortBy", "Sort by") },
    "Member size (changes wait for combat to end)",
    { field("width", "Width"), field("height", "Body height"), field("bevel", "Right angle cut") },
    { field("railHeight", "Rail height"), field("spacing", "Member spacing") },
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
    "Health percent",
    { field("percent.on", "Show percent"), field("percent.color", "Color"), field("percent.alpha", "Text opacity") },
    { field("percent.source", "Text color"), field("percent.dark", "Darkness") },
    { field("percent.size", "Text size"), field("percent.x", "Inset from end"), field("percent.y", "Vertical offset") },
    { field("percent.shadow", "Text shadow"), field("percent.shadowColor", "Text shadow color"),
        field("percent.shadowAlpha", "Text shadow opacity") },
    { field("percent.shadowX", "Text shadow X"), field("percent.shadowY", "Text shadow Y") },
})

local edges = B.rows({
    "Body outline", outline("rim", "Rim"), { field("rim.size", "Thickness") },
    "Outer line", layer("keyline", "Line", "thickness"),
    "Offset print", layer("plate", "Print"), { field("plate.x", "X offset"), field("plate.y", "Y offset") },
    "Bloom", outline("bloom", "Bloom"),
    { field("bloom.softness", "Bloom softness"), field("bloom.spread", "Spread") },
    "Shadow",
    { field("shadow.color", "Color"), field("shadow.alpha", "Shadow opacity"), field("shadow.softness", "Shadow softness") },
    { field("shadow.y", "Drop") },
})

local states = B.rows({
    "Dead, ghost and offline", layer("state", "Word", "size"),
    { field("state.fillAlpha", "Power fill opacity") },
    "Bar of the dead, ghosts and offline",
    layer("state.dead", "Dead fill"),
    layer("state.ghost", "Ghost fill"),
    layer("state.offline", "Offline fill"),
    "Aggro outline", layer("aggro", "Line", "thickness"),
    { field("aggro.offset", "Distance from body") },
    "Target outline",
    ns.WorkspaceIcons.Controls("party", nil, { { "targetMark", "Target outline", "toggle" },
        { "targetMarkColor", "Target outline color", "dropdown" }, { "targetMarkCustom", "Custom target outline color", "color" } }),
    { field("mark.alpha", "Outline opacity"), field("mark.size", "Outline thickness"), field("mark.offset", "Outline distance") },
})

local function position(kind)
    return { field(kind .. ".anchor", "Anchor"), field(kind .. ".x", "X offset"), field(kind .. ".y", "Y offset") }
end

local auras = { { note = "Tile edge uses the chosen side. After name fits rows along the tab." },
    { note = "Positive X moves right and positive Y moves up." },
    { field("auras.join", "Buffs and debuffs") },
    { note = "On one line the debuffs come first. Rows on different sides stay apart." } }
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
auras[#auras + 1] = { note = "Set count to zero to hide a row. Lists follow Daylight UI’s party settings." }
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
auras[#auras + 1] = { note = "The game draws live icons. Test mode shows one on Ironfell." }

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

local rail = B.rows({
    "Rail background", layer("rail.well", "Background"),
    "Level box", layer("rail.box", "Box"),
    "Rail outline", outline("rail.rim", "Rim"), { field("rail.rim.size", "Rim thickness") },
    "Level", { field("rail.level.on", "Show level and divider") }, layer("rail.level", "Level", "size"),
    "Divider", layer("rail.divider", "Divider", "thickness"),
    "Name", layer("rail.name", "Name", "size"),
})

local power = B.rows({
    "Power bar (changes wait for combat to end)", { field("stripHeight", "Power height"), field("stripGap", "Power gap") },
    "Remaining power", gradient("strip.fill"),
    { field("strip.fill.alpha", "Fill opacity"), field("strip.fill.texture", "Power bar texture") },
    "Missing power", layer("strip.well", "Background"),
    "Strip outline", outline("strip", "Rim"), { field("strip.size", "Thickness") },
})

local cast = {
    "Cast bar", { note = "Under the power strip. Taller bars increase member spacing." },
    { field("cast.on", "Show casts"), field("cast.height", "Height"), field("cast.gap", "Gap") },
    { field("cast.reverse", "Reverse fill"), field("castShape.cut", "End cut"), field("castShape.tail", "Tail cut") },
    { field("castFace.stop", "Middle stop"), field("castFace.alpha", "Fill opacity"),
        field("castFace.texture", "Cast bar texture") },
    layer("castWell", "Background"),
}
local castNames = { normal = "Cast", channel = "Channel", protected = "Non-interruptible",
    interrupted = "Interrupted", completed = "Completed" }
for _, state in ipairs(ns.PlayerTiming.STATES) do
    local g = ns.PlayerTiming.STATE_GROUP[state]
    cast[#cast + 1] = castNames[state]
    cast[#cast + 1] = { field(g .. ".color1", "Start"), field(g .. ".color2", "Middle"), field(g .. ".color3", "End") }
    if Party.SETTINGS[g .. ".rim"] then
        cast[#cast + 1] = { field(g .. ".rim", "State rim", function() return not ns.PlayerTiming.StateRim(B.store()) end) }
    end
end
cast[#cast + 1] = { field("castCompleted.hold", "Hold (seconds)") }
for _, part in ipairs({ { "castRim", "Rim" }, { "castGlow", "Leading glow" },
        { "castEdge", "Leading edge" }, { "castBloom", "Bloom" } }) do
    local g, name = part[1], part[2]
    cast[#cast + 1] = name
    cast[#cast + 1] = { field(g .. ".source", "Color source"), field(g .. ".custom", "Custom color"),
        field(g .. ".alpha", name .. " opacity") }
    if g == "castBloom" then
        cast[#cast + 1] = { field(g .. ".softness", "Bloom softness"), field(g .. ".spread", "Bloom spread") }
    else
        cast[#cast + 1] = { field(g .. ".size", name .. " width") }
    end
end
cast[#cast + 1] = "Shadow"
cast[#cast + 1] = layer("castShadow", "Shadow")
cast[#cast + 1] = { field("castShadow.softness", "Shadow softness"), field("castShadow.spread", "Shadow spread") }
cast[#cast + 1] = { field("castShadow.x", "X offset"), field("castShadow.y", "Y offset") }
cast[#cast + 1] = "Printed dots and burst"
cast[#cast + 1] = layer("castDots", "Dots", "spacing")
cast[#cast + 1] = layer("castBurst", "Burst", "size")
cast[#cast + 1] = { field("castBurst.rate", "Burst speed") }
cast[#cast + 1] = "Interrupt shatter"
cast[#cast + 1] = { field("castShatter.slash", "Slash color"), field("castShatter.color", "Shard color"),
    field("castShatter.alpha", "Shatter opacity") }
cast[#cast + 1] = { field("castShatter.size", "Shatter size"), field("castShatter.speed", "Shatter speed") }
cast[#cast + 1] = "Stripes, line and ticks"
cast[#cast + 1] = { note = "Non-interruptible stripes, the interruption line and channel ticks." }
cast[#cast + 1] = layer("castHatch", "Stripe", "spacing")
cast[#cast + 1] = layer("castFault", "Line", "thickness")
cast[#cast + 1] = layer("castTicks", "Tick", "width")
cast[#cast + 1] = "Spell and time"
cast[#cast + 1] = { note = "Drawn inside bars at least 9 px high." }
for _, name in ipairs({ "Spell", "Time" }) do
    local g = "cast" .. name
    cast[#cast + 1] = { field(g .. ".show", "Show " .. name:lower()), field(g .. ".custom", name .. " color") }
    cast[#cast + 1] = { field(g .. ".alpha", name .. " opacity"), field(g .. ".size", name .. " size") }
end

local predictions = { { field("predictHeals", "Incoming heals"), field("predictAbsorbs", "Absorbs") },
    { field("predict.look", "Incoming heal look") } }
local layerName = { heals = "Incoming heals", ownHeals = "Your heals", absorbs = "Absorbs",
    overshield = "Overshield", healAbsorbs = "Heal absorbs" }
for _, name in ipairs(ns.Player.PREDICT_LAYERS) do
    predictions[#predictions + 1] = layerName[name]
    predictions[#predictions + 1] = { field("predict." .. name, "Color"),
        field("predict." .. name .. "Alpha", layerName[name] .. " opacity") }
end

local PARTY = "UnitFrames.party"
local lists = GP.Lists("party", B, { PARTY, "Debuffs", "Crowd control", "Buffs", "Big defensives" })

local tabs = GP.Tabs(group, GP.PARTY, {
    { id = "general", label = "General", rows = Theirs.Rows(general, { GP.InParty() }) },
    { id = "body", label = "Health", rows = body, actions = B.actions("health") },
    { id = "edges", label = "Edges", rows = edges, actions = B.actions("edges") },
    { id = "states", label = "States", rows = states },
    { id = "rail", label = "Rail", rows = rail, actions = B.actions("rail") },
    { id = "power", label = "Power", rows = power, actions = B.actions("power") },
    { id = "cast", label = "Cast", rows = B.rows(cast), actions = B.actions("cast") },
    { id = "predict", label = "Prediction", rows = B.rows(predictions) },
    { id = "auras", label = "Auras", rows = Theirs.Rows(B.rows(auras), { lists }) },
    { id = "dispel", label = "Dispel", rows = dispel },
    { id = "icons", label = "Icons", rows = B.rows(ns.WorkspaceIcons.Rows("party")) },
}, { "states", "cast", "icons" })

local petsDraw, petsHeight, petsWhole = Theirs.Sample(PARTY, 200, 420)
local targetsDraw, targetsHeight, targetsWhole = Theirs.Sample("UnitFrames.partyTarget", 160, 420)
tabs[#tabs + 1] = { id = "pets", label = "Pets", rows = Theirs.Rows(nil, { { PARTY, "Pets" } }), specimen = petsDraw, specimenHeight = petsHeight,
    keeps = true, preview = { note = "theirPets", parts = { ns.WorkspaceReveal.Part("party", "pets", "Pets", petsWhole) } } }
tabs[#tabs + 1] = { id = "targets", label = "Targets", rows = Theirs.Rows(nil, { { "UnitFrames.partyTarget", Theirs.REST } }), specimen = targetsDraw,
    specimenHeight = targetsHeight, keeps = true,
    preview = { note = "theirs", parts = { ns.WorkspaceReveal.Part("party", "targets", "Health and power", targetsWhole) } } }

Workspace.AddModule({
    id = "party", label = "Party",
    enabled = "party.enabled", switch = switch,
    subtitle = 'PenUltimate UI steps aside for “Show raid frames in party” in Daylight UI.',
    tabs = tabs,
})
