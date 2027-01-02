-- The secondary frames' page rows (Study 042-A; docs/tasks/p2-secondary.yaml): the target of
-- target's, the focus's and the pet's pages build from these, one builder per thing drawn. Every
-- control is the instance's own setting through its Set, with its reset mark. Opening a page
-- writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Layout, Daylight = ns.Workspace, ns.Controls, ns.Layout, ns.Daylight
local Player = ns.Player
local REF = Player.REF

local WS = {}
ns.WorkspaceSecondary = WS

-- The switch each part of a unit frame waits for, by the start of its keys.
local NEEDS = { { "^percent", "showPercent" }, { "^name%.", "showName" }, { "^powerText%.", "showPowerText" }, { "^powerText%.", "showPower" }, { "^showPowerText$", "showPower" }, { "^power%.", "showPower" },
    { "^powerHeight$", "showPower" }, { "^gap$", "showPower" }, { "^rail%..+%.", "rail.on" }, { "^aggro%.", "showThreat" }, { "^caption%.", "caption.show" } }

-- Whether setting key of instance inst changes anything as its settings stand (Workspace.Draws). The name inside the body
-- makes way for the name rail.
function WS.Draws(inst, key)
    local s, specs = (inst.Settings()), Player.Tables(inst.description).settings
    if (key == "showName" or key:find("^name%.")) and s["rail.on"] == true then return false end
    if key:find("^power%.ghost%.") and not Player.GhostOn(true) then return false end
    for _, n in ipairs(NEEDS) do
        if key ~= n[2] and key:find(n[1]) and s[n[2]] ~= true then return false end
    end
    return Workspace.Draws(specs, s, key)
end

-- The page's binder on instance inst, and its helpers: st(), missing() (the settings cannot be
-- stored: controls rest in place; a frame that is off still takes them, D15 Q4), changed(),
-- tables().
function WS.Binder(inst)
    local P = {}
    function P.st() return (inst.Settings()) end
    function P.missing() return Workspace.CannotStore(inst.key) end
    function P.changed() Workspace.Refresh() end
    function P.tables() return Player.Tables(inst.description) end
    P.B = Workspace.Binder({ store = P.st, edit = function() return (inst.Store()) end, raw = inst.Saved, missing = P.missing,
        changed = P.changed, defaults = P.tables().defaults,
        set = function(key, v) return inst.Set(key, v) end, redraw = inst.Redraw, link = inst.key })
    P.inst = inst

    -- make's control, shown only while key changes something.
    function P.when(key, make) return Workspace.ShownWhen(function() return WS.Draws(inst, key) end, make) end
    for _, kind in ipairs({ "slider", "check", "dropdown" }) do
        local build = P.B[kind]
        P.B[kind] = function(label, key, ...) return P.when(key, build(label, key, ...)) end
    end

    -- A size in units shown in reference px; an opacity in %.
    function P.px(label, key, lo, hi, step) return P.B.slider(label, key, lo, hi, step or 1, REF) end
    function P.ref(label, key, lo, hi, step) return P.B.slider(label, key, lo, hi, step or 1) end
    function P.opacity(label, key) return P.B.slider(label, key, 0, 100, 1, 100) end

    function P.swatch(label, key)
        local get, set = P.B.bind(key)
        return P.when(key, function(parent)
            return Controls.Swatch(parent, { label = label, get = get, set = function(v) set({ v[1], v[2], v[3] }) end,
                keep = P.B.keep(key), hold = P.B.hold(key), reset = P.B.reset(key), source = P.B.source(key),
                disabled = P.missing })
        end)
    end

    function P.dropdown(label, key, choices)
        return P.B.dropdown(label, key, function() return choices end)
    end
    return P
end

