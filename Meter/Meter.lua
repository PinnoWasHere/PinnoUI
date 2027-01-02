-- PenUltimate UI's damage and healing meters: one 009 panel per Daylight UI meter window, all
-- drawn by the same code. Daylight UI keeps counting (rows, modes, fights, breakdowns) and
-- runs the fade engine; PenUltimate UI owns the window's look, size, content and the settings the
-- owner placed with PenUltimate UI (docs/specs/meter-parity.md, settings sitting round 1), each
-- stored per window with PenUltimate UI's defaults.
--
-- Amounts and names can be secret in a fight: they go to the bars and font strings only,
-- never compared.

local _, ns = ...
if not ns.ready then return end

local Daylight, Panel, Style, Layout, Render, Construct = ns.Daylight, ns.Panel, ns.Style, ns.Layout, ns.Render, ns.Construct
local Geometry, Media = ns.Geometry, ns.Media

local Meter = {}
ns.Meter = Meter

Meter.TICK = 0.25         -- seconds between reads in a fight, as Daylight UI draws
Meter.RESET = "__reset"   -- the menu key that clears every fight (asks first)
Meter.REPORT = "__report" -- the menu key that opens the report

-- PenUltimate UI's own settings for one window. Sizes are px at local scale 1; panel lengths are
-- the approved 009 values, and the window size and rows are copied once from the Daylight UI
-- window on first use. Row content and visibility start as the approved 009 meter shows them
-- (owner: PenUltimate UI defaults, not Daylight UI's). Opacities and reach are 0-1 multipliers.
-- The meter's row styles: Full Chromatic is the curated one (Study 038 A, D10; the comic
-- look's row 26, gap 4, text 16, value 15, flat fill), Thin Track keeps its 22 and 2 with the
-- latest track 5, Full Row its 18 and 2; both keep name 11, value 10 (meter contract 4.3, C2)
-- and Porcelain. Untouched row sizes, text sizes and material follow the chosen style.
-- Panel.ROW_STYLES stays the threat window's.
local NINE = { textSize = 11, valueSize = 10, material = "Porcelain" }
Meter.ROW_STYLES = {
    chromatic = { rowHeight = 26, rowGap = 4, textSize = 16, valueSize = 15, material = "Flat" },
    thin = { rowHeight = Panel.ROW_STYLES.thin.rowHeight, rowGap = Panel.ROW_STYLES.thin.rowGap, trackHeight = 5,
        textSize = NINE.textSize, valueSize = NINE.valueSize, material = NINE.material },
    full = { rowHeight = Panel.ROW_STYLES.full.rowHeight, rowGap = Panel.ROW_STYLES.full.rowGap,
        textSize = NINE.textSize, valueSize = NINE.valueSize, material = NINE.material },
}

Meter.DEFAULTS = {
    w = ns.Geometry.ScreenPx(400), h = ns.Geometry.ScreenPx(275), header = 18, pad = 6, primaryV = 15, secondaryV = 10,
    -- The window: "rail" (the outlined body: class perimeter, shadow and its own header band, drawn
    -- through Render.Housing; the stored name stays) or "panel" (the 009 panel).
    windowStyle = "rail",
    rowStyle = "chromatic", rowHeight = 26, rowGap = 4, trackHeight = 5,
    textSize = 16, valueSize = 15, font = Style.TYPE.body.font, titleFont = Style.TYPE.title.font, titleSize = Style.TYPE.title.size,
    numberFont = Style.TYPE.numbers.font, outline = "OUTLINE", shadow = true, titleCase = "upper",
    shown = true,
    rank = true, showTotal = true, showRate = false, showShare = true, showMe = true, numbers = "short",
    inGroup = false, inCombat = false, inInstance = false, clickThrough = "off", wheel = true,
    material = "Flat", edge = 0, overall = 1, background = 0.8, support = 0.8, architecture = 1,
    reach = 0.4, secondaryReach = 0.192,
    -- Corner weights, whole physical px (Structural Weight Standard; ledger 1.9s item 10).
    cornerWeight = Construct.PANEL.weight, cornerWeight2 = Construct.PANEL.weight2,
    -- Colors (sitting round 2): bar "class" | "custom" | "gradient". The 009 row treatment applies
    -- to whichever bar color is chosen. Text color is Daylight UI's (Meter.NameStyle); the
    -- textColor and textCustom earlier builds stored stay in the store, unread (ledger 1.9ah item 3).
    barColor = "class", barCustom = Style.METER_COLORS.barCustom,
    barStops = { count = 2, colors = Style.METER_COLORS.stops },
    -- Totals: "totals" (Your Total and Group Share under the rows, Study 038 A), "readout"
    -- (Personal Readout under the header) or "band" (none: Standard Band); meter contract 4.2.
    headerStyle = "totals",
    -- Readout text sizes (meter contract 4.2): label, amount, share label, share.
    captionSize = 9, amountSize = 38, shareCaptionSize = 9, shareSize = 25,

    -- The readout's texts, and the line under them in physical px. The two in the accent follow the class (FOLLOW.computed).
    ["readoutLabel.color"] = Style.PANEL.accent, ["readoutLabel.alpha"] = 1,
    ["readoutTotal.color"] = Style.PANEL.text, ["readoutTotal.alpha"] = 1,
    ["readoutShareLabel.color"] = Style.READOUT.muted, ["readoutShareLabel.alpha"] = 1,
    ["readoutShare.color"] = Style.PANEL.text, ["readoutShare.alpha"] = 1,
    ["readoutLine.on"] = true, ["readoutLine.color"] = Style.PANEL.accent, ["readoutLine.alpha"] = Style.READOUT.separator,
    ["readoutLine.size"] = 2,

    fade = { mode = "never", opacity = 1, alpha = 0, mouseover = true, target = false, targetEnemy = false, delay = 4.5 },

    -- Full Chromatic rows: the row well and the fill's opacity. The fill switch and the row text's
    -- opacity reach every row style.
    ["well.on"] = true, ["well.color"] = Style.METER_CHROMATIC.well, ["well.alpha"] = Style.METER_CHROMATIC.wellAlpha,
    ["fill.on"] = true, ["fill.alpha"] = Style.METER_CHROMATIC.fill, ["rowText.alpha"] = 1,

    -- The rows' numbers. Daylight UI's class-colored names and numbers go over it.
    ["value.color"] = Style.PANEL.text,

    -- The header's title and fight label.
    ["title.color"] = Style.PANEL.text, ["title.alpha"] = 1, ["fight.color"] = Style.PANEL.dim, ["fight.alpha"] = 1,

    -- The fight's time, in the fight label's font and size.
    ["clock.on"] = true, ["clock.color"] = Style.PANEL.text, ["clock.alpha"] = 1,

    -- The rows' class icons: a share of the row's height, and px between icon and name at local scale 1.
    -- Daylight UI's own setting switches them (Meter.IconLook).
    ["icon.size"] = 1, ["icon.gap"] = 3, ["icon.alpha"] = 1,

    -- The outlined body's rule under the header, and the totals strip: its rule, labels and
    -- values. Sizes are px at local scale 1.
    ["headRule.on"] = true, ["headRule.color"] = Style.METER_RAIL.rule, ["headRule.alpha"] = 1, ["headRule.size"] = 1,
    ["totalsRule.on"] = true, ["totalsRule.color"] = Style.METER_RAIL.rule, ["totalsRule.alpha"] = 1,
    ["totalsRule.size"] = 1,
    ["totalsLabel.on"] = true, ["totalsLabel.color"] = Style.METER_RAIL.label, ["totalsLabel.alpha"] = 1,
    ["totalsLabel.size"] = 12, ["totalsShareLabel.size"] = 12,
    ["totalsValue.on"] = true, ["totalsValue.color"] = Style.METER_RAIL.value, ["totalsValue.alpha"] = 1,
    ["totalsValue.size"] = 17, ["totalsShare.size"] = 17,
}

-- The outlined body's settings (Panel.BODY_KEYS), with the construction's defaults; pad is the
-- window's padding. Shadow spread and offset keep the construction's values.
Meter.BODY_KEYS = Panel.BODY_KEYS
Panel.BodyDefaults(Meter.DEFAULTS)

-- Appearance keys stored only when the player sets them; untouched ones follow DEFAULTS
-- (ledger 1.9q). filled holds what earlier builds wrote into every store, for Layout.Migrate.
-- It stays as it is when a default changes. since names keys followed from a later schema
-- step. retired keys are removed from every store once (illumination: no window is lit,
-- owner 2026-12-07). Untouched row sizes follow the window's row style (styled).
Meter.FOLLOW = {
    keys = { "overall", "background", "support", "architecture", "edge",
        "rowStyle", "rowHeight", "rowGap", "material", "trackHeight", "textSize", "valueSize", "headerStyle",
        "captionSize", "amountSize", "shareCaptionSize", "shareSize",
        "primaryV", "secondaryV", "cornerWeight", "cornerWeight2", "header", "font", "titleFont", "numberFont", "titleSize" },
    filled = { overall = 1, background = 0.8, support = 0.8, architecture = 1, edge = 1, rowHeight = 18, rowGap = 2,
        material = "SoftRelief", primaryV = 15, secondaryV = 10, header = 18,
        font = Style.FILLED_FONTS.body, titleFont = Style.FILLED_FONTS.body, numberFont = Style.FILLED_FONTS.numbers,
        titleSize = 11 },
    since = { rowHeight = 3, rowGap = 3, material = 4, primaryV = 5, secondaryV = 5, header = 6,
        font = 8, titleFont = 8, numberFont = 8, titleSize = 13 },
    -- An untouched Header height reads the curated header at local scale 1, the height the
    -- window shows (Panel.HeaderSetting), so the control starts where the header is. The readout's
    -- YOUR TOTAL and the line under it take the class color, the words as they read on the panel.
    computed = { ["readoutLabel.color"] = function() return Style.AccentWords() end,
        ["readoutLine.color"] = function() return Style.Accent() end, header = function(st)
        local C = ns.Controls
        return Construct.HeaderHeight(nil, { header = Meter.DEFAULTS.header, titleSize = math.max(4, Meter.HeaderTextSize(st)),
            closeSize = C and math.max(4, C.CLOSE.glyph) or nil, weights = Meter.Weights(st) })
    end },
    retired = { "illumination" },
    styled = { key = "rowStyle", values = Meter.ROW_STYLES },
    -- A stored text size is the player's for the value too until the value size is set.
    inherits = { valueSize = "textSize" },
}

-- Global appearance (Links.lua): every window follows it by the same links.
Meter.FOLLOW.link, Meter.FOLLOW.linked = ns.Links.Stage("meter")
Panel.LinkSections("meter", Meter.BODY_KEYS, "")
ns.Links.Section("meter", "text", { "font", "numberFont", "titleFont", "outline", "shadow", "titleCase", "textSize",
    "valueSize", "titleSize", "rowText.alpha", "value.color", "title.color", "title.alpha", "fight.color", "fight.alpha",
    "totalsLabel.on", "totalsLabel.color", "totalsLabel.alpha", "totalsLabel.size", "totalsShareLabel.size",
    "totalsValue.on", "totalsValue.color", "totalsValue.alpha", "totalsValue.size", "totalsShare.size",
    "captionSize", "amountSize", "shareCaptionSize", "shareSize",
    "readoutLabel.color", "readoutLabel.alpha", "readoutTotal.color", "readoutTotal.alpha",
    "readoutShareLabel.color", "readoutShareLabel.alpha", "readoutShare.color", "readoutShare.alpha" })

-- The Study 038 looks' keys are stored only when set, as the keys above.
Meter.LOOK_KEYS = { "windowStyle", "well.on", "well.color", "well.alpha", "fill.on", "fill.alpha", "rowText.alpha",
    "value.color", "title.color", "title.alpha", "fight.color", "fight.alpha", "clock.on", "clock.color", "clock.alpha",
    "icon.size", "icon.gap", "icon.alpha",
    "headRule.on", "headRule.color", "headRule.alpha", "headRule.size",
    "totalsRule.on", "totalsRule.color", "totalsRule.alpha", "totalsRule.size",
    "totalsLabel.on", "totalsLabel.color", "totalsLabel.alpha", "totalsLabel.size", "totalsShareLabel.size",
    "totalsValue.on", "totalsValue.color", "totalsValue.alpha", "totalsValue.size", "totalsShare.size",
    "readoutLabel.color", "readoutLabel.alpha", "readoutTotal.color", "readoutTotal.alpha",
    "readoutShareLabel.color", "readoutShareLabel.alpha", "readoutShare.color", "readoutShare.alpha",
    "readoutLine.on", "readoutLine.color", "readoutLine.alpha", "readoutLine.size" }
for _, k in ipairs(Meter.LOOK_KEYS) do Meter.FOLLOW.keys[#Meter.FOLLOW.keys + 1] = k end
for _, k in ipairs(Meter.BODY_KEYS) do Meter.FOLLOW.keys[#Meter.FOLLOW.keys + 1] = k end
Meter.SIZE_KEYS = { "w", "h" }
Meter.CONTENT_KEYS = { "header", "pad", "rowHeight", "rowGap", "trackHeight", "textSize", "valueSize", "font", "titleFont", "titleSize",
    "numberFont", "outline", "shadow", "titleCase", "captionSize", "amountSize", "shareCaptionSize", "shareSize",
    "icon.size", "icon.gap" }
Meter.MIN_W, Meter.MAX_W, Meter.MAX_H = 120, 2400, 1600

-- Personal Readout (meter contract 4.2, C2:14): px at local scale 1 from the hairline's
-- bottom. The four text sizes are settings (curated 9, 38, 9, 25). The two captions share one
-- baseline and the two values share one baseline, set by the larger size on each line, so the
-- columns line up at any sizes. At the curated sizes the contract's amount baseline (48),
-- separator (54) and height (60) hold:
--   caption baseline = captionTop + max(caption, share caption)      (4 + 9 = 13)
--   value baseline   = caption baseline + valueGap + max(amount, share) (13 - 3 + 38 = 48)
--   separator        = value baseline + rule                          (48 + 6 = 54)
--   height           = separator + ruleEnd                           (54 + 6 = 60)
-- The line is physical px at any scale: what it has over linePx comes on top of the height.
Meter.READOUT = { captionTop = 4, valueGap = -3, rule = 6, ruleEnd = 6, linePx = 2 }

-- A readout's positions in px at local scale 1 from its settings st (Meter.READOUT).
function Meter.ReadoutGeometry(st)
    local R = Meter.READOUT
    local cap, amt = math.max(1, st.captionSize), math.max(1, st.amountSize)
    local scap, sh = math.max(1, st.shareCaptionSize), math.max(1, st.shareSize)
    local captions = R.captionTop + math.max(cap, scap)
    local values = captions + R.valueGap + math.max(amt, sh)
    local g = { caption = captions, shareCaption = captions, amount = values, share = values }
    g.separator = values + R.rule
    g.height = g.separator + R.ruleEnd
    g.sizes = { caption = cap, amount = amt, shareCaption = scap, share = sh }
    return g
end

-- A text's baseline sits this share of its size below its center: the contract's Full Row
-- text is centered on an 18 px row with its 11 px baseline at 13. Font strings anchor by their
-- box, so a baseline is placed through its center.
Meter.BASELINE_DROP = 4 / 11

Meter.HEADER_FADE = 0.18  -- seconds, the hover header's fade (meter contract 4.2)

-- Modes whose rows have a per-second number (Daylight UI's Meter.MODES rate flag).
Meter.RATE = { damage = true, dps = true, enemy = true, healing = true, hps = true, absorbs = true,
    taken = true, avoidable = true }

local SHAPES = { "%s", "%s (%s)", "%s (%s, %s)" }

local instances = {}      -- by Daylight UI window id
local ticker, events, handles
local busy = false        -- inside Apply or Off: our own holds and releases are not news
local live = false        -- Apply took the meters; Off gave them back

local function isSecret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

local function plainNumber(v) return type(v) == "number" and not isSecret(v) end

-- A name without its realm; a secret one is shown as it is.
local function shortName(name)
    if type(name) == "nil" then return "" end
    if isSecret(name) or type(name) ~= "string" then return name end
    local ambiguate = rawget(_G, "Ambiguate")
    return ambiguate and ambiguate(name, "short") or name
end

-- A number as the window's format says: short (12.3K) or full (12,345). Both game
-- formatters take secrets.
-- Short numbers: whole below a thousand, one decimal with K, M or B above. The client's
-- shortener does the rounding, so a secret rate needs no arithmetic here. Logic from Daylight
-- UI's InfoPanel Meter.lua (Meter.TIERS, Meter.Short).
local function tier(at, letter, sig, frac)
    return { breakpoint = at, abbreviation = letter, significandDivisor = sig, fractionDivisor = frac,
        abbreviationIsGlobal = false }
end
Meter.NUMBER_TIERS = { tier(1e9, "B", 1e8, 10), tier(1e6, "M", 1e5, 10), tier(1e3, "K", 100, 10),
    tier(1, "", 1, 1), tier(0, "", 1, 1) }

-- CreateAbbreviateConfig refuses a tier at 0; passed as breakpointData the list has no such
-- rule. If the client refuses the list, the tiers from 1 up as a config, made once.
local shortOptions, shortConfig = { breakpointData = Meter.NUMBER_TIERS }, nil
local function fallbackOptions()
    if type(shortConfig) == "nil" then
        shortConfig = false
        local make, tiers = rawget(_G, "CreateAbbreviateConfig"), {}
        for _, t in ipairs(Meter.NUMBER_TIERS) do
            if t.breakpoint >= 1 then tiers[#tiers + 1] = t end
        end
        if type(make) == "function" then
            local ok, c = Daylight.Guarded(make, tiers)
            if ok and c then shortConfig = { config = c } end
        end
    end
    return shortConfig or nil
end

local function number(st, n)
    if type(n) == "nil" then return "" end
    if plainNumber(n) then n = math.floor(n + 0.5) end
    if st.numbers == "full" then
        -- The second argument asks for a whole number: a secret rate is never "335.27".
        local ok, s = Daylight.Guarded(BreakUpLargeNumbers, n, true)
        if ok then return s end
        return BreakUpLargeNumbers(n)
    end
    if shortOptions then
        local ok, s = Daylight.Guarded(AbbreviateNumbers, n, shortOptions)
        if ok then return s end
        shortOptions = false
    end
    return AbbreviateNumbers(n, fallbackOptions())
end

Meter.ShortName, Meter.Number = shortName, number

local function setting(inst, key) return inst.store[key] end

-- The instance key of a Daylight UI window id. No dot: Daylight UI's settings paths (the fade
-- engine reads instances.<key>.fade) split on dots.
function Meter.Key(id) return "meter_" .. id end

-- == Settings ==

-- Where Daylight UI's window stands now, as a CENTER offset in UIParent units, or nil.
local function sourceHome(id)
    local f = Daylight.Meter.Window(id)
    local cx, cy
    if type(f) == "table" and f.GetCenter then cx, cy = f:GetCenter() end
    local ux, uy = UIParent:GetCenter()
    if not (plainNumber(cx) and plainNumber(cy) and plainNumber(ux) and plainNumber(uy)) then return nil end
    local r = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return { x = math.floor((cx * r - ux) + 0.5), y = math.floor((cy * r - uy) + 0.5) }
end

-- Row sizes and text sizes are not copied: first use takes the curated ones (docs/product.md 7.2).
-- The store's inherited is SIZED until its window takes a spot (settle), then true.
local SIZED = "size"
local function inherit(id, store)
    local k = Layout.PxPerUnit()
    local function n(key, fallback)
        local v = Daylight.Meter.Setting(id, key)
        return type(v) == "number" and v or fallback
    end
    local function changed(key) return Daylight.IsDefault("InfoPanel", Daylight.Meter.Path(id) .. "." .. key) == false end
    local d = Meter.DEFAULTS
    if changed("width") or changed("height") then
        store.w = math.floor(n("width", 207) * k + 0.5) + 2 * d.pad
        store.h = math.floor(n("height", 196) * k + 0.5) + Construct.PanelTop(nil, d) + d.pad
    end
    store.inherited = SIZED
end

-- home: the spot read before the stand-in, which may move Daylight UI's window.
local function settle(id, store, home)
    store.home = home or sourceHome(id) or store.home
    store.inherited = true
end

-- What first use does to a store's settings, new when none were saved.
local function prepare(store, new, id)
    -- The two-color gradient became a list of stops.
    if store.barFrom ~= nil and store.barStops == nil then
        local stops = {}
        for i, col in ipairs(Style.METER_COLORS.stops) do stops[i] = { col[1], col[2], col[3] } end
        stops[1], stops[2] = store.barFrom, store.barTo or stops[2]
        store.barStops = { count = 2, colors = stops }
        store.barFrom, store.barTo = nil, nil
    end
    -- The secondary reach was a share of the primary's; it is its own share of the width now.
    if store.secondary ~= nil and store.secondaryReach == nil then
        store.secondaryReach = (store.reach or Meter.DEFAULTS.reach) * store.secondary
        store.secondary = nil
    end
    if new then inherit(id, store) end
    return Layout.Fill(store, Meter.DEFAULTS, Meter.FOLLOW)
end

-- The instance's saved settings, made on first use: sizes copied once from Daylight UI's
-- window, never again. Earlier saves move over: "meter.<id>" keys and the first build's hold.
-- Main's hold from the first build (meter.meterPrior) moves over alone or beside an equal one;
-- beside a later false one it wins, since the later build saved the switch the first build's
-- hold had left off. Any other pair is kept and reported, never guessed. unmade: Settings makes it
-- while no window stands in, so the spot is left for the window to take when it does.
function Meter.Store(id, home, unmade)
    local db = ns.mod and ns.mod.db
    local old = type(db) == "table" and type(db.instances) == "table" and db.instances["meter." .. id]
    if type(old) == "table" and db.instances[Meter.Key(id)] == nil then
        db.instances[Meter.Key(id)], db.instances["meter." .. id] = old, nil
    end
    local store, new = Layout.Store(Meter.Key(id))
    if not store then return nil end
    prepare(store, new, id)
    if not unmade and store.inherited == SIZED then settle(id, store, home) end
    local first = id == "main" and type(db.meter) == "table" and db.meter or nil
    if first and first.meterPrior ~= nil then
        local a, b = first.meterPrior, store.meterPrior
        if b == nil or b == a or (a == true and b == false) then
            store.meterPrior, first.meterPrior = a, nil
        else
            store.priorReport = { reason = "ambiguous", first = a, later = b }
        end
    end
    return store
end

local draft = Layout.Drafts(prepare)

-- Window id's settings for the Settings page: its window's, else as its window would draw them once
-- made (Layout.Drafts), which saves nothing.
function Meter.Settings(id)
    local inst = Meter.Instance(id)
    if inst then return inst.store end
    local first = "meter." .. id
    return draft(not Layout.Peek(Meter.Key(id)) and Layout.Peek(first) and first or Meter.Key(id), id)
end

-- The saved table alone, or nil.
function Meter.Saved(id)
    local inst = Meter.Instance(id)
    return inst and inst.store or Layout.Peek(Meter.Key(id))
end

-- The table an edit goes into, made when none is saved.
function Meter.Edit(id)
    local inst = Meter.Instance(id)
    return inst and inst.store or Meter.Store(id, nil, true)
end

-- == Mode ==

function Meter.Mode(id)
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if w.id == id then return w.mode end
    end
end

function Meter.ModeName(key)
    for _, m in ipairs(Daylight.Meter.Modes()) do
        if m.key == key then return m.name end
    end
    return key or ""
end

-- A header menu in the kit's list look, under the header from x px, w px wide.
local function headerMenu(inst, hit, x, w, choices, get, set)
    local p = inst.p
    local y = p.band and p.band.top + p.band.h or Panel.Header(p)
    return ns.Controls.Menu(p.frame, { hit = hit, x = x, y = y, w = w, s = Layout.Scale(p.frame),
        font = p.o.font, choices = choices, get = get, set = set })
end

-- Reset asks first, as Daylight UI's reset button does.
local function askReset(inst)
    headerMenu(inst, inst.p.modeButton, inst.p.o.pad, math.max(140, inst.p.o.w / 2),
        function() return { { "yes", "Reset every fight" }, { "no", "Cancel" } } end, nil,
        function(v)
            if v == "yes" then Daylight.Meter.Reset() end
            Meter.Refresh()
        end)
end

-- The title's menu: every mode Daylight UI offers, then report and reset.
local function openModes(inst)
    local p = inst.p
    headerMenu(inst, p.modeButton, p.o.pad, math.max(140, p.o.w / 2), function()
        local out = {}
        for _, m in ipairs(Daylight.Meter.Modes()) do out[#out + 1] = { m.key, m.name } end
        out[#out + 1] = { Meter.REPORT, "Report" }
        out[#out + 1] = { Meter.RESET, "Reset all fights" }
        return out
    end, function() return Meter.Mode(inst.id) end, function(key)
        if key == Meter.RESET then return askReset(inst) end
        if key == Meter.REPORT then Daylight.Meter.Report(inst.id, p.frame) return end
        Daylight.Meter.SetMode(inst.id, key)
        Meter.Refresh()
    end)
end

-- The fight button's menu: Overall, Current and each earlier fight the game still has.
local function openFights(inst)
    local p = inst.p
    local w = math.max(160, math.floor(p.o.w * 0.6))
    headerMenu(inst, p.fightButton, p.o.w - p.o.pad - w, w, function()
        local out = {}
        for _, c in ipairs(Daylight.Meter.Fights(inst.id)) do out[#out + 1] = { c.key, c.text or c.label } end
        return out
    end, function()
        local c = Daylight.Meter.Fight(inst.id)
        return c and c.key
    end, function(key)
        for _, c in ipairs(Daylight.Meter.Fights(inst.id)) do
            if c.key == key then Daylight.Meter.PickFight(inst.id, c) end
        end
        Meter.Refresh()
    end)
end

-- The fight button's text: the short name of what the window shows.
local function fightLabel(inst)
    local c = Daylight.Meter.Fight(inst.id)
    if c and inst.store.titleCase ~= "upper" then

        -- Daylight UI's own labels for these two are capitals.

        if c.key == "overall" then return Daylight.Text("Overall") end
        if c.key == "current" then return Daylight.Text("Current") end
    end
    return c and (c.label or c.text) or ""
end

-- == Layout ==

-- A window's panel options at local scale s from its settings st: sizes in whole px, look,
-- row style (Panel.RowStyle).
function Meter.SizesFor(st, s)
    local px = function(k) return Layout.Px(st[k], s) end
    local o = {
        w = px("w"), h = px("h"), pad = px("pad"), primaryV = px("primaryV"),
        secondaryV = px("secondaryV"), rowHeight = math.max(1, px("rowHeight")), rowGap = px("rowGap"),
        textSize = math.max(4, px("textSize")), valueSize = math.max(4, px("valueSize")), font = st.font,
        preset = Construct.PANEL.preset,
        titleFont = st.titleFont, titleSize = math.max(4, px("titleSize")),
        numberFont = st.numberFont, outline = st.outline, shadow = st.shadow, titleCase = st.titleCase,
        material = st.material, edge = st.edge, reach = st.reach, secondaryReach = st.secondaryReach,
        -- false and the approved share, never nil: Panel.Configure skips nil values.
        weights = Meter.Weights(st), separation = Style.SEPARATION,
        background = st.background * st.overall, support = st.support * st.overall, overall = st.overall,
        architecture = st.architecture * st.overall, tone = "pure", rowFade = true,
    }
    o.header, o.headerRule = Panel.HeaderSetting(st, s, Meter.DEFAULTS)
    for k, v in pairs(Panel.RowStyle(st.rowStyle, s, st)) do o[k] = v end

    return Panel.RowLook(o, st, s)
end

-- Adds the class icons of window id's rows to its panel options o (Meter.SizesFor) at local scale s, by Daylight UI's
-- Bar icons setting. An icon at full size is as tall as the row, or as Thin Track's room above the track.
function Meter.IconLook(o, st, s, id)
    local icons = Daylight.Meter.Setting(id, "icons")
    o.badge = false
    if type(icons) ~= "string" or icons == "none" then return o end
    local box = o.rowStyle == "thin" and o.trackTop or o.rowHeight
    o.badge = { size = math.max(1, math.floor(box * st["icon.size"] + 0.5)), gap = Layout.Px(st["icon.gap"], s),
        alpha = st["icon.alpha"] * o.overall }
    return o
end

-- The header's title, px at local scale 1 (the header grows to it, Construct.HeaderHeight).
function Meter.HeaderTextSize(st)
    return st.titleSize
end

-- A window's corner weights for Construct.Weights: its primary and secondary settings in whole px.
function Meter.Weights(st)
    return {
        primary = math.max(1, math.floor((st.cornerWeight or Construct.PANEL.weight) + 0.5)),
        secondary = math.max(1, math.floor((st.cornerWeight2 or Construct.PANEL.weight2) + 0.5)),
    }
end

-- Every value in t, nested tables included, as text in key order.
local function flat(t, out)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = t[k]
        if v == nil then v = t[tonumber(k)] end
        out[#out + 1] = k
        if type(v) == "table" then
            out[#out + 1] = "{"
            flat(v, out)
            out[#out + 1] = "}"
        else
            out[#out + 1] = tostring(v)
        end
    end
    return out
end

-- The outline of text over bars of any color (the hover breakdown, the details window): the meter
-- window's Text outline, or Outline while that is None, since cream on a yellow bar cannot be read.
function Meter.BarOutline(st)
    return st.outline ~= "" and st.outline or "OUTLINE"
end

-- A text naming panel options o at local scale s and the font files their font keys name now.
-- The hover breakdown lays out again when it changes.
function Meter.LookKey(o, s)
    return table.concat(flat(o, { tostring(s), ns.Media.FontFile(o.font), ns.Media.FontFile(o.titleFont),
        ns.Media.FontFile(o.numberFont) }), ":")
end

-- A text naming what settings st draw a window's outlined body with (Panel.PaintBody).
function Meter.BodyKey(st)
    local t = { st.windowStyle, Style.Accent() }
    for _, list in ipairs({ Panel.BODY_KEYS, Panel.RULE_KEYS }) do
        for _, k in ipairs(list) do t[k] = st[k] end
    end
    return table.concat(flat(t, {}), ":")
end

local function contentSizes(inst)
    local s = Layout.Scale(inst.p.frame)
    return Meter.IconLook(Meter.SizesFor(inst.store, s), inst.store, s, inst.id)
end

-- == Personal Readout and the hover header ==

-- The readout's reserved height in px at local scale s, 0 for Standard Band (Panel's o.lead).
function Meter.ReadoutLead(st, s)
    if st.headerStyle ~= "readout" then return 0 end
    local over = st["readoutLine.on"] ~= false and math.max(0, st["readoutLine.size"] - Meter.READOUT.linePx) or 0
    return Layout.Px(Meter.ReadoutGeometry(st).height, s) + over
end

-- The readout's parts on panel p, made on first use: two captions, the amount, the share and
-- the separator's view. They sit on the panel's frame, so the content's clip never cuts them.
local function readoutParts(p)
    local r = p.readout
    if r then return r end
    local f = p.ink or p.frame
    r = { view = Render.NewView(f, { id = "readout", level = f:GetFrameLevel() + 4 }) }
    r.caption = Render.Text(f, "GameFontHighlightSmall", Style.PANEL.accent)
    r.caption:SetText("YOUR TOTAL")
    r.amount = Render.Text(f, "GameFontHighlightSmall", Style.PANEL.text)
    r.shareCaption = Render.Text(f, "GameFontHighlightSmall", Style.READOUT.muted)
    r.shareCaption:SetText("GROUP SHARE")
    r.share = Render.Text(f, "GameFontHighlightSmall", Style.PANEL.text)
    r.caption:SetJustifyH("LEFT")
    r.amount:SetJustifyH("LEFT")
    r.shareCaption:SetJustifyH("RIGHT")
    r.share:SetJustifyH("RIGHT")
    p.readout = r
    return r
end

-- Lays the readout out on panel p (options already configured) for settings st at local
-- scale s, from the configured header, padding and width; hides it unless it is the window's
-- header style. On the outlined body it sits under the body's rule (o.readoutTop).
function Meter.LayoutReadout(p, st, s)
    local on = st.headerStyle == "readout"
    local r = (on or p.readout) and readoutParts(p)
    if not r then return end
    for _, fs in ipairs({ r.caption, r.amount, r.shareCaption, r.share }) do fs:SetShown(on) end
    if not on then return Render.HideView(r.view) end
    local f, o, G = p.frame, p.o, Meter.ReadoutGeometry(st)
    local hairline = o.readoutTop or (Construct.PanelTop(o.preset, o) - o.pad)
    local ts = Panel.TextStyle(o)
    local function place(fs, part, key, font, right)
        local size = math.max(4, Layout.Px(G.sizes[part], s))
        Render.Font(fs, font, size, ts)
        Render.TextColor(fs, st[key .. ".color"], st[key .. ".alpha"] * (o.overall or 1))
        local center = hairline + Layout.Px(G[part], s) - math.floor(size * Meter.BASELINE_DROP + 0.5)
        fs:ClearAllPoints()
        if right then fs:SetPoint("RIGHT", f, "TOPRIGHT", -Geometry.Px(f, o.pad), -Geometry.Px(f, center))
        else fs:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, o.pad), -Geometry.Px(f, center)) end
    end
    place(r.caption, "caption", "readoutLabel", Style.TYPE.heading.font)
    place(r.amount, "amount", "readoutTotal", Style.TYPE.numbers.font)
    place(r.shareCaption, "shareCaption", "readoutShareLabel", Style.TYPE.heading.font, true)
    place(r.share, "share", "readoutShare", Style.TYPE.numbers.font, true)
    local list = Style.PanelContext({ readoutLine = st["readoutLine.color"] })
    local size = st["readoutLine.size"]
    if st["readoutLine.on"] ~= false and size > 0 then
        list[#list + 1] = { key = "separator", host = "readout", role = "accent", layer = "ARTWORK", sub = 0,
            x = o.pad, y = hairline + Layout.Px(G.separator, s), w = math.max(1, p.w - 2 * o.pad), h = size,
            alpha = st["readoutLine.alpha"] * (o.architecture or 1), tint = { a = "readoutLine" } }
    end
    Render.Execute(r.view, list)
end

-- Fills the readout from the window's rows. The own row is the one whose isMine is a plain
-- true. Its amount goes to SetText through the game's formatter, never compared or summed. The
-- share shows only while the own amount and every row's amount are plain and their sum is
-- above zero; otherwise the share and its caption both hide. With no own row the amount is
-- empty. The geometry never changes. Returns what it showed (tests, probes).
-- Your amount and share into font strings amount and share, the share's caption shown with it
-- (the readout's and the totals strip's rules, above).
local function drawOwn(st, rows, amount, share, shareCaption)
    local mine
    for _, row in ipairs(rows or {}) do
        if not isSecret(row.isMine) and row.isMine == true then mine = row break end
    end
    local text = ""
    if mine then text = number(st, mine.amount) end
    amount:SetText(text)
    local total = mine and plainNumber(mine.amount) and Meter.PlainTotal(rows) or nil
    local pct = total and total > 0 and mine.amount / total * 100 or nil
    if pct then share:SetFormattedText("%.1f%%", pct) else share:SetText("") end
    share:SetShown(pct ~= nil)
    shareCaption:SetShown(pct ~= nil)
    return { mine = mine ~= nil, share = pct ~= nil }
end

function Meter.DrawReadout(p, st, rows)
    local r = p.readout
    if not (r and st.headerStyle == "readout") then return nil end
    return drawOwn(st, rows, r.amount, r.share, r.shareCaption)
end

-- == Totals strip (Study 038 A) ==

-- Your Total and Group Share as separate fields under the rows: a rule, the two labels on one
-- baseline and the two values on one baseline under them, YOUR TOTAL at the left and GROUP
-- SHARE at the right, the strip resting on the window's bottom. Each line's baseline follows its
-- larger size. px at local scale 1 from the rule:
--   label baseline = labelTop + max(label sizes)          (2 + 9 = 11)
--   value baseline = label baseline + max(value sizes)    (11 + 13 = 24)
--   height         = value baseline + below               (24 + 12 = 36, to the window's bottom)
-- The rows end above before px over the rule. Texts sit x px in from the padding.
Meter.TOTALS = { labelTop = 2, below = 14, above = 3, x = 2 }

-- Each placement's four text sizes by part: the readout's and the strip's settings keys.
Meter.TOTAL_SIZES = {
    readout = { label = "captionSize", total = "amountSize", shareLabel = "shareCaptionSize", share = "shareSize" },
    totals = { label = "totalsLabel.size", total = "totalsValue.size", shareLabel = "totalsShareLabel.size",
        share = "totalsShare.size" },
}

function Meter.TotalsGeometry(st)
    local T, K = Meter.TOTALS, Meter.TOTAL_SIZES.totals
    local sz = {}
    for part, key in pairs(K) do sz[part] = math.max(1, st[key]) end
    local g = { label = T.labelTop + math.max(sz.label, sz.shareLabel) }
    g.value = g.label + math.max(sz.total, sz.share)
    g.height = g.value + T.below
    g.sizes = sz
    return g
end

-- The px the strip keeps free above the padding at local scale s (Panel's o.foot), 0 without it.
function Meter.TotalsFoot(st, s, pad)
    if st.headerStyle ~= "totals" then return 0 end
    return math.max(0, Layout.Px(Meter.TotalsGeometry(st).height + Meter.TOTALS.above, s) - (pad or 0))
end

local function totalsParts(p)
    local t = p.totals
    if t then return t end
    local f = p.ink or p.frame
    t = { view = Render.NewView(f, { id = "totals", level = f:GetFrameLevel() + 1 }) }
    t.label = Render.Text(f, "GameFontHighlightSmall", Style.METER_RAIL.label)
    t.label:SetText("YOUR TOTAL")
    t.amount = Render.Text(f, "GameFontHighlightSmall", Style.METER_RAIL.value)
    t.shareLabel = Render.Text(f, "GameFontHighlightSmall", Style.METER_RAIL.label)
    t.shareLabel:SetText("GROUP SHARE")
    t.share = Render.Text(f, "GameFontHighlightSmall", Style.METER_RAIL.value)
    t.label:SetJustifyH("LEFT")
    t.amount:SetJustifyH("LEFT")
    t.shareLabel:SetJustifyH("RIGHT")
    t.share:SetJustifyH("RIGHT")
    p.totals = t
    return t
end

-- Lays the totals strip out on panel p (options configured) for settings st at local scale s,
-- or hides it when the window's header style is another.
function Meter.LayoutTotals(p, st, s)
    local on = st.headerStyle == "totals"
    local t = (on or p.totals) and totalsParts(p)
    if not t then return end
    local labels, values = on and st["totalsLabel.on"] ~= false, on and st["totalsValue.on"] ~= false
    t.label:SetShown(labels)
    t.shareLabel:SetShown(labels)
    t.amount:SetShown(values)
    t.share:SetShown(values)
    if not on then return Render.HideView(t.view) end
    local f, o, G = p.frame, p.o, Meter.TotalsGeometry(st)
    local top = p.h - (o.reserve or 0) - Layout.Px(G.height, s)
    local x = o.pad + Layout.Px(Meter.TOTALS.x, s)
    local ts = Panel.TextStyle(o)
    local function place(fs, part, line, font, right)
        local size = math.max(4, Layout.Px(G.sizes[part], s))
        Render.Font(fs, font, size, ts)
        local key = line == "label" and "totalsLabel" or "totalsValue"
        Render.TextColor(fs, st[key .. ".color"], st[key .. ".alpha"] * (o.overall or 1))
        local center = top + Layout.Px(G[line], s) - math.floor(size * Meter.BASELINE_DROP + 0.5)
        fs:ClearAllPoints()
        if right then fs:SetPoint("RIGHT", f, "TOPRIGHT", -Geometry.Px(f, x), -Geometry.Px(f, center))
        else fs:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, center)) end
    end
    place(t.label, "label", "label", Style.TYPE.heading.font)
    place(t.amount, "total", "value", Style.TYPE.numbers.font)
    place(t.shareLabel, "shareLabel", "label", Style.TYPE.heading.font, true)
    place(t.share, "share", "value", Style.TYPE.numbers.font, true)
    local list = Style.PanelContext({ totalsRule = st["totalsRule.color"] })
    local size = Layout.Px(st["totalsRule.size"], s)
    if st["totalsRule.on"] ~= false and size > 0 then
        list[#list + 1] = { key = "rule", host = "totals", role = "accent", layer = "ARTWORK", sub = 0,
            x = o.pad, y = top, w = math.max(1, p.w - 2 * o.pad), h = size,
            alpha = st["totalsRule.alpha"] * (o.overall or 1), tint = { a = "totalsRule" } }
    end
    Render.Execute(t.view, list)
end

-- Fills the strip from the window's rows by the readout's rules (Meter.DrawReadout). A label or
-- value switched off stays hidden.
function Meter.DrawTotals(p, st, rows)
    local t = p.totals
    if not (t and st.headerStyle == "totals") then return nil end
    local shown = drawOwn(st, rows, t.amount, t.share, t.shareLabel)
    local labels, values = st["totalsLabel.on"] ~= false, st["totalsValue.on"] ~= false
    t.label:SetShown(labels)
    t.shareLabel:SetShown(labels and shown.share)
    t.amount:SetShown(values)
    t.share:SetShown(values and shown.share)
    return shown
end

-- == The outlined body (Study 038 A's body; D10) ==

-- The body and its header band are Panel's (Panel.BODY, BodyFrame, DrawBody), shared with the
-- threat window.
Meter.BODY = Panel.BODY

-- The outlined body's vertical layout at local scale s for settings st (Panel.BodyFrame), nil
-- for the panel.
function Meter.BodyFrame(st, s) return Panel.BodyFrame(st, s, Meter.DEFAULTS) end

-- Draws panel p's window for settings st at local scale s from its panel options o (Meter.SizesFor
-- with its size): the outlined body or the 009 panel, the title, the readout and the totals
-- strip. Returns the header band { top, h } in px from the top.
--
-- The outlined body is laid out no shorter than the header, the readout or totals and one whole
-- row (Meter.Bounds, the grip's minimum). The stored size is never rewritten.
function Meter.Shell(p, st, s, o)
    local g = Meter.BodyFrame(st, s)
    o.lead = Meter.ReadoutLead(st, s)
    o.foot = Meter.TotalsFoot(st, s, o.pad)
    o.readoutTop = g and (g.rule + g.ruleSize) or false
    if g then o.h = math.max(o.h, g.contentTop + o.lead + o.rowHeight + o.pad + o.foot) end

    -- Daylight UI places a window by its middle: an even size keeps its edges, and a window docked to it, on whole px.

    if o.live and not o.join then o.w, o.h = Geometry.Even(o.w), Geometry.Even(o.h) end

    -- A threat window docked below takes o.reserve px at the bottom: the rows and the totals strip
    -- stop above it, and the footprint stays.

    o.reserve = o.reserve or 0
    o.foot = o.foot + o.reserve
    local band = Panel.DrawBody(p, st, s, o, g)
    local edge = p.edge or 0
    local taken = o.closeSize and edge + ns.Controls.CloseTag(math.max(1, band.h - edge), s) or o.pad
    Panel.TitleTag(p, p.title, s, st["title.color"], st["title.alpha"], Panel.TitleRoom(p, s, o.pad + taken))
    Meter.LayoutReadout(p, st, s)
    Meter.LayoutTotals(p, st, s)
    return band
end

-- == The header's right end: the fight label, the fight's clock and the close control ==

-- Makes them on panel p. pick opens the fight menu and close closes the window.
function Meter.HeaderParts(p, pick, close)
    local b = CreateFrame("Button", nil, p.frame)
    b:SetFrameLevel(p.grip:GetFrameLevel() + 1)
    b.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.dim)
    b.text:SetWordWrap(false)
    b.clock = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.text)
    b.clock:SetPoint("RIGHT")
    b.clock:SetJustifyH("RIGHT")
    b:SetScript("OnClick", pick)
    p.fightButton = b
    p.closeCtl = ns.Controls.Close(p.frame, { run = close })
    p.close = p.closeCtl.frame
    p.close:SetFrameLevel(p.grip:GetFrameLevel() + 1)
end

-- The fight label and the clock are plain text beside the title, a little smaller.
Meter.FIGHT_SHARE = 15 / 19
local function fightPx(p) return math.max(4, math.floor(p.o.titleSize * Meter.FIGHT_SHARE + 0.5)) end

-- Lays them out in header band (Meter.Shell) for settings st at local scale s.
function Meter.LayoutHeader(p, st, s, band)
    local f, b = p.frame, p.fightButton
    p.closeRoom = p.closeCtl:Layout(f, band.h, p.edge or 0, s) + p.o.pad
    for part, fs in pairs({ fight = b.text, clock = b.clock }) do
        Render.Font(fs, p.o.font, fightPx(p))
        Render.TextColor(fs, st[part .. ".color"], st[part .. ".alpha"])
    end
    b:ClearAllPoints()
    b:SetPoint("RIGHT", f, "TOPRIGHT", -Geometry.Px(f, p.closeRoom), -Geometry.Px(f, band.h / 2))
    b:SetHeight(Geometry.Px(f, band.h))
    b.shown = nil
end

Meter.FIGHT_MIN = 4        -- the fight label is cut to no less than this many times its text size
Meter.HEADER_GAP = 4       -- px at least between the title, the fight label and the clock

local function widthOf(fs)
    local w = fs:GetStringWidth()
    return plainNumber(w) and w or 0
end

-- Writes the fight label and the fight's seconds (nil for none). The clock takes room from a long label only, and
-- hides where the title, the label and the close control leave it none. Nothing is written while both read the same.
function Meter.FillHeader(p, st, label, seconds)
    local b, f = p.fightButton, p.frame
    local time = ""
    if seconds and st["clock.on"] ~= false then
        time = string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
    end
    local key = tostring(p.titleRaw) .. "\n" .. label .. "\n" .. time
    if b.shown == key then return end
    b.shown = key

    b.text:SetWidth(0)
    b.text:SetText(label)
    local fight, clock, gap = widthOf(b.text), 0, 0
    if time ~= "" then

        -- Measured with every digit a 0, so the label stands still while the seconds run.

        b.clock:SetText((time:gsub("%d", "0")))
        clock = widthOf(b.clock)
        gap = Geometry.Px(f, math.max(Meter.HEADER_GAP, p.o.pad))
        local ends = Geometry.Px(f, p.closeRoom + p.o.pad)
        local room = Geometry.Px(f, p.w) - ends - widthOf(p.title) - 2 * gap - clock
        if room < math.min(fight, Meter.FIGHT_MIN * Geometry.Px(f, fightPx(p))) then
            time, clock, gap = "", 0, 0
        elseif room < fight then
            fight = room
            b.text:SetWidth(room)
        end
    end
    b.clock:SetText(time)
    b.clock:SetShown(time ~= "")
    b.text:ClearAllPoints()
    b.text:SetPoint("RIGHT", b, "RIGHT", -(clock + gap), 0)
    b:SetWidth(math.max(1, fight + gap + clock))
end

-- The hover header (Daylight UI's window header "hover", M39): the band's texts and controls
-- fade to Overall while the pointer is over the window or unlock is on, else to 0, over 180 ms
-- from the alpha they show (Daylight UI's fade driver); at once with motion off. The band, tint,
-- ledge, hairline, readout and rows never move or fade. "always" keeps them at Overall.
--
-- Invariant: the header's alpha is at most Overall at every moment. A fade runs only on a
-- header already drawn under the same Overall and motion setting, from an alpha at most Overall
-- to a target at most Overall. A new header, a changed Overall and a changed motion setting set
-- the target at once and end any running fade, so Daylight UI's driver never steps past it.
function Meter.HeaderHover(inst)
    local p = inst.p
    if not p then return end
    local hover = Daylight.Meter.Setting(inst.id, "header") == "hover"
    local shown = not hover or Layout.Unlocked() or p.frame:IsMouseOver()
    local overall = inst.store.overall
    local want = shown and overall or 0
    local motion = Daylight.MotionOn()
    if p.headerAlpha == want and p.headerOverall == overall and p.headerMotion == motion then return end
    local fade = motion and p.headerMotion == motion and p.headerOverall == overall and p.headerShown ~= shown
    p.headerAlpha, p.headerShown, p.headerOverall, p.headerMotion = want, shown, overall, motion
    for _, region in ipairs({ p.title, p.fightButton, p.close }) do
        if fade then Daylight.Fade(region, want, Meter.HEADER_FADE) else Daylight.FadeStop(region, want) end
    end
end

-- Listeners told after a window is laid out again or the windows are taken (the threat dock).
local listeners = {}
function Meter.Listen(fn) listeners[#listeners + 1] = fn end
local function changed()
    for _, fn in ipairs(listeners) do fn() end
end

-- Draws the window at its stored size and content sizes times its local scale.
function Meter.Layout(inst)
    local p = inst.p
    if not p then return end
    local o = contentSizes(inst)
    local s = Layout.Scale(p.frame)
    o.closeSize = p.closeCtl:GlyphPx(s)
    o.reserve, o.live = inst.reserve or 0, true
    local join = inst.join
    o.join = join and join.look or false
    if join then o.w, o.h = join.w, join.h end
    local band = Meter.Shell(p, inst.store, s, o)

    Meter.LayoutHeader(p, inst.store, s, band)
    p.modeButton:ClearAllPoints()
    p.modeButton:SetAllPoints(p.title)
    inst.grip.Place()
    if join then inst.grip:Hide() end
    Meter.ApplyMouse(inst)
    Meter.HeaderHover(inst)
    Meter.Draw(inst, true)
    changed()
end

-- The smallest window: header and one row; the largest, about a screen. px at local scale 1.
local function bounds(inst)
    local st = inst.store
    local hd, rule = Panel.HeaderSetting(st, 1, Meter.DEFAULTS)
    local g = Meter.BodyFrame(st, 1)
    local top = g and g.contentTop
        or Construct.PanelTop(nil, { header = hd, headerRule = rule, titleSize = Meter.HeaderTextSize(st), pad = st.pad })
    local minH = top + Meter.ReadoutLead(st, 1) + st.rowHeight + st.pad + Meter.TotalsFoot(st, 1, st.pad)
    return Meter.MIN_W, minH, Meter.MAX_W, Meter.MAX_H
end
Meter.Bounds = bounds

-- == Window ==

local function build(inst)
    local st = inst.store
    local p = Panel.New({ name = "PenUltimateUIMeter_" .. inst.id, title = "", preset = Construct.PANEL.preset, w = st.w, h = st.h,
        noDrag = true })
    inst.p = p
    local f = p.frame
    f:SetFrameStrata("MEDIUM")

    -- The title opens the mode menu.
    p.modeButton = CreateFrame("Button", nil, f)
    p.modeButton:SetFrameLevel(p.grip:GetFrameLevel() + 1)
    p.modeButton:SetScript("OnClick", function() openModes(inst) end)

    Meter.HeaderParts(p, function() openFights(inst) end, function() Meter.SetShown(inst.id, false) end)

    -- The hover header follows the pointer over the window and its own controls.
    for _, region in ipairs({ f, p.modeButton, p.fightButton, p.close }) do
        region:HookScript("OnEnter", function() Meter.HeaderHover(inst) end)
        region:HookScript("OnLeave", function() Meter.HeaderHover(inst) end)
    end

    -- The wheel scrolls the rows.
    p.content:EnableMouseWheel(true)
    p.content:SetScript("OnMouseWheel", function(_, delta)
        inst.offset = math.max(0, (inst.offset or 0) - delta)
        Meter.Draw(inst)
    end)

    Layout.Mover(f, "meter." .. inst.id, "PenUltimate UI meter", st.home)
    inst.grip = Layout.Grip(f, {
        mover = "meter." .. inst.id,
        bounds = function() return bounds(inst) end,
        onResize = function(w, h)
            inst.store.w, inst.store.h = w, h
            Meter.Layout(inst)
        end,
    })
    -- A window that hides takes its open breakdown with it.
    f:HookScript("OnHide", function()
        inst.hovered = nil
        ns.MeterHover.Hide(inst)
    end)
    Meter.Fade(inst)
end

-- The window's fade: PenUltimate UI's own fade settings (instances.<key>.fade), run by Daylight
-- UI's fade engine.
function Meter.Fade(inst)
    Daylight.RegisterFade({ key = Meter.Key(inst.id), scope = "PenUltimateUI", path = "instances." .. Meter.Key(inst.id) .. ".fade",
        frames = function() return live and inst.p and inst.p.frame:IsShown() and { inst.p.frame } or {} end }, "InfoPanel.meter")
end

-- Mouse as Daylight UI's click-through setting says (off, combat, always); never in unlock.
function Meter.ApplyMouse(inst)
    local p = inst.p
    local mode = setting(inst, "clickThrough")
    local through = not Layout.Unlocked() and (mode == "always" or (mode == "combat" and InCombatLockdown()))
    p.frame:EnableMouse(not through)
    p.modeButton:EnableMouse(not through)
    p.fightButton:EnableMouse(not through)
    p.close:EnableMouse(not through)
    p.content:EnableMouseWheel(not through and inst.store.wheel ~= false)
    for _, r in ipairs(p.rows) do r.bar:EnableMouse(not through) end
end

local function threatMode(inst) return Meter.Mode(inst.id) == "threat" end

-- A row does what Daylight UI's rows do: hover shows the player's breakdown beside it, a
-- click opens their details window, a Shift-click reports their spells. Not in threat mode.
local function wireRow(inst, i)
    local r = Panel.Row(inst.p, i)
    if r.wired then return r end
    r.wired = true
    r.bar.name = r.name
    r.bar:EnableMouse(true)
    r.bar:SetScript("OnEnter", function()
        Meter.HeaderHover(inst)
        if not r.rank or threatMode(inst) then return end
        inst.hovered = r
        ns.MeterHover.Show(inst, r)
    end)
    r.bar:SetScript("OnLeave", function()
        Meter.HeaderHover(inst)
        if inst.hovered == r then inst.hovered = nil end
        ns.MeterHover.Hide()
    end)
    r.bar:SetScript("OnMouseUp", function(_, button)
        if not r.rank or threatMode(inst) or not (button == "LeftButton" or button == "RightButton") then return end
        if IsShiftKeyDown() then
            Daylight.Meter.Report(inst.id, inst.p.frame, r.rank)
        else
            ns.MeterDetails.Open(inst, r.rank, r.bar)
        end
    end)
    return r
end

-- A row's value as SetFormattedText arguments: per second, total, share, as the window's
-- settings st pick (the shapes Daylight UI's rows use).
function Meter.ValueText(st, row, mode, total)
    local pieces = {}
    if Meter.RATE[mode] and st.showRate ~= false and type(row.perSecond) ~= "nil" then
        pieces[#pieces + 1] = number(st, row.perSecond)
    end
    if st.showTotal ~= false then pieces[#pieces + 1] = number(st, row.amount) end
    if st.showShare ~= false and total and plainNumber(row.amount) and total > 0 then
        pieces[#pieces + 1] = math.floor(100 * row.amount / total + 0.5) .. "%"
    end
    if #pieces == 0 then pieces[1] = number(st, row.amount) end
    return SHAPES[#pieces], pieces[1], pieces[2], pieces[3]
end

-- == Name color: Daylight UI's (ledger 1.9ah item 3, 1.9ai item 2) ==

-- Daylight UI's name color settings for window id ("main", a player-made window's id or
-- "threat"), read through public calls and kept until a Daylight UI setting changes:
-- classText (meter windows: names and values in the class color), byClass (nameColorBy
-- "class": names in the class color) and color (the saved nameColor, drawn as Daylight UI
-- draws it, white included). A nameColor that cannot be read leaves the 009 text. Nothing is
-- ever written. A redraw on Daylight UI's SettingChanged forgets them first
-- (Meter.ForgetNameStyles).
local nameStyles = {}

function Meter.ForgetNameStyles() wipe(nameStyles) end

function Meter.NameStyle(id)
    id = id or "main"
    local s = nameStyles[id]
    if s then return s end
    local base = Daylight.Meter.Path(id)
    s = { classText = id ~= "threat" and Daylight.Setting("InfoPanel", base .. ".classText") == true,
        byClass = Daylight.Setting("InfoPanel", base .. ".nameColorBy") == "class" }
    if not s.byClass then
        local c = Daylight.Setting("InfoPanel", base .. ".nameColor")
        if type(c) == "table" then s.color = { c[1], c[2], c[3] } end
    end
    nameStyles[id] = s
    return s
end

-- A row's name and value colors for window id and class token (nil: the 009 text).
function Meter.TextColors(id, class)
    local s = Meter.NameStyle(id)
    if s.classText then
        local c = Style.ClassTextColor(class)
        return c, c
    end
    if s.byClass then return Style.ClassTextColor(class), nil end
    return s.color, nil
end

-- A row's bar color, gradient stops (two to five, or nil), name color and value color (nil:
-- the 009 text), from the window's color settings st, its Daylight UI id (Meter.TextColors;
-- nil leaves the text as the 009 text) and the row's class token.
function Meter.RowColors(st, class, id)
    local cls = Style.ClassColor(class)
    local c, c2
    if st.barColor == "custom" then c = st.barCustom
    elseif st.barColor == "gradient" and type(st.barStops) == "table" then
        local g = st.barStops
        c2 = {}
        for i = 1, math.max(2, math.min(5, g.count or 2)) do c2[i] = g.colors[i] end
        c = c2[1]
    elseif st.rowStyle == "chromatic" and Style.MaterialPair("class", class) then

        -- Full Chromatic runs the class pair (Study 028) along the fill; a class with no pair, or a
        -- secret one, draws its class color flat.

        local pair = Style.MaterialPair("class", class)
        c, c2 = pair[1], { pair[1], pair[2] }
    else c = cls end
    local tc, vc
    if id then tc, vc = Meter.TextColors(id, class) end
    return c, c2, tc, vc
end

-- Writes row's name into font string fs, ranked when the window's settings say so.
function Meter.NameText(fs, st, rank, name)
    if st.rank == true then fs:SetFormattedText("%d. %s", rank, shortName(name))
    else fs:SetText(shortName(name)) end
end

-- Shows the symbol of a player's spec on row i, or of class token class while the spec is not known. who: their GUID or a spec's id.
-- Looked up when either changes or the row was laid out.
function Meter.RowIcon(p, i, class, who)
    local badge = p.o.badge
    if not badge then return end
    if isSecret(class) then class = nil end
    local r, spec = Panel.Row(p, i), ns.ClassSpecs.Of(class, who)
    if class and r.badge and r.badgeOf == class and r.badgeSpec == spec then return end
    local was = r.badge and r.badge:IsVisible() and r.badgeOf ~= nil
    local file, left, right, top, bottom = Media.ClassSymbol(class, badge.size, spec)
    Panel.RowBadge(p, i, file, left, right, top, bottom)
    if file then ns.ClassSpecs.Turn(r.badge, class, spec, was, badge.alpha, file, left, right, top, bottom) end
    r.badgeOf, r.badgeSpec = class, spec
end

-- The plain sum of every row, or nil while any amount is secret.
local function plainTotal(rows)
    local t = 0
    for _, r in ipairs(rows) do
        if not plainNumber(r.amount) then return nil end
        t = t + r.amount
    end
    return t
end
Meter.PlainTotal = plainTotal

-- Which rows show: from the scroll offset, as many as fit; with "always show me", your row
-- takes the last slot when it would be out of view.
local function visible(inst, rows, fit)
    local n = #rows
    local offset = math.max(0, math.min(inst.offset or 0, n - fit))
    inst.offset = offset
    local list = {}
    for i = offset + 1, math.min(n, offset + fit) do list[#list + 1] = i end
    if setting(inst, "showMe") ~= false and #list == fit and fit > 0 then
        local shown = false
        for _, i in ipairs(list) do if rows[i].isMine == true then shown = true end end
        if not shown then
            for i, r in ipairs(rows) do
                if r.isMine == true then list[#list] = i break end
            end
        end
    end
    -- One more row past the last whole one, cut by the window's edge (as Daylight UI shows).
    local nextRow = offset + fit + 1
    if rows[nextRow] then list[#list + 1] = nextRow end
    return list
end

-- Who row's icon is for. hidden: the specs of rows whose player the game hides.
local function rowWho(row, hidden)
    if row.isMine == true then return "player" end
    if not ns.ClassSpecs.IsHidden(row) then return row.guid end
    return hidden and not isSecret(row.class) and row.class and hidden[row.class] or nil
end

-- Reads the window's rows and draws the ones that fit.
local function drawRows(inst)
    local p = inst.p
    local mode = Meter.Mode(inst.id)
    Panel.SetTitle(p, Meter.ModeName(mode))
    Meter.FillHeader(p, inst.store, fightLabel(inst), Daylight.Meter.Seconds(inst.id))
    local rows = Daylight.Meter.Rows(inst.id) or {}
    local list = visible(inst, rows, Panel.RowsThatFit(p))
    p.partial = #list > Panel.RowsThatFit(p)
    local hidden = p.o.badge and ns.ClassSpecs.OfHidden(rows, mode)
    local top = rows[1] and rows[1].amount
    local total = setting(inst, "showShare") ~= false and plainTotal(rows) or nil
    for slot, i in ipairs(list) do
        local row = rows[i]
        local r = wireRow(inst, slot)
        r.rank, r.row = row.rank or i, row
        local c, stops, tc, vc = Meter.RowColors(inst.store, row.class, inst.id)
        Panel.SetRow(p, slot, row.amount, top, nil, nil, c, stops, tc, vc or inst.store["value.color"])
        Meter.RowIcon(p, slot, row.class, rowWho(row, hidden))
        Meter.NameText(r.name, inst.store, r.rank, row.name)
        r.value:SetFormattedText(Meter.ValueText(inst.store, row, mode, total))
    end
    Panel.HideRowsFrom(p, #list)
    Meter.DrawReadout(p, inst.store, rows)
    Meter.DrawTotals(p, inst.store, rows)
    -- The open breakdown follows its row's player, and goes with its row.
    if inst.hovered then
        if inst.hovered.bar:IsShown() and not inst.hovered.leaving and not threatMode(inst) then ns.MeterHover.Refresh(inst)
        else inst.hovered = nil; ns.MeterHover.Hide() end
    end
end

-- Draws the window from the fight as it is now. laid: it was just laid out. Its details go on
-- following it while it is closed.
function Meter.Draw(inst, laid)
    if not inst.p then return end
    if inst.p.frame:IsShown() then drawRows(inst) end
    ns.MeterDetails.Changed(inst, laid)
end

function Meter.Refresh()
    for _, inst in pairs(instances) do
        if inst.p then Meter.Draw(inst) end
    end
end

-- == Visibility ==

-- Daylight UI's show rules for the window: only in a group, in combat, in an instance.
function Meter.Rules(inst)
    if setting(inst, "inGroup") == true and not IsInGroup() then return false end
    if setting(inst, "inCombat") == true and not InCombatLockdown() then return false end
    if setting(inst, "inInstance") == true and not IsInInstance() then return false end
    return true
end

local function showWanted(inst, wanted)
    return wanted and inst.held and inst.store.shown ~= false and (Meter.Rules(inst) or Layout.Unlocked())
end

-- After opt-out or global disable every window stays hidden, whatever a setting says.
local function updateShown()
    local wanted = Meter.Wanted()
    for _, inst in pairs(instances) do
        if inst.p then
            ns.Passage.Frame(inst.p.frame, showWanted(inst, wanted) == true)
            Meter.HeaderHover(inst)
            -- A window closed with its own button keeps no handle in unlock mode either.
            -- One in a joined window has the joined window's place.
            Layout.Active("meter." .. inst.id, wanted and inst.held and inst.store.shown ~= false and not inst.join)
            Meter.ApplyMouse(inst)
            Meter.Draw(inst)
        end
    end
end

-- == Lifecycle ==

local function stopTicker()
    if ticker then ticker:Cancel() end
    ticker = nil
end

local function startTicker()
    if ticker then return end
    local any = false
    for _, inst in pairs(instances) do if inst.held then any = true end end
    if not any then return end
    ticker = C_Timer.NewTicker(Meter.TICK, Meter.Refresh)
end

local GAME_EVENTS = { "DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_COMBAT_SESSION_UPDATED",
    "DAMAGE_METER_RESET", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE",
    "PLAYER_ENTERING_WORLD" }

local function listen()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(_, e)
            if e == "PLAYER_REGEN_DISABLED" then startTicker()
            elseif e == "PLAYER_REGEN_ENABLED" then stopTicker() end
            if e == "DAMAGE_METER_CURRENT_SESSION_UPDATED" or e == "DAMAGE_METER_COMBAT_SESSION_UPDATED"
                or e == "DAMAGE_METER_RESET" then
                Meter.Refresh()
            elseif e == "PLAYER_ENTERING_WORLD" then
                -- Daylight UI's windows may come up after PenUltimate UI's module: take them now.
                Meter.Apply()
            else
                updateShown()
            end
        end)
    end
    for _, e in ipairs(GAME_EVENTS) do events:RegisterEvent(e) end
    if not handles and ns.me and ns.me.On then
        handles = {}
        for _, e in ipairs({ "MeterFightEnded", "MeterReset" }) do
            handles[#handles + 1] = ns.me.On(e, function() Meter.Refresh() end)
        end
        handles[#handles + 1] = ns.me.On("SettingChanged", function(scope, path)
            -- A window made, removed or switched on in Daylight UI.
            -- Opt-out teardown belongs to the module callback, never to Daylight UI's own put-back.
            if not Meter.Wanted() then return end
            if scope == "InfoPanel" then Meter.ForgetNameStyles() end
            if scope == "InfoPanel" and type(path) == "string" and (path:find("%.classText$") or path:find("%.nameColor$")
                or path:find("%.nameColorBy$")) then
                Meter.Refresh()
            end
            if scope == "InfoPanel" and (path == "meters.order" or (type(path) == "string" and path:find("%.enabled$"))) then
                Meter.Apply()
            elseif scope == "InfoPanel" and type(path) == "string" and path:find("%.header$") then
                for _, inst in pairs(instances) do Meter.HeaderHover(inst) end
            elseif scope == "InfoPanel" and type(path) == "string" and path:find("%.icons$") then
                Meter.RedrawAll()
            end
        end)
        handles[#handles + 1] = ns.me.On("UnlockChanged", function() updateShown() end)
    end
    if InCombatLockdown() then startTicker() end
end

local function unlisten()
    if events then events:UnregisterAllEvents() end
    stopTicker()
    if handles and ns.API.Off then
        for _, h in ipairs(handles) do ns.API.Off(h) end
    end
    handles = nil
end

-- Whether PenUltimate UI owns the meters now: PenUltimate UI on, its meter module on, the source
-- reachable.
function Meter.Wanted()
    return ns.ModuleOn("meter") and Daylight.Available("meter")
end

-- Holds earlier builds saved in the active profile, given back before anything is stood in.
local function migrate()
    local db = ns.mod and ns.mod.db
    if type(db) ~= "table" then return end
    local list = type(db.instances) == "table" and db.instances or {}
    local function saved(t) return type(t) == "table" and t.meterPrior ~= nil end
    for _, w in ipairs(Daylight.Meter.Windows()) do
        local id = w.id
        if w.kind == "meter" and (saved(list[Meter.Key(id)]) or saved(list["meter." .. id])
            or (id == "main" and saved(db.meter))) then
            Daylight.Meter.RestorePrior(id, Meter.Store(id))
        end
    end
end

-- The Daylight UI meter windows PenUltimate UI may draw: every "meter" kind window the player has
-- on, and those PenUltimate UI holds. A window whose earlier hold is unresolved stays Daylight UI's.
local function windowIds()
    local ids = {}
    local list = ns.mod and type(ns.mod.db.instances) == "table" and ns.mod.db.instances or {}
    for _, w in ipairs(Daylight.Meter.Windows()) do
        local saved = list[Meter.Key(w.id)]
        local unresolved = type(saved) == "table" and saved.meterPrior ~= nil
        if w.kind == "meter" and not unresolved
            and (Daylight.Meter.Held(w.id) or Daylight.Meter.Setting(w.id, "enabled") ~= false) then
            ids[#ids + 1] = w.id
        end
    end
    return ids
end

-- A window PenUltimate UI does not hold: hidden, unwatched, no mover handle.
local function rest(inst)
    inst.held = false
    ns.MeterDetails.MeterGone(inst.id)
    if inst.p then
        ns.Passage.End(inst.p.frame)
        inst.p.frame:Hide()
    end
    Layout.Unwatch(inst.watch)
    inst.watch = nil
    Layout.Active("meter." .. inst.id, false)
end

local retired = {}        -- by id: a removed window's frame and mover, kept for reuse

-- Takes the meters or gives them back, as the settings say. A window shows only while
-- PenUltimate UI stands in for Daylight UI's (Daylight.Take "meter:<id>").
function Meter.Apply()
    if busy then return end
    busy = true
    migrate()
    busy = false
    if not Meter.Wanted() then return Meter.Off() end
    busy = true
    -- A window Daylight UI removed: its PenUltimate UI window and settings go too. Only while the
    -- list is readable (it always holds main), so a window list not up yet removes nothing.
    local known = {}
    for _, w in ipairs(Daylight.Meter.Windows()) do known[w.id] = true end
    if known.main then
        for id, inst in pairs(instances) do
            if not known[id] then Meter.Forget(id, inst) end
        end
    end
    for _, id in ipairs(windowIds()) do
        local saved = ns.mod and type(ns.mod.db.instances) == "table" and ns.mod.db.instances[Meter.Key(id)]
        local home = not instances[id] and (not saved or saved.inherited == SIZED) and sourceHome(id) or nil
        local held = Daylight.Take("meter:" .. id, function()
            if instances[id] then rest(instances[id]) end
        end)
        local inst = instances[id]
        if held and not inst then
            inst = retired[id] or { id = id }
            retired[id], instances[id] = nil, inst
            inst.store = Meter.Store(id, home)
            if not inst.p then build(inst) end
        end
        if inst and held then
            inst.held = true
            if not inst.watch then
                inst.watch = Layout.Watch("meter." .. id, function() if inst.p then Meter.Layout(inst) end end)
            end
            Meter.Layout(inst)
        elseif inst then
            rest(inst)
        end
    end
    busy = false
    live = true
    listen()
    updateShown()
    changed()
end

-- Drops the PenUltimate UI window for a Daylight UI window that no longer exists. Its frame and
-- mover are kept, unused, for the same id coming back (a mover key registers once).
function Meter.Forget(id, inst)
    ns.MeterDetails.MeterGone(id)
    Daylight.Give("meter:" .. id)
    rest(inst)
    instances[id], retired[id] = nil, inst
    local db = ns.mod and ns.mod.db
    if type(db) == "table" and type(db.instances) == "table" then db.instances[Meter.Key(id)] = nil end
end

-- A window the player removed in Settings while the meters are off: its settings go too. While they
-- are on, Meter.Apply does it.
function Meter.Removed(id)
    if Meter.Wanted() then return end
    if instances[id] then Meter.Forget(id, instances[id]) else Layout.Drop(Meter.Key(id)) end
end

-- Removes the windows and their updates and gives Daylight UI its meters back at once.
function Meter.Off()
    if busy then return end
    busy = true
    live = false
    unlisten()
    ns.MeterHover.Hide()
    ns.MeterDetails.Close()
    for id, inst in pairs(instances) do
        Daylight.Give("meter:" .. id)
        rest(inst)
    end

    -- A window that yielded before PenUltimate UI built it has no instance; its yield ends too.

    for _, id in ipairs(windowIds()) do Daylight.Give("meter:" .. id) end
    busy = false
end

-- The close button and the options button: a window hides, the meter stays PenUltimate UI's.
-- While the meters are off the choice is only stored.
function Meter.SetShown(id, on)
    local store = Meter.Edit(id)
    if not store then return end
    store.shown = on == true
    if Meter.Wanted() then updateShown() end
end

-- Shows every hidden window again.
function Meter.ShowAll()
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if w.kind == "meter" and Meter.Settings(w.id).shown == false then Meter.SetShown(w.id, true) end
    end
end

-- Puts one group of a window's settings back: "size", "content", "position" or "scale".
function Meter.ResetPart(id, part)
    local key = Layout.MoverKey("meter." .. id)
    if part == "size" then
        local store = Meter.Edit(id)
        if store then Layout.Reset(store, Meter.DEFAULTS, Meter.SIZE_KEYS) end
    elseif part == "content" then
        local store = Meter.Edit(id)
        if store then Layout.Reset(store, Meter.DEFAULTS, Meter.CONTENT_KEYS) end
    elseif part == "position" then
        Daylight.Mover.ResetPosition(key)
    elseif part == "scale" then
        Daylight.Mover.SetPieceScale(key, 1)
    end
    if instances[id] and Meter.Wanted() then Meter.Layout(instances[id]) end
end

-- Sets one of a window's PenUltimate UI settings (px at scale 1, a font key) and redraws. While the
-- meters are off the value is only stored, for the next Apply. False when it cannot be stored.
function Meter.Set(id, key, value)
    local store = Meter.Edit(id)
    if not store then return false end
    store[key] = value
    Meter.Redraw(id)
end

-- Draws window id's stored settings again. Every setting lays it out.
function Meter.Redraw(id)
    local inst = instances[id]
    if not inst or not Meter.Wanted() then return end
    Meter.Layout(inst)
    updateShown()
end

function Meter.RedrawAll() for id in pairs(instances) do Meter.Redraw(id) end end

-- A global value the windows follow (Links.lua): each window that follows it draws again.
ns.Links.REDRAW.meter = function(k, force)
    local drew = false
    for id, inst in pairs(instances) do
        if force or ns.Links.Follows("meter", inst.store, k) then
            Meter.Redraw(id)
            drew = true
        end
    end
    return drew
end

-- Keeps px (as drawn) free at window id's bottom for a threat window docked below it, 0 for none.
-- The window keeps its footprint and its stored size; it gives up rows.
function Meter.Reserve(id, px)
    local inst = instances[id]
    px = px or 0
    if not inst or (inst.reserve or 0) == px then return end
    inst.reserve = px
    if inst.p and Meter.Wanted() then Meter.Layout(inst) end
end

-- Makes window id a part of a joined window (Column.lua), or its own again with nil. join: w and h, its size in px, and look, the
-- joined window's (Panel.PaintBody's p.o.join). The caller places its frame. Its own spot, size and look are kept.
function Meter.Join(id, join)
    local inst = instances[id]
    if not (inst and inst.p) then return end
    local was = inst.join
    if not (join or was) then return end
    inst.join = join
    local f = inst.p.frame
    if not join then
        f:SetParent(UIParent)
        f:SetFrameStrata("MEDIUM")
    end
    f:SetClampedToScreen(join == nil)
    if not Meter.Wanted() then return end
    if (join == nil) ~= (was == nil) then updateShown() end
    Meter.Layout(inst)
end

-- Whether window id has a place on the screen: PenUltimate UI's, and not closed by the player.
function Meter.Open(id)
    local inst = instances[id]
    return inst ~= nil and inst.p ~= nil and inst.held == true and Meter.Wanted() and inst.store.shown ~= false
end

-- The px window id keeps for itself with nothing reserved: its header, readout, one row, padding
-- and totals strip. Nil before it is drawn.
function Meter.Keep(id)
    local inst = instances[id]
    local p = inst and inst.p
    if not (p and p.o.rowHeight) then return nil end
    return Panel.Top(p) + p.o.rowHeight + p.o.pad + (p.o.foot or 0) - (p.o.reserve or 0)
end

-- The ids of every window PenUltimate UI has made, held or not.
function Meter.Ids()
    local ids = {}
    for id in pairs(instances) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

function Meter.Instance(id) return instances[id or "main"] end
function Meter.Ticking() return ticker ~= nil end
function Meter.Panel(id) local inst = instances[id or "main"]; return inst and inst.p end
