-- The experience bar's pages in PenUltimate UI Settings, by player intent (settings contract 7.11):
-- General, Layout, Content, Appearance, Gains, Visibility, Reputation. Every control before Reputation is
-- the bar's own (xp contract 7), but for two of Daylight UI's rows that rule PenUltimate UI's bar too: the gain
-- effects' switch and the tooltip's side. Its own: size, scale, lanes, the right tag, the font, the look, the
-- fill's construction, each Study 036 B layer's switch, color, opacity and size (border, bloom,
-- shadow, ticks), and the replacements for Daylight UI's XP rows the stand-in makes unwritable,
-- with Daylight UI's labels (ledger 1.9ap, 1.9aq item 1): text size, colors, the finished-quest
-- switch and the fade. The background is PenUltimate UI's extension (1.9aq item 3). Reputation
-- presents Daylight UI's own reputation bar rows, which take public writes while PenUltimate UI
-- stands in (1.9aq (d)). The Settings Preview is the production bar on the contract's fixture.
--
-- The page reads the bar's settings through XPBar.Shown, which never creates the store: the first
-- edit does, on or off (D15 Q4), and that runs the first size adoption.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, XPBar, Construct, Layout, Media, Daylight, Geometry =
    ns.Workspace, ns.Controls, ns.XPBar, ns.Construct, ns.Layout, ns.Media, ns.Daylight, ns.Geometry

local WX = {}
ns.WorkspaceXP = WX

-- The Settings Preview's values (xp contract 9): shown values and the read, no gameplay calls.
WX.FIXTURE = { e = 6700, r = 6000, q = 1500, max = 10000, level = 46 }

local st = XPBar.Shown
local function missing() return Workspace.CannotStore(XPBar.KEY) end
local function changed() Workspace.Refresh() end

local SET, FADE = XPBar.SETTINGS, XPBar.FADE

local B = Workspace.Binder({ store = st, edit = XPBar.Edit, raw = function() return Layout.Peek(XPBar.KEY) end, missing = missing, changed = changed,
    set = function(key, v) return XPBar.Set(key, v) end, redraw = XPBar.Redraw, defaults = XPBar.DEFAULTS, link = XPBar.KEY })
local slider, dropdown, action, check, fadeSlider, fadeCheck, rows =
    B.slider, B.dropdown, B.action, B.check, B.fadeSlider, B.fadeCheck, B.rows

-- One of Daylight UI's reputation bar rows, with its own label and conditions.
local function daylight(path) return Workspace.Consumed("InfoPanel", path) end

local LANES = function() return { { "full", "Full height" }, { "overlap", "Together" }, { "split", "Separate" } } end
local RIGHT = function() return { { "banked", "Finished quests" }, { "rested", "Rested XP" }, { "none", "None" } } end
local FONTS = function() return Media.FontChoices("numbers") end
local COLORS = function()
    return { { "blue", "Blue" }, { "ivory", "Warm gold" }, { "accent", "Accent color" }, { "class", "Class color" },
        { "custom", "One color" } }
end
local LOOKS = function() return { { "comic", "Comic" }, { "current", "Flowing" }, { "classic", "Shaded" } } end
local BORDERS = function() return { { "class", "Class" }, { "graphite", "Graphite" }, { "custom", "Custom" } } end
local BLOOMS = function() return { { "fill", "Fill color" }, { "custom", "Custom" } } end
-- Daylight UI's wording for Visible (Fade.MODES), for the modes the bar's fade takes.
local FADES = function()
    return { { "never", "Always" }, { "ooc", "Fade out of combat" }, { "combat", "Fade in combat" },
        { "always", "Fade until mouseover" } }
end

-- A color of the bar's own, stored as the meter page's swatches store theirs, resting unless
-- needs(st()) holds.
local function swatch(label, key, needs)
    return function(parent)
        return Controls.Swatch(parent, { label = label,
            get = function() return st()[key] end,
            set = function(v)
                if missing() then return end
                B.write(key, { v[1], v[2], v[3] })
                changed()
            end,
            keep = B.keep(key), hold = B.hold(key), source = B.source(key),
            disabled = function() return missing() or (needs ~= nil and not needs(st())) end, reset = B.reset(key) })
    end
end

-- A control shown only while on(st()) holds: what it sets is drawn then.
local function when(on, build) return Workspace.ShownWhen(function() return on(st()) end, build) end

-- One of what the comic look does not draw.
local function former(build) return when(function(S) return S.look ~= "comic" end, build) end

