local stub = require("stub")
local W = require("plates_world")

-- The empty part of a nameplate's health is the target frame's: its ground, and dots that fade out as far over the bar,
-- in as many rows (owner, 2026-12-31).

local BLUE, GREEN = { 0.1, 0.2, 0.8 }, { 0.1, 0.8, 0.2 }
local CHARCOAL = { 0.1019608, 0.1254902, 0.1333333 }      -- the well color before 2026-12-31

local function text(c) return ("%.3f %.3f %.3f"):format(c[1], c[2], c[3]) end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function load()
    local _, ns = W.load({ module = true })
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    stub.units.target = W.mob()
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.UnitWatch()
    return ns
end

local function skin(ns, u, unit) return ns.Plates.States()[W.show(unit or "nameplate1", u or W.mob())] end
local function well(s) return text({ s.tex.well:GetVertexColor() }) end
local function frame(ns) return text(ns.Player.Target.Settings()["missing.color"]) end

T.test("nameplate backdrop: the target frame's color in every color preset, on both sets", function()
    local ns = load()
    local s = skin(ns)
    local seen = {}
    for _, p in ipairs(ns.Palette.Choices()) do
        T.truthy(ns.Palette.Choose(p[1]), p[1])
        ns.Plates.Repaint()
        for _, unit in ipairs({ "none", "nameplate1" }) do
            W.target(unit ~= "none" and unit or nil)
            T.eq(well(s), frame(ns), p[1] .. ", target " .. unit)
        end
        seen[well(s)] = true
    end
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    T.truthy(n > 1, "fixture: the presets differ")
    noErrors()
end)

T.test("nameplate backdrop: the player's own background color for health reaches the plates at once", function()
    local ns = load()
    local s = skin(ns)
    T.truthy(ns.Links.SetGlobal("unit.healthWell", BLUE))
    ns.Links.Changed("unit.healthWell")
    T.eq(well(s), text(BLUE))
    T.eq(frame(ns), text(BLUE), "as the target frame")
    noErrors()
end)

T.test("nameplate backdrop: one the player picked for the plates stays, for its set or for both", function()
    local ns = load()
    local s = skin(ns)
    ns.mod.db.plates.other = { wellColor = GREEN }
    T.truthy(ns.Links.SetGlobal("unit.healthWell", BLUE))
    ns.Plates.Repaint()
    T.eq(well(s), text(GREEN), "the set's own")
    W.target("nameplate1")
    T.eq(well(s), text(BLUE), "the other set follows")
    W.target(nil)
    ns.mod.db.plates.other = nil
    ns.mod.db.plates.wellColor = GREEN
    ns.Plates.Repaint()
    T.eq(well(s), text(GREEN), "one saved before the sets")
    noErrors()
end)

T.test("nameplate backdrop: the same under a friendly, a quest and a tapped unit, whose dots have their own color", function()
    local ns = load()
    ns.mod.db.plates.other = { faceSource = "pair" }
    local want = frame(ns)
    for i, u in ipairs({ W.mob(), W.mob(nil, { reaction = 4 }), W.mob(nil, { tapped = true }), W.hostilePlayer() }) do
        local s = skin(ns, u, "nameplate" .. i)
        T.eq(well(s), want, "unit " .. i)
        T.truthy(s.tex.print.fade:IsShown(), "its dots, unit " .. i)
    end
    noErrors()
end)

-- How many dots stand across a fade, by its file.
local function across(ns, file)
    for n, f in pairs(ns.Media.COMIC.fades) do if f.file == file then return n end end
end

