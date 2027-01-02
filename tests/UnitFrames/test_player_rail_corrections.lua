local stub = require("stub")

-- The identity rail's corrections of review round one (docs/tasks/p1-player-rail.yaml): a new
-- maximum health lays the rail out again, a General font change reaches the rail's face and
-- widths, both gradient layers wrap alike, and the rail's face is Asap Condensed 700.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinnochio", class = "DRUID", isPlayer = true, health = 2624, maxHealth = 3200, pct = 82,
        mana = 500, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    if o.spy then o.spy(ns) end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local f = ns.Player.Frame()
    f.text.amount.GetText = function(self) return stub.Text(self) end
    return ns, ns.Player, f
end

-- The amount's drawn span across, from its widest form s.
local function amountSpan(ns, P, f, s)
    local b, st = f.boxes.amount, P.Settings()
    local w = ns.Render.TextWidth(f.measure, st["amount.font"], b.px, st["amount.outline"], s)
    local l = (b.align == "RIGHT" and b.x - w or b.x) + (b.shift or 0)
    return l, l + w
end

-- The face Render.Font last gave each font string (the fake game has no font families, so a
-- string reads back only the fallback).
local function faces(ns)
    local seen, real = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...)
        seen[fs] = ns.Media.FontFile(key)
        return real(fs, key, ...)
    end
    return seen
end

local function paints(ns)
    local n, real = { count = 0 }, ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(rail, ...)

        -- A layout paints the rail and each of its views (rail-layered); the rail counts.

        if not rail.source then n.count = n.count + 1 end
        return real(rail, ...)
    end
    n.restore = function() ns.Render.IdentityRailPaint = real end
    return n
end

-- == Maximum health ==