-- The rows of a part, shown while the part's switch key is on.
local function of(key, ...)
    local out = {}
    for i, build in ipairs({ ... }) do out[i] = when(function(S) return S[key] ~= false end, build) end
    return unpack(out)
end

local function moverKey() return Layout.MoverKey(XPBar.KEY) end

-- The module's switch, in the header. Daylight UI's own switch for the experience bar goes with
-- PenUltimate UI's, from this click alone (Daylight.SyncNativeSwitch; see WorkspaceSecondary.lua's
-- WS.Switch for the full reasoning).
local function switch(parent)
    return Controls.Check(parent, { label = "PenUltimate UI experience bar",
        get = function() return ns.IsOn("xp.enabled") end,
        set = function(v)
            v = v == true
            if v then Daylight.SyncNativeSwitch("xpbar", true) end
            Daylight.SetOwn("xp.enabled", v)
            if not v then Daylight.SyncNativeSwitch("xpbar", false) end
            changed()
        end,
        reset = Workspace.DaylightReset("PenUltimateUI", "xp.enabled") })
end

local layout = rows({
    "Size and scale",
    {
        slider("Width", "w", SET.w.lo, SET.w.hi),
        slider("Height", "h", SET.h.lo, SET.h.hi),
        function(parent)
            return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5, disabled = missing,
                get = function() return Daylight.Mover.PieceScale(moverKey()) * 100 end,
                set = function(v) Daylight.Mover.SetPieceScale(moverKey(), v / 100); changed() end,
                keep = Workspace.ScaleKeep(moverKey, changed),
                reset = { isDefault = function() return math.abs(Daylight.Mover.PieceScale(moverKey()) - 1) < 1e-6 end,
                    run = function() XPBar.ResetPart("scale"); changed() end } })
        end,
    },
    "Lanes",
    { former(dropdown("Lanes", "lanes", LANES)) },
    "Reset",
    {
        action("Reset position", function() XPBar.ResetPart("position") end),
        action("Reset size", function() XPBar.ResetPart("size") end),
        action("Reset scale", function() XPBar.ResetPart("scale") end),
    },
})

local content = rows({
    "Text",
    { dropdown("Right text", "tagRight", RIGHT) },
    "Bar",
    { check("Show XP from finished quests", "banked") },
    "Tooltip",
    { daylight("xp.tipSide"), function(parent) return WX.Player(parent, "Show the tooltip", "tip") end },
})

-- The glide rests while Daylight UI's motion is off. Its step is typed in: the registry gives none.
local glideGet, glideSet = B.bind("glide")
local function glide(parent)
    return Controls.Slider(parent, { label = "Glide (ms)", min = SET.glide.lo, max = SET.glide.hi, step = 50,
        get = glideGet, set = glideSet, keep = B.keep("glide"), reset = B.reset("glide"),
        disabled = function() return missing() or not Daylight.MotionOn() end })
end

-- One color's swatch rests unless One color is picked; the finished-quest color rests while
-- finished quests are not shown, as in Daylight UI.
local function custom(S) return S.color == "custom" end
local function bankedOn(S) return S.banked ~= false end
local function borderCustom(S) return S.borderColor == "custom" end
local function bloomCustom(S) return S.bloomColor == "custom" end

-- A slider that rests unless needs(st()) holds (Fill strength reaches only Material C).
local function sliderIf(label, key, lo, hi, step, needs, scale)
    local get, set = B.bind(key, scale)
    return function(parent)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step, unit = scale == 100 and "%" or nil, get = get, set = set,
            keep = B.keep(key), reset = B.reset(key), disabled = function() return missing() or not needs(st()) end })
    end
end
local function classic(S) return S.look == "classic" end
local function comic(S) return S.look == "comic" end

-- An opacity slider in percent for a 0..1 key.
local function opacity(label, key) return slider(label, key, SET[key].lo * 100, SET[key].hi * 100, 5, 100) end

-- One text's color, as the Player's page words it.
local INKS = function()
    return { { "custom", "Solid color" }, { "class", "Gradient" }, { "classdark", comic(st()) and "Comic look" or "Class (dark)" } }
end
local INK_TIP = "Class (dark): a dark shade of the color of the bar's fill under the text, set by Darkness, and light where "
    .. "the bar is empty. Until you set Darkness, a fill it would not read on gets a darker shade, or a light text. "
    .. "Solid: one color. Gradient: from its start to its end along the text, following the experience fill until you pick them."
