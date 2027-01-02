local stub = require("stub")

-- The player frame's page (PenUltimateUI/Settings/WorkspacePlayer.lua): every control, the Visibility tab and
-- the ones a switch disables included, writes and resets. Split from test_workspace_player.lua to
-- keep each file under its CPU budget.

local TABS = { "Layout", "Content", "Appearance", "Visibility", "Cast bar", "Swing timer" }
-- Retail has no swing timer. Its class resources stand there, with a test of their own (test_retail_resources_page).
if os.getenv("PENULTIMATEUI_GAME") == "retail" then table.remove(TABS) end

local function unit()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = unit() })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
        if o.before then o.before() end
    end })
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function openTab(ns, tab)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    return ns.Workspace.Window()
end

-- Runs visit on every control of every tab while that tab is open: the kit reuses a page's
-- controls when another tab opens, so a control is used only on its own page.
local function eachControl(ns, visit)
    for tab = 1, #TABS do
        local list = {}
        local win = openTab(ns, tab)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" then list[#list + 1] = { c = c, tab = tab, label = labelOf(c) } end
            end
        end
        for _, e in ipairs(list) do visit(e) end
    end
end

local function store(ns) return ns.Layout.Peek("player") end

-- A value the control can take that differs from its current one.
local function another(c)
    local o = c.o
    local v = o.get and o.get()
    if o.choices then
        for _, ch in ipairs(o.choices()) do if ch[1] ~= v then return ch[1] end end
        return nil
    end
    if type(v) == "boolean" then return not v end
    if type(v) == "table" then return { 0.25, 0.5, 0.75 } end
    if type(v) == "number" and o.min and o.max then return v == o.max and o.min or o.max end
    return nil
end

