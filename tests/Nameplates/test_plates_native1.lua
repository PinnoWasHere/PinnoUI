local stub = require("stub")
local W = require("plates_world")

-- Enemy nameplates, native fix 1 (docs/tasks/p2-plates.yaml): the client refuses to measure a
-- region anchored to the game's nameplate, GetPoint included ("StatusBar:GetPoint():
-- Action[FrameMeasurement] failed because[Can't measure restricted regions]", seen in game on
-- Forever 2026-12-16). The test world refuses every measurement Daylight UI's own nameplate code
-- never makes (plates_world.lua, "Restricted plates"); PenUltimate UI draws with none of them.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors(what) T.eq(table.concat(stub.errors, "\n"), "", what) end

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-6),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- The bar's box as its anchors say: width, height, and how far its top stands below the holder's.
-- Test code may read anchors; only addon code is refused.
local function anchoredBox(p)
    local hp, bar = p.hp, p.health
    local _, _, _, x1, y1 = bar:GetPoint(1)
    local _, _, _, x2, y2 = bar:GetPoint(2)
    return hp:GetWidth() - x1 + x2, hp:GetHeight() + y1 - y2, -y1
end

-- Where the name's box stands above the holder's top, as its anchors say, and its height.
local function nameAbove(p)
    local _, rel, _, _, y = p.name:GetPoint(1)
    local _, size = p.name:GetFont()
    if rel == p.hp then return y, size end
    local _, _, _, _, gy = p.sub:GetPoint(1)
    local _, gs = p.sub:GetFont()
    return gy + gs + y, size
end

T.test("native1: the test world refuses addon code's GetPoint on a plate, as the client does", function()
    W.load()
    local p = W.show("nameplate1", W.mob("Duskbat"))
    local probe = assert(loadstring("local bar = ... local pt = bar:GetPoint(1) return pt", "@PenUltimateUI/Probe.lua"))
    local ok, err = pcall(probe, p.health)
    T.falsy(ok, "refused")
    T.truthy(tostring(err):find("StatusBar:GetPoint(): Action[FrameMeasurement] failed because[Can't measure "
        .. "restricted regions]", 1, true), tostring(err))
    local own = assert(loadstring("local f = ... local pt = f:GetPoint(1) return pt", "@PenUltimateUI/Probe.lua"))
    T.truthy(pcall(own, CreateFrame("Frame", nil, UIParent)), "a frame off the plate answers")
    local width = assert(loadstring("local f = ... local w = f:GetWidth() return w", "@PenUltimateUI/Probe.lua"))
    T.truthy(pcall(width, p.health), "a width Daylight UI reads itself answers")
    local text = assert(loadstring("local f = ... local w = f:GetWidth() return w", "@PenUltimateUI/Probe.lua"))
    T.falsy(pcall(text, p.name), "a plate text's width is refused")
end)

-- The owner's report: every hostile plate stayed Daylight UI's, with this error on install.
T.test("native1: a hostile plate draws whole with nothing measured", function()
    local _, ns = W.load()
    local before = W.measureErrors
    local p = W.show("nameplate1", W.mob("Duskbat"))
    local s = skin(ns, p)
    noErrors("no refusal reported")
    T.eq(W.measureErrors, before, "nothing measured")
    T.truthy(s and s.on, "skinned")
    T.falsy(s.refused, "not refused")
    T.truthy(s.tex.face:IsShown(), "the face")
    T.eq(p.body.holder:GetAlpha(), 0, "Daylight UI's border under the edge")
    T.truthy(s.rail:IsShown() and s.nameText:IsShown(), "the rail and its name")
    T.eq(p.name:GetAlpha(), 0, "Daylight UI's name held")
end)

for _, case in ipairs({
    { "the default right angle", {} },
    { "square ends", { slant = false } },
    { "both ends angled", { slantLeft = true } },
    { "both ends flipped", { slantLeft = true, slantUnder = true, slantUnderLeft = true } },
}) do
    T.test("native1: the computed bar box matches the bar's anchors, " .. case[1], function()
        local DUI, ns = W.load()
        for key, v in pairs(case[2]) do DUI:Set("Nameplates", key, v) end
        stub.RunTimers()
        local p = W.show("nameplate1", W.mob("Duskbat"))
        local s = skin(ns, p)
        T.truthy(s and s.on, "skinned")
        local w, h, top = ns.Daylight.Plates.BarBox(p)
        local aw, ah, atop = anchoredBox(p)
        near(w, aw, "width")
        near(h, ah, "height")
        near(top, atop, "top inset")
        W.target("nameplate1")
        w, h, top = ns.Daylight.Plates.BarBox(p)
        aw, ah, atop = anchoredBox(p)
        near(w, aw, "target width")
        near(h, ah, "target height")
        near(top, atop, "target top inset")
        noErrors()
    end)