local COMIC_TIP = "Comic look: the color this look gives the text. Solid: one color. Gradient: from its start to its end along the text, "
    .. "following the experience fill until you pick them."
local function inkRows(name, label)
    local function is(source) return function(S) return S[name .. ".source"] == source end end
    local dark = SET[name .. ".dark"]
    local function source(parent)
        local c = dropdown(label .. " text color", name .. ".source", INKS)(parent)
        c.o.desc = function() return comic(st()) and COMIC_TIP or INK_TIP end
        return c
    end
    return { source, swatch(label .. " solid color", name .. ".custom", is("custom")),
            former(sliderIf(label .. " darkness", name .. ".dark", dark.lo * 100, dark.hi * 100, 1, is("classdark"), 100)) },
        { swatch(label .. " gradient start", name .. ".from", is("class")), swatch(label .. " gradient end", name .. ".to", is("class")),
            opacity(label .. " text opacity", name .. ".alpha") }
end
local levelInk, levelFade = inkRows("level", "Level")
local percentInk, percentFade = inkRows("percent", "Percent")
local tagInk, tagFade = inkRows("tag", "Right")

local appearance = rows({
    "Look",
    { dropdown("Look", "look", LOOKS), dropdown("Bar texture", "barTexture", Media.BarChoices) },
    "Fonts",
    { dropdown("Font", "font", FONTS), slider("Experience text size", "tagSize", SET.tagSize.lo, SET.tagSize.hi, 1) },
    "Comic look",
    { sliderIf("Lean %", "lean", 0, 100, 1, comic, 100), sliderIf("Dot size", "dotSize", SET.dotSize.lo, SET.dotSize.hi, 0.5, comic),
        sliderIf("Dot opacity", "dotAlpha", 0, 100, 5, comic, 100) },
    { swatch("Outer line color", "rimColor", comic), sliderIf("Outer line opacity", "rimAlpha", 0, 100, 5, comic, 100),
        sliderIf("Outer line size", "rimSize", SET.rimSize.lo, SET.rimSize.hi, 0.25, comic) },
    "Text colors",
    levelInk, levelFade, percentInk, percentFade, tagInk, tagFade,
    "Colors",
    { dropdown("Experience bar color", "color", COLORS), swatch("Custom experience color", "customColor", custom) },
    { swatch("Rested XP color", "restedColor"), swatch("Finished quests color", "bankedColor", bankedOn) },
    "Background",
    { swatch("Background color", "trackColor"), opacity("Background opacity", "trackAlpha") },
    "Border",
    { check("Border", "border"), of("border", dropdown("Border color", "borderColor", BORDERS),
        swatch("Custom border color", "borderCustom", borderCustom)) },
    { of("border", opacity("Border opacity", "borderAlpha"), slider("Border size", "borderSize", SET.borderSize.lo, SET.borderSize.hi, 0.25)) },
    "Bloom",
    { former(check("Bloom", "bloom")), of("bloom", former(dropdown("Bloom color", "bloomColor", BLOOMS)), former(swatch("Custom bloom color", "bloomCustom", bloomCustom))) },
    { of("bloom", former(opacity("Bloom opacity", "bloomAlpha")), former(slider("Bloom softness", "bloomBlur", SET.bloomBlur.lo, SET.bloomBlur.hi, 0.5)),
        former(slider("Bloom spread", "bloomSpread", SET.bloomSpread.lo, SET.bloomSpread.hi, 0.5))) },
    "Shadow",
    { check("Shadow", "shadow"), of("shadow", swatch("Shadow color", "shadowColor"), opacity("Shadow opacity", "shadowAlpha")) },
    { of("shadow", former(slider("Shadow softness", "shadowBlur", SET.shadowBlur.lo, SET.shadowBlur.hi, 0.5)),
        slider("Shadow offset", "shadowY", SET.shadowY.lo, SET.shadowY.hi, 0.5)) },
    "Ticks",
    { check("Ticks", "ticks"), of("ticks", swatch("Tick color", "tickColor"), opacity("Tick opacity", "tickAlpha")) },
    { of("ticks", slider("Tick size", "tickSize", SET.tickSize.lo, SET.tickSize.hi, 0.25)) },
    "Accents",
    { former(check("Fill edge", "edge")), sliderIf("Fill strength", "intensity", SET.intensity.lo, SET.intensity.hi, 5, classic) },
})

