-- The player frame's pages in PenUltimate UI Settings, by player intent (settings contract 7.11):
-- General, Layout, Content, Appearance, Visibility, and the cast bar's and swing timer's own pages
-- (WorkspacePlayerTiming.lua). Every control is the frame's own setting
-- (Player.SETTINGS): the preset and Reset to Preset, size and scale with their resets, the text
-- formats and the four extra texts, every element's look (unit contract 7.1), the signals'
-- switches, the aura rows and the fade. Each control carries its own reset (ledger 1.9ai, 1.9bj).
--
-- The page is listed only while the player module is on (pre-flight (o)): the module ships off,
-- and no inert control ships. It reads the frame's settings through Player.Settings, which never
-- creates the store; until the frame has one, its controls rest in place.
--
-- The Settings Preview is a player frame instance of its own (Player.New) on fixture values: no
-- secure button, no unit events, no mover, no fade, so it opens safely in a fight.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Style, Layout, Media, Daylight =
    ns.Workspace, ns.Controls, ns.Style, ns.Layout, ns.Media, ns.Daylight
local Units = ns.Player

local WP = {}
local Reveal = ns.WorkspaceReveal
ns.WorkspacePlayer = WP

-- The predictions' rows, one list for every unit page that draws them (here, and the secondary
-- frames' pages through WorkspaceSecondary.PredictionRows): { kind, label, key, note } per
-- control, kind "source", "look", "color" or "opacity"; note names WP.PREDICTION_NOTES' line.
WP.PREDICTION_ROWS = {
    { { "source", "Prediction colors", "predict.source" }, { "look", "Incoming heal look", "predict.look" },
        { "color", "Incoming heals", "predict.heals" } },
    { { "opacity", "Incoming heals opacity", "predict.healsAlpha" },
        { "color", "Your heals", "predict.ownHeals", "yours" },
        { "opacity", "Your heals opacity", "predict.ownHealsAlpha", "yours" } },
    { { "color", "Absorbs", "predict.absorbs" }, { "opacity", "Absorbs opacity", "predict.absorbsAlpha" },
        { "color", "Overshield", "predict.overshield" } },
    { { "opacity", "Overshield opacity", "predict.overshieldAlpha" },
        { "color", "Heal absorbs", "predict.healAbsorbs", "healAbsorbs" },
        { "opacity", "Heal absorbs opacity", "predict.healAbsorbsAlpha", "healAbsorbs" } },
}
-- Your heals show while Daylight UI's Your heals is One color; heal absorbs while its Heal
-- absorbs is on.
WP.PREDICTION_NOTES = {
    yours = "Shown while Daylight UI's Your heals is One color (Unit Frames, Colors).",
    healAbsorbs = "Shown while Daylight UI's Heal absorbs is on (Unit Frames, Colors).",
}
-- Daylight UI's wording for the heal looks (Options.lua v2.8.2).
WP.HEAL_LOOKS = { { "daylight", "Daylight UI's look" }, { "flat", "Flat" }, { "glow", "Glow tip" }, { "flow", "Flow" } }