-- Every value in t as path -> text, for a before and after comparison. A key can hold dots itself (fade.alpha beside fade's alpha).
local function flatten(t, pre, out)
    out = out or {}
    for k, v in pairs(t) do
        local p = pre .. tostring(k)
        if type(v) == "table" then flatten(v, p .. "/", out) else out[p] = tostring(v) end
    end
    return out
end

local function differs(a, b)
    for k, v in pairs(b) do if a[k] ~= v then return true end end
    for k in pairs(a) do if b[k] == nil then return true end end
    return false
end

-- The switches that turn on the controls a default store leaves disabled or off the page, in passes. They are applied
-- again after each control's reset, since a control may be one of them.
local PASSES = {
    { { "power.source", "custom" }, { "predict.source", "custom" }, { "levelColor", "custom" }, { "auras.look", "daylight" },
        { "auras.borderBuff", "plain" }, { "auras.glowPart", "soft" }, { "auras.glowColor", "custom2" }, { "powerAt", "free" },
        { "powerOwnFade", true }, { "t1.show", true }, { "cast.at", "free" }, { "cast.instant", true }, { "castFill.source", "custom" },
        { "castSpell.source", "custom" }, { "swing.look", "lanes" }, { "swing.attach", false }, { "swingMain.fillSource", "custom" },
        { "swingOff.fillSource", "custom" }, { "swingRanged.fillSource", "custom" }, { "swingAccent.source", "custom" },
        { "swingSignature.source", "custom" }, { "swingLabel.source", "custom" }, { "swingMain.detach", true } },
    { { "auras.borderBuff", "custom" }, { "cast.at", "below" }, { "swing.attach", true }, { "swingMain.detach", false },
        { "swingAccent.source", "custom" } },

    -- Every layer of the health, power, cast and rail drawn, each in a color of its own.

    { { "swing.look", "joined" }, { "auras.look", "quiet" }, { "health.source", "custom" }, { "health.mode", "value" }, { "texture.kind", "grain" },
        { "identity.kind", "underline" }, { "identity.source", "custom" }, { "glow.strength", 50 }, { "glow.source", "custom" },
        { "bloom.alpha", 0.5 }, { "bloom.source", "custom" }, { "shadow.alpha", 0.5 }, { "tone.alpha", 0.5 }, { "tone.source", "custom" },
        { "fade.alpha", 0.5 }, { "shine.alpha", 0.5 }, { "slant.alpha", 0.5 }, { "keyline.alpha", 0.5 }, { "border.source", "custom" },
        { "power.texture.kind", "grain" }, { "power.glow.strength", 50 }, { "power.glow.source", "custom" }, { "power.bloom.alpha", 0.5 },
        { "power.bloom.source", "custom" }, { "power.shadow.alpha", 0.5 }, { "power.tone.alpha", 0.5 }, { "power.tone.source", "custom" },
        { "power.fade.alpha", 0.5 }, { "power.shine.alpha", 0.5 }, { "power.slant.alpha", 0.5 }, { "power.keyline.alpha", 0.5 },
        { "power.plate.alpha", 0.5 }, { "power.border.source", "custom" }, { "rail.glow.alpha", 0.5 }, { "rail.glow.source", "custom" },
        { "rail.divider.alpha", 0.5 }, { "rail.border.source", "custom" }, { "rail.level.source", "class" }, { "rail.name.source", "class" },
        { "castFill.source", "class" }, { "castNormal.color1", { 0.1, 0.2, 0.3 } }, { "castRim.source", "custom" },
        { "castBloom.alpha", 0.5 }, { "castBloom.source", "custom" }, { "castGlow.alpha", 0.5 }, { "castGlow.source", "custom" },
        { "castEdge.alpha", 0.5 }, { "castEdge.source", "custom" }, { "castShadow.alpha", 0.5 }, { "castFault.alpha", 0.5 } },

    -- What the comic look ships off or in another shape: the row of cast and power, the class's own figure and its print, the
    -- other fills, a text's shadow, the cast's own rim, and the swing's outline, seam and tick.

    { { "arrangement", "row" }, { "health.mode", "chromatic" }, { "power.source", "custom" }, { "power.mode", "chromatic" },
        { "eyes.source", "custom" }, { "eyes.art", "splash" }, { "eyes.print.on", true }, { "amount.shadow", true },
        { "castRim.source", "state" }, { "swingEdge.on", true }, { "swingSeam.size", 1 }, { "swingTick.on", true } },
    { { "health.mode", "both" }, { "power.mode", "both" }, { "amount.source", "class" }, { "auras.look", "paper" } },
    { { "health.mode", "dark" }, { "power.mode", "dark" }, { "amount.source", "classdark" } },

    -- The texts the rail replaces, and a hand on its own's weapon icon in the joined housing (docs/tasks/swing-icon.yaml).

    { { "rail.on", false }, { "swingMain.detach", true }, { "swingMain.showIcon", true } },
}

-- Rows that save in Daylight UI.
local THEIRS = { ["Scale %"] = true, ["Fade everything on a flight path"] = true }

-- One SharedMedia bar, so the texture pickers have a choice beside Flat.
local function sharedMedia()
    local bars = { Smooth = "Interface\\Smooth" }
    local lib = { LOCALE_BIT_western = 128, LOCALE_BIT_ruRU = 2 }
    function lib:Fetch(kind, name) return kind == "statusbar" and bars[name] or nil end
    function lib:List(kind) return kind == "statusbar" and { "Smooth" } or {} end
    function lib:Register() return true end
    function lib:RegisterCallback() end
    return lib
end

T.test("player page: every control, the Visibility tab and the ones a switch disables included, writes and resets", function()
    local lib, was = sharedMedia(), rawget(_G, "LibStub")
    local DUI, ns = load({ before = function()
        _G.LibStub = function(name) if name == "LibSharedMedia-3.0" then return lib end end
    end })
    _G.LibStub = was

    -- Your heals in one color, and heal absorbs drawn: their rows show only then.

    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    local P = ns.Player

    -- Each switch is set when it does not hold its value yet; one set changes nothing else.

    local function enable(pass)
        for _, kv in ipairs(pass) do
            local now = P.Settings()[kv[1]]
            if now ~= kv[2] and not (type(kv[2]) == "table" and now[1] == kv[2][1]) then T.truthy(P.Set(kv[1], kv[2]), "enables " .. kv[1]) end
        end
        T.truthy(P.SetFade("fade", "mode", "ooc"), "a fading mode")
        T.truthy(P.SetFade("fade", "target", true))
        T.truthy(P.SetFade("powerFade", "mode", "ooc"))
        T.truthy(P.SetFade("powerFade", "target", true))
        for _, area in ipairs({ "castFade", "swingFade" }) do
            T.truthy(P.SetFade(area, "mode", "ooc"))
            T.truthy(P.SetFade(area, "target", true))
        end
    end
    local seen, tried, problems = {}, {}, {}
    for _, pass in ipairs(PASSES) do
        enable(pass)
        eachControl(ns, function(e)
            local c, o = e.c, e.c.o
            if o and o.reset and o.set and o.get and not THEIRS[e.label] and not o.daylight then
                local name = e.tab .. " " .. tostring(e.label)
                seen[name] = true
                if not tried[name] and not (o.disabled and o.disabled()) and not (o.hidden and o.hidden()) then
                    -- From the default, so a switch the pass turned on writes a value off it.
                    o.reset.run()
                    local v = another(c)
                    if v ~= nil then
                        local before = flatten(store(ns), "")
                        ns.Controls.Set(c, v)
                        if not differs(before, flatten(store(ns), "")) then problems[#problems + 1] = name .. ": no write" end
                        if o.reset.isDefault() then problems[#problems + 1] = name .. ": shows no reset" end
                        o.reset.run()
                        if not o.reset.isDefault() then problems[#problems + 1] = name .. ": not reset" end
                        tried[name] = true
                        enable(pass)
                    end
                end
            end
        end)
    end
    local left = {}
    for name in pairs(seen) do if not tried[name] then left[#left + 1] = name end end
    table.sort(left)
    table.sort(problems)
    T.eq(table.concat(left, ", "), "", "controls never tried")
    T.eq(table.concat(problems, "\n"), "", "writes and resets")
    for _, label in ipairs({ "4 Visible", "4 Faded opacity", "4 Only at full mana", "4 Power bar fade when full",
        "1 Power bar width", "3 Low health", "3 Half health", "3 Full health" }) do
        T.truthy(tried[label] or tried[label:gsub("Power bar fade when full", "Fade power bar when full")], label)
    end
    ns.Workspace.Close()
end)