-- What a gain draws. Daylight UI's switch rules the number, the flash and the light; the turn to a
-- faction has none there either.
local LIGHTS = function() return { { "fill", "Fill color" }, { "class", "Class color" }, { "custom", "Custom" } } end
local STANDINGS = function() return { { "standing", "Standing color" }, { "custom", "Custom" } } end
local function own(key) return function(S) return S[key] == "custom" end end
local function share(label, key) return slider(label, key, SET[key].lo * 100, SET[key].hi * 100, 5, 100) end

local gains = rows({
    "Effects",
    { daylight("xpGain") },
    "Play in the preview",
    {
        function(parent) return WX.Player(parent, "Play a gain", "gain") end,
        function(parent) return WX.Player(parent, "Play a level up", "level") end,
        function(parent) return WX.Player(parent, "Play a reputation gain", "rep") end,
    },
    "Gain number",
    { dropdown("Gain number color", "gainColor", LIGHTS), swatch("Custom gain number color", "gainCustom", own("gainColor")) },
    { opacity("Gain number opacity", "gainAlpha"), slider("Gain number size", "gainSize", SET.gainSize.lo, SET.gainSize.hi, 1) },
    "Flash on the gained part",
    { dropdown("Flash color", "flashColor", LIGHTS), swatch("Custom flash color", "flashCustom", own("flashColor")) },
    { opacity("Flash opacity", "flashAlpha"), share("Flash height %", "flashSize") },
    "Light on a level up or reputation gain",
    { dropdown("Light color", "sweepColor", LIGHTS), swatch("Custom light color", "sweepCustom", own("sweepColor")) },
    { opacity("Light opacity", "sweepAlpha"), share("Light width %", "sweepSize") },
    "Reputation on the bar",
    { dropdown("Reputation color", "repColor", STANDINGS), swatch("Custom reputation color", "repCustom", own("repColor")) },
})

-- The bar's own fade, built as the threat page's, with Daylight UI's labels and ranges for
-- xp.fade.* (XPBar.FADE), a reset mark on Visible too, and Opacity live in every mode.
local visibility = rows({
    "Motion",
    { glide },
    "Fade",
    {
        function(parent)
            local get, set = B.fadeBind("mode")
            return Controls.Dropdown(parent, { label = "Visible", choices = FADES, get = get, set = set, disabled = missing,
                reset = B.fadeReset("mode") })
        end,
        -- Opacity applies in every mode, as on Daylight UI's own row, so it rests only without
        -- a store.

        function(parent)
            local get, set = B.fadeBind("opacity", 100)
            return Controls.Slider(parent, { label = "Opacity", min = FADE.opacity.lo * 100, max = FADE.opacity.hi * 100,
                step = 5, unit = "%", get = get, set = set, keep = B.fadeKeep("opacity"), reset = B.fadeReset("opacity"),
                disabled = missing })
        end,
        fadeSlider("Faded opacity", "alpha", FADE.alpha.lo * 100, FADE.alpha.hi * 100, 5, 100),
    },
    { fadeCheck("Show on mouseover", "mouseover"), fadeCheck("Show with a target", "target"),
      fadeCheck("Only enemies", "targetEnemy", "target") },
    { fadeSlider("Delay", "delay", FADE.delay.lo, FADE.delay.hi, 0.5) },
})

-- Daylight UI's reputation bar, in its order and sections (DaylightUI_InfoPanel/Options.lua).
local reputation = rows({
    "Reputation bar",
    { daylight("rep.enabled"), daylight("rep.orientation"), daylight("rep.width") },
    { daylight("rep.height"), daylight("rep.showName"), daylight("rep.showText") },
    { daylight("rep.showPercent"), daylight("rep.textSize"), daylight("rep.gradient") },
    { daylight("rep.tipSide"), Workspace.Consumed("InfoPanel", "media.xp", { label = "Bar texture", kind = "dropdown", bars = true }) },
    "Border and shadow",
    { daylight("rep.shell.own"), daylight("rep.shell.borderPx"), daylight("rep.shell.cornerPx") },
    { daylight("rep.shell.borderAlpha"), daylight("rep.shell.borderColor"), daylight("rep.shell.borderCustom") },
    { daylight("rep.shell.shadowPx"), daylight("rep.shell.shadowColor"), daylight("rep.shell.shadowCustom") },
    { daylight("rep.shell.glowPart"), daylight("rep.shell.glowColor"), daylight("rep.shell.glowCustom") },
    { daylight("rep.shell.glowCustom2"), daylight("rep.shell.glowPx"), daylight("rep.shell.glowAlpha") },
})

-- == Settings Preview ==

