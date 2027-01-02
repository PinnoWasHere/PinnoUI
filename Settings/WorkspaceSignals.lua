-- The Threat and damage section of the Target's page (docs/tasks/target-extras.yaml): the threat stroke, the threat
-- percent, and what your damage over time will do. Each card starts with Daylight UI's own settings for it, edited in place
-- (Workspace.Consumed), then has the look of what PenUltimate UI draws. Opening it writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, WPv = ns.Workspace, ns.WorkspacePreview

local WS = {}
ns.WorkspaceSignals = WS

-- What the section's preview shows by its health: from CLOSE percent up you are close to pulling the sample (PULL percent of
-- it), under that it is on you. DOTS: the share of its most health your damage over time still takes, which kills it at Low.
WS.SAMPLE = { CLOSE = 90, PULL = 86, DOTS = 0.3 }

local function open()
    local pv = Workspace.PreviewOf()
    return pv ~= nil and pv.lineup == "signals"
end

-- The Target's fixture, in the game's own names where it has one.
WS.FIXTURE = {
    threatShared = true,
    UnitDetailedThreatSituation = function()
        if not open() then return nil end
        if WPv.Percent() >= WS.SAMPLE.CLOSE then return false, 1, WS.SAMPLE.PULL, WS.SAMPLE.PULL, 4300 end
        return true, 3, 100, 100, 5000
    end,
    signals = function() return open() and { dots = WS.SAMPLE.DOTS } or nil end,
}

local TAG = "Daylight UI's number, in a group or with a pet: 100% means it turns on you. A boss can hide it from the colors, "
    .. "which then stay white."

-- The section's rows. make: the page's own builders on the Target's settings, color(label, key), amount(label, key, lo, hi,
-- step) and opacity(label, key).
function WS.Rows(make)
    local function theirs(key, label, kind, o)
        o = o or {}
        o.label, o.kind = label, kind or "slider"
        return Workspace.Consumed("UnitFrames", "target." .. key, o)
    end
    local rows = {
        "Threat outline",
        { theirs("showThreat", "Threat colors", "toggle") },
        { make.color("Aggro color", "aggro.color"), make.color("Close to pulling color", "aggro.warn") },
        { make.opacity("Threat opacity", "aggro.alpha"), make.amount("Threat thickness (px)", "aggro.size", 0, 8, 0.25),
            make.amount("Threat offset (px)", "aggro.offset", 0, 10, 0.25) },
        "Threat percent",
        { note = TAG },
        { theirs("threatTag", "Threat % tag", "toggle"), theirs("threatTagAt", "Threat tag position", "dropdown") },
        { theirs("threatTagX", "Threat tag left / right"), theirs("threatTagY", "Threat tag up / down") },
        { theirs("threatTagWidth", "Threat tag width"), theirs("threatTagHeight", "Threat tag height") },
        { theirs("threatTagSize", "Threat tag text size"), theirs("media.threatFont", "Threat tag font", "dropdown", { fonts = true }) },
        { theirs("threatTagColor", "Threat tag color", "dropdown"), make.opacity("Threat number opacity", "threatTag.alpha") },
        { theirs("threatTagBox", "Threat tag box", "toggle"), theirs("threatTagSlant", "Threat tag angled end", "toggle") },
        { make.color("Tag background color", "threatTag.well.color"), make.opacity("Tag background opacity", "threatTag.well.alpha") },
        { make.color("Tag border color", "threatTag.border.color"), make.opacity("Tag border opacity", "threatTag.border.alpha"),
            make.amount("Tag border thickness (px)", "threatTag.border.size", 0, 8, 0.25) },
    }
    if ns.Daylight.Retail() then return rows end   -- Daylight UI counts no damage over time there (Dots.lua)
    for _, row in ipairs({
        "Damage over time left",
        { theirs("dotTint", "DoT damage left", "toggle") },
        { make.color("Shade color", "dots.color"), make.opacity("Shade opacity", "dots.alpha") },
        { make.color("Shade line color", "dots.edge.color"), make.opacity("Shade line opacity", "dots.edge.alpha"),
            make.amount("Shade line thickness (px)", "dots.edge.size", 0, 8, 0.25) },
        "Kill skull",
        { theirs("dotSkull", "Skull when your DoTs will kill it", "toggle") },
        { make.color("Skull color", "dots.skull.color"), make.opacity("Skull opacity", "dots.skull.alpha"),
            make.amount("Skull size (px, 0 fits)", "dots.skull.size", 0, 60, 1) },
    }) do rows[#rows + 1] = row end
    return rows
end

-- What a click on each part of the preview opens, added to places.
function WS.Places(places)
    for part, row in pairs({ threatTag = "Threat percent", dotShade = "Damage over time left", killSkull = "Kill skull" }) do
        places[part] = { page = "target", section = "signals", row = row }
    end
    return places
end