end

for _, case in ipairs({
    { "the default spot", W.mob("Duskbat"), {} },
    { "a Name Y nudge", W.mob("Duskbat"), { nameY = 3 } },
    { "a guild line above the bar", (function()
        local u = W.hostilePlayer("Guilded", "WARRIOR")
        u.guild = "Night Watch"
        return u
    end)(), {} },
}) do
    T.test("native1: the computed name box matches the name's anchors, " .. case[1], function()
        local DUI, ns = W.load()
        for key, v in pairs(case[3]) do DUI:Set("Nameplates", key, v) end
        stub.RunTimers()
        local p = W.show("nameplate1", case[2])
        local s = skin(ns, p)
        T.truthy(s and s.on and s.rail:IsShown(), "the rail stands")
        local _, _, T0 = anchoredBox(p)
        local nameTop = s.nameTop
        if p.sub:IsShown() then

            -- Shown, the guild line stands 1 over the rail's face from its left (guild C, owner
            -- 2026-12-17). Daylight UI's own place for it, and for the name over it, comes back
            -- with the plates off.

            ns.mod.db.plates.showGuild = true
            ns.Plates.Repaint()
            local _, rel, _, _, gy = p.sub:GetPoint(1)
            T.eq(rel, s.bar, "the guild line on the bar")
            near(gy, s.railTop + 1, "the guild line 1 over the rail")
            W.switch(ns, false)
        end
        local y, size = nameAbove(p)

        -- The ceiling is the name box's top before its nudge: Daylight UI counts the rows after
        -- the name from there (Plate.lua:2910-2913).

        near(nameTop, T0 + y + size - (case[3].nameY or 0), "the name's unnudged top over the bar")
        noErrors()
    end)
end

T.test("native1: the combo row above the bar: the computed name box still matches", function()
    local DUI, ns = W.load({ class = "ROGUE" })
    DUI:Set("Nameplates", "comboPosition", "above")
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Sapper"))
    W.target("nameplate1")
    local s = skin(ns, p)
    T.truthy(stub.nameplates.Combo.Lift(p) > 0, "the row lifts the name")
    local _, _, T0 = anchoredBox(p)
    local y, size = nameAbove(p)
    if s.rail:IsShown() then near(s.nameTop, T0 + y + size, "the name's top over the row") end
    noErrors()
end)

T.test("native1: a name below the bar: no rail, Daylight UI's name, the body drawn", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "namePos", "below")
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Duskbat"))
    local s = skin(ns, p)
    T.truthy(s and s.on, "the body draws")
    T.falsy(s.rail:IsShown(), "no rail")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's name")
    noErrors()
end)

T.test("native1: a name gap that cannot be read stands the rail down, the body drawn", function()
    local _, ns = W.load()
    local DP = ns.Daylight.Plates
    local P = stub.nameplates.Plate
    local gap = P.NAME_GAP
    P.NAME_GAP = nil
    T.isnil(DP.NameGap(), "the adapter cannot read it")
    P.NAME_GAP = gap
    local read = DP.NameGap
    DP.NameGap = function() return nil end
    local p = W.show("nameplate1", W.mob("Duskbat"))
    local s = skin(ns, p)
    DP.NameGap = read
    T.truthy(s and s.on, "the body draws")
    T.falsy(s.rail:IsShown(), "no rail")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's name")
    noErrors()
end)

T.test("native1: a border geometry that cannot be read leaves the plate native, with no error", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Duskbat"))
    local s = skin(ns, p)
    T.truthy(s.on)
    local geo = p.body.geo
    p.body.geo = nil
    ns.Plates.Repaint()
    T.falsy(s.on, "released")
    T.falsy(s.tex.face:IsShown(), "no face")
    T.eq(p.body.holder:GetAlpha(), 1, "Daylight UI's border back")
    T.eq(p.name:GetAlpha(), 1, "Daylight UI's name back")
    p.body.geo = geo
    ns.Plates.Repaint()
    T.truthy(s.on, "drawn again once it can be read")
    noErrors()
end)

