local stub = require("stub")
local H = require("pu_harness")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates (docs/tasks/p2-plates.yaml): PenUltimate UI's D Quiet Current body and I Split
-- Identity rail on hostile plates, painted after Daylight UI's own paint with no claim. Friendly
-- plates stay exactly Daylight UI's.

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-4), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]") end
end

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- The face's gradient ends as { r, g, b }.
local function faceEnds(s)
    local g = s.tex.face.__gradient
    T.truthy(g, "the face has a gradient")
    local a, b = g[2], g[3]
    return { a.r, a.g, a.b }, { b.r, b.g, b.b }
end

T.test("plates: ship off; no paint, no skin", function()
    local DUI, ns = W.load({ on = false })
    T.eq(ns.mod.db.plates.enabled, false, "the module's default")
    T.falsy(ns.Plates.Painting())
    local p = W.show("nameplate1", W.mob())
    T.truthy(p, "Daylight UI made the plate")
    T.isnil(skin(ns, p))
    T.falsy(DUI.APIReport.Painting("nameplate"), "nothing paints nameplates")
    noErrors()
end)

T.test("plates: a hostile plate takes the look; nothing is claimed", function()
    local DUI, ns = W.load()
    T.truthy(ns.Plates.Painting())
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    T.truthy(s and s.on, "skinned")
    for _, part in ipairs({ "healthFill", "healthBack", "name", "level", "guild", "dragon", "health" }) do
        T.falsy(DUI.APIReport.Owned("nameplate", part), part .. " not claimed")
    end
    T.truthy(s.tex.face:IsShown(), "the face")
    T.truthy(s.tex.well:IsShown(), "the well")
    T.eq(p.body.holder:GetAlpha(), 0, "Daylight UI's border hidden under the edge")
    T.eq(p.body.over:GetParent(), p.body.holder, "and its corner caps, which hang under it")
    T.eq(p.outline:GetAlpha(), 0, "no ivory target outline")
    local lo, hi = faceEnds(s)
    local M = ns.Style.M028.reactions.HOSTILE
    sameColor(lo, M[1], "hostile light end")
    sameColor(hi, M[2], "hostile dark end")
    sameColor(s.housing.last.border.color, M[1], "edge in the pair's light end")
    T.eq(s.tex.face:GetParent(), p.health, "the face is on Daylight UI's own bar")
    T.eq(select(2, s.tex.face:GetPoint(1)), p.health:GetStatusBarTexture(), "anchored to the fill, no width read")
    noErrors()
end)

T.test("plates: D keeps the face to the bottom track until the plate is the target; C is full", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    local _, top = select(4, s.tex.face:GetPoint(1))
    T.truthy(top < 0, "the face starts below the fill's top")
    T.falsy(s.tex.veil:IsShown(), "no veil: Daylight UI's fill is held clear, so the well shows above the track")
    T.eq(s.fill:GetAlpha(), 0, "the fill held")
    local _, h = ns.Plates.BarBox(s)
    near(-top, h * 0.64, "the study's fy = h x 0.64", 1e-3)
    W.target("nameplate1")
    local _, top2 = select(4, s.tex.face:GetPoint(1))
    T.eq(top2, 0, "the target's full face")
    T.falsy(s.tex.veil:IsShown())
    W.target(nil)
    local _, top3 = select(4, s.tex.face:GetPoint(1))
    near(top3, top, "back to the track", 1e-6)
    ns.mod.db.plates.body = "C"
    ns.Plates.Repaint()
    T.falsy(s.tex.veil:IsShown(), "C: the full tile")
    noErrors()
end)

