local stub = require("stub")
local W = require("plates_world")

-- The buffs and debuffs round an enemy's nameplate under Paper tags (PenUltimateUI/Nameplates/PlateAuras.lua), on Daylight UI's real
-- Nameplates module.

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local ROWS = { debuffs = true, cc = true, buffs = true, defensives = true }

-- Every plate's icons take some twenty frames, and the stub runs ten at a time.
local function frames() for _ = 1, 4 do stub.RunTimers() end end

-- The switch as a player's settings turn it on.
local function load()
    local DUI, ns, plates = W.load()
    ns.PlateAuras.Apply()
    frames()
    return DUI, ns, plates
end

-- f(icon, its row's name) for each icon the game made for plate p.
local function each(p, f)
    for what, row in pairs(p.auras) do
        for _, btn in ipairs(row.buttons) do f(btn, what) end
    end
end

local function yOf(row)
    local _, _, _, _, y = row:GetPoint(1)
    return y
end

T.test("plate debuffs: every row of an enemy wears the paper tag, its buffs on plain paper", function()
    local _, ns = load()
    local p = W.show("nameplate1", W.mob())
    T.eq(ns.DEFAULTS.plates.auraLook, "paper")
    local icons, dressed = ns.PlateAuras.Icons(), 0
    each(p, function(btn, what)
        local rec = icons[btn]
        T.eq(rec ~= nil, ROWS[what] == true, what)
        if not rec then return end
        dressed = dressed + 1
        T.truthy(rec.paper.on and rec.paper.tag:IsShown(), "a tag")
        T.eq(rec.paper.tag:GetParent(), rec.parts.cd, "gone with the clock, so an aura without a time has none")
        T.eq(select(3, btn.__time:GetPoint(1)), "BOTTOM", "the time the game writes is on the tag")
        T.eq(btn.__time:GetAlpha(), 1)
        T.truthy(btn.__time:GetParent():GetFrameLevel() > rec.paper.tag:GetFrameLevel(), "over the paper")
        T.eq(rec.parts.shade:GetAlpha(), 0)
        if what == "buffs" or what == "defensives" then
            local paper = ns.Style.AURA.paper.color
            for _, piece in ipairs({ "fill", "rim" }) do
                T.eq(("%.3f %.3f %.3f"):format(rec.paper[piece]:GetVertexColor()), ("%.3f %.3f %.3f"):format(paper[1], paper[2], paper[3]), what .. " " .. piece)
            end
            T.truthy(rec.paper.rim:IsShown())
        end
    end)
    T.eq(dressed, 4 * stub.AURA_BATCH)
    noErrors()
end)

T.test("plate debuffs: a plate made in a raid or a fight has them at once", function()
    local _, ns = load()
    local function count()
        local n = 0
        for _ in pairs(ns.PlateAuras.Icons()) do n = n + 1 end
        return n
    end
    local before = count()
    stub.SetRestriction("Map", true)
    stub.combat = true
    for i = 1, 44 do
        each(W.show("nameplate" .. i, W.mob()), function(btn, what)
            if ROWS[what] then T.truthy(ns.PlateAuras.Icons()[btn].paper.on, what) end
        end)
    end
    T.truthy(count() > before, "fixture: some were made just now")
    stub.combat = false
    stub.SetRestriction("Map", false)
    noErrors()
end)

T.test("plate debuffs: the rows make room for the tags under them", function()
    local DUI, ns = load()
    local p = W.show("nameplate1", W.mob())
    local size = DUI:Get("Nameplates", "debuffSize")
    local P = ns.PlayerAuras.PaperLook(function(_, d) return d end, { tagged = true })
    T.near(yOf(p.auras.debuffs) - p.spotAt.debuffs.L.y, ns.AuraPaper.Drop(P, size), 1e-6)
    DUI:Set("PenUltimateUI", "plates.ccBeside", false)
    frames()
    T.near(yOf(p.auras.buffs) - p.spotAt.buffs.L.y, ns.AuraPaper.Drop(P, DUI:Get("Nameplates", "buffSize")), 1e-6)
    noErrors()
end)

T.test("plate debuffs: crowd control stands after your debuffs, the feet of their tags on one line", function()
    local DUI, ns = load()
    local p = W.show("nameplate1", W.mob())
    local point, rel, relPoint, x, y = p.auras.cc:GetPoint(1)
    T.eq(rel, p.auras.debuffs)
    T.eq(point .. " " .. relPoint, "BOTTOMLEFT BOTTOMRIGHT")
    T.truthy(x > 0)
    local P = ns.PlayerAuras.PaperLook(function(_, d) return d end, { tagged = true })
    T.near(y, ns.AuraPaper.Drop(P, DUI:Get("Nameplates", "ccSize")) - ns.AuraPaper.Drop(P, DUI:Get("Nameplates", "debuffSize")), 1e-6)
    DUI:Set("PenUltimateUI", "plates.ccBeside", false)
    frames()
    T.eq(select(2, p.auras.cc:GetPoint(1)), p.spotAt.cc.rel, "at Daylight UI's place")
    DUI:Set("PenUltimateUI", "plates.ccBeside", true)
    DUI:Set("Nameplates", "debuffs", false)
    frames()
    T.eq(select(2, p.auras.cc:GetPoint(1)), p.spotAt.cc.rel, "no debuffs to stand after")
    noErrors()
end)

T.test("plate debuffs: the enemy's buffs over your debuffs clear the taller crowd control", function()
    local DUI, ns = load()
    local p = W.show("nameplate1", W.mob())
    local debuffs, cc, buffs = p.auras.debuffs, p.auras.cc, p.auras.buffs
    T.eq(DUI:Get("Nameplates", "buffSpot") .. " " .. DUI:Get("Nameplates", "debuffSpot"), "above above")
    local P = ns.PlayerAuras.PaperLook(function(_, d) return d end, { tagged = true })
    local tags = yOf(buffs) - ns.AuraPaper.Drop(P, DUI:Get("Nameplates", "buffSize"))
    T.truthy(tags >= yOf(debuffs) + yOf(cc) + cc:GetHeight(), "their tags over its top")
    noErrors()
end)

T.test("plate debuffs: under the bar the crowd control hangs from the debuffs' top", function()
    local DUI, ns = load()
    local p = W.show("nameplate1", W.mob())
    DUI:Set("Nameplates", "debuffSpot", "below")
    frames()
    local point, rel, relPoint, _, y = p.auras.cc:GetPoint(1)
    T.eq(rel, p.auras.debuffs)
    T.eq(point .. " " .. relPoint .. " " .. y, "TOPLEFT TOPRIGHT 0")
    noErrors()
end)

T.test("plate debuffs: a row beside the bar stands clear of the skull there", function()
    local DUI, ns = load()
    if ns.Daylight.Retail() then return end
    local p = W.show("nameplate1", W.mob())
    local function xOf() return (select(4, p.auras.defensives:GetPoint(1))) end
    T.eq(DUI:Get("Nameplates", "dotSkullPos") .. " " .. DUI:Get("Nameplates", "defensiveSpot"), "outright outright")
    T.truthy(xOf() > p.dotSkull:GetWidth() + ns.Daylight.Plates.SKULL_ROOM)
    DUI:Set("Nameplates", "dotSkull", false)
    frames()
    T.near(xOf(), 4, 1e-6, "no gap where the crowd control was")
    DUI:Set("PenUltimateUI", "plates.ccBeside", false)
    frames()
    T.near(xOf(), p.spotAt.defensives.L.x, 1e-6, "after the crowd control")
    noErrors()
end)

T.test("plate debuffs: Daylight UI's look and places come back, and a fight holds the icons' change", function()
    local DUI, ns = W.load({ on = false })
    local p = W.show("nameplate1", W.mob())
    local before = W.snapshot(ns, p.auras.debuffs.buttons[1])
    local y = yOf(p.auras.debuffs)
    W.switch(ns, true)
    ns.PlateAuras.Apply()
    frames()
    local btn = p.auras.debuffs.buttons[1]
    local rec = ns.PlateAuras.Icons()[btn]
    T.truthy(rec.paper.on)
    T.truthy(yOf(p.auras.debuffs) > y)
    stub.SetRestriction("Map", true)
    DUI:Set("PenUltimateUI", "plates.auraLook", "daylight")
    frames()
    T.truthy(rec.paper.on, "held")
    stub.SetRestriction("Map", false)
    frames()
    T.falsy(rec.paper.on)
    T.near(yOf(p.auras.debuffs), y, 1e-6)
    local q = rec.parts
    T.eq(select(3, q.time:GetPoint(1)), "TOP")
    T.eq(q.shade:GetAlpha(), 1)
    T.falsy(rec.paper.tag:IsShown() or rec.paper.ink:IsShown() or rec.paper.plate:IsShown())
    T.truthy(before:find(tostring(q.icon:GetPoint(1)), 1, true))
    noErrors()
end)

T.test("plate debuffs: a new size from Daylight UI is drawn again in the look", function()
    local DUI, ns = load()
    local p = W.show("nameplate1", W.mob())
    local rec = ns.PlateAuras.Icons()[p.auras.debuffs.buttons[1]]
    DUI:Set("Nameplates", "debuffSize", 34)
    frames()
    T.eq(rec.w, 34)
    T.truthy(rec.paper.on)
    T.eq(rec.paper.drawn.w, 34)
    T.eq(select(3, rec.parts.time:GetPoint(1)), "BOTTOM")
    noErrors()
end)

T.test("plate debuffs: the light on a debuff worth casting again shows in the rim's place", function()
    local DUI, ns = load()
    DUI:Set("Nameplates", "refreshGlow", true)
    local p = W.show("nameplate1", W.mob())
    local btn = p.auras.debuffs.buttons[1]
    local rec = ns.PlateAuras.Icons()[btn]
    local _, rim = rec.paper.rim:GetDrawLayer()
    local _, inner = rec.paper.inner:GetDrawLayer()
    local found
    for _, r in ipairs(btn.__pandemic or {}) do
        local layer, sub = r:GetDrawLayer()
        if layer == "BACKGROUND" and sub > rim and sub < inner then found = true end
    end
    T.truthy(found)
    noErrors()
end)

T.test("plate debuffs: Daylight UI's sample plate wears the look too", function()
    local _, ns, plates = load()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(400, 300)
    local s = plates.Sample.New("auras", host)
    s.Refresh(400, 300)
    local row = s.p.sampleAuras.debuffs
    local tags = 0
    for _, btn in ipairs(row.icons) do
        for _, f in ipairs({ btn:GetChildren() }) do
            for _, r in ipairs({ f:GetRegions() }) do
                if r:GetObjectType() == "Texture" and f:IsShown() and r:GetVertexColor() == ns.Style.AURA.paper.ink[1] then tags = tags + 1 end
            end
        end
    end
    T.truthy(tags > 0, "ink on the sample")
    noErrors()
end)