T.test("nameplate dots: as many across as on the target frame, fewer on a small plate, never closer than 5 px", function()
    local ns = load()
    local F, C = ns.Style.PLATES.fade, ns.Style.COMIC
    local frameDots = across(ns, (ns.Render.FadeDots(C.height, C.fade.width, C.tone.pitch)))
    for _, k in ipairs({ 1.5, 1.86, 2.5 }) do
        T.eq(across(ns, (ns.Render.FadeDots(16 * k, F.width * k, 4.5 * k, F.rows))), frameDots, "scale " .. k)
    end
    for _, k in ipairs({ 0.9, 1 }) do
        local n = across(ns, (ns.Render.FadeDots(16 * k, F.width * k, 4.5 * k, F.rows)))
        T.truthy(n < frameDots and F.width * k / n >= 5, "scale " .. k .. ": " .. n)
    end
    local s = skin(ns)
    T.eq(s.comic.fade.width, F.width)
    T.eq(s.tex.print.fade:GetTexture(), (ns.Render.FadeDots(s.paintSpec.h, F.width * s.k, 4.5 * s.k, F.rows)), "drawn so")
    noErrors()
end)

T.test("nameplate dots: none over the health a unit has, as on the target frame, until the player asks for them", function()
    local ns = load()
    local s = skin(ns)
    T.eq(ns.Player.Target.Settings()["tone.alpha"], 0, "the target frame")
    for _, unit in ipairs({ "none", "nameplate1" }) do
        W.target(unit ~= "none" and unit or nil)
        T.falsy(s.tex.print.tone:IsShown(), "target " .. unit)
        T.truthy(s.tex.print.fade:IsShown(), "the lost health keeps its own, target " .. unit)
    end
    W.target(nil)
    ns.mod.db.plates.other = { toneAlpha = 0.5 }
    ns.Plates.Repaint()
    T.truthy(s.tex.print.tone:IsShown(), "the player's own")
    noErrors()
end)

-- The page's Well color control for set.
local function wellControl(ns, set)
    local function find(tab, label)
        ns.Workspace.Open("plates")
        ns.Workspace.SelectTab(tab)
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.label and T.label(c) == label then return c end
            end
        end
    end
    find(1, "Settings for").o.set(set)
    return assert(find(2, "Background color"), "the Background color control")
end

T.test("nameplate backdrop: a reset gives the target frame's color, on the plate and in the setting", function()
    local ns = load()
    local s = skin(ns)
    for _, set in ipairs({ "other", "target" }) do
        W.target(set == "target" and "nameplate1" or nil)
        local c = wellControl(ns, set)
        T.eq(text(c.o.get()), frame(ns), set .. ": untouched")
        c.o.set(GREEN)
        T.eq(well(s), text(GREEN), set .. ": picked")
        wellControl(ns, set).o.reset.run()
        T.eq(well(s), frame(ns), set .. ": the plate")
        T.eq(text(wellControl(ns, set).o.get()), frame(ns), set .. ": the setting")
        T.truthy(ns.Links.SetGlobal("unit.healthWell", BLUE))
        ns.Links.Changed("unit.healthWell")
        T.eq(well(s), text(BLUE), set .. ": and it follows the health background color again")
        ns.Links.SetGlobal("unit.healthWell", nil)
        ns.Links.Changed("unit.healthWell")
    end
    ns.Workspace.Close()
    noErrors()
end)

T.test("nameplate backdrop: a reset saved as the plain default, or over a color from before the sets, shows the same", function()
    local ns = load()
    local s = skin(ns)
    local d = ns.DEFAULTS.plates.wellColor
    ns.mod.db.plates.other = { wellColor = { d[1], d[2], d[3] } }
    ns.Plates.Repaint()
    T.eq(well(s), frame(ns), "the plate")
    T.eq(text(wellControl(ns, "other").o.get()), frame(ns), "the setting")
    for _, earlier in ipairs({ CHARCOAL, GREEN }) do
        ns.mod.db.plates.other = nil
        ns.mod.db.plates.wellColor = earlier
        ns.Plates.Repaint()
        T.eq(well(s), text(earlier))
        wellControl(ns, "other").o.reset.run()
        T.eq(well(s), frame(ns), "over an earlier " .. text(earlier))
        T.eq(text(wellControl(ns, "other").o.get()), frame(ns))
    end
    ns.Workspace.Close()
    noErrors()
end)
