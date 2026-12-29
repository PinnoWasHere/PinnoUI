local stub = require("stub")

-- A world with every page's module on, and what a page's swatches and its preview show (test_swatch_*.lua).

local SWITCHES = { "meter", "threat", "chat", "xp", "party", "raid", "minimap", "buffs", "totems", "plates", "combo",
    "actionbars", "player", "target", "targettarget", "focus", "focustarget", "pet" }
local function world(units)
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true, chat = true, nameplates = true, actionbars = true, buffs = true,
        qol = true, quests = true, before = function()
            stub.SetScreen(2560, 1440, 0.64)
            for unit, u in pairs(units or {}) do stub.units[unit] = u end
        end })
    for _, m in ipairs(SWITCHES) do ns.Daylight.SetOwn(m .. ".enabled", true) end
    for _ = 1, 3 do stub.RunTimers() end
    return ns
end

local function near3(a, b)
    return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.01
end
local function hex(ns, c) return c and ns.Style.ToHex(c) or "none" end

-- The open page's controls by label; the first of a label wins.
local function controls(ns)
    local out = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = c and c.label and T.label(c)
            if l and not out[l] then out[l] = c end
        end
    end
    return out
end

local function open(ns, page, tab)
    ns.Workspace.Open(page)
    for i, label in ipairs(ns.Workspace.TabLabels(page)) do
        if label == tab then ns.Workspace.SelectTab(i) end
    end
    stub.RunTimers()
end

local function put(ns, label, v)
    controls(ns)[label].o.set(v)
    stub.RunTimers()
end

local function sample(ns) return ns.Workspace.PreviewOf().instance().Frame() end

-- What a font string shows: the start and end of its gradient, or its one color twice.
local function letters(ns, fs)
    local s = ns.Render.TextGradientState(fs)
    local to = { fs:GetTextColor() }
    if s and s.on and s.top:IsShown() then return { s.top:GetTextColor() }, to end
    return to, to
end

-- The start and end of a bar's drawn fill.
local function fill(bar)
    local g = bar:GetStatusBarTexture().__gradient
    return { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }
end

-- The swatches of the open page that show another color than want's { label = color }, a line each.
local function compare(ns, what, want)
    local bad, page = {}, controls(ns)
    for label, color in pairs(want) do
        local shown = page[label] and page[label].field:GetText() or "no control"
        if shown ~= hex(ns, color) then
            bad[#bad + 1] = ("%s: %s shows %s, the preview draws %s\n"):format(what, label, shown, hex(ns, color))
        end
    end
    table.sort(bad)
    return table.concat(bad)
end

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

return { world = world, near3 = near3, hex = hex, controls = controls, open = open, put = put, sample = sample, letters = letters, fill = fill, compare = compare, noErrors = noErrors }