-- The frame's switch (path, a PenUltimate UI setting): on takes Daylight UI's piece, off gives it back.
-- Daylight UI's own switch for the piece goes with it (Daylight.SyncNativeSwitch), from this
-- click alone: a saved setting replayed at login never runs this.
function WS.Switch(P, path, label, desc)
    local what = path:match("^(.+)%.enabled$")
    return function(parent)
        local function on() return ns.IsOn(path) end
        local function set(v)
            v = v == true
            -- Order matters. On: Daylight UI's switch first, since turning PenUltimate UI's own on
            -- tries the stand-in at once (Daylight.Take), which only succeeds while Daylight
            -- UI's switch already reads on. Off: PenUltimate UI's own last, since giving the stand-in
            -- back (also at once) is what restores Daylight UI's switch, and the explicit sync
            -- after it is what puts that back to what the player actually had, not to whatever
            -- the give-back itself restored.
            if what and v then Daylight.SyncNativeSwitch(what, true) end
            Daylight.SetOwn(path, v)
            if what and not v then Daylight.SyncNativeSwitch(what, false) end
            P.changed()
        end
        return Controls.Check(parent, { label = label, get = on, set = set, desc = desc,
            reset = { isDefault = function() return not on() end, run = function() set(false) end } })
    end
end

-- The mover's piece scale and its reset.
function WS.Scale(P)
    local inst = P.inst
    local function key() return Layout.MoverKey(inst.key) end
    return function(parent)
        return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5, disabled = P.missing,
            get = function() return Daylight.Mover.PieceScale(key()) * 100 end,
            set = function(v) inst.SetScale(v / 100); inst.Layout(); P.changed() end,
            keep = Workspace.ScaleKeep(key, function() inst.Layout(); P.changed() end),
            reset = { isDefault = function() return math.abs(Daylight.Mover.PieceScale(key()) - 1) < 1e-6 end,
                run = function() if not P.missing() then inst.ResetPart("scale"); P.changed() end end } })
    end
end

-- Whether inst's mover is locked in unlock mode, or its lock cannot be read.
function WS.Locked(inst) return Daylight.Mover.Locked(Layout.MoverKey(inst.key)) ~= false end

-- Reset position: back to the first spot. fixed() rests it (a fight, a locked mover).
function WS.ResetPosition(P, fixed)
    return function(parent)
        return Controls.Action(parent, { label = "Reset position", alignBelowLabel = true, disabled = fixed,
            run = function() P.inst.ResetPart("position"); P.changed() end })
    end
end

