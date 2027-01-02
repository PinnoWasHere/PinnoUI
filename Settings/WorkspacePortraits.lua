-- The Portraits page (docs/tasks/p3-portraits.yaml): the switch, the art collection, the
-- fallback, the shape, and each drawn layer with its color, opacity and size (the housing's
-- well, the art, the edge), then each unit's own switch (the
-- Player's and the Target's is their one Portrait choice), side, alignment, size, gap, artwork
-- opacity and tint, and offsets. The portraits draw no motion, so no layer has a timing
-- control. Every control is one of PenUltimate UI's own portraits settings through Daylight.SetOwn,
-- with its reset mark. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Media, Portrait = ns.Workspace, ns.Controls, ns.Daylight, ns.Media, ns.Portrait

local function changed() Workspace.Refresh() end

-- One portraits setting: get, set, and its reset mark back to the shipped default. Both read
-- through Portrait.Get, which never hands on a secret, so the mark compares plain values only.
local function own(key)
    local path = "portraits." .. key
    local function set(v)
        Daylight.SetOwn(path, v)
        Workspace.Changed(key, changed)
    end
    local function get() return Portrait.Get(key) end
    return get, set, Workspace.OwnReset(ns.DEFAULTS.portraits[key], get, set), Workspace.OwnKeep(path, changed)
end

local function check(label, key, desc, off)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc,
            get = function() return get() == true end, set = function(v) set(v == true) end, disabled = off, reset = reset })
    end
end

local function swatch(label, key, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = label,
            get = function() local c = get(); return { c[1], c[2], c[3] } end,
            set = function(v) set({ v[1], v[2], v[3] }) end, disabled = off, keep = keep, reset = reset })
    end
end

local function percent(label, key, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = 0, max = 100, step = 5, unit = "%",
            get = function() return get() * 100 end, set = function(v) set(v / 100) end, disabled = off, keep = keep, reset = reset })
    end
end

-- A slider in reference px, its bounds the setting's own.
local function amount(label, key, step, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        local spec = Portrait.SETTINGS[key]
        return Controls.Slider(parent, { label = label, min = spec.lo, max = spec.hi, step = step or 1, unit = "px",
            get = get, set = set, disabled = off, keep = keep, reset = reset })
    end
end

local function dropdown(label, key, choices, desc, build)
    return function(parent)
        local get, set, reset = own(key)
        return (build or Controls.Dropdown)(parent, { label = label, desc = desc, choices = choices, get = get, set = set,
            reset = reset })
    end
end

-- Housing and edge color are Transfer Seals (plan 2.4).
local function seal(label, key, choices, desc) return dropdown(label, key, choices, desc, Controls.Seal) end

local function list(pairs_) return function() return pairs_ end end

local COLLECTIONS = {}
for _, c in ipairs(Media.PORTRAIT_COLLECTIONS) do COLLECTIONS[#COLLECTIONS + 1] = { c, Media.PORTRAIT_NAMES[c] } end
COLLECTIONS = list(COLLECTIONS)
local FALLBACKS = list({ { "face", "The game's portrait" }, { "empty", "Empty frame" }, { "hide", "No portrait" } })
local SHAPES = list({ { "round", "Round" }, { "square", "Square" }, { "bevel", "Beveled" } })
local EDGES = list({ { "ink", "Black ink" }, { "class", "Class color" }, { "graphite", "Graphite" }, { "ivory", "Cream" }, { "custom", "Custom" } })
local SIDES = list({ { "left", "Left" }, { "right", "Right" } })
local ALIGNS = list({ { "top", "On the bar's top edge" }, { "center", "Centered on the bar" } })

local function beveled() return Portrait.Get("shape") == "bevel" end
local function notBeveled() return not beveled() end
local function notCustom() return Portrait.Get("edgeSource") ~= "custom" end

local FRAMES = ns.Carriers.STAYS and "player, target and party frames" or "player, target, party and PvP frames"

local function switch(parent)
    local get, set, reset = own("enabled")
    return Controls.Check(parent, { label = "PenUltimate UI portraits",
        desc = "Class portraits beside PenUltimate UI's " .. FRAMES .. ". They show while those frames "
            .. "are on. Off takes them away.",
        get = function() return get() == true end, set = function(v) set(v == true) end, reset = reset })
end

local B = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} })

