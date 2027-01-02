-- PenUltimate UI's class portraits (Study 058-C-R2, the owner's selection JSON; docs/tasks/p3-portraits.yaml):
-- a square of class art in a housing beside the Player, the Target, each Party member and each PvP frame, as a
-- part of the unit factory (Player.New's D.parts). Each draws three layers on its own frame:
-- the housing's well, the art over it, and the edge stroke centered on the outline, with an outer line. It is
-- round as shipped (Study 068's party badge), or square, or beveled. The bevel
-- cuts two opposite corners, b = min(cut, size / 4) along both sides (058-C-R2.html portraitTile):
-- the top left and bottom right, or the top right and bottom left when mirrored. The art itself
-- is never flipped.
--
-- The art is the unit's class in the chosen collection (Media.PORTRAITS). A unit with no art
-- (an NPC, a class the collection lacks, a file the client refuses)
-- takes the fallback: the game's 2D face of the unit, as Daylight UI's class portrait falls back
-- to it (DaylightUI_UnitFrames/UnitFrames.lua:3535-3590 UF.UpdatePortrait), the empty housing,
-- or nothing. A fixture (a preview or a sample) never reads the live unit: its class is the
-- fixture's portraitClass, and its fallback is the empty housing. A fixture's creature has no class,
-- as in the game, and its portraitClass's art stands for the game's own picture of it. A fixture whose portraitOwn
-- holds (the Settings preview on "Your class") draws the player's own portrait as the live
-- frame does: the unit's class, the face fallback and the body's edge pair.
--
-- A Player or a Target has one picture: its portrait, when on, stands in for the eye art (Eyes.lua), and both pages pick it
-- with Portrait.Picture and Portrait.Pick.
--
-- Settings are PenUltimate UI's own (portraits.* in Options.lua), shipped off. Every portrait draws
-- from one snapshot of them and of PenUltimate UI's own switch, taken by Portrait.Apply out of
-- combat, so a change made in a fight reaches placement and drawing together once it ends. The
-- portrait takes no mouse input. A secure button of its own covers its place (P.Clicks).
--
-- Placement follows Daylight UI's model (D12). The portrait stands beside the body at the size
-- and place the player sets, and may cover a neighbor. While it shows, the unit's status icons
-- and level ride on it (Player's I.PlaceStatus reads P.Spot), as Daylight UI's ride on its ring
-- (DaylightUI_UnitFrames/UnitFrames.lua UF.LayoutStatus, UF.HomePortrait). They go back to their
-- own place when it hides. Party's aura rows on its side start past it, a plain gap like
-- Daylight UI's ring reach (AuraGroups.lua AuraGroups.Box). A portrait taller than a member
-- overlaps the next one.

local _, ns = ...
if not ns.ready then return end

local Player, Style, Render, Geometry, Media = ns.Player, ns.Style, ns.Render, ns.Geometry, ns.Media
local PS, REF = Style.PORTRAIT, Player.REF

local Portrait = {}
ns.Portrait = Portrait

local function secret(v) return issecretvalue and issecretvalue(v) end

-- The units that draw a portrait, by their description's name.
Portrait.UNITS = { "player", "target", "party", "arena" }
local DRAWS = { player = true, target = true, party = true, arena = true }

-- Each setting's kind: "switch", "color", a list of choices, or { lo, hi } (reference px or a
-- share from 0 to 1). The page's controls take their bounds from here.
local SHARE = { lo = 0, hi = 1 }
local OFFSET = { lo = -200, hi = 200 }
Portrait.SETTINGS = {
    enabled = "switch", mirror = "switch",
    collection = Media.PORTRAIT_COLLECTIONS, shape = { "round", "square", "bevel" }, cut = { lo = 0, hi = 16 },
    fallback = { "face", "empty", "hide" },
    housingColor = "color", housingAlpha = SHARE,
    edgeSource = { "ink", "class", "graphite", "ivory", "custom" }, edgeColor = "color", edgeAlpha = SHARE,
    edgeSize = { lo = 0, hi = 6 },
    keylineColor = "color", keylineAlpha = SHARE, keylineSize = { lo = 0, hi = 6 },
}
for _, u in ipairs(Portrait.UNITS) do
    local S = Portrait.SETTINGS
    S[u], S[u .. "Side"], S[u .. "Align"] = "switch", { "left", "right" }, { "top", "center" }
    S[u .. "Size"], S[u .. "Gap"] = { lo = 8, hi = 96 }, { lo = 0, hi = 60 }
    S[u .. "Alpha"], S[u .. "Tint"], S[u .. "X"], S[u .. "Y"] = SHARE, "color", OFFSET, OFFSET
end
Portrait.SETTINGS.playerLayer, Portrait.SETTINGS.targetLayer = ns.Layers.LEVELS, ns.Layers.LEVELS

-- The setting key's saved value, or its shipped default when it is missing, secret or not one
-- of its kind. A secret is never compared: the test for one comes first.
function Portrait.Get(key)
    local spec, v = Portrait.SETTINGS[key], ns.Get("portraits." .. key)
    local default = ns.DEFAULTS.portraits[key]
    if secret(v) then return default end
    if v == nil then return default end
    local ok = Player.Allowed(spec, v)
    if ok == nil or type(ok) ~= type(default) then return default end
    return ok
end

-- The settings the portraits draw from: taken whole by Portrait.Take, read through S. master is
-- PenUltimate UI's own switch, so turning it off in a fight waits with the frames' layout too. A take
-- that raised keeps the last whole snapshot and marks it stale, so the next refresh takes it
-- again (P.Refresh).
local snap, stale

-- The settings as they are now, in a table of their own.
function Portrait.Read()
    local t = {}
    for key in pairs(Portrait.SETTINGS) do t[key] = Portrait.Get(key) end
    t.master = ns.IsOn("enabled")
    return t
end

function Portrait.Take()
    stale = true
    snap, stale = Portrait.Read(), false
end

-- Runs fn(...) with t as the snapshot (a Settings Preview's own), and returns what it gives. The
-- live snapshot is back after it, whatever fn did.
function Portrait.With(t, fn, ...)
    local was, old = snap, stale
    snap, stale = t, false
    local ok, a, b = ns.Daylight.Run(fn, ...)
    snap, stale = was, old
    if ok then return a, b end
end

-- Whether the snapshot missed a change: the last take raised.
function Portrait.Stale() return stale == true end

local function S(key)
    if not snap then Portrait.Take() end
    return snap[key]
end

-- Whether unit's portraits draw at all: PenUltimate UI, the portraits switch and the unit's own.
function Portrait.On(unit)
    return S("master") == true and S("enabled") == true and DRAWS[unit] == true and S(unit) == true
end

-- The picture of unit ("player" or "target"), whose frame's module is M (Player or Player.Target): "round", "eyes", "breakout",
-- "splash" or "none". The round portrait is it whatever the art's own settings say.
function Portrait.Picture(unit, M)
    if Portrait.Get("enabled") and Portrait.Get(unit) then return "round" end
    local st = M.Settings()
    return st["eyes.on"] == false and "none" or st["eyes.art"]
end

-- Gives unit that picture. The others keep their settings. The art's are set first, under a portrait that still shows.
function Portrait.Pick(unit, M, id)
    local own = ns.Daylight.SetOwn
    if id == "round" then
        if not Portrait.Get("enabled") then own("portraits.enabled", true) end
        return own("portraits." .. unit, true)
    end
    M.Set("eyes.on", id ~= "none")
    if id ~= "none" then M.Set("eyes.art", id) end
    if Portrait.Get(unit) then own("portraits." .. unit, false) end
end

-- The unit a factory instance draws a portrait for (one of Portrait.UNITS), or nil.
function Portrait.UnitOf(I)
    local D = I and I.description
    local name = type(D) == "table" and D.name
    if DRAWS[name] then return name end
    return nil
end

-- The portrait's geometry for unit at k px per reference px: its side px, its bevel cut in
-- reference px, the gap and offsets in px, and whether its bevel mirrors.
function Portrait.Plan(unit, k)
    local sizeRef = S(unit .. "Size")
    local size = math.max(1, math.floor(sizeRef * k + 0.5))
    local side = S(unit .. "Side")
    local cut = 0
    if S("shape") == "bevel" then cut = math.min(S("cut"), sizeRef * PS.cutShare) end
    return {
        size = size, side = side, align = S(unit .. "Align"), cut = cut,
        gap = math.floor(S(unit .. "Gap") * k + 0.5),
        x = math.floor(S(unit .. "X") * k + 0.5), y = math.floor(S(unit .. "Y") * k + 0.5),
        mirror = side == "left" and S("mirror") == true,
    }
end

-- The whole px the edge stroke paints past the portrait's box on each side at k px per
-- reference px. 0 while no edge or outer line draws.
function Portrait.StrokePx(k)
    return math.max(0, math.ceil(Portrait.Stroke() * k - 1e-9))
end

-- The same in reference px: the edge's outer half and the outer line around it, which a beveled one has not.
function Portrait.Stroke()
    local edge = S("edgeAlpha") > 0 and S("edgeSize") / 2 or 0
    return edge + (S("shape") ~= "bevel" and S("keylineAlpha") > 0 and S("keylineSize") or 0)
end

-- The portrait's top and bottom in px above the body's top line (below it is negative), for plan
-- on a body H px tall: its middle on the top line or on the body's middle, moved y up.
function Portrait.Span(plan, H)
    local mid = (plan.align == "top" and 0 or -H / 2) + plan.y
    local top = math.floor(mid + plan.size / 2 + 0.5)
    return top, top - plan.size
end

-- How far past its body's end the portrait of unit reaches, in reference px, on its side: the
-- gap, the size, an outward offset and the edge's outer half. 0 while it does not draw.
function Portrait.Reach(unit)
    if not Portrait.On(unit) then return 0, nil end
    local side = S(unit .. "Side")
    local x = S(unit .. "X")
    local out = side == "right" and x or -x
    local edge = Portrait.Stroke()
    return math.max(0, S(unit .. "Gap") + S(unit .. "Size") + out + edge), side
end

-- The edge's color for a unit whose body pair is pair (a function giving { from, to }): three
-- finite numbers from 0 to 1 (Player.Allowed), else graphite. A secret pair or color is never
-- indexed.
function Portrait.EdgeColor(pair)
    local src = S("edgeSource")
    if src == "ink" then return PS.edge.ink end
    if src == "graphite" then return PS.edge.graphite end
    if src == "ivory" then return PS.edge.ivory end
    if src == "custom" then return S("edgeColor") end
    local p = type(pair) == "function" and pair()
    if type(p) ~= "table" or secret(p) then return PS.edge.graphite end
    if not secret(p[1]) and Style.Whole(p[1]) then return Style.ClassStart(p[1]) end
    return Player.Allowed("color", p[1]) or PS.edge.graphite
end

-- Whether instance I's portrait reads as the live unit's: no fixture, or one whose portraitOwn
-- holds.
local function liveArt(fixture) return not fixture or fixture.portraitOwn == true end

-- Whether fixture's unit is a creature.
local function creature(fixture) return fixture ~= nil and fixture.UnitIsPlayer == false end

-- The class token instance I shows: the fixture's portraitClass for a fixture, else a player's
-- class as the factory reads it (nil when secret or not a player).
function Portrait.Token(I, fixture)
    if creature(fixture) then return nil end
    if not liveArt(fixture) then
        local t = fixture.portraitClass
        if type(t) == "string" and not secret(t) then return t end
        return nil
    end
    return I.IsPlayer() and I.ClassToken() or nil
end

-- What a unit with no class art shows: { unit } for the game's face, {} for the empty housing,
-- or nil for no portrait. A fixture's portraitFace, a file, stands for the game's face. px as in Portrait.Art.
function Portrait.Fallback(I, fixture, px)
    local fallback = S("fallback")
    if fallback == "hide" then return nil end
    if fallback == "face" then
        if fixture and fixture.portraitFace then return { file = fixture.portraitFace, face = true } end
        if creature(fixture) then return { file = Media.PortraitIcon(S("collection"), fixture.portraitClass, px) } end
        if liveArt(fixture) and type(I.unit) == "string" then return { unit = I.unit } end
    end
    return {}
end

-- The art for instance I whose class token is token: { file } for its class in the chosen
-- collection, { hidden, files, ids } for a class the client hides (Render.HousingClassArt), else
-- its fallback. px: the screen pixels it is drawn high, which picks the file's size (the client shrinks a large one harshly).
function Portrait.Art(I, fixture, token, px)
    local file = Media.PortraitIcon(S("collection"), token, px)
    if file then return { file = file } end
    local hid = liveArt(fixture) and I.HiddenClass()
    local cells, ids = nil, nil
    if hid then cells, ids = ns.Daylight.ClassCells() end
    if cells then
        local files = {}
        for class in pairs(cells) do files[class] = Media.PortraitIcon(S("collection"), class, px) end
        return { hidden = hid.id, files = files, ids = ids }
    end
    return Portrait.Fallback(I, fixture, px)
end

-- Has a group's button host pass each unit its header gives it to its portrait button, in a fight too. The portrait button
-- holds the unit itself: it is not known whether the game's mouseover reads a unit through useparent-unit. Out of combat, and
-- before any HookScript of ours on that script: a wrap keeps what GetScript gives, which may leave out an earlier hook.
local FOLLOW = [[
    local portrait = name == "unit" and self:GetFrameRef("portrait")
    if portrait then portrait:SetAttribute("unit", value) end
]]
local follower
function Portrait.PassUnit(host)
    follower = follower or CreateFrame("Frame", nil, nil, "SecureHandlerBaseTemplate")
    SecureHandlerWrapScript(host, "OnAttributeChanged", follower, FOLLOW)
end

local function followUnit(host, b)
    SecureHandlerSetFrameRef(host, "portrait", b)
    b:SetAttribute("unit", ns.GroupHeader.Attribute(host, "unit"))
end

-- The parts made, so a settings change reaches each one. applying: Portrait.Apply's work runs.
local live = setmetatable({}, { __mode = "k" })
local applying = false

-- The portrait as a part of instance I: made with the frame, placed with its layout, drawn again
-- on a new unit, a member's state, the body's colors and a settings change, hidden with the
-- frame. A stopped part draws nothing until it starts again. o.portraits (a Settings Preview of
-- the Portraits page) gives the settings it draws from in place of the snapshot. Such a
-- part, and a sealed one (Player.New), is drawn by its page alone.
function Portrait.New(I, o)
    local P = {}
    local unit = Portrait.UnitOf(I)
    if not unit then return P end
    local box, events

    -- stopped: Stop ran. started: Start ran since. listening: the redraw events are registered.
    -- built: the box, its housing and its events are made. drawn: the portrait shows. down: it
    -- is put away, so hiding again is free.
    -- placed: the drawn state the status group was last placed for (nil: place it again).
    -- laid: the last layout's plan. anchored: that layout placed the box to its end.
    local stopped, started, listening, built = false, false, false, false
    local drawn, down = false, true
    local placed, laid, anchored
    local off, over                          -- off: its switch was off last. over: what rides on it, on a layer of its own
    local spot = {}

    -- Whether an event's unit u is the one this portrait draws. A unit the client hides is
    -- taken as this one, so the portrait draws again.
    local function mine(u)
        local own = I.unit
        if type(u) ~= "string" or type(own) ~= "string" or secret(u) or secret(own) then return true end
        return u == own
    end

    -- Makes the box, its housing and its event frame. Each piece is kept once made, so a build
    -- that raised is finished by the next call; the portrait counts as built only at the end.
    local function build()
        if built then return true end
        local f = I.Frame()
        if not (f and f.frame and f.health) then return false end
        if not box then
            box = CreateFrame("Frame", nil, f.frame)
            box:Hide()
        end
        box:SetFrameLevel(f.health:GetFrameLevel())
        box:EnableMouse(false)
        Render.Housing(box, { id = I.key .. ":portrait" })
        if not (o.fixture or events) then
            local e = CreateFrame("Frame")
            e:SetScript("OnEvent", function(_, event, u)
                if event ~= "PORTRAITS_UPDATED" and not mine(u) then return end
                P.Refresh()
            end)
            events = e
        end
        if not (o.sealed or o.portraits or o.shows) then live[P] = true end
        built = true
        return true
    end

    -- Registers the redraw events once started: the client's redraw of its portraits, and this
    -- unit's portrait or model changing or arriving late, as Daylight UI registers both per unit
    -- (DaylightUI_UnitFrames/UnitFrames.lua:6797, 6806, 6813).
    local function listen()
        if listening or not started or not events then return end
        ns.Daylight.RegisterOptional(events, "UNIT_PORTRAIT_UPDATE")
        ns.Daylight.RegisterOptional(events, "PORTRAITS_UPDATED")
        ns.Daylight.RegisterOptional(events, "UNIT_MODEL_CHANGED")
        listening = true
    end

    -- Sets whether the portrait shows, and places the status group for it: on the portrait while
    -- it shows, in its own place when it does not. Returns whether that placement ran to its end.
    -- One that failed, here or from another caller of I.PlaceStatus (I.StatusWhole), is placed
    -- again on the next call.
    local function show(on)
        drawn = on
        if placed == on and (not I.StatusWhole or I.StatusWhole()) then return true end
        placed = nil
        if I.PlaceStatus then
            local ran, whole = ns.Daylight.Run(I.PlaceStatus)
            if not ran or whole == false then return false end
        end
        if I.icons then I.icons.Moved() end
        if I.signals then I.signals.Moved() end
        placed = on
        return true
    end

    -- Puts the portrait away. Each step is guarded, so an error is reported and leaves the
    -- others done. It counts as put away only once every step did, the status group's move
    -- home included, so the next refresh tries again what failed. Put away already, it places
    -- the status group home again while the last placement, by any caller, is unfinished
    -- (I.StatusWhole), whatever placed holds. A finished one was made home, as nothing shows.
    -- One that is switched off fades out.
    local function hide()
        if not built then return end
        local was = off
        off = not stopped and not Portrait.On(unit)
        if down then
            if I.StatusWhole and not I.StatusWhole() then show(false) end
            return
        end
        local run = ns.Daylight.Run
        if off and not was and ns.Passage.Moves() and box:IsVisible() then
            local home = show(false)
            down = home
            return ns.Passage.Frame(box, false, function()
                local ran, away = run(Render.HousingAway, box.housing)
                down = down and ran and away ~= false
            end)
        end
        local ran, away = run(Render.HousingAway, box.housing)
        local hidden = run(box.Hide, box)
        local home = hidden and show(false)
        down = ran and away ~= false and hidden and home or false
    end

    -- The art layer: the class art, else the fallback when the client refuses the file, else
    -- the empty housing. False when the art cannot be taken away, so the portrait hides.
    local function paintArt(h, art, px)
        local look = { alpha = S(unit .. "Alpha"), color = S(unit .. "Tint"), coords = art.face and PS.faceCrop or nil }
        if art.files then
            if Render.HousingClassArt(h, art.hidden, { files = art.files, ids = art.ids, color = look.color, alpha = look.alpha }) then
                return true
            end
            art = Portrait.Fallback(I, o.fixture, px)
            if not art then return false end
        elseif art.file then
            look.file = art.file
            if Render.HousingArt(h, look) then return true end
            art = Portrait.Fallback(I, o.fixture, px)
            if not art then return false end
        end
        if art.unit then
            look.file, look.unit, look.coords = nil, art.unit, PS.faceCrop
            if Render.HousingArt(h, look) then return true end
        end
        return Render.HousingArtAway(h)
    end

    -- The edge's body pair: a fixture's from its portraitClass (the study's identities), else the
    -- body's own.
    local function edgePair(token)
        if not liveArt(o.fixture) and token then return Style.ClassPair(token) end
        return I.BodyPair(token)
    end

    -- A refused mask image (HousingPaint false, or a mask made with the art that did not lay)
    -- would leave the art or the well square, so the portrait hides and the next refresh paints
    -- it whole again.
    local function paint()
        local f = I.Frame()
        if stopped or not (Portrait.On(unit) and f and f.px and I.Present()) then return hide() end
        local token = Portrait.Token(I, o.fixture)
        local k = f.px.k / REF
        local plan = laid or Portrait.Plan(unit, k)
        local art = Portrait.Art(I, o.fixture, token, plan.size)
        if not art then return hide() end
        local h = box.housing
        local shape = S("shape")
        local round, bevel = shape == "round", shape == "bevel"
        local line = { color = S("keylineColor"), alpha = S("keylineAlpha"), size = S("keylineSize") }
        local edge = { color = Portrait.EdgeColor(edgePair(token)), alpha = S("edgeAlpha"), size = S("edgeSize"),
            keyline = not bevel and line.alpha > 0 and line.size > 0 and line or nil }
        down = false
        if not Render.HousingPaint(h, { w = plan.size, h = plan.size, scale = k, cut = plan.cut, corner = bevel or nil,
            side = plan.mirror and "right" or "left", tail = bevel and { cut = plan.cut, lean = "bottom" } or nil,
            well = { color = S("housingColor"), alpha = S("housingAlpha") }, border = not round and edge or nil }) then
            return hide()
        end
        if not (paintArt(h, art, plan.size) and Render.HousingWhole(h)) then return hide() end
        Render.HousingRound(h, round and { px = plan.size, border = { color = edge.color, alpha = edge.alpha, size = edge.size * k },
            keyline = edge.keyline and { color = line.color, alpha = line.alpha, size = line.size * k } } or nil)
        box:Show()
        if not ns.Passage.Shown(box) then
            ns.Passage.Frame(box, true)
        elseif off then
            ns.Passage.In(box)
        end
        off = false
        show(true)
    end

    -- Paints the housing, the art and the edge, or hides the portrait. A stale snapshot is taken
    -- again first (Portrait.Apply), and a box whose last layout did not finish is laid out
    -- again. An error is reported and hides it; none leaves this call.
    function P.Refresh()
        if not built then return end
        if Portrait.Stale() and not applying then Portrait.Apply() end
        if stopped or not Portrait.On(unit) then return hide() end
        if not anchored then return P.Layout() end
        if not ns.Daylight.Run(paint) then
            down = false
            hide()
        end
    end

    -- The secure button over the portrait's place, for a frame that has a unit button (host): the same unit, clicks,
    -- tooltip and click-casting. It hangs from host alone, never from the portrait, which shows and hides in a fight.
    -- It stands wherever the settings put a portrait, whether or not this unit has art, and is made, placed and hidden
    -- out of combat. g is the frame's geometry, down how far under host's top the body starts, in px. Returns it.
    local click, cast
    function P.Clicks(host, g, down)
        if InCombatLockdown() then
            return ns.Daylight.AfterCombat(function() P.Clicks(host, g, down) end, "portraitClicks:" .. I.key)
        end
        if not Portrait.On(unit) then
            if click then click:Hide() end
            return click
        end
        if not click then
            local b = CreateFrame("Button", nil, host, "SecureUnitButtonTemplate, PingableUnitFrameTemplate")
            I.Clickable(b)
            if o.secure then
                b:SetAttribute("unit", I.unit)
            else
                followUnit(host, b)
            end
            click = b
        end
        local plan = Portrait.Plan(unit, g.k / REF)
        local top = Portrait.Span(plan, g.H)
        local x = plan.side == "right" and g.W + plan.gap + plan.x or plan.x - plan.gap - plan.size
        click:SetSize(Geometry.Px(host, plan.size), Geometry.Px(host, plan.size))
        click:ClearAllPoints()
        click:SetPoint("TOPLEFT", host, "TOPLEFT", Geometry.Px(host, x), Geometry.Px(host, top - down))
        click:Show()
        return click
    end

    -- Beside the body's end on its side, gap px out, its middle on the body's top line or its
    -- middle, moved x right and y up, at the player's size. Nothing else moves or resizes it.
    -- The box counts as placed (anchored) only once this runs to its end.
    local function layout()
        if stopped or not build() then return end
        listen()
        local f = I.Frame()
        if not f.px then return end
        anchored = false
        local plan = Portrait.Plan(unit, f.px.k / REF)
        local top = Portrait.Span(plan, f.px.H)
        laid, placed = plan, nil
        local px = Geometry.Px(f.frame, plan.size)
        box:SetSize(px, px)
        box:ClearAllPoints()
        local dy = Geometry.Px(f.frame, top)
        if plan.side == "right" then
            box:SetPoint("TOPLEFT", f.health, "TOPRIGHT", Geometry.Px(f.frame, plan.gap + plan.x), dy)
        else
            box:SetPoint("TOPRIGHT", f.health, "TOPLEFT", Geometry.Px(f.frame, plan.x - plan.gap), dy)
        end
        anchored = true
        local layer = S(unit .. "Layer") or ns.Layers.DEFAULT
        ns.Layers.Set(box, f.frame, layer, f.health:GetFrameLevel(), "portrait", o.fixture ~= nil, function(_, n)
            Player.HoldLevel(box, n)
            Render.HousingLevel(box.housing)
        end)
        if layer ~= ns.Layers.DEFAULT and not over then
            over = CreateFrame("Frame", nil, box)
            over:SetAllPoints(f.text.layer)
            over:SetFrameLevel(box:GetFrameLevel() + PS.riders)
        end
        spot.over = layer ~= ns.Layers.DEFAULT and over or nil
        if o.secure then
            local b = P.Clicks(f.frame, f.px, 0)
            if b and not cast then cast = ns.Daylight.ClickCast(b) end
        end
        P.Refresh()
    end

    -- Every caller reaches the layout through here (the factory's layout, Party's relayout of
    -- its tiles, Portrait.Apply, P.Refresh), so one that raises is reported and hides the
    -- portrait, never stopping its frame. The next refresh lays it out again.
    function P.Layout()
        if ns.Daylight.Run(layout) then return end
        anchored = false
        down = false
        hide()
    end

    -- While the portrait shows, placed to its layout's end: its box, its side in px and the side
    -- it stands on, for the status icons and the level that ride on it. nil otherwise.
    function P.Spot()
        if not (drawn and box and laid and anchored) then return nil end
        spot.box, spot.size, spot.side = box, laid.size, laid.side
        return spot
    end

    function P.Start()
        stopped, started = false, true
        P.Layout()
    end

    function P.Swap() P.Refresh() end
    function P.MemberState() P.Refresh() end
    function P.Colors() P.Refresh() end

    function P.Stop()
        stopped, started, listening = true, false, false
        if events then events:UnregisterAllEvents() end
        if cast then
            ns.Daylight.Release(cast)
            cast = nil
        end
        hide()
    end

    function P.Box() return box end
    P.unit = unit

    -- Whether it is this unit's picture, on a unit that has other ones.
    function P.Rounded() return (unit == "player" or unit == "target") and Portrait.On(unit) end

    -- Its switch changed: the eye art comes back or goes, and the rest mark with it.
    function P.Turn()
        for _, p in ipairs(I.Parts() or {}) do
            if p.Turned then p.Turned() end
        end
        I.Status()
    end
    if o.portraits then
        local rounded = P.Rounded
        function P.Rounded() return Portrait.With(o.portraits(), rounded) == true end
        for _, name in ipairs({ "Refresh", "Layout" }) do
            local fn = P[name]
            P[name] = function() Portrait.With(o.portraits(), fn) end
        end
    end
    return P
end

-- A settings change: the snapshot taken again, every portrait placed and drawn again (its status
-- group with it), and the Party's rows (their room on the portrait's side) and pitch. In a fight
-- it all waits for the fight's end, so placement and drawing change together. Each step runs
-- guarded, so one that raises is reported and the others still run; a portrait whose layout
-- did not finish lays itself out again on its next refresh (P.Refresh).
local function apply()
    local run = ns.Daylight.Run
    applying = true
    local was = { player = Portrait.On("player"), target = Portrait.On("target") }
    run(Portrait.Take)
    for P in pairs(live) do
        if P.Layout then run(P.Layout) end
        if was[P.unit] ~= nil and was[P.unit] ~= Portrait.On(P.unit) then run(P.Turn) end
    end
    if ns.Party and ns.Party.Apply and ns.IsOn("party.enabled") then run(ns.Party.Apply) end
    applying = false
end

-- The Settings page open now draws the new snapshot too, whoever held the change back (Daylight UI's own
-- queue holds one made in a fight). The Portraits page reads the settings themselves.
function Portrait.Apply()
    ns.Daylight.AfterCombat(function()
        apply()
        local W = ns.Workspace
        if W and W.IsOpen() and W.Window().shown ~= "portraits" then W.Refresh() end
    end, "portraits")
end

-- The parts: the Player's description (the base of the Target's and the Party's, built before
-- this file loads) and each drawing description. A description of another unit that copied the
-- player's parts makes an empty part (Portrait.UnitOf).
for _, name in ipairs(Portrait.UNITS) do
    local D = Player.UNITS[name]
    if D then
        local parts = {}
        for _, M in ipairs(D.parts or {}) do
            if M ~= Portrait then parts[#parts + 1] = M end
        end
        parts[#parts + 1] = Portrait
        D.parts = parts
    end
end