T.test("plates: threat look Fill runs from Daylight UI's threat color; All follows threatBorder", function()
    local DUI, ns = W.load()
    ns.mod.db.plates.threatLook = "fill"
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    local red = { 0.92, 0.2, 0.19 }
    p.threatNow, p.threatState = red, "aggro"
    ns.Plates.Repaint()
    local lo, hi = faceEnds(s)
    sameColor(lo, red, "threat at the light end")
    sameColor(hi, ns.Style.M028.reactions.HOSTILE[2], "the pair's dark end")
    sameColor(s.housing.last.border.color, ns.Style.M028.reactions.HOSTILE[1], "the edge stays the pair's")
    DUI:Set("Nameplates", "threatBorder", true)
    p.threatNow = red
    ns.Plates.Repaint()
    sameColor(s.housing.last.border.color, ns.Style.M028.reactions.HOSTILE[1], "Fill only: the edge stays the pair's")
    ns.mod.db.plates.threatLook = "all"
    ns.Plates.Repaint()
    sameColor(s.housing.last.border.color, red, "All: Daylight UI's threat border on the edge")
    ns.mod.db.plates.threatLook = "off"
    ns.Plates.Repaint()
    lo = faceEnds(s)
    sameColor(lo, ns.Style.M028.reactions.HOSTILE[1], "threat look Off")
    noErrors()
end)

T.test("plates: a hostile player in its class pair; a secret class the client gives no color for keeps the reaction pair", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.hostilePlayer("Quickblade", "ROGUE"))
    local lo = faceEnds(skin(ns, p))
    sameColor(lo, ns.Style.M028.classes.ROGUE[1], "rogue")
    local u = W.hostilePlayer("Hidden", "MAGE")
    u.classHidden = true
    ns.Daylight.HiddenClass = function() return nil end
    local q = W.show("nameplate2", u)
    lo = faceEnds(skin(ns, q))
    sameColor(lo, ns.Style.M028.reactions.HOSTILE[1], "secret class: hostile")
    noErrors()
end)

T.test("plates: the rail draws the level and name; Daylight UI's are hidden, never twice", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Dark Iron Sapper"))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown(), "the name rail")
    T.truthy(s.levelBox:IsShown(), "the level compartment")
    T.eq(stub.Text(s.nameText), "Dark Iron Sapper")
    T.eq(stub.Text(s.levelText), stub.Text(p.level))
    T.eq(p.name:GetAlpha(), 0, "Daylight UI's name hidden")
    T.eq(p.level:GetAlpha(), 0, "Daylight UI's level hidden")
    local lb = s.levelBox
    local _, _, _, lx = lb:GetPoint(1)
    near(lx, s.railBox.x * s.u, "the compartment on the body's top line", 1e-6)
    local _, _, _, rx = s.rail:GetPoint(1)
    near(rx - lx, ns.Geometry.Px(p.health, s.k * 25), "the rail from the compartment's right edge", 1e-3)
    T.truthy(s.railHousing.last.cut > 0, "the beveled end")
    -- D14: a tall rail is drawn at its set height, over the aura rows' start.

    ns.mod.db.plates.railHeight = 40
    ns.Plates.Repaint()
    T.truthy(s.rail:IsShown(), "a tall setting still draws")
    near((s.railTop - s.railBase) / s.u, math.floor(40 * s.k + 1e-6), "drawn at its set height", 1e-6)
    T.truthy(s.railTop > s.nameTop, "past the name's top, over the aura rows")
    noErrors()
end)

T.test("plates: Daylight UI's level off hides the compartment", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "level", false)
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    T.falsy(p.level:IsShown(), "Daylight UI shows no level")
    T.falsy(s.levelBox:IsShown(), "no compartment")
    T.falsy(s.levelText:IsShown())
    local _, _, _, rx = s.rail:GetPoint(1)
    T.truthy(rx / s.u >= s.bodySpec.cut * s.k - 3, "the rail starts at the corner of the body's top line")
    noErrors()
end)