-- The production bar's draw list and tags (XPBar.DrawList, XPBar.Tags) on the fixture, at the
-- bar's stored width and height, shown smaller when it would not fit the world (D15). The tags
-- sit as XPBar places them. file is another bar texture than the bar's own. Each preview's world
-- (frame) has its own; specimen is the one drawn last.
local specimens, specimen = {}, nil

function WX.NewSample(parent)
    local p = XPBar.NewFace(CreateFrame("Frame", nil, parent))
    p.sample = true
    p.fx = ns.XPFeedback.New(p, { store = function() return p.S end, colors = function() return p.colors end,
        motion = function() return p.play and p.play.motion end, up = true })
    return p
end

-- Gives sample p the size of a bar with settings S at local scale s. Returns it in px.
function WX.SizeSample(p, S, s)
    local f = p.frame
    p.w, p.h = math.max(1, Layout.Px(S.w, s)), math.max(1, Layout.Px(S.h, s))
    f:SetSize(Geometry.Px(f, p.w), Geometry.Px(f, p.h))
    return p.w, p.h
end

-- The fixture as the bar's read, with a play's changes over it. Finished quests off reads as unknown, as on the bar.
local function reading(S, over)
    local X = WX.FIXTURE
    local d = { value = X.e, max = X.max, rested = X.r, banked = X.q, quests = 2, known = S.banked ~= false, level = X.level }
    for k, v in pairs(over or {}) do d[k] = v end
    if not d.known then d.banked = 0 end
    d.label = string.format("Level %d", d.level)
    return d
end

-- Draws sample p where it stands, as a bar with settings S would look.
function WX.DrawSample(p, S, s, file)
    local d = p.play and p.play.read or reading(S)
    p.S, p.file, p.colors = S, file, XPBar.Colors(d, S)
    XPBar.LayFace(p, S, s)
    XPBar.DrawFace(p, p.play and p.play.motion.shown or XPBar.Snapshot(d), d, S, p.colors, XPBar.Palette(p.colors, S), file)
    p.fx:Restyle()
    p.frame:Show()
    if p.poses and not p.play then
        local play = WX.PLAYS.gain
        p.fx:Pose(d.value / d.max, play.value / d.max, play.value - d.value)
    end
end

local function drawSpecimen(frame, w, h, s, file, poses)
    local S = st()
    specimen = specimens[frame] or WX.NewSample(frame)
    specimens[frame], specimen.poses = specimen, poses
    ns.WorkspacePreview.Place(specimen.frame, frame, WX.SizeSample(specimen, S, s))
    WX.DrawSample(specimen, S, s, file)
end
WX.DrawSpecimen = drawSpecimen
function WX.Specimen() return specimen end
-- The open page's: a preview made ahead of its page may be the one drawn last.
function WX.InFront() return specimens[Workspace.Window().world.frame] end

-- == Playing a gain in the preview ==
--
-- A play hands the specimen the read a gain leaves, through the bar's own motion and effects, and puts the
-- fixture back after REST s. It reads no game value and saves nothing.

WX.REST = 4
WX.PLAYS = { gain = { value = 7400, rested = 5300 }, level = { value = 900, rested = 0, max = 11000, level = 47 } }
WX.REP = { value = 4300, max = 6000, rested = 0, banked = 0, known = false, rep = true, color = ns.Style.XP_COLORS.friendly, reaction = 5 }

local function repRead()
    local d = { label = Daylight.Text("Stormwind") }
    for k, v in pairs(WX.REP) do d[k] = v end
    return d
end

local function redrawSample(p) WX.DrawSample(p, p.S, p.scale, p.file) end

local function endPlay(p, play)
    if p.play ~= play then return end
    p.play = nil
    p.frame:SetScript("OnUpdate", nil)
    redrawSample(p)
end

function WX.Play(kind)
    local p = WX.InFront()
    if not p then return end
    local S = st()
    if kind == "rep" then
        p.fx:Still()
        p.fx:Show(repRead())
        return C_Timer.After(WX.REST + 1, function() if not p.play then redrawSample(p) end end)
    end
    if kind == "tip" then
        local d = reading(S)
        Daylight.XPTip.Show(p.frame, ns.XPFeedback.TipLines(d, repRead(), p.colors))
        return C_Timer.After(WX.REST, function() Daylight.XPTip.Hide(p.frame) end)
    end
    local was, d = reading(S), reading(S, WX.PLAYS[kind])
    p.fx:Still()
    local m = Construct.XPMotion(XPBar.Snapshot(was), S.glide, Daylight.MotionOn())
    local play = { motion = m, read = d }
    p.play = play
    local running = m:Apply(XPBar.Snapshot(d), GetTime() * 1000)
    p.fx:Gained(was, d)
    redrawSample(p)
    if running then
        p.frame:SetScript("OnUpdate", function(f)
            if not m:Frame(GetTime() * 1000) then f:SetScript("OnUpdate", nil) end
            redrawSample(p)
        end)
    end
    C_Timer.After(S.glide / 1000 + WX.REST, function() endPlay(p, play) end)