-- The health body: the fill's opacity, the V2 material's rows less omit, and the fill's hatch.
function WS.Body(P, omit)
    local B = P.B
    local rows = { "Health fill", { B.slider("Health fill opacity (%)", "health.alpha", 0, 100, 1, 100) } }
    for _, row in ipairs(Workspace.MaterialRows(B, "health.", "", { omit = omit })) do rows[#rows + 1] = row end
    rows[#rows + 1] = "Diagonal lines"
    rows[#rows + 1] = { P.swatch("Diagonal line color", "hatch.color"), P.opacity("Diagonal line opacity (%)", "hatch.alpha"),
        P.ref("Diagonal line spacing (px)", "hatch.pitch", 2, 24, 0.5) }
    return rows
end

-- make with its control resting while off() holds, and why().
local function resting(make, off, why)
    return function(parent)
        local c = make(parent)
        local o = c.o
        local was, said = o.disabled, o.reason
        o.disabled = function() return (was ~= nil and was()) or off() end
        o.reason = function()
            if off() and why then return why end
            return said and said()
        end
        return c
    end
end

-- The swatch of key, a custom color: it rests while source names another color.
local function customSwatch(P, label, key, source)
    return resting(P.swatch(label, key), function() return P.st()[source] ~= "custom" end)
end

-- == A text's color (D9): Solid, Gradient or Class (dark) ==
--
-- One dropdown, then the Solid picker and the gradient's two ends. name is the text's key prefix
-- ("name", "percent", "rail.name"). solid(s) gives its Solid default; ends(s) gives the
-- gradient's two ends while unset (the body's pair). dark(s), where given, gives its Class (dark)
-- ink: the dropdown offers it and a darkness row follows (docs/tasks/text-classdark.yaml).

local INKS = { { "custom", "Solid color" }, { "class", "Gradient" } }
local DARK_INKS = { { "custom", "Solid color" }, { "class", "Gradient" }, { "classdark", "Class (dark)" } }
local SOLID = { neutral = true, custom = true }

function WS.InkRows(P, title, name, solid, ends, dark)
    local inst, st, missing, changed = P.inst, P.st, P.missing, P.changed
    local source, custom = name .. ".source", name .. ".custom"
    local inks = dark and DARK_INKS or INKS
    local function gradient() return st()[source] == "class" end
    local function classDark() return dark ~= nil and st()[source] == "classdark" end
    local function atDefault(key) return Workspace.AtDefault(st(), P.tables().defaults, key) end

    local function pick(parent)
        return Controls.Dropdown(parent, { label = title .. " color", choices = function() return inks end,
            get = function()
                if gradient() then return "class" end
                return classDark() and "classdark" or "custom"
            end,
            set = function(v)
                if missing() then return end
                if v == "class" or (v == "classdark" and dark) then
                    inst.Set(source, v)
                elseif type(rawget(st(), custom)) ~= "nil" then
                    inst.Set(source, "custom")
                else
                    inst.Reset(source)

                    -- A default that is not Solid (Class (dark), a carried profile's Gradient)
                    -- takes Solid as the player's own choice.

                    if not SOLID[st()[source]] then inst.Set(source, "neutral") end
                end
                changed()
            end,
            reset = { isDefault = function() return atDefault(source) end,
                run = function() inst.Reset(source); changed() end },
            source = P.B.source(source), disabled = missing })
    end

    local keep, hold = P.B.gesture(function() return { { source, "custom" }, { custom } } end)
    local function ink(parent)
        return Controls.Swatch(parent, { label = title .. " solid color", keep = keep, hold = hold, source = P.B.source(custom),
            get = function()
                local s = st()
                if s[source] == "custom" then return s[custom] end
                if classDark() then return dark(s) end
                return solid(s)
            end,
            set = function(v)
                inst.Set(source, "custom")
                inst.Set(custom, { v[1], v[2], v[3] })
                changed()
            end,
            reset = { isDefault = function() return atDefault(source) and atDefault(custom) end,
                run = function() inst.Reset(source); inst.Reset(custom); changed() end },
            disabled = function() return missing() or gradient() end })
    end

    local function gradientEnd(label, key, at)
        local full = name .. "." .. key
        return function(parent)
            return Controls.Swatch(parent, { label = label, keep = P.B.keep(full), hold = P.B.hold(full),
                get = function()
                    local v = rawget(st(), full)
                    if type(v) == "table" then return v end
                    return (select(at, ends(st())))
                end,
                set = function(v) inst.Set(full, { v[1], v[2], v[3] }); changed() end,
                reset = { isDefault = function() return missing() or type(rawget(st(), full)) == "nil" end,
                    run = function() inst.Reset(full); changed() end },
                disabled = function() return missing() or not gradient() end })
        end
    end

    -- Class (dark)'s darkness, live while the text is Class (dark).
    local function darkness(parent)
        local key = name .. ".dark"
        local get, set = P.B.bind(key, 100)
        return Controls.Slider(parent, { label = title .. " darkness (%)", min = 0, max = 100, step = 1, get = get,
            set = set, keep = P.B.keep(key), reset = P.B.reset(key),
            disabled = function() return missing() or not classDark() end })
    end

    local function when(make, key) return P.when(name .. "." .. key, make) end
    return { when(pick, "source"), when(ink, "custom"), when(gradientEnd(title .. " gradient start", "from", 1), "from") },
        { when(gradientEnd(title .. " gradient end", "to", 2), "to") }, dark and { when(darkness, "dark") } or nil
end

-- A bar text's ink rows: its Solid default, gradient and, for a text on the fill (o.dark), its
-- Class (dark) ink from the page's sample (Player I.TextColors).
function WS.BarInk(P, title, name, o)
    local function colors(s) return P.sample().TextColors(name, s) end
    local dark = o and o.dark and function(s) return (select(4, colors(s))) end or nil
    return WS.InkRows(P, title, name, function(s) return (colors(s)) end,
        function(s) return select(2, colors(s)) end, dark)
end

-- == B's name rail ==

local RAIL_SOURCES = { { "class", "Body's border color" }, { "custom", "Custom color" } }

function WS.RailRows(P)
    local B = P.B
    local ink = ns.Secondary.RAIL.ink
    local nameInk, nameEnd = WS.InkRows(P, "Rail name", "rail.name", function() return ink end,
        function(s) return select(2, P.sample().TextColors("rail.name", s)) end)
    nameEnd[#nameEnd + 1] = P.opacity("Rail name opacity (%)", "rail.name.alpha")
    nameEnd[#nameEnd + 1] = P.ref("Rail name size (px)", "rail.name.size", 0, 60, 0.5)
    return {
        "Name rail",
        { B.check("Name rail", "rail.on"), P.ref("Rail height (px)", "rail.height", 0, 60, 0.5),
            P.ref("Rail bevel (px)", "rail.cut", 0, 30, 0.5) },
        { P.px("Rail X", "rail.x", -100, 100, 1), P.px("Rail Y", "rail.y", -100, 100, 1),
            P.ref("Maximum name width (px)", "rail.maxWidth", 0, 600, 1) },
        "Rail background",
        { B.check("Rail background", "rail.well.on"), P.swatch("Rail background color", "rail.well.color"),
            P.opacity("Rail background opacity (%)", "rail.well.alpha") },
        "Rail border",
        { B.check("Rail border", "rail.border.on"), P.dropdown("Rail border color", "rail.border.source", RAIL_SOURCES),
            customSwatch(P, "Custom rail border color", "rail.border.color", "rail.border.source") },
        { P.opacity("Rail border opacity (%)", "rail.border.alpha"),
            P.ref("Rail border thickness (px)", "rail.border.size", 0, 8, 0.25) },
        "Rail glow",
        { B.check("Rail glow", "rail.glow.on"), P.dropdown("Rail glow color", "rail.glow.source", RAIL_SOURCES),
            customSwatch(P, "Custom rail glow color", "rail.glow.color", "rail.glow.source") },
        { P.opacity("Rail glow opacity (%)", "rail.glow.alpha"), P.ref("Rail glow size (px)", "rail.glow.size", 0, 20, 0.5),
            P.ref("Rail glow softness", "rail.glow.softness", 0, 20, 0.5) },
        "Rail name",
        { B.check("Rail name", "rail.name.on") },
        nameInk, nameEnd,
    }
end

-- == The percent and the name inside the body ==

-- A text's drop shadow (docs/tasks/text-shadow.yaml): its switch, color, opacity and offset.
function WS.ShadowRows(P, title, name)
    local B = P.B
    return { B.check(title .. " shadow", name .. ".shadow"), P.swatch(title .. " shadow color", name .. ".shadowColor"),
        P.opacity(title .. " shadow opacity (%)", name .. ".shadowAlpha") },
        { P.ref(title .. " shadow X (px)", name .. ".shadowX", -10, 10, 1),
            P.ref(title .. " shadow Y (px)", name .. ".shadowY", -10, 10, 1) }
end

function WS.PercentRows(P)
    local B = P.B
    local ink, inkEnd, dark = WS.BarInk(P, "Percent", "percent", { dark = true })
    inkEnd[#inkEnd + 1] = P.opacity("Percent opacity (%)", "percent.alpha")
    inkEnd[#inkEnd + 1] = P.px("Percent size (px)", "percent.size", 6, 40, 0.5)
    local shadow, offset = WS.ShadowRows(P, "Percent", "percent")
    return { "Health percent", { B.check("Show percent", "showPercent"), B.check("Percent sign", "percentSign") },
        ink, inkEnd, dark, shadow, offset }
end

function WS.NameRows(P, title)
    local B = P.B
    local ink, inkEnd, dark = WS.BarInk(P, "Name", "name", { dark = true })
    inkEnd[#inkEnd + 1] = P.opacity("Name opacity (%)", "name.alpha")
    inkEnd[#inkEnd + 1] = P.px("Name size (px)", "name.size", 6, 40, 0.5)
    local shadow, offset = WS.ShadowRows(P, "Name", "name")
    return { title or "Name", { B.check("Show name", "showName") }, ink, inkEnd, dark, shadow, offset }
end

-- == The predictions ==
--
-- The switches, then the Player page's prediction rows (WorkspacePlayer.PREDICTION_ROWS) on this
-- instance. Colors and opacities are PenUltimate UI's own while Prediction colors is PenUltimate UI's.

local PREDICT_V2 = { { "custom", "PenUltimate UI's colors" }, { "daylight", "Daylight UI's colors" } }

-- make with a one-line description in its tooltip.
local function described(make, text)
    return function(parent)
        local c = make(parent)
        c.o.desc = text
        return c
    end
end

function WS.PredictionRows(P)
    local B = P.B
    local WP = ns.WorkspacePlayer
    local function daylight() return P.st()["predict.source"] ~= "custom" end
    local rows = { "Predictions",
        { B.check("Show incoming heals", "predictHeals"), B.check("Show absorbs", "predictAbsorbs") } }
    for _, spec in ipairs(WP.PREDICTION_ROWS) do
        local row = {}
        for j, c in ipairs(spec) do
            local kind, label, key, note = c[1], c[2], c[3], c[4]
            local make
            if kind == "source" then
                make = P.dropdown(label, key, PREDICT_V2)
            elseif kind == "look" then
                make = P.dropdown(label, key, WP.HEAL_LOOKS)
            elseif kind == "color" then
                make = resting(P.swatch(label, key), daylight, "Prediction colors is Daylight UI's.")
            else
                make = resting(P.opacity(label, key), daylight, "Prediction colors is Daylight UI's.")
            end
            if note then
                make = Workspace.ShownWhen(function() return Workspace.PredictionOn(note) end, described(make, WP.PREDICTION_NOTES[note]))
            end
            row[j] = make
        end
        rows[#rows + 1] = row
    end
    return rows
end

-- == The power lane ==

local POWER_SOURCES = { { "power", "Resource color" }, { "class", "Class colors" }, { "custom", "Custom colors" } }
local EDGE_SOURCES = { { "custom", "Custom color" }, { "end", "Resource end color" }, { "class", "Resource start color" } }

-- An end of the power fill, at 1 or 2; other is the other end's key. A solid fill shows its one color at both, and
-- an end color picked makes it a gradient. While the fill follows the resource or the
-- class the swatch shows the end drawn; a pick takes Custom colors, the other end staying as shown, and its reset
-- has the fill follow again.
local function powerEnd(P, label, key, at, other)
    local function custom() return P.st()["power.source"] == "custom" end
    local function solid() return P.st()["power.mode"] == "solid" end
    local function shown(n) return (select(n, P.sample().PowerEnds(P.st()))) end
    local keep, hold = P.B.gesture(function()
        local out = { { key } }
        if at == 2 and solid() then out[2] = { "power.mode", "chromatic" } end
        if custom() then return out end
        if at == 2 or not solid() then out[#out + 1] = { other, shown(3 - at) } end
        out[#out + 1] = { "power.source", "custom" }
        return out
    end)
    local function atDefault(k) return Workspace.AtDefault(P.st(), P.tables().defaults, k) end
    local reset = {
        isDefault = function()
            return P.missing() or (not custom() or atDefault("power.source")) and atDefault(key) and atDefault(other) and atDefault("power.mode")
        end,
        run = function()
            P.inst.Reset(key)
            P.inst.Reset(other)
            if custom() then P.inst.Reset("power.source") end
            P.inst.Reset("power.mode")
            P.changed()
        end,
    }
    return P.when(key, function(parent)
        return Controls.Swatch(parent, { label = label, keep = keep, hold = hold, reset = reset, disabled = P.missing,
            get = function() return custom() and not (at == 2 and solid()) and P.st()[key] or shown(at) end,
            set = function(v)
                local g = hold()
                if g then g.set(v) end
            end })
    end)
end

function WS.PowerRows(P)
    local B = P.B
    local ink, inkEnd = WS.BarInk(P, "Power value", "powerText")
    inkEnd[#inkEnd + 1] = P.opacity("Power value opacity (%)", "powerText.alpha")
    inkEnd[#inkEnd + 1] = P.px("Power value size (px)", "powerText.size", 4, 32, 0.5)
    return {
        "Power",
        { B.check("Show power", "showPower"), P.px("Power height (px)", "powerHeight", 1, 30, 0.5),
            P.px("Power gap (px)", "gap", 0, 30, 0.5) },
        "Power value",
        { B.check("Show power value", "showPowerText") }, ink, inkEnd,
        { P.dropdown("Power color", "power.source", POWER_SOURCES), powerEnd(P, "Power start color", "power.custom", 1, "power.custom2"),
            powerEnd(P, "Power end color", "power.custom2", 2, "power.custom") },
        { P.opacity("Power fill opacity (%)", "power.alpha") },
        { B.dropdown("Power bar texture", "power.fill.texture", ns.Media.BarChoices) },
        "Power background",
        { P.swatch("Power background color", "power.missing.color"),
            P.opacity("Power background opacity (%)", "power.missing.alpha") },
        { P.swatch("Power ghost color", "power.ghost.color"), P.opacity("Power ghost opacity (%)", "power.ghost.alpha") },
        "Power border",
        { P.dropdown("Power border color", "power.border.source", EDGE_SOURCES),
            customSwatch(P, "Custom power border color", "power.border.color", "power.border.source"),
            P.opacity("Power border opacity (%)", "power.border.alpha") },
        { P.ref("Power border thickness (px)", "power.border.size", 0, 8, 0.25) },
    }
end

-- The general rows every secondary page starts with: size and scale.
function WS.General(P, path, label, desc, extra)
    local rows = {
        "Size, scale and place (size and place wait for combat to end)",
        { P.px("Width (px)", "w", 48, 600), P.px("Height (px)", "h", 6, 120), WS.Scale(P) },
    }
    for _, row in ipairs(extra or {}) do rows[#rows + 1] = row end
    return rows
end

-- == The Settings Preview (docs/tasks/p3-preview-c3.yaml) ==
--
-- A fixture in Study 042-A's shape (s42families): health out of 10000, power at power of most,
-- 800 incoming heals and 600 absorbs, connected, alive and present. t adds or replaces values.
function WS.Fixture(t)
    local fx = {
        UnitExists = true, UnitIsConnected = true, UnitIsDeadOrGhost = false, UnitIsGhost = false,
        UnitIsFeignDeath = false, UnitIsTapDenied = false, UnitLevel = 60, UnitClassification = "normal",
        UnitHealth = 10000, UnitHealthMax = 10000, UnitGetIncomingHeals = 800, UnitGetTotalAbsorbs = 600,
        UnitPowerType = function() return 0, "MANA" end,
    }
    for k, v in pairs(t) do fx[k] = v end
    local share = (fx.UnitPower or 0) / (fx.UnitPowerMax or 1)
    fx.UnitPowerPercent = function(_, _, _, curve)
        if curve ~= nil and type(curve) ~= "string" and curve.Evaluate then return curve:Evaluate(share) end
        return share * 100
    end
    return fx
end

-- What a click on each part of the preview preview() gives opens, on page id. more adds the parts not every
-- unit here has. each: for a page whose preview draws several (WorkspaceReveal.Unit).
function WS.Parts(id, preview, more, each)
    local places = {
        health = { page = id, section = "body", row = "Fill" },
        name = { page = id, section = "text", row = "Show name" },
        power = { page = id, section = "power", row = "Power" },
    }
    for name, to in pairs(more or {}) do places[name] = to end
    return ns.WorkspaceReveal.Unit(each or ns.WorkspaceReveal.One(preview), places)
end

-- The preview of P's instance: a private instance of its description on fixture fx, with no events, no
-- secure button, no mover and no game read past the fixture (sealed). It reads the page's
-- settings as the page does, so a held slider draws into it at each step, its key alone as the
-- live frame draws it, and it writes nothing. o.class lets the column's Class pick the fixture's class, and o.type its Target
-- type make it an NPC. Returns the tabs'
-- draw(frame) and the instance's getter, for the column's Hit and Heal. P.sample() gives the instance, made on first
-- use: a swatch shows its colors while the setting follows the unit.
function WS.Preview(P, fx, o)
    local WPv, inst = ns.WorkspacePreview, P.inst
    local bound = { class = o and o.class, type = o and o.type, other = true }
    WPv.Bind(fx, bound)
    ns.UnitSamples.Fixture(inst, fx, bound)
    local preview
    function P.sample()
        preview = preview or Player.New({ key = inst.key .. ".preview", unit = inst.unit, description = inst.description,
            store = function() return (inst.Settings()) end, fixture = fx, sample = true, events = false,
            sealed = true })
        return preview
    end
    local function draw(frame) WPv.DrawInstance(P.sample(), frame, ns.Workspace.HeldKey()) end
    return draw, function() return preview end
end