T.test("plates: the rail fits the name, caps a long one, and takes full width for a secret one", function()
    local _, ns = W.load()
    local short = skin(ns, W.show("nameplate1", W.mob("Rock")))
    local long = skin(ns, W.show("nameplate2", W.mob("Kel'Thuzad's Exceedingly Long-Winded Lieutenant Commander")))
    -- The rail's face (its frame runs on past the bevel over the foot, layered behind the body).
    local wShort = short.railGeo.w
    local wLong = long.railGeo.w
    T.truthy(wShort and wLong, "both rails drawn")
    T.truthy(wShort < wLong, "a short name, a short rail")
    local W0 = ns.Plates.BarBox(long) / ns.Geometry.Px(long.bar, 1)
    T.truthy(long.railBox.x + 25 * long.k + wLong <= W0 - 4 * long.k + 0.5, "the long rail stays inside the body less its room")
    local u = W.mob("Secret")
    u.name = stub.Secret("Secret")
    local s = skin(ns, W.show("nameplate3", u))
    T.truthy(s and s.on, "a secret name still skins")
    near(s.railBox.x + s.railGeo.w + 25 * s.k, W0 - 4 * s.k, "full width", 1)
    noErrors()
end)

T.test("plates: a ranked unit's crest takes the reserve and Daylight UI's dragon goes", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Torol Sadeas", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.crest:IsShown(), "the crest")
    T.eq(s.crest.icon, "elite")
    T.eq(p.dragon:GetAlpha(), 0, "Daylight UI's dragon hidden")
    local q = W.show("nameplate2", W.mob("The Black Anvil", { level = -1 }))
    T.eq(skin(ns, q).crest.icon, "boss", "level -1: the boss crest")
    local b = skin(ns, q)
    T.truthy(b.skull:IsShown() and not b.levelText:IsShown(), "the skull in the level's place, as on the target frame")
    T.eq(b.skull.icon, "skull")
    local tall = b.skull:GetHeight() / b.u
    T.truthy(tall <= b.levelBox:GetHeight() / b.u + 1e-6, "no taller than its box")
    T.truthy(tall >= select(2, b.levelText:GetFont()) / b.u - 0.5, "no smaller than a level: " .. tall)
    stub.units.nameplate2.level = 58
    stub.FireEvent("UNIT_LEVEL", "nameplate2")
    stub.RunTimers()
    T.falsy(b.skull:IsShown(), "gone once the level shows")
    T.truthy(b.levelText:IsShown())
    local n = skin(ns, W.show("nameplate3", W.mob("Sapper")))
    T.falsy(n.crest:IsShown(), "a normal unit has none")
    noErrors()
end)

T.test("plates: name and level changes reach the rail", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Old Name"))
    local s = skin(ns, p)
    stub.units.nameplate1.name = "New Name"
    stub.FireEvent("UNIT_NAME_UPDATE", "nameplate1")
    stub.RunTimers()
    T.eq(stub.Text(s.nameText), "New Name")
    stub.units.nameplate1.level = 58
    stub.FireEvent("UNIT_LEVEL", "nameplate1")
    stub.RunTimers()
    T.eq(stub.Text(s.levelText), stub.Text(p.level))
    noErrors()
end)

-- == Friendly plates stay Daylight UI's ==

T.test("plates: friendly players and friendly NPCs get no skin at all (minions and neutrals: test_plates_fix1)", function()
    local DUI, ns = W.load({ friendly = true })
    for i, u in ipairs({ W.friendPlayer(), W.friendNpc() }) do
        local p = W.show("nameplate" .. i, u)
        T.isnil(skin(ns, p), "no skin made")
        T.eq(p.body.holder:GetAlpha(), 1)
        T.eq(p.outline:GetAlpha(), 1)
        T.eq(p.name:GetAlpha(), 1)
    end
    T.falsy(DUI.APIReport.Owned("nameplate", "healthFill"))
    noErrors()
end)

T.test("plates: a friendly player plate is identical with the plates on and off", function()
    local _, ns = W.load({ on = false, friendly = true })
    local p = W.show("nameplate1", W.friendPlayer())
    W.target("nameplate1")
    local off = W.snapshot(ns, p)
    W.switch(ns, true)
    local on = W.snapshot(ns, p)
    T.eq(on, off, "on")
    W.switch(ns, false)
    T.eq(W.snapshot(ns, p), off, "off again")
    noErrors()
end)

