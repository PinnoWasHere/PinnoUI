-- The player frame's Cast bar and Swing timer pages in PenUltimate UI Settings (WorkspacePlayer.lua
-- lists them as tabs of the Player page). Every control is the player frame's own setting
-- (Player.SETTINGS, registered by PlayerTiming.lua and PlayerSwing.lua) with its own reset, or one
-- of Daylight UI's casts.* rows read and written through its public routes (Workspace.Consumed).
-- The coverage matrix these controls present is docs/contracts/timing-power.md 7.1.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Style, Layout, Media, Daylight =
    ns.Workspace, ns.Controls, ns.Style, ns.Layout, ns.Media, ns.Daylight
local Units = ns.Player

local WT = {}
ns.WorkspacePlayerTiming = WT

-- Builds the Cast bar and Swing timer pages for frame P: the Player module for the player frame,
-- or another instance's facade (WorkspacePlayer.lua), its description P.description. Every
-- control binds through P, so one page serves each instance. WT publishes the page's selections.
local function build(Player, WT)
    local D = Player.description or Units.SELF

    local function st() return (Player.Settings()) end
    local function missing() return Workspace.CannotStore(Player.KEY) end
    local function changed() Workspace.Refresh() end

    local SET = Player.SETTINGS

    local B = Workspace.Binder({ store = st, edit = function() return (Player.Store()) end,
        raw = function() return Player.Saved() end, missing = missing,
        link = Player.KEY, changed = changed, set = function(key, v) return Player.Set(key, v) end,
        redraw = function(key) return Player.Redraw(key) end, defaults = Player.DEFAULTS })

    -- == Bindings ==

    local function bind(keyOf)
        local function key() return type(keyOf) == "function" and keyOf() or keyOf end
        return {
            get = function() return st()[key()] end,
            set = function(v)
                if missing() then return end
                B.write(key(), v)
                changed()
            end,
            reset = { isDefault = function() return missing() or Layout.IsDefault(st(), Player.DEFAULTS, key()) end,
                run = function()
                    if missing() then return end
                    Player.Reset(key())
                    changed()
                end },
        }
    end

    -- == Gates ==

    -- A gate says whether a control changes what is drawn now (test of the settings) and why not
    -- (why, a string or a function of the settings), which its tooltip shows while it is off. A
    -- control's needs is a gate, a bare test with no reason, or nil.
    local function gate(test, why) return { test = test, why = why } end

    -- A gate on the look picked: a control of another look is not on the page while it fails.
    local function lookGate(test) return { test = test, picked = test } end

    local function testOf(needs) return type(needs) == "table" and needs.test or needs end

    local function whyOf(g, s)
        if type(g.why) == "function" then return g.why(s) end
        return g.why
    end

    -- Every gate holds; the reason is the first one's that fails.
    local function all(...)
        local gates = { ... }
        local out = gate(function(s)
            for _, g in ipairs(gates) do if not g.test(s) then return false end end
            return true
        end, function(s)
            for _, g in ipairs(gates) do if not g.test(s) then return whyOf(g, s) end end
        end)
        out.picked = function(s)
            for _, g in ipairs(gates) do if g.picked and not g.picked(s) then return false end end
            return true
        end
        return out
    end

    -- make, on the page only while the look that needs asks for is picked.
    local function placed(needs, make)
        local picked = type(needs) == "table" and needs.picked
        if not picked then return make end
        return Workspace.ShownWhen(function() return missing() or picked(st()) end, make)
    end

    local function off(needs)
        local test = testOf(needs)
        return function() return missing() or (test ~= nil and not test(st())) end
    end

    local function reasonOf(needs)
        if type(needs) ~= "table" then return nil end
        return function()
            if missing() or needs.test(st()) then return nil end
            return whyOf(needs, st())
        end
    end

    local function color(label, keyOf, needs)
        return placed(needs, function(parent)
            local b = bind(keyOf)
            local function get()
                local v = b.get()
                return type(v) == "table" and v or Style.SWATCH_FALLBACK
            end
            return Controls.Swatch(parent, { label = label, get = get, set = function(v) b.set({ v[1], v[2], v[3] }) end,
                keep = B.keep(keyOf), hold = B.hold(keyOf), reset = b.reset, source = B.source(keyOf), disabled = off(needs), reason = reasonOf(needs) })
        end)
    end

    local function pick(label, keyOf, choices, needs)
        return placed(needs, function(parent)
            local b = bind(keyOf)
            return Controls.Dropdown(parent, { label = label, get = b.get, set = b.set, choices = choices, reset = b.reset,
                source = B.source(keyOf),
                disabled = off(needs), reason = reasonOf(needs) })
        end)
    end

    local function amount(label, keyOf, lo, hi, step, scale, needs)
        return placed(needs, function(parent)
            local b = bind(keyOf)
            return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step or 1, unit = scale == 100 and "%" or nil,
                get = function() local v = b.get(); return scale and v and v * scale or v end,
                set = function(v) b.set(scale and v / scale or v) end, reset = b.reset, keep = B.keep(keyOf),
                source = B.source(keyOf),
                disabled = off(needs), reason = reasonOf(needs) })
        end)
    end

    local function extent(label, keyOf, lo, hi, needs) return amount(label, keyOf, lo, hi, 1, nil, needs) end

    local function steps(label, keyOf, lo, hi, needs)
        return placed(needs, function(parent)
            local b = bind(keyOf)
            return Controls.Stepper(parent, { label = label, min = lo, max = hi, step = 1, get = b.get, set = b.set,
                keep = B.keep(keyOf), reset = b.reset, disabled = off(needs), reason = reasonOf(needs) })
        end)
    end

    local function toggle(label, keyOf, needs)
        return placed(needs, function(parent)
            local b = bind(keyOf)
            return Controls.Check(parent, { label = label, get = b.get, set = b.set, reset = b.reset, source = B.source(keyOf), disabled = off(needs),
                reason = reasonOf(needs) })
        end)
    end

    -- "Show cast bar"/"Show swing timer": the one control that actually decides whether this bar
    -- draws, so it is the one that carries Daylight UI's own switch for it (Daylight.SyncNativeSwitch;
    -- see WorkspaceSecondary.lua's WS.Switch for the full reasoning). what is the piece's
    -- Daylight.Take id (nil for a shared cast bar with none of its own, castPiece false: the focus).
    local function toggleNative(label, keyOf, what, needs)
        return function(parent)
            local b = bind(keyOf)
            local function set(v)
                v = v == true
                if what and v then Daylight.SyncNativeSwitch(what, true) end
                b.set(v)
                if what and not v then Daylight.SyncNativeSwitch(what, false) end
            end
            local reset = { isDefault = b.reset.isDefault, run = function()
                if what then Daylight.SyncNativeSwitch(what, true) end      -- the bars are on by default
                b.reset.run()
            end }
            return Controls.Check(parent, { label = label, get = b.get, set = set, reset = reset, source = B.source(keyOf), disabled = off(needs),
                reason = reasonOf(needs) })
        end
    end

    local function opacity(label, key, needs) return amount(label, key, 0, 100, 5, 100, needs) end

    -- A bar's own fade (castFade, swingFade), written through Player.SetFade, with Daylight UI's
    -- labels (Fade.FIELDS).
    local function fadeOf(area, field, scale)
        local function get()
            local t = st()[area]
            local v
            if type(t) == "table" then v = t[field] end
            if type(v) == "nil" then v = Player.DEFAULTS[area][field] end
            return scale and v * scale or v
        end
        local function set(v)
            if missing() then return end
            local function put(x) Player.SetFade(area, field, x) end
            v = scale and v / scale or v
            if not B.draw(area, v, field, put) then put(v) end
            changed()
        end
        local reset = { isDefault = function() return missing() or get() == (scale and Player.DEFAULTS[area][field] * scale
            or Player.DEFAULTS[area][field]) end,
            run = function()
                if missing() then return end
                B.edited(area)
                Player.SetFade(area, field, nil)
                changed()
            end }
        return get, set, reset
    end

    -- The fade's fields act only while Visible fades; Only enemies only with Show with a target.
    local function fading(area)
        return gate(function(s) return (s[area] or {}).mode ~= "never" end, "Visible is Always, so nothing fades.")
    end
    local function withTarget(area)
        return all(fading(area), gate(function(s)
            local t = s[area]
            local v = type(t) == "table" and t.target
            if type(v) == "nil" then v = Player.DEFAULTS[area].target end
            return v == true
        end, "Applies only with Show with a target on."))
    end

    local function fadePick(label, area, field, choices)
        return function(parent)
            local get, set, reset = fadeOf(area, field)
            return Controls.Dropdown(parent, { label = label, choices = choices, get = get, set = set, reset = reset,
                disabled = missing, fade = area })
        end
    end

    local function fadeCheck(label, area, field, needs)
        needs = needs or fading(area)
        return function(parent)
            local get, set, reset = fadeOf(area, field)
            return Controls.Check(parent, { label = label, get = get, set = set, reset = reset, disabled = off(needs),
                reason = reasonOf(needs), fade = area })
        end
    end

    local function fadeSlider(label, area, field, lo, hi, step, scale, always)
        local needs = not always and fading(area) or nil
        return function(parent)
            local get, set, reset = fadeOf(area, field, scale)
            return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step, unit = scale == 100 and "%" or nil, get = get, set = set,
                keep = B.fadeKeep(field, area), reset = reset, disabled = off(needs), reason = reasonOf(needs), fade = area })
        end
    end

    -- == Choices ==

    local function list(pairs_) return function() return pairs_ end end
    local FILL_SOURCES = list({ { "class", "Class color" }, { "custom", "Custom color" } })
    local SOURCES = list({ { "class", "Class color" }, { "neutral", "Neutral" }, { "custom", "Custom color" } })
    local TEXT_SOURCES = list({ { "neutral", "Default" }, { "class", "Class color" }, { "custom", "Custom color" } })
    local ALIGNS = list({ { "LEFT", "Start" }, { "CENTER", "Middle" }, { "RIGHT", "End" } })
    local OUTLINES = function() return Style.OUTLINES end
    local BUILDS = list({ { "C", "Shaded" }, { "A", "Strongly shaded" }, { "Flat", "Flat" } })
    local BASES = list({ { "dark", "Dark" }, { "quiet", "Tinted" } })
    -- Daylight UI's wording for a cast bar's place and the swing timer's visibility (Options.lua v2.8.3).
    local CAST_AT = list({ { "below", "Below the frame" }, { "free", "On its own (unlock to move)" } })
    local CAST_FROM = list({ { "frame", "Under the " .. (D.noun or "player frame") }, { "power", "Under the power bar on its own" } })
    local TIME_FORMATS = list({ { "left", "Time left" }, { "total", "Time left / total" } })
    local VISIBLE = list({ { "swinging", "While swinging" }, { "combat", "In combat" }, { "always", "Always" } })
    local FADES = list({ { "never", "Always" }, { "ooc", "Fade out of combat" }, { "combat", "Fade in combat" },
        { "always", "Fade until mouseover" } })
    local MOTIONS = function() return Daylight.BarMotions() end
    local INSTANT = list({ { "drain", "Empties from full" }, { "fill", "Fills up, like a cast" } })

    -- One of Daylight UI's casts.* rows, written through its public route (marked daylight, so
    -- the page's own tests leave it to the sheet's reuse checks).
    local function daylight(path, kind, desc)
        local make = Workspace.Consumed("UnitFrames", path, { kind = kind, desc = desc })
        return function(parent)
            local c = make(parent)
            if type(c) == "table" and type(c.o) == "table" then c.o.daylight = true end
            return c
        end
    end
    local function textures() return Media.BarChoices() end
    local function tracks()
        local out = Media.BarChoices()
        for _, c in ipairs(out) do
            if Media.Backs[c[1]] then c[3] = Media.Backs[c[1]] end
        end
        return out
    end

    -- == The text to style, per page ==

    local castText, swingText = "castSpell", "swingLabel"
    function WT.SelectCastText(t) castText = t end
    function WT.SelectSwingText(t) swingText = t end

    local function picker(label, choices, get, set)
        return function(parent)
            return Controls.Dropdown(parent, { label = label, choices = choices, get = get,
                set = function(v) set(v); changed() end, disabled = missing })
        end
    end

    local function fontRole(t) return (t == "castTime" or t == "swingTime") and "numbers" or "body" end

    -- A text's rows: font, size, outline, shadow, alignment, offsets, opacity, color. sources is
    -- the color source choices (TEXT_SOURCES when nil). shows(settings, text): whether the text is drawn, its Show setting when nil.
    local function textRows(sel, select, choices, sources, shows)
        local function of(field) return function() return sel() .. "." .. field end end
        shows = shows or function(s, t) return s[t .. ".show"] ~= false end
        local drawn = gate(function(s) return shows(s, sel()) end, "Turn on Show to use this.")
        local colored = all(drawn, gate(function(s) return s[sel() .. ".source"] == "custom" end,
            "Applies only when Text color is Custom color."))
        return {
            { picker("Text", choices, sel, select), toggle("Show", of("show")),
                pick("Font", of("font"), function() return Media.FontChoices(fontRole(sel())) end, drawn) },
            { amount("Size", of("size"), 0, 40, 0.5, nil, drawn), pick("Outline", of("outline"), OUTLINES, drawn), toggle("Shadow", of("shadow"), drawn) },
            { pick("Alignment", of("align"), ALIGNS, drawn), amount("X", of("x"), -100, 100, 0.5, nil, drawn), amount("Y", of("y"), -100, 100, 0.5, nil, drawn) },
            { opacity("Text opacity", of("alpha"), drawn), pick("Text color", of("source"), sources or TEXT_SOURCES, drawn),
                color("Custom text color", of("custom"), colored) },
        }
    end

    local function custom(key)
        return gate(function(s) return s[key] == "custom" end, "Applies only when its color is Custom color.")
    end

    -- The Two lanes look's own rows: the fill, each hand in its own color, the track, border, tracer and head, and the signature.
    -- look gates every row, accent the tracer and head's, sig the signature's.
    local function laneRows(look, accent, sig)
        local formula = all(look, gate(function(s) return s["swingFill.build"] ~= "Flat" end,
            "Shading is Flat, which has no base or depth."))
        local accentOn = all(accent, gate(function(s) return s["swingAccent.on"] ~= false end, "Turn on Moving line and tip to use this."))
        local sigOn = all(sig, gate(function(s) return s["swingSignature.on"] ~= false end, "Turn on Class line to use this."))
        local function steady(label, key, needs) return steps(label, key, SET[key].lo, SET[key].hi, needs) end
        local out = { "Fill" }
        for _, h in ipairs({ { "swingMain", "Main hand" }, { "swingOff", "Off hand" }, { "swingRanged", "Ranged" } }) do
            local src = h[1] .. ".fillSource"
            out[#out + 1] = { pick(h[2] .. " fill color", src, FILL_SOURCES, look),
                color("Custom " .. h[2]:lower() .. " color", h[1] .. ".fillCustom", all(look, custom(src))) }
        end
        for _, r in ipairs({
            { pick("Shading", "swingFill.build", BUILDS, look), pick("Shading base", "swingFill.base", BASES, formula),
                steady("Shading depth", "swingFill.depth", formula) },
            { opacity("Fill opacity", "swingFill.alpha", look) },
            { amount("Saturation %", "swingFill.saturation", 0, 200, 5, 100, look), amount("Brightness %", "swingFill.brightness",
                0, 200, 5, 100, look), pick("Fill texture", "swingFill.texture", textures, look) },
            "Track and border",
            { color("Track color", "swingTrack.color", look), opacity("Track opacity", "swingTrack.alpha", look),
                pick("Track texture", "swingTrack.texture", tracks, look) },
            { color("Border color", "swingBorder.color", look), opacity("Border opacity", "swingBorder.alpha", look),
                steady("Border thickness", "swingBorder.size", look) },
            "Moving line and tip",
            { toggle("Moving line and tip", "swingAccent.on", accent), pick("Accent color", "swingAccent.source", SOURCES, accentOn),
                color("Custom accent color", "swingAccent.custom", all(accentOn, custom("swingAccent.source"))) },
            { steady("Accent thickness", "swingAccent.weight", accentOn), amount("Motion strength", "swingAccent.strength", 0, 100, 5, nil, accentOn),
                opacity("Tracer opacity", "swingAccent.tracerAlpha", accentOn) },
            { opacity("Head opacity", "swingAccent.headAlpha", accentOn) },
            "Class line on its own",
            { toggle("Class line", "swingSignature.on", sig), pick("Class line color", "swingSignature.source", SOURCES, sigOn),
                color("Custom class line color", "swingSignature.custom", all(sigOn, custom("swingSignature.source"))) },
            { opacity("Class line opacity", "swingSignature.alpha", sigOn), steady("Class line thickness", "swingSignature.weight", sigOn),
                amount("Class line length %", "swingSignature.reach", 0, 100, 1, 100, sigOn) },
        }) do out[#out + 1] = r end
        return out
    end

    local function append(out, more)
        for _, r in ipairs(more) do out[#out + 1] = r end
        return out
    end

    -- == Cast bar ==

    -- The piece this page's cast bar stands in for (Daylight.Take), nil for a shared cast bar
    -- with none of its own (castPiece false: the focus).
    local castWhat = D.castPiece ~= false and (D.castPiece or "playerCastbar") or nil

    local function castFree(s) return s["cast.at"] == "free" end

    -- A mirrored frame's attached bar takes its fill's direction too; otherwise a bar on its own.
    local reversible = D.mirror and function() return true end or castFree

    -- The instant light follows the global cooldown, the player's own, so only the player's page has its controls.
    local mine = D.unit == nil or D.unit == "player"
    local function instantOn(s) return s["cast.instant"] == true end
    local CAST_SIZED = gate(function(s) return castFree(s) or s.arrangement ~= "stack" end,
        "Applies while the cast bar is on its own, or under the side-by-side row (Arrangement).")

    local function castFromPower(s) return s["cast.at"] ~= "free" and s.powerAt == "free" and s.showPower ~= false end

    -- The strip's rows: its angles, the fill, each state's colors and switch, and each layer's switch, color, opacity and
    -- size. A layer's rows are live only while its switch is on, and on the page only while its opacity is over 0.
    local STRIP_FILL = list({ { "class", "Cast colors" }, { "custom", "Custom color" } })
    local OWN_COLOR = list({ { "state", "The cast's state" }, { "custom", "Custom color" } })
    local PLACES = list({ { "below", "Under the bar" }, { "inside", "Inside the bar" } })

    local function isOn(key, name)
        return gate(function(s) return s[key] ~= false end, ("Turn on %s to use this."):format(name))
    end

    -- Layer group's gates: its details, its switch (a layer at 0 has nothing to turn off) and its opacity.
    local function layerGates(group, name)
        local on = isOn(group .. ".on", name)
        local function drawn(s) return Workspace.Over0(s[group .. ".alpha"]) end
        return all(on, lookGate(drawn)), lookGate(function(s) return drawn(s) or s[group .. ".on"] == false end), on
    end

    local function stateRows(group, name, switch)
        local on = switch and isOn(group .. ".on", name .. " look") or nil
        local rows = {}
        if switch then rows[1] = { toggle(name .. " look", group .. ".on") } end
        rows[#rows + 1] = { color(name .. " start", group .. ".color1", on), color(name .. " middle", group .. ".color2", on),
            color(name .. " end", group .. ".color3", on) }
        return rows
    end

    local function layerRows(group, name, sizeLabel, lo, hi, step)
        local on, switch, solid = layerGates(group, name)
        return {
            { toggle(name, group .. ".on", switch), pick(name .. " color", group .. ".source", OWN_COLOR, on),
                color("Custom " .. name:lower() .. " color", group .. ".custom", all(on, custom(group .. ".source"))) },
            { opacity(name .. " opacity", group .. ".alpha", solid), amount(sizeLabel, group .. ".size", lo, hi, step, nil, on) },
        }
    end

    local stripSpec = {
        "Cast bar fill",
        { pick("Strip color", "castFill.source", STRIP_FILL), color("Custom strip color", "castFill.custom", custom("castFill.source")),
            amount("Middle color at %", "castFace.stop", 0, 100, 1, 100, lookGate(ns.PlayerTiming.Blends)) },
        { opacity("Strip opacity", "castFace.alpha"), color("Background color", "castWell.color"), opacity("Background opacity", "castWell.alpha") },
        { pick("Bar texture", "castFace.texture", textures), amount("Angle", "castShape.cut", 0, 40, 0.5),
            amount("Far angle", "castShape.tail", 0, 40, 0.5) },
    }
    append(stripSpec, stateRows("castNormal", "Cast"))
    stripSpec[#stripSpec + 1] = "States"
    append(stripSpec, stateRows("castChannel", "Channel", true))
    append(stripSpec, stateRows("castProtected", "Can't interrupt", true))
    local rimByState = gate(ns.PlayerTiming.StateRim, "You picked one Rim color for every state. Reset it, or set Rim color to The cast's state.")
    stripSpec[#stripSpec + 1] = { color("Can't interrupt rim", "castProtected.rim",
        all(isOn("castProtected.on", "Can't interrupt look"), rimByState)) }
    append(stripSpec, stateRows("castInterrupted", "Interrupted", true))
    stripSpec[#stripSpec + 1] = { color("Interrupted rim", "castInterrupted.rim",
        all(isOn("castInterrupted.on", "Interrupted look"), rimByState)) }
    append(stripSpec, stateRows("castCompleted", "Completed", true))
    stripSpec[#stripSpec + 1] = { amount("Completed hold", "castCompleted.hold", 0, 3, 0.05, nil, isOn("castCompleted.on", "Completed look")) }
    stripSpec[#stripSpec + 1] = "Rim, bloom and shadow"
    append(stripSpec, layerRows("castRim", "Rim", "Rim size", 0, 8, 0.05))
    local bloom, bloomSwitch, bloomSolid = layerGates("castBloom", "Bloom")
    local shade, shadeSwitch, shadeSolid = layerGates("castShadow", "Shadow")
    append(stripSpec, {
        { toggle("Bloom", "castBloom.on", bloomSwitch), pick("Bloom color", "castBloom.source", OWN_COLOR, bloom),
            color("Custom bloom color", "castBloom.custom", all(bloom, custom("castBloom.source"))) },
        { opacity("Bloom opacity", "castBloom.alpha", bloomSolid), amount("Bloom softness", "castBloom.softness", 0, 20, 0.5, nil, bloom),
            amount("Bloom spread", "castBloom.spread", 0, 20, 0.5, nil, bloom) },
        { toggle("Shadow", "castShadow.on", shadeSwitch), color("Shadow color", "castShadow.color", shade),
            opacity("Shadow opacity", "castShadow.alpha", shadeSolid) },
        { amount("Shadow softness", "castShadow.softness", 0, 20, 0.5, nil, shade),
            amount("Shadow spread", "castShadow.spread", 0, 20, 0.5, nil, shade), amount("Shadow X", "castShadow.x", -20, 20, 0.5, nil, shade) },
        { amount("Shadow Y", "castShadow.y", -20, 20, 0.5, nil, shade) },
        "Leading glow and edge",
    })
    append(stripSpec, layerRows("castGlow", "Glow", "Glow size", 0, 60, 0.5))
    append(stripSpec, layerRows("castEdge", "Edge", "Edge size", 0, 8, 0.05))
    local function printed(g, name, size, lo, hi, step, more)
        local on, switch, solid = layerGates(g, name)
        return { { toggle(name, g .. ".on", switch), color(name .. " color", g .. ".color", on), opacity(name .. " opacity", g .. ".alpha", solid) },
            { amount(name .. " " .. size, g .. ".size", lo, hi, step, nil, on), more and more(on) or nil } }
    end
    stripSpec[#stripSpec + 1] = "Printed dots and burst"
    append(stripSpec, printed("castDots", "Dots", "spacing", 3, 14, 0.5))
    append(stripSpec, printed("castBurst", "Burst", "size", 0, 200, 1,
        function(on) return amount("Burst speed", "castBurst.rate", 0, 30, 1, nil, on) end))
    local shatterOn, shatterSwitch, shatterSolid = layerGates("castShatter", "Shatter")
    append(stripSpec, {
        "Interrupt shatter",
        { toggle("Shatter", "castShatter.on", shatterSwitch), color("Slash color", "castShatter.slash", shatterOn),
            color("Shard color", "castShatter.color", shatterOn) },
        { opacity("Shatter opacity", "castShatter.alpha", shatterSolid),
            amount("Shatter size", "castShatter.size", 0, 200, 1, nil, shatterOn),
            amount("Shatter speed", "castShatter.speed", 0.25, 3, 0.05, nil, shatterOn) },
        "Ticks, diagonal lines and crack",
        { color("Tick color", "castTicks.color"), opacity("Tick opacity", "castTicks.alpha"), amount("Tick size", "castTicks.size", 0, 8, 0.05) },
    })
    append(stripSpec, printed("castHatch", "Diagonal line", "size", 0, 30, 0.5))
    append(stripSpec, printed("castFault", "Crack", "size", 0, 8, 0.05))

    -- Daylight UI's interrupt flash and channel ticks reach every cast bar, so they stay on the
    -- Player's and the Target's cast pages, where they are shared settings. A page whose cast
    -- bar has no Daylight UI piece of its own (castPiece false: the focus) leaves them out.
    local shared = (Player.description or {}).castPiece == false
    local castSpec = {
        "Cast bar",
        { toggleNative("Show cast bar", "cast.on", castWhat), pick("Cast bar position", "cast.at", CAST_AT),
            pick("Hangs", "cast.from", CAST_FROM, castFromPower) },
        { extent("Cast bar height", "cast.height", SET["cast.height"].lo, SET["cast.height"].hi),
            amount("Gap above", "cast.gap", 0, 10, 0.5), extent("Cast bar width", "cast.width", SET["cast.width"].lo,
            SET["cast.width"].hi, CAST_SIZED) },
        { toggle("Unfolding reveal", "cast.reveal"), toggle("Fill from the right", "cast.reverse", reversible),
            toggle("Spell icon", "castIcon.show", castFree) },
        { pick("Bar animation", "cast.motion", MOTIONS), pick("Time shows", "castTime.format", TIME_FORMATS) },
        "Cues",
        { not shared and daylight("casts.flash", "toggle"), not shared and daylight("casts.channelTicks", "toggle"),
            mine and toggle("Show instant casts", "cast.instant") },
        { mine and pick("Instant cast direction", "cast.instantFill", INSTANT, instantOn) },
    }

    -- Who interrupted is named on every cast bar but the player's own. The setting is shared, so its
    -- tooltip says where it reaches.

    if not mine then
        castSpec[#castSpec + 1] = { daylight("casts.kickedBy", "toggle", "\"Kicked by\" and the player's name in their"
            .. " class color on an interrupted cast. One setting for the target's, the focus's and party members' cast bars."),
            daylight("casts.kickColor", "toggle") }
    end
    append(castSpec, stripSpec)
    castSpec[#castSpec + 1] = "Texts"
    castSpec[#castSpec + 1] = { pick("Text place", "castText.place", PLACES),
        toggle("Time in the state's color", "castTime.stateInk") }
    append(castSpec, textRows(function() return castText end, WT.SelectCastText,
        list({ { "castSpell", "Spell name" }, { "castTime", "Time" } })))
    append(castSpec, {
        "Fade",
        { fadePick("Visible", "castFade", "mode", FADES), fadeSlider("Opacity", "castFade", "opacity", 0, 100, 5, 100, true),
            fadeSlider("Faded opacity", "castFade", "alpha", 0, 100, 5, 100) },
        { fadeCheck("Show on mouseover", "castFade", "mouseover"), fadeCheck("Show with a target", "castFade", "target"),
            fadeSlider("Delay", "castFade", "delay", 0, 30, 0.5) },
        { fadeCheck("Only enemies", "castFade", "targetEnemy", withTarget("castFade")) },
        "Reset",
        { B.action("Reset cast bar", function() for _, g in ipairs(WT.CAST_GROUPS) do Player.ResetPart(g) end end) },
    })
    WT.CAST_GROUPS = { "cast", "castPlace", "castFill", "castTrack", "castBorder", "castAccent", "castSignature", "castSpell",
        "castTime", "castText", "castShape", "castFace", "castNormal", "castChannel", "castProtected", "castInterrupted",
        "castCompleted", "castRim", "castBloom", "castShadow", "castGlow", "castEdge", "castDots", "castBurst", "castShatter", "castTicks", "castHatch", "castFault" }
    WT.cast = B.rows(castSpec)

    -- The Cast bar page's Follow global and Reset section.
    function WT.actions() return B.actions("cast") end

    -- == Swing timer ==

    -- Every control is live only where it changes what is drawn: under the look that draws it (the
    -- joined housing, Study 030 E2-C, or the two lanes) and the arrangement that uses it. Off, its
    -- tooltip says why and its stored value is kept.

    local hand = "swingMain"
    function WT.SelectHand(h) hand = h end
    local function handOf(field) return function() return hand .. "." .. field end end

    local HANDS = { "swingMain", "swingOff", "swingRanged" }
    local function anyAlone(s)
        for _, p in ipairs(HANDS) do if s[p .. ".detach"] == true then return true end end
        return false
    end

    local SHOWN = { "swing.main", "swing.off", "swing.ranged" }
    local function anyGrouped(s)
        for i, p in ipairs(HANDS) do if s[SHOWN[i]] ~= false and s[p .. ".detach"] ~= true then return true end end
        return false
    end

    local JOINED = lookGate(function(s) return s["swing.look"] ~= "lanes" end)
    local LANES = lookGate(function(s) return s["swing.look"] == "lanes" end)
    local GROUPED = all(LANES, gate(anyGrouped, "Every hand stands on its own, so none is left in the group."))
    local ATTACHED = gate(function(s) return s["swing.attach"] ~= false end,
        "Applies only while the swing timer is attached to the frame; on its own, Spacing sets the gap.")
    local DETACHED = gate(function(s) return s["swing.attach"] == false end,
        "Applies only while the swing timer is on its own (Attached to the frame is off).")
    local SIZED = gate(function(s) return s["swing.attach"] == false or s.arrangement ~= "stack" end,
        "Applies while the swing timer is on its own, or under the side-by-side row (Arrangement).")
    local REVERSE = gate(function(s) return s["swing.look"] ~= "lanes" or s["swing.attach"] == false end,
        "Attached two lanes fill as the frame does; applies on its own or with the Joined box look.")
    local ICONS = all(LANES, gate(function(s) return s["swing.attach"] == false end,
        "Weapon icons show only while the swing timer is on its own (Attached to the frame is off)."))
    local SIGNATURE = all(LANES, gate(function(s) return s["swing.attach"] == false or anyAlone(s) end,
        "The class line draws only on a swing timer or hand on its own."))
    local function pair(s)
        return s["swing.main"] ~= false and s["swing.off"] ~= false and s["swingMain.detach"] ~= true
            and s["swingOff.detach"] ~= true
    end
    local PAIR = "Applies only with both hands in the group (neither turned off nor on its own)."
    local SHARE = all(JOINED, gate(function(s) return pair(s) or s["swing.single"] == "split" end,
        "Applies with both hands in the group, or with One weapon on Keep its share."))
    local SEAM_SIZE = all(JOINED, gate(pair, PAIR))
    local SEAM = all(SEAM_SIZE, gate(function(s) return s["swingSeam.size"] > 0 end, "Set a Seam thickness to use this."))
    local LANE_GAP = all(LANES, gate(pair, PAIR))
    local ACCENT = all(GROUPED, gate(function(s) return s["swing.attach"] ~= false end,
        "The tracer and head draw only while the swing timer is attached to the frame."))
    local ALONE = gate(function(s) return s[hand .. ".detach"] == true end, "Turn on On its own for this hand.")
    local HAND_HEIGHT = all(ALONE, gate(function(s) return s["swing.look"] == "lanes" end,
        "The joined box sizes each hand by its thickness (Joined box rows)."))
    local HAND_ICON = all(ALONE, JOINED, gate(function(s) return s[hand .. ".showIcon"] == true end,
        "Turn on Icon for this hand to use this."))
    local ICON_ANCHORS = list({ { "start", "Before the box" }, { "end", "After the box" },
        { "above", "Above the box" }, { "below", "Below the box" } })
    local function joinedOn(key, why) return all(JOINED, gate(function(s) return s[key] ~= false end, why)) end
    local function textShows(s, t) return ns.PlayerSwing.TextOn(s, t, anyAlone(s)) end
    local RANGE = gate(function(s) return ns.PlayerSwing.TextOn(s, "swingLabel", s["swingRanged.detach"] == true) end, "Turn on Show for the Hand name (Texts) to use this.")
    local OUTLINE = joinedOn("swingEdge.on", "Turn on Hand colored outline to use this.")
    local TICK = joinedOn("swingTick.on", "Turn on Tick to use this.")
    local CLEAVE = gate(function(s) return s["swing.cleaveOwn"] ~= false end, "Turn on Cleave in its own color to use this.")

    local LOOKS = list({ { "joined", "Joined box" }, { "lanes", "Two lanes" } })
    local SINGLE = list({ { "expand", "Full width" }, { "split", "Keep its share" } })
    local PROGRESS = list({ { "fill", "Fills" }, { "drain", "Drains" } })
    local SWING_TEXT_SOURCES = list({ { "hand", "Hand color" }, { "neutral", "Default" }, { "class", "Class color" },
        { "custom", "Custom color" } })

    local swingSpec = {
        "Swing timer",
        { toggleNative("Show swing timer", "swing.on", "swing"), toggle("Main hand", "swing.main"), toggle("Off hand", "swing.off") },
        { toggle("Ranged", "swing.ranged"), pick("Swing timer visible", "swing.visibility", VISIBLE),
            toggle("Attached to the frame", "swing.attach") },
        { pick("Look", "swing.look", LOOKS), extent("Lane height", "swing.height", SET["swing.height"].lo, SET["swing.height"].hi, GROUPED),
            amount("Gap above", "swing.gap", 0, 10, 0.5, nil, ATTACHED) },
        { amount("Gap between hands", "swing.laneGap", 0, 20, 0.5, nil, LANE_GAP),
            extent("Swing timer width", "swing.width", SET["swing.width"].lo, SET["swing.width"].hi, SIZED),
            amount("Spacing", "swing.spacing", 0, 20, 0.5, nil, DETACHED) },
        { toggle("Grow upward", "swing.growUp", DETACHED), toggle("Fill from the right", "swing.reverse", REVERSE),
            toggle("Weapon icons", "swing.showIcon", ICONS) },
        { pick("Bar animation", "swing.motion", MOTIONS, LANES), toggle("Unfolding reveal", "swing.reveal", ATTACHED) },
        "Joined box",
        { amount("Main hand share %", "swing.share", 1, 99, 1, nil, SHARE),
            amount("Split gap", "swing.splitGap", 0, 20, 0.5, nil, SHARE),
            pick("One weapon", "swing.single", SINGLE, JOINED) },
        { pick("Swing shows", "swing.progress", PROGRESS, JOINED), amount("Angle", "swing.cut", 0, 20, 0.5, nil, JOINED),
            opacity("Bar opacity", "swingPigment.alpha", JOINED) },
        { pick("Bar texture", "swingPigment.texture", textures, JOINED) },
        { amount("Main hand thickness", "swingMain.thickness", 0.5, 20, 0.5, nil, JOINED),
            amount("Off hand thickness", "swingOff.thickness", 0.5, 20, 0.5, nil, JOINED),
            amount("Ranged thickness", "swingRanged.thickness", 0.5, 20, 0.5, nil, JOINED) },
        { color("Main hand color", "swingMain.pigment", JOINED), color("Off hand color", "swingOff.pigment", JOINED),
            color("Ranged color", "swingRanged.pigment", JOINED) },
        { color("Background color", "swingWell.color", JOINED), opacity("Background opacity", "swingWell.alpha", JOINED),
            toggle("Hand colored outline", "swingEdge.on", JOINED) },
        { opacity("Outline opacity", "swingEdge.alpha", OUTLINE),
            amount("Outline thickness", "swingEdge.size", 0, 8, 0.05, nil, OUTLINE),
            color("Seam color", "swingSeam.color", SEAM) },
        { opacity("Seam opacity", "swingSeam.alpha", SEAM), amount("Seam thickness", "swingSeam.size", 0, 8, 0.25, nil, SEAM_SIZE),
            toggle("Tick", "swingTick.on", JOINED) },
        { color("Tick color", "swingTick.color", TICK), opacity("Tick opacity", "swingTick.alpha", TICK),
            amount("Tick thickness", "swingTick.size", 0, 8, 0.05, nil, TICK) },
        "Cues",
        { toggle("Queued attack color", "swing.queue"), color("Queued attack", "swing.queuedColor"),
            color("Cleave", "swing.cleaveColor", CLEAVE) },
        { toggle("Cleave in its own color", "swing.cleaveOwn"), toggle("Auto Shot stop cue", "swing.stopCue"),
            toggle("Range text", "swing.rangeText", RANGE) },
        "Each hand on its own",
        { picker("Hand", list({ { "swingMain", "Main hand" }, { "swingOff", "Off hand" }, { "swingRanged", "Ranged" } }),
            function() return hand end, WT.SelectHand), toggle("On its own", handOf("detach")),
            pick("Visible", handOf("visibility"), VISIBLE, ALONE) },
        { extent("Width", handOf("width"), 40, 1600, ALONE), extent("Height", handOf("height"), 2, 100, HAND_HEIGHT),
            toggle("Name", handOf("showName"), ALONE) },
        { toggle("Time", handOf("showTime"), ALONE), toggle("Icon", handOf("showIcon"), ALONE),
            toggle("Hand fills from the right", handOf("reverse"), ALONE) },
        { steps("Text size", handOf("textSize"), 0, 40, ALONE),
            pick("Icon anchor", handOf("iconAnchor"), ICON_ANCHORS, HAND_ICON),
            amount("Icon size", handOf("iconSize"), 1, 60, 0.5, nil, HAND_ICON) },
        { amount("Icon X offset", handOf("iconX"), -100, 100, 0.5, nil, HAND_ICON),
            amount("Icon Y offset", handOf("iconY"), -100, 100, 0.5, nil, HAND_ICON) },
    }
    append(swingSpec, laneRows(LANES, ACCENT, SIGNATURE))
    swingSpec[#swingSpec + 1] = "Texts"
    append(swingSpec, textRows(function() return swingText end, WT.SelectSwingText,
        list({ { "swingLabel", "Hand name" }, { "swingTime", "Time" } }), SWING_TEXT_SOURCES, textShows))
    append(swingSpec, {
        "Fade",
        { fadePick("Visible", "swingFade", "mode", FADES), fadeSlider("Opacity", "swingFade", "opacity", 0, 100, 5, 100, true),
            fadeSlider("Faded opacity", "swingFade", "alpha", 0, 100, 5, 100) },
        { fadeCheck("Show on mouseover", "swingFade", "mouseover"), fadeCheck("Show with a target", "swingFade", "target"),
            fadeSlider("Delay", "swingFade", "delay", 0, 30, 0.5) },
        { fadeCheck("Only enemies", "swingFade", "targetEnemy", withTarget("swingFade")) },
        "Reset",
        { B.action("Reset swing timer", function() for _, g in ipairs(WT.SWING_GROUPS) do Player.ResetPart(g) end end) },
    })
    WT.SWING_GROUPS = { "swing", "swingPlace", "swingCue", "swingMain", "swingOff", "swingRanged", "swingFill", "swingTrack",
        "swingBorder", "swingAccent", "swingSignature", "swingLabel", "swingTime", "swingJoined", "swingPigment", "swingWell",
        "swingSeam", "swingEdge", "swingTick" }
    WT.swing = B.rows(swingSpec)
    return { cast = WT.cast, swing = WT.swing }
end

local own = build(Units, WT)
WT.cast, WT.swing = own.cast, own.swing

-- Another instance's pages, its selections on a table of its own.
function WT.Build(P)
    local api = {}
    build(P, api)
    return api
end
