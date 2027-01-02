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

    local function testOf(needs) return type(needs) == "table" and needs.test or needs end

    local function whyOf(g, s)
        if type(g.why) == "function" then return g.why(s) end
        return g.why
    end

    -- Every gate holds; the reason is the first one's that fails.
    local function all(...)
        local gates = { ... }
        return gate(function(s)
            for _, g in ipairs(gates) do if not g.test(s) then return false end end
            return true
        end, function(s)
            for _, g in ipairs(gates) do if not g.test(s) then return whyOf(g, s) end end
        end)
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
        return function(parent)
            local b = bind(keyOf)
            local function get()
                local v = b.get()
                return type(v) == "table" and v or Style.SWATCH_FALLBACK
            end
            return Controls.Swatch(parent, { label = label, get = get, set = function(v) b.set({ v[1], v[2], v[3] }) end,
                keep = B.keep(keyOf), hold = B.hold(keyOf), reset = b.reset, source = B.source(keyOf), disabled = off(needs), reason = reasonOf(needs) })
        end
    end

    local function pick(label, keyOf, choices, needs)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Dropdown(parent, { label = label, get = b.get, set = b.set, choices = choices, reset = b.reset,
                source = B.source(keyOf),
                disabled = off(needs), reason = reasonOf(needs) })
        end
    end

    local function amount(label, keyOf, lo, hi, step, scale, needs)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step or 1, unit = scale == 100 and "%" or nil,
                get = function() local v = b.get(); return scale and v and v * scale or v end,
                set = function(v) b.set(scale and v / scale or v) end, reset = b.reset, keep = B.keep(keyOf),
                source = B.source(keyOf),
                disabled = off(needs), reason = reasonOf(needs) })
        end
    end

    local function extent(label, keyOf, lo, hi, needs) return amount(label, keyOf, lo, hi, 1, nil, needs) end

    local function steps(label, keyOf, lo, hi, needs)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Stepper(parent, { label = label, min = lo, max = hi, step = 1, get = b.get, set = b.set,
                keep = B.keep(keyOf), reset = b.reset, disabled = off(needs), reason = reasonOf(needs) })
        end
    end

    local function toggle(label, keyOf, needs)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Check(parent, { label = label, get = b.get, set = b.set, reset = b.reset, source = B.source(keyOf), disabled = off(needs),
                reason = reasonOf(needs) })
        end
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
    local BUILDS = list({ { "C", "Porcelain (formula C)" }, { "A", "Porcelain (formula A)" }, { "Flat", "Flat" } })
    local BASES = list({ { "dark", "Dark" }, { "quiet", "Quiet" } })
    local ALIGNS = list({ { "LEFT", "Start" }, { "CENTER", "Middle" }, { "RIGHT", "End" } })
    local OUTLINES = function() return Style.OUTLINES end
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

    -- Both gates, or the one given.
    local function also(a, b)
        if a == nil then return b end
        if b == nil then return a end
        return all(a, b)
    end

    local function custom(key)
        return gate(function(s) return s[key] == "custom" end, "Applies only when its color is Custom color.")
    end

    -- The fill color rows: the bar's own source, or for the swing timer one per hand (ledger 1.9bs
    -- item 3), each with its custom color. hands(prefix) gives a hand's own gate.
    local function fillRows(p, look, hands)
        if p ~= "swing" then
            return { { pick("Fill color", p .. "Fill.source", FILL_SOURCES, look), color("Custom fill color", p .. "Fill.custom",
                also(look, custom(p .. "Fill.source"))), pick("Construction", p .. "Fill.build", BUILDS, look) } }
        end
        local rows = {}
        for _, h in ipairs({ { "swingMain", "Main hand" }, { "swingOff", "Off hand" }, { "swingRanged", "Ranged" } }) do
            local src = h[1] .. ".fillSource"
            local own = hands and hands(h[1], h[2]) or look
            rows[#rows + 1] = { pick(h[2] .. " fill color", src, FILL_SOURCES, own),
                color("Custom " .. h[2]:lower() .. " color", h[1] .. ".fillCustom", also(custom(src), own)) }
        end
        return rows
    end

    -- The look rows of a timing bar under prefix p (fill, track, border, tracer and head, signature).
    -- scope.look gates every row to the look that draws them, scope.accent the tracer and head's,
    -- scope.signature the signature's, scope.hands each hand's fill color.
    local function lookRows(p, scope)
        scope = scope or {}
        local look = scope.look
        local formula = also(look, gate(function(s) return s[p .. "Fill.build"] ~= "Flat" end,
            "Construction is Flat, which has no base or depth."))
        local accent = scope.accent or look
        local accentOn = also(accent, gate(function(s) return s[p .. "Accent.on"] ~= false end,
            "Turn on Tracer and head to use this."))
        local sig = scope.signature or look
        local sigOn = also(sig, gate(function(s) return s[p .. "Signature.on"] ~= false end, "Turn on Signature to use this."))
        local out = { "Fill" }
        for _, r in ipairs(fillRows(p, look, scope.hands)) do out[#out + 1] = r end
        -- The swing timer's Construction comes before Base and Depth, and Fill opacity after them.
        local depthRow = { pick("Base", p .. "Fill.base", BASES, formula), steps("Depth", p .. "Fill.depth",
            SET[p .. "Fill.depth"].lo, SET[p .. "Fill.depth"].hi, formula), opacity("Fill opacity", p .. "Fill.alpha", look) }
        local opacityRow
        if p == "swing" then
            opacityRow = { table.remove(depthRow) }
            table.insert(depthRow, 1, pick("Construction", p .. "Fill.build", BUILDS, look))
        end
        local rest = {
            depthRow,
            { amount("Saturation %", p .. "Fill.saturation", 0, 200, 5, 100, look), amount("Brightness %", p .. "Fill.brightness",
                0, 200, 5, 100, look), pick("Fill texture", p .. "Fill.texture", textures, look) },
            "Track and border",
            { color("Track color", p .. "Track.color", look), opacity("Track opacity", p .. "Track.alpha", look),
                pick("Track texture", p .. "Track.texture", tracks, look) },
            { color("Border color", p .. "Border.color", look), opacity("Border opacity", p .. "Border.alpha", look),
                steps("Border thickness", p .. "Border.size", SET[p .. "Border.size"].lo, SET[p .. "Border.size"].hi, look) },
            "Tracer and head",
            { toggle("Tracer and head", p .. "Accent.on", accent), pick("Accent color", p .. "Accent.source", SOURCES, accentOn),
                color("Custom accent color", p .. "Accent.custom", also(accentOn, custom(p .. "Accent.source"))) },
            { steps("Accent thickness", p .. "Accent.weight", SET[p .. "Accent.weight"].lo, SET[p .. "Accent.weight"].hi, accentOn),
                amount("Motion strength", p .. "Accent.strength", 0, 100, 5, nil, accentOn),
                opacity("Tracer opacity", p .. "Accent.tracerAlpha", accentOn) },
            { opacity("Head opacity", p .. "Accent.headAlpha", accentOn) },
            "Signature on its own",
            { toggle("Signature", p .. "Signature.on", sig), pick("Signature color", p .. "Signature.source", SOURCES, sigOn),
                color("Custom signature color", p .. "Signature.custom", also(sigOn, custom(p .. "Signature.source"))) },
            { opacity("Signature opacity", p .. "Signature.alpha", sigOn), steps("Signature weight", p .. "Signature.weight",
                SET[p .. "Signature.weight"].lo, SET[p .. "Signature.weight"].hi, sigOn),
                amount("Signature reach %", p .. "Signature.reach", 0, 100, 1, 100, sigOn) },
        }
        if opacityRow then table.insert(rest, 2, opacityRow) end
        for _, r in ipairs(rest) do out[#out + 1] = r end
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

    -- The instant light follows the global cooldown, the player's own: another unit's page has
    -- its controls off with the reason.
    local mine = D.unit == nil or D.unit == "player"
    local OWN = not mine and gate(function() return false end,
        "Shows the player's own instant casts over the global cooldown; another unit has none to show.") or nil
    local instantOn = function(s) return s["cast.instant"] == true end
    if OWN then instantOn = OWN end
    local CAST_SIZED = gate(function(s) return castFree(s) or s.arrangement ~= "stack" end,
        "Applies while the cast bar is on its own, or under the side-by-side row (Arrangement).")

    local function castFromPower(s) return s["cast.at"] ~= "free" and s.powerAt == "free" and s.showPower ~= false end

    -- The Ivory Pulse look's rows (Study 030): the look, the strip's angles, the fill, each state's
    -- colors and switch, and each layer's switch, color, opacity and size. They draw nothing under
    -- Porcelain, so they are disabled there, and a layer's rows only while its switch is on.
    local ivoryOn = gate(function(s) return s["cast.look"] ~= "porcelain" end,
        "Applies to the Ivory Pulse look only (Cast look is Porcelain).")
    local LOOKS = list({ { "ivory", "Ivory Pulse" }, { "porcelain", "Porcelain" } })
    local IVORY_FILL = list({ { "class", "Ivory Pulse" }, { "custom", "Custom color" } })
    local OWN_COLOR = list({ { "state", "The cast's state" }, { "custom", "Custom color" } })
    local PLACES = list({ { "below", "Under the bar" }, { "inside", "Inside the bar" } })

    local function both(a, b) return all(a, b) end
    local function isOn(key, name)
        return gate(function(s) return s[key] ~= false end, ("Turn on %s to use this."):format(name))
    end
    local function ownColor(key) return both(ivoryOn, custom(key)) end

    local function stateRows(group, name, switch)
        local on = switch and both(ivoryOn, isOn(group .. ".on", name .. " look")) or ivoryOn
        local rows = {}
        if switch then rows[1] = { toggle(name .. " look", group .. ".on", ivoryOn) } end
        rows[#rows + 1] = { color(name .. " start", group .. ".color1", on), color(name .. " middle", group .. ".color2", on),
            color(name .. " end", group .. ".color3", on) }
        return rows
    end

    local function layerRows(group, name, sizeLabel, lo, hi, step)
        local on = both(ivoryOn, isOn(group .. ".on", name))
        return {
            { toggle(name, group .. ".on", ivoryOn), pick(name .. " color", group .. ".source", OWN_COLOR, on),
                color("Custom " .. name:lower() .. " color", group .. ".custom", both(on, ownColor(group .. ".source"))) },
            { opacity(name .. " opacity", group .. ".alpha", on), amount(sizeLabel, group .. ".size", lo, hi, step, nil, on) },
        }
    end

    local ivorySpec = {
        "Look",
        { pick("Cast look", "cast.look", LOOKS), amount("Angle", "castShape.cut", 0, 40, 0.5, nil, ivoryOn),
            amount("Far angle", "castShape.tail", 0, 40, 0.5, nil, ivoryOn) },
        "Ivory Pulse",
        { pick("Strip color", "castFill.source", IVORY_FILL, ivoryOn), color("Custom strip color", "castFill.custom",
            both(ivoryOn, custom("castFill.source"))), amount("Middle stop %", "castFace.stop", 0, 100, 1, 100, ivoryOn) },
        { opacity("Strip opacity", "castFace.alpha", ivoryOn), color("Well color", "castWell.color", ivoryOn),
            opacity("Well opacity", "castWell.alpha", ivoryOn) },
        { pick("Bar texture", "castFace.texture", textures, ivoryOn) },
    }
    append(ivorySpec, stateRows("castNormal", "Cast"))
    ivorySpec[#ivorySpec + 1] = "States"
    append(ivorySpec, stateRows("castChannel", "Channel", true))
    append(ivorySpec, stateRows("castProtected", "Can't interrupt", true))
    local rimByState = gate(ns.PlayerTiming.StateRim, "You picked one Rim color for every state. Reset it, or set Rim color to The cast's state.")
    ivorySpec[#ivorySpec + 1] = { color("Can't interrupt rim", "castProtected.rim",
        all(ivoryOn, isOn("castProtected.on", "Can't interrupt look"), rimByState)) }
    append(ivorySpec, stateRows("castInterrupted", "Interrupted", true))
    ivorySpec[#ivorySpec + 1] = { color("Interrupted rim", "castInterrupted.rim",
        all(ivoryOn, isOn("castInterrupted.on", "Interrupted look"), rimByState)) }
    append(ivorySpec, stateRows("castCompleted", "Completed", true))
    ivorySpec[#ivorySpec + 1] = { amount("Completed hold", "castCompleted.hold", 0, 3, 0.05, nil,
        both(ivoryOn, isOn("castCompleted.on", "Completed look"))) }
    ivorySpec[#ivorySpec + 1] = "Rim, bloom and shadow"
    append(ivorySpec, {
        { toggle("Rim", "castRim.on", ivoryOn), pick("Rim color", "castRim.source", OWN_COLOR,
            both(ivoryOn, isOn("castRim.on", "Rim"))), color("Custom rim color", "castRim.custom",
            both(isOn("castRim.on", "Rim"), ownColor("castRim.source"))) },
        { opacity("Rim opacity", "castRim.alpha", both(ivoryOn, isOn("castRim.on", "Rim"))), amount("Rim size", "castRim.size",
            0, 8, 0.05, nil, both(ivoryOn, isOn("castRim.on", "Rim"))) },
        { toggle("Bloom", "castBloom.on", ivoryOn), pick("Bloom color", "castBloom.source", OWN_COLOR,
            both(ivoryOn, isOn("castBloom.on", "Bloom"))), color("Custom bloom color", "castBloom.custom",
            both(isOn("castBloom.on", "Bloom"), ownColor("castBloom.source"))) },
        { opacity("Bloom opacity", "castBloom.alpha", both(ivoryOn, isOn("castBloom.on", "Bloom"))), amount("Bloom softness",
            "castBloom.softness", 0, 20, 0.5, nil, both(ivoryOn, isOn("castBloom.on", "Bloom"))), amount("Bloom spread", "castBloom.spread",
            0, 20, 0.5, nil, both(ivoryOn, isOn("castBloom.on", "Bloom"))) },
        { toggle("Shadow", "castShadow.on", ivoryOn), color("Shadow color", "castShadow.color", both(ivoryOn, isOn("castShadow.on", "Shadow"))),
            opacity("Shadow opacity", "castShadow.alpha", both(ivoryOn, isOn("castShadow.on", "Shadow"))) },
        { amount("Shadow softness", "castShadow.softness", 0, 20, 0.5, nil, both(ivoryOn, isOn("castShadow.on", "Shadow"))),
            amount("Shadow spread", "castShadow.spread", 0, 20, 0.5, nil, both(ivoryOn, isOn("castShadow.on", "Shadow"))),
            amount("Shadow X", "castShadow.x", -20, 20, 0.5, nil, both(ivoryOn, isOn("castShadow.on", "Shadow"))) },
        { amount("Shadow Y", "castShadow.y", -20, 20, 0.5, nil, both(ivoryOn, isOn("castShadow.on", "Shadow"))) },
        "Leading glow and edge",
    })
    append(ivorySpec, layerRows("castGlow", "Glow", "Glow size", 0, 60, 0.5))
    append(ivorySpec, layerRows("castEdge", "Edge", "Edge size", 0, 8, 0.05))
    ivorySpec[#ivorySpec + 1] = "Printed dots and burst"
    for _, p in ipairs({ { "castDots", "Dots", "spacing", 3, 14, 0.5 }, { "castBurst", "Burst", "size", 0, 200, 1 } }) do
        local g, name = p[1], p[2]
        local on = both(ivoryOn, isOn(g .. ".on", name))
        ivorySpec[#ivorySpec + 1] = { toggle(name, g .. ".on", ivoryOn), color(name .. " color", g .. ".color", on),
            opacity(name .. " opacity", g .. ".alpha", on) }
        ivorySpec[#ivorySpec + 1] = { amount(name .. " " .. p[3], g .. ".size", p[4], p[5], p[6], nil, on),
            g == "castBurst" and amount("Burst speed", "castBurst.rate", 0, 30, 1, nil, on) or nil }
    end
    local shatterOn = both(ivoryOn, isOn("castShatter.on", "Shatter"))
    append(ivorySpec, {
        "Interrupt shatter",
        { toggle("Shatter", "castShatter.on", ivoryOn), color("Slash color", "castShatter.slash", shatterOn),
            color("Shard color", "castShatter.color", shatterOn) },
        { opacity("Shatter opacity", "castShatter.alpha", shatterOn),
            amount("Shatter size", "castShatter.size", 0, 200, 1, nil, shatterOn),
            amount("Shatter speed", "castShatter.speed", 0.25, 3, 0.05, nil, shatterOn) },
        "Ticks, hatch and fault line",
        { color("Tick color", "castTicks.color", ivoryOn), opacity("Tick opacity", "castTicks.alpha", ivoryOn),
            amount("Tick size", "castTicks.size", 0, 8, 0.05, nil, ivoryOn) },
        { toggle("Hatch", "castHatch.on", ivoryOn), color("Hatch color", "castHatch.color", both(ivoryOn, isOn("castHatch.on", "Hatch"))),
            opacity("Hatch opacity", "castHatch.alpha", both(ivoryOn, isOn("castHatch.on", "Hatch"))) },
        { amount("Hatch size", "castHatch.size", 0, 30, 0.5, nil, both(ivoryOn, isOn("castHatch.on", "Hatch"))) },
        { toggle("Fault line", "castFault.on", ivoryOn), color("Fault line color", "castFault.color",
            both(ivoryOn, isOn("castFault.on", "Fault line"))), opacity("Fault line opacity", "castFault.alpha", both(ivoryOn, isOn("castFault.on", "Fault line"))) },
        { amount("Fault line size", "castFault.size", 0, 8, 0.05, nil, both(ivoryOn, isOn("castFault.on", "Fault line"))) },
    })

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
        shared and { toggle("Show instant casts", "cast.instant", OWN) }
            or { daylight("casts.flash", "toggle"), daylight("casts.channelTicks", "toggle"),
                toggle("Show instant casts", "cast.instant", OWN) },
        { pick("Instant cast direction", "cast.instantFill", INSTANT, instantOn) },
        { color("Interrupted color", "cast.interruptedColor"), color("Can't be interrupted", "cast.lockedColor") },
    }

    -- Who interrupted is named on every cast bar but the player's own. The setting is shared, so its
    -- tooltip says where it reaches.

    if not mine then
        castSpec[#castSpec + 1] = { daylight("casts.kickedBy", "toggle", "\"Kicked by\" and the player's name in their"
            .. " class color on an interrupted cast. One setting for the target's, the focus's and party members' cast bars."),
            daylight("casts.kickColor", "toggle") }
    end
    append(castSpec, ivorySpec)
    castSpec[#castSpec + 1] = "Porcelain"
    append(castSpec, lookRows("cast"))
    castSpec[#castSpec + 1] = "Texts"
    castSpec[#castSpec + 1] = { pick("Text place", "castText.place", PLACES, ivoryOn),
        toggle("Time in the state's color", "castTime.stateInk", ivoryOn) }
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

    -- The Cast bar page's Follow global and Reset section. why: what its tooltips say while both rest.
    function WT.actions(why) return B.actions("cast", why) end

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

    local JOINED = gate(function(s) return s["swing.look"] ~= "lanes" end,
        "Applies to the Joined housing look only (Look is Two lanes).")
    local LANES = gate(function(s) return s["swing.look"] == "lanes" end,
        "Applies to the Two lanes look only (Look is Joined housing).")
    local ATTACHED = gate(function(s) return s["swing.attach"] ~= false end,
        "Applies only while the swing timer is attached to the frame; on its own, Spacing sets the gap.")
    local DETACHED = gate(function(s) return s["swing.attach"] == false end,
        "Applies only while the swing timer is on its own (Attached to the frame is off).")
    local SIZED = gate(function(s) return s["swing.attach"] == false or s.arrangement ~= "stack" end,
        "Applies while the swing timer is on its own, or under the side-by-side row (Arrangement).")
    local REVERSE = gate(function(s) return s["swing.look"] ~= "lanes" or s["swing.attach"] == false end,
        "Attached two lanes fill as the frame does; applies on its own or with the Joined housing look.")
    local ICONS = all(LANES, gate(function(s) return s["swing.attach"] == false end,
        "Weapon icons show only while the swing timer is on its own (Attached to the frame is off)."))
    local SIGNATURE = all(LANES, gate(function(s) return s["swing.attach"] == false or anyAlone(s) end,
        "The signature draws only on a swing timer or hand on its own."))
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
    local ACCENT = all(LANES, gate(function(s) return s["swing.attach"] ~= false end,
        "The tracer and head draw only while the swing timer is attached to the frame."))
    local ALONE = gate(function(s) return s[hand .. ".detach"] == true end, "Turn on On its own for this hand.")
    local HAND_HEIGHT = all(ALONE, gate(function(s) return s["swing.look"] == "lanes" end,
        "The joined housing sizes each hand by its thickness (Joined housing rows)."))
    local HAND_ICON = all(ALONE, JOINED, gate(function(s) return s[hand .. ".showIcon"] == true end,
        "Turn on Icon for this hand to use this."))
    local ICON_ANCHORS = list({ { "start", "Before the housing" }, { "end", "After the housing" },
        { "above", "Above the housing" }, { "below", "Below the housing" } })
    local function joinedOn(key, why) return all(JOINED, gate(function(s) return s[key] ~= false end, why)) end
    local function textShows(s, t) return ns.PlayerSwing.TextOn(s, t, anyAlone(s)) end
    local RANGE = gate(function(s) return ns.PlayerSwing.TextOn(s, "swingLabel", s["swingRanged.detach"] == true) end, "Turn on Show for the Hand name (Texts) to use this.")
    local OUTLINE = joinedOn("swingEdge.on", "Turn on Hand colored outline to use this.")
    local TICK = joinedOn("swingTick.on", "Turn on Tick to use this.")
    local CLEAVE = gate(function(s) return s["swing.cleaveOwn"] ~= false end, "Turn on Cleave in its own color to use this.")

    -- A hand's fill color draws in the two lanes; in the joined housing it is the hand's color only
    -- until that hand's color is set there.
    local function handFill(prefix, label)
        return gate(function(s) return s["swing.look"] == "lanes" or type(rawget(s, prefix .. ".pigment")) == "nil" end,
            ("The joined housing draws this hand in its %s color (Joined housing rows)."):format(label))
    end

    local LOOKS = list({ { "joined", "Joined housing" }, { "lanes", "Two lanes" } })
    local SINGLE = list({ { "expand", "Full width" }, { "split", "Keep its share" } })
    local PROGRESS = list({ { "fill", "Fills" }, { "drain", "Drains" } })
    local SWING_TEXT_SOURCES = list({ { "hand", "Hand color" }, { "neutral", "Default" }, { "class", "Class color" },
        { "custom", "Custom color" } })

    local swingSpec = {
        "Swing timer",
        { toggleNative("Show swing timer", "swing.on", "swing"), toggle("Main hand", "swing.main"), toggle("Off hand", "swing.off") },
        { toggle("Ranged", "swing.ranged"), pick("Swing timer visible", "swing.visibility", VISIBLE),
            toggle("Attached to the frame", "swing.attach") },
        { pick("Look", "swing.look", LOOKS), extent("Lane height", "swing.height", SET["swing.height"].lo, SET["swing.height"].hi, LANES),
            amount("Gap above", "swing.gap", 0, 10, 0.5, nil, ATTACHED) },
        { amount("Gap between hands", "swing.laneGap", 0, 20, 0.5, nil, LANE_GAP),
            extent("Swing timer width", "swing.width", SET["swing.width"].lo, SET["swing.width"].hi, SIZED),
            amount("Spacing", "swing.spacing", 0, 20, 0.5, nil, DETACHED) },
        { toggle("Grow upward", "swing.growUp", DETACHED), toggle("Fill from the right", "swing.reverse", REVERSE),
            toggle("Weapon icons", "swing.showIcon", ICONS) },
        { pick("Bar animation", "swing.motion", MOTIONS, LANES), toggle("Unfolding reveal", "swing.reveal", ATTACHED) },
        "Joined housing",
        { amount("Main hand share %", "swing.share", 1, 99, 1, nil, SHARE),
            amount("Split gap", "swing.splitGap", 0, 20, 0.5, nil, SHARE),
            pick("One weapon", "swing.single", SINGLE, JOINED) },
        { pick("Swing shows", "swing.progress", PROGRESS, JOINED), amount("Angle", "swing.cut", 0, 20, 0.5, nil, JOINED),
            opacity("Pigment opacity", "swingPigment.alpha", JOINED) },
        { pick("Bar texture", "swingPigment.texture", textures, JOINED) },
        { amount("Main hand thickness", "swingMain.thickness", 0.5, 20, 0.5, nil, JOINED),
            amount("Off hand thickness", "swingOff.thickness", 0.5, 20, 0.5, nil, JOINED),
            amount("Ranged thickness", "swingRanged.thickness", 0.5, 20, 0.5, nil, JOINED) },
        { color("Main hand color", "swingMain.pigment", JOINED), color("Off hand color", "swingOff.pigment", JOINED),
            color("Ranged color", "swingRanged.pigment", JOINED) },
        { color("Well color", "swingWell.color", JOINED), opacity("Well opacity", "swingWell.alpha", JOINED),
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
    append(swingSpec, lookRows("swing", { look = LANES, accent = ACCENT, signature = SIGNATURE, hands = handFill }))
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
