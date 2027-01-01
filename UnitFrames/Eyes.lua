-- The eye panel (Studies 066 to 070, the owner's Color cut): a slanted window of comic art over the
-- body of the Player and the Target, a part of the unit factory (Player.New's D.parts). It is low
-- at rest and opens in a fight, in the unit's color; at rest it can be black ink instead
-- ("eyes.tint"). An interrupt cuts it in two for a moment.
--
-- A unit has one picture. Its round portrait (Portrait.lua), when on, stands in for this art, whose settings stay as they are.
--
-- A player shows their class's eyes, another unit the eyes of its creature type, a world boss its
-- own (Eyes.Key). "eyes.art" can put a class's own figure there instead: Breakout leaps up behind the body in a
-- fight, with the eyes at rest, and Splash page stands at the body's end all the time. A unit with no figure (a
-- creature, a hidden class) keeps its eyes. The client may hide which one it is. A hidden player shows the general face.
-- A hidden creature type's cell of HIDDEN.blp is picked by the client itself. The settings are the unit's own ("eyes." and "rest.look",
-- Player.EYES). The panel takes no mouse input and never moves a protected frame, so it opens in a fight. The aura rows
-- above the frame stand on its top (I.Lift), and in a fight where it opens to (I.Brace).

local _, ns = ...
if not ns.ready then return end

local Player, Style, Render, Media, Geometry = ns.Player, ns.Style, ns.Render, ns.Media, ns.Geometry
local ES, REF = Style.EYES, Player.REF

local Eyes = {}
ns.Eyes = Eyes

local function secret(v) return issecretvalue and issecretvalue(v) == true end

-- The face of each creature type, by the game's id: beast, dragonkin, demon, elemental, giant, undead, humanoid, critter,
-- mechanical, not specified, totem, small pet, gas cloud, wild pet, aberration. tools/enemy_eyes.py builds the HIDDEN
-- sheet from it.
Eyes.TYPES = { "BEAST", "DRAGON", "DEMON", "ELEMENTAL", "GIANT", "UNDEAD", "HUMANOID", "CRITTER",
    "MECHANICAL", "UNKNOWN", "TOTEM", "CRITTER", "ELEMENTAL", "CRITTER", "ABERRATION" }

-- The face of instance I: a key of Style.EYES.art. A creature type the client hides comes second, for HIDDEN's cell.
function Eyes.Key(I)
    if I.IsPlayer() then
        local token = I.ClassToken()
        return type(token) == "string" and not secret(token) and ES.art[token] and token or "HUMANOID"
    end
    if Style.RankOf(I.unit, I.Game) == "boss" then return "BOSS" end
    local _, id = I.Game("UnitCreatureType", I.unit)
    if secret(id) then return "HIDDEN", id end
    return type(id) == "number" and Eyes.TYPES[id] or "UNKNOWN"
end

function Eyes.New(I, o)
    local P = {}
    local panel, figure, impact, events, ticker, zs
    local open, tint, cut = 0, 0, 0          -- 0 to 1 each, as drawn
    local cutLeft, laid = nil, false
    local shows = {}                         -- a piece of the art -> true while it is meant to be seen
    local picture, turning                   -- what the settings had drawn last, and whether that changes now
    local wordAge                            -- seconds the interrupt's word has shown; nil: none

    local function fighting() return I.InFight() == true end

    local function wants()
        local st = I.Store()
        local fight = fighting()
        local mode = st["eyes.tint"]
        return fight and 1 or 0, (mode == "always" or mode == "fight" and fight) and 1 or 0
    end

    -- The seconds the art takes from its resting height to its open one.
    local function pace() return ns.Daylight.MotionOn() and I.Store()["eyes.time"] or 0 end

    -- Whether the settings draw this art, with or without a unit there.
    local function picked()
        local f = I.Frame()
        return laid and f and f.px and f.arch == "v2" and I.Store()["eyes.on"] ~= false and not I.Rounded()
    end

    local function on() return picked() and I.Present() end

    -- Takes the piece of art e off the screen, faded while the picture changes.
    local function away(e)
        shows[e] = false
        if turning then return ns.Passage.Frame(e.frame, false) end
        local leaving = e.frame:IsShown() and not ns.Passage.Shown(e.frame)
        if leaving then return end
        if e == panel then Render.EyePanelAway(e) else Render.FigureAway(e) end
    end

    -- The piece of art e was painted. It fades in when the picture changed to it.
    local function came(e)
        if shows[e] then return end
        shows[e] = true
        if not ns.Passage.Shown(e.frame) then return ns.Passage.Frame(e.frame, true) end
        if turning then ns.Passage.In(e.frame) end
    end

    -- The figure drawn now ("breakout" or "splash") for face key, or nil.
    local function figured(key)
        local art = I.Store()["eyes.art"]
        return ES.figure[art] and Style.M028.classes[key] and I.IsPlayer() and art or nil
    end

    local function paintFigure(key, how, k)
        local st, E, dead = I.Store(), ES.figure[how], select(2, I.State())
        local up = how == "breakout" and open or 1
        if up <= 0 then return away(figure) end
        local grow = E.from and E.from + (1 - E.from) * up or 1
        local h = E.size * st["eyes.figure.scale"] * grow * k
        Render.FigurePaint(figure, Media.FIGURES .. key .. ".tga", h * ES.figure.aspect, h, { mirror = I.Mirrored(),
            x = (E.x + st["eyes.figure.x"] - (1 - up) * (E.slide or 0)) * k,
            y = (how == "splash" and I.Frame().px.H or 0) + ((1 - up) * (E.drop or 0) + (E.sink or 0) - st["eyes.figure.y"]) * k,
            color = st["eyes.figure.color"],
            alpha = st["eyes.figure.alpha"] * math.min(1, up * (E.rush or 1)), dead = dead and ES.figure.dead or nil })
        came(figure)
    end

    -- How far the art reaches over the body's top, px, when it has opened at (0 to 1): from its resting top to its open one.
    local function top(how, k, at)
        local st = I.Store()
        local lines = ES.foot + st["eyes.border.size"] + st["eyes.keyline.size"]
        local low, high = st["eyes.rest"] + lines, st["eyes.open"] + lines
        if how then
            local E = ES.figure[how]
            high = E.size * st["eyes.figure.scale"] - (E.sink or 0) + st["eyes.figure.y"] - (how == "splash" and I.Frame().px.H / k or 0)
            if how == "splash" then low = high end
        end
        return math.max(0, low + (high - low) * at) * k
    end

    -- The word fades in over the body's inner foot as it lands, a little large, holds and fades.
    local function paintWord()
        local st, W = I.Store(), ES.word
        local word, hold = st["eyes.word"], st["eyes.word.time"]
        if not wordAge or word == "none" or not on() then return Render.ImpactAway(impact) end
        local k = I.Frame().px.k / REF
        local size = st["eyes.word.size"] * k
        local w = size * (1 + W.grow * math.max(0, 1 - wordAge / W.land))
        Render.ImpactPaint(impact, word, w, W.x * k + size * (W.in_ - 0.5) + st["eyes.word.x"] * k,
            W.y * k + size / Media.WORDS[word].aspect * (0.5 - W.up) - st["eyes.word.y"] * k,
            st["eyes.word.burst"] and w * W.burst or 0, st["eyes.word.alpha"] * math.max(0, math.min(1, wordAge / W.land, 1 - (wordAge - hold) / W.fade)),
            I.Mirrored())
    end

    local function paint()
        local f, st = I.Frame(), I.Store()
        local g = f.px
        local k = g.k / REF
        local get = function(key) return st["eyes." .. key] end
        local key, cell = Eyes.Key(I)
        local how = figured(key)
        I.Lift(top(how, k, open), turning)
        if how then paintFigure(key, how, k) else away(figure) end
        local h = get("rest") + (get("open") - get("rest")) * open
        if how == "breakout" then h = get("rest") * (1 - math.min(1, open * ES.figure.breakout.away)) end
        if how == "splash" or h < 3 then return away(panel) end
        local pair = get("source") == "class" and I.BodyPair(I.ClassToken())
        local own = pair and pair()
        local class = Style.M028.classes[key] ~= nil
        local color = own and own[1] or get("custom")
        if own and not color.GetRGB then color = Style.EyeColor(color, class) end
        local art = ES.art[key]
        local _, lifeless = I.State()
        Render.EyePanelPaint(panel, { w = g.W, k = k, mirror = I.Mirrored(),
            cut = st["health.cut"] * k, lean = st["health.cut"] * k / g.H, h = h * k,
            file = Media.EyeFile(key), art = art, cell = cell, tint = tint, color = color,
            alpha = get("alpha") * (lifeless and ES.lifeless or 1),
            dots = tint == 1 and open == 1 and get("dots") or 0, deep = own and own[2] or color, light = Style.COMIC.tone.lightClasses[key] == true,
            border = { color = get("border.color"), alpha = get("border.alpha"), size = get("border.size") },
            keyline = { color = get("keyline.color"), alpha = get("keyline.alpha"), size = get("keyline.size") },
            print = get("print.on") and get("print.alpha") > 0 and { color = get("print.color"), alpha = get("print.alpha"), size = get("print.size") } or nil,
            split = cut })
        came(panel)
    end

    -- Z z z over the panel's free top corner while the player rests.
    local function rest()
        local st = I.Store()
        local show = zs and on() and I.Resting() and st["rest.look"] == "zs"
        for _, z in ipairs(zs or {}) do ns.Passage.Frame(z, show == true) end
        if not show then return end
        local f = I.Frame()
        local k = f.px.k / REF
        local dir = I.Mirrored() and -1 or 1
        local how = figured(Eyes.Key(I))
        local h = (how == "splash" and ES.figure.splash.z - ES.rests.y or st["eyes.rest"] + (st["eyes.open"] - st["eyes.rest"]) * open) * k
        local c, alpha, unit = st["rest.color"], st["rest.alpha"], Geometry.Px(f.frame, 1)
        for i, z in ipairs(zs) do
            Render.ComicText(z, (ES.rests.size + (i - 1) * ES.rests.grow) * k, c, alpha * (1 - (i - 1) * ES.rests.fade))
            z:ClearAllPoints()
            z:SetPoint("BOTTOM", f.health, I.Mirrored() and "TOPRIGHT" or "TOPLEFT",
                -dir * (ES.rests.x + (i - 1) * ES.rests.dx) * k * unit,
                (h + (ES.rests.y + (i - 1) * ES.rests.dy) * k) * unit)
        end
    end

    function P.Refresh()
        if not panel then return end
        if not on() then
            away(panel)
            away(figure)
            Render.ImpactAway(impact)
            if I.Present() then I.Lift(0, turning) end
            return rest()
        end
        paint()
        paintWord()
        rest()
    end

    -- Moves open, tint and cut toward where they belong, and stops once they are there.
    local function step(_, dt)
        local st, time = I.Store(), pace()
        local share = time > 0 and dt / time or 1
        local toOpen, toTint = wants()
        local function toward(v, goal) return v < goal and math.min(goal, v + share) or math.max(goal, v - share) end
        open, tint = toward(open, toOpen), toward(tint, toTint)
        if cutLeft then
            cutLeft = cutLeft - dt
            cut = cutLeft > ES.cut.close and math.min(1, cut + dt / ES.cut.open) or math.max(0, cutLeft / ES.cut.close)
            if cutLeft <= 0 then cutLeft, cut = nil, 0 end
        end
        if wordAge then
            wordAge = wordAge + dt
            if wordAge >= st["eyes.word.time"] + ES.word.fade then wordAge = nil end
        end
        if open == toOpen and tint == toTint and not cutLeft and not wordAge then ticker:SetScript("OnUpdate", nil) end
        P.Refresh()
    end

    local function wake()
        if ticker and on() then ticker:SetScript("OnUpdate", step) end
    end

    -- The aura rows go to where the art opens to, with no unit there too: one can come in the fight.
    local function brace()
        local f = I.Frame()
        if not (laid and f and f.px and f.arch == "v2") then return end
        I.Brace(picked() and top(I.Present() and figured(Eyes.Key(I)) or nil, f.px.k / REF, 1) or 0)
    end

    -- Draws the state that belongs now, with no movement: a layout, a setting. Another picture fades in as the last one goes.
    local function settle()
        open, tint = wants()
        cut, cutLeft, wordAge = 0, nil, nil
        if ticker then ticker:SetScript("OnUpdate", nil) end
        local now = picked() and I.Store()["eyes.art"] or "none"
        turning = picture ~= nil and picture ~= now
        picture = now
        P.Refresh()
        turning = false
    end

    -- The unit's round portrait came or went (Portrait.Apply).
    function P.Turned() if panel then settle() end end

    function P.Fighting() wake() end
    function P.Resting() if panel then rest() end end

    -- Cuts the panel in two for a moment. struck: and the word lands.
    function P.Cut(struck)
        if not (panel and on()) then return end
        if I.Store()["eyes.cut"] ~= false then cutLeft = ES.cut.hold end
        if struck and I.Store()["eyes.word"] ~= "none" then wordAge = 0 end
        if cutLeft or wordAge then wake() end
    end

    -- Whether the word belongs to an interrupt by the unit with GUID by: the player's own or their pet's, on another
    -- unit. The client can hide who it was, and a hidden one counts.
    local function struck(by)
        if I.description.player or type(by) == "nil" then return false end
        if secret(by) then return true end
        local own, pet = UnitGUID("player"), UnitGUID("pet")
        return not secret(own) and by == own or not secret(pet) and by == pet
    end

    local function build()
        if panel then return true end
        local f = I.Frame()
        if not (f and f.frame and f.health) then return false end
        panel, figure = Render.EyePanel(f.frame, f.health), Render.Figure(f.frame, f.health)
        impact = Render.Impact(f.text.layer, f.health)
        ticker = CreateFrame("Frame", nil, f.frame)
        -- A preview's page draws it, and may have scaled it since: a repaint of the art alone would not fit the rest.
        if not I.alone then ticker:SetScript("OnShow", function() P.Refresh() end) end
        if I.description.player then
            zs = {}
            for i = 1, 3 do zs[i] = Render.ComicLabel(f.text.layer, "Z") end
        end
        if not (o.fixture or o.sealed) then
            events = CreateFrame("Frame")
            events:SetScript("OnEvent", function(_, e, _, _, _, by)
                if e == "PLAYER_REGEN_DISABLED" then return brace() end
                if e == "UNIT_SPELLCAST_INTERRUPTED" or e == "UNIT_SPELLCAST_CHANNEL_STOP" and type(by) ~= "nil" then P.Cut(struck(by)) end
            end)
        end
        return true
    end

    function P.Layout()
        if not build() then return end
        laid = true
        local f = I.Frame()
        local under, layer, sample = math.max(0, f.health:GetFrameLevel() - ES.under), I.Store()["eyes.layer"], o.fixture ~= nil
        ns.Layers.Set(panel.frame, f.frame, layer, under, "art", sample, function(_, n) Render.EyePanelLevel(panel, n) end)
        ns.Layers.Set(figure.frame, f.frame, layer, under, "art", sample)
        settle()
    end

    function P.Start()
        if not build() then return end
        if events then
            events:RegisterEvent("PLAYER_REGEN_DISABLED")
            events:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", I.unit)
            events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", I.unit)
        end
        P.Layout()
    end

    -- Another unit's panel opens from its resting height. With no unit there the last picture stays while the frame fades out.
    function P.Swap()
        if not (panel and I.Present()) then return end
        settle()
        open = 0
        P.Refresh()
        wake()
    end

    P.MemberState = P.Refresh
    P.Colors = P.Refresh

    function P.Stop()
        laid = false
        if events then events:UnregisterAllEvents() end
        if ticker then ticker:SetScript("OnUpdate", nil) end
        if panel then P.Refresh() end
    end

    function P.Panel() return panel, figure, impact end
    -- open 0 to 1, tint 0 to 1 and cut 0 to 1 as drawn, and the word's age (previews hold a state with it).
    function P.Pose(a, b, c, age)
        open, tint, cut, wordAge = a, b, c or 0, age
        if ticker then ticker:SetScript("OnUpdate", nil) end
        P.Refresh()
    end
    return P
end

-- After every other description, which copies the Player's parts. Boss draws its own static
-- portrait instead (BossPortrait.lua, Study 078): a fixed box beside the bar, not this panel's
-- open-in-a-fight one over its top.
for _, name in ipairs({ "player", "target" }) do
    local D = Player.UNITS[name]
    if D then
        local parts = { unpack(D.parts or {}) }
        parts[#parts + 1] = Eyes
        D.parts = parts
    end
end