end

-- A button that plays kind.
function WX.Player(parent, label, kind)
    return Controls.Action(parent, { label = label, alignBelowLabel = true, run = function() WX.Play(kind) end })
end

-- The Gains page's bar shows what a gain draws, standing still.
local function drawGains(frame, w, h, s) drawSpecimen(frame, w, h, s, nil, true) end

-- The Reputation page's bar has Daylight UI's own size and the experience bar's look (RepBar.lua).
local function drawReputation(frame, w, h, s)
    local S, k, d = st(), Layout.PxPerUnit(), repRead()
    local function units(key, fallback)
        local v = Daylight.Setting("InfoPanel", "rep." .. key)
        return math.floor((type(v) == "number" and v or fallback) * k + 0.5)
    end
    d.level = 1
    local sized = setmetatable({ w = units("width", S.w), h = units("height", S.h) }, { __index = S })
    specimen = specimens[frame] or WX.NewSample(frame)
    specimens[frame], specimen.poses = specimen, nil
    specimen.play = { read = d, motion = { shown = XPBar.Snapshot(d) } }
    ns.WorkspacePreview.Place(specimen.frame, frame, WX.SizeSample(specimen, sized, s))
    WX.DrawSample(specimen, sized, s)
    specimen.play = nil
end

local Theirs, BAR = ns.WorkspaceTheirs, "InfoPanel.xp"

-- The card has the experience bar's animation and the reputation bar's, one at a time. With PenUltimate UI's experience bar drawn
-- the reputation bar's is all there is to set.
local function animated(row)
    if not Daylight.Holds("xpbar") then return true end
    for _, other in ipairs(row.rows) do
        if other.item.label == "Settings for" and other.item.get() ~= "rep" then other.item.set("rep") end
    end
    return row.item.label ~= "Settings for"
end

-- What a click on the preview's bar and its texts opens (WorkspaceReveal.lua). bar, texts: { section, card }.
local function parts(bar, texts)
    local part = ns.WorkspaceReveal.Part
    return { note = "native", parts = {
        part("xp", bar[1], bar[2], function(add)
            local p = WX.InFront()
            add(p and p.frame)
        end),
        part("xp", texts[1], texts[2], function(add)
            local p = WX.InFront()
            for _, key in ipairs({ "left", "center", "right" }) do add(p and p[key]) end
        end),
    } }
end

local TEXTS, REP = { "content", "Text" }, { "reputation", "Reputation bar" }

Workspace.AddModule({
    id = "xp", label = "Experience bar", subtitle = "PenUltimate UI's bar in place of Daylight UI's experience bar",
    enabled = "xp.enabled", switch = switch, preview = parts({ "appearance", "Colors" }, TEXTS),
    tabs = {
        { id = "layout", label = "Layout", rows = Theirs.Rows(layout, { { BAR, "Experience bar size" } }), specimen = drawSpecimen },
        { id = "content", label = "Content", rows = Theirs.Rows(content, { { BAR, "Experience bar" } }), specimen = drawSpecimen },
        { id = "appearance", label = "Appearance", rows = Theirs.Rows(appearance, { { BAR, "Experience bar look", "Experience bar border and shadow" }, { BAR, "Bar animation", shown = animated } }), specimen = drawSpecimen, actions = B.actions() },
        { id = "gains", label = "Gains", rows = Theirs.Rows(gains, { { BAR, "XP orbs" } }), specimen = drawGains, preview = parts({ "gains", "Flash on the gained part" }, TEXTS) },
        { id = "visibility", label = "Visibility", rows = Theirs.Rows(visibility, { { BAR, "Experience bar fade", Theirs.REST } }), specimen = drawSpecimen },
        { id = "reputation", label = "Reputation", rows = Theirs.Rows(reputation, { { BAR, "Reputation bar", "Reputation bar border and shadow" } }), specimen = drawReputation, preview = parts(REP, REP) },
    },
})