T.test("plates: a targeted friendly plate stands as with the plates off after a Daylight UI setting changes", function()
    local function drawn(on)
        local DUI, ns = W.load({ on = on, friendly = true })
        local p = W.show("nameplate1", W.friendPlayer())
        for _, e in ipairs({ { "targetScale", true }, { "targetStyle", "glow" } }) do DUI:Set("Nameplates", e[1], e[2]) end
        stub.RunTimers()
        W.target("nameplate1")
        DUI:Set("Nameplates", "height", 17)
        stub.RunTimers()
        noErrors()
        T.truthy(p.isTarget and p.sizeGroup == "target", "zoomed")
        return (W.snapshot(ns, p):gsub("table: 0x%x+", ""))
    end
    T.eq(drawn(true), drawn(false))
end)

T.test("plates: a hostile mob turning friendly is released in the same paint", function()
    local _, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.mob("Turncoat"))
    local s = skin(ns, p)
    T.truthy(s.on)
    local u = stub.units.nameplate1
    u.hostile, u.friend, u.reaction = false, true, 5
    stub.FireEvent("UNIT_FACTION", "nameplate1")
    T.falsy(s.on, "released at once")
    T.falsy(s.tex.face:IsShown())
    T.falsy(s.rail:IsVisible())
    T.eq(p.body.holder:GetAlpha(), 1)
    T.eq(p.outline:GetAlpha(), 1)
    T.eq(p.name:GetAlpha(), 1)
    T.eq(p.level:GetAlpha(), 1)
    stub.RunTimers()
    local now = W.snapshot(ns, p)
    W.switch(ns, false)
    T.eq(now, W.snapshot(ns, p), "as Daylight UI draws it with the plates off")
    noErrors()
end)

T.test("plates: a hostile plate reused for a friend shows no stale rail or tint", function()
    local _, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.mob("Gone Soon", { classification = "elite" }))
    T.truthy(skin(ns, p).on)
    W.hide("nameplate1")
    stub.units.nameplate1 = nil
    local q = W.show("nameplate2", W.friendPlayer())
    T.eq(q, p, "Daylight UI reused the plate")
    local s = skin(ns, q)
    T.falsy(s.on)
    for _, key in ipairs({ "well", "face", "veil", "hatch" }) do T.falsy(s.tex[key]:IsShown(), key) end
    T.falsy(s.body:IsVisible())
    T.falsy(s.rail:IsVisible())
    T.falsy(s.crest:IsVisible())
    T.eq(q.dragon:GetAlpha(), 1)
    local now = W.snapshot(ns, q)
    W.switch(ns, false)
    T.eq(now, W.snapshot(ns, q), "as Daylight UI draws it with the plates off")
    noErrors()
end)

T.test("plates: switching off gives every hostile plate back exactly", function()
    local _, ns = W.load({ on = false })
    local p = W.show("nameplate1", W.mob("Torol Sadeas", { classification = "elite" }))
    local before = W.snapshot(ns, p)
    W.switch(ns, true)
    T.truthy(skin(ns, p).on)
    T.truthy(W.snapshot(ns, p) ~= before, "the snapshot sees the skin's changes to Daylight UI's pieces")
    W.switch(ns, false)
    T.falsy(ns.Plates.Painting())
    T.eq(W.snapshot(ns, p), before)
    ns.mod.db.enabled = false
    W.switch(ns, true)
    T.falsy(ns.Plates.Painting(), "PenUltimate UI off keeps the plates off")
    noErrors()
end)

-- == Frame budget ==

