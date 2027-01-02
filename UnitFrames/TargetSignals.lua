-- The Target's threat percent and what your damage over time will do to it (docs/tasks/target-extras.yaml), as Daylight
-- UI's target frame shows them, at the player's Daylight UI settings and on PenUltimate UI's art. The threat stroke round the
-- body is the unit factory's own (Player.lua I.Threat).
--
-- The tag stands off the body's inner end, level with it, where Daylight UI puts it on a frame whose name has a row of its
-- own; past the portrait or the PvP flag when one stands there. "On its own" gives it a mover.
--
-- The shade covers the end of the health your spells will still take, and the skull shows once that is all of it. Daylight
-- UI counts the damage (Daylight.Dots), a plain number; the client compares it with the health, which it may hide.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Layout, Player, Render, Style = ns.Daylight, ns.Geometry, ns.Layout, ns.Player, ns.Render, ns.Style
local LOOK, REF, floor, max = Style.TARGET_SIGNALS, Player.REF, math.floor, math.max

local TS = {}
ns.TargetSignals = TS

-- The tag's own mover, and Daylight UI's, whose spot is its first.
TS.MOVER = "target.threat"
TS.DAYLIGHT_MOVER = "unitframes.targetThreat"
TS.HOME = { x = 0, y = 120 }

-- Daylight UI's settings under "target.", each with what a missing or broken value reads as.
TS.SETTINGS = { threatTag = true, threatTagAt = "frame", threatTagX = 0, threatTagY = 0, threatTagWidth = 36, threatTagHeight = 0,
    threatTagSize = 0, threatTagColor = "threat", threatTagBox = true, threatTagSlant = true, ["media.threatFont"] = "general",
    dotTint = true, dotSkull = true }

local function secret(v) return issecretvalue and issecretvalue(v) end

local read = {}

-- Daylight UI's settings, read once for all that one frame of the game draws.
function TS.Settings()
    local now, db = GetTime(), ns.mod and ns.mod.db
    if read.at == now and read.db == db then return read.c end
    local c = {}
    for key, usual in pairs(TS.SETTINGS) do
        local v = Daylight.Setting("UnitFrames", "target." .. key)
        if secret(v) or type(v) ~= type(usual) then v = usual end
        c[key] = v
    end
    read = { at = now, db = db, c = c }
    return c
end

-- live: the parts the game reaches. drawn: every part but a Settings Preview's, which its page draws.
local live, drawn = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local wanted = false

-- Daylight UI follows your casts while a live frame shows what they do.
local function want()
    local on = false
    for P in pairs(live) do on = on or P.Wants() end
    if on == wanted then return end
    wanted = on
    Daylight.Dots.Want(on)
end