T.test("rail corrections: a new maximum health lays the rail out again at once; health alone does not", function()
    local ns, P, f = load()
    local gap = math.floor(ns.Style.IDENTITY_RAIL.name.pad * f.px.k / 1.2 + 0.5)

    -- The amount and its maximum, raised from the bar to the rail's rows.

    T.truthy(P.Set("healthText", "fullmax"))
    T.truthy(P.Set("amount.y", (P.TEXT_V2.amount.base + 10) / 1.2))
    T.truthy(P.Set("amount.align", "LEFT"))
    T.truthy(P.Set("amount.x", -10))
    local n = paints(ns)
    stub.units.player.health = 2000
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(n.count, 0, "a health change keeps the rail")

    stub.units.player.maxHealth = 123456789
    stub.units.player.health = 123456789
    stub.FireEvent("UNIT_MAXHEALTH", "player")
    T.eq(n.count, 1, "laid out again once")
    local _, a1 = amountSpan(ns, P, f, "123,456,789 / 123,456,789")
    T.truthy(f.railBox.l >= a1 + gap - 1e-6, "the rail clear of the amount's new widest form")

    -- Unflipped, the amount at the far end grows toward the rail; the name's box keeps its widest.

    T.truthy(P.Set("rail.flip", false))
    T.truthy(P.Set("amount.align", "RIGHT"))
    stub.units.player.maxHealth = 3200
    stub.units.player.health = 3200
    stub.FireEvent("UNIT_MAXHEALTH", "player")
    local r0 = f.railBox.r
    stub.units.player.maxHealth = 99999999
    stub.units.player.health = 99999999
    n.count = 0
    stub.FireEvent("UNIT_MAXHEALTH", "player")
    T.eq(n.count, 1)
    local a0 = amountSpan(ns, P, f, "99,999,999 / 99,999,999")
    T.eq(f.railBox.r, r0, "the name's box keeps its widest")

    -- A secret maximum: the last plain one stands, nothing measured.

    n.count = 0
    stub.units.player.maxHealth = stub.Secret(55555)
    stub.FireEvent("UNIT_MAXHEALTH", "player")
    T.eq(n.count, 0, "no new layout from a secret")
    n.restore()
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The comic letters ==

T.test("rail: your name takes the comic letters when picked, with a letter they lack as its small one", function()
    local seen
    local ns, P, f = load({ spy = function(ns) seen = faces(ns) end })
    local M = ns.Media
    local name = "Ørn"
    UnitName = function() return name end
    ns.Daylight.UnitName = function() return name end
    T.truthy(P.Set("rail.name.font", "AsapCondensed700"))
    f.railDirty = true
    P.Redraw()
    T.eq(f.rail.name:GetText(), "Ørn", "as it is in letters that have it")
    T.truthy(P.Set("rail.name.font", "KomikaDisplay"))
    T.eq(seen[f.rail.name], M.Fonts.KomikaDisplay)
    T.eq(f.rail.name:GetText(), "ørn")
    T.eq(M.Spelled("KomikaDisplay", "Þór"), "þór")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The General font ==

T.test("rail corrections: a General font change reaches the rail's face and its measured width", function()
    local seen
    local ns, P, f = load({ spy = function(ns) seen = faces(ns) end, before = function()
        stub.measure = function(fs)
            local file = seen and seen[fs]
            local per = type(file) == "string" and file:find("450", 1, true) and 11 or 7
            return #fs.__text * per
        end
    end })
    local M = ns.Media
    T.truthy(P.Set("rail.name.font", M.GENERAL), "the rail's name follows General")
    local w0 = f.railBox.geo.w
    T.eq(seen[f.rail.name], M.Fonts.AsapCondensed600, "General's curated face")
    M.GeneralStore(true).font = "Pinline450"
    ns.Workspace.GeneralChanged()
    T.eq(seen[f.rail.name], M.Fonts.Pinline450, "the new face")
    T.truthy(f.railBox.geo.w > w0, "measured again in it")
    M.GeneralStore(true).font = nil
    ns.Workspace.GeneralChanged()
    T.eq(seen[f.rail.name], M.Fonts.AsapCondensed600, "and back")
    T.eq(f.railBox.geo.w, w0)
    stub.measure = nil
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Gradient twins ==

T.test("rail corrections: both gradient layers of each rail text take the same wrap and truncation", function()
    local ns, P, f = load({ unit = { name = "Pinnochiothelongestnameofall" } })
    for _, t in ipairs({ "name", "level" }) do
        T.truthy(P.Set("rail." .. t .. ".source", "class"))
        local fs = f.rail[t]
        local top = ns.Render.TextGradientState(fs).top
        T.truthy(ns.Render.TextGradientState(fs).on, t .. ": Gradient")
        T.eq(fs.__wordWrap, false, t .. ": the text does not wrap")
        T.eq(top.__wordWrap, false, t .. ": nor its twin")
        T.eq(top:GetNumPoints(), fs:GetNumPoints(), t .. ": the same anchors")
        for i = 1, fs:GetNumPoints() do
            local a, b = { fs:GetPoint(i) }, { top:GetPoint(i) }
            T.eq(tostring(b[1]) .. tostring(b[3]) .. tostring(b[4]) .. tostring(b[5]),
                tostring(a[1]) .. tostring(a[3]) .. tostring(a[4]) .. tostring(a[5]), t .. ": point " .. i)
        end
        T.eq(top:GetJustifyH(), fs:GetJustifyH(), t .. ": the same justification")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The face ==

T.test("rail corrections: the rail's texts draw Asap Condensed 700 by default; a stored face wins", function()
    local seen
    local ns, P, f = load({ spy = function(ns) seen = faces(ns) end })
    local M = ns.Media
    T.eq(P.Settings()["rail.name.font"], "AsapCondensed700")
    for _, t in ipairs({ "level", "name" }) do
        T.eq(seen[f.rail[t]], M.Fonts.AsapCondensed700, t .. ": Asap Condensed 700")
    end
    T.truthy(io.open(stub.PLUGIN_DIR .. "Media/Fonts/AsapCondensed-700.ttf", "rb"), "the face ships")
    T.truthy(P.Set("rail.name.font", "Pinline600"))
    T.eq(seen[f.rail.name], M.Fonts.Pinline600, "a stored face wins")
    P.Reset("rail.name.font")
    T.eq(seen[f.rail.name], M.Fonts.AsapCondensed700, "reset: Asap again")
    T.truthy(P.Set("rail.name.font", "lsm:Asap Condensed 700"))
    T.eq(seen[f.rail.name], M.Fonts.AsapCondensed700, "the Dev addon's saved name draws the shipped file")
end)

T.test("rail corrections: Comic Standard, Text and Title register once, as the shipped file, and the Dev addon registers none of their old names", function()
    local fonts, calls = {}, {}
    local lsm = { LOCALE_BIT_western = 1 }
    function lsm:Register(kind, name, file)
        if kind ~= "font" then return true end
        calls[name] = (calls[name] or 0) + 1
        if fonts[name] then return false end
        fonts[name] = file
        return true
    end
    function lsm:IsValid(kind, name) return kind == "font" and fonts[name] ~= nil end
    function lsm:Fetch(kind, name) return kind == "font" and fonts[name] or nil end
    function lsm:List(kind)
        local out = {}
        if kind == "font" then for name in pairs(fonts) do out[#out + 1] = name end end
        table.sort(out)
        return out
    end
    function lsm:RegisterCallback() end
    local was = rawget(_G, "LibStub")
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        _G.LibStub = function(name) if name == "LibSharedMedia-3.0" then return lsm end end
    end })
    -- The Dev addon is in the private project only.
    local dev = require("pu_harness").exists("PenUltimateUI_Dev/PenUltimateUI_Dev.toc")
    if dev then
        local _, files = stub.ReadToc("PenUltimateUI_Dev/PenUltimateUI_Dev.toc")
        local only = {}
        for _, file in ipairs(files) do if file:find("TestFonts", 1, true) then only[#only + 1] = file end end
        T.eq(#only, 1, "the Dev addon's test fonts")
        stub.LoadFiles("PenUltimateUI_Dev/", only, "PenUltimateUI_Dev", {})
    end
    _G.LibStub = was
    local M = ns.Media
    for w, name in pairs({ [500] = "Comic Standard", [600] = "Comic Text", [700] = "Comic Title" }) do
        local key, old = "AsapCondensed" .. w, "Asap Condensed " .. w
        T.isnil(calls[old], old .. ": registered by neither addon")
        T.eq(calls[name], 1, name .. ": registered once")
        T.eq(fonts[name], M.Fonts[key], name .. ": as PenUltimate UI's file")
        local seen = 0
        for _, c in ipairs(M.FontChoices()) do if c[2] == name then seen = seen + 1 end end
        T.eq(seen, 1, name .. ": one menu entry")
        T.eq(M.FontFile("lsm:" .. old), M.Fonts[key], old .. ": a saved SharedMedia choice draws the shipped file")
    end
    if dev then
        for _, name in ipairs({ "Asap Condensed 400", "Asap Condensed 800", "Asap Condensed 600 Italic" }) do
            T.truthy(fonts[name] and fonts[name]:find("PenUltimateUI_Dev", 1, true), name .. ": the Dev addon's own")
        end
    end
end)

T.test("rail corrections: the chrome is the rail's width with an empty name box, at any scale", function()
    local ns = load()
    local C, IR = ns.Construct, ns.Style.IDENTITY_RAIL
    for _, k in ipairs({ 0.5333, 1, 1.2, 1.37 }) do
        for _, cut in ipairs({ 0, 6, 13 }) do
            local d = { k = k, height = 21, cut = cut, level = IR.level, name = IR.name, maxW = 0,
                divider = { x = 31, top = 5, bottom = 16, size = 1 } }
            local w, h = C.IdentityRailChrome(d)
            local g = C.IdentityRail(d)
            T.eq(w .. "x" .. h, g.w .. "x" .. g.h, k .. " cut " .. cut)
        end
    end
end)