local general = B.rows({
    "Artwork",
    { dropdown("Art style", "collection", COLLECTIONS, "The portrait collections, each with the nine classes."),
      dropdown("Without class art", "fallback", FALLBACKS,
          "What a unit with no class portrait shows: a creature, or a class the client hides.") },
    "Shape",
    { seal("Shape", "shape", SHAPES), amount("Bevel size (px)", "cut", 0.5, notBeveled),
      check("Mirror on the left", "mirror", "A portrait left of its frame cuts the opposite corners. The art is never flipped.", notBeveled) },
    "Backing",
    { swatch("Backing color", "housingColor"), percent("Backing opacity (%)", "housingAlpha") },
    "Edge",
    { seal("Edge color", "edgeSource", EDGES), swatch("Edge custom color", "edgeColor", notCustom),
      percent("Edge opacity (%)", "edgeAlpha") },
    { amount("Edge thickness (px)", "edgeSize", 0.25) },
    "Outer line",
    { swatch("Outer line color", "keylineColor", beveled), percent("Outer line opacity (%)", "keylineAlpha", beveled),
      amount("Outer line size (px)", "keylineSize", 0.25, beveled) },
})

-- A unit's rows. first: the control that turns its portrait on.
local function unitRows(unit, first)
    return {
        { first, dropdown("Side", unit .. "Side", SIDES), dropdown("Height", unit .. "Align", ALIGNS) },
        { amount("Size (px)", unit .. "Size"), amount("Gap (px)", unit .. "Gap", 0.5),
          percent("Artwork opacity (%)", unit .. "Alpha") },
        { swatch("Artwork tint", unit .. "Tint") },
        { amount("Portrait X", unit .. "X"), amount("Portrait Y", unit .. "Y") },
    }
end

-- The Player's and the Target's, M the frame's module: the portrait is one of its pictures, and its rows show while it is the one.
local function pictureRows(unit, M)
    local function round() return Portrait.Picture(unit, M) == "round" end
    local own = unitRows(unit, dropdown("Portrait layer", unit .. "Layer", ns.Layers.Choices, ns.Layers.NOTE))
    return B.rows({ { ns.WorkspaceUnitParts.Picture(unit, M) }, unpack(Workspace.ShownRows(round, own)) })
end

-- The previews (WorkspaceGroupPreview.lua): the art alone, then each unit with its portrait.
local GP = ns.WorkspaceGroupPreview
local drawPlayer, playerInputs = GP.PortraitPlayer()
local drawTarget, targetInputs = GP.PortraitTarget()
local drawCarriers, buildCarriers, carrierInputs = ns.WorkspaceCarriers.PreviewOf(".portraits", GP.PortraitSettings)
local group = GP.Party("portraits.party", GP.PortraitSettings)

local tabs = {
    { id = "general", label = "General", rows = general, specimen = GP.DrawArt, build = GP.BuildArt,
        preview = { note = "Class art and a creature, at the player's size.", parts = GP.ART_PARTS } },
    { id = "player", label = "Player", rows = pictureRows("player", ns.Player), specimen = drawPlayer,
        preview = playerInputs },
    { id = "target", label = "Target", rows = pictureRows("target", ns.WorkspacePlayer.Facade(ns.Player.Target)), specimen = drawTarget,
        preview = targetInputs },
    GP.Tabs(group, GP.PARTY, { { id = "party", label = "Party", rows = B.rows(unitRows("party", check("Show on party members", "party"))) } })[1],
}
if not ns.Carriers.STAYS then
    table.insert(tabs, 4, { id = "arena", label = "PvP frames", rows = B.rows(unitRows("arena", check("Show on the PvP frames", "arena"))), specimen = drawCarriers, build = buildCarriers,
        preview = carrierInputs })
end

Workspace.AddModule({
    id = "portraits", label = "Portraits",
    enabled = "portraits.enabled", switch = switch,
    subtitle = "Class portraits beside the " .. FRAMES,
    tabs = tabs,
})
