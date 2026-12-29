local stub = require("stub")

-- The power text under the V2 body (Study 030's power strip: the percent 9.5 px, its end 6 px
-- in from the strip's right end, its baseline 10.4 px down the 14 px strip), turned on through
-- the Settings control, in the row and the stack.

local function unit()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load()
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = unit() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return ns
end

-- The control labelled label on the player page, with its tab open.
local function control(ns, label)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    for tab = 1, #T.sections(win) do
        ns.Workspace.SelectTab(tab)
        win = ns.Workspace.Window()
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local l = type(c) == "table" and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
                if l == label then return c end
            end
        end
    end
end

for _, arrangement in ipairs({ "row", "stack" }) do
    T.test("power text v2: Show power text in the " .. arrangement .. " places it on the strip, no error", function()
        local ns = load()
        local P = ns.Player
        T.truthy(P.Set("arrangement", arrangement))
        local f = P.Frame()
        T.eq(f.arch, "v2")
        local c = control(ns, "Show power text")
        T.truthy(c, "the control is on the page")
        local ok, err = pcall(ns.Controls.Set, c, true)
        T.truthy(ok, tostring(err))
        T.eq(table.concat(stub.errors, "\n"), "", "no Lua error")
        T.eq(P.Settings().showPowerText, true, "the stored setting keeps its meaning")
        local tp, pg = f.text.powerText, f.pg
        T.truthy(tp:IsShown(), "the power text shows")
        T.eq(tp:GetParent(), pg.layer, "on the power strip's text layer")
        local point, rel, relPoint, x, y = tp:GetPoint(1)
        T.eq(point, "TOPRIGHT")
        T.eq(rel, pg.layer)
        T.eq(relPoint, "TOPLEFT")
        local k = pg.k
        local right = pg.x + pg.W - math.floor(6 * k / 1.2 + 0.5)
        T.near(x, ns.Geometry.Px(pg.host, right - pg.og.x), 0.01, "its end 6 px in from the strip's end")
        local units = P.Settings()["powerText.size"]
        T.near(units * 1.2, 9.5, 0.001, "9.5 px at the reference")
        local base = pg.y + math.floor(pg.P / 2 + 3.4 / 9.5 * units * k + 0.5)
        local top = base - ns.Style.UNIT.ascent * units * k
        T.near(y, -ns.Geometry.Px(pg.host, top - pg.og.y), 0.01, "its baseline 10.4 px down the 14 px strip")
        P.Refresh()
        T.truthy(stub.Text(tp) ~= nil and stub.Text(tp) ~= "", "it shows the power")
        ns.Workspace.Close()
    end)
end

T.test("power text v2: a stored size keeps winning; Porcelain keeps its own place", function()
    local ns = load()
    local P = ns.Player
    T.truthy(P.Set("powerText.size", 8))
    T.truthy(P.Set("showPowerText", true))
    T.eq(P.Settings()["powerText.size"], 8, "the stored size")
    T.truthy(P.Set("architecture", "porcelain"))
    local f = P.Frame()
    T.eq(f.arch, "porcelain")
    T.truthy(P.Reset("powerText.size"))
    T.eq(P.Settings()["powerText.size"], 10, "Porcelain's own size")
    T.truthy(f.text.powerText:IsShown())
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Drawn as set (D14, U3) ==

T.test("power text v2: a 30 px value on a 14 px strip draws at 30 px; a 4 px strip still shows it", function()
    local ns = load()
    local P = ns.Player
    T.truthy(P.Set("showPowerText", true))
    T.truthy(P.Set("powerText.size", 30))
    local f = P.Frame()
    local tp = f.text.powerText
    T.truthy(tp:IsShown())
    local _, px = tp:GetFont()
    T.near(px, ns.Geometry.Px(f.pg.host, 30 * f.pg.k), 1e-6, "at its set size, past the strip")
    T.truthy(P.Set("powerHeight", 4 / 1.2))
    T.truthy(tp:IsShown(), "on a 4 px strip too")
    _, px = tp:GetFont()
    T.near(px, ns.Geometry.Px(f.pg.host, 30 * f.pg.k), 1e-6, "still at its set size")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- The strip's inset face (U9): its span is inset.y to inset.y + inset.h as set; the strip shows
-- the part on it.
T.test("power text v2: an inset face reaching past the strip is not shortened", function()
    local ns = load()
    local piece = { ["inset.on"] = true, ["inset.y"] = 2, ["inset.h"] = 14, ["innerGlow.on"] = true, ["innerGlow.alpha"] = 1,
        ["innerGlow.softness"] = 2, ["innerGlow.source"] = "end", ["litEdge.on"] = false }
    local r = { h = 10, w = 100, scale = 1, from = { 1, 1, 1 }, to = { 1, 1, 1 } }
    local o = ns.Player.PowerInset({ powerPiece = piece }, r)
    local set = ns.Construct.InsetGlow(10, 2, 16, ns.Construct.BlurSigma(2))
    local cut = ns.Construct.InsetGlow(10, 2, 10, ns.Construct.BlurSigma(2))
    local function key(rows)
        local out = {}
        for _, it in ipairs(rows) do out[#out + 1] = ("%d+%d@%.6f"):format(it.y, it.h, it.a) end
        return table.concat(out, " ")
    end
    T.truthy(o and o.glow, "a glow")
    T.eq(key(o.glow.rows), key(set.rows), "the glow of the set span")
    T.truthy(key(set.rows) ~= key(cut.rows), "which differs from a span cut to the strip")
    T.eq(o.glow.reach, set.reach)
end)
