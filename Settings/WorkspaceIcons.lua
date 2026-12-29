-- The Icons section of the Target, Focus, PvP frames, Party and Raid pages (docs/tasks/frame-icons.yaml): a card for each icon the frame draws
-- (FrameIcons.KINDS), whose rows are Daylight UI's own settings for that frame, edited in place (Workspace.Consumed). The
-- section's preview shows a sample of each icon. Opening it writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, FrameIcons = ns.Workspace, ns.FrameIcons

local WI = {}
ns.WorkspaceIcons = WI

-- Each icon's card: its title, its rows everywhere, and the rows of a frame that lets it leave the name (Party, Raid). A row is
-- { Daylight UI's setting, its label while Daylight UI cannot say, kind }.
local function place(key, label)
    return { { key .. "Pos", label .. " position", "dropdown" }, { key .. "X", label .. " left / right" }, { key .. "Y", label .. " up / down" } }
end
WI.CARDS = {
    marker = { title = "Raid marker", { { "showMarker", "Raid marker", "toggle" }, { "markerSize", "Raid marker size" } },
        moved = { place("marker", "Raid marker") } },
    leader = { title = "Leader crown", { { "showLeader", "Leader crown", "toggle" } },
        scaled = { { "leaderSize", "Leader crown size" } },
        moved = { { { "leaderPx", "Leader crown pixel size" } }, place("leader", "Leader crown"),
            { { "leaderHideInCombat", "Show leader crown in combat", "toggle" } } } },
    role = { title = "Role icon", { { "showRole", "Role icon", "toggle" }, { "roleSize", "Role icon size" } },
        moved = { place("role", "Role icon"), { { "roleHideDamage", "Show the damage role icon", "toggle" },
            { "roleHideInCombat", "Show role icon in combat", "toggle" } } } },
    pvp = { title = "PvP flag", { { "showPvP", "PvP flag", "toggle" }, { "pvpSize", "PvP flag size" } } },
    ready = { title = "Ready check", { { "showReady", "Ready check answers", "toggle" }, { "readySize", "Ready check size" } },
        moved = { place("ready", "Ready check") } },
    summon = { title = "Summon", { { "showSummon", "Summon icon", "toggle" }, { "summonSize", "Summon size" } },
        moved = { place("summon", "Summon") } },
    rez = { title = "Rez", { { "showRez", "Rez icon", "toggle" }, { "rezSize", "Rez size" } }, moved = { place("rez", "Rez") } },
}
local LEVEL = { title = "Level", { { "showLevel", "Level", "toggle" }, { "levelTextSize", "Level text size" } },
    { { "levelColor", "Level text color", "dropdown" }, { "levelCustom", "Custom level text color", "color" } } }

local NOTES = {
    party = "With the name or portrait, an icon stands on the portrait, or on the rail after the name with no portrait. The rez icon "
        .. "starts clear of the health percent.",
    raid = "At its first spot an icon keeps clear of the name, the percent and the dispel square: the crown on the top right corner, "
        .. "the others in the bottom corners. Pick another spot to place it as Daylight UI does.",
    raidSizes = "A raid size that follows Raid 10 in Daylight UI shares these settings with it.",
}

-- A page row of Daylight UI's settings in list, as in WI.CARDS, for frame name. scope(): Daylight UI's settings key for it now, name
-- when nil.
function WI.Controls(name, scope, list)
    local controls = {}
    for i, r in ipairs(list) do
        local path = name .. "." .. r[1]
        if scope then path = function() return scope() .. "." .. r[1] end end
        controls[i] = Workspace.Consumed("UnitFrames", path, { label = r[2], kind = r[3] or "slider" })
    end
    return controls
end

-- The rows of frame name (one of FrameIcons.KINDS). scope: as in WI.Controls.
function WI.Rows(name, scope)
    local out = {}
    local function row(list) out[#out + 1] = WI.Controls(name, scope, list) end
    local function card(c, moves)
        out[#out + 1] = c.title
        for _, list in ipairs(c) do row(list) end
        if c.scaled and name ~= "raid" then row(c.scaled) end
        for _, list in ipairs(moves and c.moved or {}) do row(list) end
    end
    if NOTES[name] then out[1] = { note = NOTES[name] } end
    if name == "raid" then out[2] = { note = NOTES.raidSizes } end
    if name == "focus" or name == "arena" then card(LEVEL) end
    for _, kind in ipairs(FrameIcons.KINDS[name]) do card(WI.CARDS[kind], name == "party" or name == "raid") end
    return out
end

-- What a click on each icon of page's preview opens, added to places.
function WI.Places(name, places)
    for _, kind in ipairs(FrameIcons.KINDS[name]) do
        places[kind .. "Icon"] = { page = name, section = "icons", row = WI.CARDS[kind].title }
    end
    return places
end

-- A single unit's sample icons: icons while its page's Icons section is open, else none.
function WI.Sample(icons)
    return function()
        local pv = Workspace.PreviewOf()
        return pv and pv.lineup == "icons" and icons or nil
    end
end

-- An NPC in the sample's place (WorkspacePreview.NPC) leads no group and has no flag.

ns.WorkspacePreview.NPC.icons = WI.Sample({ marker = 8 })