T.test("plates: 24 dense plates; health ticks only move the ghost; no driver; a repaint pass is timed", function()
    local _, ns = W.load()
    local ranks = { "normal", "elite", "rare", "rareelite", "worldboss" }
    for i = 1, 24 do
        W.show("nameplate" .. i, W.mob("Mob " .. i, { classification = ranks[i % #ranks + 1] }))
    end
    local n = 0
    for _, s in pairs(ns.Plates.States()) do if s.on then n = n + 1 end end
    T.eq(n, 24, "every plate skinned")
    -- PenUltimate UI's regions on one ranked plate: made once with the plate and reused, none per paint.
    local function count(f, seen)
        if seen[f] then return 0 end
        seen[f] = true
        local c = #{ f:GetRegions() }
        for _, child in ipairs({ f:GetChildren() }) do c = c + count(child, seen) end
        return c
    end
    local one = nil
    for _, s in pairs(ns.Plates.States()) do if s.rank then one = s end end

    -- Every frame of the skin is under its root (the housings' under frames too); the textures
    -- on Daylight UI's bar (W.TEX, the ghost's included) are counted on their own.

    local function regions(s)
        local n = count(s.root, {})
        for _, key in ipairs(W.TEX) do
            if s.tex[key] then n = n + 1 end
        end
        return n
    end
    local perPlate = regions(one)
    print(string.format("    plates: %d PenUltimate UI regions on a ranked plate", perPlate))

    -- 141: the ghost (D11, owner 2026-12-16) adds two regions, its helper's fill and its texture
    -- on Daylight UI's bar. Neither can be shared: the helper keeps the old health on its own
    -- fill, and the ghost draws under Daylight UI's fill.

    T.truthy(perPlate <= 141, "regions per plate within budget (" .. perPlate .. ")")
    ns.Plates.Repaint()
    T.eq(regions(one), perPlate, "a repaint makes no new region")
    local stats = ns.Plates.Stats
    local paints, draws = stats.paints, stats.draws

    -- Measured interpreted with the collector stopped. Compiled traces count as the collector's
    -- objects, and how many a run compiles varies.

    jit.off()
    jit.flush()
    collectgarbage("collect")
    collectgarbage("stop")
    local mem = collectgarbage("count")
    for i = 1, 24 do
        stub.units["nameplate" .. i].health = 10
        stub.FireEvent("UNIT_HEALTH", "nameplate" .. i)
    end
    local grew = collectgarbage("count") - mem
    collectgarbage("restart")
    jit.on()

    T.eq(stats.paints, paints, "no paint on a health tick")
    T.eq(stats.draws, draws, "no draw on a health tick")
    T.truthy(grew < 64, "health ticks allocate nothing of PenUltimate UI's (" .. grew .. " KB)")
    T.eq(H.PluginDriverCount(), 0, "no OnUpdate driver")
    local t0 = os.clock()
    ns.Plates.Repaint()
    local ms = (os.clock() - t0) * 1000
    print(string.format("    plates: a repaint of 24 plates took %.1f ms in the test client", ms))
    T.truthy(ms < 250, "a full repaint pass within budget (" .. ms .. " ms)")
    noErrors()
end)

T.test("plates: their reads are scanned and compare, format and do arithmetic on no secret", function()
    local scan = require("secret_scan")
    local n = 0
    for _, s in ipairs(scan.SCANS) do if s[1] == "plates" then n = n + 1 end end
    T.truthy(n >= 10, "the scans")
    T.eq(table.concat(scan.run("plates"), "\n"), "")
end)

-- == The page ==

local function openTab(ns, tab)
    ns.Workspace.Open("plates")
    ns.Workspace.SelectTab(tab)
    return ns.Workspace.Window()
end

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function controls(ns, tab)
    local out = {}
    local win = openTab(ns, tab)
    if tab == 1 and win.switch then out["PenUltimate UI enemy nameplates"] = win.switch end
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and labelOf(c)
            if l then out[l] = c end
        end
    end
    return out
end

T.test("plates page: PenUltimate UI's four tabs, then Daylight UI's; every drawn layer has its color, opacity and size; opening writes nothing", function()
    local _, ns = W.load({ on = false })
    local before = {}
    for k, v in pairs(ns.mod.db.plates) do before[k] = v end
    ns.Workspace.Open("plates")
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Enemy nameplates")
    local tabs = {}
    for i, b in ipairs(T.sections(win)) do tabs[i] = b.text:GetText() end
    T.eq(table.concat(tabs, ", "), "General, Body, Rail, " .. ns.Daylight.Plates.PointsName(ns.WorkspacePreview.OwnClass()) .. ", Size and place, Texts and marks, Special mobs, Threat, Cast bar, Auras, Friendly plates")
    local general, body, rail, combo = controls(ns, 1), controls(ns, 2), controls(ns, 3), controls(ns, 4)
    for _, l in ipairs({ "PenUltimate UI enemy nameplates", "Body", "Daylight UI's target outline" }) do
        T.truthy(general[l], l)
    end
    for _, l in ipairs({ "Background color", "Background opacity (%)", "Health bar opacity (%)", "Threat look", "Threat fill opacity (%)",
        "Track height (%)", "Diagonal line color", "Diagonal line opacity (%)", "Edge color", "Custom edge color", "Edge size (px)",
        "Edge opacity (%)", "Bloom opacity (%)", "Bloom size (px)", "Shadow color", "Shadow opacity (%)",
        "Shadow size (px)" }) do
        T.truthy(body[l], l)
    end
    for _, l in ipairs({ "Rail height (px)", "Rail background color", "Rail background opacity (%)", "Rail edge size (px)",
        "Rail edge opacity (%)", "Name color", "Name opacity (%)", "Name size (px)", "Level box width (px)",
        "Level box background color", "Level box background opacity (%)", "Level color", "Level opacity (%)", "Level size (px)",
        "Crest size (px)", "Crest opacity (%)" }) do
        T.truthy(rail[l], l)
    end
    for _, l in ipairs({ ns.Daylight.Plates.PointsRow(ns.WorkspacePreview.OwnClass()), "Plate fill height (% of the point)", "Plate fill opacity (%)",
        "Plate backing color", "Plate backing opacity (%)", "Plate edge color", "Plate edge opacity (%)",
        "Plate edge size (px)", "Plate shadow color", "Plate shadow opacity (%)", "Plate shadow drop (px)" }) do
        T.truthy(combo[l], l)
    end
    ns.Workspace.Close()
    for k, v in pairs(before) do T.eq(ns.mod.db.plates[k], v, k .. " unchanged") end
    noErrors()
end)

T.test("plates page: the sizes stand on one card, each once, and none is on General", function()
    local _, ns = W.load()
    local function sizes(tab)
        local out = {}
        for _, row in ipairs(openTab(ns, tab).page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local l = type(c) == "table" and labelOf(c)
                if l and (l:find("Targeted ") or l:find("^Other plates$") or l:find("^Other plates: ") or l:find("^All plates") or l:find("Target: ")) then out[#out + 1] = l end
            end
        end
        return table.concat(out, ", ")
    end
    T.eq(sizes(1), "")
    T.eq(sizes(5), "All plates, Targeted plate, Targeted width, Targeted height, Other plates")
    ns.Workspace.Close()
    noErrors()
end)

T.test("plates page: the switch turns the plates on through PenUltimate UI's own setting; a slider repaints", function()
    local _, ns = W.load({ on = false })
    local p = W.show("nameplate1", W.mob())
    local c = controls(ns, 1)["PenUltimate UI enemy nameplates"]
    c.o.set(true)
    stub.RunTimers()
    T.eq(ns.Get("plates.enabled"), true)
    T.truthy(ns.Plates.Painting())
    T.truthy(skin(ns, p).on, "the open plate is drawn at once")
    controls(ns, 1)["Settings for"].o.set("other")
    local edge = controls(ns, 2)["Edge opacity (%)"]
    edge.o.set(50)
    stub.RunTimers()
    near(ns.Get("plates.other.edgeAlpha"), 0.5, "stored 0-1 in the other plates' set")
    near(skin(ns, p).housing.last.border.alpha, 0.5, "the edge repainted")
    c = controls(ns, 1)["PenUltimate UI enemy nameplates"]
    c.o.set(false)
    stub.RunTimers()
    T.falsy(ns.Plates.Painting())
    T.falsy(skin(ns, p).on)
    ns.Workspace.Close()
    noErrors()
end)