-- Builds a frame's pages for P: the Player module for the player frame, or another instance's
-- facade (unitPages), its description P.description. Every control binds through P, so one
-- page serves each instance. WP publishes the page's selections and its preview.
local function build(Player, WP)
    local D = Player.description or Units.SELF

    local function st() return (Player.Settings()) end
    -- Controls rest only while the settings cannot be stored; a frame that is off still takes
    -- them (D15 Q4), and its store is made on the first write.
    local function missing() return Workspace.CannotStore(Player.KEY) end
    local function changed() Workspace.Refresh() end

    local SET = Player.SETTINGS

    -- Writes go to the store itself (Player.Store fills it on first use).
    local function edit() return (Player.Store()) end

    local B = Workspace.Binder({ store = st, edit = edit, raw = function() return Player.Saved() end,
        missing = missing, changed = changed,
        set = function(key, v) return Player.Set(key, v) end, redraw = function(key) return Player.Redraw(key) end,
        defaults = Player.DEFAULTS, link = Player.KEY })
    local slider, stepper, dropdown, action, check, fadeSlider, fadeCheck, rows =
        B.slider, B.stepper, B.dropdown, B.action, B.check, B.fadeSlider, B.fadeCheck, B.rows

    -- == Choices ==

    local function list(pairs_) return function() return pairs_ end end
    local PRESETS = list({ { "dark", "Dark" }, { "quiet", "Quiet Class" }, { "class", "Full Class" } })
    local ARCHITECTURES = list({ { "v2", "Study 027 V2" }, { "porcelain", "Porcelain" } })
    local HEALTH_SOURCES = list({ { "neutral", "Neutral" }, { "class", "Class color" }, { "custom", "Custom color" },
        { "value", "By health" } })
    local SOURCES = list({ { "class", "Class color" }, { "neutral", "Neutral" }, { "custom", "Custom color" } })
    local TEXT_SOURCES = { { "neutral", "Default" }, { "class", "Class color" }, { "custom", "Custom color" } }

    -- Under V2 a bar text is Solid ("neutral" and "custom" are one choice: the picker's default is
    -- the text's Solid default), Gradient ("class"; D9) or Class (dark) ("classdark").
    local V2_SOURCES = { { "custom", "Solid color" }, { "class", "Gradient" }, { "classdark", "Class (dark)" } }
    local POWER_SOURCES = list({ { "power", "Power type" }, { "class", "Class color" }, { "custom", "Custom color" } })
    local BUILDS = list({ { "C", "Porcelain (formula C)" }, { "A", "Porcelain (formula A)" }, { "Flat", "Flat" } })
    local BASES = list({ { "dark", "Dark" }, { "quiet", "Quiet" } })
    local SIDES = list({ { "all", "All sides" }, { "topBottom", "Top and bottom" }, { "leftRight", "Left and right" },
        { "top", "Top" }, { "bottom", "Bottom" }, { "none", "None" } })
    local PLACES = list({ { "left", "Top left" }, { "right", "Top right" } })
    local ALIGNS = list({ { "LEFT", "Start" }, { "CENTER", "Middle" }, { "RIGHT", "End" } })
    local OUTLINES = function() return Style.OUTLINES end
    local LEVEL_COLORS = list({ { "difficulty", "Level color" }, { "white", "White" }, { "class", "Class color" },
        { "custom", "Custom color" } })
    local COMBAT = list({ { "sword", "Sword" }, { "text", "COMBAT" } })
    local REGEN = list({ { "off", "Off" }, { "on", "On" } })
    local PREDICT = list({ { "daylight", "Daylight UI's colors" }, { "custom", "Custom colors" } })
    local PREDICT_V2 = list({ { "custom", "PenUltimate UI's colors" }, { "daylight", "Daylight UI's colors" } })
    -- Daylight UI's wording for the heal looks and the power bar's place (Options.lua v2.8.2).
    local HEAL_LOOKS = list(ns.WorkspacePlayer.HEAL_LOOKS)
    local POWER_AT = list({ { "inside", "Inside the frame" }, { "free", "On its own (unlock to move)" } })
    local ARRANGEMENTS = list({ { "under", "Cast under power" }, { "row", "Cast and power side by side" }, { "stack", "Stacked" } })
    local GLOW_PARTS = list({ { "general", "Follow General" }, { "off", "Off" }, { "soft", "Soft" }, { "neon", "Neon" } })
    local GLOW_COLORS = list({ { "border", "Match the border" }, { "accent", "Accent color" }, { "class", "Class color" },
        { "custom", "Custom color" }, { "custom2", "Two custom colors" } })
    -- Daylight UI's wording for its health and power text formats (DaylightUI/Health.lua v2.8.2);
    -- "Full health / max" is PenUltimate UI's, Study 027's amount.
    local HEALTH_TEXTS = list({ { "value", "Health (2.3K)" }, { "full", "Health (2,300)" }, { "percent", "Percent (80)" },
        { "valuemax", "Health / max" }, { "fullmax", "Full health / max" }, { "both", "Health and percent" }, { "fullboth", "Full health and percent" },
        { "percentboth", "Percent and health" }, { "missing", "Missing health" } })
    local POWER_TEXTS = list({ { "value", "Power (2.3K)" }, { "full", "Power (2,300)" }, { "percent", "Percent (80)" },
        { "valuemax", "Power / max" }, { "both", "Power and percent" }, { "fullboth", "Full power and percent" },
        { "percentboth", "Percent and power" } })
    local KINDS = list({ { "level", "Level" }, { "health", "Health" }, { "power", "Power" }, { "name", "Name" },
        { "class", "Class" }, { "status", "Status" }, { "group", "Group" }, { "guild", "Guild" } })
    local MORE = function()
        local out = { { "none", "None" } }
        for _, c in ipairs(KINDS()) do out[#out + 1] = c end
        return out
    end
    local SEPS = list({ { "space", "Space" }, { "dot", "Dot" }, { "bar", "Bar" }, { "slash", "Slash" }, { "dash", "Dash" } })
    -- Daylight UI's wording for Visible (Fade.MODES).
    local FADES = list({ { "never", "Always" }, { "ooc", "Fade out of combat" }, { "combat", "Fade in combat" },
        { "always", "Fade until mouseover" }, { "float", "Only when something changes" } })

    -- Every PenUltimate UI material and every SharedMedia bar (ledger 1.9bo). The health material keeps
    -- its curated three first; a missing region or track shows Porcelain as its background field
    -- and a power fill shows the material's fill file.
    local CURATED = { "Porcelain", "SoftRelief", "Flat" }
    local function materials()
        local all, out, first = Media.BarChoices(), {}, {}
        for _, key in ipairs(CURATED) do first[key] = true end
        for _, key in ipairs(CURATED) do
            for _, c in ipairs(all) do if c[1] == key then out[#out + 1] = c end end
        end
        for _, c in ipairs(all) do if not first[c[1]] then out[#out + 1] = c end end
        return out
    end
    local function backs(key)
        return function()
            local out = Media.BarChoices()
            for _, c in ipairs(out) do
                if Media.Backs[c[1]] then c[3] = Media.Backs[c[1]] end
            end

            -- A pick of Porcelain by its SharedMedia name draws its fill file, so it has an entry of its own while it is the pick.

            local pick = st()[key]
            local ours = Media.Listed(pick)
            if Media.Backs[ours] then out[#out + 1] = { pick, Media.BarName(ours) .. " fill", Media.BarFile(pick) } end
            return out
        end
    end

    -- == Bindings for one key, a selected text's key, a color ==

    local function bind(keyOf)
        local function key() return type(keyOf) == "function" and keyOf() or keyOf end
        return {
            get = function() return st()[key()] end,
            set = function(v)
                if missing() then return end
                B.write(key(), v)
                changed()
            end,
            reset = { isDefault = function() return missing() or Workspace.AtDefault(st(), Player.DEFAULTS, key()) end,
                run = function()
                    if missing() then return end
                    Player.Reset(key())
                    changed()
                end },
        }
    end

    local function color(label, keyOf, needs)
        return function(parent)
            local b = bind(keyOf)
            local function get()
                local v = b.get()
                return type(v) == "table" and v or Style.SWATCH_FALLBACK
            end
            return Controls.Swatch(parent, { label = label, get = get, source = B.source(keyOf), keep = B.keep(keyOf),
                hold = B.hold(keyOf), set = function(v) b.set({ v[1], v[2], v[3] }) end, reset = b.reset,
                disabled = function() return missing() or (needs ~= nil and not needs(st())) end })
        end
    end

    local function pick(label, keyOf, choices, needs)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Dropdown(parent, { label = label, get = b.get, set = b.set, choices = choices, reset = b.reset,
                source = B.source(keyOf), disabled = function() return missing() or (needs ~= nil and not needs(st())) end })
        end
    end

    -- A slider for keyOf's value (the selected text's key when keyOf is a function). A gesture
    -- keeps the key it began on. tagged: only some of its texts follow Global appearance.
    local function amount(label, keyOf, lo, hi, step, scale, needs, tagged)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step or 1, unit = scale == 100 and "%" or nil,
                get = function() local v = b.get(); return scale and v and v * scale or v end,
                set = function(v) b.set(scale and v / scale or v) end, reset = b.reset, source = B.source(keyOf, tagged),
                keep = B.keep(keyOf),
                disabled = function() return missing() or (needs ~= nil and not needs(st())) end })
        end
    end

    local function toggle(label, keyOf, needs)
        return function(parent)
            local b = bind(keyOf)
            return Controls.Check(parent, { label = label, get = b.get, set = b.set, reset = b.reset,
                source = B.source(keyOf), disabled = function() return missing() or (needs ~= nil and not needs(st())) end })
        end
    end

    local function opacity(label, key, needs) return amount(label, key, 0, 100, 5, 100, needs) end

    -- == The text to style and the extra text to fill ==

    WP.TEXTS = { { "name", "Name" }, { "amount", "Health amount" }, { "percent", "Health percent" },
        { "powerText", "Power value" }, { "level", "Level" }, { "t1", "Extra text 1" }, { "t2", "Extra text 2" },
        { "t3", "Extra text 3" }, { "t4", "Extra text 4" }, { "classLabel", "Class label" } }
    local text, slot = "name", "t1"
    function WP.SelectText(t) text = t end
    function WP.SelectSlot(t) slot = t end

    local function of(field) return function() return text .. "." .. field end end
    local function slotOf(field) return function() return slot .. "." .. field end end
    local function colored(s) return text ~= "level" and s[text .. ".source"] == "custom" end
    local ON_BAR = {}
    for _, t in ipairs(Player.BAR_TEXTS) do ON_BAR[t] = true end
    local function v2() return not missing() and st().architecture ~= "porcelain" end
    local function v2Bar() return ON_BAR[text] and v2() end
    local function textSources()
        if v2Bar() then return V2_SOURCES end
        return TEXT_SOURCES
    end

    -- == Text color (D9) ==
    --
    -- Under V2 a bar text's color is one dropdown and two pickers. Solid shows one picker whose
    -- default is the text's Solid default (the preview's, I.TextColors); a picked color stores "custom" and
    -- wins. Gradient shows its start and end, each following the bar's pair until set. Porcelain
    -- and the other texts keep the source dropdown and the custom color picker.

    local function sourceKey() return text .. ".source" end
    local function textSource() return st()[sourceKey()] end
    local function gradient() return v2Bar() and textSource() == "class" end
    local function textColors() return WP.Sample().TextColors(text, st()) end
    local function classDark() return v2Bar() and textSource() == "classdark" end

    -- Solid from Gradient or Class (dark): the text's own color when it has one, else its Solid
    -- default ("neutral") or the global color it follows, stored only where the untouched source is another.
    local function toSolid()
        local key = sourceKey()
        if type(rawget(st(), text .. ".custom")) ~= "nil" then return Player.Set(key, "custom") end
        local untouched = Layout.Default(st(), Player.DEFAULTS, key)
        if untouched == "neutral" or untouched == "custom" then return Player.Reset(key) end
        Player.Set(key, "neutral")
    end

    local function textColorPick()
        return function(parent)
            local b = bind(sourceKey)
            local function get()
                local v = b.get()
                if v2Bar() and v ~= "class" and v ~= "classdark" then return "custom" end
                return v
            end
            local function set(v)
                if missing() then return end
                if not (v2Bar() and v == "custom") then return b.set(v) end
                local cur = textSource()
                if cur ~= "class" and cur ~= "classdark" then return end
                toSolid()
                changed()
            end
            local c = Controls.Dropdown(parent, { label = "Text color", get = get, set = set, choices = textSources,
                reset = b.reset, source = B.source(sourceKey, true), disabled = function() return missing() or text == "level" end })
            c.o.desc = function()
                if v2Bar() then return WP.TEXT_COLOR_TIP end
            end
            return c
        end
    end

    WP.TEXT_COLOR_TIP = "Solid: one color. Gradient: from its start to its end along the text, following the bar's "
        .. "colors until you pick them. A health number fades over its widest form, so a shorter one shows the "
        .. "start of it. Class (dark): a dark shade of the bar's class or reaction color, set by Darkness."

    -- A gradient end's binding: key ("from" or "to"), shown as the player's own or the pair's.
    local function endBinding(key, at)
        local function full() return text .. "." .. key end
        return {
            get = function() return select(at, textColors()) end,
            set = function(v) Player.Set(full(), v) end,
            isDefault = function() return missing() or type(rawget(st(), full())) == "nil" end,
            reset = function() Player.Reset(full()) end,
        }
    end

    -- Whether text t has no color of its own: another source, or nothing stored.
    local function noInk(t)
        local s = st()
        return s[t .. ".source"] ~= "custom" or not (Layout.Touched(s, t .. ".source") or Layout.Touched(s, t .. ".custom"))
    end

    -- The Solid picker's binding: the text's own color while "custom", else its Solid default.
    local solidBinding = {
        get = function()
            if textSource() == "custom" then return st()[text .. ".custom"] end
            if classDark() then return select(4, textColors()) end
            return (textColors())
        end,
        set = function(v)
            Player.Set(text .. ".custom", v)
            Player.Set(sourceKey(), "custom")
        end,
        isDefault = function() return missing() or noInk(text) end,
        reset = function()
            Player.Reset(text .. ".custom")
            Player.Reset(sourceKey())
        end,
    }

    local NOT_BAR = "Applies to the name, health amount, health percent and class label on the Study 027 V2 body."

    -- The first picker: Porcelain's custom color, V2's Solid color or the gradient's start.
    local function textSwatch()
        return function(parent)
            local plainBind = bind(of("custom"))
            local start = endBinding("from", 2)
            local function mode()
                if not v2Bar() then return "plain" end
                return gradient() and "start" or "solid"
            end
            local function binding()
                local m = mode()
                if m == "start" then return start end
                if m == "solid" then return solidBinding end
            end
            local function label()
                local m = mode()
                if m == "start" then return "Gradient start" end
                if m == "solid" then return "Solid color" end
                return "Custom text color"
            end
            local function get()
                local bd = binding()
                local v = bd and bd.get() or plainBind.get()
                return type(v) == "table" and v or Style.SWATCH_FALLBACK
            end
            local function set(v)
                if missing() then return end
                local c = { v[1], v[2], v[3] }
                local bd = binding()
                if not bd then return plainBind.set(c) end
                bd.set(c)
                changed()
            end
            local reset = {
                isDefault = function()
                    local bd = binding()
                    if bd then return bd.isDefault() end
                    return plainBind.reset.isDefault()
                end,
                run = function()
                    if missing() then return end
                    local bd = binding()
                    if not bd then return plainBind.reset.run() end
                    bd.reset()
                    changed()
                end,
            }
            local function disabled()
                if missing() or text == "level" then return true end
                local m = mode()
                if m == "plain" then return not colored(st()) end
                return false
            end
            local keep, hold = B.gesture(function()
                local m = mode()
                if m == "start" then return { { text .. ".from" } } end
                if m == "solid" then return { { text .. ".custom" }, { sourceKey(), "custom" } } end
                return { { text .. ".custom" } }
            end)
            local source = B.source(of("custom"), true)
            local tag = { state = function() return mode() ~= "start" and source.state() or nil end, use = source.use }
            return Controls.Swatch(parent, { label = label, get = get, set = set, reset = reset, disabled = disabled,
                source = tag, keep = keep, hold = hold })
        end
    end

    -- The second picker: the gradient's end, live while a V2 bar text is Gradient.
    local function textEndSwatch()
        return function(parent)
            local bd = endBinding("to", 3)
            local keep, hold = B.gesture(function() return { { text .. ".to" } } end)
            local c = Controls.Swatch(parent, { label = "Gradient end", keep = keep, hold = hold,
                get = function()
                    local v = not missing() and v2Bar() and bd.get() or nil
                    return type(v) == "table" and v or Style.SWATCH_FALLBACK
                end,
                set = function(v)
                    if missing() then return end
                    bd.set({ v[1], v[2], v[3] })
                    changed()
                end,
                reset = { isDefault = bd.isDefault, run = function()
                    if missing() then return end
                    bd.reset()
                    changed()
                end },
                disabled = function() return not gradient() end })
            c.o.reason = function()
                if missing() then return nil end
                if not v2Bar() then return NOT_BAR end
                if not gradient() then return "Applies while Text color is Gradient." end
            end
            return c
        end
    end

    local function picker(label, choices, get, set)
        return function(parent)
            return Controls.Dropdown(parent, { label = label, choices = choices, get = get,
                set = function(v) set(v); changed() end, disabled = missing })
        end
    end

    -- == Pages ==

    local function moverKey() return Layout.MoverKey(Player.KEY) end

    local function moverAction(label, part)
        return function(parent)
            return Controls.Action(parent, { label = label, alignBelowLabel = true, disabled = missing,
                run = function() Player.ResetPart(part); changed() end })
        end
    end

    local function quiet(s) return s["tint.on"] == true end
    local function custom(key) return function(s) return s[key] == "custom" end end
    -- Porcelain's color by health (V2's By health fill has its own rows).
    local function byValue(s) return s["health.source"] == "value" end
    local function sigOn(s) return s["signature.on"] ~= false end
    local function supportOn(s) return s["signature.on"] ~= false and s["signature.support"] == true end
    local function powerOn(s) return s.showPower ~= false end
    local function porcelain(s) return s["health.material"] ~= "Flat" end
    local function formula(s) return s["power.build"] ~= "Flat" end
    local function predictOwn(s) return s["predict.source"] == "custom" end

    -- A control with a one-line description in its tooltip.
    local function described(make, text)
        return function(parent)
            local c = make(parent)
            c.o.desc = text
            return c
        end
    end

    -- Why a control is off under the other body.
    WP.ONLY = { porcelain = "Applies to the Porcelain body only (Architecture is Study 027 V2).",
        v2 = "Applies to the Study 027 V2 body only (Architecture is Porcelain)." }

    -- A control for one body: off in place under the other, its reason in the tooltip.
    local function only(arch, make)
        return function(parent)
            local c = make(parent)
            local o, was = c.o, c.o.disabled
            local function other() return not missing() and (v2() and "v2" or "porcelain") ~= arch end
            o.disabled = function() return (was ~= nil and was()) or other() end
            o.reason = function() if other() then return WP.ONLY[arch] end end
            return c
        end
    end

    -- Why a control is off for a unit whose frame draws no such part (Player.DRAWS; the Target
    -- draws no resting or combat cue, druid mana, spell cost or regeneration).
    WP.NOT_DRAWN = "The " .. (D.noun or "player frame") .. " does not draw this part."
    local function drawn(part, make)
        return function(parent)
            local c = make(parent)
            local o, was = c.o, c.o.disabled
            local function absent() return D.draws and D.draws[part] == false end
            o.disabled = function() return absent() or (was ~= nil and was()) end
            local why = o.reason
            o.reason = function()
                if absent() then return WP.NOT_DRAWN end
                if why then return why() end
            end
            return c
        end
    end

    -- The aura rows' filters: the player's, or Daylight UI's target rows' (PlayerAuras.RULES).
    local DEBUFF_FILTERS = list({ { "all", "All" }, { "dispel", "Dispellable" } })
    local BUFF_FILTERS = list({ { "all", "All" }, { "mine", "Mine" } })
    if D.auraRules then
        DEBUFF_FILTERS = list({ { "all", "Yours and others'" }, { "mine", "Only yours" } })
        BUFF_FILTERS = list({ { "all", "All" }, { "purge", "You can purge" }, { "mine", "Mine" } })
    end

    -- Why a control is off while the identity rail is on: the rail shows the name and the level in
    -- their place (owner, Option A, 2026-12-13). The stored value waits for the rail to go off.
    WP.RAIL = { name = "The identity rail shows the name. Turn the rail off (Identity rail) to use this.",
        classLabel = "The identity rail replaces the class label. Turn the rail off (Identity rail) to use this.",
        level = "The identity rail shows the level. Turn the rail off (Identity rail) to use this." }

    -- Off while the frame has no saved store; else what its settings say.
    local function railOn()
        return Layout.Peek(Player.KEY) ~= nil and Player.RailDrawn(st())
    end

    -- A control for a text the rail replaces: off in place while the rail is on, its reason in the
    -- tooltip. which is the text's name, or a function giving it (nil when the rail has no say).
    local function underRail(which, make)
        return function(parent)
            local c = make(parent)
            local o, was = c.o, c.o.disabled
            local function whose()
                local t = which
                if type(which) == "function" then t = which() end
                if t and railOn() then return t end
            end
            o.disabled = function() return whose() ~= nil or (was ~= nil and was()) end
            local why = o.reason
            o.reason = function()
                local t = whose()
                if t then return WP.RAIL[t] end
                if why then return why() end
            end
            return c
        end
    end
    local function free(s) return s.showPower ~= false and s.powerAt == "free" end
    local function inRow(s) return s.arrangement == "row" end
    local function sized(s) return free(s) or Player.PowerInRow(s) end

    -- A control whose tooltip gives why while needs is false (it is off then).
    local function explained(make, needs, why)
        return function(parent)
            local c = make(parent)
            c.o.reason = function() if not missing() and not needs(st()) then return why end end
            return c
        end
    end
    WP.ONLY.sized = "Applies while the power bar is on its own, or attached under the side-by-side row (Arrangement)."
    WP.ONLY.row = "Applies to the side-by-side row only (Arrangement is Stacked)."
    local function glowOwn(s) return s["auras.glowPart"] == "soft" or s["auras.glowPart"] == "neon" end
    local function glowCustom(s) return glowOwn(s) and (s["auras.glowColor"] == "custom" or s["auras.glowColor"] == "custom2") end
    local function glowCustom2(s) return glowOwn(s) and s["auras.glowColor"] == "custom2" end

    -- The aura look (PlayerAuras): each look's own controls.
    local AURA_LOOKS = list({ { "paper", "Paper tags" }, { "quiet", "Quiet Helpful" }, { "daylight", "Daylight UI" } })
    local function auraPaper(s) return s["auras.look"] == "paper" end
    local function auraFlat(s) return not auraPaper(s) end
    local function auraQuiet(s) return s["auras.look"] == "quiet" end
    local function auraDaylight(s) return s["auras.look"] == "daylight" end
    local function haloOn(s) return auraQuiet(s) and s["auras.quietHalo"] ~= false end
    local function shadeOn(s) return auraQuiet(s) and s["auras.quietShadow"] ~= false end
    local function warnOn(s) return auraQuiet(s) and s["auras.quietExpire"] ~= false end

    -- The detached power bar's own fade (powerFade), written through Player.SetFade, with Daylight
    -- UI's labels; it applies while the bar is on its own with its own fade.
    local function ownFade() return not missing() and free(st()) and st().powerOwnFade == true end
    local function powerFade(field, scale)
        local function get()
            local t = st().powerFade
            local v
            if type(t) == "table" then v = t[field] end
            if type(v) == "nil" then v = Player.DEFAULTS.powerFade[field] end
            return scale and v * scale or v
        end
        local function set(v)
            if missing() then return end
            local function put(x) Player.SetFade("powerFade", field, x) end
            v = scale and v / scale or v
            if not B.draw("powerFade", v, field, put) then put(v) end
            changed()
        end
        local reset = { isDefault = function() return missing() or get() == (scale and Player.DEFAULTS.powerFade[field] * scale
            or Player.DEFAULTS.powerFade[field]) end,
            run = function()
                if missing() then return end
                B.edited("powerFade")
                Player.SetFade("powerFade", field, nil)
                changed()
            end }
        return get, set, reset
    end
    local function powerFadeCheck(label, field)
        return function(parent)
            local get, set, reset = powerFade(field)
            return Controls.Check(parent, { label = label, get = get, set = set, reset = reset,
                disabled = function() return not ownFade() end })
        end
    end
    local function powerFadeSlider(label, field, lo, hi, step, scale)
        return function(parent)
            local get, set, reset = powerFade(field, scale)
            return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step, unit = scale == 100 and "%" or nil, get = get, set = set, reset = reset,
                keep = B.fadeKeep(field, "powerFade"), disabled = function() return not ownFade() end })
        end
    end

    local function layer(label, key) return described(pick(label, key, ns.Layers.Choices), ns.Layers.NOTE) end

    local general = rows({
        "Preset",
        { dropdown("Preset", "preset", PRESETS),
            action("Reset to Preset", function() Player.ResetPart("appearance") end),
            action("Reset everything", function() Player.ResetPart("component") end) },
    })

    -- The status groups by place; a mirrored body puts the leader's at its right end and the
    -- PvP flag's at its left, so their rows name what they hold.
    local GROUP = D.mirror and { left = "Leader icon", right = "PvP icon" } or { left = "Left group", right = "Right group" }

    local layout = rows({
        "Size and scale",
        {
            slider("Width", "w", SET.w.lo, SET.w.hi),
            slider("Health height", "h", SET.h.lo, SET.h.hi),
            function(parent)
                return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5, disabled = missing,
                    get = function() return Daylight.Mover.PieceScale(moverKey()) * 100 end,
                    set = function(v)
                        B.edited("scale")
                        Player.SetScale(v / 100)
                        changed()
                    end,
                    keep = Workspace.ScaleKeep(moverKey, changed),
                    reset = { isDefault = function() return math.abs(Daylight.Mover.PieceScale(moverKey()) - 1) < 1e-6 end,
                        run = function() if not missing() then Player.ResetPart("scale"); changed() end end } })
            end,
        },
        { slider("Health to power gap", "gap", SET.gap.lo, SET.gap.hi, 0.5), slider("Power height", "powerHeight",
            1, SET.powerHeight.hi) },
        "Power bar",
        { pick("Power bar position", "powerAt", POWER_AT, powerOn), explained(amount("Power bar width", "powerWidth",
            SET.powerWidth.lo, SET.powerWidth.hi, 1, nil, sized), sized, WP.ONLY.sized) },
        { dropdown("Arrangement", "arrangement", ARRANGEMENTS),
            explained(amount("Gap between cast and power", "rowSplit", SET.rowSplit.lo, SET.rowSplit.hi, 0.5, nil, inRow),
            inRow, WP.ONLY.row) },
        "Status icons",
        { slider("Icon size", "iconSize", SET.iconSize.lo, SET.iconSize.hi, 1), slider(GROUP.left .. " X", "leftX", -100, 100, 1),
            slider(GROUP.left .. " Y", "leftY", -100, 100, 1) },
        { slider(GROUP.right .. " X", "rightX", -100, 100, 1), slider(GROUP.right .. " Y", "rightY", -100, 100, 1) },
        "Buffs",
        { slider("Buff size", "auras.buffSize", 8, 64, 1), stepper("Most buffs", "auras.maxBuffs", 0, 40),
            stepper("Buffs per row", "auras.buffPerRow", 0, 40) },
        { stepper("Buff rows", "auras.buffRows", 1, 10), slider("Buff spacing", "auras.buffSpacing", 0, 30, 1),
            dropdown("Buffs sit", "auras.buffSpot", list({ { "above", "Above" }, { "below", "Below" } })) },
        { dropdown("Buffs grow", "auras.buffGrow", list({ { "right", "Right" }, { "left", "Left" } })),
            slider("Buffs X", "auras.buffX", -200, 200, 1), slider("Buffs Y", "auras.buffY", -200, 200, 1) },
        { layer("Buffs layer", "auras.buffLayer") },
        "Debuffs",
        { slider("Debuff size", "auras.debuffSize", 8, 64, 1), stepper("Most debuffs", "auras.maxDebuffs", 0, 40),
            stepper("Debuffs per row", "auras.debuffPerRow", 0, 40) },
        { stepper("Debuff rows", "auras.debuffRows", 1, 10), slider("Debuff spacing", "auras.debuffSpacing", 0, 30, 1),
            dropdown("Debuffs sit", "auras.debuffSpot", list({ { "above", "Above" }, { "below", "Below" } })) },
        { dropdown("Debuffs grow", "auras.debuffGrow", list({ { "left", "Left" }, { "right", "Right" } })),
            slider("Debuffs X", "auras.debuffX", -200, 200, 1), slider("Debuffs Y", "auras.debuffY", -200, 200, 1) },
        { layer("Debuffs layer", "auras.debuffLayer") },
        "Reset",
        { moverAction("Reset position", "position"), action("Reset size", function() Player.ResetPart("size") end),
            moverAction("Reset scale", "scale") },
    })

    local contentSpec = {
        "Name",
        { underRail("name", check("Show name", "showName")),
            stepper("Name length", "nameLimitLen", SET.nameLimitLen.lo, SET.nameLimitLen.hi),
            underRail("classLabel", check("Show class label", "showClassLabel")) },
        "Health",
        { dropdown("Health text", "healthText", HEALTH_TEXTS), check("Show percent", "showPercent"),
            check("Percent sign", "percentSign") },
        { check("Big number", "bigNumber"), check("Hide at full health", "hideFullHealth") },
        "Power",
        { check("Show power bar", "showPower"), check("Show power text", "showPowerText"),
            dropdown("Power text", "powerFormat", POWER_TEXTS) },
        { check("Power percent sign", "powerPercentSign"), check("Hide at full power", "hideFullPower") },
        "Level",
        { underRail("level", check("Show level", "showLevel")), dropdown("Level color", "levelColor", LEVEL_COLORS),
            color("Custom level color", "levelCustom", custom("levelColor")) },
        "Extra texts",
        { picker("Extra text", list({ { "t1", "Extra text 1" }, { "t2", "Extra text 2" }, { "t3", "Extra text 3" },
            { "t4", "Extra text 4" } }), function() return slot end, WP.SelectSlot),
            toggle("Show", slotOf("show")), pick("Shows", slotOf("kind"), KINDS) },
        { pick("Then", slotOf("kind2"), MORE), pick("And then", slotOf("kind3"), MORE), pick("Between", slotOf("sep"), SEPS) },
        { pick("Health format", slotOf("healthFormat"), HEALTH_TEXTS), pick("Power format", slotOf("powerFormat"), POWER_TEXTS) },
        "Signals",
        { check("Incoming heals", "predictHeals"), check("Absorbs", "predictAbsorbs"), drawn("resting", check("Resting", "showResting")) },
        { check("Group leader", "showLeader"), check("PvP", "showPvP"), drawn("combat", check("In combat", "showThreat")) },
        { drawn("combat", dropdown("Combat cue", "combatStyle", COMBAT)), drawn("druidMana", check("Druid mana in forms", "druidMana")),
            drawn("cost", check("Spell cost", "costPreview")) },
        { drawn("regen", dropdown("Mana regeneration", "regenSweep", REGEN)), drawn("regen", check("Keep ticking", "regenTicks")) },
        "Auras",
        { check("Buffs", "auras.buffs"), check("Debuffs", "auras.debuffs"),
            dropdown("Buffs shown", "auras.buffFilter", BUFF_FILTERS) },
        { dropdown("Debuffs shown", "auras.debuffFilter", DEBUFF_FILTERS),
            check("Buff timers", "auras.buffTimers"), check("Debuff timers", "auras.debuffTimers") },
        { check("Buff tooltips", "auras.buffTips"), check("Debuff tooltips", "auras.debuffTips"),
            check("Boss debuffs only", "auras.debuffBoss") },
        { check("Only buffs with a timer", "auras.buffTimed") },
    }

    -- The Target's own content rows: its amount's switch and the others' debuffs.
    if D.ownAmount then
        table.insert(contentSpec, 5, { check("Show amount", "showAmount") })
    end
    if D.auraRules then
        contentSpec[#contentSpec + 1] = { stepper("Most others' debuffs", "auras.maxOtherDebuffs", 0, 40) }
    end
    local content = rows(contentSpec)

    -- The health body: the architecture, then the V2 material's own rows (Workspace.MaterialRows),
    -- live under V2. A key both bodies share (the background, the border, the health colors) has a
    -- row in each body's place, each live under its own body.
    -- The footer's Follow global and Reset section on the Appearance page. Neither reaches the
    -- page's other settings or another module. Both work on the V2 body only, drawn and chosen
    -- (Links.Editable): under Porcelain, chosen in a fight too, the same keys hold Porcelain's
    -- settings.
    local Links = ns.Links
    local shown = { "health", "rail", "power", "text" }
    local sections = Links.Sections(Player.KEY, shown)
    WP.actions = B.actions(shown, WP.ONLY.v2)

    -- Which of the footer's actions cover key, for its tooltip; nil when neither does.
    local function coveredBy(key)
        for _, sec in ipairs(sections) do
            for _, k in ipairs(sec.keys) do
                if k == key then
                    return Links.Of(Player.KEY, key) and "Follow global and Reset section include this setting."
                        or "Reset section includes this setting."
                end
            end
        end
    end

    local body = { "Health body", { dropdown("Architecture", "architecture", ARCHITECTURES) } }
    for _, entry in ipairs(Workspace.MaterialRows(B, "health.", "", { needs = v2, reason = WP.ONLY.v2,
        omit = { ["plate.color"] = true, ["plate.alpha"] = true, ["plate.x"] = true, ["plate.y"] = true } })) do
        body[#body + 1] = type(entry) == "string" and ("V2 " .. entry:lower()) or entry
    end

    -- The identity rail over the V2 body (Study 030 G R1): its shape, each layer's switch, color,
    -- opacity and size, and the level and name, each Solid or Gradient (D9) with the pickers the
    -- bar texts have.

    local R = Player.RAIL
    local function railOn(s) return s[R .. "on"] ~= false end
    local function railIs(key, value) return function(s) return railOn(s) and s[R .. key] == value end end
    local function railLayer(layer) return function(s) return railOn(s) and s[R .. layer .. ".on"] ~= false end end
    local RAIL_SOURCES = list({ { "class", "Class color" }, { "custom", "Custom color" } })
    if D.rank then
        RAIL_SOURCES = list({ { "class", "The body's color" }, { "custom", "Custom color" } })
    end
    local RAIL_INKS = list({ { "custom", "Solid color" }, { "class", "Gradient" } })

    -- A rail edge's color dropdown. On the Target a stored source other than "custom" (an old
    -- "rank") draws the body's color, so the dropdown shows that.
    local function railSource(label, key, needs)
        if not D.rank then return pick(label, key, RAIL_SOURCES, needs) end
        return function(parent)
            local b = bind(key)
            local function get() return b.get() == "custom" and "custom" or "class" end
            return Controls.Dropdown(parent, { label = label, get = get, set = b.set, choices = RAIL_SOURCES, reset = b.reset,
                disabled = function() return missing() or (needs ~= nil and not needs(st())) end })
        end
    end

    -- A rail text's color dropdown: Solid (its default or its own color) or Gradient.
    local function railInk(label, t)
        local key = R .. t .. ".source"
        return function(parent)
            local b = bind(key)
            local function get() return b.get() == "class" and "class" or "custom" end
            local function set(v)
                if missing() then return end
                if v == "class" then return b.set(v) end
                if type(rawget(st(), R .. t .. ".custom")) ~= "nil" then Player.Set(key, "custom") else Player.Reset(key) end
                changed()
            end
            return Controls.Dropdown(parent, { label = label, get = get, set = set, choices = RAIL_INKS, reset = b.reset, source = B.source(key),
                disabled = function() return missing() or not railOn(st()) end })
        end
    end

    -- A rail text's Solid picker: its own color while "custom", else its default; a pick stores both.
    local function railSolid(label, t)
        local src, own = R .. t .. ".source", R .. t .. ".custom"
        local keep, hold = B.gesture(function() return { { own }, { src, "custom" } } end)
        return function(parent)
            return Controls.Swatch(parent, { label = label, keep = keep, hold = hold, source = B.source(own),
                get = function()
                    local s = st()
                    if s[src] == "custom" then return s[own] end
                    if t == "level" then return WP.Sample().LevelInk(s) end
                    return Style.IDENTITY_RAIL.ink
                end,
                set = function(v)
                    if missing() then return end
                    Player.Set(own, { v[1], v[2], v[3] })
                    Player.Set(src, "custom")
                    changed()
                end,
                reset = { isDefault = function() return missing() or noInk(R .. t) end,
                    run = function()
                        if missing() then return end
                        Player.Reset(own)
                        Player.Reset(src)
                        changed()
                    end },
                disabled = function() return missing() or not railOn(st()) end })
        end
    end

    -- A rail text's gradient end ("from" or "to"), following the bar's pair until set.
    local function railEnd(label, t, which, at)
        local key = R .. t .. "." .. which
        return function(parent)
            return Controls.Swatch(parent, { label = label, keep = B.keep(key), hold = B.hold(key),
                get = function()
                    local v = not missing() and select(at, WP.Sample().TextColors(R .. t, st())) or nil
                    return type(v) == "table" and v or Style.SWATCH_FALLBACK
                end,
                set = function(v)
                    if missing() then return end
                    Player.Set(key, { v[1], v[2], v[3] })
                    changed()
                end,
                reset = { isDefault = function() return missing() or type(rawget(st(), key)) == "nil" end,
                    run = function()
                        if missing() then return end
                        Player.Reset(key)
                        changed()
                    end },
                disabled = function() return missing() or not railIs(t .. ".source", "class")(st()) end })
        end
    end

    local function railText(t, name)
        local on = railLayer(t)
        return {
            name,
            { toggle(name, R .. t .. ".on", railOn), amount(name .. " size (px)", R .. t .. ".size", 0, 60, 0.5, nil, on),
                opacity(name .. " opacity", R .. t .. ".alpha", on) },
            { pick(name .. " font", R .. t .. ".font", function() return Media.FontChoices("body") end, on),
                pick(name .. " outline", R .. t .. ".outline", OUTLINES, on), toggle(name .. " shadow", R .. t .. ".shadow", on) },
            { railInk(name .. " color", t), railSolid(name .. " solid color", t), railEnd(name .. " gradient start", t, "from", 2) },
            { railEnd(name .. " gradient end", t, "to", 3) },
        }
    end

    -- The Target's rail stands at the body's square end, so it does not flip.
    WP.NO_FLIP = "The name stands at the square end of the bar, so it does not flip."
    local flipControl = toggle("Flip the rail", R .. "flip", railOn)
    local function noFlip(make)
        return function(parent)
            local c = make(parent)
            c.o.disabled = function() return true end
            c.o.reason = function() return WP.NO_FLIP end
            return c
        end
    end

    local rail = {
        "Identity rail",
        { toggle("Identity rail", R .. "on"), flipControl,
            amount("Rail height (px)", R .. "height", 0, 60, 0.5, nil, railOn) },
        { amount("Rail X", R .. "x", -100, 100, 1, nil, railOn),
            amount("Rail Y", R .. "y", -100, 100, 1, nil, railOn) },
        { amount("Rail bevel (px)", R .. "cut", 0, 30, 0.5, nil, railOn),
            amount("Maximum name width (px)", R .. "maxWidth", 0, 600, 1, nil, railOn) },
        { toggle("Rail background", R .. "well.on", railOn), color("Rail background color", R .. "well.color", railLayer("well")),
            opacity("Rail background opacity", R .. "well.alpha", railLayer("well")) },
        { toggle("Level box", R .. "box.on", railOn), color("Level box color", R .. "box.color", railLayer("box")),
            opacity("Level box opacity", R .. "box.alpha", railLayer("box")) },
        { toggle("Rail border", R .. "border.on", railOn), railSource("Rail border color", R .. "border.source",
            railLayer("border")), color("Custom rail border color", R .. "border.color", railIs("border.source", "custom")) },
        { opacity("Rail border opacity", R .. "border.alpha", railLayer("border")),
            amount("Rail border thickness (px)", R .. "border.size", 0, 8, 0.25, nil, railLayer("border")) },
        { toggle("Rail glow", R .. "glow.on", railOn), railSource("Rail glow color", R .. "glow.source", railLayer("glow")),
            color("Custom rail glow color", R .. "glow.color", railIs("glow.source", "custom")) },
        { opacity("Rail glow opacity", R .. "glow.alpha", railLayer("glow")),
            amount("Rail glow size (px)", R .. "glow.size", 0, 20, 0.5, nil, railLayer("glow")),
            amount("Rail glow softness", R .. "glow.softness", 0, 20, 0.5, nil, railLayer("glow")) },
        { toggle("Rail divider", R .. "divider.on", railOn), color("Rail divider color", R .. "divider.color", railLayer("divider")),
            opacity("Rail divider opacity", R .. "divider.alpha", railLayer("divider")) },
        { amount("Rail divider thickness (px)", R .. "divider.size", 0, 8, 0.25, nil, railLayer("divider")) },
    }
    for _, part in ipairs({ railText("level", "Rail level"), railText("name", "Rail name") }) do
        for _, row in ipairs(part) do rail[#rail + 1] = row end
    end

    -- The rank's icon and its box at the rail's end.
    if D.rank then
        local function crestOn(s) return railOn(s) and s[R .. "crest.on"] ~= false end
        local function boxOn(s) return crestOn(s) and s[R .. "crest.box.on"] ~= false end
        local function lineOn(s) return boxOn(s) and s[R .. "crest.line.on"] ~= false end
        local function ranked(s) return crestOn(s) and s[R .. "crest.source"] ~= "custom" end
        rail[#rail + 1] = "Crest"
        rail[#rail + 1] = { toggle("Crest", R .. "crest.on", railOn), amount("Crest size (px)", R .. "crest.size", 0, 60, 0.5, nil, crestOn),
            opacity("Crest opacity", R .. "crest.alpha", crestOn) }
        rail[#rail + 1] = { pick("Crest color", R .. "crest.source",
            list({ { "rank", "Rank color" }, { "custom", "Custom color" } }), crestOn),
            color("Custom crest color", R .. "crest.color", function(s) return crestOn(s) and s[R .. "crest.source"] == "custom" end) }
        rail[#rail + 1] = { color("Elite color", "rank.elite.ink", ranked), color("Rare color", "rank.rare.ink", ranked) }
        rail[#rail + 1] = { color("Rare elite color", "rank.rareElite.ink", ranked), color("Boss color", "rank.boss.ink", ranked) }
        rail[#rail + 1] = { toggle("Crest box", R .. "crest.box.on", crestOn), color("Crest box color", R .. "crest.box.color", boxOn),
            opacity("Crest box opacity", R .. "crest.box.alpha", boxOn) }
        rail[#rail + 1] = { amount("Room beside the crest (px)", R .. "crest.box.pad", 0, 30, 0.5, nil, crestOn),
            toggle("Line around a ranked name", R .. "crest.line.on", boxOn), color("Ranked line color", R .. "crest.line.color", lineOn) }
        rail[#rail + 1] = { opacity("Ranked line opacity", R .. "crest.line.alpha", lineOn),
            amount("Ranked line size (px)", R .. "crest.line.size", 0, 10, 0.25, nil, lineOn) }
    end
    for _, entry in ipairs(rail) do
        if type(entry) == "table" then
            for i, make in ipairs(entry) do
                entry[i] = only("v2", make)
                if D.rank and make == flipControl then entry[i] = noFlip(entry[i]) end
            end
        end
        body[#body + 1] = entry
    end

    -- The predictions' own colors and opacities, one row set per body (each live under its own):
    -- here for V2, under Colors for Porcelain (WP.PREDICTION_ROWS).

    local function predictRows(arch, choices)
        local function o(make) return only(arch, make) end
        local rows = {}
        for i, spec in ipairs(ns.WorkspacePlayer.PREDICTION_ROWS) do
            local row = {}
            for j, c in ipairs(spec) do
                local kind, label, key, note = c[1], c[2], c[3], c[4]
                local make
                if kind == "source" then
                    make = dropdown(label, key, choices)
                elseif kind == "look" then
                    make = dropdown(label, key, HEAL_LOOKS)
                elseif kind == "color" then
                    make = color(label, key, predictOwn)
                else
                    make = opacity(label, key, predictOwn)
                end
                if note then make = described(make, ns.WorkspacePlayer.PREDICTION_NOTES[note]) end
                row[j] = o(make)
            end
            rows[i] = row
        end
        return rows
    end
    -- The power strip (Study 030): its look, then the material's rows for it, live on any look but
    -- Porcelain. The fill's colors are the Power color rows under Colors. The Porcelain stops' rows
    -- are off in place while the strip draws the material.
    local POWER_LOOKS = list({ { "C", "Comic strip" }, { "E", "Atmospheric Echo" }, { "A", "Original Foot" }, { "B", "Quiet Chromatic" },
        { "D", "Recessed Current" }, { "porcelain", "Porcelain stops" } })
    WP.ONLY.powerMaterial = "Applies to the power strip's material only (Power look is Porcelain stops)."
    WP.ONLY.powerStops = "Applies to the Porcelain power stops only (pick Porcelain stops as the Power look)."
    local function powerMaterial() return missing() or st()["power.look"] ~= "porcelain" end

    -- A Porcelain stops control: off in place while the strip draws the material.
    local function stopsOnly(make)
        return function(parent)
            local c = make(parent)
            local o, was = c.o, c.o.disabled
            local function other() return not missing() and st()["power.look"] ~= "porcelain" end
            o.disabled = function() return (was ~= nil and was()) or other() end
            o.reason = function() if other() then return WP.ONLY.powerStops end end
            return c
        end
    end
    local POWER_ENDS = { { "end", "Resource end color" }, { "auto", "Resource start color" }, { "custom", "Custom color" } }
    local POWER_RIM = { { "end", "Resource end color" }, { "class", "Resource start color" }, { "custom", "Custom color" } }
    local powerOmit = {}
    do
        local kept = {}
        for _, name in ipairs(Player.POWER_MATERIAL) do kept[name] = true end
        for _, p in ipairs(Style.MATERIAL_PROPS) do if not kept[p[1]] then powerOmit[p[1]] = true end end
    end
    body[#body + 1] = "Power strip"
    body[#body + 1] = { dropdown("Power look", "power.look", POWER_LOOKS) }
    for _, entry in ipairs(Workspace.MaterialRows(B, "power.", "power.", { needs = powerMaterial, reason = WP.ONLY.powerMaterial,
        omit = powerOmit, labelPrefix = "Power ",
        labels = { ["missing.color"] = "Power well color", ["missing.alpha"] = "Power well opacity",
            ["fade.alpha"] = "Spent power dots opacity", ["fade.width"] = "Spent power dots width (px)",
            ["texture.kind"] = "Power surface", ["border.source"] = "Power rim color",
            ["border.color"] = "Custom power rim color", ["border.alpha"] = "Power rim opacity",
            ["border.size"] = "Power rim thickness (px)" },
        choices = { ["bloom.source"] = POWER_ENDS, ["border.source"] = POWER_RIM },
        tips = { cut = "The angle cut off the strip's top left end. 0 is square.",
            ["missing.alpha"] = "How solid the empty part of the power strip is. Lower lets the world show through it.",
            ["bloom.alpha"] = "The soft halo around the strip. It stays when the strip is empty. 0 draws none.",
            ["bloom.source"] = "The halo's color: the end or the start of the power colors, or your own.",
            ["border.source"] = "The rim's color: the end or the start of the power colors, or your own." } })) do
        body[#body + 1] = type(entry) == "string" and ("Power " .. entry:lower()) or entry
    end

    -- The strip's own pieces (Style.POWER_PIECES): A's bridge, D's inset, inner glow and lit edge.
    -- Each look turns its own on; every look can turn any of them on.

    local function matOnly(make)
        return function(parent)
            local c = make(parent)
            local o, was = c.o, c.o.disabled
            local function other() return not powerMaterial() end
            o.disabled = function() return (was ~= nil and was()) or other() end
            o.reason = function() if other() then return WP.ONLY.powerMaterial end end
            return c
        end
    end
    local function piece(make, text) return matOnly(described(make, text)) end
    local PIECE_ENDS = list({ { "end", "Resource end color" }, { "start", "Resource start color" }, { "custom", "Custom color" } })
    local function isOn(key) return function(s) return s[key] == true end end
    local function customOn(key) return function(s) return s[key .. ".on"] == true and s[key .. ".source"] == "custom" end end
    local bridgeOn, insetOn, glowOn, litOn = isOn("power.bridge.on"), isOn("power.inset.on"),
        isOn("power.innerGlow.on"), isOn("power.litEdge.on")
    for _, row in ipairs({
        "Power bridge",
        { piece(toggle("Power bridge", "power.bridge.on"), "A dark band over the strip's top, from the angle to the end."),
            matOnly(color("Power bridge color", "power.bridge.color", bridgeOn)),
            matOnly(opacity("Power bridge opacity", "power.bridge.alpha", bridgeOn)) },
        { matOnly(amount("Power bridge thickness (px)", "power.bridge.size", 0, 8, 0.25, nil, bridgeOn)),
            piece(color("Power bridge line color", "power.bridge.light", bridgeOn), "The thin light line on the strip's top edge."),
            matOnly(opacity("Power bridge line opacity", "power.bridge.lightAlpha", bridgeOn)) },
        { matOnly(amount("Power bridge line thickness (px)", "power.bridge.lightSize", 0, 8, 0.25, nil, bridgeOn)) },
        "Power inset",
        { piece(toggle("Power inset fill", "power.inset.on"), "Draws the fill inside the strip, clear of its top and bottom."),
            matOnly(amount("Power inset from top (px)", "power.inset.y", 0, 14, 0.5, nil, insetOn)),
            matOnly(amount("Power inset height (px)", "power.inset.h", 0, 14, 0.5, nil, insetOn)) },
        { piece(toggle("Power inner glow", "power.innerGlow.on"), "A soft glow of the fill inside the strip."),
            matOnly(opacity("Power inner glow opacity", "power.innerGlow.alpha", glowOn)),
            matOnly(amount("Power inner glow softness", "power.innerGlow.softness", 0, 10, 0.5, nil, glowOn)) },
        { matOnly(pick("Power inner glow color", "power.innerGlow.source", PIECE_ENDS, glowOn)),
            matOnly(color("Custom power inner glow color", "power.innerGlow.custom", customOn("power.innerGlow"))) },
        { piece(toggle("Power lit edge", "power.litEdge.on"), "A bright line along the top of the fill."),
            matOnly(opacity("Power lit edge opacity", "power.litEdge.alpha", litOn)),
            matOnly(amount("Power lit edge thickness (px)", "power.litEdge.size", 0, 8, 0.25, nil, litOn)) },
        { matOnly(pick("Power lit edge color", "power.litEdge.source", PIECE_ENDS, litOn)),
            matOnly(color("Custom power lit edge color", "power.litEdge.custom", customOn("power.litEdge"))) },
    }) do
        body[#body + 1] = row
    end

    body[#body + 1] = "V2 predictions"
    for _, row in ipairs(predictRows("v2", PREDICT_V2)) do body[#body + 1] = row end

    -- The comic art (Eyes.lua). Its style is a name for a few of its settings; each is the player's
    -- to change after, and a mix no style names shows as Custom.

    local unit = D.player and "player" or "target"
    local function picture() return ns.Portrait.Picture(unit, Player) end
    local function roundOn() return picture() == "round" end
    local function artOn() return picture() ~= "round" and picture() ~= "none" end
    local function figureOn() return artOn() and picture() ~= "eyes" end
    local function wordOn(s) return s["eyes.word"] ~= "none" end
    local function when(key, value) return function(s) return s[key] == value end end
    local function shown(on, list)
        for _, row in ipairs(Workspace.ShownRows(on, list)) do body[#body + 1] = row end
    end
    local function eyeStyle(parent)
        local function get()
            local s = st()
            for _, style in ipairs(Player.EYE_STYLES) do
                local same = true
                for key, v in pairs(style.values) do same = same and s[key] == v end
                if same then return style.id end
            end
            return "custom"
        end
        local function set(id)
            if missing() then return end
            for _, style in ipairs(Player.EYE_STYLES) do
                if style.id == id then
                    for key, v in pairs(style.values) do Player.Set(key, v) end
                end
            end
            changed()
        end
        local function choices()
            local out = {}
            for _, style in ipairs(Player.EYE_STYLES) do out[#out + 1] = { style.id, style.label } end
            if get() == "custom" then out[#out + 1] = { "custom", "Custom" } end
            return out
        end
        return Controls.Dropdown(parent, { label = "Comic style",
            desc = "Fills in the art, color, red print, impact word and the health bar's dots. Change any of them after.", get = get, set = set, choices = choices, disabled = missing,
            reset = { isDefault = function() return missing() or get() == Player.EYE_STYLES[1].id end,
                run = function()
                    if missing() then return end
                    for key in pairs(Player.EYE_STYLES[1].values) do Player.Reset(key) end
                    changed()
                end } })
    end
    body[#body + 1] = "Comic art"
    body[#body + 1] = { ns.WorkspaceUnitParts.Picture(unit, Player),
        Workspace.ShownWhen(function() return not roundOn() end, eyeStyle), Workspace.ShownWhen(artOn, layer("Art layer", "eyes.layer")) }
    body[#body + 1] = { Workspace.ShownWhen(roundOn, action("Round portrait settings", function() Workspace.Reveal({ page = "portraits", section = unit }) end)) }
    shown(figureOn, {
        { opacity("Figure opacity", "eyes.figure.alpha"), color("Figure tint", "eyes.figure.color"),
            amount("Figure size (%)", "eyes.figure.scale", 40, 200, 5, 100) },
        { amount("Figure X", "eyes.figure.x", -200, 200, 1), amount("Figure Y", "eyes.figure.y", -200, 200, 1) },
    })
    shown(artOn, {
        "Eye panel",
        { pick("In the unit's color", "eyes.tint", list({ { "always", "Always" }, { "fight", "In a fight" }, { "never", "Never" } })) },
        { pick("Eye panel color", "eyes.source", list({ { "class", "The body's color" }, { "custom", "Custom color" } })),
            color("Custom eye panel color", "eyes.custom", when("eyes.source", "custom")), opacity("Eye panel opacity", "eyes.alpha") },
        { amount("Height at rest (px)", "eyes.rest", 20, 160, 1), amount("Height in a fight (px)", "eyes.open", 20, 160, 1),
            amount("Seconds to open", "eyes.time", 0, 1, 0.01) },
        { described(opacity("Eye panel dots opacity", "eyes.dots"), "The dots over the open panel. 0 draws none."),
            described(toggle("Cut on an interrupt", "eyes.cut"), "The panel splits for a moment when the unit's cast is interrupted.") },
        { color("Eye panel border color", "eyes.border.color"), opacity("Eye panel border opacity", "eyes.border.alpha"),
            amount("Eye panel border thickness (px)", "eyes.border.size", 0, 8, 0.25) },
        { color("Eye panel outer line color", "eyes.keyline.color"), opacity("Eye panel outer line opacity", "eyes.keyline.alpha"),
            amount("Eye panel outer line size (px)", "eyes.keyline.size", 0, 8, 0.25) },
        { toggle("Flat print behind it", "eyes.print.on"), color("Print color", "eyes.print.color", when("eyes.print.on", true)),
            opacity("Print opacity", "eyes.print.alpha", when("eyes.print.on", true)),
            amount("Print offset (px)", "eyes.print.size", 0, 20, 0.5, nil, when("eyes.print.on", true)) },
    })
    local function edgeOn(s) return s["plate.when"] ~= "never" end
    for _, row in ipairs({
        "Combat edge",
        { described(pick("Combat edge", "plate.when", list({ { "always", "Always" }, { "fight", "In a fight" }, { "never", "Off" } })),
            "The flat color under the health bar. In a fight, it glides out from behind the bar and back in after."),
            color("Combat edge color", "plate.color", edgeOn), opacity("Combat edge opacity", "plate.alpha", edgeOn) },
        { amount("Combat edge X (px)", "plate.x", -20, 20, 0.5, nil, edgeOn), amount("Combat edge Y (px)", "plate.y", -20, 20, 0.5, nil, edgeOn),
            amount("Combat edge glide (seconds)", "plate.time", 0, 1, 0.01, nil, edgeOn) },
    }) do
        body[#body + 1] = row
    end
    if not D.player then
        shown(artOn, {
            "Impact word",
            { described(pick("Impact word", "eyes.word", list({ { "shrip", "SHRIP!" }, { "krakk", "KRAKK!" }, { "none", "None" } })),
                "Lands when you interrupt this unit. When the game hides who did it, any interrupt shows it."),
                toggle("Burst behind it", "eyes.word.burst", wordOn), opacity("Word opacity", "eyes.word.alpha", wordOn) },
            { amount("Word width (px)", "eyes.word.size", 60, 400, 1, nil, wordOn), amount("Seconds it stays", "eyes.word.time", 0.1, 2, 0.05, nil, wordOn) },
            { amount("Word X", "eyes.word.x", -200, 200, 1, nil, wordOn), amount("Word Y", "eyes.word.y", -200, 200, 1, nil, wordOn) },
        })
    end
    if D.player then
        shown(artOn, { "Resting", { pick("Resting shows as", "rest.look", list({ { "zs", "Z z z" }, { "icon", "Rest icon" } })),
            color("Z color", "rest.color", when("rest.look", "zs")), opacity("Z opacity", "rest.alpha", when("rest.look", "zs")) } })
    end

    local porcelainPredict = predictRows("porcelain", PREDICT)

    -- The selected text when the rail replaces it (the name, the class label, the level).
    local RAIL_TEXTS = { name = true, classLabel = true, level = true }
    local function railText() return RAIL_TEXTS[text] and text or nil end
    local function styled(make) return underRail(railText, make) end
    local function shadowOn(s) return s[text .. ".shadow"] == true end

    -- Power opacity sits under Colors; its tooltip says which of the footer's actions cover it.
    local function powerAlpha(parent)
        local c = opacity("Power opacity", "power.alpha", powerOn)(parent)
        c.o.desc = coveredBy("power.alpha")
        return c
    end

    local appearanceSpec = {
        "Fonts",
        { picker("Text", list(WP.TEXTS), function() return text end, WP.SelectText),
            styled(pick("Font", of("font"),
                function() return Media.FontChoices(Player.TEXT[text].role == "numbers" and "numbers" or "body") end)),
            styled(amount("Size", of("size"), 0, 60, 0.5, nil, nil, true)) },
        { styled(pick("Outline", of("outline"), OUTLINES)), styled(toggle("Shadow", of("shadow"))),
            styled(pick("Alignment", of("align"), ALIGNS, function() return text ~= "classLabel" end)) },
        { styled(color("Text shadow color", of("shadowColor"), shadowOn)), styled(opacity("Text shadow opacity", of("shadowAlpha"), shadowOn)),
            styled(amount("Text shadow X (px)", of("shadowX"), -10, 10, 1, nil, shadowOn)) },
        { styled(amount("Text shadow Y (px)", of("shadowY"), -10, 10, 1, nil, shadowOn)) },
        { styled(amount("X", of("x"), -200, 200, 0.5)), styled(amount("Y", of("y"), -200, 200, 0.5)),
            styled(opacity("Text opacity", of("alpha"))) },
        { styled(textColorPick()), styled(textSwatch()), styled(textEndSwatch()) },
        { styled(amount("Darkness", of("dark"), 0, 100, 1, 100, classDark)) },
        "Colors",
        -- Porcelain's health color is a Transfer Seal on the Player alone (plan 2.4); other units keep the Hinge.
        { only("porcelain", (D.player and B.seal or dropdown)("Health color", "health.source",
            HEALTH_SOURCES)), only("porcelain", color("Neutral color", "health.neutral")),
            only("porcelain", color("Custom health color", "health.custom", custom("health.source"))) },
        { only("porcelain", color("Low health", "health.low", byValue)), only("porcelain", color("Half health", "health.mid", byValue)),
            only("porcelain", color("Full health", "health.high", byValue)) },
        { amount("Saturation %", "health.saturation", 0, 200, 5, 100), amount("Brightness %", "health.brightness", 0, 200, 5, 100),
            only("porcelain", amount("Brightness ceiling %", "health.ceiling", 0, 100, 1, 100)) },
        { only("porcelain", check("Class tint", "tint.on")), only("porcelain", dropdown("Tint color", "tint.source", SOURCES)),
            only("porcelain", color("Custom tint color", "tint.custom", custom("tint.source"))) },
        { only("porcelain", amount("Tint strength %", "tint.alpha", 0, 100, 1, 100, quiet)), only("porcelain", color("Health background color", "missing.color")),
            only("porcelain", color("Border color", "border.color")) },
        { only("porcelain", opacity("Border opacity", "border.alpha")), only("porcelain", dropdown("Signature color", "signature.source", SOURCES)),
            only("porcelain", color("Custom signature color", "signature.custom", custom("signature.source"))) },
        { only("porcelain", opacity("Signature opacity", "signature.alpha", sigOn)), dropdown("Power color", "power.source", POWER_SOURCES),
            color("Custom power color", "power.custom", custom("power.source")) },
        { powerAlpha, amount("Power saturation %", "power.saturation", 0, 200, 5, 100),
            amount("Power brightness %", "power.brightness", 0, 200, 5, 100) },
        { color("Power track color", "track.color"), opacity("Power track opacity", "track.alpha", powerOn),
            stopsOnly(color("Power border color", "powerBorder.color")) },
        { stopsOnly(opacity("Power border opacity", "powerBorder.alpha", powerOn)) },
        porcelainPredict[1], porcelainPredict[2], porcelainPredict[3], porcelainPredict[4],
        "Textures",
        { only("porcelain", dropdown("Health material", "health.material", materials)), only("porcelain", amount("Material depth", "field.depth",
            SET["field.depth"].lo, SET["field.depth"].hi, 1, nil, porcelain)), only("porcelain", amount("Material intensity %", "field.intensity", 0, 100, 1, 100, porcelain)) },
        { described(opacity("Health fill opacity", "health.alpha"), "How solid the filled part is."), only("porcelain", dropdown("Health background texture", "missing.texture", backs("missing.texture"))),
            only("porcelain", described(opacity("Health background opacity", "missing.alpha"),
            "How solid the empty part of the health bar is. Lower lets the world show through it.")) },
        { stopsOnly(dropdown("Power construction", "power.build", BUILDS)), stopsOnly(dropdown("Power base", "power.base", BASES)),
            stopsOnly(slider("Power depth", "power.depth", SET["power.depth"].lo, SET["power.depth"].hi, 1)) },
        { stopsOnly(dropdown("Power texture", "power.texture", Media.BarChoices)),
            stopsOnly(dropdown("Power track texture", "track.texture", backs("track.texture"))) },
        "Accents",
        { only("porcelain", stepper("Border thickness", "border.size", SET["border.size"].lo, SET["border.size"].hi)),
            only("porcelain", dropdown("Border sides", "border.sides", SIDES)), only("porcelain", check("Signature", "signature.on")) },
        { only("porcelain", stepper("Signature weight", "signature.weight", SET["signature.weight"].lo, SET["signature.weight"].hi)),
            only("porcelain", amount("Signature reach %", "signature.reach", 0, 100, 1, 100, sigOn)),
            only("porcelain", amount("Signature leg", "signature.leg", 0, 60, 1, nil, sigOn)) },
        { only("porcelain", dropdown("Signature placement", "signature.place", PLACES)), only("porcelain", toggle("Supporting stroke", "signature.support", sigOn)),
            only("porcelain", opacity("Supporting stroke opacity", "signature.supportAlpha", supportOn)) },
        { stopsOnly(stepper("Power border thickness", "powerBorder.size", SET["powerBorder.size"].lo, SET["powerBorder.size"].hi)),
            stopsOnly(slider("Power border from", "powerBorder.min", SET["powerBorder.min"].lo, SET["powerBorder.min"].hi, 1)) },
        "Aura borders",
        { dropdown("Aura look", "auras.look", AURA_LOOKS), amount("Border size", "auras.borderPx", 0, 4, 1, nil, auraFlat),
            dropdown("Debuff border", "auras.borderDebuff",
            list({ { "dispel", "Dispel color" }, { "wine", "Wine" }, { "plain", "Plain" } })) },
        { color("Tag color", "auras.paperColor", auraPaper), opacity("Tag opacity", "auras.paperAlpha", auraPaper),
            amount("Tag height (% of the icon)", "auras.paperTag", 20, 100, 1, 100, auraPaper) },
        { color("Tag text color", "auras.paperText", auraPaper), color("Icon ink color", "auras.paperInk", auraPaper),
            amount("Icon ink (% of the icon)", "auras.paperLine", 0, 15, 0.5, 100, auraPaper) },
        { amount("Icon rim (% of the icon)", "auras.paperRim", 0, 20, 0.5, 100, auraPaper), color("Stack plate color", "auras.paperCountColor", auraPaper),
            amount("Stack plate (% of the icon)", "auras.paperCount", 0, 100, 1, 100, auraPaper) },
        { color("Closing ink color", "auras.paperDrain", auraPaper), opacity("Closing ink opacity", "auras.paperDrainAlpha", auraPaper),
            amount("Drop in time (ms)", "auras.paperEase", 0, 600, 10, nil, auraPaper) },
        { dropdown("Untyped debuff border", "auras.borderNoType", list({ { "wine", "Wine" }, { "plain", "Plain" } })),
            color("Buff border color", "auras.quietEdge", auraQuiet), opacity("Buff border opacity", "auras.quietEdgeAlpha", auraQuiet) },
        { opacity("Dispel and purge rim opacity", "auras.quietRimAlpha", auraQuiet), toggle("Aura shadow", "auras.quietShadow", auraQuiet),
            color("Aura shadow color", "auras.quietShadowColor", shadeOn) },
        { opacity("Aura shadow opacity", "auras.quietShadowAlpha", shadeOn), amount("Aura shadow size (px)", "auras.quietShadowPx", 0, 8, 1, nil, shadeOn),
            color("Time and stack color", "auras.quietInk", auraQuiet) },
        { opacity("Time and stack opacity", "auras.quietInkAlpha", auraQuiet), pick("Time and stack outline", "auras.quietOutline", OUTLINES, auraQuiet),
            toggle("Warm time when expiring", "auras.quietExpire", auraQuiet) },
        { color("Expiring time color", "auras.quietWarn", warnOn), amount("Expiring from (s)", "auras.quietWarnAt", 1, 30, 1, nil, warnOn),
            halo = true },
        { pick("Buff border", "auras.borderBuff", list({ { "plain", "Plain" }, { "accent", "Accent color" },
            { "class", "Class color" }, { "custom", "Custom color" } }), auraDaylight),
            color("Custom buff border", "auras.borderColor", function(s) return auraDaylight(s) and s["auras.borderBuff"] == "custom" end) },
        { pick("Buff border glow", "auras.glowPart", GLOW_PARTS, function(s) return auraDaylight(s) and s["auras.borderBuff"] == "plain" end),
            pick("Glow color", "auras.glowColor", GLOW_COLORS, function(s) return auraDaylight(s) and glowOwn(s) end),
            color("Glow color 1", "auras.glowCustom", function(s) return auraDaylight(s) and glowCustom(s) end) },
        { color("Glow color 2", "auras.glowCustom2", function(s) return auraDaylight(s) and glowCustom2(s) end) },
    }

    -- The halo's and the purge color's controls only on a unit with buffs you can purge (the Target).

    if ns.PlayerAuras and ns.PlayerAuras.Halo(D.auraRules) then
        local at
        for i, row in ipairs(appearanceSpec) do
            if type(row) == "table" and row.halo then at = i end
        end
        table.insert(appearanceSpec, at + 1, { toggle("Dispel and purge halo", "auras.quietHalo", auraQuiet),
            opacity("Aura halo opacity", "auras.quietHaloAlpha", haloOn), amount("Aura halo size (px)", "auras.quietHaloPx", 0, 6, 1, nil, haloOn) })
        table.insert(appearanceSpec, at + 2, { toggle("Color buffs you can purge", "auras.paperPurge", auraPaper) })
    end
    for i = #body, 1, -1 do table.insert(appearanceSpec, 1, body[i]) end
    local appearance = rows(appearanceSpec)

    -- The frame's fade, with Daylight UI's labels (Fade.FIELDS) and its full-health and full-mana
    -- waits; Opacity applies in every mode, as on Daylight UI's own row.
    local visibilitySpec = {
        "Fade",
        {
            function(parent)
                local get, set = B.fadeBind("mode")
                return Controls.Dropdown(parent, { label = "Visible", choices = FADES, get = get, set = set, disabled = missing,
                    reset = B.fadeReset("mode") })
            end,
            function(parent)
                local get, set = B.fadeBind("opacity", 100)
                return Controls.Slider(parent, { label = "Opacity", min = 0, max = 100, step = 5, unit = "%", get = get, set = set,
                    keep = B.fadeKeep("opacity"), reset = B.fadeReset("opacity"), disabled = missing })
            end,
            fadeSlider("Faded opacity", "alpha", 0, 100, 5, 100),
        },
        { fadeCheck("Show on mouseover", "mouseover"), fadeCheck("Show with a target", "target"),
          fadeCheck("Only enemies", "targetEnemy", "target") },
        { fadeSlider("Delay", "delay", 0, 30, 0.5), fadeCheck("Only at full health", "fullHealth"),
          fadeCheck("Only at full mana", "fullMana") },
        "Power bar fade",
        { toggle("Power bar has its own fade", "powerOwnFade", free),
            function(parent)
                local get, set, reset = powerFade("mode")
                return Controls.Dropdown(parent, { label = "Power bar visible", choices = FADES, get = get, set = set,
                    reset = reset, disabled = function() return not ownFade() end })
            end,
            powerFadeSlider("Power bar opacity", "opacity", 0, 100, 5, 100) },
        { powerFadeSlider("Power bar faded opacity", "alpha", 0, 100, 5, 100), powerFadeSlider("Power bar delay", "delay", 0, 30, 0.5),
            powerFadeCheck("Power bar on mouseover", "mouseover") },
        { powerFadeCheck("Power bar with a target", "target"), powerFadeCheck("Power bar only enemies", "targetEnemy"),
            powerFadeCheck("Fade power bar when empty", "empty") },
        { powerFadeCheck("Fade power bar when full", "full") },
    }

    -- The Target's range fade asks a friendly target with a helpful spell (Player.FRIEND_SPELLS).
    if D.range then
        local function friendChoices()
            return Player.FriendChoices(Player.SpellKnown, Player.SpellName, Player.OwnClass(), st().rangeFriend)
        end
        table.insert(visibilitySpec, 5, "Range")
        table.insert(visibilitySpec, 6, { pick("Friendly range spell", "rangeFriend", friendChoices) })
    end
    local visibility = rows(visibilitySpec)

    -- == Settings Preview ==

    -- The fixture (unit contract 9 Text fixture's arrangement): health at 70%, mana at 60%, heals and
    -- absorbs, every status on. The name, class and level are the player's own (safe reads).
    WP.FIXTURE = {
        UnitHealth = 7000, UnitHealthMax = 10000, UnitPower = 6000, UnitPowerMax = 10000,
        UnitPowerType = function() return 0, "MANA" end, UnitGetIncomingHeals = 800, UnitGetTotalAbsorbs = 600,
        UnitIsConnected = true, UnitIsDeadOrGhost = false, UnitIsGhost = false, UnitIsFeignDeath = false,
        castCost = 0.1, -- the sample cast's cost, a share of the resource
        IsResting = true, UnitIsGroupLeader = true, UnitIsPVP = true, UnitIsPVPFreeForAll = false, combat = true,
        -- The portrait's class (Portrait.Token): the study's player, a Shaman (058-C-R2 pPlayer).
        portraitClass = "SHAMAN",
        UnitHealthPercent = function(_, _, curve)
            if type(curve) == "table" or type(curve) == "userdata" then
                if curve.Evaluate then return curve:Evaluate(0.7) end
                return nil
            end
            return 70
        end,
    }

    -- Another unit's preview: a friendly player of your class, or the ranked NPC the page starts with
    -- (WorkspacePreview.NPC).
    local WPv = ns.WorkspacePreview
    local first = D.rank and "npc" or nil
    if first then
        for k, v in pairs({ UnitIsPlayer = true, UnitExists = true, UnitName = "Brightward", UnitLastName = "Ashford", UnitLevel = 60,
            UnitClassification = "normal", UnitReaction = 5, UnitIsTapDenied = false,
            UnitClass = function() return WPv.ClassName(WPv.OwnClass()), WPv.OwnClass() end }) do
            WP.FIXTURE[k] = v
        end
        WP.FIXTURE.icons = ns.WorkspaceIcons.Sample({ marker = 8 })
        for k, v in pairs(ns.WorkspaceSignals.FIXTURE) do WP.FIXTURE[k] = v end
    end

    -- The preview's inputs (WorkspacePreview) give the health, and the class or the NPC picked.
    local bound = { class = true, type = first }
    WPv.Bind(WP.FIXTURE, bound)
    if first then ns.UnitSamples.Fixture(Units.Target, WP.FIXTURE, bound) end

    -- The class token of unit in the previews' samples: the fixture's class for the fixture's own unit, an NPC's
    -- its art's, else the player's own.
    local function classOf(unit)
        local fx = WP.FIXTURE
        if unit ~= D.unit then return WPv.OwnClass() end
        return fx.UnitClass and select(2, fx.UnitClass()) or first and fx.portraitClass or WPv.OwnClass()
    end
    local function friend() return first ~= nil and WPv.Friendly(first) end
    local function form() return WPv.Form(not first) end

    -- A preview lays out at its live frame's scale, and a part on a mover of its own at that mover's.
    local PT, PS = ns.PlayerTiming, ns.PlayerSwing
    local movers = { Player.KEY, D.rank and Units.KEY or Units.Target.key, D.powerMover, D.castMover or PT.MOVER }
    if not D.rank then
        movers[#movers + 1] = PS.MOVER
        for _, h in ipairs(PS.HANDS) do movers[#movers + 1] = h.mover end
    else
        movers[#movers + 1] = ns.TargetSignals.MOVER
    end

    -- The frame's settings as the page reads them: the live store once filled, else a detached
    -- copy (Player.Settings), so drawing the preview writes nothing.
    local function previewStore() return (Player.Settings()) end

    -- A preview instance in the world, laid out from the frame's settings at the frame's own size,
    -- shown smaller when it would not fit the world (D15): its draw(frame), and its getter. Its
    -- aura rows and combo points are samples of their own (WorkspaceUnitParts). o.combo: the points
    -- show whether they are on or not. o.portraits: the portrait's settings (Portrait.New). The Target's is
    -- sealed: it never reads the live target.
    local function previewOf(suffix, o)
        o = o or {}
        local preview
        local function make()
            if not preview then
                local UP, beside = ns.WorkspaceUnitParts, {}
                preview = Player.New({ key = Player.KEY .. suffix, unit = D.unit, store = previewStore, fixture = WP.FIXTURE,
                    sample = true, events = false, sealed = not D.player, shows = Player.KEY, beside = beside,
                    movers = movers, partScale = function(key) return preview.stage.Part(key) end,
                    scales = function() return preview.stage.Scales() end,
                    auras = UP.Auras(D, classOf, beside, friend), portraits = o.portraits })
                UP.Combo(preview, D.unit, classOf, form, beside, friend, o.combo)
            end
            return preview
        end
        return function(frame) ns.WorkspacePreview.DrawInstance(make(), frame) end, function() return preview end, make
    end

    -- WP.Sample() is the preview, made on first use: a swatch shows its colors while the setting follows the unit.
    local drawSpecimen
    drawSpecimen, WP.Preview, WP.Sample = previewOf(".preview")
    WP.DrawSpecimen, WP.PreviewOf = drawSpecimen, previewOf

    -- The Target's Combo points section has a preview of its own, so the points it always shows
    -- never move the other sections' frame.
    local drawCombo
    if D.unit == "target" then
        drawCombo, WP.ComboPreview = previewOf(".combopreview", { combo = true })

        -- Not raised: Health height (and other sliders that change the Target's own footprint)
        -- only finishes its resize on release, not every held step, once the Target can grow
        -- past native size (owner, 2026-12-31; test_live_drag_j, the build thread's slider
        -- budgets). The Target stays at native size until the live redraw is made to keep up.
    end

    return { pick = pick, toggle = toggle, color = color, amount = amount, opacity = opacity, general = general, layout = layout, content = content, appearance = appearance, visibility = visibility,
        icons = D.unit == "target" and rows(ns.WorkspaceIcons.Rows("target")) or nil,
        signals = D.unit == "target" and rows(ns.WorkspaceSignals.Rows({ color = color, amount = amount, opacity = opacity })) or nil, draw = drawSpecimen, drawCombo = drawCombo }
end

local pages = build(Units, WP)
local drawSpecimen = pages.draw

-- What each part of a unit's preview opens (WorkspaceReveal.lua). id: the unit's page.
local function placesOf(id)
    return {
        health = { page = id, section = "appearance", row = "V2 fill" },
        power = { page = id, section = "appearance", row = "Power strip" },
        rail = { page = id, section = "appearance", row = "Identity rail" },
        name = { page = id, section = "content", row = "Name" },
        cast = { page = id, section = "cast", row = "Cast bar" },
        portrait = { page = "portraits", section = id },
        buffs = { page = id, section = "layout", row = "Buffs" },
        debuffs = { page = id, section = "layout", row = "Debuffs" },
        combo = { page = "target", section = "combo", row = "Size and place" },
    }
end
local Theirs = ns.WorkspaceTheirs
WP.PLACES = placesOf("player")
WP.PLACES.swing = { page = "player", section = "swing", row = "Swing timer" }
WP.PARTS = Reveal.Unit(Reveal.One(WP.Preview), WP.PLACES)

-- Retail's class resources (UnitFrames Resources.lua): a card for each your class has, and skyriding's charges.
-- Where a row on the frame stands and what it takes its height from are PenUltimate UI's own.
local resources
if Daylight.Retail() then
    local PLACES = { { "beside", "Beside the power bar" }, { "power", "Under the power bar" },
        { "frame", "Under it, as wide as the frame" }, { "above", "Above the frame" } }

    -- The resource a row of Daylight UI's is for, and the setting's name in it.
    local function part(row) return (row.item.key or ""):match("^resources%.(%w+)%.(.+)$") end
    local function onFrame(id) return Daylight.Resources.OnFrame(id) and Units.StoodIn() == true end
    local function own(id, name) return (Units.Settings())["res." .. id .. "." .. name] end

    local function after(row)
        local id, name = part(row)
        local label = id and row.item.label:match("^(.*) position$")
        if name == "anchor" and label then
            local function stands() return Daylight.Resources.OnFrame(id) end
            local out = { pages.pick(label .. " place", "res." .. id .. ".place", function() return PLACES end, stands),
                pages.toggle(label .. " as tall as the power bar", "res." .. id .. ".match",
                    function() return stands() and own(id, "place") ~= "above" end) }
            if id == "mana" then out[3] = pages.toggle("Show extra mana bar at full mana", "res.mana.full", stands) end
            return out
        end
    end

    -- Daylight UI's side gives way to the place, and its height to the power bar's.
    local function shown(row)
        local id, name = part(row)
        if not id or not onFrame(id) then return true end
        if name == "side" then return false end
        return name ~= "height" or own(id, "place") == "above" or own(id, "match") ~= true
    end

    -- Daylight UI has a fade only for a row on its own, and PenUltimate UI fades one on its frame too.
    local function as(row)
        local id, name = part(row)
        if id and (name == "ownFade" or name:find("^fade%.")) and onFrame(id) then
            return { ["resources." .. id .. ".anchor"] = "free" }
        end
    end

    -- The fade rows carry the resource's name, since the swing timer has the same ones on this page.
    local labels = {}
    for _, kind in ipairs(Daylight.Resources.Kinds()) do
        for name, words in pairs({ opacity = "opacity", mode = "visible", alpha = "faded opacity", mouseover = "on mouseover", delay = "fade delay" }) do
            labels["resources." .. kind.id .. ".fade." .. name] = kind.label .. " " .. words
        end
    end

    -- The look the rows on the frame share.
    local function look(page)
        local parent, controls = page.child, {}
        local why = Daylight.PageMissing("UnitFrames.player")
        if why then return { { note = Controls.Note(parent, { text = why }) } } end
        local function on() return (Units.Settings())["res.look"] == true end
        for _, make in ipairs({
            pages.toggle("PenUltimate UI's line on class resources", "res.look"),
            pages.color("Class resource line color", "res.line", on), pages.opacity("Class resource line opacity", "res.lineAlpha", on),
            pages.amount("Class resource line size", "res.lineSize", 0, 6, 1, nil, on),
            pages.color("Class resource light color", "res.light", on), pages.opacity("Class resource light opacity", "res.lightAlpha", on),
            pages.amount("Class resource light height", "res.lightSize", 0, 100, 5, 100, on) }) do
            controls[#controls + 1] = make(parent)
        end
        return { { section = Controls.Section(parent, { title = "Look",
            note = "For every class resource on the frame. A resource with its own border keeps that border in place of the line." }) },
            { controls = controls } }
    end

    resources = { id = "resources", label = "Class resources",
        rows = Theirs.Rows(look, { { "UnitFrames.player", Theirs.REST, tab = "Resources", after = after, shown = shown, as = as, labels = labels } }),
        specimen = drawSpecimen, preview = { class = true, states = true, instance = WP.Preview, note = "unseen", parts = WP.PARTS } }
end

-- Sections without the one named skip on retail, where Daylight UI has nothing for it to set.
local function onRetailWithout(skip, sections)
    if not Daylight.Retail() then return sections end
    local out = {}
    for _, s in ipairs(sections) do if s.id ~= skip then out[#out + 1] = s end end
    return out
end

Workspace.AddModule({
    id = "player", label = "Player frame", subtitle = "PenUltimate UI's player frame in place of Daylight UI's",
    enabled = "player.enabled",
    switch = Workspace.ModuleSwitch("player.enabled", "PenUltimate UI player frame",
        "PenUltimate UI's player frame in place of Daylight UI's. Off gives Daylight UI's back as it was."),
    preview = { class = true, states = true, instance = WP.Preview, note = "player",
        parts = WP.PARTS },
    tabs = onRetailWithout("swing", {
        { id = "general", label = "General", rows = pages.general, specimen = drawSpecimen },
        { id = "layout", label = "Layout", rows = pages.layout, specimen = drawSpecimen },
        { id = "content", label = "Content", rows = pages.content, specimen = drawSpecimen },
        { id = "appearance", label = "Appearance", rows = pages.appearance, specimen = drawSpecimen, actions = WP.actions },
        { id = "visibility", label = "Visibility", rows = Theirs.Rows(pages.visibility, { { "fade", "Everywhere", only = { fadeOnFlight = true } } }), specimen = drawSpecimen },
        { id = "cast", label = "Cast bar", rows = ns.WorkspacePlayerTiming.cast, specimen = drawSpecimen,
            actions = ns.WorkspacePlayerTiming.actions(WP.ONLY.v2) },
        { id = "swing", label = "Swing timer", rows = ns.WorkspacePlayerTiming.swing, specimen = drawSpecimen },
        resources,
    }),
})

-- == The Target's pages (docs/tasks/p1-target.yaml) ==
--
-- The same builders on the target's instance: a facade over Player.Target that answers what the
-- Player module answers for the player frame, with the target's own tables. It has no swing
-- timer, so no Swing timer tab.

local function facade(inst)
    local t = Units.Tables(inst.description)
    return setmetatable({ KEY = inst.key, DEFAULTS = t.defaults, SETTINGS = t.settings, description = inst.description,
        Settings = inst.Settings, Store = inst.Store, Saved = inst.Saved, Set = inst.Set, Redraw = inst.Redraw, Reset = inst.Reset, ResetPart = inst.ResetPart, SetScale = inst.SetScale, Frame = inst.Frame,
        TextColors = inst.TextColors, SetFade = inst.SetFade, LevelColor = inst.LevelColor, LevelInk = inst.LevelInk, Rank = inst.Rank }, { __index = Units })
end

-- The focus's Cast bar tab builds on the same facade (WorkspaceFocus.lua).
WP.Facade = facade

WP.Target = { PLACES = placesOf("target") }
WP.Target.PLACES.rank = { page = "target", section = "appearance", row = "Crest" }
ns.WorkspaceIcons.Places("target", WP.Target.PLACES)
ns.WorkspaceSignals.Places(WP.Target.PLACES)
local targetFacade = facade(Units.Target)
local target = build(targetFacade, WP.Target)
WP.Target.facade = targetFacade
local targetTiming = ns.WorkspacePlayerTiming.Build(targetFacade)
WP.Target.timing = targetTiming

Workspace.AddModule({
    id = "target", label = "Target frame", subtitle = "PenUltimate UI's target frame in place of Daylight UI's",
    enabled = "target.enabled",
    switch = Workspace.ModuleSwitch("target.enabled", "PenUltimate UI target frame",
        "PenUltimate UI's target frame in place of Daylight UI's. Off gives Daylight UI's back as it was."),
    preview = { class = true, type = "npc", rank = true, states = true, instance = WP.Target.Preview, note = "frame",
        parts = Reveal.Unit(Reveal.One(WP.Target.Preview), WP.Target.PLACES) },
    tabs = onRetailWithout("combo", {
        { id = "general", label = "General", rows = target.general, specimen = target.draw },
        { id = "layout", label = "Layout", rows = target.layout, specimen = target.draw },
        { id = "content", label = "Content", rows = target.content, specimen = target.draw },
        { id = "appearance", label = "Appearance", rows = target.appearance, specimen = target.draw,
            actions = WP.Target.actions },
        { id = "visibility", label = "Visibility", rows = target.visibility, specimen = target.draw },
        { id = "cast", label = "Cast bar", rows = targetTiming.cast, specimen = target.draw,
            actions = targetTiming.actions(WP.ONLY.v2) },
        { id = "combo", label = "Combo points", rows = Theirs.Rows(ns.WorkspaceCombo.rows, { { "UnitFrames.extras", "Combo points",
            labels = { ["combo.enabled"] = "Combo points on a unit frame" } } }), specimen = target.drawCombo,
            preview = { class = true, type = "npc", rank = true, states = true, instance = WP.Target.ComboPreview, note = "points",
                parts = Reveal.Unit(Reveal.One(WP.Target.ComboPreview), WP.Target.PLACES) } },
        { id = "icons", label = "Icons", rows = target.icons, specimen = target.draw,
            preview = { class = true, type = "npc", rank = true, states = true, instance = WP.Target.Preview, note = "frame", lineup = "icons",
                parts = Reveal.Unit(Reveal.One(WP.Target.Preview), WP.Target.PLACES) } },
        { id = "signals", label = "Threat and damage", rows = target.signals, specimen = target.draw,
            preview = { class = true, type = "npc", rank = true, states = true, instance = WP.Target.Preview, note = "signals", lineup = "signals",
                parts = Reveal.Unit(Reveal.One(WP.Target.Preview), WP.Target.PLACES) } },
    }),
})
