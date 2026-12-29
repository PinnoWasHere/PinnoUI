-- Global appearance's cast bar preview (docs/tasks/global-links-casts.yaml): one bar in each state,
-- drawn by the live cast bar's own code (PlayerTiming.New) at the Player's default size, from an
-- empty store of its own, so every linked setting reads its global value or the default. Nothing is
-- saved, and no live bar is touched.

local _, ns = ...
if not ns.ready then return end

local Player, PT, Layout, Geometry, WPv = ns.Player, ns.PlayerTiming, ns.Layout, ns.Geometry, ns.WorkspacePreview

local CP = {}
ns.WorkspaceCastPreview = CP

-- The states (PlayerTiming.STATES), each under its section's name on the page. An interrupted cast
-- says who interrupted it, as a target's does.
local NAMES = { normal = "Cast", channel = "Channel", protected = "Can't interrupt", interrupted = "Interrupted",
    completed = "Completed" }

local settings
local function store()
    settings = settings or Layout.Fill({}, Player.DEFAULTS, Player.FOLLOW)
    return settings
end

local stage
local bars = {}
local draws = 0

-- What a cast bar asks of the unit frame it hangs under: here an edge of the frame's width.
local function newBar(parent, state)
    local part = CreateFrame("Frame", nil, parent)
    local edge = CreateFrame("Frame", nil, part)
    edge:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
    local host = { frame = edge, origin = { x = 0, y = 0 } }
    local I = { key = "cast.global." .. state, unit = "player", description = { castPiece = false, kicked = true } }
    function I.Frame() return host end
    I.Store = store
    function I.Version() return draws end
    function I.ClassToken() return WPv.OwnClass() end
    PT.New(I, { sample = true, events = false, fixture = { castState = state, cast = NAMES[state] } })
    return { part = part, host = host, cast = I.cast }
end

-- One state's bar after a draw (its Ca, PlayerTiming.New), or nil.
function CP.Bar(state) return bars[state] and bars[state].cast end

-- Calls add for the bar of a normal cast, or for each of the other states' bars.
function CP.Bars(add, normal)
    for _, state in ipairs(PT.STATES) do
        local cast = CP.Bar(state)
        if cast and cast.bar and (state == "normal") == normal then add(cast.bar.frame) end
    end
end

-- Lays the bars out one under another, and answers the size of them all in px.
local function lay()
    draws = draws + 1
    local parts, s = {}, store()
    for i, state in ipairs(PT.STATES) do
        local bar = bars[state] or newBar(stage.frame, state)
        bars[state] = bar
        local edge = bar.host.frame
        local k = Layout.PxPerUnit() * Layout.Scale(edge)
        local g = Player.Geometry(s, k)
        local W = g.cast and g.cast.W or g.W
        edge:SetSize(Geometry.Px(edge, W), Geometry.Px(edge, 1))
        bar.host.px = { k = k, W = W, H = 0, total = 0 }
        bar.cast.Start()
        local H = bar.cast.Reach()
        bar.part:SetSize(Geometry.Px(bar.part, W), Geometry.Px(bar.part, H))
        parts[i] = { frame = bar.part, w = W, h = H }
    end
    return stage.Stack(parts, WPv.APART)
end

function CP.Draw(frame)
    stage = stage or WPv.NewStage({ Player.KEY })
    stage.Draw(frame, lay)
end

-- The world's height for the bars at their own size.
function CP.Px(s)
    local st = store()
    local one = st["cast.height"] + st["cast.gap"] + ns.Style.CAST.text.below / Player.REF
    return WPv.Tall(Layout.Px(one * #PT.STATES, Layout.PxPerUnit() * Layout.MoverScale(Player.KEY)) + 4 * WPv.APART, 8, s)
end