T.test("native1: 24 plates through targets, threat, rank and removal measure nothing", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "threatColors", true)
    stub.RunTimers()
    local before = W.measureErrors
    for i = 1, 24 do
        local o = i % 3 == 0 and { classification = "elite" } or (i % 5 == 0 and { classification = "rareelite" } or nil)
        W.show("nameplate" .. i, W.mob("Mob " .. i, o))
    end
    for i = 1, 24, 4 do W.target("nameplate" .. i) end
    W.target(nil)
    for i = 1, 24, 2 do W.hide("nameplate" .. i) end
    ns.Plates.Repaint()
    local drawn = 0
    for _, s in pairs(ns.Plates.States()) do if s.on then drawn = drawn + 1 end end
    T.eq(drawn, 12, "the plates still shown are drawn")
    T.eq(W.measureErrors, before, "nothing measured")
    noErrors()
end)

-- == The rail and Daylight UI's aura rows (Codex review of native fix 1, B1) ==
--
-- The rail stands across the bar, where Daylight UI centers its debuff row above the bar. These
-- read the debuff row's own anchor, placed by Daylight UI apart from PenUltimate UI.

local LONG = "Greater Duskbat of the Long Shadowed Vale"

-- The debuff row's bottom over the holder's top, as its anchor says.
local function debuffBottom(p)
    local row = p.auras and p.auras.debuffs
    local point, rel, relPoint, _, y = row:GetPoint(1)
    T.eq(point, "BOTTOM", "the row hangs by its bottom")
    T.truthy(rel == p.hp and relPoint == "TOP", "the row stands on the holder's top")
    return y
end

-- True when the rail stands wholly under the debuff row, false when it is down and Daylight UI's
-- name shows.
local function railClear(p, s, what)
    if not s.rail:IsShown() then
        T.eq(p.name:GetAlpha(), 1, what .. ": Daylight UI's name")
        return false
    end
    local _, _, T0 = anchoredBox(p)
    local top, row = s.railTop - T0, debuffBottom(p)
    T.truthy(top <= row + 1e-6, what .. ": the rail's top " .. top .. " under the debuff row " .. row)
    return true
end

T.test("native1b: a name off a top corner stands the rail down, clear of the debuff row", function()
    for _, spot in ipairs({ "outtopleft", "outtopright" }) do
        local DUI, ns = W.load()
        DUI:Set("Nameplates", "namePos", spot)
        stub.RunTimers()
        local p = W.show("nameplate1", W.mob(LONG, { level = -1 }))
        local s = skin(ns, p)
        T.truthy(s and s.on, spot .. ": the body draws")
        T.falsy(s.rail:IsShown(), spot .. ": no rail")
        T.eq(p.name:GetAlpha(), 1, spot .. ": Daylight UI's name")
        railClear(p, s, spot)
        noErrors()
    end
end)

T.test("native1b: a guild line with a Name Y nudge up keeps the rail under the debuff row", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "nameY", 10)
    stub.RunTimers()
    local u = W.hostilePlayer(LONG, "WARRIOR")
    u.guild, u.level = "Night Watch", -1
    local p = W.show("nameplate1", u)
    local s = skin(ns, p)
    T.truthy(s and s.on, "the body draws")
    T.truthy(p.sub:IsShown(), "the guild line shows")
    railClear(p, s, "nudged")
    noErrors()
end)

T.test("native1b: moving the name to a corner and back on a drawn plate", function()
    local DUI, ns = W.load()
    local p = W.show("nameplate1", W.mob(LONG, { level = -1 }))
    local s = skin(ns, p)
    T.truthy(railClear(p, s, "above"), "the rail stands above")
    for _, spot in ipairs({ "outtopleft", "outtopright" }) do
        DUI:Set("Nameplates", "namePos", spot)
        stub.RunTimers()
        T.truthy(s.on, spot .. ": the body stays")
        T.falsy(s.rail:IsShown(), spot .. ": no rail")
        railClear(p, s, spot)
    end
    DUI:Set("Nameplates", "namePos", "above")
    stub.RunTimers()
    T.truthy(railClear(p, s, "back above"), "the rail stands again")
    T.eq(p.name:GetAlpha(), 0, "Daylight UI's name held again")
    noErrors()
end)