-- The part of instance I. A fixture's damage is its signals' dots, a share of its most health; with kill it takes all
-- the health there is.
function TS.New(I, o)
    local P = {}
    I.signals = P
    local mine = o.mover == true and not I.alone
    local tag, holder, scaled, veil, skull, cfg, st
    local free, told, toldLevel, left, lethal = false, nil, nil, nil, false

    -- Whether the tag, and the shade and skull, wait to be laid out until they show.
    local tagStale, dotsStale = true, true

    function P.Tag() return tag end
    function P.Veil() return veil end
    function P.Skull() return skull end
    function P.Holder() return holder end
    function P.Wants() return cfg ~= nil and (cfg.dotTint or cfg.dotSkull) end

    -- == The tag ==

    local kids = {}
    local guest = { room = function() return 0, 0 end, moved = function() end, kids = function() return kids end }

    local function follow()
        if holder then ns.Passage.Frame(holder, free == true and I.Frame().frame:IsShown()) end
    end

    -- The tag's first spot on its own: Daylight UI's.
    local function firstSpot()
        local x, y = Daylight.Mover.Saved(TS.DAYLIGHT_MOVER)
        return x and { x = x, y = y } or TS.HOME
    end

    local function hold(f)
        if holder then return end
        holder = CreateFrame("Frame", "PenUltimateUITargetThreat", UIParent)
        holder:SetFrameStrata(f.frame:GetFrameStrata())
        holder:SetFrameLevel(f.frame:GetFrameLevel() + 15)
        holder:Hide()
        kids[1] = holder
        local home = firstSpot()
        holder:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
        Layout.Mover(holder, TS.MOVER, "PenUltimate UI target threat", home)
        f.frame:HookScript("OnShow", follow)
        f.frame:HookScript("OnHide", follow)
    end

    -- Px from the body's left end that the PvP flag takes there.
    local function flagged(f)
        if not f.status.shown.pvp then return 0 end
        local k = f.px.k
        return max(0, floor(st.iconSize * k / REF + 0.5) + floor(Style.STATUS.gap * k / REF + 0.5) - floor(st.rightX * k + 0.5))
    end

    -- Whole px a flag hangs out past a portrait of half side R.
    local function overhang(shown, R)
        local SP = Style.STATUS.portrait
        return shown and max(0, floor(R * (SP.hip + SP.size.pvp / 2 - 1) + 0.5)) or 0
    end

    local function place(f, h)
        local function px(n) return Geometry.Px(tag, n) end
        local gap, spot = floor(LOOK.tag.gap * f.px.k / REF + 0.5), I.PortraitSpot()
        local at, tall, out = f.health, f.px.H, flagged(f)
        if spot then
            out = 0
            if spot.side == "left" then at, tall, out = spot.box, spot.size, overhang(f.status.shown.pvp, spot.size / 2) end
        end
        tag:ClearAllPoints()
        tag:SetPoint("TOPRIGHT", at, "TOPLEFT", cfg.threatTagX - px(gap + out), cfg.threatTagY - px(floor((tall - h) / 2)))
    end

    local function makeTag(f)
        tag = CreateFrame("Frame", nil, f.frame)
        tag:EnableMouse(false)
        tag:Hide()
        Render.Housing(tag, { id = I.key .. ":threatTag" })
        local over = CreateFrame("Frame", nil, tag)
        over:SetAllPoints(tag)
        over:EnableMouse(false)
        tag.over, tag.text = over, Render.Text(over, nil, Style.PANEL.text)
    end

    -- Sizes, places and paints the tag. Its number is written by P.Threat.
    local function layTag(f)
        tagStale = false
        free = mine and cfg.threatTagAt == "free"
        if free then
            hold(f)
            holder:SetScale(Layout.MoverScale(TS.MOVER))
        end
        I.SetGuest(free and guest or nil, "threat")
        if holder then
            Layout.Active(TS.MOVER, free and cfg.threatTag)
            scaled = Layout.WatchScale(scaled, TS.MOVER, free, P.Layout)
        end
        local host = free and holder or f.frame
        if tag:GetParent() ~= host then tag:SetParent(host) end

        -- A preview draws a tag on its own by the frame, at its mover's scale.

        tag:SetScale(not mine and cfg.threatTagAt == "free" and o.partScale and o.partScale(TS.MOVER) or 1)
        local k = Layout.PxPerUnit() * Layout.Scale(tag)
        tag:SetFrameLevel(free and holder:GetFrameLevel() + 1 or f.text.layer:GetFrameLevel())
        tag.over:SetFrameLevel(tag:GetFrameLevel() + 3)

        -- 0 high is the name rail's height, and a 0 text fits the tag.

        local high = cfg.threatTagHeight > 0 and cfg.threatTagHeight or st["rail.height"] / REF
        local cut = cfg.threatTagSlant and st["rail.cut"] / REF or 0
        local w, h = max(1, floor((cfg.threatTagWidth + cut) * k + 0.5)), max(1, floor(high * k + 0.5))
        tag:SetSize(Geometry.Px(tag, w), Geometry.Px(tag, h))
        if free then
            holder:SetSize(tag:GetSize())
            tag:ClearAllPoints()
            tag:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        elseif o.stand and cfg.threatTagAt == "free" then
            o.stand(TS.MOVER, tag, firstSpot())
        else
            place(f, h)
        end
        if cfg.threatTagBox then
            Render.HousingPaint(tag.housing, { w = w, h = h, scale = k / REF, cut = cut * REF, side = "left",
                well = { color = st["threatTag.well.color"], alpha = st["threatTag.well.alpha"] },
                border = { color = st["threatTag.border.color"], alpha = st["threatTag.border.alpha"], size = st["threatTag.border.size"] } })
        else
            Render.HousingHide(tag.housing)
        end
        local size = cfg.threatTagSize > 0 and cfg.threatTagSize or max(LOOK.tag.least, high * LOOK.tag.fit)
        local font = cfg["media.threatFont"]
        Render.Font(tag.text, font ~= "general" and font or st["percent.font"], floor(size * k + 0.5),
            { outline = st["percent.outline"], shadow = Player.TextShadow(st, "percent") })
        tag.text:ClearAllPoints()
        tag.text:SetPoint("CENTER", tag, "CENTER", Geometry.Px(tag, floor(cut * k / 2 + 0.5)), 0)
        follow()
    end

    -- The number's ink. level: a plain one, or nil.
    local function ink(level)
        local how, c = cfg.threatTagColor, Style.PANEL.text
        if how == "accent" then
            c = Style.Accent()
        elseif how ~= "white" and level then
            c = level == "warn" and st["aggro.warn"] or st["aggro.color"]
        end
        Render.TextColor(tag.text, c, st["threatTag.alpha"])
    end

    -- Your threat on the unit: its level and the percent of the pull, plain, one the client hides, or nil for no tag.
    function P.Threat(level, pct)
        if not (tag and cfg) then return end
        if not cfg.threatTag or type(pct) == "nil" then
            told = nil
            return ns.Passage.Frame(tag, false)
        end
        if tagStale then layTag(I.Frame()) end
        if secret(pct) then
            told = nil
            tag.text:SetFormattedText("%.0f%%", pct)
            ink(nil)
        else
            local n = floor(pct + 0.5)
            if told == n and toldLevel == level then return end
            told, toldLevel = n, level
            tag.text:SetFormattedText("%d%%", n)
            ink(level)
        end
        ns.Passage.Frame(tag, true)
    end

    -- The number takes its ink again at the next read.
    function P.Repaint() told = nil end

    -- == Damage over time ==

    -- The skull stands on the portrait, or past the body's outer end, past the leader's icon there.
    local function laySkull(f)
        local S, k, spot = LOOK.dots.skull, f.px.k, I.PortraitSpot()
        local z = st["dots.skull.size"]
        if z <= 0 then z = spot and max(S.least, spot.size / k * REF * S.fit) or S.free end
        local px = max(1, floor(z * k / REF + 0.5))
        Render.KillSkullPaint(skull, Geometry.Px(f.frame, px), px, st["dots.skull.color"], st["dots.skull.alpha"])
        skull:ClearAllPoints()
        local level = f.text.layer:GetFrameLevel() + 2
        if spot then
            level = max(level, spot.box:GetFrameLevel() + 3)
            local inner = Geometry.Px(f.frame, floor((spot.size - px) / 2))
            skull:SetPoint("TOPLEFT", spot.box, "TOPLEFT", inner, -inner)
        else
            local out = floor(S.gap * k / REF + 0.5)
            if f.status.shown.leader then out = out + max(0, floor((st.iconSize + Style.STATUS.gap) * k / REF + 0.5) + floor(st.leftX * k + 0.5)) end
            skull:SetPoint("TOPLEFT", f.health, "TOPRIGHT", Geometry.Px(f.frame, out), -Geometry.Px(f.frame, floor((f.px.H - px) / 2)))
        end
        skull:SetFrameLevel(level)
        skull.bar:SetFrameLevel(level + 1)
    end

    local function layDots(f)
        dotsStale = false
        local m = f.health.material
        if f.arch == "v2" and m and not veil.clipped then
            Render.MaterialClip(m, veil.bar, { veil.shade, veil.edge }, true)
            veil.clipped = true
        end
        local E = floor(st["dots.edge.size"] * f.px.k / REF + 0.5)
        Render.DotVeilLay(veil, f.health:GetStatusBarTexture(), Geometry.Px(f.frame, f.px.W), Geometry.Px(f.frame, E), I.FillRight(),
            f.arch == "v2" and m and m.print and m.print.on.end_ and m or nil)
        Render.Paint(veil.shade, st["dots.color"], st["dots.alpha"])
        Render.Paint(veil.edge, st["dots.edge.color"], st["dots.edge.alpha"])
        local level = f.predict.heals:GetFrameLevel()
        veil:SetFrameLevel(level)
        veil.bar:SetFrameLevel(level)
        laySkull(f)
    end

    -- The unit's health changed: the client compares it with the damage left. The shade glides to its new amount, but not to another
    -- unit's (swapped) nor from what it was before it went.
    function P.Health(swapped)
        if not veil then return end
        if not left or select(2, I.State()) then
            ns.Passage.Frame(veil, false)
            return ns.Passage.Frame(skull, false)
        end
        if dotsStale then layDots(I.Frame()) end
        local now, most = I.Amounts()

        -- A sample's health can stand at 0 with no death.

        if not secret(now) and now <= 0 then now = most end
        veil.bar:SetMinMaxValues(0, most)
        veil.bar:SetValue(left, not swapped and veil:IsShown() and Render.SegmentGlide() or nil)
        ns.Passage.Frame(veil, cfg.dotTint == true)
        skull.bar:SetMinMaxValues(0, now)
        skull.bar:SetValue(left)
        if lethal then skull.bar:SetValue(now) end
        ns.Passage.Frame(skull, cfg.dotSkull == true)
    end

    local function damage()
        if not P.Wants() then return nil end
        if not o.fixture then return Daylight.Dots.Left(I.unit) end
        local s = o.fixture.signals
        if type(s) == "function" then s = s() end
        if not (s and s.dots) then return nil end
        lethal = s.kill == true
        local _, most = I.Amounts()
        return floor(most * s.dots + 0.5)
    end

    -- Your damage over time on the unit changed.
    function P.Dots(swapped)
        left = damage()
        P.Health(swapped)
    end

    -- == Draws ==

    function P.Layout()
        local f = I.Frame()
        if not (f and f.px and f.health) then return end
        st, cfg = I.Settings(), TS.Settings()
        drawn[P] = not I.alone or nil
        if not tag then
            makeTag(f)
            veil, skull = Render.DotVeil(f.health), Render.KillSkull(f.frame)
        end
        tagStale, dotsStale, told = true, true, nil

        -- A tag on its own, or coming back from there, has its mover to tell.

        if tag:IsShown() or holder or mine and cfg.threatTagAt == "free" then layTag(f) end
        P.Dots()
        want()
    end

    -- A setting of either's changed.
    function P.Changed()
        if not cfg then return end
        P.Layout()
        I.Threat()
    end

    -- The portrait or an icon beside the frame came or went.
    function P.Moved()
        local f = I.Frame()
        if not (tag and cfg and f and f.px) then return end
        if not tag:IsShown() then
            tagStale = true
        elseif not free then
            place(f, floor(tag:GetHeight() / Geometry.Px(tag, 1) + 0.5))
        end
        if skull:IsShown() then laySkull(f) else dotsStale = true end
    end

    function P.Start()
        if o.events == false then return end
        live[P] = true
        want()
    end

    function P.Swap() P.Dots(true) end

    function P.Told(key)
        if Daylight.Dots.Is(I.unit, key) then P.Dots() end
    end

    function P.ResetPosition()
        if holder or mine and not I.Frame() then Daylight.Mover.ResetPosition(Layout.MoverKey(TS.MOVER)) end
    end

    function P.Stop()
        live[P], drawn[P] = nil, nil
        want()
        if holder then
            holder:Hide()
            Layout.Active(TS.MOVER, false)
            scaled = Layout.WatchScale(scaled, TS.MOVER, false)
        end
    end
    return P
end

Daylight.Dots.Watch(function(key)
    for P in pairs(live) do Daylight.Run(P.Told, key) end
end)

ns.me.On("SettingChanged", function(scope, path)
    if secret(scope) or secret(path) or scope ~= "UnitFrames" or type(path) ~= "string" then return end
    if path ~= "colors.dotTint" and TS.SETTINGS[path:match("^target%.(.+)$") or ""] == nil then return end
    read = {}
    for P in pairs(drawn) do Daylight.Run(P.Changed) end
end)

do
    local D = Player.UNITS.target
    local parts = { unpack(D.parts or {}) }
    parts[#parts + 1] = TS
    D.parts = parts
end
